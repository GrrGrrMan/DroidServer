# Chrony NTP (`02_chrony`)

Keeps the system clock accurate over NTP.

* **Supervisor:** `runit` (`/etc/service/chrony`)
* **Logs:** `/dev/shm/svlog/chrony/current` (512 KB x 2 cap in RAM)

## Settings

* **Servers:** `time.cloudflare.com` and `time.google.com` (`iburst` for faster initial sync)
* **Stepping:** Jumps the clock immediately if it's off by more than 1.0 second during the first 3 updates (`makestep 1.0 3`).
* **RTC:** Keeps the hardware clock synced (`rtcsync`).
* **Drift file:** `/var/lib/chrony/chrony.drift`