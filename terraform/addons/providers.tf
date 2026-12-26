provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}

# The EKS cluster must already exist before this Terraform root is planned.
# Helm authenticates through the AWS CLI using the same local profile.
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args = [
        "eks",
        "get-token",
        "--cluster-name", data.aws_eks_cluster.this.name,
        "--region", var.aws_region,
        "--profile", var.aws_profile
      ]
    }
  }
}
