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

## Monitoring

The `kubernetes/monitoring/` directory contains the Helm values and installation guide for `kube-prometheus-stack`. It configures Prometheus, Grafana, Alertmanager, Node Exporter, and kube-state-metrics. Monitoring services are internal-only; Grafana is accessed through port-forwarding. AWS SES email routing is a follow-up configuration step. See [the monitoring guide](kubernetes/monitoring/README.md).

## Working principles

- Implement one phase at a time and validate it before moving forward.
- Understand individual AWS resources before relying on Terraform modules.
- Keep application source code and existing container images unchanged unless a change is explicitly agreed.
- Keep secrets and generated infrastructure state out of Git.
- Record important commands, decisions, and troubleshooting notes under `docs/`.

