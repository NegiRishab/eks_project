output "cluster_name" {
  description = "Name of the EKS cluster."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Kubernetes API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_version" {
  description = "Kubernetes version selected by EKS."
  value       = module.eks.cluster_version
}

output "cluster_security_group_id" {
  description = "Cluster security group ID managed by the EKS module."
  value       = module.eks.cluster_security_group_id
}

output "cluster_oidc_issuer_url" {
  description = "OIDC issuer URL for the EKS cluster."
  value       = module.eks.cluster_oidc_issuer_url
}

output "node_security_group_id" {
  description = "Security group attached to EKS managed worker nodes; used to restrict RDS access."
  value       = module.eks.node_security_group_id
}
