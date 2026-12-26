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

data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

# AWS Load Balancer Controller IAM policy, role, and EKS Pod Identity
# association are managed by the terraform/eks root. This Helm release
# installs only the Kubernetes controller components and reuses that identity.
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.aws_load_balancer_controller_chart_version
  namespace  = "kube-system"

  values = [
    yamlencode({
      clusterName = data.terraform_remote_state.eks.outputs.cluster_name
      region      = var.aws_region
      vpcId       = data.terraform_remote_state.networking.outputs.vpc_id

      serviceAccount = {
        create = false
        name   = "aws-load-balancer-controller"
      }
    })
  ]

  wait    = true
  atomic  = true
  timeout = 600
}

# Argo CD is the GitOps controller for the separate devsync_ci_cd repository.
resource "helm_release" "argo_cd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argo_cd_chart_version
  namespace        = "argocd"
  create_namespace = true

  wait    = true
  atomic  = true
  timeout = 900
}
