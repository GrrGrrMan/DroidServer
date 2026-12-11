# Tailscale (Sub-Tab: 01_SERVICES)

> **Scope:** Encrypted mesh VPN overlay and remote passwordless Tailscale SSH daemon for out-of-band management.  
> **Port / Endpoint:** Tailnet Overlay IP (`100.x.y.z`) | Local IPC: `/run/tailscale/tailscaled.sock` | WireGuard UDP: `:41641`  
> **Health Check:** `tailscale status && tailscale ip -4`

---

## 1. LIFECYCLE (OPERATIONS)

All lifecycle operations are supervised by `runit` (`/etc/service/tailscaled`) inside the Debian container (`workloads/06_tailscale`).

### Start Daemon

**`[Debian:oppo$]`**
```bash
sudo sv up /etc/service/tailscaled
```

### Stop Daemon

**`[Debian:oppo$]`**
```bash
sudo sv down /etc/service/tailscaled
```

### Restart Daemon

**`[Debian:oppo$]`**
```bash
sudo sv restart /etc/service/tailscaled
```

### View Live Handshake / Debug Logs (RAM Buffer)

**`[Debian:oppo$]`**
```bash
tail -n 50 -f /dev/shm/svlog/tailscaled/current
```

---

## 2. CONFIGURATION & PATHS

| Component | Absolute Path (Inside Chroot) | Description |
| :--- | :--- | :--- |
| **Daemon Binary** | `/usr/sbin/tailscaled` | Main Go WireGuard/routing daemon |
| **CLI Binary** | `/usr/bin/tailscale` | Command-line management tool |
| **Runtime Socket** | `/run/tailscale/tailscaled.sock` | Local UNIX domain control socket |
| **Persistent State** | `/var/lib/tailscale/tailscaled.state` | Node credentials and machine key on UFS |
| **Volatile Logs** | `/dev/shm/svlog/tailscaled/current` | In-memory stderr/stdout logs capped at 512 KB × 2 via `svlogd` |
| **Runit Definition** | `/etc/sv/tailscaled/run` | Service script managed by `workloads/06_tailscale` |

### Mandatory Runtime Invariant

Tailscale **MUST** be launched with `--tun=userspace-networking`. Attempting to use default kernel TUN devices will trigger Android kernel `fwmark` (`SO_MARK`) collisions with Android's `netd` routing tables, resulting in immediate `connect: network is unreachable` errors.

### Runit Service Definition (`/etc/sv/tailscaled/run`)

**`[Debian:oppo$]`**
```sh
#!/bin/sh
exec /usr/sbin/tailscaled --tun=userspace-networking --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock 2>&1
```

---

## 3. REMOTE ACCESS & TAILSCALE SSH

With Tailscale active, the server is accessible outside the local area network without port forwarding or dynamic DNS.

### A. Tailscale SSH (Keyless / Passwordless)

From any workstation, laptop, or mobile terminal connected to your Tailnet:

**`[Workstation:Terminal]`**
```bash
ssh oppo@oppo-server
# Or via Tailscale IP:
ssh oppo@100.x.y.z
```

### B. Exposing Container Services (Tailscale Serve)

To securely proxy container HTTP services (such as OmniRoute `:20128`) over the encrypted Tailnet:

**`[Debian:oppo$]`**
```bash
sudo tailscale serve --bg 20128
# Service becomes available privately at: http://oppo-server:20128
```

---

## 4. TRIAGE & FAILURE MODES

| Symptom | Probable Root Cause | Resolution Protocol |
| :--- | :--- | :--- |
| **Dialing control plane returns `connect: network is unreachable`** | `tailscaled` was started without `--tun=userspace-networking`. Tailscale's default `SO_MARK` (bits 16–23) collides with Android 11's `netd` policy routing tables (`ip rule`), dropping egress packets. | Inspect `/etc/sv/tailscaled/run` for `--tun=userspace-networking`, redeploy `06_tailscale`, and restart. |
| **`failed to connect to local tailscaled; it doesn't appear to be running`** | The daemon crashed or socket `/run/tailscale/tailscaled.sock` is missing. | Inspect `sudo sv status /etc/service/tailscaled` and `tail -n 50 /dev/shm/svlog/tailscaled/current`. Ensure `/run/tailscale` exists. |
| **Machine shows "Offline" in Tailscale Admin Console after soft-restart** | `runsvdir` is not active after userland cycle. | Run `sudo /usr/local/bin/start-runit.sh` and verify `sudo sv status /etc/service/tailscaled`. |

---

## 5. PURGE & CLEANUP

To completely remove Tailscale and purge its persistent machine keys (or run `deploy_workload.ps1 -Module 06_tailscale -Action uninstall`):

**`[Debian:oppo$]`**
```bash
# 1. Stop and unregister runit service
sudo sv down /etc/service/tailscaled 2>/dev/null || true
sudo rm -rf /etc/service/tailscaled /etc/sv/tailscaled /dev/shm/svlog/tailscaled

# 2. Purge Debian package
sudo apt-get purge -y tailscale && sudo apt-get autoremove -y

# 3. Clean filesystems (keys, sockets, and APT keyring)
sudo rm -rf /var/lib/tailscale /run/tailscale
sudo rm -f /etc/apt/sources.list.d/tailscale.list
sudo rm -f /usr/share/keyrings/tailscale-archive-keyring.gpg
```