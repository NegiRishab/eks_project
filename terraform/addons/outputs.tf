output "aws_load_balancer_controller_release" {
  description = "Helm release name and namespace for AWS Load Balancer Controller."
  value = {
    name      = helm_release.aws_load_balancer_controller.name
    namespace = helm_release.aws_load_balancer_controller.namespace
    version   = helm_release.aws_load_balancer_controller.version
  }
}

output "argo_cd_release" {
  description = "Helm release name and namespace for Argo CD."
  value = {
    name      = helm_release.argo_cd.name
    namespace = helm_release.argo_cd.namespace
    version   = helm_release.argo_cd.version
  }
}
