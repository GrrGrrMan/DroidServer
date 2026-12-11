# Tailscale Mesh VPN (`06_tailscale`)

> **Role:** Zero-trust WireGuard mesh overlay and passwordless Tailscale SSH access.  
> **Lifecycle:** Supervised by `runit` (`/etc/service/tailscaled`).  
> **Log Buffer:** `/dev/shm/svlog/tailscaled/current` (512 KB × 2 cap via `svlogd` in RAM tmpfs).

---

## 1. OPERATIONAL SPECIFICATION

* **Required Flag:** `--tun=userspace-networking` (avoids Android `netd` `SO_MARK` routing collisions).
* **Socket:** `/run/tailscale/tailscaled.sock`
* **Persistent State:** `/var/lib/tailscale/tailscaled.state`
* **Verify:** `tailscale status && tailscale ip -4`