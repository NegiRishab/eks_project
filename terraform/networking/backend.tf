terraform {
  backend "s3" {
    bucket       = "eks-project-tfstate-307305050219-ap-southeast-2"
    key          = "networking/terraform.tfstate"
    region       = "ap-southeast-2"
    profile      = "stack-of-dreams"
    encrypt      = true
    use_lockfile = true
  }
}
