variable "aws_region" {
  description = "AWS region for the DevSync EKS network."
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform."
  type        = string
  default     = "stack-of-dreams"
}

variable "cluster_name" {
  description = "EKS cluster name used for subnet discovery tags."
  type        = string
  default     = "devsync-eks"
}

variable "vpc_name" {
  description = "Name assigned to the EKS VPC."
  type        = string
  default     = "devsync-eks-vpc"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR range for the VPC."
  type        = string
  default     = "10.30.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "availability_zone_count" {
  description = "Number of Availability Zones used by the EKS network and MongoDB replica-set placement."
  type        = number
  default     = 3

  validation {
    condition     = var.availability_zone_count == 3
    error_message = "The three-member MongoDB high-availability design requires three Availability Zones."
  }
}

variable "single_nat_gateway" {
  description = "Use one NAT Gateway to reduce learning-environment cost. Set false for one NAT Gateway per AZ in a production network."
  type        = bool
  default     = false
}
