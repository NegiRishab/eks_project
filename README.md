# DevSync on Amazon EKS

Hands-on AWS and Kubernetes learning project to migrate the existing DevSync application from EC2 Docker Compose to Amazon EKS using Terraform and Kubernetes manifests.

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

## Repository structure

```text
.
├── deployment/          # EC2 Docker Compose reference for application behavior
├── terraform/
│   ├── networking/      # Three-AZ VPC and subnet layout
│   ├── eks/             # EKS control plane, worker nodes, and add-ons
│   └── database/        # Private PostgreSQL RDS instance
├── kubernetes/
│   ├── namespaces/
│   ├── config/
│   ├── data/            # Redis and MongoDB workloads
│   ├── application/     # Frontend, backend, chat, and migration Job
│   ├── services/
│   ├── ingress/
│   ├── autoscaling/     # HPA and Cluster Autoscaler
│   └── monitoring/      # Prometheus/Grafana Helm values and guide
├── docs/
└── README.md
```

## Application migration principles

The `deployment/` directory is the reference for the application itself: existing images, ports, environment variables, and how frontend, backend, chat, and databases communicate. It is not copied literally into EKS. EC2 private-IP addressing and standalone MongoDB configuration are replaced by Kubernetes Services, StatefulSets, persistent volumes, and replica-set DNS.

The same application images and source code remain unchanged:

- Frontend: existing Nginx image, listening on port 8080.
- Main backend: existing NestJS image, listening on port 5000; uses PostgreSQL `DB_URL` and Redis.
- Chat: existing WebSocket image, listening on port 4000; uses MongoDB `MONGO_URI` and Redis.
- PostgreSQL: private Amazon RDS PostgreSQL instance provisioned by `terraform/database`.
- Redis: one ephemeral Kubernetes Deployment for the shared backend/chat cache and Pub/Sub.
- MongoDB: three data-bearing StatefulSet Pods forming replica set `rs0`, each with its own encrypted gp3 EBS volume.

Only the Chat Deployment receives `MONGO_URI`. The main backend does not use MongoDB and does not receive MongoDB connection settings.

## EKS availability design

The Terraform configuration now describes:

- Three Availability Zones with public and private subnets.
- Three On-Demand worker nodes across the private subnets.
- One NAT Gateway per AZ by default for private-subnet egress resilience.
- Three MongoDB data-bearing members with required anti-affinity across AZs.
- A PodDisruptionBudget that keeps at least two MongoDB Pods available during voluntary disruptions.

These settings increase AWS cost compared with the earlier one-worker/two-AZ learning configuration. Review Terraform plans and estimated charges before applying changes. The current live AWS resources are not changed merely by editing these files.

## Implementation plan

1. **Prerequisites and design** — verify AWS CLI, Terraform, kubectl, and access; understand the target architecture.
2. **Networking** — build the VPC, three-AZ public/private subnets, route tables, and required connectivity.
3. **EKS cluster** — provision the control plane and understand IAM roles and cluster networking.
4. **Worker nodes** — create the three-node managed node group and verify node readiness across AZs.
5. **Cluster access and add-ons** — configure kubectl access and install required cluster add-ons, including EBS CSI.
6. **Kubernetes fundamentals** — create namespaces, Deployments, StatefulSets, and Services; inspect pod and Service networking.
7. **Deploy DevSync** — deploy MongoDB replica set, Redis, migration Job, and existing frontend/backend/chat images.
8. **External access** — configure the AWS Load Balancer Controller and ingress, then test application routes.
9. **Validation and cleanup** — test service-to-service communication, failover, backup/restore, troubleshoot, estimate costs, and destroy practice infrastructure when finished.

## Monitoring

The `kubernetes/monitoring/` directory contains the Helm values and installation guide for `kube-prometheus-stack`. It configures Prometheus, Grafana, Alertmanager, Node Exporter, and kube-state-metrics. Monitoring services are internal-only; Grafana is accessed through port-forwarding. AWS SES email routing is a follow-up configuration step. See [the monitoring guide](kubernetes/monitoring/README.md).

## Working principles

- Implement one phase at a time and validate it before moving forward.
- Understand individual AWS resources before relying on Terraform modules.
- Keep application source code and existing container images unchanged unless a change is explicitly agreed.
- Keep secrets and generated infrastructure state out of Git.
- Record important commands, decisions, and troubleshooting notes under `docs/`.

## Current repository status

The existing VPC and EKS cluster were provisioned under the earlier learning configuration. The repository defaults have now been updated for three AZs, three worker nodes, and one NAT Gateway per AZ; these Terraform changes have **not** been applied to AWS yet.

The Kubernetes manifests now define a three-member MongoDB replica set with stable headless-Service DNS, per-member gp3 EBS PVCs, keyfile-based internal authentication, a replica-set initialization Job, and a PodDisruptionBudget. The application manifests keep PostgreSQL on RDS and keep MongoDB connection settings exclusively in the Chat Deployment.

Before applying workloads, review and apply the networking and EKS Terraform plans, provision PostgreSQL using `terraform/database`, retrieve its sensitive `DB_URL` output, verify worker placement in all three AZs and the EBS CSI add-on, create the Kubernetes Secrets and RDS CA ConfigMap, and initialize the MongoDB replica set. See [the EKS deployment guide](docs/devsync-kubernetes-deployment.md) for the exact sequence and remaining production-hardening work.
