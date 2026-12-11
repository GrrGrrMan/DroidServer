#!/bin/bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/../_lib/helpers.sh"

log_info "=== Installing 05_docs_portal ==="

SERVER_USER=$(get_server_user)
mkdir -p /var/www/docs
chown -R "${SERVER_USER}:${SERVER_USER}" /var/www/docs

register_runit_service "docs" "$SERVER_USER" "/usr/bin/python3 -m http.server 8080 --directory /var/www/docs" "/home/${SERVER_USER}" "-tt"