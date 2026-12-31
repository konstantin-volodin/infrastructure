# Manual steps

Everything the scripts don't do.

## Before `just setup`

**Ubuntu installer**: connect to the network, name the user `vox`, tick **Install OpenSSH server**, and check that `ubuntu-lv` uses the whole disk. The scripts keep the network as the installer set it.

**SSH key**: from your computer, run `ssh-copy-id vox@<void's IP>`, then check that `ssh vox@<void's IP>` no longer asks for a password. Setup turns password login off.

**ProtonVPN**: get the OpenVPN username and password from [account.protonvpn.com](https://account.protonvpn.com/account#openvpn). They differ from the normal login.

**Tailscale**: when replacing a host, remove the old `void` in the admin console first, so the new one can take its name.

## After `just setup`

**Only Tailscale gets in**: setup ends by blocking everything else, SSH included. In the admin console, open Machines → void → **Disable key expiry**, or void drops off Tailscale when its key runs out and you need a screen and keyboard to get back in. From now on, SSH to void's Tailscale IP.

**Tailscale**: admin console → DNS → Nameservers → add void's IP as a custom nameserver restricted to `voxlab.home`.

**Certificate**: on each device, open `http://ca.voxlab.home` to download it, then trust it:
- in Firefox: Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import, check "Trust this CA to identify websites"
- in Android: Settings → Security → Encryption & credentials → Install a certificate → CA certificate

**Authelia** (`https://auth.voxlab.home`): log in as `vox` with the password chosen during setup (reset anytime with `just password`).

**Norish** (`https://recipes.voxlab.home`): sign in first, the first account becomes the owner. Then run `just up` again to turn on its API key, `NORISH_API_KEY` in `.env`.

**Budget** (`https://budget.voxlab.home`): copy the built page with `scp budget.html void:/srv/void/config/budget/index.html`.
