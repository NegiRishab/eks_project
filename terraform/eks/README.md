# DevSync EKS — Control Plane, Worker Nodes, Add-ons, and Access

This Terraform root manages the DevSync EKS cluster, its managed EC2 worker
nodes, and the AWS-managed Kubernetes add-ons.

## Architecture

- EKS cluster: `devsync-eks`
- Kubernetes control plane operated by AWS
- Existing VPC: `10.30.0.0/16`, across two Availability Zones
- Worker nodes: one On-Demand `m7i-flex.large` EC2 instance initially, in the private subnets across two AZs
- Worker root volume: 30 GiB
- Node group desired/minimum/maximum: 1 / 1 / 2
- Kubernetes API private endpoint enabled
- Kubernetes API public endpoint enabled but restricted to trusted IPv4 CIDRs
- Cluster-creator administrator access is granted through an EKS access entry
- Control-plane API, audit, authenticator, controller-manager, and scheduler
  logs are enabled in CloudWatch

## Worker sizing and DevSync pod fit\n\nThe initial worker is `m7i-flex.large` (2 vCPU, 8 GiB RAM). Current application pod requests across the three Deployments, MongoDB, and Redis total approximately 1.25 vCPU and 1.75 GiB RAM before Kubernetes system pods and DaemonSets. This is a moderate single-node learning configuration, not an HA design. Keep the application replica counts at two for backend/chat/frontend; Kubernetes can schedule both replicas on the same worker. If pods remain Pending or the node becomes resource constrained, increase desired size to two and re-check capacity.\n\nThe AWS EC2 instance-type `free-tier-eligible` flag is only an instance-family/size eligibility signal. It does not confirm account-level entitlement, remaining credits, or that EKS, EBS, NAT Gateway, public IPv4, or CloudWatch charges are covered.\n\n## Kubernetes add-ons

The cluster uses EKS-managed add-ons. Terraform sets `most_recent = true`
so EKS selects a compatible current add-on version for the cluster's
Kubernetes version.

| Add-on | Responsibility |
|---|---|
| `vpc-cni` | Assigns VPC IP addresses to pods and configures pod networking. |
| `coredns` | Provides in-cluster DNS so workloads can resolve Kubernetes Services by name. |
| `kube-proxy` | Programs node-level network rules used for Kubernetes Service traffic. |
| `eks-pod-identity-agent` | Runs the node agent that supports EKS Pod Identity credential delivery to pods. |\n| `aws-ebs-csi-driver` | Provisions and attaches EBS volumes for Kubernetes PersistentVolumes, using Pod Identity for AWS permissions. |

These are cluster infrastructure components, not application workloads.
The VPC CNI, CoreDNS, and kube-proxy add-ons are foundational for normal
pod networking, service discovery, and Service traffic. Pod Identity Agent
is installed now so later AWS-integrated workloads can use EKS Pod Identity.

The worker node IAM role supplies the permissions needed by the VPC CNI in
this learning configuration. For production designs, consider assigning
CNI permissions to a dedicated role for the CNI service account rather than
leaving them on the node role.

## Authentication and authorization

EKS authentication verifies the AWS identity used by the operator. Kubernetes
authorization then determines what that identity may do in the cluster.

This cluster uses `API_AND_CONFIG_MAP` authentication mode and enables
cluster-creator administrator permissions. The AWS identity that created the
cluster receives an EKS access entry with cluster-admin permissions.

Do not share AWS access keys or Kubernetes tokens. To grant another operator
access, create a deliberate EKS access entry for that person's or role's
AWS IAM principal and assign only the access policy they need.

## State and networking dependency

This root stores its state at:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/eks/terraform.tfstate`

It reads the VPC ID and private subnet IDs from the networking root's remote
state:

`s3://eks-project-tfstate-307305050219-ap-southeast-2/networking/terraform.tfstate`

Do not destroy the networking root while this EKS cluster or dependent
resources exist.

## API endpoint access

Before planning, obtain your current public IPv4 address:

```bash
curl -4 https://checkip.amazonaws.com
```

Pass that address as a single-host CIDR (/32). This keeps the public Kubernetes
API endpoint restricted. If your public IP changes, update the CIDR.

## Initialize, validate, plan, and apply

Run from this directory:

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
```

Review the plan carefully. It should create the EKS control plane, managed
node group, IAM role, and add-ons on a clean deployment. If Terraform proposes
to replace or destroy networking resources, stop and review the plan before
applying.

After reviewing the plan:

```bash
terraform apply -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
terraform output
```

## Connect kubectl to the cluster

Configure kubeconfig using the same AWS profile and region:

```bash
aws eks update-kubeconfig \
  --region ap-southeast-2 \
  --name devsync-eks \
  --profile stack-of-dreams
```

Verify access and worker nodes:

```bash
kubectl get nodes -o wide
kubectl get pods -n kube-system -o wide
kubectl get daemonsets -n kube-system
kubectl get deployments -n kube-system
```

Expected observations:

- One worker node should report `Ready` initially. A second node can be added by increasing desired size when workload testing requires it.
- `aws-node` runs as a DaemonSet for VPC CNI on each worker.
- `kube-proxy` runs as a DaemonSet on each worker.
- CoreDNS runs as a Deployment in `kube-system`.
- The EKS Pod Identity Agent runs as a DaemonSet when enabled and healthy.

Use the actual output as the source of truth; pod replica counts can vary by
cluster version and configuration.

## Cost and security notes

- EKS has a per-cluster hourly charge, separate from EC2 worker-node, NAT
  Gateway, data-transfer, and CloudWatch Logs costs.
- The initial `m7i-flex.large` On-Demand worker and the NAT Gateway continue to incur
  charges while running. A second worker is only provisioned if desired capacity is raised.
- The public API endpoint is restricted to the supplied CIDR; never open it
  to `0.0.0.0/0`.
- Worker nodes are in private subnets and use the existing NAT Gateway for
  outbound access where required.
- Keep Terraform state, plan files, credentials, and local variable files
  out of Git.
