# Overview

Global specs, layout map, health check baseline, and the handful of rules worth remembering before poking at things.

---

## Current Setup

| Component | Details |
| :--- | :--- |
| **Device** | Oppo A91 (`CPH2021`) \| MediaTek Helio P70 (`MT6771V`) \| 8 GB LPDDR4X \| 128 GB UFS 2.1 |
| **Host OS** | ColorOS 11 (Android 11) \| Magisk v30.7 \| Linux Kernel `4.14.186+` |
| **Linux Userland** | Debian 12 (Bookworm) ARM64 native chroot (9 mounts) |
| **Runtimes** | Python 3.11.2 (venvs / PEP 668) \| Node.js 24 LTS \| `runit` (`runsvdir` / `svlogd`) |
| **Core Services** | Network watchdog \| Chrony NTP \| `svlogd` RAM-capped logs \| Docs portal |
| **Remote Access** | Tailscale (`100.x.y.z`) \| Tailscale SSH (`oppo@oppo-server`) |
| **Flash Protection** | Caches, bytecode, sockets, and logs on tmpfs (`/dev/shm`, `/run`, `/tmp`) |
| **Hardware State** | No working display \| DC-powered dummy battery (3.93V - 4.00V DC) |
| **Local IP** | `192.168.1.35` (DHCP reservation) \| Hostname: `oppo` |
| **SSH** | `oppo@192.168.1.35:22` (passwordless `sudo`) \| Fallback: `root@192.168.1.35:22` |

---

## How the Docs Are Organized

Platform stuff is separated from app workloads so adding or tweaking a service doesn't require rewriting core docs.

```text
DroidServer/
├── Overview                <-- You are here
|
├── Platform (Core Setup)
│   ├── Hardware_Power      <-- Battery limiting, 4.00V buck setup, thermals
│   ├── Host_Recovery       <-- Magisk boot script, wireless ADB, BROM flashing
│   ├── Chroot_Engine       <-- Mount script, suid flag, SSH, freeing Android RAM
│   └── Runtime_Essentials  <-- Node 24, Python 3.11, runit, tmpfs caches
│
├── Services & Limits
│   ├── Docs_Portal         <-- Self-hosted Docsify server (:8080)
│   ├── Tailscale           <-- Mesh VPN & remote SSH
│   ├── Limitations         <-- What this setup is not built for
│   └── _TEMPLATE           <-- Starting template for new service docs
│
├── Hardware
│   └── oppo_a91            <-- Phone-specific wiring, BMS jump, unbricking
│
└── Showcase
    └── Field Notes         <-- Real-world jobs and uptime snapshots
```

---

## Quick Health Check

Run from your workstation (or press `Ctrl+Shift+B` in VS Code):

**`[Workstation:PS>]`**
```powershell
powershell -ExecutionPolicy Bypass -File ./workstation/healthcheck.ps1
```

### What "Healthy" Looks Like

| Check | Expected | Meaning |
| :--- | :--- | :--- |
| **Rail Voltage** | `3930` - `4000` mV | Buck converter sitting comfortably between UVLO and OVP limits |
| **Available RAM** | `> 6,500 MB` | Android UI is stopped; most memory is free for Debian |
| **Zygote** | Empty or `stopped` | Display and Android app runtime are down |
| **Netd** | `running` | Host networking and routing tables are still alive |
| **Mounts** | `9 of 9` | `proc`, `sys`, `dev`, `dev/pts`, `dev/shm`, `run`, `tmp`, `mnt/adb`, `mnt/host-bin` |
| **Ports** | `5555`, `22`, `8080` (+ apps) | ADB (`:5555`), SSH (`:22`), Docs (`:8080`) |

---

## Shell Labels Used in These Docs

* **`[Workstation:PS>]`** - PowerShell 7+ on Windows
* **`[Workstation:Arch-Fish>]`** - Fish shell on Arch Linux
* **`[Host:Android#]`** - Root shell on Android (`adb -s 192.168.1.35:5555 shell su`)
* **`[Debian:oppo$]`** - Normal Debian shell (`ssh oppo@192.168.1.35` or `ssh oppo@oppo-server`)
* **`[Debian:root#]`** - Root shell inside Debian

---

## Ground Rules

* **Don't run host `reboot`:**
  On this MT6771 + MT6358 board with a dummy battery and no USB charging voltage, a software reboot (`reboot`, `reboot -f`, `echo b > /proc/sysrq-trigger`) drops the power rails to 0V and latches the phone completely off until you physically jump `PWRKEY` to ground. If something wedges, restart the Debian userland instead:
  `pkill -u oppo && /data/local/bin/chroot-debian.sh /usr/sbin/sshd && /data/local/bin/chroot-debian.sh /usr/local/bin/start-runit.sh`

* **Leave host bind-mounts alone unless you mean it:**
  `/mnt/adb` and `/mnt/host-bin` are mounted inside Debian for emergencies. Don't edit files there during normal app work—changes persist on the Android host and can break boot scripts.

* **Power the buck before plugging in PC USB:**
  Make sure the buck converter input is live (`V_IN >= 9.0V`) before connecting a USB cable to a PC, otherwise current can backfeed through the converter's body diode.

* **Keep everything headless:**
  The screen is dead. Don't rely on tools or installers that pop up a GUI or wait for a screen tap.

* **Leave the chassis screw above the vibration motor installed:**
  On the Oppo A91, that screw clamps the volume button flex pads to ground. Without it, the volume buttons won't register for BROM recovery.

* **Keep sleep disabled:**
  Boot init writes `off` to `/sys/power/autosleep` and grabs a wake lock so the CPU stays responsive 24/7.

* **Keep temp junk in RAM:**
  Put logs, build files, and package caches on `/dev/shm`, `/run`, or `/tmp` to avoid wearing out the soldered UFS storage.