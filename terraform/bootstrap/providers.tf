provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = "DevSync-EKS"
      Environment = "learning"
      ManagedBy   = "Terraform"
      Component   = "terraform-state"
    }
  }
}

data "aws_caller_identity" "current" {}
