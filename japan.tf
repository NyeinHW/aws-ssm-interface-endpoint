# Japan resources: Hub, one Spoke, local routing, and regional SSM endpoints.
data "aws_availability_zones" "jp" {
  provider = aws.jp
  state    = "available"
}

data "aws_ssm_parameter" "jp_amazon_linux_2023_ami" {
  provider = aws.jp
  name     = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Japan Hub VPC and its two private subnets.
resource "aws_vpc" "jp_hub" {
  provider             = aws.jp
  cidr_block           = "10.10.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "jp_hub"
  }
}

resource "aws_subnet" "jp_hub_az1" {
  provider                = aws.jp
  vpc_id                  = aws_vpc.jp_hub.id
  cidr_block              = "10.10.1.0/24"
  availability_zone       = data.aws_availability_zones.jp.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "jp_hub_private_az1"
  }
}

resource "aws_subnet" "jp_hub_az2" {
  provider                = aws.jp
  vpc_id                  = aws_vpc.jp_hub.id
  cidr_block              = "10.10.2.0/24"
  availability_zone       = data.aws_availability_zones.jp.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "jp_hub_private_az2"
  }
}

resource "aws_route_table" "jp_hub" {
  provider = aws.jp
  vpc_id   = aws_vpc.jp_hub.id

  tags = {
    Name = "jp_hub_private"
  }
}

resource "aws_route_table_association" "jp_hub_az1" {
  provider       = aws.jp
  subnet_id      = aws_subnet.jp_hub_az1.id
  route_table_id = aws_route_table.jp_hub.id
}

resource "aws_route_table_association" "jp_hub_az2" {
  provider       = aws.jp
  subnet_id      = aws_subnet.jp_hub_az2.id
  route_table_id = aws_route_table.jp_hub.id
}

# Japan Spoke VPC and its two private subnets.
resource "aws_vpc" "jp_spoke" {
  provider             = aws.jp
  cidr_block           = "10.11.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "jp_spoke"
  }
}

resource "aws_subnet" "jp_spoke_az1" {
  provider                = aws.jp
  vpc_id                  = aws_vpc.jp_spoke.id
  cidr_block              = "10.11.1.0/24"
  availability_zone       = data.aws_availability_zones.jp.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "jp_spoke_private_az1"
  }
}

resource "aws_subnet" "jp_spoke_az2" {
  provider                = aws.jp
  vpc_id                  = aws_vpc.jp_spoke.id
  cidr_block              = "10.11.2.0/24"
  availability_zone       = data.aws_availability_zones.jp.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "jp_spoke_private_az2"
  }
}

resource "aws_route_table" "jp_spoke" {
  provider = aws.jp
  vpc_id   = aws_vpc.jp_spoke.id

  tags = {
    Name = "jp_spoke_private"
  }
}

resource "aws_route_table_association" "jp_spoke_az1" {
  provider       = aws.jp
  subnet_id      = aws_subnet.jp_spoke_az1.id
  route_table_id = aws_route_table.jp_spoke.id
}

resource "aws_route_table_association" "jp_spoke_az2" {
  provider       = aws.jp
  subnet_id      = aws_subnet.jp_spoke_az2.id
  route_table_id = aws_route_table.jp_spoke.id
}

# Local VPC peering gives the Spoke a route to Japan's SSM endpoints.
resource "aws_vpc_peering_connection" "jp_hub_to_spoke" {
  provider    = aws.jp
  vpc_id      = aws_vpc.jp_hub.id
  peer_vpc_id = aws_vpc.jp_spoke.id
  auto_accept = true

  tags = {
    Name = "jp_hub_to_spoke"
  }
}

resource "aws_route" "jp_hub_to_spoke" {
  provider                  = aws.jp
  route_table_id            = aws_route_table.jp_hub.id
  destination_cidr_block    = "10.11.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.jp_hub_to_spoke.id
}

resource "aws_route" "jp_spoke_to_hub" {
  provider                  = aws.jp
  route_table_id            = aws_route_table.jp_spoke.id
  destination_cidr_block    = "10.10.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.jp_hub_to_spoke.id
}

# Japan instance traffic is limited to HTTPS toward its local Hub and Singapore.
resource "aws_security_group" "jp_spoke_instance" {
  provider    = aws.jp
  name        = "jp_spoke_instance"
  description = "HTTPS egress to the Japan and Singapore Hubs"
  vpc_id      = aws_vpc.jp_spoke.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.10.0.0/16", "10.0.0.0/16"]
  }

  tags = {
    Name = "jp_spoke_instance"
  }
}

resource "aws_security_group" "jp_hub_ssm_endpoints" {
  provider    = aws.jp
  name        = "jp_hub_ssm_endpoints"
  description = "Allow HTTPS from the Japan Spoke to SSM endpoints"
  vpc_id      = aws_vpc.jp_hub.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.11.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "jp_hub_ssm_endpoints"
  }
}

# Each regional SSM endpoint gets one fixed private IP in each Hub subnet.
resource "aws_vpc_endpoint" "jp_ssm" {
  provider            = aws.jp
  for_each            = local.ssm_endpoint_ip_offsets
  vpc_id              = aws_vpc.jp_hub.id
  service_name        = "com.amazonaws.ap-northeast-1.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.jp_hub_az1.id, aws_subnet.jp_hub_az2.id]
  security_group_ids  = [aws_security_group.jp_hub_ssm_endpoints.id]
  private_dns_enabled = false

  dynamic "subnet_configuration" {
    for_each = {
      az1 = {
        subnet_id = aws_subnet.jp_hub_az1.id
        ipv4      = cidrhost("10.10.1.0/24", each.value)
      }
      az2 = {
        subnet_id = aws_subnet.jp_hub_az2.id
        ipv4      = cidrhost("10.10.2.0/24", each.value)
      }
    }

    content {
      subnet_id = subnet_configuration.value.subnet_id
      ipv4      = subnet_configuration.value.ipv4
    }
  }

  tags = {
    Name = "jp_hub_${each.key}_endpoint"
  }
}

# Private records make the normal regional SSM hostnames resolve to Hub ENIs.
resource "aws_route53_zone" "jp_ssm" {
  provider = aws.jp
  for_each = local.ssm_endpoint_ip_offsets
  name     = "${each.key}.ap-northeast-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.jp_hub.id
  }

  comment = "Private ${each.key} DNS for Japan"

  tags = {
    Name = "jp_${each.key}_private_zone"
  }
}

resource "aws_route53_record" "jp_ssm" {
  provider = aws.jp
  for_each = local.ssm_endpoint_ip_offsets

  zone_id = aws_route53_zone.jp_ssm[each.key].zone_id
  name    = "${each.key}.ap-northeast-1.amazonaws.com"
  type    = "A"
  ttl     = 60
  records = [
    cidrhost("10.10.1.0/24", each.value),
    cidrhost("10.10.2.0/24", each.value),
  ]

  depends_on = [aws_vpc_endpoint.jp_ssm]
}
