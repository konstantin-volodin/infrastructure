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

**Authelia** (`https://auth.voxlab.home`): log in as `vox` with the password chosen during setup (reset anytime with `just password`).

**Norish** (`https://recipes.voxlab.home`): sign in first, the first account becomes the owner. Then run `just up` again to turn on its API key, `NORISH_API_KEY` in `.env`.

**Vaultwarden** (`https://passwords.voxlab.home`): sign-up is off. In `.env` set `VAULTWARDEN_SIGNUPS_ALLOWED=true`, run `just up` and create your account, then set it back to `false` and run `just up` again. In the Bitwarden apps, choose "self-hosted" and enter the address. Nobody can reset the master password, so keep a copy somewhere else.

**Backups**: on your computer, with the `aws` CLI installed, run `bash scripts/backup-setup.sh`. It asks you to save four lines in KeePass. Backups then run every night at 04:00, and keep 7 daily, 4 weekly and 12 monthly copies. `journalctl -t backup` shows how they went.

**Restoring**: on a new host, do the steps above `just setup`, clone the repo to the same folder as before, and run `just restore` instead of `just setup`. It asks for the four lines from KeePass. At the end, open Immich, choose "Restore from backup" on its welcome screen and pick the newest one. Shows, movies and books are not backed up.

**Budget** (`https://budget.voxlab.home`): copy the built page with `scp budget.html void:/srv/void/config/budget/index.html`.

## Starting over

This resets every service and keeps the media. Check the paths first: `/srv/void/media` sits right beside them. Devices have to trust the new certificate afterwards.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```
