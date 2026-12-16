# Singapore resources: Hub, one Spoke, local routing, SSM endpoints, and shared S3.
data "aws_availability_zones" "sg" {
  provider = aws.sg
  state    = "available"
}

data "aws_ami" "sg_custom_ubuntu" {
  provider    = aws.sg
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "tag:Name"
    values = [var.ami_tag_name]
  }
}

# Hub VPC and its two private subnets.
resource "aws_vpc" "sg_hub" {
  provider             = aws.sg
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "sg_hub"
  }
}

resource "aws_subnet" "sg_hub_az1" {
  provider                = aws.sg
  vpc_id                  = aws_vpc.sg_hub.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.sg.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "sg_hub_private_az1"
  }
}

resource "aws_subnet" "sg_hub_az2" {
  provider                = aws.sg
  vpc_id                  = aws_vpc.sg_hub.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = data.aws_availability_zones.sg.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "sg_hub_private_az2"
  }
}

resource "aws_route_table" "sg_hub" {
  provider = aws.sg
  vpc_id   = aws_vpc.sg_hub.id

  tags = {
    Name = "sg_hub_private"
  }
}

resource "aws_route_table_association" "sg_hub_az1" {
  provider       = aws.sg
  subnet_id      = aws_subnet.sg_hub_az1.id
  route_table_id = aws_route_table.sg_hub.id
}

resource "aws_route_table_association" "sg_hub_az2" {
  provider       = aws.sg
  subnet_id      = aws_subnet.sg_hub_az2.id
  route_table_id = aws_route_table.sg_hub.id
}

# Singapore Spoke VPC and its two private subnets.
resource "aws_vpc" "sg_spoke" {
  provider             = aws.sg
  cidr_block           = "10.1.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "sg_spoke"
  }
}

resource "aws_subnet" "sg_spoke_az1" {
  provider                = aws.sg
  vpc_id                  = aws_vpc.sg_spoke.id
  cidr_block              = "10.1.1.0/24"
  availability_zone       = data.aws_availability_zones.sg.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "sg_spoke_private_az1"
  }
}

resource "aws_subnet" "sg_spoke_az2" {
  provider                = aws.sg
  vpc_id                  = aws_vpc.sg_spoke.id
  cidr_block              = "10.1.2.0/24"
  availability_zone       = data.aws_availability_zones.sg.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "sg_spoke_private_az2"
  }
}

resource "aws_route_table" "sg_spoke" {
  provider = aws.sg
  vpc_id   = aws_vpc.sg_spoke.id

  tags = {
    Name = "sg_spoke_private"
  }
}

resource "aws_route_table_association" "sg_spoke_az1" {
  provider       = aws.sg
  subnet_id      = aws_subnet.sg_spoke_az1.id
  route_table_id = aws_route_table.sg_spoke.id
}

resource "aws_route_table_association" "sg_spoke_az2" {
  provider       = aws.sg
  subnet_id      = aws_subnet.sg_spoke_az2.id
  route_table_id = aws_route_table.sg_spoke.id
}

# Local VPC peering lets the Spoke reach the Singapore Hub endpoints.
resource "aws_vpc_peering_connection" "sg_hub_to_spoke" {
  provider    = aws.sg
  vpc_id      = aws_vpc.sg_hub.id
  peer_vpc_id = aws_vpc.sg_spoke.id
  auto_accept = true

  tags = {
    Name = "sg_hub_to_spoke"
  }
}

resource "aws_route" "sg_hub_to_spoke" {
  provider                  = aws.sg
  route_table_id            = aws_route_table.sg_hub.id
  destination_cidr_block    = "10.1.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke.id
}

resource "aws_route" "sg_spoke_to_hub" {
  provider                  = aws.sg
  route_table_id            = aws_route_table.sg_spoke.id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.sg_hub_to_spoke.id
}

# The Spoke may send HTTPS only to its Hub, where the private endpoints live.
resource "aws_security_group" "sg_spoke_instance" {
  provider    = aws.sg
  name        = "sg_spoke_instance"
  description = "HTTPS egress to the Singapore Hub"
  vpc_id      = aws_vpc.sg_spoke.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  tags = {
    Name = "sg_spoke_instance"
  }
}

# SSM interface endpoints use fixed private IPs in both Hub subnets.
resource "aws_security_group" "sg_hub_ssm_endpoints" {
  provider    = aws.sg
  name        = "sg_hub_ssm_endpoints"
  description = "Allow HTTPS from the Singapore Spoke to SSM endpoints"
  vpc_id      = aws_vpc.sg_hub.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.1.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "sg_hub_ssm_endpoints"
  }
}

