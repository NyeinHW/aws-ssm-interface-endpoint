# Direct cross-region connections let Japan and Ireland reach Singapore's S3 endpoint.
resource "aws_vpc_peering_connection" "sg_to_jp_spoke" {
  provider    = aws.sg
  vpc_id      = aws_vpc.sg_hub.id
  peer_vpc_id = aws_vpc.jp_spoke.id
  peer_region = "ap-northeast-1"
  auto_accept = false

  tags = {
    Name = "sg_hub_to_jp_spoke"
  }
}

resource "aws_vpc_peering_connection_accepter" "sg_to_jp_spoke" {
  provider = aws.jp

  vpc_peering_connection_id = aws_vpc_peering_connection.sg_to_jp_spoke.id
  auto_accept               = true

  tags = {
    Name = "sg_hub_to_jp_spoke"
  }
}

resource "aws_route" "sg_hub_to_jp_spoke" {
  provider                  = aws.sg
  route_table_id            = aws_route_table.sg_hub.id
  destination_cidr_block    = "10.11.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_jp_spoke.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_jp_spoke]
}

resource "aws_route" "jp_spoke_to_sg_hub" {
  provider                  = aws.jp
  route_table_id            = aws_route_table.jp_spoke.id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_jp_spoke.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_jp_spoke]
}

resource "aws_vpc_peering_connection" "sg_to_ie_spoke" {
  provider    = aws.sg
  vpc_id      = aws_vpc.sg_hub.id
  peer_vpc_id = aws_vpc.ie_spoke.id
  peer_region = "eu-west-1"
  auto_accept = false

  tags = {
    Name = "sg_hub_to_ie_spoke"
  }
}

resource "aws_vpc_peering_connection_accepter" "sg_to_ie_spoke" {
  provider = aws.ie

  vpc_peering_connection_id = aws_vpc_peering_connection.sg_to_ie_spoke.id
  auto_accept               = true

  tags = {
    Name = "sg_hub_to_ie_spoke"
  }
}

resource "aws_route" "sg_hub_to_ie_spoke" {
  provider                  = aws.sg
  route_table_id            = aws_route_table.sg_hub.id
  destination_cidr_block    = "10.21.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_ie_spoke.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_ie_spoke]
}

resource "aws_route" "ie_spoke_to_sg_hub" {
  provider                  = aws.ie
  route_table_id            = aws_route_table.ie_spoke.id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.sg_to_ie_spoke.id

  depends_on = [aws_vpc_peering_connection_accepter.sg_to_ie_spoke]
}
