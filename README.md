# MLOps Lab - Terraform Infrastructure for an ML Data Pipeline on AWS

This lab is based on the course's Terraform Beginner Lab (AWS) and uses Terraform to create, inspect and destroy AWS infrastructure as code. The course lab creates a single EC2 instance, a VPC and a subnet from one `main.tf` with hard-coded values. Instead, I provision the infrastructure an ML project needs: a private network and a hardened EC2 instance, plus an encrypted, versioned S3 bucket that stores the project's training dataset (the Wisconsin Breast Cancer dataset).

> **Note on the AWS account used:** I don't have a personal AWS account, so this lab runs on an **AWS Academy Learner Lab account from another course**. Learner Lab has a restriction that **prevents Terraform from creating S3 buckets** (details below). Because of this, **only the S3 bucket is created by a separate script** (`scripts/s3_bucket.sh`). Everything else (VPC, subnet, security group, EC2 instance) is created and destroyed by Terraform as the lab intends.

## Why the S3 bucket is created by a script

When Terraform creates an S3 bucket, it immediately reads the bucket's settings back, including a setting called *object lock configuration*. Learner Lab blocks that one read for all students through an AWS organization policy, so `terraform apply` fails with this error even though the configuration is correct:

```
AccessDenied: ... not authorized to perform: s3:GetBucketObjectLockConfiguration ...
with an explicit deny in a service control policy
```

This can't be fixed from Terraform, because the provider always makes that call. The AWS CLI doesn't need it, so `scripts/s3_bucket.sh` uses the AWS CLI to create the bucket with the same settings I had in Terraform (versioning, encryption, blocked public access, tags) and to upload the dataset. Terraform still knows the bucket's name, so it shows it in the outputs and tags the EC2 instance with it. On a regular AWS account, the bucket could go back into Terraform without changing anything else.

## Modifications from Original Lab

The original lab (`Terraform_Labs/AWS/Lab1_Beginner` in the course repo) is a single `main.tf` that creates one EC2 instance from a hard-coded AMI ID, plus a VPC and a subnet, with credentials from IAM access keys. It has no variables, outputs, data storage or tests. My changes:

