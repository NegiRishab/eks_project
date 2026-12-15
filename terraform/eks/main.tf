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

  # EKS module v21 renamed the input from cluster_version to kubernetes_version.
  # Kubernetes 1.37 is currently supported by Amazon EKS.
  kubernetes_version = "1.37"

  vpc_id     = data.terraform_remote_state.networking.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.networking.outputs.private_subnet_ids

  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  enable_cluster_creator_admin_permissions = true
  authentication_mode                      = "API_AND_CONFIG_MAP"

  create_cloudwatch_log_group            = true
  cloudwatch_log_group_retention_in_days = var.control_plane_log_retention_days
  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  eks_managed_node_groups = {
    devsync-workers = {
      name           = "devsync-eks-workers"
      subnet_ids     = data.terraform_remote_state.networking.outputs.private_subnet_ids
      instance_types = [var.worker_instance_type]
      capacity_type  = "ON_DEMAND"
      ami_type       = "AL2023_x86_64_STANDARD"
      disk_size      = var.worker_disk_size

      min_size     = var.worker_min_size
      desired_size = var.worker_desired_size
      max_size     = var.worker_max_size

      labels = {
        role        = "worker"
        environment = "learning"
      }
    }
  }

  addons = {
    vpc-cni = {
      most_recent   = true
      before_compute = true
    }

    eks-pod-identity-agent = {
      most_recent   = true
      before_compute = true
    }

    coredns = {
      most_recent = true
    }

    kube-proxy = {
      most_recent = true
    }
  }

  tags = {
    Project     = "DevSync-EKS"
    Environment = "learning"
    ManagedBy   = "Terraform"
  }
}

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

# Install EBS CSI only after the EKS module has finished creating the cluster,
# managed node group, and foundational add-ons. This prevents the CSI add-on
# from becoming degraded while no worker nodes are available to run its pods.
# Keep the dependency resource-level; do not add depends_on to module "eks".
resource "aws_eks_addon" "ebs_csi_driver" {
  cluster_name = module.eks.cluster_name
  addon_name   = "aws-ebs-csi-driver"

  pod_identity_association {
    role_arn        = aws_iam_role.ebs_csi_driver.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [
    aws_iam_role_policy_attachment.ebs_csi_driver,
    module.eks
  ]
}


# AWS Load Balancer Controller permissions are isolated from the worker-node role.
# The controller receives these permissions through EKS Pod Identity.
data "aws_caller_identity" "current" {}

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name        = "${var.cluster_name}-aws-load-balancer-controller"
  description = "Permissions for the AWS Load Balancer Controller in ${var.cluster_name}"
  policy      = file("${path.module}/aws-load-balancer-controller-iam-policy.json")
}

resource "aws_iam_role" "aws_load_balancer_controller" {
  name = "${var.cluster_name}-aws-load-balancer-controller"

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
      Condition = {
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.current.account_id
        }
        ArnEquals = {
          "aws:SourceArn" = "arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.current.account_id}:cluster/${var.cluster_name}"
        }
      }
    }]
  })

  tags = {
    Project     = "DevSync-EKS"
    Environment = "learning"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "aws_load_balancer_controller" {
  role       = aws_iam_role.aws_load_balancer_controller.name
  policy_arn = aws_iam_policy.aws_load_balancer_controller.arn
}

resource "aws_eks_pod_identity_association" "aws_load_balancer_controller" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = aws_iam_role.aws_load_balancer_controller.arn

  depends_on = [
    aws_iam_role_policy_attachment.aws_load_balancer_controller,
    module.eks
  ]
}
