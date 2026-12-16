output "instance_ids" {
  description = "Instance IDs for Session Manager access"
  value = {
    spoke1 = aws_instance.spoke1.id
    spoke2 = aws_instance.spoke2.id
  }
}

output "session_manager_commands" {
  description = "AWS CLI commands to connect to each spoke instance via Session Manager"
  value = {
    spoke1 = "aws ssm start-session --target ${aws_instance.spoke1.id} --region ${var.region}"
    spoke2 = "aws ssm start-session --target ${aws_instance.spoke2.id} --region ${var.region}"
  }
}


output "hub_endpoints_security_group_id" {
  value = aws_security_group.hub_endpoints.id
}

output "vpc_endpoint_ids" {
  description = "Interface VPC endpoint IDs created in the Hub VPC"
  value = {
    s3          = aws_vpc_endpoint.s3.id
    ssm         = aws_vpc_endpoint.ssm.id
    ssmmessages = aws_vpc_endpoint.ssmmessages.id
    ec2messages = aws_vpc_endpoint.ec2messages.id
  }
}