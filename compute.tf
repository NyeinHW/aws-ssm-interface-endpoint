# Singapore uses the custom Ubuntu AMI, which installs its missing SSM Agent at boot.
resource "aws_instance" "sg_spoke" {
  provider = aws.sg

  ami                         = data.aws_ami.sg_custom_ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.sg_spoke_az1.id
  vpc_security_group_ids      = [aws_security_group.sg_spoke_instance.id]
  iam_instance_profile        = aws_iam_instance_profile.session_manager.name
  associate_public_ip_address = false
  user_data_base64 = base64encode(templatefile(
    "${path.module}/templates/install-ssm-agent.sh.tpl",
    {
      instance_name = "sg_spoke"
      s3_region     = "ap-southeast-1"
    }
  ))
  user_data_replace_on_change = true

  tags = {
    Name = "sg_spoke"
  }

  depends_on = [
    aws_route.sg_hub_to_spoke,
    aws_route.sg_spoke_to_hub,
    aws_route53_record.sg_ssm,
    aws_route53_record.sg_s3,
    aws_route53_zone_association.sg_ssm_spoke,
    aws_route53_zone_association.sg_s3_spoke,
    aws_iam_role_policy_attachment.session_manager,
  ]
}

# Japan and Ireland use Amazon Linux 2023, which includes the SSM Agent.
resource "aws_instance" "jp_spoke" {
  provider = aws.jp

  ami                         = data.aws_ssm_parameter.jp_amazon_linux_2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.jp_spoke_az1.id
  vpc_security_group_ids      = [aws_security_group.jp_spoke_instance.id]
  iam_instance_profile        = aws_iam_instance_profile.session_manager.name
  associate_public_ip_address = false

  tags = {
    Name = "jp_spoke"
  }

  depends_on = [
    aws_route.jp_hub_to_spoke,
    aws_route.jp_spoke_to_hub,
    aws_route53_record.jp_ssm,
    aws_route53_zone_association.jp_ssm_spoke,
    aws_route53_zone_association.jp_s3_spoke,
    aws_route.sg_hub_to_jp_spoke,
    aws_route.jp_spoke_to_sg_hub,
    aws_iam_role_policy_attachment.session_manager,
  ]
}

resource "aws_instance" "ie_spoke" {
  provider = aws.ie

  ami                         = data.aws_ssm_parameter.ie_amazon_linux_2023_ami.value
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.ie_spoke_az1.id
  vpc_security_group_ids      = [aws_security_group.ie_spoke_instance.id]
  iam_instance_profile        = aws_iam_instance_profile.session_manager.name
  associate_public_ip_address = false

  tags = {
    Name = "ie_spoke"
  }

  depends_on = [
    aws_route.ie_hub_to_spoke,
    aws_route.ie_spoke_to_hub,
    aws_route53_record.ie_ssm,
    aws_route53_zone_association.ie_ssm_spoke,
    aws_route53_zone_association.ie_s3_spoke,
    aws_route.sg_hub_to_ie_spoke,
    aws_route.ie_spoke_to_sg_hub,
    aws_iam_role_policy_attachment.session_manager,
  ]
}
