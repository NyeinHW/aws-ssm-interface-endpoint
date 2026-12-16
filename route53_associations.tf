# Associate each regional SSM private zone with that region's Spoke VPC.
resource "aws_route53_zone_association" "sg_ssm_spoke" {
  provider = aws.sg
  for_each = local.ssm_endpoint_ip_offsets

  zone_id    = aws_route53_zone.sg_ssm[each.key].zone_id
  vpc_id     = aws_vpc.sg_spoke.id
  vpc_region = "ap-southeast-1"
}

resource "aws_route53_zone_association" "jp_ssm_spoke" {
  provider = aws.jp
  for_each = local.ssm_endpoint_ip_offsets

  zone_id    = aws_route53_zone.jp_ssm[each.key].zone_id
  vpc_id     = aws_vpc.jp_spoke.id
  vpc_region = "ap-northeast-1"
}

resource "aws_route53_zone_association" "ie_ssm_spoke" {
  provider = aws.ie
  for_each = local.ssm_endpoint_ip_offsets

  zone_id    = aws_route53_zone.ie_ssm[each.key].zone_id
  vpc_id     = aws_vpc.ie_spoke.id
  vpc_region = "eu-west-1"
}

# The Singapore S3 private zone is shared with all three regional Spokes.
resource "aws_route53_zone_association" "sg_s3_spoke" {
  provider   = aws.sg
  zone_id    = aws_route53_zone.sg_s3.zone_id
  vpc_id     = aws_vpc.sg_spoke.id
  vpc_region = "ap-southeast-1"
}

resource "aws_route53_zone_association" "jp_s3_spoke" {
  provider   = aws.jp
  zone_id    = aws_route53_zone.sg_s3.zone_id
  vpc_id     = aws_vpc.jp_spoke.id
  vpc_region = "ap-northeast-1"
}

resource "aws_route53_zone_association" "ie_s3_spoke" {
  provider   = aws.ie
  zone_id    = aws_route53_zone.sg_s3.zone_id
  vpc_id     = aws_vpc.ie_spoke.id
  vpc_region = "eu-west-1"
}
