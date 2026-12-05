# The S3 data bucket is NOT created by Terraform.
#
# AWS Academy Learner Lab denies s3:GetBucketObjectLockConfiguration through a
# service control policy, and the aws_s3_bucket resource always reads that
# setting after creating a bucket, so `terraform apply` fails. The bucket is
# created, configured and deleted by scripts/s3_bucket.sh with the AWS CLI instead.
#
# Terraform only derives the same bucket name the script uses
# (<project>-<environment>-data-<account id>) so the EC2 instance can be tagged
# with it and the name appears in the outputs. No S3 API calls are made here.

data "aws_caller_identity" "current" {}

locals {
  data_bucket_name = (
    var.data_bucket_name != ""
    ? var.data_bucket_name
    : "${local.name_prefix}-data-${data.aws_caller_identity.current.account_id}"
  )
  dataset_key = "datasets/${basename(var.dataset_path)}"
}
