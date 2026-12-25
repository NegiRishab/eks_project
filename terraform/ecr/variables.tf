variable "aws_region" {
  description = "AWS region for the DevSync ECR repositories."
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used for manual Terraform execution."
  type        = string
  default     = "stack-of-dreams"
}

variable "github_owner" {
  description = "GitHub owner containing the three DevSync application repositories."
  type        = string
  default     = "NegiRishab"
}

variable "github_repositories" {
  description = "Exact application repository names allowed to publish images from their main branch."
  type        = set(string)
  default = [
    "TempSyncBackend1",
    "DevSyncFrontend",
    "ChatService"
  ]

  validation {
    condition = (
      length(var.github_repositories) == 3 &&
      alltrue([
        for repository in var.github_repositories :
        contains(["TempSyncBackend1", "DevSyncFrontend", "ChatService"], repository)
      ])
    )
    error_message = "Configure exactly TempSyncBackend1, DevSyncFrontend, and ChatService."
  }
}
