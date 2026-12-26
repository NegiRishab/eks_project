variable "aws_region" {
  description = "AWS region hosting the DevSync EKS cluster."
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform and the Helm provider exec authentication."
  type        = string
  default     = "stack-of-dreams"
}

variable "cluster_name" {
  description = "Name of the existing EKS cluster."
  type        = string
  default     = "devsync-eks"
}

variable "aws_load_balancer_controller_chart_version" {
  description = "Pinned AWS Load Balancer Controller Helm chart version."
  type        = string
  default     = "3.6.3"
}

variable "argo_cd_chart_version" {
  description = "Pinned Argo CD Helm chart version."
  type        = string
  default     = "10.20.14"
}