- **Purpose:** infrastructure for an ML workflow (compute + dataset storage) instead of a standalone EC2 instance.
- **AMI lookup:** the original hard-codes an AMI ID, which breaks when AWS retires it. This version uses a `data "aws_ami"` lookup for the latest Amazon Linux 2023 image.
- **Hardened EC2 instance:** placed in a private subnet with no public IP, IMDSv2 required, encrypted gp3 root volume, and a security group with no inbound rules (outbound only). The instance is tagged with the name of the data bucket it uses.
- **S3 data bucket and dataset (new):** an encrypted, versioned, private bucket holding `data/breast_cancer.csv` (569 rows, 30 features + label) under `datasets/`. Created by `scripts/s3_bucket.sh` because of the Learner Lab restriction explained above. The script also shows the bucket's settings (`status`) and deletes every object version before deleting the bucket (`delete`).
- **Variables with validation:** region, project name, environment, instance type, volume size, CIDR blocks and the bucket name are variables in `variables.tf`. Invalid values (a region Learner Lab doesn't allow, a large instance type, a project name that would make an invalid bucket name, a malformed CIDR) are rejected before anything is created. A precondition also checks that the subnet fits inside the VPC.
- **Tagging:** `default_tags` on the provider adds Project, Environment, Owner and ManagedBy tags to every resource, and each resource gets a consistent `<project>-<environment>-<resource>` Name tag.
- **Outputs:** `outputs.tf` prints the VPC, subnet, instance, private IP, AMI, data bucket name and dataset S3 URI after `apply`.
- **File layout:** the configuration is split by concern (`network.tf`, `compute.tf`, `storage.tf`, ...) instead of one file.
- **Learner Lab credentials:** the original lab creates IAM access keys, which Learner Lab accounts can't do. The steps below use the lab's temporary credentials instead.
- **Tests:** a `terraform test` suite in `tests/` using a mock AWS provider, so it runs offline with no credentials and creates nothing. The original lab has no tests.

## Project structure

```
├── data/
│   └── breast_cancer.csv        dataset uploaded to S3
├── docs/screenshots/            screenshots
├── scripts/
│   └── s3_bucket.sh             creates, inspects and deletes the S3 data bucket
├── tests/
│   ├── defaults.tftest.hcl      checks the resources Terraform would create
│   └── validation.tftest.hcl    checks that invalid inputs are rejected
├── versions.tf                  Terraform and provider versions
├── providers.tf                 AWS provider with default tags
├── variables.tf                 input variables with validation
├── main.tf                      shared locals (name prefix, tags)
├── network.tf                   VPC, private subnet, security group
├── compute.tf                   AMI lookup and EC2 instance
├── storage.tf                   works out the data bucket name (no S3 calls)
├── outputs.tf                   values printed after apply
├── terraform.tfvars.example     example variable values
└── README.md
```

## Resources created

| Resource | Created by | Name | Purpose |
|---|---|---|---|
| VPC | Terraform | `bc-mlops-dev-vpc` | Isolated network (10.20.0.0/16) |
| Subnet | Terraform | `bc-mlops-dev-private-subnet` | Private subnet (10.20.1.0/24), no public IPs |
| Security group + egress rule | Terraform | `bc-mlops-dev-app-sg` | No inbound rules, outbound only |
| EC2 instance | Terraform | `bc-mlops-dev-ec2` | t2.micro, Amazon Linux 2023, IMDSv2, encrypted root volume |
| S3 bucket | `s3_bucket.sh` | `bc-mlops-dev-data-<account id>` | Dataset storage: versioned, encrypted, private |
| S3 object | `s3_bucket.sh` | `datasets/breast_cancer.csv` | The training dataset |

## How to run this project on a new laptop

Commands are for macOS. On Windows, use Git Bash or WSL.

**1. Install Terraform (1.7+) and the AWS CLI**

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform awscli
```

**2. Get the code**

```bash
git clone https://github.com/Alpha2505/MLOpsLab06-terraform-aws.git
cd MLOpsLab06-terraform-aws
```

**3. Run the tests** (no AWS account needed)

```bash
terraform init
terraform test
```

**4. Add AWS credentials.** Start the Learner Lab, click **AWS Details** → **Show** next to AWS CLI, and paste the `[default]` block into `~/.aws/credentials`. Check it works:

```bash
aws sts get-caller-identity
```

The credentials expire when the lab session ends, so refresh them each session.

**5. Create the infrastructure**

```bash
terraform apply                  # VPC, subnet, security group, EC2 (type "yes")
./scripts/s3_bucket.sh create    # S3 bucket + dataset upload
./scripts/s3_bucket.sh status    # confirm bucket settings and the dataset
```

**6. Delete everything when done**

```bash
./scripts/s3_bucket.sh delete
terraform destroy                # type "yes"
```

To change settings, copy `terraform.tfvars.example` to `terraform.tfvars` and edit it. If you change the project name, environment or region, set the same values for the script, e.g. `PROJECT_NAME=my-project ./scripts/s3_bucket.sh create`.

## Screenshots

Tests passing: `terraform test` shows 12 passed, 0 failed

![Terraform tests](docs/screenshots/terraform-test.png)

`terraform apply` finishing with the outputs: VPC, subnet, instance, AMI, data bucket and dataset URI

![Terraform apply](docs/screenshots/apply.png)

AWS console: the EC2 instance `bc-mlops-dev-ec2` with only a private IP and the project tags

![EC2 instance](docs/screenshots/ec2.png)

AWS console: the S3 bucket created by the script, with `breast_cancer.csv` under `datasets/`

![S3 bucket](docs/screenshots/s3.png)

`terraform destroy` removing all Terraform resources after the bucket was deleted with the script

![Terraform destroy](docs/screenshots/destroy.png)

## Tests

```bash
terraform init
terraform test
```

All 12 tests pass. They use a mock AWS provider, so they need no credentials and create nothing in AWS.

`defaults.tftest.hcl` checks that the network is private (no public IPs on the subnet), the instance is hardened (no public IP, IMDSv2 required, encrypted root volume, correct Name tag), the data bucket name is derived from the account ID exactly as the script derives it, the dataset URI and the instance's DataBucket tag point to that bucket, the bucket name can be overridden, and custom variables flow through to instance types, tags and the bucket name.

`validation.tftest.hcl` checks that Terraform rejects a region outside Learner Lab's allowed regions, a large instance type, an unknown environment, a project name that would make an invalid bucket name, a malformed CIDR, a subnet larger than its VPC, and an invalid bucket name.

## Results

Everything was deployed to the Learner Lab account in `us-east-1`.

`terraform output` after `terraform apply`:

```
ami_id              = "ami-0f89c34c58de6af79"
data_bucket_name    = "bc-mlops-dev-data-821501456306"
dataset_s3_uri      = "s3://bc-mlops-dev-data-821501456306/datasets/breast_cancer.csv"
instance_id         = "i-0b7a0cbf823f25a7b"
instance_private_ip = "10.20.1.174"
subnet_id           = "subnet-0cfa529ddc51512de"
vpc_id              = "vpc-01ff34dc2df18c6a3"
```

`./scripts/s3_bucket.sh status` after creating the bucket:

```
Bucket:       bc-mlops-dev-data-821501456306
Versioning:   Enabled
Encryption:   AES256
Public block: True  True  True  True
Objects:
2026-12-05 14:53:30  117.0 KiB datasets/breast_cancer.csv
```

- The AMI lookup found the current Amazon Linux 2023 image (`ami-0f89c34c58de6af79`), so no AMI ID is hard-coded.
- The instance only has a private IP (`10.20.1.174`) inside the private subnet, and the console shows no public IP.
- The bucket name Terraform derived matches the bucket the script created, and the EC2 instance's `DataBucket` tag points to it.
- The bucket has versioning, AES256 encryption and all four public access blocks turned on, and holds the dataset under `datasets/`.
- After taking the screenshots, `./scripts/s3_bucket.sh delete` and `terraform destroy` removed everything, so nothing is left running on the Learner Lab account.
