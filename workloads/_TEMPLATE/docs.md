# MODULE_NAME

> **Role:** One-line executive description of module purpose.
> **Lifecycle:** Supervised by `runit` (`/etc/service/MODULE_NAME`).
> **Log Buffer:** `/dev/shm/svlog/MODULE_NAME/current` (512 KB × 2 cap via `svlogd` in RAM tmpfs).

---

## 1. OPERATIONAL SPECIFICATION

* **Listening Port / Socket:** `TCP :XXXX`
* **Configuration:** `/etc/MODULE_NAME/`
* **Persistent Data:** `/var/lib/MODULE_NAME/`