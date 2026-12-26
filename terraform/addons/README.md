# DevSync EKS Add-ons

This Terraform root installs Kubernetes platform add-ons into the existing
DevSync EKS cluster using the HashiCorp Helm provider.

It is intentionally separate from `terraform/eks`. The EKS cluster and its
network must exist before this root is initialized, planned, or applied.

## Managed add-ons

| Add-on | Helm release | Namespace | Purpose |
|---|---|---|---|
| AWS Load Balancer Controller | `aws-load-balancer-controller` | `kube-system` | Watches Kubernetes Ingress resources and provisions AWS ALBs. |
| Argo CD | `argocd` | `argocd` | Reconciles application resources from the GitOps repository. |

Chart versions are pinned in `variables.tf`. Review and update them deliberately
to receive upstream fixes and security updates.

## Existing IAM integration

The `terraform/eks` root already manages the AWS Load Balancer Controller IAM
policy, IAM role, and EKS Pod Identity association. This root does not create a
second role or association. The Helm chart is configured to reuse the existing
`kube-system/aws-load-balancer-controller` service account.

## State and dependencies

This root has its own S3 state:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/addons/terraform.tfstate`

It reads the VPC and EKS outputs from the existing `networking` and `eks`
Terraform states. The EKS cluster must be reachable from the machine running
Terraform, and the configured AWS profile must have permission to authenticate
to the Kubernetes API.

## First-time setup

Run from this directory, after the networking and EKS roots have been applied:

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review the plan before applying. Terraform configuration changes in Git do not
install or modify anything in AWS until an apply is explicitly run and approved.

### Existing AWS Load Balancer Controller release

Before the first apply, check whether the controller is already installed:

```bash
helm list -n kube-system
```

If a release named `aws-load-balancer-controller` already exists, import that
release into this Terraform state before planning. Do not attempt to install a
second release with the same name:

```bash
terraform import helm_release.aws_load_balancer_controller kube-system/aws-load-balancer-controller
terraform plan
```

Review any proposed chart version or values changes carefully. Importing records
the existing release in Terraform state; it does not itself reinstall it.

If the release does not exist, do not run the import command. A normal
`terraform plan` will propose creating it.

Argo CD is a new release in this configuration and will be proposed for creation.

## Bootstrap order

1. Apply `terraform/networking`.
2. Apply `terraform/eks`.
3. Run this root to install AWS Load Balancer Controller and Argo CD.
4. Configure Argo CD to connect to `NegiRishab/devsync_ci_cd`.
5. Let Argo CD reconcile the DevSync application charts and Ingress.

The AWS Load Balancer Controller provisions the ALB after Argo CD applies the
Ingress resource. The Helm release itself does not create the application ALB.

## Operational notes

- Keep this root separate from the EKS cluster root. Kubernetes/Helm providers
  need a reachable, already-created API server during planning.
- The Helm provider uses `aws eks get-token` through its exec authentication
  configuration and the selected AWS CLI profile.
- Argo CD's initial installation is bootstrapped by Terraform. Argo CD should
  not manage its own initial installation from the application GitOps repo.
- Do not put application credentials or Kubernetes Secret values in this root.
