# Network Watchdog (`01_net_watchdog`)

Simple loop that checks whether the Wi-Fi gateway still responds to ping and kicks the interface/route back into place if it drops.

* **Supervisor:** `runit` (`/etc/service/net-watchdog`)
* **Logs:** `/dev/shm/svlog/net-watchdog/current` (512 KB x 2 cap in RAM)

## How It Works

* **Interface:** `wlan0`
* **Gateway lookup:** Reads the default gateway from `ip route show table all` at startup (falling back to `192.168.1.1`) and caches it in memory. It only re-queries the routing table if a ping fails, keeping idle forks low.
* **Interval:** Pings once every 45 seconds.
* **Dependency:** Needs `iputils-ping` (if `ping` disappears and returns exit 127, it logs once and sleeps 5 minutes).
* **Quiet logs:** Only logs state transitions (up -> down, down -> up) so a dead router doesn't spam RAM logs.
* **Recovery steps on failure:**
  1. Waits 3 seconds and tries again to ignore quick Wi-Fi blips.
  2. Brings `wlan0` up (`ip link set wlan0 up`).
  3. Re-enables MediaTek CAM power mode if `/proc/net/wlan/setCAM` is writable.
  4. Re-pins the default route in `table main` and adds the `pref 30000` rule.