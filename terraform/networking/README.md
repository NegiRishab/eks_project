# Phase 1 — EKS Networking

This Terraform root module creates the network foundation for the DevSync EKS project in `ap-southeast-2`.

## Architecture

- One VPC: `10.30.0.0/16`
- Two Availability Zones, selected from the available AZs in the configured region
- Two public subnets (`/24`): internet-facing load balancers
- Two private subnets (`/24`): EKS worker nodes
- One Internet Gateway
- One NAT Gateway by default, with an Elastic IP
- Public and private route tables and subnet associations
- EKS subnet-discovery tags for external and internal load balancers

The default configuration uses one NAT Gateway to reduce costs in this learning environment. Private-subnet traffic from both AZs can use the same NAT Gateway and may cross AZ boundaries. For stronger AZ-level resilience, set `single_nat_gateway = false` to create one NAT Gateway per AZ; this costs more.

## Subnet layout

| Subnet | Default CIDR | Purpose |
| --- | --- | --- |
| Public AZ 1 | `10.30.0.0/24` | Internet-facing load balancer |
| Public AZ 2 | `10.30.1.0/24` | Internet-facing load balancer |
| Private AZ 1 | `10.30.10.0/24` | EKS worker nodes |
| Private AZ 2 | `10.30.11.0/24` | EKS worker nodes |

## Remote state

The backend uses the S3 bucket created in `terraform/bootstrap`. Its state key is `networking/terraform.tfstate`.

From this directory, initialize the backend:

```bash
terraform init \
  -backend-config="bucket=eks-project-tfstate-307305050219-ap-southeast-2" \
  -backend-config="key=networking/terraform.tfstate" \
  -backend-config="region=ap-southeast-2" \
  -backend-config="profile=stack-of-dreams" \
  -backend-config="use_lockfile=true"
```

## Validate and deploy

Run these commands from `terraform/networking`:

```bash
terraform fmt -recursive
terraform validate
terraform plan
```

Review the plan before creating AWS resources. If it matches the intended architecture, apply it:

```bash
terraform apply
terraform output
```

## Important

- Do not commit `.tfstate`, plan files, credentials, or local variable files containing secrets.
- Keep the VPC and subnet IDs available for the EKS phase.
- Do not destroy this network while the EKS cluster or dependent resources still exist.
- NAT Gateways incur hourly and data-processing charges. Review the plan and expected costs before applying.
