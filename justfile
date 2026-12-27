# void homelab - task runner.
# Run `just` (no args) to list targets. Most targets need sudo on the host.

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

# Included files interpolate from their own `env_file:` entries.
compose := "docker compose -f services/docker-compose.yml --env-file .env"

default:
    @just --list

## ===== setup =====
# a new host, start to finish
setup: prepare up
prepare:
    sudo bash scripts/prepare.sh
env:
    sudo bash scripts/env.sh
media:
    sudo bash scripts/media.sh
# choose a new authelia password
password:
    sudo bash scripts/password.sh
    sudo docker restart authelia
# repair: hand the storage tree back to the container user
permissions:
    sudo bash scripts/permissions.sh

## ===== lifecycle =====
# the restarts are for apps that read their settings only at start
# pull the latest and apply it
deploy:
    git pull
    just up
    sudo {{compose}} restart caddy authelia homepage holyarrs
up: env
    sudo {{compose}} up -d --remove-orphans
    sudo bash scripts/post-start.sh
down:
    sudo {{compose}} down --remove-orphans
restart: down up

update:
    @echo "  [·] ===== update run: $(date -Is) ====="
    sudo {{compose}} pull --quiet
    sudo {{compose}} up -d --remove-orphans
    sudo docker image prune -f > /dev/null
    @echo "  [✓] images pulled; changed services recreated."

## ===== maintenance =====
# QBT_DRY_RUN is set explicitly: the container's own value beats a --dry-run flag
reaper := "exec -u $(id -u):$(id -g) -e QBT_DRY_RUN"
reaper_cmd := "qbit-manage python3 qbit_manage.py -r -tnhl -sl"

# show what the reaper would remove, touching nothing
reap-preview:
    sudo {{compose}} {{reaper}}=true {{reaper_cmd}}
# run the reaper now, for real, whatever REAP_DRY_RUN says
reap:
    sudo {{compose}} {{reaper}}=false {{reaper_cmd}}

## ===== check =====
validate:
    sudo bash scripts/validate.sh
sso-check:
    sudo bash scripts/check-sso.sh

## ===== inspect =====
ps:
    sudo {{compose}} ps
pull:
    sudo {{compose}} pull
logs service="":
    sudo {{compose}} logs -f --tail=200 {{service}}
