# Terraform State Bucket Bootstrap

This configuration creates the S3 bucket that will store Terraform state for the DevSync EKS learning project.

## Why bootstrap uses local state first

The S3 backend bucket must exist before Terraform can initialize an S3 backend. Therefore, this first configuration intentionally starts with Terraform's default local state. After the bucket is created and verified, we will add the S3 backend configuration and migrate this bootstrap state into the bucket.

## Resources created

- S3 bucket with a globally unique name based on the AWS account ID and region
- Bucket versioning
- Server-side encryption (SSE-S3 / AES256)
- S3 Block Public Access
- Bucket-owner-enforced object ownership

The bucket has Terraform's `prevent_destroy` lifecycle protection.

## Apply

Run these commands from this directory:

```bash
terraform init
terraform validate
terraform plan
terraform apply
```

The AWS profile and region default to `stack-of-dreams` and `ap-southeast-2`.

After applying, record the `state_bucket_name` output. We will use it to configure the S3 backend and migrate the local bootstrap state.

**Do not commit local state files or any state backups to Git.**
