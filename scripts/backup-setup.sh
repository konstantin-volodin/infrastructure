#!/bin/bash
# Creates the S3 bucket for void's backups and the keys to use it.
# Run it on your computer, not on void.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
source scripts/lib.sh

export AWS_REGION=ca-central-1
command -v aws >/dev/null || die "install the aws cli first"
aws sts get-caller-identity >/dev/null 2>&1 || aws login
account=$(aws sts get-caller-identity --query Account --output text)

info "creating the bucket..."
aws cloudformation deploy --template-file aws/backup.yaml \
    --stack-name void-backup --capabilities CAPABILITY_NAMED_IAM
read -r id secret < <(aws iam create-access-key --user-name void-backup \
    --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)

echo
echo "RESTIC_REPOSITORY=s3:s3.$AWS_REGION.amazonaws.com/void-backups-$account"
echo "AWS_ACCESS_KEY_ID=$id"
echo "AWS_SECRET_ACCESS_KEY=$secret"
echo "RESTIC_PASSWORD=$(openssl rand -hex 32)"
echo
warn "save these four lines in KeePass: without them nobody can open the backup"
info "then run 'just backup' on void and paste them"
