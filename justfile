# void homelab - task runner.
# Run `just` (no args) to list commands. Recipes call sudo themselves: never run `sudo just`.

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

compose := "docker compose -f services/docker-compose.yml --env-file .env"

# list these commands
default:
    @just --list --unsorted

## ===== setup =====
# a new host, start to finish
setup: && up
    sudo bash scripts/host/prepare.sh
# choose a new authelia password
password:
    sudo bash scripts/apps/authelia-password.sh
    sudo docker restart authelia

## ===== backup =====
# back up app state and photos to S3 now
backup:
    sudo bash scripts/backup.sh
# bring everything back from S3; on a new host, run this instead of setup
restore:
    sudo bash scripts/host/prepare.sh
    sudo bash scripts/restore.sh
    just up
    just backup
    @echo "  last step: open Immich, choose 'Restore from backup' and pick the newest one"

## ===== lifecycle =====
# the restart is for apps that read their settings files only at start
# start everything and apply any change
up:
    sudo bash scripts/lifecycle/pre-start.sh
    sudo {{compose}} up -d --remove-orphans
    sudo bash scripts/lifecycle/post-start.sh
    sudo {{compose}} restart caddy authelia homepage holyarrs immich-server
# stop everything
down:
    sudo {{compose}} down --remove-orphans
# recreate every container
restart: down up

# pull new images and apply them
update: && up _prune
    sudo {{compose}} pull --quiet
_prune:
    sudo docker image prune -f > /dev/null

## ===== check =====
# check scripts, compose files and Caddyfile
validate:
    sudo bash scripts/check/validate.sh

## ===== inspect =====
# show every container and its health
status:
    sudo {{compose}} ps -a
# follow logs, for everything or one service
logs service="":
    sudo {{compose}} logs -f --tail=200 {{service}}
