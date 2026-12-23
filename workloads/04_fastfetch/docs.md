# Fastfetch (`04_fastfetch`)

Small system-info tool printed when you open an interactive SSH session (configured in `~/.bashrc`).

## Notes

* Debian 12 doesn't package `fastfetch`, so the installer grabs the ARM64 `.deb` into `/tmp` (RAM tmpfs), installs it, and deletes it.
* Voltage and temperature readings come straight from kernel sysfs (`/sys/class/power_supply` and `/sys/class/thermal`).