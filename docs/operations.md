# Operations

Everything runs through `just`, from anywhere inside the repo. Run `just` alone to list the commands.

Commands that need root call `sudo` themselves. Don't run `sudo just`: `just up` reads your user from `sudo` to decide who owns the files.

## Commands

| Command              | What it does                                                                        |
|----------------------|-------------------------------------------------------------------------------------|
| `just setup`         | prepares a new host, then runs `just up`                                            |
| `just up`            | starts everything and applies any change                                            |
| `just update`        | pulls new images, runs `just up`, then removes the old images                       |
| `just down`          | stops everything and removes the containers; data stays                             |
| `just restart`       | `just down`, then `just up`                                                         |
| `just status`        | shows every container and its health                                                 |
| `just logs [service]`| follows the logs, for everything or one service                                     |
| `just validate`      | checks the scripts, compose files and Caddyfile; changes nothing                    |
| `just password`      | sets a new Authelia password                                                        |
| `just permissions`   | gives the app folders and library back to the container user; slow on a big library |

## What happens, in order

`just setup` changes the host itself: system packages, sleep, SSH, firewall, fail2ban, Docker, Tailscale, and port 53 for Pi-hole. Nothing starts until all of that succeeds.

`just up` then:

1. fills in `.env`, and creates the folders, certificate and app settings
2. starts the containers
3. configures the apps: Pi-hole, qBittorrent, Prowlarr, Jellyfin, Kavita, Norish
4. restarts the apps that read their settings only at start

A failed step stops the rest. The exception is step 3: if an app other than Pi-hole can't be configured, it prints a warning and carries on. Fix the cause and run `just up` again.

## Common tasks

- **Changed `.env` or a file in `services/`**: `just up`
- **New versions of the apps**: `just update`
- **Something is broken**: `just status`, then `just logs <service>`
- **Before opening a pull request**: `just validate`
