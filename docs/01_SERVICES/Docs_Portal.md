# Docs Portal

A static Docsify site served over Python's built-in HTTP server on port `:8080`, combining the public docs with your local workload runbooks in one sidebar.

* **Local URL:** `http://<device-ip>:8080` (or `http://oppo-server:8080` over Tailscale)
* **Public mirror:** `https://grrgrrman.github.io/DroidServer/`
* **Health check:** `curl -sI http://127.0.0.1:8080 | head -n 1`
* **Supervisor:** `runit` (`/etc/service/docs`, runs as `oppo` via `chpst`)

---

## Common Commands

Logs go straight to RAM (`/dev/shm/svlog/docs/`) via `svlogd -tt`, capped at 1 MB.

**`[Debian:oppo$]`**
```bash
# Start / stop / restart
sudo sv up /etc/service/docs
sudo sv down /etc/service/docs
sudo sv restart /etc/service/docs

# Follow logs
tail -n 50 -f /dev/shm/svlog/docs/current
```

---

## Paths

| Item | Path (Inside Chroot) | Notes |
| :--- | :--- | :--- |
| **Webroot** | `/var/www/docs/` | Public docs plus merged workload docs under `apps/` |
| **Entrypoint** | `/var/www/docs/index.html` | Docsify config and theme/plugins |
| **Sidebar** | `/var/www/docs/_sidebar.md` | Combined navigation menu |
| **RAM Logs** | `/dev/shm/svlog/docs/current` | HTTP request/error logs (512 KB x 2 max) |
| **Service dir** | `/etc/sv/docs/run` | Installed by `workloads/05_docs_portal` |

---

## Updating the Docs

There's no build step and no restart needed—Docsify renders markdown right in the browser. From your workstation:

**`[Workstation:PS>]`**
```powershell
powershell -ExecutionPolicy Bypass -File ./workstation/sync_docs.ps1
```

(Or press `Ctrl+Shift+B` in VS Code and pick `Phone: Sync Documentation Portal (SCP)`.)

---

## Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **`Connection refused` on `:8080`** | `docs` stopped or `runsvdir` isn't running. | Check `sv status /etc/service/docs` and `cat /dev/shm/svlog/docs/current`, then run `sudo sv restart /etc/service/docs`. |
| **Blank white page** | A file linked in `_sidebar.md` is missing or empty. | Open browser devtools (`F12`) to spot the 404 and make sure the `.md` file exists and isn't 0 bytes. |
| **Missing sidebar** | `_sidebar.md` missing or `loadSidebar: true` removed. | Confirm `/var/www/docs/_sidebar.md` exists and check `index.html`. |
| **`SCP: Permission denied` on sync** | `/var/www/docs` ended up owned by root. | Fix ownership with `/data/local/bin/chroot-debian.sh "chown -R oppo:oppo /var/www/docs"`. |