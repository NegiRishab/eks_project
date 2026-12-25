# DevSync ECR and GitHub Actions AWS Identity

This Terraform root creates the three application image repositories and a
dedicated IAM role that GitHub Actions can assume through GitHub OIDC.

## Resources

- ECR repositories: `devsync-frontend`, `devsync-backend`, `devsync-chat`
- Immutable image tags, so a pushed tag cannot silently be overwritten.
- Scan-on-push enabled for each repository.
- AES-256 ECR encryption.
- Untagged images expire after 14 days.
- GitHub Actions OIDC provider and an IAM role restricted to the three
  application repositories' `main` branches.
- IAM permissions allow image push/pull operations only against these
  three repositories; ECR authorization-token access is registry-scoped.

## GitHub Actions authentication

The role uses short-lived web-identity credentials. Do not create or store
long-lived AWS access keys in GitHub repository secrets.

The trust policy currently permits only these GitHub subjects:

- `repo:NegiRishab/devsync-frontend:ref:refs/heads/main`
- `repo:NegiRishab/devsync-backend:ref:refs/heads/main`
- `repo:NegiRishab/devsync-chat:ref:refs/heads/main`

Each application workflow must request the `id-token: write` permission and
use `aws-actions/configure-aws-credentials` with the role ARN output from
this root. The workflow should build and push a unique commit-SHA image tag.
The ECR repositories use immutable tags, so do not push the same tag twice.

## Initialize and validate

Run from this directory using the configured local AWS CLI profile:

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review the plan and expected AWS charges before applying. This root is
independent of the networking and EKS roots; it uses its own state key:

`ecr/terraform.tfstate`

Apply only after reviewing the plan:

```bash
terraform apply
terraform output
```

No AWS resources are created by committing these Terraform files. You must
run Terraform manually when you are ready.

## Existing GitHub OIDC provider

The configuration creates the standard GitHub Actions OIDC provider at
`https://token.actions.githubusercontent.com`. If this AWS account already
has that provider, import the existing provider into this root's state before
applying rather than attempting to create a duplicate.
