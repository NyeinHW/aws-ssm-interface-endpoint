variable "ami_tag_name" {
  description = "Name tag used to find the Singapore Packer-built Ubuntu AMI"
  type        = string
  default     = "hub-spoke-demo-ubuntu-no-ssm-agent"
}

variable "instance_type" {
  description = "EC2 instance type used by the three Spoke instances"
  type        = string
  default     = "t3.micro"
}

variable "session_manager_role_name" {
  description = "IAM role and instance profile name shared by all Spoke instances"
  type        = string
  default     = "spoke-session-manager-role"
}
