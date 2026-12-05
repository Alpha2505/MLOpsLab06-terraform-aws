output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "ID of the private subnet."
  value       = aws_subnet.private.id
}

output "instance_id" {
  description = "ID of the EC2 instance."
  value       = aws_instance.app.id
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance."
  value       = aws_instance.app.private_ip
}

output "ami_id" {
  description = "Amazon Linux 2023 AMI that was looked up."
  value       = data.aws_ami.al2023.id
}

output "data_bucket_name" {
  description = "Name of the S3 data bucket (created by scripts/s3_bucket.sh)."
  value       = local.data_bucket_name
}

output "dataset_s3_uri" {
  description = "S3 URI the dataset is uploaded to by scripts/s3_bucket.sh."
  value       = "s3://${local.data_bucket_name}/${local.dataset_key}"
}
