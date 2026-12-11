# DevSync on Amazon EKS

Hands-on AWS and Kubernetes learning project to deploy the existing DevSync application on Amazon EKS using Terraform and Kubernetes manifests.

## Project goals

- Understand the AWS networking and IAM foundations required by EKS.
- Provision infrastructure with Terraform while learning the AWS resources behind it.
- Deploy the existing DevSync container images without changing application code or rebuilding images.
- Practice Kubernetes workloads, Services, ingress, service discovery, and troubleshooting.
- Document architecture, implementation decisions, and useful commands.

## Environment

| Setting | Value |
| --- | --- |
| AWS region | `ap-southeast-2` |
| AWS CLI profile | `stack-of-dreams` |
| Git branch | `main` |
| Application images | Existing DevSync images on Docker Hub |

Never commit credentials, kubeconfig files, Terraform state, state backups, or application secrets.

## Planned repository structure

```text
.
├── terraform/
│   ├── networking/
│   ├── eks/
│   └── addons/
├── kubernetes/
│   ├── namespaces/
│   ├── config/
│   ├── data/
│   ├── application/
│   ├── services/
│   └── ingress/
├── docs/
└── README.md
```

Directories will be added as each phase is implemented.

## Implementation plan

1. **Prerequisites and design** — verify AWS CLI, Terraform, kubectl, and access; understand the target architecture.
2. **Networking** — build the VPC, public and private subnets across Availability Zones, route tables, and required connectivity.
3. **EKS cluster** — provision the control plane and understand IAM roles and cluster networking.
4. **Worker nodes** — create a managed node group and verify node readiness.
5. **Cluster access and add-ons** — configure kubectl access and install required cluster add-ons.
6. **Kubernetes fundamentals** — create namespaces, Deployments, and Services; inspect pod and Service networking.
7. **Deploy DevSync** — deploy the existing frontend, backend, chat, and supporting components using existing images.
8. **External access** — configure the AWS Load Balancer Controller and ingress, then test application routes.
9. **Validation and cleanup** — test service-to-service communication, troubleshoot, estimate costs, and destroy practice infrastructure when finished.

## Working principles

- Implement one phase at a time and validate it before moving forward.
- Understand individual AWS resources before relying on Terraform modules.
- Keep application source code and existing container images unchanged unless a change is explicitly agreed.
- Keep secrets and generated infrastructure state out of Git.
- Record important commands, decisions, and troubleshooting notes under `docs/`.

## Status

The VPC, EKS control plane, managed worker node group, and core EKS add-ons have been provisioned through Terraform. DevSync Kubernetes manifests now define Redis (ephemeral Deployment), MongoDB (single-replica StatefulSet with gp3 EBS PVC), the existing application Deployments/Services, and the RDS migration Job. Worker-node readiness, the EBS CSI add-on, secrets, and the RDS CA ConfigMap must be verified before applying workloads.
