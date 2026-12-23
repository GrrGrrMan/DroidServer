# DroidServer: Headless Android Linux Server Framework

[![Debian 12](https://img.shields.io/badge/Userland-Debian_12_(Bookworm)-A80056?style=flat-square&logo=debian&logoColor=white)](https://www.debian.org/)
[![Kernel](https://img.shields.io/badge/Kernel-Linux_ARM64-333333?style=flat-square&logo=linux&logoColor=white)](https://kernel.org/)
[![Architecture](https://img.shields.io/badge/Arch-AArch64-0091BD?style=flat-square&logo=arm&logoColor=white)](https://arm.com)
[![Virtualization](https://img.shields.io/badge/Overhead-0%25_(Native_Chroot)-brightgreen?style=flat-square)]()
[![Flash Protection](https://img.shields.io/badge/Storage-RAM_tmpfs_Protected-orange?style=flat-square)]()
[![Process Supervisor](https://img.shields.io/badge/Supervisor-runit-2B037A?style=flat-square&logo=linux&logoColor=white)](http://smarden.org/runit/)
[![Mesh Network](https://img.shields.io/badge/Overlay-Tailscale-000000?style=flat-square&logo=tailscale&logoColor=white)](https://tailscale.com)

Turn an old or screen-cracked Android phone into a quiet, low-power ARM64 Linux server running native Debian 12 (Bookworm) straight on the phone's kernel. No VM overhead, no bloated emulation layer, and no constant writes wearing out the internal flash.

## How It Works

* **Native chroot, not a VM:** Debian runs directly on top of the Android Linux kernel. You get bare-metal speed without PRoot or emulator penalties.
* **Stops the Android UI, keeps networking:** Halts the Java framework and display compositor (`ctl.stop zygote`, `ctl.stop surfaceflinger`) while leaving `netd` running. Frees up around 3.0 to 4.5 GB of RAM on a typical phone.
* **Logs and caches live in RAM:** Phone flash memory is soldered down and can't be swapped out, so `pip`/`npm` caches, `.pyc` files, sockets, and daemon logs all go to tmpfs (`/dev/shm`, `/run`, `/tmp`).
* **Two power options:** Either keep the battery and cap charging around 60%-70% in software, or remove the cell entirely and feed the BMS board regulated DC power (about 4.0 V).
* **Out-of-band backup access:** Wireless ADB stays open on port `5555`, so you can still get into the host even if container SSH breaks.

## Reference Build (Oppo A91)

| Part | Details | Notes |
| :--- | :--- | :--- |
| **SoC** | MediaTek Helio P70 (`MT6771V`) | 4x Cortex-A73 @ 2.11 GHz + 4x Cortex-A53 @ 2.0 GHz |
| **RAM** | 8 GB LPDDR4X | ~6.6 GB free once Android UI is stopped |
| **Storage** | 128 GB UFS 2.1 | Volatile logs and caches redirected to RAM |
| **Power** | 9V PD/QC -> XL4015 Buck (4.00V DC) | Pouch cell removed; runs straight through the stock BMS |
| **Host OS** | ColorOS 11 (Android 11) | Kernel `4.14.186+`, rooted with Magisk |
| **Userland** | Debian 12 (Bookworm) ARM64 | 9 standard bind/virtual mounts |
| **Remote Access** | Tailscale | Passwordless SSH from outside the LAN |

## Documentation

* **[Overview](docs/README.md):** Specs, quick health check, and ground rules.
* **[Platform Architecture](docs/00_PLATFORM/README.md):** How power, Android recovery, the chroot, and runtimes fit together.
* **[Power & Thermals](docs/00_PLATFORM/Hardware_Power.md):** Software charge limiting vs. dummy battery DC conversion.
* **[Oppo A91 Hardware Notes](docs/hardware/oppo_a91.md):** Specific wiring, voltage calibration, BMS wake-up trick, and BROM flashing notes.
* **[Chroot Setup](docs/00_PLATFORM/Chroot_Engine.md):** Mount script, `suid` flags, OpenSSH, and stopping the Android UI.
* **[Services](docs/01_SERVICES/README.md):** `runit` services (Tailscale, Chrony, network watchdog, docs portal) and what this setup isn't meant for.

## Workstation Scripts (VS Code / PowerShell)

All regular deployment tasks live in `./workstation/` and can be run from VS Code (`Ctrl+Shift+B`) or PowerShell:

```powershell
# Copy the example config and set your phone's IP:
Copy-Item ./config.env.example ./config.env

# Check voltage, thermals, RAM, mounts, and running services:
powershell -ExecutionPolicy Bypass -File ./workstation/healthcheck.ps1

# Push host scripts (chroot launcher and boot script):
powershell -ExecutionPolicy Bypass -File ./workstation/push_host_scripts.ps1

# Push container configs and dotfiles:
powershell -ExecutionPolicy Bypass -File ./workstation/push_container.ps1

# Deploy workloads (00_base, 01_net_watchdog, chrony, etc.):
powershell -ExecutionPolicy Bypass -File ./workstation/deploy_workload.ps1

# Sync the docs portal (merges local workload docs automatically):
powershell -ExecutionPolicy Bypass -File ./workstation/sync_docs.ps1
```

## Endpoints

* **LAN SSH:** `ssh oppo@<device-ip>` (port `22`, passwordless `sudo`)
* **Tailscale SSH:** `ssh oppo@oppo-server`
* **Wireless ADB:** `adb connect <device-ip>:5555`
* **Docs Portal:** `http://<device-ip>:8080`
* **Hosted Public Docs:** `https://grrgrrman.github.io/DroidServer/`

## License

* **Code & scripts:** [MIT License](LICENSE)
* **Docs & showcase photos (`docs/`):** [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)