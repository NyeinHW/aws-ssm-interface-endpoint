# aws-ssm-interface-endpoint

This project demonstrates a single-region Hub-and-Spoke design for accessing
AWS Systems Manager (SSM) through centralized interface VPC endpoints. The
spoke instances are intended to have no public IPs, SSH ingress, NAT gateways,
or default internet route.

## Current architecture

This Terraform configuration builds a single-region Hub-and-Spoke network in
`ap-southeast-1` (Singapore):

- Hub VPC: `10.0.0.0/16`
- Spoke 1 VPC: `10.1.0.0/16`
- Spoke 2 VPC: `10.2.0.0/16`
- Each VPC has private subnets in two Availability Zones. NAT gateways are
  disabled.
- Each spoke is peered with the Hub. Routes are added in both directions so
  spoke instances can reach the Hub VPC CIDR.
- The Hub VPC hosts S3, SSM, `ssmmessages`, and `ec2messages` interface
  endpoints. The endpoint security group allows HTTPS (TCP 443) from both
  spoke CIDRs.
- A Route 53 Resolver inbound endpoint in the Hub receives DNS queries from
  the spokes. Each spoke has an outbound Resolver endpoint and forwarding
  rules for S3, SSM, `ssmmessages`, and `ec2messages`.
- Both spoke EC2 instances use the custom Ubuntu AMI built by Packer. The AMI
  has the SSM Agent removed; user data downloads and installs it from S3.
- Both instances use an IAM instance profile with
  `AmazonSSMManagedInstanceCore`.

The interface endpoints use private DNS in the Hub. Route 53 Resolver forwards
the required service-name queries from each spoke to the Hub Resolver.

### Architecture diagram

```mermaid
flowchart LR
  subgraph S1["Spoke 1 VPC - 10.1.0.0/16"]
    EC2_1["EC2 instance<br/>SSM Agent"]
    DNS_1["VPC Resolver<br/>forwarding rules"]
    OUT_1["Route 53 Resolver<br/>outbound endpoint<br/>2 AZs"]
    EC2_1 <--> DNS_1
    DNS_1 --> OUT_1
  end

  subgraph S2["Spoke 2 VPC - 10.2.0.0/16"]
    EC2_2["EC2 instance<br/>SSM Agent"]
    DNS_2["VPC Resolver<br/>forwarding rules"]
    OUT_2["Route 53 Resolver<br/>outbound endpoint<br/>2 AZs"]
    EC2_2 <--> DNS_2
    DNS_2 --> OUT_2
  end

  subgraph HUB["Hub VPC - 10.0.0.0/16"]
    IN["Route 53 Resolver<br/>inbound endpoint<br/>2 AZs"]
    HUB_DNS["Hub VPC Resolver<br/>interface endpoint private DNS"]
    VPCE["Interface endpoint ENIs<br/>S3 | SSM | ssmmessages | ec2messages<br/>Endpoint SG allows TCP 443 from spokes"]
    IN <--> HUB_DNS
    HUB_DNS -. "Private DNS answers use these ENI IPs" .-> VPCE
  end

  OUT_1 <-->|"DNS queries and answers - UDP/TCP 53 over peering"| IN
  OUT_2 <-->|"DNS queries and answers - UDP/TCP 53 over peering"| IN
  EC2_1 -->|"HTTPS - TCP 443 over peering"| VPCE
  EC2_2 -->|"HTTPS - TCP 443 over peering"| VPCE
```

## Cross-VPC DNS resolution

### Why Route 53 Resolver is needed

All four interface endpoints set `private_dns_enabled = true`. AWS makes the
standard service hostnames resolve to the endpoint ENI private IPs inside the
Hub VPC. That private DNS view is not automatically shared with the spokes:
VPC peering provides IP routing, but does not share VPC DNS records.

Without DNS forwarding, a spoke can resolve a hostname such as
`ssm.ap-southeast-1.amazonaws.com` to a public AWS address, or fail to resolve
it to the Hub endpoint. These spokes have no NAT gateways or default internet
route, so they cannot reach a public address. That can prevent the SSM Agent
from downloading its package from S3 and connecting to SSM, resulting in
`TargetNotConnected`.

### How this configuration resolves names

The Resolver endpoints and rules in `dns.tf` forward the needed DNS queries
from each spoke to the Hub, where the endpoint private DNS records are
available:

```text
Spoke EC2 instance
  -> spoke VPC Resolver rule
  -> spoke outbound Resolver endpoint
  -> VPC peering (DNS over UDP/TCP 53)
  -> Hub inbound Resolver endpoint
  -> Hub VPC private DNS for the interface endpoint
  <- Hub endpoint ENI private IP

Spoke EC2 instance
  -> VPC peering (HTTPS over TCP 443)
  -> Hub interface endpoint ENI
```

Specifically, `dns.tf` creates one inbound Resolver endpoint in two Hub
subnets, and one outbound Resolver endpoint in two private subnets in each
spoke. It creates forwarding rules associated with each spoke for
`s3.ap-southeast-1.amazonaws.com`, `ssm.ap-southeast-1.amazonaws.com`,
`ssmmessages.ap-southeast-1.amazonaws.com`, and
`ec2messages.ap-southeast-1.amazonaws.com`. Spoke outbound security groups
allow DNS over UDP and TCP port 53 to the Hub CIDR; the Hub inbound endpoint's
security group allows those protocols from the spoke CIDRs. The existing VPC
peering routes provide the network path.

Once DNS returns the private endpoint IPs, the spoke instances connect to them
over TCP 443. The interface endpoint security group allows HTTPS from both
spoke CIDRs.

