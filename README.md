# void

A reproducible, container-first homelab on one Ubuntu server: photos, shows, books and recipes behind a single login.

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

## Commands

| Command         | What it does                                   |
|-----------------|------------------------------------------------|
| `just up`       | start everything and apply any change          |
| `just update`   | pull new images and apply them                 |
| `just down`     | stop everything                                |
| `just status`   | show every container and its health            |
| `just logs`     | follow the logs                                |
| `just validate` | check the scripts, compose files and Caddyfile |

Run `just` to see the rest, or read the [operations guide](docs/operations.md).

## Docs

- [Manual steps](docs/setup.md): what to do by hand, before and after `just setup`
- [Operations](docs/operations.md): every command, what runs when, common tasks
- [Storage](docs/storage.md): what lives where, deleting media, starting over
- [Roadmap and hardware](docs/roadmap.md)

## Services

| Service                                | URL                              |
|----------------------------------------|----------------------------------|
| Homepage, links to everything          | `https://apps.voxlab.home`       |
| Immich, photos                         | `https://photos.voxlab.home`     |
| Jellyfin, shows and movies             | `https://watch.voxlab.home`      |
| Kavita, books                          | `https://reader.voxlab.home`     |
| Norish, recipes                        | `https://recipes.voxlab.home`    |
| Budget, my own page                    | `https://budget.voxlab.home`     |
| HolyArrs, gets shows and movies        | `https://media.voxlab.home`      |
| Shelfmark, gets books                  | `https://books.voxlab.home`      |
| Prowlarr, searches for Shelfmark       | `https://indexer.voxlab.home`    |
| qBittorrent, behind the Gluetun VPN    | `https://downloads.voxlab.home`  |
| Authelia, login                        | `https://auth.voxlab.home`       |
| Pi-hole, DNS                           | `https://dns.voxlab.home/admin/` |

### Architecture

![How the services on void connect, coloured by type](docs/architecture.svg)

- Login: Authelia guards every app. Immich, Norish, and Jellyfin send you there themselves; Caddy checks the rest
- Certificates: Caddy signs every `*.voxlab.home` name with an internal CA
- DNS: Pi-hole points `*.voxlab.home` at void's Tailscale IP
- Containers: Docker Compose per service with shared `proxy` network

## 🤖 Code style

- Every change must leave the code easier to read than before.
- Prefer deletion over addition. If a refactor grows a file, question the approach.
- Remove dead code, redundant comments, and unused abstractions immediately.
- Simpler is correct. A smaller diff is usually a better diff.
- Before adding a function, check if the file's primary purpose is still singular. If not, it's time for a new module.
