# Storage

Containers never write into the repo. State lives in three roots, set in `.env`:

| Root         | Default            | Holds                                           | If you lose it                       |
|--------------|--------------------|-------------------------------------------------|--------------------------------------|
| `CONFIG_DIR` | `/srv/void/config` | databases, credentials, certs, app settings     | everything resets: **back this up**  |
| `MEDIA_DIR`  | `/srv/void/media`  | tv, movies, books, comics, photos, downloads    | the library is gone                  |
| `CACHE_DIR`  | `/srv/void/cache`  | transcodes, artwork, ML models                  | it rebuilds itself                   |

- Keep `CONFIG_DIR` on a local disk. Databases corrupt over NFS/SMB.
- `MEDIA_DIR` can move to a NAS: `mv` it and change `.env`. Keep downloads inside it, or every import becomes a full copy.
- If HolyArrs and Jellyfin stop deleting, some files belong to the wrong user. Run `just permissions`.

## Deleting media

Delete from HolyArrs or Jellyfin. The space comes back once [qbit-manage](https://github.com/StuffAnThings/qbit_manage) removes the leftover torrent. It checks hourly and spares anything finished in the last day.

## Backups

Every Sunday at 04:00, [restic](https://restic.net) sends `CONFIG_DIR`, `.env` and the photos to S3, encrypted, and keeps the last 5. The apps stop while `CONFIG_DIR` is copied. `just backup` runs it now, and `journalctl -t backup` shows how the last ones went.

### Restoring

On a dead or replaced void, first follow [setup](setup.md) with the repo cloned to the same path as before. Any answers `just setup` asks for are replaced by the restore.

1. Run `just down`, then open a root shell with `sudo -s`.
2. `export` the four backup variables from KeePass.
3. Move the current state away, since restoring over a live database corrupts it, then restore:

```bash
mv /srv/void/config /srv/void/config.old
restic restore latest --path /srv/void/config --target /    # brings back .env too
restic restore latest --path /srv/void/media/photos --target /
```

4. Leave the root shell and run `just up`.
5. Check that photos and recipes open, then delete `config.old`.

Postgres only opens its files with the major version that wrote them. A new host also gets a new Tailscale IP: update the nameserver in the admin console. Shows, movies and books are not backed up.

## Starting over

This resets every service and keeps the media. Check the paths first: `MEDIA_DIR` sits right beside them. Devices have to trust the new certificate afterwards.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```
