# DevSync EKS autoscaling

This directory contains the Kubernetes-side autoscaling resources.

## Pod autoscaling (HPA)

`hpa.yaml` creates CPU-based HPAs for the frontend, backend, and chat Deployments.

| Deployment | Minimum | Maximum | CPU target |
|---|---:|---:|---:|
| frontend | 2 | 5 | 70% |
| backend | 2 | 5 | 70% |
| chat | 2 | 5 | 70% |

The target is a percentage of each container's CPU request, not node CPU capacity.
The Deployments must keep CPU requests configured. Metrics Server must be healthy
before HPA can calculate CPU utilization.

Apply and inspect:

```bash
kubectl apply -f kubernetes/autoscaling/hpa.yaml
kubectl get hpa -n devsync
kubectl describe hpa backend-hpa -n devsync
```

Scale-down has a five-minute stabilization window to reduce replica flapping.

## Node autoscaling (Cluster Autoscaler)

`cluster-autoscaler.yaml` installs the Cluster Autoscaler Deployment and its
Kubernetes RBAC. AWS IAM permissions, EKS Pod Identity association, and
Auto Scaling Group discovery tags are managed in `terraform/eks/cluster-autoscaler.tf`.

The existing managed node group keeps a minimum of three nodes to preserve
the MongoDB three-member placement requirement. Its configured maximum is
five nodes. Cluster Autoscaler can add nodes when Pods remain unschedulable
for lack of capacity; it does not scale nodes merely because CPU is high.

Follow the Terraform instructions in `terraform/eks/README.md` before
applying the Cluster Autoscaler Kubernetes manifest.

Verify:

```bash
kubectl get pods -n kube-system -l app.kubernetes.io/name=cluster-autoscaler
kubectl logs -n kube-system deployment/cluster-autoscaler
kubectl get hpa -n devsync
kubectl get nodes
```

## Important behavior

- HPA changes the desired replica count of application Deployments.
- Cluster Autoscaler changes the desired capacity of the EKS managed node
  group's EC2 Auto Scaling Group when pending Pods cannot fit on existing nodes.
- HPA and Cluster Autoscaler are complementary; neither replaces the other.
- MongoDB, Redis, and the migration Job are intentionally excluded from these
  application HPAs.
- Cluster Autoscaler scale-down is constrained by the node group's minimum of
  three and by PodDisruptionBudgets, local storage, and scheduling constraints.
- A higher node-group maximum is a capacity ceiling, not a guarantee that
  additional EC2 instances will be launched.
