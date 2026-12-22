# Storage

Containers never write into the repo. State lives in three roots, set in `.env`:

| Root         | Default            | Holds                                           | If you lose it                       |
|--------------|--------------------|-------------------------------------------------|--------------------------------------|
| `CONFIG_DIR` | `/srv/void/config` | databases, credentials, certs, app settings     | everything resets: **back this up**  |
| `MEDIA_DIR`  | `/srv/void/media`  | tv, movies, books, comics, photos, downloads    | the library is gone                  |
| `CACHE_DIR`  | `/srv/void/cache`  | transcodes, artwork, ML models                  | it rebuilds itself                   |

- Keep `CONFIG_DIR` on a local disk. Databases corrupt over NFS/SMB.
- `MEDIA_DIR` can move to a NAS: `mv` it and change `.env`. Keep downloads inside it, or every import becomes a full copy.
- If Sonarr, Radarr, and Jellyfin all stop deleting, some files belong to the wrong user. Run `just permissions`.

## Deleting media

Delete from Sonarr, Radarr, or Jellyfin. The torrent still holds the file, so the space comes back only when [qbit-manage](https://github.com/StuffAnThings/qbit_manage) removes torrents with no library copy. It checks hourly and spares anything finished in the last day. Nothing else stops a torrent seeding.

It ships disarmed. Run `just reap-preview` to see what it would remove, then set `REAP_DRY_RUN=false` in `.env` to arm it. Its log says `Deleted` in a dry run too, but the file is still there.

## Starting over

This resets every service and keeps the media. Check the paths first: `MEDIA_DIR` sits right beside them. Devices have to trust the new certificate afterwards.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```
