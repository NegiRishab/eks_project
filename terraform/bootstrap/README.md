# Terraform State Bucket Bootstrap

This configuration creates the S3 bucket that stores Terraform state for the DevSync EKS learning project.

## Why bootstrap starts with local state

The S3 backend bucket must exist before Terraform can initialize an S3 backend. Therefore, the first bootstrap apply uses Terraform's default local state. Once the bucket exists, the local bootstrap state must be migrated into S3.

## Resources created

- S3 bucket with a globally unique name based on the AWS account ID and region
- Bucket versioning
- Server-side encryption (SSE-S3 / AES256)
- S3 Block Public Access
- Bucket-owner-enforced object ownership

The bucket has Terraform's `prevent_destroy` lifecycle protection.

## Initial creation

Run these commands from this directory:

```bash
terraform init
terraform validate
terraform plan
terraform apply
```

The AWS profile and region default to `stack-of-dreams` and `ap-southeast-2`.

## Migrate bootstrap state to S3

After the bucket has been created successfully, initialize the S3 backend using the committed backend configuration:

```bash
terraform init -migrate-state -backend-config=backend.hcl
```

When Terraform asks whether to copy the existing local state to the new S3 backend, confirm the migration. Verify that initialization completes successfully before continuing.

The state object is stored at:

```
s3://eks-project-tfstate-307305050219-ap-southeast-2/bootstrap/terraform.tfstate
```

## Important

- Do not commit local state files, state backups, plan files, credentials, or local variable files containing secrets.
- The backend configuration contains only non-secret settings. AWS credentials continue to come from the local AWS CLI profile.
- Keep this bucket; it stores the state used to manage the infrastructure.
