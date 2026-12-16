variable "aws_region" {
  type        = string
  description = "AWS Region for image"
  default     = "ap-southeast-1"
}

variable "owner" {
  type        = string
  description = "Owner tag to which the artifacts belong"
  default     = "hub-spoke-demo"
}

variable "aws_instance_type" {
  type        = string
  description = "Instance type used for the temporary build instance"
  default     = "t3.micro"
}
