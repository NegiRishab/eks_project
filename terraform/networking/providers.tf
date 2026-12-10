provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = "DevSync-EKS"
      Environment = "learning"
      ManagedBy   = "Terraform"
      Component   = "networking"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}
