module "hub_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  name = var.hub_vpc_name
  cidr = var.hub_vpc_cidr

  azs                  = var.hub_vpc_azs
  private_subnets      = var.hub_vpc_private_subnets
  private_subnet_names = var.hub_vpc_private_subnet_names

  enable_nat_gateway = false
}

module "spoke1_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  name = var.spoke1_vpc_name
  cidr = var.spoke1_vpc_cidr

  azs                  = var.spoke1_vpc_azs
  private_subnets      = var.spoke1_vpc_private_subnets
  private_subnet_names = var.spoke1_vpc_private_subnet_names

  enable_nat_gateway = false
}

module "spoke2_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  name = var.spoke2_vpc_name
  cidr = var.spoke2_vpc_cidr

  azs                  = var.spoke2_vpc_azs
  private_subnets      = var.spoke2_vpc_private_subnets
  private_subnet_names = var.spoke2_vpc_private_subnet_names

  enable_nat_gateway = false
}

################################################################################
# VPC Peering Connections
################################################################################

resource "aws_vpc_peering_connection" "hub_to_spoke1" {
  vpc_id      = module.hub_vpc.vpc_id
  peer_vpc_id = module.spoke1_vpc.vpc_id
  auto_accept = true

  tags = {
    Name = "hub-to-spoke1"
  }
}

resource "aws_vpc_peering_connection" "hub_to_spoke2" {
  vpc_id      = module.hub_vpc.vpc_id
  peer_vpc_id = module.spoke2_vpc.vpc_id
  auto_accept = true

  tags = {
    Name = "hub-to-spoke2"
  }
}

################################################################################
# Route Tables and Routes for VPC Peering Connections
################################################################################

resource "aws_route" "hub_to_spoke1" {
  for_each = {
    for index, az in var.hub_vpc_azs :
    az => module.hub_vpc.private_route_table_ids[index]
  }

  route_table_id            = each.value
  destination_cidr_block    = var.spoke1_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_spoke1.id
}

resource "aws_route" "hub_to_spoke2" {
  for_each = {
    for index, az in var.hub_vpc_azs :
    az => module.hub_vpc.private_route_table_ids[index]
  }

  route_table_id            = each.value
  destination_cidr_block    = var.spoke2_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_spoke2.id
}

resource "aws_route" "spoke1_to_hub" {
  for_each = {
    for index, az in var.spoke1_vpc_azs :
    az => module.spoke1_vpc.private_route_table_ids[index]
  }

  route_table_id            = each.value
  destination_cidr_block    = var.hub_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_spoke1.id
}

resource "aws_route" "spoke2_to_hub" {
  for_each = {
    for index, az in var.spoke2_vpc_azs :
    az => module.spoke2_vpc.private_route_table_ids[index]
  }

  route_table_id            = each.value
  destination_cidr_block    = var.hub_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub_to_spoke2.id
}