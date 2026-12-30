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

[Backrest](https://github.com/garethgeorge/backrest) (`https://backups.voxlab.home`) backs up `CONFIG_DIR`, Norish's DB, and `MEDIA_DIR/photos` (with Immich's nightly DB dumps) to S3 Glacier Instant Retrieval every Sunday at 04:00, keeping 5 snapshots.

See [Manual steps](setup.md#after-just-setup) for first-time AWS setup. Restore via the UI, or with `restic` if `void` is gone:

```bash
docker run --rm -e RESTIC_REPOSITORY -e RESTIC_PASSWORD -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -v /srv/restore:/restore restic/restic:0.20.0 restore latest --target /restore
gunzip -c /srv/restore/backup/photos/backups/immich-db-backup-*.sql.gz | docker exec -i immich-postgres psql -U postgres
docker exec -i norish-postgres psql -U postgres norish < /srv/restore/tmp/norish/norish.sql
```

## Starting over

This resets every service and keeps the media. Check the paths first: `MEDIA_DIR` sits right beside them. Devices have to trust the new certificate afterwards.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```
