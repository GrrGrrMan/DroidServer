# Docs_Portal (Sub-Tab: 01_SERVICES)

> **Scope:** Client-side Docsify single-page documentation engine served via lightweight HTTP server with dynamic workload overlay, real-time search, Prism syntax highlighting, and 1-click code copying.  
> **Port / Endpoint:** Local `TCP :8080` | Out-of-Band: `https://grrgrrman.github.io/DroidServer/` | Local Health Check: `curl -sI http://127.0.0.1:8080 | head -n 1`  
> **Lifecycle Supervisor:** `runit` (`chpst -u oppo` via `/etc/service/docs`)

---

## 1. LIFECYCLE (OPERATIONS)

Supervised via `runit` and privilege-dropped to `oppo` (UID 1000) using `chpst`. Standard output and error logs stream through `svlogd -tt` exclusively to RAM (`/dev/shm/svlog/docs/`) with a 1 MB ceiling to eliminate write wear on soldered UFS flash.

### Start Daemon

**`[Debian:oppo$]`**
```bash
sudo sv up /etc/service/docs
```

### Stop Daemon

**`[Debian:oppo$]`**
```bash
sudo sv down /etc/service/docs
```

### Restart Daemon

**`[Debian:oppo$]`**
```bash
sudo sv restart /etc/service/docs
```

### View Live Access & Error Logs (RAM Buffer)

**`[Debian:oppo$]`**
```bash
tail -n 50 -f /dev/shm/svlog/docs/current
```

---

## 2. CONFIGURATION & PATHS

| Component | Absolute Path (Inside Chroot) | Description |
| :--- | :--- | :--- |
| **Webroot Directory** | `/var/www/docs/` | Public platform docs and dynamic workload runbooks (`apps/`) |
| **SPA Entrypoint** | `/var/www/docs/index.html` | Docsify v4 core configuration and plugin loader |
| **Sidebar Hierarchy** | `/var/www/docs/_sidebar.md` | Navigation tree structure (merged platform + app overlay) |
| **Volatile Logs** | `/dev/shm/svlog/docs/current` | Combined stdout/stderr HTTP logs capped at 512 KB × 2 in RAM tmpfs |
| **Runit Definition** | `/etc/sv/docs/run` | Tracked workload startup definition (`workloads/05_docs_portal`) |

---

## 3. OPERATOR DEPLOYMENT WORKFLOW

Docsify is a 100% client-side SPA. There is **no build step**, **no compiler**, and **no server restart** needed when updating documentation.

### From Workstation Terminal:

```powershell
powershell -ExecutionPolicy Bypass -File ./workstation/sync_docs.ps1
```
*(Or in VS Code: press `Ctrl+Shift+B` and select `Phone: Sync Documentation Portal (SCP)`)*

Once SCP finishes transferring files, open `http://192.168.1.35:8080` in your browser. Both platform docs and workload runbooks render live in a single unified sidebar.

---

## 4. TRIAGE & FAILURE MODES

| Symptom | Probable Root Cause | Resolution Protocol |
| :--- | :--- | :--- |
| **`Connection refused` on `:8080`** | `docs` crashed or `runsvdir` isn't running. | 1. Check service status: `/data/local/bin/chroot-debian.sh "sv status /etc/service/docs"`.<br>2. Inspect RAM logs: `cat /dev/shm/svlog/docs/current`.<br>3. Restart via `sudo sv restart /etc/service/docs`. |
| **Blank white screen in browser** | A file linked in `_sidebar.md` is 0 bytes or missing. | Ensure all `.md` files have at least a minimal title or status stub. Verify browser console (`F12`) for 404 paths. |
| **Sidebar navigation missing** | `_sidebar.md` is missing or `loadSidebar: true` disabled. | Verify `_sidebar.md` exists in `/var/www/docs/`. Check `index.html` configuration. |
| **`SCP: Permission denied` during sync** | `/var/www/docs` ownership reverted to root. | Reset userland ownership: `/data/local/bin/chroot-debian.sh "chown -R oppo:oppo /var/www/docs"`. |