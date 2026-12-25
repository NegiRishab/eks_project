# DevSync ECR and GitHub Actions AWS Identity

This Terraform root creates four image repositories and a dedicated IAM role
that GitHub Actions can assume through GitHub OIDC.

## Resources

- ECR repositories: `devsync-frontend`, `devsync-backend`, `devsync-chat`,
  and `devsync-migration`.
- Immutable image tags, so a pushed tag cannot silently be overwritten.
- Scan-on-push enabled for each repository.
- AES-256 ECR encryption.
- Untagged images expire after 14 days.
- GitHub Actions OIDC provider and an IAM role restricted to the three
  application repositories' `main` branches.
- IAM permissions allow image push/pull operations only against these four
  repositories; ECR authorization-token access is registry-scoped.

## Migration image

The migration image is stored in the dedicated `devsync-migration` ECR
repository. Build and push it from the backend repository's GitHub Actions
workflow, because the migration code and release version are tied to the
backend application.

Use the same immutable commit-SHA tag for the backend and its migration image.
The GitOps Helm release should run the migration image as a Kubernetes Job
before rolling out the matching backend version. Do not run migrations from
Lambda or an application init container for this deployment design.

The migration Job should use the same database connection Secret as the
backend, have a bounded retry count, and fail the release if the migration
does not complete successfully. Migration scripts must be safe to retry and
backward-compatible with the old application version, particularly during
blue-green or canary releases.

## GitHub Actions authentication

The role uses short-lived web-identity credentials. Do not create or store
long-lived AWS access keys in GitHub repository secrets.

The trust policy currently permits only these GitHub subjects:

- `repo:NegiRishab/devsync-frontend:ref:refs/heads/main`
- `repo:NegiRishab/devsync-backend:ref:refs/heads/main`
- `repo:NegiRishab/devsync-chat:ref:refs/heads/main`

The backend workflow is responsible for publishing both the backend image
and the migration image. Each workflow must request the `id-token: write`
permission and use `aws-actions/configure-aws-credentials` with the role ARN
output from this root. Workflows should build and push unique commit-SHA tags.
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
