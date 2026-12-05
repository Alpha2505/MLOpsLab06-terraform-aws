# S3 bucket names are global, so a random suffix avoids name collisions.
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "data" {
  bucket = "${local.name_prefix}-data-${random_id.bucket_suffix.hex}"

  # Lets `terraform destroy` remove the bucket even though versioning keeps
  # old object versions. Fine for a lab; you would not do this for real data.
  force_destroy = true

  tags = {
    Name = "${local.name_prefix}-data"
  }
}

resource "aws_s3_bucket_versioning" "data" {
  bucket = aws_s3_bucket.data.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  bucket = aws_s3_bucket.data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket = aws_s3_bucket.data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Upload the training dataset. etag makes Terraform re-upload it when the file changes.
resource "aws_s3_object" "dataset" {
  bucket       = aws_s3_bucket.data.id
  key          = "datasets/${basename(var.dataset_path)}"
  source       = var.dataset_path
  etag         = filemd5(var.dataset_path)
  content_type = "text/csv"

  # Make sure encryption and versioning are in place before the first upload.
  depends_on = [
    aws_s3_bucket_versioning.data,
    aws_s3_bucket_server_side_encryption_configuration.data,
  ]
}
