output "instance_ids" {
  description = "SSM-managed instance IDs by region"
  value = {
    singapore = aws_instance.sg_spoke.id
    japan     = aws_instance.jp_spoke.id
    ireland   = aws_instance.ie_spoke.id
  }
}

output "session_manager_commands" {
  description = "AWS CLI Session Manager commands by region"
  value = {
    singapore = "aws ssm start-session --target ${aws_instance.sg_spoke.id} --region ap-southeast-1"
    japan     = "aws ssm start-session --target ${aws_instance.jp_spoke.id} --region ap-northeast-1"
    ireland   = "aws ssm start-session --target ${aws_instance.ie_spoke.id} --region eu-west-1"
  }
}

output "vpc_ids" {
  description = "Hub and Spoke VPC IDs by region"
  value = {
    singapore = {
      hub   = aws_vpc.sg_hub.id
      spoke = aws_vpc.sg_spoke.id
    }
    japan = {
      hub   = aws_vpc.jp_hub.id
      spoke = aws_vpc.jp_spoke.id
    }
    ireland = {
      hub   = aws_vpc.ie_hub.id
      spoke = aws_vpc.ie_spoke.id
    }
  }
}

output "vpc_endpoint_ids" {
  description = "Regional SSM interface endpoint IDs and Singapore S3 endpoint ID"
  value = {
    singapore = {
      ssm = { for service, endpoint in aws_vpc_endpoint.sg_ssm : service => endpoint.id }
      s3  = aws_vpc_endpoint.sg_s3.id
    }
    japan = {
      for service, endpoint in aws_vpc_endpoint.jp_ssm : service => endpoint.id
    }
    ireland = {
      for service, endpoint in aws_vpc_endpoint.ie_ssm : service => endpoint.id
    }
  }
}
