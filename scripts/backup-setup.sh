#!/bin/bash
# Turns on void's backups: creates the S3 bucket and its key, saves them in void's
# .env and runs the first backup. Run it on your computer, not on void.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
source scripts/lib.sh

export AWS_REGION=ca-central-1
command -v aws >/dev/null || die "install the aws cli first"

configured=$(ssh void 'cd infrastructure && git pull -q --ff-only && . scripts/lib.sh && { env_has_value RESTIC_PASSWORD && echo yes || echo no; }')
if [ "$configured" = no ]; then
    aws sts get-caller-identity >/dev/null 2>&1 || aws login
    account=$(aws sts get-caller-identity --query Account --output text)

    info "creating the bucket..."
    aws cloudformation deploy --template-file aws/backup.yaml \
        --stack-name void-backup --capabilities CAPABILITY_NAMED_IAM
    read -r id secret < <(aws iam create-access-key --user-name void-backup \
        --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)

    # stdin keeps the secrets out of the process list
    printf '%s\n' \
        "RESTIC_REPOSITORY=s3:s3.$AWS_REGION.amazonaws.com/void-backups-$account" \
        "AWS_ACCESS_KEY_ID=$id" \
        "AWS_SECRET_ACCESS_KEY=$secret" \
        "RESTIC_PASSWORD=$(openssl rand -hex 32)" |
        ssh void 'cd infrastructure && . scripts/lib.sh && while IFS="=" read -r k v; do env_set "$k" "$v"; done'
    sleep 15    # AWS takes a few seconds to accept a new key
fi

echo
ssh void "grep -E '^(RESTIC|AWS)_' infrastructure/.env"
echo
warn "save these four lines in KeePass: without them nobody can open the backup"
read -rp "  press enter once they are saved; the apps on void then stop while it uploads "

ssh -t void 'cd infrastructure && sudo bash scripts/backup.sh'
