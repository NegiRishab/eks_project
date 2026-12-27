locals {
  repository_names = toset([
    "devsync-frontend",
    "devsync-backend",
    "devsync-chat",
    "devsync-migration"
  ])

  github_main_branch_subjects = [
    for repository in var.github_repositories :
    "repo:${var.github_owner}/${repository}:ref:refs/heads/main"
  ]
}

resource "aws_ecr_repository" "application" {
  for_each = local.repository_names

  name                 = each.value
  image_tag_mutability = "IMMUTABLE"
  # Allow Terraform to delete repositories even when they still contain images.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name      = each.value
    Component = each.value == "devsync-migration" ? "database-migration-image" : "application-image"
  }
}

resource "aws_ecr_lifecycle_policy" "application" {
  for_each = aws_ecr_repository.application

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images older than 14 days."
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 14
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# GitHub Actions exchanges its short-lived OIDC token for AWS credentials.
# No long-lived AWS access key is stored in GitHub repository secrets.
resource "aws_iam_openid_connect_provider" "github_actions" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = {
    Name = "github-actions-oidc"
  }
}

resource "aws_iam_role" "github_actions_ecr" {
  name        = "devsync-github-actions-ecr-push"
  description = "GitHub Actions role for publishing DevSync application and migration images to ECR."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github_actions.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = local.github_main_branch_subjects
          }
        }
      }
    ]
  })

  tags = {
    Name = "devsync-github-actions-ecr-push"
  }
}

resource "aws_iam_role_policy" "github_actions_ecr" {
  name = "devsync-ecr-image-push"
  role = aws_iam_role.github_actions_ecr.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "GetEcrAuthorizationToken"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "PushAndInspectDevSyncImages"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:DescribeImages",
          "ecr:DescribeRepositories",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart"
        ]
        Resource = [
          for repository in values(aws_ecr_repository.application) :
          repository.arn
        ]
      }
    ]
  })
}
