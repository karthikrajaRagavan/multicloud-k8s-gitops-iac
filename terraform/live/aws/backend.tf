# State lives in an S3 bucket with versioning and encryption turned on. use_lockfile enables S3
# native state locking (Terraform 1.10 and later), so no DynamoDB table is needed. Bucket, key and
# region are passed at init time:
#   terraform init -backend-config=dev.tfbackend
terraform {
  backend "s3" {
    use_lockfile = true
    encrypt      = true
  }
}
