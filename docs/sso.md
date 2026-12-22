# Single account migration

Authelia remains the identity provider. Replacing it alone would not remove
application passwords: each service must delegate authentication to it.
Existing Authelia users, signing keys, session secrets and application data must
be preserved when deploying these changes.

## Prepared changes

- Caddy owns the `auth.${DOMAIN}` alias on the Docker proxy network. OIDC apps
  reach HTTPS directly through that alias, without the host IP/firewall path.
  Browser URLs and the issuer stay unchanged. Recreate Caddy and the OIDC apps
  together so the old `extra_hosts` mappings are removed.
- Mealie explicitly trusts the internal CA for its OIDC client.
- Immich and Mealie automatically launch SSO.
- Shelfmark trusts Authelia's `Remote-User` header and `admins` group. Caddy's
  `copy_headers` replaces any client-supplied identity headers with the verified
  values. Shelfmark has no published host port; keep access through Caddy.

Run `just validate` before deployment and `just sso-check` on the running host
after deployment. The latter checks discovery with each application's own TLS
runtime; it does not prove an interactive login or account migration succeeds.

## Remaining migration work on the host

| Service | Required completion and verification |
| --- | --- |
| Immich | Link the existing account to Authelia and confirm photos/library ownership before disabling password login. |
| Mealie | Confirm SSO links the existing email/account, preserves recipes and admin access, then hide password login. |
| Actual Budget | OIDC is already enforced in Compose; verify owner mapping and existing budgets. Budget encryption passwords are independent of server login. |
| Shelfmark | Confirm persisted UI settings do not override the proxy auth settings and that the existing account retains its downloads. |
| Kavita | Configure native OIDC, link by email, preserve library permissions, test login, then enable automatic login and disable password authentication. |
| Jellyfin | Prepared: the SSO plugin is installed and configured by `just env`. Confirm the existing user is matched and keeps its watch history, then set `JELLYFIN_ENABLE_PASSWORD_LOGIN=false` to retire local passwords. |
| qBittorrent | Current localhost auth bypass does not cover Caddy. Configure a narrowly scoped trusted-proxy bypass and verify unauthenticated browser requests are rejected by Caddy. |
| Pi-hole | Remove the directly published web ports before delegating web authentication solely to Authelia. Preserve DNS ports and verify DNS resolution. |
| Sonarr / Radarr / Prowlarr | External authentication is already configured; verify the running versions honor it and don't show a second login. |
| Homepage / Pulse | Verify the shared Authelia browser session. |
| Odysseus | Separate repository; inspect its actual authentication support and deployment before selecting an integration or replacement. |

Back up affected app configuration/databases before account migration. Test
with a fresh browser session, then open each service and verify the existing
data and permissions. Do not delete local users to remove their passwords:
those records often own libraries, recipes, or budgets.

## References

- [Mealie OIDC and account linking](https://docs.mealie.io/documentation/getting-started/authentication/oidc/)
- [Mealie TLS and login settings](https://docs.mealie.io/documentation/getting-started/installation/backend-config/)
- [Shelfmark authentication configuration](https://github.com/calibrain/shelfmark/blob/main/docs/environment-variables.md)
- [Kavita OIDC](https://wiki.kavitareader.com/guides/admin-settings/open-id-connect/)
- [Jellyfin Authelia integration](https://github.com/voc0der/jellyfin-plugin-sso/blob/main/providers.md#authelia)
