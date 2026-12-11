variable "aws_region" {
  description = "AWS region hosting the DevSync EKS cluster."
  type        = string
  default     = "ap-southeast-2"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier, such as ap-southeast-2."
  }
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform."
  type        = string
  default     = "stack-of-dreams"

  validation {
    condition     = length(trimspace(var.aws_profile)) > 0
    error_message = "aws_profile must be a non-empty AWS CLI profile name."
  }
}

variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
  default     = "devsync-eks"

  validation {
    condition     = length(var.cluster_name) >= 1 && length(var.cluster_name) <= 100 && can(regex("^[0-9A-Za-z][A-Za-z0-9_-]*$", var.cluster_name))
    error_message = "cluster_name must be 1-100 characters, start with an alphanumeric character, and contain only alphanumeric characters, hyphens, or underscores."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 CIDR ranges allowed to reach the public Kubernetes API endpoint. Restrict this to trusted addresses, preferably your current public IP as /32."
  type        = list(string)
  default     = ["122.183.58.214/32"]

  validation {
    condition = (
      length(var.cluster_endpoint_public_access_cidrs) > 0 &&
      length(distinct(var.cluster_endpoint_public_access_cidrs)) == length(var.cluster_endpoint_public_access_cidrs) &&
      alltrue([
        for cidr in var.cluster_endpoint_public_access_cidrs :
        can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"
      ])
    )
    error_message = "Provide one or more unique, valid IPv4 CIDRs. Do not allow 0.0.0.0/0; use your trusted public IP with a /32 mask."
  }
}
