# Documentation Portal (`05_docs_portal`)

> **Role:** Docsify single-page documentation server served on port `:8080`.  
> **Lifecycle:** Supervised by `runit` (`/etc/service/docs`, privilege-dropped to `oppo` via `chpst`).  
> **Log Buffer:** `/dev/shm/svlog/docs/current` (512 KB × 2 cap via `svlogd -tt` in RAM tmpfs).

---

## 1. OPERATIONAL SPECIFICATION

* **Listening Port:** `TCP :8080`
* **Webroot:** `/var/www/docs/`
* **Runtime Command:** `/usr/bin/python3 -m http.server 8080 --directory /var/www/docs`
* **Sync Workflow:** Run `./workstation/sync_docs.ps1` from your workstation.