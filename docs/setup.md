# Post-setup

**Tailscale**: (1) get IP (`tailscale ip -4`), (2) tailscale admin → DNS → Nameservers → add a custom nameserver restricted to `voxlab.home`.

**Authelia** (`https://auth.voxlab.home`): (1) login `vox` + the password `just env` prints on first run, (2) change under settings → account (`docker exec authelia cat /data/notification.txt` for the reset OTP). Sessions live in Redis rather than in memory, so a restart no longer signs you out; tick **remember me** at login and a browser stays good for three months.

**Certificates**: clients must trust it to avoid cert warnings. Fetch with `scp vox@void:/srv/void/config/ca/internal-ca.crt ./internal-ca.crt`
- in Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import, check "Trust this CA to identify websites"
- in Android: Settings → Security → Encryption & credentials → Install a certificate → CA certificate

**Prowlarr** (`https://indexer.voxlab.home`): Indexers → Add. Suggested public: The Pirate Bay, LimeTorrents, YTS (movies), Nyaa (anime).

**Shelfmark**: Settings → Prowlarr (`http://gluetun:9696`, key from Prowlarr → Settings → General); qBittorrent (host `gluetun`, port `8080`, category `books`); Advanced → download path `/books`.

**Kavita** (`https://reader.voxlab.home`): first-run wizard creates the admin account, then Server Settings → Libraries → add **Books** (`/books`) and **Comics** (`/comics`). Shelfmark and qBittorrent's `books` category both download straight into `/books`, so new books appear after a library scan.

**Jellyfin** (`https://watch.voxlab.home`): nothing to do on a fresh install. `just up` creates the admin, adds the libraries, turns on QuickSync and signs you in through Authelia. On an install that predates this, your Jellyfin user must be named `vox` to be matched; otherwise sign in with your password once and link it at `/SSOViews/linking`. Phone and TV apps: use **Quick Connect** and approve the code in the browser. If Authelia is down, open `/web/#/login` and use `JELLYFIN_PASSWORD` from `.env` (or your old password).

**HolyArrs** (`https://media.voxlab.home`, on trial): opens without a login once Authelia has let you in. Its settings live in [holyarrs.yml](../services/media-automation/holyarrs.yml), and `just up` applies them. Sensitive changes in the app still ask for a password: user `vox`, `HOLYARRS_PASSWORD` in `.env`. To bring over what Sonarr and Radarr know, use Settings → Import from Old Apps. It only reads from them.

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
