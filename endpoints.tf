################################################################################
# hub-spoke-demo: centralized interface endpoints in the hub VPC
################################################################################

resource "aws_security_group" "hub_endpoints" {
  name        = "hub-endpoints-sg"
  description = "Allow HTTPS from the hub and all peered spoke VPCs to the centralized interface endpoints"
  vpc_id      = module.hub_vpc.vpc_id

  tags = {
    Name = "hub-endpoints-sg"
  }
}

locals {
  spoke_cidrs = {
    spoke1 = module.spoke1_vpc.vpc_cidr_block
    spoke2 = module.spoke2_vpc.vpc_cidr_block
  }
}

resource "aws_vpc_security_group_ingress_rule" "hub_https_from_spokes" {
  for_each = local.spoke_cidrs

  security_group_id = aws_security_group.hub_endpoints.id
  cidr_ipv4         = each.value
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "inbound 443 from ${each.key}"
}

################################################################################
#### Interface Endpoints
################################################################################


resource "aws_vpc_endpoint" "s3" {
  vpc_id              = module.hub_vpc.vpc_id
  service_name        = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = module.hub_vpc.private_subnets
  security_group_ids  = [aws_security_group.hub_endpoints.id]
  private_dns_enabled = true

  dns_options {
    private_dns_only_for_inbound_resolver_endpoint = false
  }
  
  tags = {
    Name = "${var.hub_prefix}-s3-endpoint"
  }
}

resource "aws_vpc_endpoint" "ssm" {
  vpc_id              = module.hub_vpc.vpc_id
  service_name        = "com.amazonaws.${var.region}.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = module.hub_vpc.private_subnets
  security_group_ids  = [aws_security_group.hub_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.hub_prefix}-ssm-endpoint"
  }
}

resource "aws_vpc_endpoint" "ssmmessages" {
  vpc_id              = module.hub_vpc.vpc_id
  service_name        = "com.amazonaws.${var.region}.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = module.hub_vpc.private_subnets
  security_group_ids  = [aws_security_group.hub_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.hub_prefix}-ssmmessages-endpoint"
  }
}

resource "aws_vpc_endpoint" "ec2messages" {
  vpc_id              = module.hub_vpc.vpc_id
  service_name        = "com.amazonaws.${var.region}.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = module.hub_vpc.private_subnets
  security_group_ids  = [aws_security_group.hub_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.hub_prefix}-ec2messages-endpoint"
  }
}