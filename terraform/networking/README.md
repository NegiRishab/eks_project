# Phase 1 — EKS Networking

This Terraform root module creates the network foundation for the DevSync EKS project in ap-southeast-2.

## Architecture

- One VPC: 10.30.0.0/16
- Two Availability Zones, selected from the available AZs in the configured region
- Two public subnets (/24): internet-facing load balancers
- Two private subnets (/24): EKS worker nodes
- One Internet Gateway
- One NAT Gateway by default, with an Elastic IP
- Public and private route tables and subnet associations
- EKS subnet-discovery tags for external and internal load balancers

The default configuration uses one NAT Gateway to reduce costs in this learning environment. Private-subnet traffic from both AZs can use the same NAT Gateway and may cross AZ boundaries. For stronger AZ-level resilience, set single_nat_gateway = false to create one NAT Gateway per AZ; this costs more.

## Subnet layout

| Subnet | Default CIDR | Purpose |
| --- | --- | --- |
| Public AZ 1 | 10.30.0.0/24 | Internet-facing load balancer |
| Public AZ 2 | 10.30.1.0/24 | Internet-facing load balancer |
| Private AZ 1 | 10.30.10.0/24 | EKS worker nodes |
| Private AZ 2 | 10.30.11.0/24 | EKS worker nodes |

## Remote state

This root uses the S3 bucket created by terraform/bootstrap. Its S3 backend is configured directly in backend.tf; there is no separate backend HCL file.

The backend uses:
- Bucket: eks-project-tfstate-307305050219-ap-southeast-2
- State key: networking/terraform.tfstate
- Region: ap-southeast-2
- S3 native state locking: enabled with use_lockfile = true
- Server-side encryption: enabled

The bootstrap root deliberately keeps its own state local because it creates this backend bucket. Each subsequent independent infrastructure root (networking, EKS, and add-ons) must use a unique state key in the shared bucket. Reusable child modules do not configure their own backend.

## Initialize the backend

Run these commands from this directory after the bootstrap bucket has been created:

    terraform init

If this directory was previously initialized with a different backend configuration, Terraform may ask to migrate or reconfigure state. **Do not select reconfigure or discard state blindly.** If there is an existing local state, inspect it and use terraform init -migrate-state to copy it to the S3 backend.

The state object is stored at:

    s3://eks-project-tfstate-307305050219-ap-southeast-2/networking/terraform.tfstate

## Validate and deploy

Run these commands from terraform/networking:

    terraform fmt -check -recursive
    terraform validate
    terraform plan

Review the complete plan before creating AWS resources. If it matches the intended architecture, apply it:

    terraform apply
    terraform output

## Important

- Do not commit .tfstate, state backups, plan files, credentials, or local variable files containing secrets.
- Keep the VPC and subnet IDs available for the EKS phase.
- Do not destroy this network while the EKS cluster or dependent resources still exist.
- NAT Gateways incur hourly and data-processing charges. Review the plan and expected costs before applying.
- In a production CI/CD environment, prefer short-lived IAM role credentials (for example, an assumed role/OIDC role) over a developer-specific AWS CLI profile.
