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
- Both spoke EC2 instances use the custom Ubuntu AMI built by Packer. The AMI
  has the SSM Agent removed; user data downloads and installs it from S3.
- Both instances use an IAM instance profile with
  `AmazonSSMManagedInstanceCore`.

Cross-VPC DNS configuration is intentionally deferred to the next lab. Until
that is added, the spoke instances may not resolve the centralized endpoints'
service hostnames.

## Why SSM may not be reachable with private DNS enabled

The interface endpoints set `private_dns_enabled = true`. This makes the
standard service DNS names (for example,
`ssm.ap-southeast-1.amazonaws.com`) resolve to the endpoint's private IP
addresses from within the VPC where the endpoint is created: the Hub VPC.

Private DNS does not automatically make those DNS records visible to VPCs
connected through VPC peering. Peering provides IP routing but does not share
the Hub VPC's private DNS records with the spokes. Cross-VPC DNS configuration
is deferred to the next lab. Until then, a spoke may resolve the SSM hostname
to a public address instead of the Hub endpoint's private IP. Since the spokes
have no NAT gateways, the SSM Agent cannot reach that public address and may
not register or maintain its connection.

## S3 interface endpoint DNS option

The S3 interface endpoint sets
`private_dns_only_for_inbound_resolver_endpoint = false`. AWS requires an S3
Gateway endpoint in the same VPC when this option is `true`; this configuration
does not create that Gateway endpoint. The `false` setting avoids that
prerequisite, but it does not solve cross-VPC DNS sharing for the spokes. The
spoke user-data script also downloads the SSM Agent package from S3, so this
download depends on the spokes resolving and reaching the Hub's S3 endpoint.

## Folder structure

This repository uses a single Terraform root module. The Packer image build is
kept in its own directory:

| Path | Purpose |
|---|---|
| `ami/` | Packer template and variables for the custom Ubuntu AMI |
| `templates/install-ssm-agent.sh.tpl` | EC2 user-data script that installs the SSM Agent |
| `vpc.tf` | Hub and spoke VPCs, VPC peering, and peering routes |
| `endpoints.tf` | Hub endpoint security group and interface endpoints |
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
user data must download it from S3. The spokes have no NAT gateways, and the
cross-VPC DNS configuration needed to reach the Hub endpoints is deferred to
the next lab. Until that is configured, SSM access is not expected to work.

## Gateway Endpoint vs Interface Endpoint

| Feature | Gateway endpoint | Interface endpoint |
|---|---|---|
| Access from the same VPC | Yes | Yes |
| Access from peered VPCs | No | Possible with routes, DNS, and security-group rules |
| Cross-account VPC access | No shared endpoint access | Possible, depending on peering or PrivateLink configuration and permissions |
| Cross-region VPC access | No | Depends on service and network configuration; not automatic |
| Route table association | Required | Not required |
| ENI | No | Yes |
| Endpoint security group | Not required | Required |
| Endpoint charges | No endpoint hourly or data-processing charge | Hourly and data-processing charges |

An interface endpoint creates one or more Elastic Network Interfaces (ENIs) in
the selected subnets. Those ENIs provide the private IP addresses that clients
connect to. A gateway endpoint has no ENIs; it uses route-table entries for
supported services such as S3 and DynamoDB.

This project uses interface endpoints in the Hub. Its spokes need VPC peering
routes and security-group permission to reach the Hub endpoint ENIs. Cross-VPC
DNS configuration is deferred to the next lab.
