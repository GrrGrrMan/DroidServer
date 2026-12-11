#!/bin/bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/../_lib/helpers.sh"

log_info "=== Uninstalling 06_tailscale ==="
unregister_runit_service "tailscaled"
uninstall_pkg "tailscale"
rm -rf /var/lib/tailscale /run/tailscale
log_success "tailscale removed."