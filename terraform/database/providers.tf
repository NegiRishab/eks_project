provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = "DevSync-EKS"
      Environment = "learning"
      ManagedBy   = "Terraform"
      Component   = "database"
    }
  }
}

data "terraform_remote_state" "networking" {
  backend = "s3"
  config = {
    bucket       = "eks-project-tfstate-307305050219-ap-southeast-2"
    key          = "networking/terraform.tfstate"
    region       = var.aws_region
    profile      = var.aws_profile
    encrypt      = true
    use_lockfile = true
  }
}

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket       = "eks-project-tfstate-307305050219-ap-southeast-2"
    key          = "eks/terraform.tfstate"
    region       = var.aws_region
    profile      = var.aws_profile
    encrypt      = true
    use_lockfile = true
  }
}

data "aws_rds_engine_version" "postgres" {
  engine  = "postgres"
  version = var.db_engine_major_version
  latest  = true
}