resource "aws_vpc_endpoint" "sg_ssm" {
  provider            = aws.sg
  for_each            = local.ssm_endpoint_ip_offsets
  vpc_id              = aws_vpc.sg_hub.id
  service_name        = "com.amazonaws.ap-southeast-1.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.sg_hub_az1.id, aws_subnet.sg_hub_az2.id]
  security_group_ids  = [aws_security_group.sg_hub_ssm_endpoints.id]
  private_dns_enabled = false

  dynamic "subnet_configuration" {
    for_each = {
      az1 = {
        subnet_id = aws_subnet.sg_hub_az1.id
        ipv4      = cidrhost("10.0.1.0/24", each.value)
      }
      az2 = {
        subnet_id = aws_subnet.sg_hub_az2.id
        ipv4      = cidrhost("10.0.2.0/24", each.value)
      }
    }

    content {
      subnet_id = subnet_configuration.value.subnet_id
      ipv4      = subnet_configuration.value.ipv4
    }
  }

  tags = {
    Name = "sg_hub_${each.key}_endpoint"
  }
}

# Singapore also hosts the shared S3 interface endpoint for all three Spokes.
resource "aws_security_group" "sg_hub_s3_endpoint" {
  provider    = aws.sg
  name        = "sg_hub_s3_endpoint"
  description = "Allow HTTPS from all Spokes to the Singapore S3 endpoint"
  vpc_id      = aws_vpc.sg_hub.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = local.s3_consumer_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "sg_hub_s3_endpoint"
  }
}

resource "aws_vpc_endpoint" "sg_s3" {
  provider            = aws.sg
  vpc_id              = aws_vpc.sg_hub.id
  service_name        = "com.amazonaws.ap-southeast-1.s3"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.sg_hub_az1.id, aws_subnet.sg_hub_az2.id]
  security_group_ids  = [aws_security_group.sg_hub_s3_endpoint.id]
  private_dns_enabled = false

  subnet_configuration {
    subnet_id = aws_subnet.sg_hub_az1.id
    ipv4      = cidrhost("10.0.1.0/24", 10)
  }

  subnet_configuration {
    subnet_id = aws_subnet.sg_hub_az2.id
    ipv4      = cidrhost("10.0.2.0/24", 10)
  }

  tags = {
    Name = "sg_hub_s3_endpoint"
  }
}

# Private DNS records point the public SSM hostnames at the Hub endpoint IPs.
resource "aws_route53_zone" "sg_ssm" {
  provider = aws.sg
  for_each = local.ssm_endpoint_ip_offsets
  name     = "${each.key}.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub.id
  }

  comment = "Private ${each.key} DNS for Singapore"

  tags = {
    Name = "sg_${each.key}_private_zone"
  }
}

resource "aws_route53_record" "sg_ssm" {
  provider = aws.sg
  for_each = local.ssm_endpoint_ip_offsets

  zone_id = aws_route53_zone.sg_ssm[each.key].zone_id
  name    = "${each.key}.ap-southeast-1.amazonaws.com"
  type    = "A"
  ttl     = 60
  records = [
    cidrhost("10.0.1.0/24", each.value),
    cidrhost("10.0.2.0/24", each.value),
  ]

  depends_on = [aws_vpc_endpoint.sg_ssm]
}

# The private zone redirects Singapore S3 names to the interface endpoint.
resource "aws_route53_zone" "sg_s3" {
  provider = aws.sg
  name     = "s3.ap-southeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.sg_hub.id
  }

  comment = "Shared private DNS for the Singapore S3 interface endpoint"

  tags = {
    Name = "sg_s3_private_zone"
  }
}

resource "aws_route53_record" "sg_s3" {
  provider = aws.sg

  zone_id = aws_route53_zone.sg_s3.zone_id
  name    = "s3.ap-southeast-1.amazonaws.com"
  type    = "A"
  ttl     = 60
  records = [
    cidrhost("10.0.1.0/24", 10),
    cidrhost("10.0.2.0/24", 10),
  ]

  depends_on = [aws_vpc_endpoint.sg_s3]
}

resource "aws_route53_record" "sg_s3_bucket_wildcard" {
  provider = aws.sg

  zone_id = aws_route53_zone.sg_s3.zone_id
  name    = "*.s3.ap-southeast-1.amazonaws.com"
  type    = "A"
  ttl     = 60
  records = [
    cidrhost("10.0.1.0/24", 10),
    cidrhost("10.0.2.0/24", 10),
  ]

  depends_on = [aws_vpc_endpoint.sg_s3]
}
