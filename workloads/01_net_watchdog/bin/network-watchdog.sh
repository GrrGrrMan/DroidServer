#!/bin/bash
IFACE="wlan0"

get_active_gateway() {
  local gw
  gw=$(ip route show table all 2>/dev/null | grep "default via" | grep "$IFACE" | head -n 1 | awk '{print $3}')
  echo "$gw"
}

GW=$(get_active_gateway)
[ -z "$GW" ] && GW="192.168.1.1"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Network watchdog active for $IFACE (Target Gateway: $GW)"

IS_DOWN=0

while true; do
  sleep 45

  ping -c 1 -W 2 "$GW" >/dev/null 2>&1
  rc=$?

  if [ "$rc" -eq 127 ]; then
    if [ "$IS_DOWN" -eq 0 ]; then
      echo "[$(date '+%Y-%m-%d %H:%M:%S')] [CRIT] 'ping' binary missing. Watchdog paused."
      IS_DOWN=1
    fi
    sleep 300
    continue
  fi

  if [ "$rc" -ne 0 ]; then
    sleep 3
    CURRENT_GW=$(get_active_gateway)
    [ -n "$CURRENT_GW" ] && GW="$CURRENT_GW"

    if ! ping -c 1 -W 2 "$GW" >/dev/null 2>&1; then
      if [ "$IS_DOWN" -eq 0 ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Gateway $GW unreachable. Re-asserting Layer 3 route in table main..."
        IS_DOWN=1
      fi

      ip link set "$IFACE" up 2>/dev/null
      [ -w /proc/net/wlan/setCAM ] && echo "CAM 1" > /proc/net/wlan/setCAM 2>/dev/null || true
      ip route replace default via "$GW" dev "$IFACE" table main 2>/dev/null || true
      ip rule add from all lookup main pref 30000 2>/dev/null || true

      if ping -c 1 -W 2 "$GW" >/dev/null 2>&1; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Gateway connectivity successfully restored."
        IS_DOWN=0
      fi
    else
      [ "$IS_DOWN" -eq 1 ] && echo "[$(date '+%Y-%m-%d %H:%M:%S')] Gateway connectivity recovered." && IS_DOWN=0
    fi
  else
    [ "$IS_DOWN" -eq 1 ] && echo "[$(date '+%Y-%m-%d %H:%M:%S')] Gateway connectivity recovered." && IS_DOWN=0
  fi
done