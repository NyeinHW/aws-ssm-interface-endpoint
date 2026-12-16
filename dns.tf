locals {
  resolver_spoke_vpcs = {
    spoke1 = {
      vpc_id     = module.spoke1_vpc.vpc_id
      subnet_ids = module.spoke1_vpc.private_subnets
    }
    spoke2 = {
      vpc_id     = module.spoke2_vpc.vpc_id
      subnet_ids = module.spoke2_vpc.private_subnets
    }
  }

  resolver_domains = {
    s3          = "s3.${var.region}.amazonaws.com"
    ssm         = "ssm.${var.region}.amazonaws.com"
    ssmmessages = "ssmmessages.${var.region}.amazonaws.com"
    ec2messages = "ec2messages.${var.region}.amazonaws.com"
  }

  spoke_resolver_rules = {
    for pair in setproduct(keys(local.resolver_spoke_vpcs), keys(local.resolver_domains)) :
    "${pair[0]}-${pair[1]}" => {
      spoke  = pair[0]
      domain = local.resolver_domains[pair[1]]
    }
  }
}

resource "aws_security_group" "hub_dns_inbound" {
  name        = "${var.hub_prefix}-dns-inbound-sg"
  description = "Allow DNS queries from the spoke VPCs to the Hub Resolver inbound endpoint"
  vpc_id      = module.hub_vpc.vpc_id

  tags = {
    Name = "${var.hub_prefix}-dns-inbound-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "hub_dns_udp_from_spokes" {
  for_each = local.spoke_cidrs

  security_group_id = aws_security_group.hub_dns_inbound.id
  cidr_ipv4         = each.value
  from_port         = 53
  to_port           = 53
  ip_protocol       = "udp"
  description       = "DNS over UDP from ${each.key}"
}

resource "aws_vpc_security_group_ingress_rule" "hub_dns_tcp_from_spokes" {
  for_each = local.spoke_cidrs

  security_group_id = aws_security_group.hub_dns_inbound.id
  cidr_ipv4         = each.value
  from_port         = 53
  to_port           = 53
  ip_protocol       = "tcp"
  description       = "DNS over TCP from ${each.key}"
}

resource "aws_route53_resolver_endpoint" "hub_inbound" {
  name               = "${var.hub_prefix}-dns-inbound"
  direction          = "INBOUND"
  security_group_ids = [aws_security_group.hub_dns_inbound.id]

  ip_address {
    subnet_id = module.hub_vpc.private_subnets[0]
  }

  ip_address {
    subnet_id = module.hub_vpc.private_subnets[1]
  }

  tags = {
    Name = "${var.hub_prefix}-dns-inbound"
  }
}

resource "aws_security_group" "spoke_dns_outbound" {
  for_each = local.resolver_spoke_vpcs

  name        = "${each.key}-dns-outbound-sg"
  description = "Allow forwarded DNS queries from ${each.key} to the Hub Resolver"
  vpc_id      = each.value.vpc_id

  tags = {
    Name = "${each.key}-dns-outbound-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "spoke_dns_udp_to_hub" {
  for_each = local.resolver_spoke_vpcs

  security_group_id = aws_security_group.spoke_dns_outbound[each.key].id
  cidr_ipv4         = var.hub_vpc_cidr
  from_port         = 53
  to_port           = 53
  ip_protocol       = "udp"
  description       = "DNS over UDP to Hub Resolver"
}

resource "aws_vpc_security_group_egress_rule" "spoke_dns_tcp_to_hub" {
  for_each = local.resolver_spoke_vpcs

  security_group_id = aws_security_group.spoke_dns_outbound[each.key].id
  cidr_ipv4         = var.hub_vpc_cidr
  from_port         = 53
  to_port           = 53
  ip_protocol       = "tcp"
  description       = "DNS over TCP to Hub Resolver"
}

resource "aws_route53_resolver_endpoint" "spoke_outbound" {
  for_each = local.resolver_spoke_vpcs

  name               = "${each.key}-dns-outbound"
  direction          = "OUTBOUND"
  security_group_ids = [aws_security_group.spoke_dns_outbound[each.key].id]

  ip_address {
    subnet_id = each.value.subnet_ids[0]
  }

  ip_address {
    subnet_id = each.value.subnet_ids[1]
  }

  tags = {
    Name = "${each.key}-dns-outbound"
  }
}

resource "aws_route53_resolver_rule" "spoke_service_domains" {
  for_each = local.spoke_resolver_rules

  domain_name          = each.value.domain
  name                 = "${each.key}-to-hub"
  rule_type            = "FORWARD"
  resolver_endpoint_id = aws_route53_resolver_endpoint.spoke_outbound[each.value.spoke].id

  dynamic "target_ip" {
    for_each = range(2)

    content {
      ip   = tolist(aws_route53_resolver_endpoint.hub_inbound.ip_address)[target_ip.value].ip
      port = 53
    }
  }

  tags = {
    Name = "${each.key}-to-hub"
  }
}

resource "aws_route53_resolver_rule_association" "spoke_service_domains" {
  for_each = local.spoke_resolver_rules

  resolver_rule_id = aws_route53_resolver_rule.spoke_service_domains[each.key].id
  vpc_id           = local.resolver_spoke_vpcs[each.value.spoke].vpc_id

  depends_on = [
    aws_route.spoke1_to_hub,
    aws_route.spoke2_to_hub,
  ]
}
