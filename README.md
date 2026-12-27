# void

Reproducible, container-first homelab. Infrastructure as code.

## Prerequisites

- Ubuntu Server 24.04 LTS or later
- ProtonVPN OpenVPN credentials and a Tailscale account

## Quick start

Do the [steps before setup](docs/setup.md#before-just-setup) first: it turns off SSH password login.

```bash
sudo apt install just
git clone https://github.com/Konstantin-Volodin/infrastructure.git
cd infrastructure

just setup      # asks for VPN and Tailscale logins, does the rest
```

After that, `just up` applies any change and is safe to rerun.

## Docs

- [Manual steps](docs/setup.md): what to do by hand, before and after `just setup`
- [Storage](docs/storage.md): what lives where, deleting media, starting over
- [Roadmap and hardware](docs/roadmap.md)

## Commands

| Command                  | What it does                              | Script                                                         |
|--------------------------|-------------------------------------------|----------------------------------------------------------------|
| `just`                   | show all available commands               | [justfile](justfile)                                           |
| `just setup`             | new host, start to finish                 | [justfile](justfile)                                           |
| `just prepare`           | linux setup                               | [scripts/prepare.sh](scripts/prepare.sh)                       |
| `just env`               | sync .env file                            | [scripts/env.sh](scripts/env.sh)                               |
| `just media`             | wire up media stack mesh                  | [scripts/media.sh](scripts/media.sh)                           |
| `just password`          | choose a new Authelia password            | [scripts/password.sh](scripts/password.sh)                     |
| `just user`              | add someone, or send a new password link  | [scripts/user.sh](scripts/user.sh)                             |
| `just permissions`       | repair storage tree ownership             | [scripts/permissions.sh](scripts/permissions.sh)               |
| `just reap-preview`      | show what `just reap` would remove        | [qbit-manage.yml](services/media-automation/qbit-manage.yml)   |
| `just reap`              | remove torrents whose media was deleted   | [qbit-manage.yml](services/media-automation/qbit-manage.yml)   |
| `just validate`          | check scripts, compose files, Caddyfile   | [scripts/validate.sh](scripts/validate.sh)                     |
| `just sso-check`         | check apps can reach Authelia over TLS    | [scripts/check-sso.sh](scripts/check-sso.sh)                   |
| `just up/down/restart`   | service management                        | [scripts/post-start.sh](scripts/post-start.sh)                 |
| `just update`            | pull images, recreate only what changed   | [justfile](justfile)                                           |
| `just logs [svc]`        | logs for the stack, or one service        |                                                                |
| `just ps`                | show running services                     |                                                                |
| `just pull`              | pull latest images                        |                                                                |

## Services

| Service                  | URL                              | Status    |
|--------------------------|----------------------------------|-----------|
| Caddy                    | -                                | Installed |
| Pi-hole                  | `https://dns.voxlab.home/admin/` | Installed |
| Authelia                 | `https://auth.voxlab.home`       | Installed |
| Immich                   | `https://photos.voxlab.home`     | Installed |
| Mealie                   | `https://recipes.voxlab.home`    | Installed |
| Homepage                 | `https://apps.voxlab.home`       | Installed |
| Book Reader              | `https://reader.voxlab.home/`    | Kavita    |
| Book Downloader          | `https://books.voxlab.home/`     | Shelfmark |
| Sonarr                   | `https://shows.voxlab.home/`     | Installed |
| Radarr                   | `https://movies.voxlab.home/`    | Installed |
| HolyArrs                 | `https://media.voxlab.home/`     | On trial  |
| Jellyfin                 | `https://watch.voxlab.home/`     | Installed |
| Prowlarr                 | `https://indexer.voxlab.home/`   | Installed |
| qBittorrent + Gluetun    | `https://downloads.voxlab.home/` | Installed |
| Actual Budget            | `https://budget.voxlab.home`     | Installed |

### Custom services

Apps with their own repo + compose stack, proxied in here (not started by `just up`).

| Service        | URL                         | Status    | Description                                                          |
|----------------|-----------------------------|-----------|---------------------------------------------------------------------|
| [Odysseus](https://github.com/pewdiepie-archdaemon/odysseus) | `https://ai.voxlab.home` | Pending | self-hosted AI workspace (chat + agents + research) |

### Architecture

![How the services on void connect, coloured by type](docs/architecture.svg)

- Login: Authelia guards every app. Immich, Mealie, Actual Budget, and Jellyfin send you there themselves; Caddy checks the rest
- Certificates: Caddy signs every `*.voxlab.home` name with an internal CA
- DNS: Pi-hole points `*.voxlab.home` at void's Tailscale IP
- Containers: Docker Compose per service with shared `proxy` network

## 🤖 Code style

- Every change must leave the code easier to read than before.
- Prefer deletion over addition. If a refactor grows a file, question the approach.
- Remove dead code, redundant comments, and unused abstractions immediately.
- Simpler is correct. A smaller diff is usually a better diff.
- Before adding a function, check if the file's primary purpose is still singular. If not, it's time for a new module.
