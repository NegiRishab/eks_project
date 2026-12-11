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

  # The identity that creates the cluster receives cluster-admin access
  # through an EKS access entry. No long-lived Kubernetes token is stored.
  enable_cluster_creator_admin_permissions = true
  authentication_mode                      = "API_AND_CONFIG_MAP"

  # Enable control-plane audit and operational logs in CloudWatch.
  create_cloudwatch_log_group = true
  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  # Managed EC2 worker nodes run in the existing private subnets.
  eks_managed_node_groups = {
    devsync-workers = {
      name           = "devsync-eks-workers"
      subnet_ids     = data.terraform_remote_state.networking.outputs.private_subnet_ids
      instance_types = ["m7i-flex.large"]
      capacity_type  = "ON_DEMAND"
      ami_type       = "AL2023_x86_64_STANDARD"
      disk_size      = 30

      min_size     = 2
      desired_size = 2
      max_size     = 3

      labels = {
        role        = "worker"
        environment = "learning"
      }
    }
  }

  # AWS-managed Kubernetes add-ons. The EBS CSI driver uses EKS Pod
  # Identity, enabled by the EKS Pod Identity Agent add-on.
  addons = {
    vpc-cni = {
      most_recent = true
    }
    coredns = {
      most_recent = true
    }
    kube-proxy = {
      most_recent = true
    }
    eks-pod-identity-agent = {
      most_recent = true
    }
  }

  tags = {
    Project     = "DevSync-EKS"
    Environment = "learning"
    ManagedBy   = "Terraform"
  }
}

# EBS CSI controller permissions via EKS Pod Identity.
# This role is created outside the EKS module to avoid a dependency cycle.
resource "aws_iam_role" "ebs_csi_driver" {
  name = "${var.cluster_name}-ebs-csi-driver"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Project     = "DevSync-EKS"
    Environment = "learning"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "ebs_csi_driver" {
  role       = aws_iam_role.ebs_csi_driver.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

# Keep this add-on outside the EKS module. A module-wide depends_on would
# defer the module's internal AWS identity/partition data sources until apply,
# making managed-node-group count expressions unknown during planning.
# The cluster reference orders this add-on after cluster creation, while the
# explicit dependency waits only for the CSI role policy attachment.
resource "aws_eks_addon" "ebs_csi_driver" {
  cluster_name = module.eks.cluster_name
  addon_name   = "aws-ebs-csi-driver"

  pod_identity_association {
    role_arn        = aws_iam_role.ebs_csi_driver.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [aws_iam_role_policy_attachment.ebs_csi_driver]
}
