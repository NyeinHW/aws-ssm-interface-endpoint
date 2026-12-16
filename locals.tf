locals {
  ssm_endpoint_ip_offsets = {
    ssm         = 20
    ssmmessages = 30
    ec2messages = 40
  }

  s3_consumer_cidrs = [
    "10.1.0.0/16",
    "10.11.0.0/16",
    "10.21.0.0/16",
  ]
}
