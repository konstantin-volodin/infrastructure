# void

Reproducible, container-first homelab. Infrastructure as code.

## Prerequisites

- Ubuntu Server 24.04 LTS host (any Linux distro, but scripts are written for Ubuntu)
- `git`, `just`
- ProtonVPN OpenVPN credentials and a Tailscale account

## Quick start

```bash
git clone git@github.com:Konstantin-Volodin/infrastructure.git
cd infrastructure

just setup      # asks for wifi, VPN and Tailscale logins, does the rest
```

After that, `just up` applies any change and is safe to rerun.

## Docs

- [Post-setup](docs/setup.md): the few steps left to do by hand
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
| [Montreal Pulse](https://github.com/Konstantin-Volodin/montreal-pulse) | `https://pulse.voxlab.home` | Installed | streaming stock trades dashboard |
| [Odysseus](https://github.com/pewdiepie-archdaemon/odysseus) | `https://ai.voxlab.home` | Pending | self-hosted AI workspace (chat + agents + research) |

### Architecture

```mermaid
flowchart TB
    you(["📱 your devices"])

    subgraph void["🏠 void"]
        pihole["🕳️ Pi-hole<br/>DNS"]
        caddy["🚪 Caddy<br/>*.voxlab.home"]
        authelia{{"🔑 Authelia<br/>one login"}}

        photos["📸 Immich"]
        home["🧭 Homepage<br/>🍲 Mealie<br/>💰 Actual"]
        books["📖 Kavita<br/>📚 Shelfmark"]
        jellyfin["🎬 Jellyfin"]
        subgraph vpn["🛡️ Gluetun VPN"]
            arrs["🔎 Sonarr<br/>Radarr<br/>Prowlarr<br/>HolyArrs"]
            qbit["⬇️ qBittorrent"]
        end
        disk[("💾 media")]
    end

    you -->|"Tailscale"| caddy
    you -.-> pihole
    caddy <--> authelia
    caddy --> home & photos & books & jellyfin & arrs
    arrs --> qbit
    photos & books & jellyfin & qbit --- disk
    vpn -->|"ProtonVPN"| internet(["🌍 internet"])
```

- Login: Authelia guards every app. Immich, Mealie, Actual Budget, and Jellyfin send you there themselves; Caddy checks the rest.
- Certificates: Caddy signs every `*.voxlab.home` name with an internal CA.
- Updates: images track `:latest`; a nightly cron (04:00, installed by `just env`) pulls and reconciles — only containers whose image changed are recreated, so an unchanged night stops nothing

## 🤖 Code style

- Every change must leave the code easier to read than before.
- Prefer deletion over addition. If a refactor grows a file, question the approach.
- Remove dead code, redundant comments, and unused abstractions immediately.
- Simpler is correct. A smaller diff is usually a better diff.
- Before adding a function, check if the file's primary purpose is still singular. If not, it's time for a new module.
