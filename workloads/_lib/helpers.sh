#!/bin/bash
# workloads/_lib/helpers.sh - Flash-Safe Common Provisioning Helpers (runit)

set -e

log_info()    { echo -e "\033[0;34m[INFO]\033[0m  $*"; }
log_success() { echo -e "\033[0;32m[OK]\033[0m    $*"; }
log_warn()    { echo -e "\033[0;33m[WARN]\033[0m  $*"; }
log_err()     { echo -e "\033[0;31m[ERR]\033[0m   $*"; }

get_server_user() {
  local user
  user=$(grep -h -r "NOPASSWD" /etc/sudoers.d/ 2>/dev/null | head -n 1 | awk '{print $1}')
  [ -z "$user" ] && user="oppo"
  echo "$user"
}

# 1. Flash-Safe APT Batch Installer
install_apt_manifest() {
  local manifest="$1"
  if [ ! -f "$manifest" ]; then
    log_err "Manifest file not found: $manifest"
    return 1
  fi

  local pkgs
  pkgs=$(grep -vE '^\s*(#|$)' "$manifest" | tr '\n' ' ')
  if [ -z "$pkgs" ]; then
    log_warn "No packages found in $manifest"
    return 0
  fi

  local missing=""
  for pkg in $pkgs; do
    if ! dpkg -s "$pkg" >/dev/null 2>&1; then
      missing="$missing $pkg"
    fi
  done

  if [ -n "$missing" ]; then
    log_info "Installing missing packages:$missing"
    apt-get update
    apt-get install -y --no-install-recommends $missing
    apt-get clean
    rm -rf /var/lib/apt/lists/*
    log_success "Packages successfully installed:$missing"
  else
    log_success "All packages in $(basename "$manifest") are already installed."
  fi
}

# 2. APT Batch Uninstaller (Reversible Teardown)
uninstall_apt_manifest() {
  local manifest="$1"
  if [ ! -f "$manifest" ]; then
    log_err "Manifest file not found: $manifest"
    return 1
  fi

  local pkgs
  pkgs=$(grep -vE '^\s*(#|$)' "$manifest" | tr '\n' ' ')
  local to_remove=""
  for pkg in $pkgs; do
    if dpkg -s "$pkg" >/dev/null 2>&1; then
      to_remove="$to_remove $pkg"
    fi
  done

  if [ -n "$to_remove" ]; then
    log_info "Purging packages:$to_remove"
    apt-get purge -y $to_remove
    apt-get autoremove -y
    apt-get clean
    log_success "Packages purged:$to_remove"
  else
    log_info "None of the packages in $(basename "$manifest") are installed."
  fi
}

# 3. Flash-Safe Remote .deb Installer (Pinned strictly to RAM tmpfs)
install_deb_url() {
  local bin_name="$1"
  local url="$2"
  local pkg_name="${3:-$bin_name}"

  if command -v "$bin_name" >/dev/null 2>&1 || dpkg -s "$pkg_name" >/dev/null 2>&1; then
    log_success "$bin_name is already installed."
    return 0
  fi

  log_info "Downloading $bin_name to RAM tmpfs (/tmp)..."
  local tmp_deb="/tmp/${bin_name}.deb"
  if ! curl -fsSL "$url" -o "$tmp_deb"; then
    log_err "Failed to download $bin_name from $url"
    rm -f "$tmp_deb"
    return 1
  fi

  log_info "Installing $bin_name via APT..."
  apt-get install -y "$tmp_deb"
  rm -f "$tmp_deb"
  apt-get clean
  log_success "$bin_name installed successfully."
}

# 4. Single Package Purge Helper
uninstall_pkg() {
  local pkg_name="$1"
  if dpkg -s "$pkg_name" >/dev/null 2>&1; then
    log_info "Purging package: $pkg_name"
    apt-get purge -y "$pkg_name"
    apt-get autoremove -y
    apt-get clean
    log_success "Package $pkg_name purged."
  else
    log_info "$pkg_name is not installed."
  fi
}

# 5. Ensure runit supervisor & isolated 'oppo' runsvdir profile are active
ensure_runit_active() {
  if ! command -v runsvdir >/dev/null 2>&1; then
    log_info "Installing runit..."
    apt-get update
    apt-get install -y --no-install-recommends runit
    apt-get clean
    rm -rf /var/lib/apt/lists/*
  fi

  mkdir -p /etc/runit/runsvdir/oppo
  if [ "$(readlink -f /etc/runit/runsvdir/current 2>/dev/null)" != "/etc/runit/runsvdir/oppo" ]; then
    runsvchdir oppo
  fi

  if ! pgrep -x runsvdir >/dev/null 2>&1; then
    setsid /usr/bin/runsvdir -P /etc/service >/dev/null 2>&1 < /dev/null &
    sleep 1
  fi
}

# 6. Runit Service Registration (Native C supervision + 512KBx2 svlogd RAM cap)
# Usage: register_runit_service <name> <user> <exec_cmd> [workdir] [svlogd_flags]
register_runit_service() {
  local name="$1"
  local run_user="$2"
  local exec_cmd="$3"
  local workdir="${4:-}"
  local log_flags="${5:-}"

  ensure_runit_active

  local sv_dir="/etc/sv/${name}"
  local was_linked=0
  [ -L "/etc/service/${name}" ] && was_linked=1

  log_info "Registering runit service: ${name} (user=${run_user})"
  mkdir -p "${sv_dir}/log"

  {
    echo "#!/bin/sh"
    [ -n "$workdir" ] && echo "cd '${workdir}' || exit 1"
    if [ "$run_user" != "root" ]; then
      echo "exec chpst -u '${run_user}' ${exec_cmd} 2>&1"
    else
      echo "exec ${exec_cmd} 2>&1"
    fi
  } > "${sv_dir}/run"

  {
    echo "#!/bin/sh"
    echo "mkdir -p '/dev/shm/svlog/${name}'"
    echo "printf 's524288\nn2\n' > '/dev/shm/svlog/${name}/config'"
    if [ "$run_user" != "root" ]; then
      echo "chown '${run_user}:${run_user}' '/dev/shm/svlog/${name}' '/dev/shm/svlog/${name}/config'"
      echo "exec chpst -u '${run_user}' svlogd ${log_flags} '/dev/shm/svlog/${name}'"
    else
      echo "exec svlogd ${log_flags} '/dev/shm/svlog/${name}'"
    fi
  } > "${sv_dir}/log/run"

  chmod 755 "${sv_dir}/run" "${sv_dir}/log/run"

  if [ "$was_linked" -eq 0 ]; then
    ln -s "${sv_dir}" "/etc/service/${name}"
    sleep 6
  else
    sv restart "/etc/service/${name}" >/dev/null 2>&1 || true
  fi

  sv status "/etc/service/${name}" || true
  log_success "runit service ${name} registered and running."
}

# 7. Runit Service Teardown Helper
unregister_runit_service() {
  local name="$1"
  log_info "Unregistering runit service: ${name}"
  if [ -L "/etc/service/${name}" ]; then
    sv down "/etc/service/${name}" 2>/dev/null || true
    rm -f "/etc/service/${name}"
  fi
  rm -rf "/etc/sv/${name}" "/dev/shm/svlog/${name}"
  log_success "runit service ${name} removed."
}