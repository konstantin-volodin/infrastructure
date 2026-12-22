# Roadmap and hardware

## Future plans

**Services to add**
- Google Drive alternative: Nextcloud?
- Note taking: Joplin Server?
- Code hosting: Gitea?
- Password manager: Vaultwarden
- Notifications: (tool TBD - ntfy / Gotify?)

**Platform & ops**
- User management: unify accounts across services (Authelia + service-specific)
- Monitoring: Grafana + Prometheus (resource usage, service health)
- Backup: restic → external drive or cloud
- Branding: coherent design across services (custom Caddy error pages, unified UI theme) - _in progress_
- Documentation

**Hardware / topology**
- Media node: abyss NAS dedicated to media services (Jellyfin, Sonarr/Radarr, qBittorrent)
- AI node: move Odysseus and local model serving to synapse
- Home automation: Home Assistant (needs Zigbee/Z-Wave USB stick - need to buy a house first ;| )

## Hardware

### void (homelab node)
- hardware: Lenovo ThinkCentre M710q
- CPU: Intel Core i5 7500T
- RAM: 8 GB (max 32 GB)
- storage: 256 GB NVMe (SATA expansion available)
- OS: Ubuntu Server 24.04 LTS

### abyss (media node)
- hardware: planned NAS build

### synapse (workstation, AI node)
- hardware: Custom desktop build
- CPU: AMD Ryzen 5 5600X
- RAM: 32 GB
- storage: 1 TB NVMe + 2 TB SATA (4xSATA + 2x3.5" bays total)
- GPU: NVIDIA RTX 3060 Ti (8 GB)
- OS: Ubuntu 26.04 LTS
- planned: a laptop takes over as the workstation, to SSH in from anywhere

## Constraints

- RAM: 8 GB for current stack; media services may need 16 GB+
- Storage: 256 GB tight for media, SATA expansion available
