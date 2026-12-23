# Platform Overview

This section covers the four lower layers that make the phone act like a reliable little Linux box: power, Android host recovery, the Debian chroot, and the core runtimes. App-level services sit on top of this and shouldn't need to touch anything down here.

---

## How the Layers Stack Up

```text
+-------------------------------------------------------------------------+
| Layer 3: Runtimes & Supervision (Runtime_Essentials.md)                 |
| - Node.js 24 LTS | Python 3.11.2 (venvs) | runit + svlogd               |
| - Caches and logs kept in RAM tmpfs (/dev/shm, /run, /tmp)              |
+-------------------------------------------------------------------------+
| Layer 2: Debian Chroot (Chroot_Engine.md)                               |
| - Debian 12 Bookworm ARM64 directly on the Android kernel (no PRoot/VM) |
| - 9 mounts: proc, sys, dev, dev/pts, shm, run, tmp, adb, host-bin       |
| - Stops Android UI via ctl.stop (keeps netd running, frees ~3.5 GB RAM) |
+-------------------------------------------------------------------------+
| Layer 1: Android Host & Recovery (Host_Recovery.md)                     |
| - ColorOS 11 (Android 11) | Magisk v30.7 | Kernel 4.14.186+             |
| - Boot script 00_server_init.sh | default gateway pinned in table main  |
+-------------------------------------------------------------------------+
| Layer 0: Power & Hardware (Hardware_Power.md)                           |
| - XL4015 buck set to 3.95V - 4.00V DC -> stock BMS board                |
| - Passive heatsinks | chassis screw kept in for BROM button ground      |
+-------------------------------------------------------------------------+
```

---

## Quick Telemetry Check

Run the health check script from your workstation (or press `Ctrl+Shift+B` in VS Code):

**`[Workstation:PS>]`**
```powershell
powershell -ExecutionPolicy Bypass -File ./workstation/healthcheck.ps1
```

### Healthy Baseline

| Check | Expected | What It Means |
| :--- | :--- | :--- |
| **Rail Voltage** | `3930` - `4000` mV | Comfortably above PMIC UVLO (3400 mV) and below OVP (4350 mV) |
| **Battery Status** | `Not charging` | Normal for a dummy battery without thermistor lines hooked up |
| **SoC Thermals** | `25C` - `50C` | Normal idle temp on passive heatsinks (`-127C` = unused sensor channel) |
| **Chroot Mounts** | `9 of 9` | `proc`, `sys`, `dev`, `dev/pts`, `dev/shm`, `run`, `tmp`, `mnt/adb`, `mnt/host-bin` |
| **Default Gateway** | Pinned in `table main` | Keeps routing working after Android UI shuts down |
| **Netd** | `running` | Native network manager is still alive |

---

## Things Worth Noting

| Area | Rule / Limit | Why |
| :--- | :--- | :--- |
| **Rail Voltage (`V_BAT`)** | `3.95V - 4.00V DC` | Under `3.40V` trips the MT6358 PMIC under-voltage cutoff; over `4.35V` trips BMS over-voltage protection. |
| **Backfeed Safety** | `V_IN >= 9.0V` before PC USB | Powering the buck first stops current from backfeeding through its internal diode when you plug in a PC cable. |
| **Reboots** | Avoid host `reboot` | With no battery and no USB charging voltage, a warm reboot drops rails to 0V and latches the board off (`cold,powerkey`). Restart the Debian userland instead. |
| **Headless Build** | Screen is dead | Stick to CLI/headless tools. Anything requiring Android's UI stack keeps ~3.5 GB of RAM tied up. |
| **Network Permissions** | Group `aid_inet` (GID 3003) | Android blocks non-root sockets unless the user is in `aid_inet`. |
| **Flash Wear** | Keep temp writes in RAM | Soldered UFS 2.1 flash can't be replaced, so caches, sockets, and logs belong in `/dev/shm`, `/run`, and `/tmp`. |
| **Host Bind-Mounts** | Leave `/mnt/adb` and `/mnt/host-bin` alone | Those are live host directories mounted for emergencies; accidental edits can break boot. |
| **Mount Checks** | Grep `/proc/mounts` | Toybox `mountpoint -q` gets confused by same-filesystem bind mounts and stacks duplicates. |

---

## Pages in This Section

1. **[Power & Thermals](Hardware_Power.md)** - Software charge capping vs. dummy battery DC conversion, cooling, and backfeed notes.
2. **[Host Recovery & Root](Host_Recovery.md)** - MediaTek BROM flashing with `mtkclient`, Magisk headless root settings, ADB keys, and `00_server_init.sh`.
3. **[Chroot Setup](Chroot_Engine.md)** - The `chroot-debian.sh` mount script, 9 mounts, `suid` remount, `aid_inet`, OpenSSH, and stopping the Android UI.
4. **[Runtimes & runit](Runtime_Essentials.md)** - Node.js 24 LTS, Python 3.11 virtualenvs, `runit` supervision, and RAM-capped logging.