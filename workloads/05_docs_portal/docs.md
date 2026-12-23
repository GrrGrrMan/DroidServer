# Docs Portal (`05_docs_portal`)

Serves the local Docsify documentation site on port `:8080` using Python's built-in HTTP server.

* **Supervisor:** `runit` (`/etc/service/docs`, runs as `oppo` via `chpst`)
* **Logs:** `/dev/shm/svlog/docs/current` (512 KB x 2 cap via `svlogd -tt` in RAM)

## Details

* **Port:** `TCP :8080`
* **Directory:** `/var/www/docs/`
* **Command:** `/usr/bin/python3 -m http.server 8080 --directory /var/www/docs`
* **Update docs:** Run `./workstation/sync_docs.ps1` from your workstation.