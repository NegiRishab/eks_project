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

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.30.2"

  name = var.cluster_name

  # Use the existing VPC and private subnets created in Phase 1.
  vpc_id     = data.terraform_remote_state.networking.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.networking.outputs.private_subnet_ids

  # Keep the Kubernetes API reachable from this operator's trusted public IP
  # while also enabling private access from within the VPC.
  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  # Grant the identity that creates the cluster cluster-admin access through
  # an EKS access entry. No long-lived Kubernetes token is stored in Terraform.
  enable_cluster_creator_admin_permissions = true
  authentication_mode                      = "API_AND_CONFIG_MAP"

  # Enable control-plane audit and operational logs in CloudWatch.
  create_cloudwatch_log_group = true
  cluster_enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  # This phase deliberately creates no worker nodes or add-ons.
  eks_managed_node_groups = {}
  cluster_addons          = {}

  tags = {
    Project     = "DevSync-EKS"
    Environment = "learning"
    ManagedBy   = "Terraform"
  }
}
