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

**Budget** (`https://budget.voxlab.home`): copy the built page with `scp budget.html void:/srv/void/config/budget/index.html`.

**Backups**: from a machine logged into `aws`, create the bucket and a key for it:

```bash
aws cloudformation deploy --template-file aws/backup.yaml --stack-name void-backup --capabilities CAPABILITY_NAMED_IAM
aws iam create-access-key --user-name void-backup
```

On void, fill in the backup variables in `.env`. `RESTIC_REPOSITORY` is `s3:s3.<region>.amazonaws.com/void-backups-<account id>`, and `RESTIC_PASSWORD` is any long random string. Save all four in KeePass: without them the backup can't be opened. Then create the repository and run the first backup. The apps stay down while it uploads all of `CONFIG_DIR`; later runs only send changes.

```bash
sudo bash -c '. scripts/lib.sh; load_env_exports; restic init'
just backup
```

It then runs every Sunday at 04:00 and keeps the last 5. `journalctl -t backup` shows how they went.

## Restoring

On a new host, run `just setup` first, with the repo at the same path as before; the restore replaces whatever you answer. Then run `just down`, open a root shell with `sudo -s`, `export` the four backup variables from KeePass, and:

```bash
mv /srv/void/config /srv/void/config.old    # restoring over a live database corrupts it
restic restore latest --path /srv/void/config --target /    # brings back .env too
restic restore latest --path /srv/void/media/photos --target /
```

Leave the root shell and run `just up`. Once photos and recipes open, delete `config.old`. Shows, movies and books are not backed up, and Postgres only opens its files with the major version that wrote them.

## Starting over

This resets every service and keeps the media. Check the paths first: `/srv/void/media` sits right beside them. Devices have to trust the new certificate afterwards.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```