The S3 endpoint sets
`private_dns_only_for_inbound_resolver_endpoint = false`. This avoids the
Gateway endpoint prerequisite for S3's inbound-resolver-only private DNS mode;
S3's standard private DNS name is used with the interface endpoint.

Route 53 Resolver endpoints are billed per endpoint IP address-hour, with
additional charges for DNS queries. This configuration creates one two-AZ
inbound endpoint in the Hub and one two-AZ outbound endpoint in each spoke.

This follows AWS's documented VPC-to-VPC forwarding pattern: a Resolver
outbound endpoint forwards selected DNS queries to an inbound Resolver
endpoint in a reachable network. AWS's guide explicitly includes another
peered VPC as a reachable network:
[Resolving DNS queries between VPCs and your network](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resolver-overview-DSN-queries-to-vpc.html).

## Folder structure

This repository uses a single Terraform root module. The Packer image build is
kept in its own directory:

| Path | Purpose |
|---|---|
| `ami/` | Packer template and variables for the custom Ubuntu AMI |
| `templates/install-ssm-agent.sh.tpl` | EC2 user-data script that installs the SSM Agent |
| `vpc.tf` | Hub and spoke VPCs, VPC peering, and peering routes |
| `endpoints.tf` | Hub endpoint security group and interface endpoints |
| `dns.tf` | Route 53 Resolver endpoints, security groups, forwarding rules, and associations |
| `compute.tf` | IAM role, spoke security groups, and EC2 instances |
| `outputs.tf` | Instance IDs, Session Manager commands, and endpoint IDs |
| `variables.tf` | Region, CIDRs, subnet, and compute variables |

## Build and deploy

Configure AWS credentials with permissions to create the listed resources.
Build the AMI first in `ap-southeast-1`; Terraform looks up an AMI owned by your
account and tagged `hub-spoke-demo-ubuntu-no-ssm-agent`.

```bash
cd ami
packer init .
packer validate -var-file="variables.pkrvars.hcl" .
packer build -var-file="variables.pkrvars.hcl" .
cd ..

terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

The Terraform files are one root module, so deploy them together from the
repository root. Review the plan before applying.

## Destroy infrastructure

From the repository root, review the destroy plan and then remove all
infrastructure managed by this Terraform state:

```bash
terraform plan -destroy
terraform destroy
```

This removes the VPCs, peering connections, EC2 instances, interface endpoints,
Route 53 Resolver resources, and related Terraform-managed resources. The AMI
and snapshot created separately by Packer are not managed by Terraform and
will remain; remove them separately if you no longer need them.

## Connect with Session Manager

After deployment, Terraform outputs the instance IDs and corresponding
Session Manager commands:

```bash
terraform output instance_ids
terraform output session_manager_commands
```

These commands are read from Terraform state. They do not verify that an
instance is registered with SSM or connected; `terraform output` can succeed
while `aws ssm start-session` still fails.

Or connect directly with an instance ID:

```bash
aws ssm start-session \
  --target <instance-id> \
  --region ap-southeast-1
```

The caller also needs IAM permission for `ssm:StartSession`, and the instance
must appear as a managed node in Systems Manager.

### `TargetNotConnected` error

If `aws ssm start-session` returns an error such as:

```text
An error occurred (TargetNotConnected) when calling the StartSession operation:
i-0123456789abcdef0 is not connected.
```

The CLI reached the SSM API, but the target instance does not currently have an
active connection to Systems Manager. The instance ID and command can be
correct; this error is about the managed instance's connection, not the
Terraform output.

This is expected if the SSM Agent is missing, stopped, or cannot reach its
service endpoints. In this project, the custom AMI has the agent removed and
user data must download it from S3. Check that the Route 53 Resolver endpoints
and forwarding rules are available, that the spoke DNS security groups permit
queries to the Hub inbound endpoint, and that the S3 download and SSM service
connections can use the private endpoint addresses.

## Testing and verification

Run the following checks from a Spoke EC2 instance after connecting with
Session Manager.

### 1. Verify private DNS resolution

```bash
nslookup ssm.ap-southeast-1.amazonaws.com
nslookup ssmmessages.ap-southeast-1.amazonaws.com
nslookup ec2messages.ap-southeast-1.amazonaws.com
nslookup s3.ap-southeast-1.amazonaws.com
```

The answers should contain private IP addresses for the interface endpoint
ENIs in the Hub VPC (`10.0.x.x`).

### 2. Verify SSM Agent connections

```bash
sudo ss -tnp state established '( dport = :443 )'
```

The SSM Agent should have established HTTPS connections to the Hub endpoint
private IP addresses.

### 3. Verify SSM Agent installation

On Spoke 1, check the user-data log and agent status:

```bash
sudo cat /var/log/user-data.log
sudo systemctl status amazon-ssm-agent
sudo tail -f /var/log/amazon/ssm/amazon-ssm-agent.log
```

The user-data template redirects its output to `/var/log/user-data.log`.

### 4. Test the S3 download

```bash
curl -v --fail \
  https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/debian_amd64/amazon-ssm-agent.deb \
  -o /tmp/amazon-ssm-agent.deb
```

The download should succeed and connect to a private Hub endpoint IP. You can
also test the virtual-hosted-style S3 URL:

```bash
curl -v --fail \
  https://amazon-ssm-ap-southeast-1.s3.ap-southeast-1.amazonaws.com/latest/debian_amd64/amazon-ssm-agent.deb \
  -o /tmp/amazon-ssm-agent.deb
```

### 5. Verify there is no public internet egress

```bash
curl -I --connect-timeout 5 --max-time 10 https://www.google.com
```

This request is expected to fail because the spoke private subnets have no NAT
gateway or default internet route.

