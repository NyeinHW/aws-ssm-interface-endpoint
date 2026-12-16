<<<<<<< Updated upstream
# aws-ssm-interface-endpoint
=======
# aws-ssm-interface-endpoint

This project deploys one private Hub-and-Spoke environment in each of
Singapore, Japan, and Ireland. Each region has one Hub, one Spoke VPC, and one
EC2 instance. Every Hub provides regional Systems Manager endpoints;
Singapore also provides the shared S3 interface endpoint.

## Architecture

| Region | AWS Region | Hub CIDR | Spoke VPC CIDR | EC2 AMI |
|---|---|---|---|---|
| Singapore | `ap-southeast-1` | `10.0.0.0/16` | `10.1.0.0/16` | Custom Ubuntu AMI; installs SSM Agent at boot |
| Japan (Tokyo) | `ap-northeast-1` | `10.10.0.0/16` | `10.11.0.0/16` | Amazon Linux 2023 |
| Ireland | `eu-west-1` | `10.20.0.0/16` | `10.21.0.0/16` | Amazon Linux 2023 |

Each VPC has two private subnets in separate Availability Zones. There are no
public IPs, NAT gateways, or internet routes.

```mermaid
flowchart LR
  subgraph SG["Singapore - ap-southeast-1"]
    SG_HUB["Hub 10.0.0.0/16<br/>SSM endpoints + shared S3 endpoint"]
    SG_SPOKE["Spoke 10.1.0.0/16<br/>Custom Ubuntu EC2"]
    SG_SPOKE -->|"regional SSM"| SG_HUB
  end

  subgraph JP["Japan / Tokyo - ap-northeast-1"]
    JP_HUB["Hub 10.10.0.0/16<br/>SSM endpoints"]
    JP_SPOKE["Spoke 10.11.0.0/16<br/>Amazon Linux 2023 EC2"]
    JP_SPOKE -->|"regional SSM"| JP_HUB
  end

  subgraph IE["Ireland - eu-west-1"]
    IE_HUB["Hub 10.20.0.0/16<br/>SSM endpoints"]
    IE_SPOKE["Spoke 10.21.0.0/16<br/>Amazon Linux 2023 EC2"]
    IE_SPOKE -->|"regional SSM"| IE_HUB
  end

  SG_HUB <-->|"direct cross-region peering"| JP_SPOKE
  SG_HUB <-->|"direct cross-region peering"| IE_SPOKE
  SG_SPOKE -->|"Singapore S3 endpoint"| SG_HUB
  JP_SPOKE -->|"Singapore S3 endpoint"| SG_HUB
  IE_SPOKE -->|"Singapore S3 endpoint"| SG_HUB
```

Each instance uses its regional Hub for SSM. The Japan and Ireland Spokes also
peer directly with the Singapore Hub to reach its S3 endpoint. VPC peering is
not transitive, so they cannot reach Singapore through their local Hubs.

## DNS and endpoint design

All interface endpoints set `private_dns_enabled = false`.

- Each Hub has `ssm`, `ssmmessages`, and `ec2messages` interface endpoints.
- Three Route 53 private hosted zones per region provide regional SSM records.
  Each is associated with that region's Hub and Spoke and resolves to the
  private endpoint ENI addresses in the Hub.
- Singapore has the only S3 interface endpoint. Its private hosted zone for
  `s3.ap-southeast-1.amazonaws.com` is associated with the Singapore Hub and
  all three Spokes. Apex and wildcard A records resolve to the Singapore S3
  endpoint ENIs.
- Endpoint addresses are static: SSM uses `.20`, `ssmmessages` uses `.30`,
  `ec2messages` uses `.40`, and the Singapore S3 endpoint uses `.10` in each
  Hub private subnet.

The Singapore custom Ubuntu AMI has no SSM Agent. On first boot its instance
downloads the agent package from the Singapore S3 bucket through the private
hosted zone, then registers with the Singapore SSM endpoint. Japan and Ireland
use Amazon Linux 2023, which includes the SSM Agent.

## Security groups and internet access

The Spoke EC2 security groups have no inbound rules. Their outbound rules allow
only TCP 443 to the required Hub CIDRs: the local Hub in each region and the
Singapore Hub for the shared S3 endpoint. The SSM endpoint security groups
allow inbound TCP 443 only from their local Spoke CIDR; the Singapore S3
endpoint allows it only from the three Spoke CIDRs. These instance and
endpoint ingress rules follow least-access for the intended traffic.

The endpoint security groups currently allow all outbound traffic. This does
not give the instances internet access: the private subnets have no Internet
Gateway, NAT gateway, or default internet route, and the instance security
groups restrict their egress to the Hub CIDRs.

The earlier DNS issue was solved on branch
`ssm-interface-with-dns-enabled-true` using Route 53 Resolver forwarding. This
architecture uses private hosted zones instead. See the AWS
[Route 53 Resolver documentation](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resolver-overview-DSN-queries-to-vpc.html)
for the Resolver approach.

## Repository layout

| Path | Purpose |
|---|---|
| `provider.tf` | Regional AWS provider aliases |
| `singapore.tf` | Singapore Hub and Spoke VPCs, routes, SSM/S3 endpoints, and private DNS |
| `japan.tf`, `ireland.tf` | Each region's Hub and Spoke VPCs, routes, SSM endpoints, and private DNS |
| `cross_region_peering.tf` | Direct Singapore-to-Japan/Ireland peering connections and routes |
| `route53_associations.tf` | SSM and shared Singapore S3 private zone associations |
| `compute.tf` | The three private Spoke EC2 instances |
| `iam.tf` | Shared EC2 role and instance profile for SSM |
| `ami/` | Packer template for the custom Singapore Ubuntu AMI |
| `templates/install-ssm-agent.sh.tpl` | Singapore instance first-boot install script |

