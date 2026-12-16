variable "region" {
  description = "AWS region for the single-region Hub + Spokes layout"
  type        = string
  default     = "ap-southeast-1"
}

################################################################################
# VPC variables - Hub + Spokes layout
################################################################################

variable "hub_vpc_name" {
  description = "Name to be used on all the resources as identifier"
  type        = string
  default     = "hub_vpc"
}

variable "hub_vpc_cidr" {
  description = "The IPv4 CIDR block for the Hub VPC. Must not overlap any spoke_vpc_cidr - required for VPC peering."
  type        = string
  default     = "10.0.0.0/16"
}

variable "hub_vpc_azs" {
  description = "Availability zones for the Hub VPC - one private subnet per AZ, for interface endpoint HA"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "hub_vpc_private_subnets" {
  description = "Private subnets inside the Hub VPC (one per AZ) - interface endpoint ENIs live here"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "hub_vpc_private_subnet_names" {
  description = "Explicit values to use in the Name tag on Hub private subnets. If empty, Name tags are generated"
  type        = list(string)
  default     = ["hub-private-1a", "hub-private-1b"]
}

variable "spoke1_vpc_name" {
  description = "Name to be used on all the resources as identifier"
  type        = string
  default     = "spoke1_vpc"
}

variable "spoke1_vpc_cidr" {
  description = "The IPv4 CIDR block for spoke1_vpc. Must not overlap hub_vpc_cidr or any other spoke_vpc_cidr."
  type        = string
  default     = "10.1.0.0/16"
}

variable "spoke1_vpc_azs" {
  description = "Availability zones for spoke1_vpc"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "spoke1_vpc_private_subnets" {
  description = "Private subnets inside spoke1_vpc - instances live here"
  type        = list(string)
  default     = ["10.1.1.0/24", "10.1.2.0/24"]
}

variable "spoke1_vpc_private_subnet_names" {
  description = "Explicit values to use in the Name tag on spoke1_vpc private subnets. If empty, Name tags are generated"
  type        = list(string)
  default     = ["spoke1-private-1a", "spoke1-private-1b"]
}

variable "spoke2_vpc_name" {
  description = "Name to be used on all the resources as identifier"
  type        = string
  default     = "spoke2_vpc"
}

variable "spoke2_vpc_cidr" {
  description = "The IPv4 CIDR block for spoke2_vpc. Must not overlap hub_vpc_cidr or any other spoke_vpc_cidr."
  type        = string
  default     = "10.2.0.0/16"
}

variable "spoke2_vpc_azs" {
  description = "Availability zones for spoke2_vpc"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "spoke2_vpc_private_subnets" {
  description = "Private subnets inside spoke2_vpc - instances live here"
  type        = list(string)
  default     = ["10.2.1.0/24", "10.2.2.0/24"]
}

variable "spoke2_vpc_private_subnet_names" {
  description = "Explicit values to use in the Name tag on spoke2_vpc private subnets. If empty, Name tags are generated"
  type        = list(string)
  default     = ["spoke2-private-1a", "spoke2-private-1b"]
}

variable "hub_prefix" {
  description = "Prefix used to name the endpoint security group, interface endpoints, and private hosted zones"
  type        = string
  default     = "hub"
}

################################################################################
# Compute variables 
################################################################################

variable "session_manager_role_name" {
  description = "Name of the shared IAM role attached to all 3 spoke instances"
  type        = string
  default     = "spoke-session-manager-role"
}

variable "instance_type" {
  description = "EC2 instance type for the spoke test instances"
  type        = string
  default     = "t3.micro"
}