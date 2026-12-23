# Host Recovery & Root

This page covers the Android side of the phone: unbricking through MediaTek BootROM if something breaks, keeping Magisk from waiting on a dead screen, trusting your PC's ADB key permanently, and the boot script that brings everything up.

---

## 1. Unbricking via MediaTek BROM

If Android bootloops, shows Red State, or won't come up at all, the MT6771 BootROM (BROM) lets you read and flash partitions straight from hardware—even with a broken OS.

### Getting into BROM

1. Make sure the external power supply is on and feeding **3.95V - 4.00V DC** to the BMS board.
2. Make sure the chassis screw above the vibration motor is tightened down (it grounds the volume flex pads).
3. Plug a 4-wire USB data cable into your PC.
4. Hold **Volume Up + Volume Down** together.
5. Run:

**`[Workstation:PS>]`**
```powershell
python mtk printgpt
```

If it prints the partition table, you're in.

### Common Partition Commands

**`[Workstation:PS>]`**
```powershell
# Flash stock boot image (remove root)
python mtk w boot boot.img

# Flash Magisk-patched boot image
python mtk w boot magisk_patched.img

# Disable Android Verified Boot (AVB / dm-verity)
python mtk w vbmeta vbmeta.img.empty

# Wipe corrupted userdata and cache
python mtk e metadata,userdata,md_udc

# Restore stock seccfg
python mtk w seccfg seccfg.bin

# Reset / normal boot
python mtk reset
```

---

## 2. Headless Magisk Settings

With no working screen, Magisk cannot ask for permission on-screen—if it tries, `su` just hangs. Set it to auto-grant UID `2000` (`shell`) and turn off toast/log spam (which also breaks once Zygote is stopped).

**`[Host:Android#]`**
```bash
magisk --sqlite "INSERT OR REPLACE INTO settings (key,value) VALUES ('su_auto_response',1);"
magisk --sqlite "INSERT OR REPLACE INTO settings (key,value) VALUES ('su_access',3);"
magisk --sqlite "INSERT OR REPLACE INTO settings (key,value) VALUES ('su_notification',0);"
magisk --sqlite "INSERT OR REPLACE INTO policies (uid,policy,until,logging,notification) VALUES (2000,2,0,0,0);"
```

---

## 3. Permanent Workstation ADB Key (`adb_keys`)

Avoid losing wireless ADB trust or getting stuck waiting for an "Allow USB debugging" popup:

**`[Workstation:PS>]`**
```powershell
# Push your workstation's public ADB key:
adb -s 192.168.1.35:5555 push "$($env:USERPROFILE)\.android\adbkey.pub" /data/local/tmp/workstation_key.pub

# Append it to the system keystore and fix permissions:
@'
cat /data/local/tmp/workstation_key.pub >> /data/misc/adb/adb_keys
chown system:shell /data/misc/adb/adb_keys
chmod 640 /data/misc/adb/adb_keys
rm -f /data/local/tmp/workstation_key.pub
'@ | adb -s 192.168.1.35:5555 shell su
```

---

## 4. Boot Script (`service.d/00_server_init.sh`)

ColorOS 11 likes to turn off Developer Options after 10 minutes and put Wi-Fi to sleep when the screen is off. Magisk runs this script once at late boot to keep the phone awake, turn off UFS swapfile expansion, lock down wireless ADB, pin the default gateway, start Debian (`sshd` + `runit`), and then stop the Android UI to free up RAM.

* **Host path:** `/data/adb/service.d/00_server_init.sh`
* **Permissions:** `755` (`-rwxr-xr-x`)

