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

Run `just` to see every command.

## Architecture

![Your devices reach void over Tailscale; Pi-hole answers DNS and Caddy routes to each app](docs/architecture.svg)

Every short name is under `voxlab.home`: `photos.` is `https://photos.voxlab.home`. Pi-hole also needs `/admin/` at the end.

- Login: Authelia guards every app. Immich, Norish, and Jellyfin send you there themselves; Caddy checks the rest
- Certificates: Caddy signs every `*.voxlab.home` name with an internal CA

## Docs

- [Manual steps](docs/setup.md): what to do by hand, before and after `just setup`
- [Storage](docs/storage.md): what lives where, deleting media, starting over
- [Roadmap and hardware](docs/roadmap.md)

## 🤖 Code style

- Every change must leave the code easier to read than before.
- Prefer deletion over addition. If a refactor grows a file, question the approach.
- Remove dead code, redundant comments, and unused abstractions immediately.
- Simpler is correct. A smaller diff is usually a better diff.
- Before adding a function, check if the file's primary purpose is still singular. If not, it's time for a new module.
