# DevSync EKS — Control Plane, Worker Nodes, Add-ons, and Access

This Terraform root manages the DevSync EKS cluster, its managed EC2 worker
nodes, and the AWS-managed Kubernetes add-ons.

## Architecture

- EKS cluster: `devsync-eks`
- Kubernetes control plane operated by AWS
- Existing VPC: `10.30.0.0/16`, across three Availability Zones
- Worker nodes: three On-Demand `m7i-flex.large` EC2 instances across the private subnets
- Worker root volume: 30 GiB per node
- Node group desired/minimum/maximum: 3 / 3 / 5
- Kubernetes API private endpoint enabled
- Kubernetes API public endpoint enabled but restricted to trusted IPv4 CIDRs
- Cluster-creator administrator access is granted through an EKS access entry
- Control-plane API, audit, authenticator, controller-manager, and scheduler
  logs are enabled in CloudWatch

## Worker sizing and MongoDB placement

The three worker nodes provide schedulable capacity across the three AZs for
the MongoDB three-member replica set. The MongoDB StatefulSet has required
Pod anti-affinity across `topology.kubernetes.io/zone`, so two data-bearing
members cannot be placed in the same AZ. If one AZ has no schedulable worker,
the corresponding MongoDB Pod remains Pending rather than weakening the
replica-set failure-domain separation.

Each MongoDB Pod requests 250m CPU and 512 MiB memory, with limits of 1 vCPU
and 1 GiB. The remaining worker capacity is shared by the backend, chat,
frontend, Redis, Kubernetes system Pods, and DaemonSets. Monitor actual
utilization and increase node-group capacity if the workload grows.

The managed node group spans all three private subnets. Review the node
distribution with:

```bash
kubectl get nodes -L topology.kubernetes.io/zone
```

The Auto Scaling Group balances capacity across its selected AZs, but always
verify the actual node placement before deploying the MongoDB StatefulSet.

The AWS EC2 instance-type `free-tier-eligible` flag is only an instance-family/size
eligibility signal. It does not confirm account-level entitlement, remaining
credits, or that EKS, EBS, NAT Gateway, public IPv4, or CloudWatch charges are
covered.


## Cluster Autoscaler

The managed node group is configured with a minimum of three workers and a
maximum of five. The minimum protects the MongoDB three-member placement
requirement; Cluster Autoscaler can add capacity up to the maximum when
workload Pods remain Pending because of insufficient schedulable resources.

Terraform in `cluster-autoscaler.tf` creates a dedicated IAM role and policy,
an EKS Pod Identity association for the `kube-system/cluster-autoscaler`
service account, and the Auto Scaling Group discovery tags. It does not grant
these permissions to the worker-node role.

After pulling the repository changes, run from this directory:

```bash
terraform fmt -check
terraform validate
terraform plan -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
```

Review the plan. It should add the Cluster Autoscaler IAM resources and ASG
discovery tags, and update the managed node group's maximum size from four to
five without replacing the cluster or worker nodes. Do not apply if the plan
proposes unexpected replacements or destruction.

After reviewing:

```bash
terraform apply -var='cluster_endpoint_public_access_cidrs=["YOUR_PUBLIC_IP/32"]'
```

Then, from the repository root, install the Kubernetes Deployment and RBAC:

```bash
kubectl apply -f kubernetes/autoscaling/cluster-autoscaler.yaml
kubectl apply -f kubernetes/autoscaling/hpa.yaml
kubectl get pods -n kube-system -l app.kubernetes.io/name=cluster-autoscaler
kubectl get hpa -n devsync
```

Cluster Autoscaler scales nodes only when pending Pods cannot be scheduled
on current capacity. HPA scales application replicas based on CPU utilization.
The two controllers are complementary.

## Kubernetes add-ons

The cluster uses EKS-managed add-ons. Terraform sets `most_recent = true`
so EKS selects a compatible current add-on version for the cluster's
Kubernetes version.

| Add-on | Responsibility |
|---|---|
| `vpc-cni` | Assigns VPC IP addresses to pods and configures pod networking. |
| `coredns` | Provides in-cluster DNS so workloads can resolve Kubernetes Services by name. |
| `kube-proxy` | Programs node-level network rules used for Kubernetes Service traffic. |
| `eks-pod-identity-agent` | Runs the node agent that supports EKS Pod Identity credential delivery to pods. |
| `aws-ebs-csi-driver` | Provisions and attaches EBS volumes for Kubernetes PersistentVolumes, using Pod Identity for AWS permissions. |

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

Review the plan carefully. Increasing worker count from one to three and
changing the networking root from two to three AZs will increase AWS resource
usage and cost. If Terraform proposes to replace or destroy existing
networking resources, stop and review the plan before applying.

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
kubectl get nodes -o wide -L topology.kubernetes.io/zone
kubectl get pods -n kube-system -o wide
kubectl get daemonsets -n kube-system
kubectl get deployments -n kube-system
```

Expected observations:

- Three worker nodes should report `Ready`, with worker capacity in all three AZs.
- `aws-node` runs as a DaemonSet for VPC CNI on each worker.
- `kube-proxy` runs as a DaemonSet on each worker.
- CoreDNS runs as a Deployment in `kube-system`.
- The EKS Pod Identity Agent runs as a DaemonSet when enabled and healthy.

Use the actual output as the source of truth; pod replica counts can vary by
cluster version and configuration.

## Cost and security notes

- EKS has a per-cluster hourly charge, separate from EC2 worker-node, EBS,
  NAT Gateway, data-transfer, and CloudWatch Logs costs.
- Three `m7i-flex.large` On-Demand workers run at the configured minimum.
  They continue to incur charges while the cluster is running.
- The networking default creates one NAT Gateway per AZ for resilient
  private-subnet egress. NAT Gateways incur hourly and data-processing charges.
- For a lower-cost practice environment, explicitly set
  `single_nat_gateway = true` in the networking variables and understand
  that private-subnet egress then depends on one NAT Gateway.
- The public API endpoint is restricted to the supplied CIDR; never open it
  to `0.0.0.0/0`.
- Worker nodes are in private subnets.
- Keep Terraform state, plan files, credentials, and local variable files
  out of Git.
