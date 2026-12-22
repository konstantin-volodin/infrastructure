# Post-setup

**Tailscale**: (1) get IP (`tailscale ip -4`), (2) tailscale admin → DNS → Nameservers → add a custom nameserver restricted to `voxlab.home`.

**Authelia** (`https://auth.voxlab.home`): (1) login `vox` + the password `just env` prints on first run, (2) change under settings → account (`docker exec authelia cat /data/notification.txt` for the reset OTP). Sessions live in Redis rather than in memory, so a restart no longer signs you out; tick **remember me** at login and a browser stays good for three months.

**Certificates**: clients must trust it to avoid cert warnings. Fetch with `scp vox@void:/srv/void/config/ca/internal-ca.crt ./internal-ca.crt`
- in Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import, check "Trust this CA to identify websites"
- in Android: Settings → Security → Encryption & credentials → Install a certificate → CA certificate

**Prowlarr** (`https://indexer.voxlab.home`): Indexers → Add. Suggested public: The Pirate Bay, LimeTorrents, YTS (movies), Nyaa (anime).

**Shelfmark**: Settings → Prowlarr (`http://gluetun:9696`, key from Prowlarr → Settings → General); qBittorrent (host `gluetun`, port `8080`, category `books`); Advanced → download path `/books`.

**Kavita** (`https://reader.voxlab.home`): first-run wizard creates the admin account, then Server Settings → Libraries → add **Books** (`/books`) and **Comics** (`/comics`). Shelfmark and qBittorrent's `books` category both download straight into `/books`, so new books appear after a library scan.

**Jellyfin** (`https://watch.voxlab.home`): run the setup wizard (creates admin user), add libraries `/data/tv` and `/data/movies`, then Dashboard → Playback → Transcoding → enable **Intel QuickSync (QSV)** (confirm `/dev/dri/renderD128`). Verify HW transcoding: `sudo docker exec jellyfin /usr/lib/jellyfin-ffmpeg/vainfo` should list the iHD driver + H.264/HEVC profiles. The route is intentionally **not** behind Authelia - Jellyfin's mobile/TV apps and Chromecast can't do the Authelia web flow, so it uses its own accounts.

**Odysseus** (`https://ai.voxlab.home`): clone [the repo](https://github.com/pewdiepie-archdaemon/odysseus) next to `infrastructure/`, `cp .env.example .env`, then set `ALLOWED_ORIGINS=https://ai.voxlab.home` and `SECURE_COOKIES=true` in `.env`. Join it to the proxy net with a `docker-compose.override.yml`:

```yaml
services:
  odysseus:
    networks: [default, proxy]
networks:
  proxy:
    external: true
```

`docker compose up -d --build`, grab the admin password from `docker compose logs odysseus`, then Settings → Models → add the Anthropic API key (model `claude-opus-5-5`). void's 8 GB RAM means API models only — skip Cookbook local model serving until Odysseus moves to synapse.

**Pi-hole**: admin password: `sudo docker logs pihole | grep "password"`.
