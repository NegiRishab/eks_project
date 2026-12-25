output "ecr_repository_urls" {
  description = "ECR registry URLs keyed by DevSync application name."
  value = {
    for name, repository in aws_ecr_repository.application :
    name => repository.repository_url
  }
}

output "github_actions_ecr_role_arn" {
  description = "IAM role ARN to configure as AWS_ROLE_ARN in GitHub Actions."
  value       = aws_iam_role.github_actions_ecr.arn
}

output "github_actions_oidc_provider_arn" {
  description = "AWS IAM OIDC provider used by GitHub Actions."
  value       = aws_iam_openid_connect_provider.github_actions.arn
}
