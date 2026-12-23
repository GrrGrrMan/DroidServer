# Services Dashboard

Everything running inside Debian userland sits here. Mistakes in this layer only affect individual apps—the Android host, kernel, network, and power setup stay untouched.

---

## Quick Inspection Commands

Run these from your workstation over wireless ADB when you want to see what's actually running right now:

### Listening Ports

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "ss -tulpn | grep LISTEN"
'@ | adb -s 192.168.1.35:5555 shell su
```

### Top RAM / CPU Processes

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "ps -eo pid,user,rss,%mem,%cpu,comm --sort=-rss | head -n 15"
'@ | adb -s 192.168.1.35:5555 shell su
```

### `runit` Service Status

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "sv status /etc/service/*"
'@ | adb -s 192.168.1.35:5555 shell su
```

---

## Rules of Thumb for Services

* **No `systemd`:** Debian runs inside an Android chroot, so `systemctl` doesn't work. Use `runit` (`/etc/sv/` symlinked into `/etc/runit/runsvdir/oppo/`), plain `/etc/init.d/` scripts if a package insists, or `tmux` for ad-hoc foreground tasks.
* **Shared network stack:** The chroot shares the phone's IP (`192.168.1.35`) and ports directly with Android. Never bind anything to port `5555` (that's reserved for wireless ADB). Root services can bind normal low ports like `:22`, `:80`, or `:123`.
* **Keep logs in RAM:** Pipe daemon logs through `svlogd` into `/dev/shm/svlog/<service>/` with the standard cap (`s524288`, `n2` = 1 MB max per service) so nothing chews up the soldered flash or fills `/dev/shm`.
* **Know what doesn't fit:** Heavy browsers, Docker, `systemd`, sustained transcoding/builds, and GUI tools are all a bad match here. See [What Not to Run](Limitations.md) for the short list.

---

## Built-In Ports & Services

| Service | Port / Endpoint | Runs As | Managed By |
| :--- | :--- | :--- | :--- |
| **Android ADB** | TCP `:5555` | Android host (`adbd`) | Android init (`00_server_init.sh`) |
| **OpenSSH** | TCP `:22` | Debian root / `oppo` | `chroot-debian.sh` (`/usr/sbin/sshd`) |
| **Tailscale** | Tailnet (`100.x.y.z`) | Debian root | `runit` (`tailscaled`) |
| **Chrony NTP** | UDP `:123` (client) | Debian root | `runit` (`chrony`) |
| **Network Watchdog** | Layer 3 keepalive | Debian root | `runit` (`net-watchdog`) |
| **Docs Portal** | TCP `:8080` | Debian (`oppo` via `chpst`) | `runit` (`docs`) |

---

## How Workloads Are Packaged

Apps live in `workloads/<name>/` instead of being hardcoded into the platform docs:

* `install.sh` - Idempotent installer using helpers from `workloads/_lib/helpers.sh`.
* `uninstall.sh` - Clean teardown (stops `runit` service, removes files/packages).
* `docs.md` - Short runbook with ports, paths, and notes.

When you run `sync_docs.ps1`, every `docs.md` from `workloads/` (plus private ones in `workloads/_local/`) gets copied into `/var/www/docs/apps/` and added to the sidebar on port `:8080`. Use `workloads/_TEMPLATE/` for the scripts and [Service Doc Template](_TEMPLATE.md) as a starting point for new docs.