**`[Host:Android#]`**
```bash
#!/system/bin/sh
# Wait for Android framework completion
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done

# 1. Defeat Android sleep, timeouts, and aggressive power restrictions
settings put global oppo_developer_options_auto_close 0 2>/dev/null || true
settings put global development_settings_enabled 1 2>/dev/null || true
settings put global wifi_sleep_policy 2 2>/dev/null || true
settings put global wifi_wakeup_available 1 2>/dev/null || true
settings put global low_power 0 2>/dev/null || true
svc power stayon true 2>/dev/null || true
dumpsys deviceidle disable 2>/dev/null || true

# 2. Kernel deep-sleep & radio latency locks
echo off > /sys/power/autosleep 2>/dev/null || true
echo "droid-server" > /sys/power/wake_lock 2>/dev/null || true
command -v iw >/dev/null 2>&1 && iw dev wlan0 set power_save off 2>/dev/null || true
[ -w /proc/net/wlan/setCAM ] && echo "CAM 1" > /proc/net/wlan/setCAM 2>/dev/null || true

# Disable ColorOS UFS loopback swapfile (RAM Expansion) so swap uses RAM zram0 only
for sw in $(awk '/loop|\/data\//{print $1}' /proc/swaps 2>/dev/null); do
  swapoff "$sw" 2>/dev/null || true
done

# 3. Lock Wireless ADB to Port 5555
setprop persist.adb.tcp.port 5555
setprop service.adb.tcp.port 5555
stop adbd
start adbd

# 4. Wait for Wi-Fi association and an IPv4 address on wlan0 (up to 90s for post-blackout router boot)
IFACE="wlan0"
TIMEOUT=90
while [ $TIMEOUT -gt 0 ]; do
  if ip -4 addr show dev "$IFACE" 2>/dev/null | grep -q "inet "; then
    break
  fi
  sleep 1
  TIMEOUT=$((TIMEOUT - 1))
done

# Re-assert Wi-Fi power-save off / MediaTek CAM after wlan0 association
command -v iw >/dev/null 2>&1 && iw dev wlan0 set power_save off 2>/dev/null || true
[ -w /proc/net/wlan/setCAM ] && echo "CAM 1" > /proc/net/wlan/setCAM 2>/dev/null || true

# 5. Lock default gateway in the 'main' routing table
# Scans all routing tables to capture Android netd's interface-specific gateway
GATEWAY=$(ip route show table all 2>/dev/null | grep "default via" | grep "$IFACE" | head -n 1 | awk '{print $3}')
[ -z "$GATEWAY" ] && GATEWAY=$(getprop dhcp.${IFACE}.gateway)
[ -z "$GATEWAY" ] && GATEWAY="192.168.1.1"

if [ -n "$GATEWAY" ]; then
  ip route replace default via "$GATEWAY" dev "$IFACE" table main 2>/dev/null || true
  ip rule add from all lookup main pref 30000 2>/dev/null || true
fi

# 6. Launch container platform daemons (sshd + runit supervision)
/data/local/bin/chroot-debian.sh "/usr/sbin/sshd"
/data/local/bin/chroot-debian.sh "/usr/local/bin/start-runit.sh"

# 7. Settle network tunnels
sleep 15

# 8. Surgical Headless Kill-Switch: Reclaim ~3.5 GB RAM while preserving netd and adbd
setprop ctl.stop zygote
setprop ctl.stop zygote_secondary
setprop ctl.stop surfaceflinger
setprop ctl.stop audioserver
```

---

## 5. System Info (`fastfetch`)

Debian 12 doesn't ship `fastfetch` in apt, so the ARM64 `.deb` gets downloaded into RAM (`/tmp`) instead of hitting flash storage. This is also automated in `workloads/04_fastfetch/install.sh`:

```bash
curl -sL https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-aarch64.deb -o /tmp/fastfetch.deb
sudo apt install -y /tmp/fastfetch.deb
rm -f /tmp/fastfetch.deb
```

---

## 6. Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **Wireless ADB refused on `:5555`** | Wi-Fi went to sleep or `adbd` didn't bind to TCP. | Check the router's DHCP lease. If the IP is up, plug in USB (buck powered first), check `adb devices`, and inspect `getprop service.adb.tcp.port`. |
| **USB disconnects every ~5 seconds** | AVB / Red State bootloop. | Hold Vol+ and Vol-, catch BROM with `mtkclient`, reflash `vbmeta.img.empty`, and check `boot.img`. |
| **`adb shell su` hangs forever** | Magisk reset `su_auto_response` or lost the UID 2000 policy. | Re-run the SQLite commands in Section 2. |
| **Host CPU stuck near 100% in `app_process` / `magiskd`** | Magisk trying to send toast notifications or su logs to Android's dead `ActivityManager`. | Set `logging=0`, `notification=0`, and `su_notification=0` in Magisk's SQLite DB. Kill stuck worker children while leaving the main `magiskd` daemon alone. |
| **Stray background jobs left on host** | Commands launched over ADB with `&` without redirecting stdout/stderr keep the session open. | Run background services under `runit` inside Debian instead of raw `&` jobs on the Android host. |