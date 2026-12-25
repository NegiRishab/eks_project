# DevSync EKS — Cluster and Worker Infrastructure

This Terraform root manages the existing DevSync EKS cluster, its managed
worker nodes, AWS-managed add-ons, and cluster-level IAM integrations.

## Current configuration

- Cluster: `devsync-eks`, Kubernetes 1.37
- Region: `ap-southeast-2`
- Three On-Demand `m7i-flex.large` workers; node group min/desired/max: 3/3/5
- Worker nodes run in private subnets.
- Public and private Kubernetes API endpoints are enabled.
- The learning default allows the public API endpoint from `0.0.0.0/0`.
  IAM authentication and Kubernetes authorization are still required.
- Control-plane API, audit, authenticator, controller-manager, and scheduler
  logs are sent to CloudWatch.

## Cluster Autoscaler

Terraform creates a dedicated IAM role and policy, an EKS Pod Identity
association for `kube-system/cluster-autoscaler`, and the Auto Scaling Group
discovery tags. The worker-node role is not used for Cluster Autoscaler
permissions.

The managed node group has a minimum of three and maximum of five workers.
Cluster Autoscaler can add nodes when pods cannot be scheduled because of
insufficient capacity. HPA scales application pods; Cluster Autoscaler scales
the EC2 worker nodes.

## API endpoint access

For this learning environment, the default public endpoint CIDR is
`0.0.0.0/0` to avoid updating a changing home/office IP during practice.
This makes the API endpoint network-reachable from the internet; it does not
disable EKS IAM authentication or Kubernetes RBAC. For a restricted setup,
pass your current public IPv4 as a /32:

```bash
terraform plan -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
```

## Validate and plan

Run from this directory:

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review the plan carefully. Do not apply if Terraform proposes unexpected
resource replacement or destruction. Terraform configuration changes in Git
do not change AWS until you run and approve an apply.

## Authentication

The cluster uses `API_AND_CONFIG_MAP` authentication mode and enables
cluster-creator administrator permissions. AWS IAM authenticates the operator;
Kubernetes authorization determines what that identity can do.

## State dependency

This root stores state at:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/eks/terraform.tfstate`

It reads VPC and private subnet outputs from the networking root. The database
root separately reads this root's `node_security_group_id` output to allow
PostgreSQL traffic only from EKS workers.

## Cost notes

EKS control-plane, worker EC2, EBS, NAT Gateway, public IPv4, and CloudWatch
Logs charges are separate. The configured minimum is three On-Demand workers.
Review AWS pricing and Terraform plans before applying changes.
