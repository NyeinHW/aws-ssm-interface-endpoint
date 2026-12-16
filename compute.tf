
################################################################################
# IAM role / instance profile 
# just enough to let the SSM Agent talk back to the Session Manager service
# through the hub's ssm/ssmmessages/ec2messages interface endpoints.
################################################################################

resource "aws_iam_role" "session_manager" {
  name = var.session_manager_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "session_manager" {
  role       = aws_iam_role.session_manager.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "session_manager" {
  name = var.session_manager_role_name
  role = aws_iam_role.session_manager.name
}

################################################################################
### AMI Data Source
################################################################################

data "aws_ami" "ubuntu_no_ssm_agent" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "tag:Name"
    values = ["hub-spoke-demo-ubuntu-no-ssm-agent"]
  }
}

################################################################################
### Spoke Instance Security Groups
################################################################################

resource "aws_security_group" "spoke1_instance" {
  name        = "spoke1-instance-sg"
  description = "Spoke1 instance - HTTPS to hub endpoints"
  vpc_id      =  module.spoke1_vpc.vpc_id
  tags = {
    Name = "spoke1-instance-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "spoke1_https_to_hub" {
  security_group_id = aws_security_group.spoke1_instance.id
  cidr_ipv4         = module.hub_vpc.vpc_cidr_block
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS to hub interface endpoints (over VPC peering)"
}

resource "aws_security_group" "spoke2_instance" {
  name        = "spoke2-instance-sg"
  description = "Spoke2 instance - HTTPS to hub endpoints"
  vpc_id      =  module.spoke2_vpc.vpc_id

  tags = {
    Name = "spoke2-instance-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "spoke2_https_to_hub" {
  security_group_id = aws_security_group.spoke2_instance.id
  cidr_ipv4         = module.hub_vpc.vpc_cidr_block
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS to hub interface endpoints (over VPC peering)"
}

################################################################################
### Spoke Instances
################################################################################

resource "aws_instance" "spoke1" {
  ami                    = data.aws_ami.ubuntu_no_ssm_agent.id
  instance_type          = var.instance_type
  subnet_id              = module.spoke1_vpc.private_subnets[0]
  iam_instance_profile   = aws_iam_instance_profile.session_manager.name
  vpc_security_group_ids = [aws_security_group.spoke1_instance.id]

  user_data_base64 = base64encode(templatefile("${path.module}/templates/install-ssm-agent.sh.tpl", {
    region = var.region
  }))

  tags = {
    Name = "spoke1-instance"
  }
}

  resource "aws_instance" "spoke2" {
  ami                    = data.aws_ami.ubuntu_no_ssm_agent.id
  instance_type          = var.instance_type
  subnet_id              = module.spoke2_vpc.private_subnets[0]
  iam_instance_profile   = aws_iam_instance_profile.session_manager.name
  vpc_security_group_ids = [aws_security_group.spoke2_instance.id]

  user_data_base64 = base64encode(templatefile("${path.module}/templates/install-ssm-agent.sh.tpl", {
    region = var.region
  }))

  tags = {
    Name = "spoke2-instance"
  }
  }
