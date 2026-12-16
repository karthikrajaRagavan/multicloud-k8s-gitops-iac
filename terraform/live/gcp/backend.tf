# State lives in a GCS bucket with object versioning turned on. GCS locks the state natively, so
# two runs cannot write at the same time. Bucket and prefix are passed at init time:
#   terraform init -backend-config=dev.tfbackend
# Create the bucket once, outside this configuration, with versioning and uniform access.
terraform {
  backend "gcs" {}
}
