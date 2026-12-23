#!/bin/bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/../_lib/helpers.sh"

log_info "=== Installing 06_tailscale ==="

if ! command -v tailscaled >/dev/null 2>&1; then
  log_info "Installing tailscale via APT..."
  apt-get update
  apt-get install -y --no-install-recommends tailscale
  apt-get clean
  rm -rf /var/lib/apt/lists/*
fi

mkdir -p /var/lib/tailscale /run/tailscale
chmod 0755 /run/tailscale

register_runit_service "tailscaled" "root" "/usr/bin/env TS_DEBUG_DISABLE_UDP_GSO=true /usr/sbin/tailscaled --tun=userspace-networking --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock"