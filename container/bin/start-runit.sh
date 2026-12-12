#!/bin/sh
sysctl --system >/dev/null 2>&1 || {
  echo 300 > /proc/sys/vm/vfs_cache_pressure 2>/dev/null || true
  echo 10 > /proc/sys/vm/swappiness 2>/dev/null || true
}
if ! pgrep -x runsvdir >/dev/null 2>&1; then
  setsid /usr/bin/runsvdir -P /etc/service >/dev/null 2>&1 < /dev/null &
fi