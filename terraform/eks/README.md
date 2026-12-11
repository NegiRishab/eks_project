# Phase 2 — EKS Control Plane

This Terraform root creates the Amazon EKS control plane for DevSync using the VPC provisioned in Phase 1.

## Resources and design

- EKS cluster named `devsync-eks`
- EKS control-plane network interfaces placed in the two existing private subnets
- Existing VPC: `10.30.0.0/16`
- Kubernetes API private endpoint enabled for in-VPC access
- Kubernetes API public endpoint enabled but restricted to explicitly supplied trusted IPv4 CIDRs
- EKS access-entry authentication with cluster-creator administrator access
- CloudWatch control-plane logs: API, audit, authenticator, controller manager, and scheduler
- EKS managed node group with two `t3.large` On-Demand worker instances
- Worker nodes deployed into the two existing private subnets
- 30 GiB root volume per worker node
- Desired capacity of 2 nodes, minimum 2 and maximum 3

The EKS control plane is operated by AWS. The managed node group provisions and manages the EC2 worker nodes that run Kubernetes pods. The node group uses two `t3.large` instances (2 vCPU and 8 GiB RAM each) across the private subnets, with On-Demand capacity and a 30 GiB root volume per node. Desired capacity is 2, minimum 2, maximum 3. The maximum is a configured scaling limit; it does not automatically add a third node without a scaling mechanism or a change to desired capacity.

## State and networking dependency

This root stores its state at:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/eks/terraform.tfstate`

It reads the VPC ID and private subnet IDs from the networking root's remote state:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/networking/terraform.tfstate`

Do not destroy the networking root while this EKS cluster or any dependent resources exist.

## API endpoint access

Before planning, obtain your current public IPv4 address:

```bash
curl -4 https://checkip.amazonaws.com
```

Pass that address as a single-host CIDR (/32). This avoids exposing the Kubernetes API endpoint to the entire internet. If your public IP changes, update the CIDR and apply the change.

## Initialize, validate, and plan

Run from this directory:

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
```

Replace `YOUR_PUBLIC_IP` with the address returned above. Review the plan carefully. It should create the EKS control plane and its supporting IAM, security, and logging resources, including the managed node group and its two EC2 worker nodes.

Only after reviewing the plan, apply:

```bash
terraform apply -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
terraform output
```

## Cost and security notes

- EKS has a per-cluster hourly charge, separate from EC2 worker-node, NAT Gateway, data-transfer, and CloudWatch Logs costs.
- The NAT Gateway from Phase 1 remains billable while running.
- The public API endpoint is restricted to the operator's supplied CIDR; do not replace it with `0.0.0.0/0`.
- The cluster uses both private and public API endpoint access. Worker nodes are placed in the existing private subnets. They use the existing NAT Gateway for outbound access where required.
- Keep Terraform state, plan files, credentials, and local variable files out of Git.
