# Manual steps

Everything the scripts don't do.

## Before `just setup`

**Ubuntu installer**: connect to the network, name the user `vox`, tick **Install OpenSSH server**, and check that `ubuntu-lv` uses the whole disk. The scripts keep the network as the installer set it.

**SSH key**: from your computer, run `ssh-copy-id vox@<void's IP>`, then check that `ssh vox@<void's IP>` no longer asks for a password. Setup turns password login off.

**ProtonVPN**: get the OpenVPN username and password from [account.protonvpn.com](https://account.protonvpn.com/account#openvpn). They differ from the normal login.

**Tailscale**: when replacing a host, remove the old `void` in the admin console first, so the new one can take its name.

## After `just setup`

**Tailscale**: admin console → DNS → Nameservers → add void's IP as a custom nameserver restricted to `voxlab.home`.

**Certificate**: on each device, open `http://ca.voxlab.home` to download it, then trust it:
- in Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import, check "Trust this CA to identify websites"
- in Android: Settings → Security → Encryption & credentials → Install a certificate → CA certificate

**Authelia** (`https://auth.voxlab.home`): log in as `vox` with the password you chose during setup, and tick **remember me** to stay signed in for three months. Forgot it? Run `just password`.

**Norish** (`https://recipes.voxlab.home`): sign in first, the first account becomes the owner. Then run `just up` again to turn on its API key, `NORISH_API_KEY` in `.env`.

**Budget** (`https://budget.voxlab.home`): a page built elsewhere. Copy it over with `scp budget.html void:/srv/void/config/budget/index.html`.

**Kavita** (`https://reader.voxlab.home`): click **Accept** the first time each browser opens it.

**Jellyfin** (`https://watch.voxlab.home`): on phone and TV apps, use **Quick Connect** and approve the code in the browser. If Authelia is down, open `/web/#/login` and use `JELLYFIN_PASSWORD` from `.env`.

**HolyArrs** (`https://media.voxlab.home`): change settings in [holyarrs.yml](../services/media-automation/holyarrs.yml), then run `just up`. If the app asks for a password: user `vox`, `HOLYARRS_PASSWORD` in `.env`.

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

**Deleting media**: off until you turn it on, see [Storage](storage.md#deleting-media).
