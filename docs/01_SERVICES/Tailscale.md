# Tailscale

Mesh VPN and passwordless SSH so you can reach the phone from anywhere without opening router ports or messing with dynamic DNS.

* **Address:** Tailnet IP (`100.x.y.z`) | Socket: `/run/tailscale/tailscaled.sock` | WireGuard UDP: `:41641`
* **Health check:** `tailscale status && tailscale ip -4`
* **Supervisor:** `runit` (`/etc/service/tailscaled`, from `workloads/06_tailscale`)

## Common Commands

**`[Debian:oppo$]`**
```bash
# Start / stop / restart
sudo sv up /etc/service/tailscaled
sudo sv down /etc/service/tailscaled
sudo sv restart /etc/service/tailscaled

# Follow logs (RAM buffer)
tail -n 50 -f /dev/shm/svlog/tailscaled/current
```

## Paths & Important Flag

| Item | Path (Inside Chroot) | Notes |
| :--- | :--- | :--- |
| **Daemon** | `/usr/sbin/tailscaled` | Main Tailscale daemon |
| **CLI** | `/usr/bin/tailscale` | Control tool |
| **Socket** | `/run/tailscale/tailscaled.sock` | Control socket in RAM tmpfs |
| **State** | `/var/lib/tailscale/tailscaled.state` | Node keys and login state on flash |
| **RAM Logs** | `/dev/shm/svlog/tailscaled/current` | Capped at 512 KB x 2 via `svlogd` |
| **Service dir** | `/etc/sv/tailscaled/run` | Managed by `workloads/06_tailscale` |

### Why `--tun=userspace-networking` Is Required

Keep both `--tun=userspace-networking` and `TS_DEBUG_DISABLE_UDP_GSO=true`:
* **`--tun=userspace-networking`:** In kernel TUN mode, Tailscale sets routing marks (`SO_MARK`) that clash with Android `netd`'s policy routing rules, breaking outbound traffic with `connect: network is unreachable`.
* **`TS_DEBUG_DISABLE_UDP_GSO=true`:** On the Android `4.14` Wi-Fi stack, send-side UDP GSO (`UDP_SEGMENT`) stalls outbound Tailscale transfers down to ~5 KB/s (~27-33s for 145 KB). Disabling it brings throughput back to normal (~0.15s).

```sh
#!/bin/sh
exec /usr/bin/env TS_DEBUG_DISABLE_UDP_GSO=true /usr/sbin/tailscaled --tun=userspace-networking --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock 2>&1
```

## Using It

### Tailscale SSH

From any machine on your tailnet:

```bash
ssh oppo@oppo-server
# Or by Tailscale IP:
ssh oppo@100.x.y.z
```

### Sharing a Local Port Over the Tailnet

To expose a service running on localhost/LAN (for example, the docs portal on `:8080`) privately to your tailnet:

**`[Debian:oppo$]`**
```bash
sudo tailscale serve --bg 8080
# Available on your tailnet via your MagicDNS hostname
```

## Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **`connect: network is unreachable`** | Started without `--tun=userspace-networking`, colliding with Android `netd` routing marks. | Check `/etc/sv/tailscaled/run`, redeploy `06_tailscale`, and restart it. |
| **`failed to connect to local tailscaled`** | Daemon isn't running or `/run/tailscale/tailscaled.sock` is missing. | Check `sudo sv status /etc/service/tailscaled`, look at `/dev/shm/svlog/tailscaled/current`, and verify `/run/tailscale` exists. |
| **Shows Offline after a soft-restart** | `runsvdir` wasn't started back up. | Run `sudo /usr/local/bin/start-runit.sh` and check `sudo sv status /etc/service/tailscaled`. |
| **Tiny requests fast, downloads crawl at ~5 KB/s** | Send-side UDP GSO stalling outbound packets on the Android `4.14` Wi-Fi stack. | Make sure `/etc/sv/tailscaled/run` includes `TS_DEBUG_DISABLE_UDP_GSO=true`, redeploy `06_tailscale`, and confirm `envknob: TS_DEBUG_DISABLE_UDP_GSO="true"` in `/dev/shm/svlog/tailscaled/current`. |

## Removing Tailscale

Either run `deploy_workload.ps1 -Module 06_tailscale -Action uninstall`, or clean it up manually:

**`[Debian:oppo$]`**
```bash
sudo sv down /etc/service/tailscaled 2>/dev/null || true
sudo rm -rf /etc/service/tailscaled /etc/sv/tailscaled /dev/shm/svlog/tailscaled

sudo apt-get purge -y tailscale && sudo apt-get autoremove -y

sudo rm -rf /var/lib/tailscale /run/tailscale
sudo rm -f /etc/apt/sources.list.d/tailscale.list
sudo rm -f /usr/share/keyrings/tailscale-archive-keyring.gpg
```