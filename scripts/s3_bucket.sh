#!/usr/bin/env bash
# Create, inspect and delete the project's S3 data bucket with the AWS CLI.
#
# Why a script: AWS Academy Learner Lab denies s3:GetBucketObjectLockConfiguration,
# which Terraform's aws_s3_bucket resource reads after creating a bucket, so the
# bucket can't be managed by Terraform there. The AWS CLI calls below are allowed.
#
# Usage:
#   ./scripts/s3_bucket.sh create   # create + configure the bucket, upload the dataset
#   ./scripts/s3_bucket.sh status   # show versioning, encryption, public access, objects
#   ./scripts/s3_bucket.sh delete   # delete every object version, then the bucket
#
# Settings (environment variables, defaults match the Terraform variables):
#   PROJECT_NAME=bc-mlops  ENVIRONMENT=dev  AWS_REGION=us-east-1
#   DATASET_PATH=data/breast_cancer.csv
#   BUCKET_NAME=<override the derived name <project>-<environment>-data-<account id>>

set -euo pipefail

PROJECT_NAME="${PROJECT_NAME:-bc-mlops}"
ENVIRONMENT="${ENVIRONMENT:-dev}"
AWS_REGION="${AWS_REGION:-us-east-1}"
DATASET_PATH="${DATASET_PATH:-data/breast_cancer.csv}"
OWNER="${OWNER:-student}"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }
warn() { echo "WARNING: $*" >&2; }

check_prereqs() {
  command -v aws >/dev/null 2>&1 || die "AWS CLI not found. Install it with: brew install awscli"
  [[ "$PROJECT_NAME" =~ ^[a-z][a-z0-9-]{2,19}$ ]] \
    || die "PROJECT_NAME must be 3-20 lowercase letters, digits or hyphens, starting with a letter."
  case "$ENVIRONMENT" in dev|staging|prod) ;; *) die "ENVIRONMENT must be dev, staging or prod." ;; esac
  case "$AWS_REGION" in us-east-1|us-west-2) ;; *) die "AWS_REGION must be us-east-1 or us-west-2 (Learner Lab)." ;; esac
  aws sts get-caller-identity >/dev/null 2>&1 \
    || die "AWS credentials are missing or expired. Refresh ~/.aws/credentials from Learner Lab (AWS Details -> Show)."
}

resolve_bucket() {
  if [[ -n "${BUCKET_NAME:-}" ]]; then
    BUCKET="$BUCKET_NAME"
  else
    local account_id
    account_id="$(aws sts get-caller-identity --query Account --output text)"
    BUCKET="${PROJECT_NAME}-${ENVIRONMENT}-data-${account_id}"
  fi
  DATASET_KEY="datasets/$(basename "$DATASET_PATH")"
}

bucket_exists() {
  aws s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1
}

create() {
  [[ -f "$DATASET_PATH" ]] || die "Dataset not found at $DATASET_PATH (run from the repo root)."

  if bucket_exists; then
    info "Bucket $BUCKET already exists, re-applying its settings"
  else
    info "Creating bucket $BUCKET in $AWS_REGION"
    if [[ "$AWS_REGION" == "us-east-1" ]]; then
      aws s3api create-bucket --bucket "$BUCKET" --region "$AWS_REGION" >/dev/null
    else
      aws s3api create-bucket --bucket "$BUCKET" --region "$AWS_REGION" \
        --create-bucket-configuration "LocationConstraint=$AWS_REGION" >/dev/null
    fi
    aws s3api wait bucket-exists --bucket "$BUCKET"
  fi

  info "Enabling versioning"
  aws s3api put-bucket-versioning --bucket "$BUCKET" \
    --versioning-configuration Status=Enabled

  info "Enabling AES256 default encryption"
  aws s3api put-bucket-encryption --bucket "$BUCKET" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

  info "Blocking all public access"
  aws s3api put-public-access-block --bucket "$BUCKET" \
    --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

  info "Tagging bucket"
  aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging \
    "TagSet=[{Key=Project,Value=$PROJECT_NAME},{Key=Environment,Value=$ENVIRONMENT},{Key=Owner,Value=$OWNER},{Key=ManagedBy,Value=s3_bucket.sh}]" \
    || warn "Could not tag the bucket (may be restricted in Learner Lab); continuing."

  info "Uploading $DATASET_PATH to s3://$BUCKET/$DATASET_KEY"
  aws s3 cp "$DATASET_PATH" "s3://$BUCKET/$DATASET_KEY" \
    --sse AES256 --content-type text/csv --only-show-errors

  echo
  echo "Bucket:  $BUCKET"
  echo "Dataset: s3://$BUCKET/$DATASET_KEY"
}

status() {
  bucket_exists || die "Bucket $BUCKET does not exist. Run: ./scripts/s3_bucket.sh create"
  echo "Bucket:       $BUCKET"
  echo "Versioning:   $(aws s3api get-bucket-versioning --bucket "$BUCKET" --query Status --output text)"
  echo "Encryption:   $(aws s3api get-bucket-encryption --bucket "$BUCKET" \
    --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)"
  echo "Public block: $(aws s3api get-public-access-block --bucket "$BUCKET" \
    --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,IgnorePublicAcls,BlockPublicPolicy,RestrictPublicBuckets]' --output text)"
  echo "Objects:"
  aws s3 ls "s3://$BUCKET/" --recursive --human-readable
}

delete_versions_of() {
  # $1 is "Versions" or "DeleteMarkers"; deletes up to 1000 entries per pass.
  local kind="$1" payload
  while true; do
    payload="$(aws s3api list-object-versions --bucket "$BUCKET" --output json \
      --query "{Objects: ${kind}[0:1000].{Key: Key, VersionId: VersionId}, Quiet: \`true\`}")"
    if ! grep -q '"Key"' <<<"$payload"; then
      break
    fi
    aws s3api delete-objects --bucket "$BUCKET" --delete "$payload" >/dev/null
  done
}

delete() {
  if ! bucket_exists; then
    info "Bucket $BUCKET does not exist, nothing to delete"
    return
  fi
  info "Deleting all object versions in $BUCKET"
  delete_versions_of Versions
  delete_versions_of DeleteMarkers
  info "Deleting bucket $BUCKET"
  aws s3api delete-bucket --bucket "$BUCKET"
  echo "Deleted $BUCKET"
}

main() {
  local cmd="${1:-}"
  case "$cmd" in
    create|status|delete) ;;
    -h|--help|help|"") sed -n '2,18p' "$0"; exit 0 ;;
    *) die "Unknown command '$cmd'. Use create, status or delete." ;;
  esac
  check_prereqs
  resolve_bucket
  "$cmd"
}

main "$@"