## How to follow the configuration

There are no custom Terraform modules. The regional files contain the actual
resources, so `japan.tf` shows exactly what Terraform creates in Tokyo:

1. The regional files define the Hub and one Spoke VPC, their subnets and route
   tables, local peering, security groups, SSM endpoints, and regional DNS.
2. `cross_region_peering.tf` defines two direct connections from the
   Singapore Hub: one to the Japan Spoke and one to the Ireland Spoke. These
   routes provide access to the shared Singapore S3 endpoint.
3. `route53_associations.tf` associates the regional SSM zones with their
   Spokes and shares Singapore's S3 zone with all three Spokes.
4. `compute.tf` creates one EC2 instance in each Spoke.

## Build and deploy

Configure AWS credentials outside Terraform using the AWS SDK credential
chain, such as environment variables, an attached role, or your default
credentials file. The credentials must be authorized in all three regions.

| Provider alias | Region |
|---|---|
| `aws.sg` | `ap-southeast-1` |
| `aws.jp` | `ap-northeast-1` |
| `aws.ie` | `eu-west-1` |

Packer builds one custom Ubuntu AMI in Singapore using one temporary builder
EC2. Build it before planning or deploying:

```bash
cd ami
packer init .
packer validate -var-file="variables.pkrvars.hcl" .
packer build -var-file="variables.pkrvars.hcl" .
cd ..
```

The AMI is tagged `hub-spoke-demo-ubuntu-no-ssm-agent` and is used only by the
Singapore instance. Japan and Ireland use the latest Amazon Linux 2023 AMI
from AWS's regional SSM public parameter.

Initialize, review the plan, and apply:

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

Review the plan before applying. This configuration creates resources in
Singapore, Japan, and Ireland. This version defines resources directly instead
of through custom modules. If an earlier version was applied, resource
addresses may differ; back up the state and inspect the plan for unexpected
replacements or destroys before applying.

## Connect via Session Manager

Get the instance IDs:

```bash
terraform output -json instance_ids
```

Use the instance's region and AWS CLI profile. This example connects to the
Tokyo Spoke:

```bash
aws ssm start-session \
  --target "YOUR_TOKYO_SPOKE_INSTANCE_ID" \
  --profile jp-admin \
  --region ap-northeast-1
```

The profile is selected by the AWS CLI on your machine; Terraform does not set
it. The caller also needs permission to start a Session Manager session.

## Testing and Verification

### 1. Verify Private DNS Resolution

Run from a Spoke. Set `region` to the instance's region; keep the S3 hostname
in Singapore:

```bash
region=ap-northeast-1
getent ahostsv4 "ssm.${region}.amazonaws.com"
getent ahostsv4 "ssmmessages.${region}.amazonaws.com"
getent ahostsv4 "ec2messages.${region}.amazonaws.com"
getent ahostsv4 s3.ap-southeast-1.amazonaws.com
```

From Tokyo, SSM names should resolve to private addresses in the Tokyo Hub
(`10.10.0.0/16`), and the S3 name to private addresses in the Singapore Hub
(`10.0.0.0/16`). From Ireland, SSM addresses should be in the Ireland Hub
(`10.20.0.0/16`).

### 2. Verify SSM Agent Connections

Check established HTTPS connections from the instance:

```bash
sudo ss -tnp state established '( dport = :443 )'
```

Verify that the SSM Agent and Session Manager workers connect to endpoints in
the instance's regional Hub.

### 3. Verify SSM Agent Installation

On the Singapore Spoke, verify the first-boot download and agent startup:

```bash
sudo cat /var/log/user-data.log
sudo systemctl status amazon-ssm-agent
sudo tail -f /var/log/amazon/ssm/amazon-ssm-agent.log
```

### 4. Test S3 Download

Test the path-style S3 URL:

```bash
curl -v --fail \
  https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/debian_amd64/amazon-ssm-agent.deb \
  -o /tmp/amazon-ssm-agent.deb
```

Test the virtual-hosted-style bucket URL too:

```bash
curl -v --fail \
  https://amazon-ssm-ap-southeast-1.s3.ap-southeast-1.amazonaws.com/latest/debian_amd64/amazon-ssm-agent.deb \
  -o /tmp/amazon-ssm-agent.deb
```

From a Tokyo or Ireland Spoke, verify the Singapore endpoint over IPv4:

```bash
curl -4 --fail --range 0-0 --output /dev/null --write-out '%{remote_ip} %{http_code}\n' \
  https://s3.ap-southeast-1.amazonaws.com/amazon-ssm-ap-southeast-1/latest/debian_amd64/amazon-ssm-agent.deb
```

Expect HTTP `206` from a private IPv4 address in the Singapore Hub.

### 5. Verify No Internet Connectivity

From any Spoke:

```bash
curl -I --connect-timeout 5 --max-time 10 https://www.google.com
```

The connection should fail because there is no configured internet path.

## Destroy infrastructure

Review and destroy all Terraform-managed resources from the repository root:

```bash
terraform plan -destroy
terraform destroy
```

The Packer AMI and its snapshots are not managed by Terraform and remain after
destroy; remove them separately if they are no longer needed.
>>>>>>> Stashed changes
