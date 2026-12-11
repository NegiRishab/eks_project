variable "aws_region" {
  description = "AWS region hosting the DevSync EKS cluster."
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform."
  type        = string
  default     = "stack-of-dreams"
}

variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
  default     = "devsync-eks"
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Public IPv4 CIDR ranges allowed to reach the Kubernetes API endpoint. Supply your current public IP as a /32."
  type        = list(string)
  default     = ["122.183.58.214/32"]

  validation {
    condition     = length(var.cluster_endpoint_public_access_cidrs) > 0 && alltrue([for cidr in var.cluster_endpoint_public_access_cidrs : can(cidrhost(cidr, 0))])
    error_message = "Provide at least one valid IPv4 CIDR, preferably your current public IP with a /32 mask."
  }
}
