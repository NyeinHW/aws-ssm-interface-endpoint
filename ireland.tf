# Ireland resources: Hub, one Spoke, local routing, and regional SSM endpoints.
data "aws_availability_zones" "ie" {
  provider = aws.ie
  state    = "available"
}

data "aws_ssm_parameter" "ie_amazon_linux_2023_ami" {
  provider = aws.ie
  name     = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Ireland Hub VPC and its two private subnets.
resource "aws_vpc" "ie_hub" {
  provider             = aws.ie
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "ie_hub"
  }
}

resource "aws_subnet" "ie_hub_az1" {
  provider                = aws.ie
  vpc_id                  = aws_vpc.ie_hub.id
  cidr_block              = "10.20.1.0/24"
  availability_zone       = data.aws_availability_zones.ie.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "ie_hub_private_az1"
  }
}

resource "aws_subnet" "ie_hub_az2" {
  provider                = aws.ie
  vpc_id                  = aws_vpc.ie_hub.id
  cidr_block              = "10.20.2.0/24"
  availability_zone       = data.aws_availability_zones.ie.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "ie_hub_private_az2"
  }
}

resource "aws_route_table" "ie_hub" {
  provider = aws.ie
  vpc_id   = aws_vpc.ie_hub.id

  tags = {
    Name = "ie_hub_private"
  }
}

resource "aws_route_table_association" "ie_hub_az1" {
  provider       = aws.ie
  subnet_id      = aws_subnet.ie_hub_az1.id
  route_table_id = aws_route_table.ie_hub.id
}

resource "aws_route_table_association" "ie_hub_az2" {
  provider       = aws.ie
  subnet_id      = aws_subnet.ie_hub_az2.id
  route_table_id = aws_route_table.ie_hub.id
}

# Ireland Spoke VPC and its two private subnets.
resource "aws_vpc" "ie_spoke" {
  provider             = aws.ie
  cidr_block           = "10.21.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "ie_spoke"
  }
}

resource "aws_subnet" "ie_spoke_az1" {
  provider                = aws.ie
  vpc_id                  = aws_vpc.ie_spoke.id
  cidr_block              = "10.21.1.0/24"
  availability_zone       = data.aws_availability_zones.ie.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "ie_spoke_private_az1"
  }
}

resource "aws_subnet" "ie_spoke_az2" {
  provider                = aws.ie
  vpc_id                  = aws_vpc.ie_spoke.id
  cidr_block              = "10.21.2.0/24"
  availability_zone       = data.aws_availability_zones.ie.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "ie_spoke_private_az2"
  }
}

resource "aws_route_table" "ie_spoke" {
  provider = aws.ie
  vpc_id   = aws_vpc.ie_spoke.id

  tags = {
    Name = "ie_spoke_private"
  }
}

resource "aws_route_table_association" "ie_spoke_az1" {
  provider       = aws.ie
  subnet_id      = aws_subnet.ie_spoke_az1.id
  route_table_id = aws_route_table.ie_spoke.id
}

resource "aws_route_table_association" "ie_spoke_az2" {
  provider       = aws.ie
  subnet_id      = aws_subnet.ie_spoke_az2.id
  route_table_id = aws_route_table.ie_spoke.id
}

# Local VPC peering gives the Spoke a route to Ireland's SSM endpoints.
resource "aws_vpc_peering_connection" "ie_hub_to_spoke" {
  provider    = aws.ie
  vpc_id      = aws_vpc.ie_hub.id
  peer_vpc_id = aws_vpc.ie_spoke.id
  auto_accept = true

  tags = {
    Name = "ie_hub_to_spoke"
  }
}

resource "aws_route" "ie_hub_to_spoke" {
  provider                  = aws.ie
  route_table_id            = aws_route_table.ie_hub.id
  destination_cidr_block    = "10.21.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.ie_hub_to_spoke.id
}

resource "aws_route" "ie_spoke_to_hub" {
  provider                  = aws.ie
  route_table_id            = aws_route_table.ie_spoke.id
  destination_cidr_block    = "10.20.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.ie_hub_to_spoke.id
}

# Ireland instance traffic is limited to HTTPS toward its local Hub and Singapore.
resource "aws_security_group" "ie_spoke_instance" {
  provider    = aws.ie
  name        = "ie_spoke_instance"
  description = "HTTPS egress to the Ireland and Singapore Hubs"
  vpc_id      = aws_vpc.ie_spoke.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.20.0.0/16", "10.0.0.0/16"]
  }

  tags = {
    Name = "ie_spoke_instance"
  }
}

resource "aws_security_group" "ie_hub_ssm_endpoints" {
  provider    = aws.ie
  name        = "ie_hub_ssm_endpoints"
  description = "Allow HTTPS from the Ireland Spoke to SSM endpoints"
  vpc_id      = aws_vpc.ie_hub.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.21.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "ie_hub_ssm_endpoints"
  }
}

# Each regional SSM endpoint gets one fixed private IP in each Hub subnet.
resource "aws_vpc_endpoint" "ie_ssm" {
  provider            = aws.ie
  for_each            = local.ssm_endpoint_ip_offsets
  vpc_id              = aws_vpc.ie_hub.id
  service_name        = "com.amazonaws.eu-west-1.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.ie_hub_az1.id, aws_subnet.ie_hub_az2.id]
  security_group_ids  = [aws_security_group.ie_hub_ssm_endpoints.id]
  private_dns_enabled = false

  dynamic "subnet_configuration" {
    for_each = {
      az1 = {
        subnet_id = aws_subnet.ie_hub_az1.id
        ipv4      = cidrhost("10.20.1.0/24", each.value)
      }
      az2 = {
        subnet_id = aws_subnet.ie_hub_az2.id
        ipv4      = cidrhost("10.20.2.0/24", each.value)
      }
    }

    content {
      subnet_id = subnet_configuration.value.subnet_id
      ipv4      = subnet_configuration.value.ipv4
    }
  }

  tags = {
    Name = "ie_hub_${each.key}_endpoint"
  }
}

# Private records make the normal regional SSM hostnames resolve to Hub ENIs.
resource "aws_route53_zone" "ie_ssm" {
  provider = aws.ie
  for_each = local.ssm_endpoint_ip_offsets
  name     = "${each.key}.eu-west-1.amazonaws.com"

  vpc {
    vpc_id = aws_vpc.ie_hub.id
  }

  comment = "Private ${each.key} DNS for Ireland"

  tags = {
    Name = "ie_${each.key}_private_zone"
  }
}

resource "aws_route53_record" "ie_ssm" {
  provider = aws.ie
  for_each = local.ssm_endpoint_ip_offsets

  zone_id = aws_route53_zone.ie_ssm[each.key].zone_id
  name    = "${each.key}.eu-west-1.amazonaws.com"
  type    = "A"
  ttl     = 60
  records = [
    cidrhost("10.20.1.0/24", each.value),
    cidrhost("10.20.2.0/24", each.value),
  ]

  depends_on = [aws_vpc_endpoint.ie_ssm]
}
