variable "aws_region" {
  description = "AWS region. AWS Academy Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "aws_region must be us-east-1 or us-west-2 (the regions Learner Lab allows)."
  }
}

variable "project_name" {
  description = "Short project name used in resource names and the S3 bucket name."
  type        = string
  default     = "bc-mlops"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,19}$", var.project_name))
    error_message = "project_name must be 3-20 characters: lowercase letters, digits and hyphens, starting with a letter (S3 bucket naming rules)."
  }
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "owner" {
  description = "Owner tag added to every resource."
  type        = string
  default     = "student"
}

variable "instance_type" {
  description = "EC2 instance type. Limited to small types that Learner Lab permits."
  type        = string
  default     = "t2.micro"

  validation {
    condition     = contains(["t2.micro", "t2.small", "t3.micro", "t3.small"], var.instance_type)
    error_message = "instance_type must be one of: t2.micro, t2.small, t3.micro, t3.small."
  }
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB."
  type        = number
  default     = 8

  validation {
    condition     = var.root_volume_size >= 8 && var.root_volume_size <= 30
    error_message = "root_volume_size must be between 8 and 30 GiB."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block, e.g. 10.20.0.0/16."
  }
}

variable "subnet_cidr" {
  description = "CIDR block for the private subnet. Must sit inside vpc_cidr."
  type        = string
  default     = "10.20.1.0/24"

  validation {
    condition     = can(cidrhost(var.subnet_cidr, 0))
    error_message = "subnet_cidr must be a valid IPv4 CIDR block, e.g. 10.20.1.0/24."
  }
}

variable "dataset_path" {
  description = "Local path of the dataset file that scripts/s3_bucket.sh uploads to S3."
  type        = string
  default     = "data/breast_cancer.csv"
}

variable "data_bucket_name" {
  description = "Name of the S3 data bucket created by scripts/s3_bucket.sh. Leave empty to use <project>-<environment>-data-<account id>."
  type        = string
  default     = ""

  validation {
    condition     = var.data_bucket_name == "" || can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.data_bucket_name))
    error_message = "data_bucket_name must be a valid S3 bucket name: 3-63 lowercase letters, digits, dots or hyphens."
  }
}
