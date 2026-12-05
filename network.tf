resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

# Private subnet: no internet gateway and no public IPs, so the instance
# is not reachable from the internet.
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-private-subnet"
  }

  lifecycle {
    precondition {
      # A subnet must be smaller (larger prefix number) than its VPC.
      condition     = tonumber(split("/", var.subnet_cidr)[1]) > tonumber(split("/", var.vpc_cidr)[1])
      error_message = "subnet_cidr must be a smaller block inside vpc_cidr (e.g. a /24 inside a /16)."
    }
  }
}

# Security group with no inbound rules at all; only outbound traffic is allowed.
resource "aws_security_group" "app" {
  name        = "${local.name_prefix}-app-sg"
  description = "No inbound access; outbound only"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-app-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "all_outbound" {
  security_group_id = aws_security_group.app.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
