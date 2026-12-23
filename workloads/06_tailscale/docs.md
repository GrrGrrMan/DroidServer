# Tailscale (`06_tailscale`)

WireGuard mesh VPN and Tailscale SSH for reaching the phone outside your local network.

* **Supervisor:** `runit` (`/etc/service/tailscaled`)
* **Logs:** `/dev/shm/svlog/tailscaled/current` (512 KB x 2 cap in RAM)

## Details

* **Required flag:** `--tun=userspace-networking` (avoids Android `netd` `SO_MARK` routing conflicts).
* **Socket:** `/run/tailscale/tailscaled.sock`
* **State:** `/var/lib/tailscale/tailscaled.state`
* **Check:** `tailscale status && tailscale ip -4`