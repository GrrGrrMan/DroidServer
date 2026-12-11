#!/bin/bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/../_lib/helpers.sh"

log_info "=== Uninstalling 01_net_watchdog ==="
unregister_runit_service "net-watchdog"
rm -f /usr/local/bin/network-watchdog.sh
log_success "net-watchdog binary and runit service removed."