# void homelab - task runner.
# Run `just` (no args) to list targets. Most targets need sudo on the host.

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

compose := "docker compose -f services/docker-compose.yml --env-file .env"

default:
    @just --list

## ===== setup =====
# a new host, start to finish
setup: && up
    sudo bash scripts/prepare.sh
# choose a new authelia password
password:
    sudo bash scripts/password.sh
    sudo docker restart authelia
# repair: hand the storage tree back to the container user
permissions:
    sudo bash scripts/permissions.sh
# provision the S3 backup bucket and IAM user (run where aws cli is logged in)
backup-aws:
    aws cloudformation deploy --template-file aws/backup.yaml --stack-name void-backup --capabilities CAPABILITY_NAMED_IAM
    @echo "RESTIC_REPOSITORY=$(aws cloudformation describe-stacks --stack-name void-backup --query 'Stacks[0].Outputs[0].OutputValue' --output text)"
    @if [ "$(aws iam list-access-keys --user-name void-backup --query 'length(AccessKeyMetadata)' --output text)" = 0 ]; then \
        read -r id secret < <(aws iam create-access-key --user-name void-backup --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text); \
        printf 'AWS_ACCESS_KEY_ID=%s\nAWS_SECRET_ACCESS_KEY=%s\n' "$id" "$secret"; \
    fi

## ===== lifecycle =====
# the restart is for apps that read their settings files only at start
# start everything and apply any change
up:
    sudo bash scripts/env.sh
    sudo {{compose}} up -d --remove-orphans
    sudo bash scripts/post-start.sh
    sudo {{compose}} restart caddy authelia homepage holyarrs immich-server backrest
# stop everything
down:
    sudo {{compose}} down --remove-orphans
# recreate every container
restart: down up

# pull new images and apply them
update:
    @echo "  [·] ===== update run: $(date -Is) ====="
    sudo {{compose}} pull --quiet
    sudo {{compose}} up -d --remove-orphans
    sudo docker image prune -f > /dev/null
    @echo "  [✓] images pulled; changed services recreated."

## ===== check =====
# check scripts, compose files and Caddyfile
validate:
    sudo bash scripts/validate.sh

## ===== inspect =====
# follow logs, for everything or one service
logs service="":
    sudo {{compose}} logs -f --tail=200 {{service}}
