# Tailscale (`06_tailscale`)

WireGuard mesh VPN and Tailscale SSH for reaching the phone outside your local network.

* **Supervisor:** `runit` (`/etc/service/tailscaled`)
* **Logs:** `/dev/shm/svlog/tailscaled/current` (512 KB x 2 cap in RAM)

## Details

* **Required flags / env:** `--tun=userspace-networking` (avoids Android `netd` `SO_MARK` routing conflicts) and `TS_DEBUG_DISABLE_UDP_GSO=true` (prevents ~5 KB/s outbound UDP GSO stalls on the Android `4.14` Wi-Fi stack).
* **Socket:** `/run/tailscale/tailscaled.sock`
* **State:** `/var/lib/tailscale/tailscaled.state`
* **Check:** `tailscale status && tailscale ip -4`