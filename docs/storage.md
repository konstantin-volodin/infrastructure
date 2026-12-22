# Storage

The repo is declarative only — no container writes into the working tree, so
`git pull` never fights file ownership and `git clean -xfd` is harmless. State
lives in three roots, set in `.env` and split by lifetime:

| Root         | Default             | Holds                                               | Lose it and…                        |
|--------------|---------------------|-----------------------------------------------------|-------------------------------------|
| `CONFIG_DIR` | `/srv/void/config`  | databases, credentials, certs, per-app settings     | everything resets — **back this up** |
| `MEDIA_DIR`  | `/srv/void/media`   | tv, movies, books, comics, photos, downloads        | the library is gone                  |
| `CACHE_DIR`  | `/srv/void/cache`   | transcodes, artwork, ML models                      | it rebuilds itself                   |

Two constraints the split exists to respect:

- **`CONFIG_DIR` must be a local disk.** SQLite and Postgres locking is
  unreliable over NFS/SMB, so Immich's database and the `*arr` configs can't
  follow the media to a NAS. `MEDIA_DIR` is the only root meant to move.
- **Downloads live under `MEDIA_DIR` on purpose.** Sonarr, Radarr, and
  qBittorrent mount it as a single tree so imports stay hardlinks. Split
  downloads onto another filesystem and every import becomes a full copy.

Moving to a NAS is then one line in `.env` plus a `mv` of `MEDIA_DIR`.

## Ownership

The media apps run as `PUID`/`PGID`, detected by `just up` from whoever invoked
it and written to `.env`. Everything under the roots is owned by that same
user — the two have to agree, because a container that can read the library but
not write to the directories holding it will fail every delete while looking
otherwise healthy.

`just up` only chowns the top of the tree, since walking a full library on every
start is not free. When files arrive owned by someone else — a migration, a
restore, a manual `cp` as root — repair the whole tree:

```bash
just permissions
```

The symptom worth recognising: Sonarr, Radarr, and Jellyfin all stop deleting at
once, and nothing else misbehaves. Deleting a file needs write permission on the
directory holding it, not on the file, so playback and scanning keep working.

## Deleting media

Sonarr and Radarr import by hardlink, so the downloaded file and the library
file are two names for one inode. That is what keeps imports instant, and it is
also why deleting from Sonarr, Radarr, or Jellyfin appears to do nothing:
removing the library name leaves qBittorrent holding the other one, still
seeding, with not a byte given back.

Seeding here is deliberately unlimited — no ratio cap, no time cap, nothing
retires a torrent on a schedule. A torrent goes away when its media does:

That job belongs to [qbit-manage](https://github.com/StuffAnThings/qbit_manage),
which runs beside qBittorrent in gluetun's network namespace and mounts the
media root exactly as qBittorrent sees it, so paths and link counts agree
without translation. Hourly, it tags every torrent that has no hardlink outside
`/data/downloads` with `noHL`, then removes the tagged ones with their files.

Torrents that finished in the last day are spared: an import Sonarr has not
performed yet looks identical to one you deleted, so a one-day
`max_seeding_time` holds them back until it is clear which they are. Nothing
else retires a torrent — the `default` share-limit group is deliberately
unlimited.

```bash
just logs qbit-manage   # what it did on its last pass
just reap-preview       # run now, report only, remove nothing
just reap               # run now, for real, even while disarmed
```

It ships disarmed: `REAP_DRY_RUN=true` in `.env` means it reports and touches
nothing. Watch a cycle, then set it to `false`.

qbit-manage logs `Deleted` in a dry run too; the file is still there.

The upshot: delete from whichever UI you like, and the space comes back.

## Starting over

Deleting the two rebuildable roots resets every service to first-run state.
`just up` regenerates the CA, Authelia's admin password and OIDC keys, and all
per-app config — so clients have to re-trust the new cert.

```bash
just down
sudo rm -rf /srv/void/config /srv/void/cache    # your CONFIG_DIR and CACHE_DIR
just up
```

Check the paths before you hit enter — `MEDIA_DIR` sits next to them under the
default layout, and one dropped path segment takes the library with it.
