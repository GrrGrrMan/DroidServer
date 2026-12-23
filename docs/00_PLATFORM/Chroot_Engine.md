# Chroot Setup

Debian 12 (Bookworm) runs in a normal Linux chroot directly on the phone's Android `4.14.186+` kernel. There's no VM and no PRoot translation layer—just a rootfs under `/data/local/debian/` with the right kernel filesystems mounted in.

---

## 1. The 9 Mounts

```text
/data/local/debian/
├── proc/          [procfs]  Process info and CPU stats
├── sys/           [sysfs]   Kernel devices, temps, power info
├── dev/           [bind]    Device nodes (/dev/null, urandom, etc.)
├── dev/pts/       [devpts]  Pseudo-terminals (needed for SSH)
├── dev/shm/       [tmpfs]   512 MB RAM disk for logs and package caches
├── run/           [tmpfs]   RAM tmpfs for sockets, PID files, resolv.conf (mode 0755)
├── tmp/           [tmpfs]   256 MB RAM scratch space (mode 1777)
├── mnt/adb/       [bind]    Android /data/adb (emergency access)
`-- mnt/host-bin/  [bind]    Android /data/local/bin (emergency access)
```

Total expected active mounts: **9**.

---

## 2. Chroot Launcher Script (`chroot-debian.sh`)

This script syncs the hostname, makes sure `/data` allows `suid` (needed for `sudo`) and uses `noatime`, sets up the 9 mounts without stacking duplicates, refreshes `/run/resolv.conf` in RAM, and runs your command (or opens a bash login shell) with a clean environment.

* **Host path:** `/data/local/bin/chroot-debian.sh`
* **Permissions:** `755` (`-rwxr-xr-x`)
* **Why grep `/proc/mounts`?** Toybox `mountpoint -q` lies on bind mounts from the same filesystem and happily stacks duplicate mounts on every call. Checking `/proc/mounts` directly avoids that.

**`[Host:Android#]`**
```bash
#!/system/bin/sh
CHROOT_DIR="/data/local/debian"

# 0. Sync hostname, enforce SUID, and disable flash atime overhead on /data
HOST_NAME=$(cat "$CHROOT_DIR/etc/hostname" 2>/dev/null || echo "oppo")
setprop net.hostname "$HOST_NAME"
hostname "$HOST_NAME" 2>/dev/null || true
mount -o remount,suid,noatime /data

# 1. Mount virtual kernel filesystems using /proc/mounts checks (prevents duplicate stacking)
grep -qs " $CHROOT_DIR/proc " /proc/mounts || mount -t proc proc "$CHROOT_DIR/proc"
grep -qs " $CHROOT_DIR/sys " /proc/mounts  || mount -t sysfs sys "$CHROOT_DIR/sys"
grep -qs " $CHROOT_DIR/dev " /proc/mounts  || mount -o bind /dev "$CHROOT_DIR/dev"

# Ensure target directories exist
mkdir -p "$CHROOT_DIR/dev/pts"
mkdir -p "$CHROOT_DIR/dev/shm"
mkdir -p "$CHROOT_DIR/run"
mkdir -p "$CHROOT_DIR/tmp"
mkdir -p "$CHROOT_DIR/mnt/adb"
mkdir -p "$CHROOT_DIR/mnt/host-bin"

# Mount pseudo-terminals and in-memory tmpfs partitions (Total 9 canonical mounts)
grep -qs " $CHROOT_DIR/dev/pts " /proc/mounts || mount -t devpts devpts -o rw,nosuid,noexec,relatime,mode=600,ptmxmode=0666 "$CHROOT_DIR/dev/pts"
grep -qs " $CHROOT_DIR/dev/shm " /proc/mounts || mount -t tmpfs tmpfs -o size=512M "$CHROOT_DIR/dev/shm"
grep -qs " $CHROOT_DIR/run " /proc/mounts     || mount -t tmpfs tmpfs -o mode=0755,nosuid,nodev "$CHROOT_DIR/run"
grep -qs " $CHROOT_DIR/tmp " /proc/mounts     || mount -t tmpfs tmpfs -o mode=1777,nosuid,nodev,size=256M "$CHROOT_DIR/tmp"

# Host bind mounts for maintenance
grep -qs " $CHROOT_DIR/mnt/adb " /proc/mounts      || mount -o bind /data/adb "$CHROOT_DIR/mnt/adb"
grep -qs " $CHROOT_DIR/mnt/host-bin " /proc/mounts || mount -o bind /data/local/bin "$CHROOT_DIR/mnt/host-bin"

# Pre-create runtime socket directories on tmpfs with strict POSIX permissions
mkdir -p "$CHROOT_DIR/run/tailscale"
mkdir -p "$CHROOT_DIR/run/sshd"
chmod 0755 "$CHROOT_DIR/run/tailscale"
chmod 0755 "$CHROOT_DIR/run/sshd"

# 2. In-Memory DNS: Ensure /etc/resolv.conf is a relative symlink to RAM tmpfs (/run/resolv.conf)
if [ ! -L "$CHROOT_DIR/etc/resolv.conf" ]; then
  rm -f "$CHROOT_DIR/etc/resolv.conf"
  ln -sf ../run/resolv.conf "$CHROOT_DIR/etc/resolv.conf"
fi

# Dynamically populate/refresh DNS in RAM tmpfs (zero flash wear)
PRIMARY_DNS=$(getprop net.dns1)
SECONDARY_DNS=$(getprop net.dns2)
if [ -n "$PRIMARY_DNS" ]; then
  {
    echo "nameserver $PRIMARY_DNS"
    [ -n "$SECONDARY_DNS" ] && echo "nameserver $SECONDARY_DNS"
    echo "nameserver 1.1.1.1"
    echo "nameserver 8.8.8.8"
  } > "$CHROOT_DIR/run/resolv.conf"
elif [ ! -s "$CHROOT_DIR/run/resolv.conf" ]; then
  {
    echo "nameserver 1.1.1.1"
    echo "nameserver 8.8.8.8"
  } > "$CHROOT_DIR/run/resolv.conf"
fi

# 3. Clean POSIX Linux environment definition
ENV_CMD="/usr/bin/env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root USER=root TERM=xterm-256color LANG=C.UTF-8"

# 4. Execute passed command or open interactive bash login shell (Exec-safe)
if [ $# -eq 0 ]; then
  exec chroot "$CHROOT_DIR" $ENV_CMD /bin/bash --login
elif [ $# -eq 1 ]; then
  exec chroot "$CHROOT_DIR" $ENV_CMD /bin/bash -c "$1"
else
  exec chroot "$CHROOT_DIR" $ENV_CMD "$@"
fi
```

---

## 3. Non-Root User & Network Access (`aid_inet`)

Android kernels only let processes in specific group IDs open network sockets. A regular Linux user needs to be in `aid_inet` (GID `3003`) to reach the network without root, and `aid_net_raw` (`3004`) for raw sockets like `ping`.

### Standard User (`oppo`)

* **User:** `oppo` (UID `1000`)
* **Sudo:** Passwordless via `/etc/sudoers.d/oppo`
* **Android network groups:** `aid_inet` (`3003`), `aid_net_raw` (`3004`)

**`[Debian:root#]`**
```bash
groupadd -g 3003 aid_inet 2>/dev/null || true
groupadd -g 3004 aid_net_raw 2>/dev/null || true
usermod -aG sudo,adm,users,aid_inet,aid_net_raw oppo
echo "oppo ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/oppo
chmod 0440 /etc/sudoers.d/oppo
```

---

## 4. SSH Access

* **Hostname:** `oppo`
* **LAN IP & Port:** `192.168.1.35:22`
* **Normal SSH:** `oppo@192.168.1.35`
* **Tailscale SSH:** `oppo@oppo-server`

---

## 5. Keeping Writes Off the Flash Storage

Because the UFS 2.1 chip is soldered to the board, anything noisy goes into RAM tmpfs:

1. **`/dev/shm` (512 MB tmpfs):** Daemon logs, `.cache/pip`, `.npm`, `.pycache`.
2. **`/run` (tmpfs):** SSH runtime files, `resolv.conf`, Tailscale socket (`/run/tailscale/tailscaled.sock`).
3. **`/tmp` (256 MB tmpfs):** Temp downloads, `.deb` staging, lockfiles.
4. **Log rotation:** `runit`'s `svlogd` writes to `/dev/shm/svlog/<service>/` with a hard cap of **512 KB x 2 files (1 MB max)** per service.

---

## 6. Startup on Cold Boot

`/data/adb/service.d/00_server_init.sh` handles boot in order:

1. Waits until `wlan0` gets an IPv4 address.
2. Pins the default gateway in routing table `main`.
3. Starts Debian `sshd` and runs `/usr/local/bin/start-runit.sh` (which applies `vm.vfs_cache_pressure=300` and launches `runsvdir`).
4. Stops `zygote`, `zygote_secondary`, `surfaceflinger`, and `audioserver` using `ctl.stop` to free ~3.5 GB of RAM while leaving `netd` running.

(Don't run the blunt Android `stop` command—in Android 11 that kills `netd` too.)

---

## 7. Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **More than 9 active mounts** | Old `mountpoint -q` check missed bind mounts on the same filesystem and stacked duplicates. | Check that `chroot-debian.sh` uses `grep -qs " ... " /proc/mounts`, then clean extras with `umount -l /data/local/debian/mnt/*`. |
| **`special device /data/local/bin does not exist` inside SSH** | Trying to bind-mount host directories from inside the chroot. | Bind mounts have to be made from the Android host in `/data/local/bin/chroot-debian.sh`. |
| **Services don't start after boot** | `runsvdir` didn't launch, or `/etc/service` is pointing at Debian's default profile. | Check `00_server_init.sh` calls `/data/local/bin/chroot-debian.sh "/usr/local/bin/start-runit.sh"` and `readlink -f /etc/service` points to `/etc/runit/runsvdir/oppo`. |
| **`sudo: effective uid is not 0` / `nosuid`** | `/data` was remounted without `suid`. | Run `mount -o remount,suid /data` on the Android host. |
| **SSH refused on `:22` after cold boot** | `/run/sshd` on fresh tmpfs ended up group/world-writable. | Ensure `chroot-debian.sh` runs `chmod 0755 "$CHROOT_DIR/run/sshd"`, or run it manually and start `/usr/sbin/sshd`. |
| **Slow RAM creep (~10 MB over a couple weeks)** | Kernel `proc_inode_cache` / `dentry` buildup pinning `selinux_inode_security` slabs in `SUnreclaim`, or `/dev/shm` log growth. | Check `grep -E 'Shmem|Slab|SUnreclaim' /proc/meminfo` and `/proc/slabinfo`. Confirm `vm.vfs_cache_pressure=300` is set (`/etc/sysctl.d/99-server.conf`). Free cached inodes with `echo 2 > /proc/sys/vm/drop_caches` and inspect `/dev/shm/svlog/`. |