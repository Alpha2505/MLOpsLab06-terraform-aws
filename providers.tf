provider "aws" {
  region = var.aws_region

  # Every resource gets these tags automatically, so cost and ownership
  # are traceable in the AWS console.
  default_tags {
    tags = local.common_tags
  }
}
