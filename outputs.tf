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

output "bucket_name" {
  description = "Name of the S3 data bucket."
  value       = aws_s3_bucket.data.bucket
}

output "dataset_s3_uri" {
  description = "S3 URI of the uploaded dataset."
  value       = "s3://${aws_s3_bucket.data.bucket}/${aws_s3_object.dataset.key}"
}
