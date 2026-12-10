# Terraform State Bucket Bootstrap

This root module creates the S3 bucket used as the remote Terraform backend for the rest of the DevSync EKS infrastructure.

## State strategy

**Bootstrap intentionally uses Terraform's default local backend.** It creates the S3 bucket that other Terraform roots need, so configuring that same bucket as its own backend would create a bootstrap dependency/circular setup.

Keep the bootstrap state file (terraform.tfstate) and its backup secure, encrypted, and outside Git. Never commit state files. For a larger production platform, manage this foundational state in a separately provisioned, centrally managed backend.

## Resources created

- S3 bucket with a globally unique name based on the AWS account ID and region
- Bucket versioning
- Server-side encryption (SSE-S3 / AES256)
- S3 Block Public Access
- Bucket-owner-enforced object ownership

The bucket has Terraform's prevent_destroy lifecycle protection.

## Initial creation

Run these commands from this directory:

    terraform init
    terraform fmt -check
    terraform validate
    terraform plan

Review the plan carefully, then create the bucket:

    terraform apply

The AWS profile and region default to stack-of-dreams and ap-southeast-2.

## Verify the remote-state bucket

After apply, confirm the bucket exists and that versioning and encryption are enabled. The networking root will use this bucket with its own independent state key:

    s3://eks-project-tfstate-307305050219-ap-southeast-2/networking/terraform.tfstate

## Important

- Do not commit local state files, state backups, plan files, credentials, or local variable files containing secrets.
- The bucket name and backend settings are not credentials. AWS credentials continue to come from the local AWS CLI profile.
- Keep this bucket; it stores the remote state used to manage the networking and EKS infrastructure.
- Do not destroy this bucket while any Terraform root still uses it as a backend.
