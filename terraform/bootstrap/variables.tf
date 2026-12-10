variable "aws_region" {
  description = "AWS region used for the EKS learning project."
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform."
  type        = string
  default     = "stack-of-dreams"
}
