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
  default     = ["106.200.2.40/32"]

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

# Three workers are the minimum required for the MongoDB three-member
# replica set's hard anti-affinity. Cluster Autoscaler can add up to two
# extra workers when Pods cannot be scheduled on existing capacity.
variable "worker_instance_type" {
  description = "EC2 instance type for the EKS managed worker node group."
  type        = string
  default     = "m7i-flex.large"

  validation {
    condition     = contains(["m7i-flex.large", "c7i-flex.large", "t3.small", "t3.micro"], var.worker_instance_type)
    error_message = "Choose a reviewed worker instance type from the supported learning configuration."
  }
}

variable "worker_disk_size" {
  description = "Worker node root EBS volume size in GiB."
  type        = number
  default     = 30

  validation {
    condition     = var.worker_disk_size >= 20 && var.worker_disk_size <= 100
    error_message = "worker_disk_size must be between 20 and 100 GiB."
  }
}

variable "worker_min_size" {
  description = "Minimum number of managed worker nodes."
  type        = number
  default     = 3

  validation {
    condition     = var.worker_min_size >= 3
    error_message = "worker_min_size must be at least 3 for the three-zone MongoDB placement."
  }
}

variable "worker_desired_size" {
  description = "Initial desired number of managed worker nodes."
  type        = number
  default     = 3

  validation {
    condition     = var.worker_desired_size >= 3
    error_message = "worker_desired_size must be at least 3 for the three-zone MongoDB placement."
  }
}

variable "worker_max_size" {
  description = "Maximum number of managed worker nodes available to Cluster Autoscaler."
  type        = number
  default     = 5

  validation {
    condition     = var.worker_max_size >= var.worker_desired_size && var.worker_max_size >= var.worker_min_size
    error_message = "worker_max_size must be greater than or equal to both min and desired sizes."
  }
}

variable "control_plane_log_retention_days" {
  description = "CloudWatch retention period for EKS control-plane logs."
  type        = number
  default     = 7

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90], var.control_plane_log_retention_days)
    error_message = "Choose a supported short retention period for the learning cluster."
  }
}
