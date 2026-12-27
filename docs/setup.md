# Manual steps

Everything the scripts don't do.

## Before `just setup`

**Ubuntu installer**: connect to the network, name the user `vox`, tick **Install OpenSSH server**, and check that `ubuntu-lv` uses the whole disk. The scripts keep the network as the installer set it.

**SSH key**: from your computer, run `ssh-copy-id vox@<void's IP>`, then check that `ssh vox@<void's IP>` no longer asks for a password. Setup turns password login off.

**ProtonVPN**: get the OpenVPN username and password from [account.protonvpn.com](https://account.protonvpn.com/account#openvpn). They differ from the normal login.

**Tailscale**: when replacing a host, remove the old `void` in the admin console first, so the new one can take its name.

## After `just setup`

It ends by listing the first two steps below.

**Tailscale**: admin console → DNS → Nameservers → add void's IP as a custom nameserver restricted to `voxlab.home`.

**Certificate**: on each device, open `http://ca.voxlab.home` to download it, then trust it:
- in Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import, check "Trust this CA to identify websites"
- in Android: Settings → Security → Encryption & credentials → Install a certificate → CA certificate

**Authelia** (`https://auth.voxlab.home`): log in as `vox` with the password you chose during setup, and tick **remember me** to stay signed in for three months. Forgot it? Run `just password`.

**Kavita** (`https://reader.voxlab.home`): click **Accept** the first time each browser opens it. On an install that predates this, setup leaves it alone; add the Authelia login under Settings → OpenID Connect with client `kavita` and `KAVITA_OIDC_SECRET` from `.env`.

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

**Deleting media**: the reaper only reports until you arm it, see [Storage](storage.md).

## Adding someone

They can open the start page, photos, recipes, books and video. Everything else is for admins.

1. **Tailscale**: admin console → Users → Invite external users.
2. **Certificate**: on each of their devices, as above. On an iPhone, install the profile in Settings, then turn it on under General → About → Certificate Trust Settings.
3. **Login**: on void, run `just user <name> <email>` and send them the link it prints. They choose their own password there. If they forget it, `just user <name>` makes a new link.

## Moving existing accounts

For an install that had its own app accounts before single login:

1. Back up `CONFIG_DIR`.
2. Run `just up`, then `just sso-check`.
3. Open Immich, Mealie, Actual Budget, and Jellyfin through Authelia. Check each opens your old account, with your data in it.
4. Only then turn off their password logins. For Jellyfin, set `JELLYFIN_ENABLE_PASSWORD_LOGIN=false` in its compose file.

Keep the old local users: they may own your photos, recipes, and budgets.
