# DevSync PostgreSQL RDS

This Terraform root provisions the PostgreSQL database used by the DevSync
backend and migration Job. PostgreSQL remains AWS-managed; no PostgreSQL Pod
is deployed in Kubernetes.

## Design

- PostgreSQL 16; latest available minor version in the selected region.
- Default instance class: `db.t3.micro`; verify account pricing and regional availability.
- 20 GiB encrypted gp3 storage, autoscaling up to 100 GiB.
- Single-AZ for this learning environment, not production HA.
- Private DB subnet group using the VPC private subnets.
- Public accessibility disabled.
- TCP/5432 ingress only from the EKS worker-node security group.
- One-day automated backup retention.
- Terraform generates the master password and marks the DB URL output sensitive.
- Destroying the DB creates a final snapshot; that snapshot remains billable until separately deleted.

The password is stored in Terraform state because Terraform manages the RDS
master password. Keep the S3 backend private and encrypted. Never commit state,
plan files, or output values to Git.

## Dependencies

This root reads VPC ID/private subnet IDs from networking state and the EKS
worker-node security group ID from EKS state. Apply networking and EKS first.
The EKS root must have been applied after adding its `node_security_group_id`
output.

## Create the database

Run from this directory:

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review the plan and AWS charges before applying:

```bash
terraform apply
```

RDS may take several minutes to become available.

## Get the DB URL

Retrieve the sensitive value locally without printing it:

```bash
export DB_URL="$(terraform output -raw db_url)"
```

Use this value for `DB_URL` when running
`kubernetes/config/create-secrets.sh`.

If sourcing a local `.env` file, do not allow a placeholder DB_URL in that
file to overwrite the value retrieved from Terraform. Source the file first,
then export the Terraform output.

The URL uses `sslmode=verify-full`. The backend and migration Job also mount
the AWS RDS global CA bundle through the `rds-ca-bundle` ConfigMap.

## Destroying the learning database

Destroying RDS creates a final snapshot. The snapshot is a separate AWS
resource and continues to incur storage charges until deleted. Review and
remove it separately only when you are certain the data is no longer needed.

```bash
terraform destroy
```

This root does not destroy the VPC or EKS cluster.