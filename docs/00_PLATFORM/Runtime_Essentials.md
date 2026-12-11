# Runtime_Essentials (Sub-Tab: 00_PLATFORM)

> **Scope:** Shared language runtime engines (Node.js 24 LTS, Python 3.11), PEP 668 packaging standards, `runit` (`runsvdir` + `svlogd`) userland process supervision, and soldered UFS 2.1 flash cache mitigation.  
> **Blast Radius:** **LOW TO MEDIUM**. Misconfiguration breaks language tooling, corrupts virtualenvs, or causes flash write thrashing, but leaves host Android and container filesystems intact.

---

## 1. RUNTIME ARCHITECTURE & ENGINE MATRIX

Because systemd is absent as PID 1 inside the Android chroot namespace, standard Linux runtime daemons are managed via `runit` (`runsvdir`). All compilers, interpreters, and package caches adhere to the RAM-first flash wear mitigation rule:

| Runtime / Tool | Binary Path | Source / Version | Flash Protection Rule |
| :--- | :--- | :--- | :--- |
| **runit Supervisor** | `/usr/bin/runsvdir`, `sv`, `svlogd` | Debian 12 Upstream (`2.1.2`) | Native C supervision (~7.6 MB total); `svlogd` caps logs at 512 KB × 2 in `/dev/shm/svlog/` |
| **Node.js** | `/usr/bin/node` | NodeSource APT (`v24.x` LTS) | `npm` cache pinned to `/dev/shm/.npm` |
| **npm** | `/usr/bin/npm` | Bundled with Node 24 (`v11.x+`) | Global writes prohibited without root |
| **Python 3** | `/usr/bin/python3` | Debian 12 Upstream (`v3.11.2`) | `PYTHONPYCACHEPREFIX` in `/dev/shm/.pycache` |
| **pip** | `/usr/bin/pip3` | Debian 12 Upstream (PEP 668) | `PIP_CACHE_DIR` pinned to `/dev/shm/.cache/pip` |
| **Database / CLI** | `/usr/bin/sqlite3`, `/usr/bin/jq` | Debian 12 Upstream | Persistent DBs stored on flash in `/var/lib/` |
| **System Info / CLI**| `/usr/bin/fastfetch` | Upstream ARM64 Deb (`workloads/04_fastfetch`) | Download staged in RAM `/tmp` tmpfs |
| **Base CLI Suite** | `/usr/bin/htop`, `tmux`, `ncdu`, `ping` | Debian 12 Upstream (`workloads/00_base`) | Declared in `packages.apt`; apt cache cleaned |

---

## 2. NODE.JS 24 LTS CANONICAL STACK (NODESOURCE)

The official NodeSource repository provides upstream pre-compiled ARM64 binaries linked against Debian 12's `glibc 2.36`, eliminating CPU-intensive source compilation.

### A. Repository Pinning & Installation

**`[Debian:oppo$]`**
```bash
# 1. Install repository keyring utilities
sudo apt update && sudo apt install -y ca-certificates curl gnupg

# 2. Import NodeSource GPG signing key
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg

# 3. Pin NodeSource repository to Node 24.x LTS
echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list

# 4. Install Node.js runtime and npm
sudo apt update && sudo apt install -y nodejs
```

### B. UFS Flash Protection (Userland `.npmrc`)

Configured at the user level to ensure cache files written to RAM tmpfs maintain unprivileged ownership:

**`[Debian:oppo$]`**
```bash
npm config set cache /dev/shm/.npm
rm -rf ~/.npm
npm config get cache
# Expect: /dev/shm/.npm
```

---

## 3. PYTHON 3.11 CANONICAL STACK (PEP 668 & VIRTUALENVS)

Debian 12 strictly enforces **PEP 668 (`EXTERNALLY-MANAGED`)** to protect system-level APT packages. All application-level Python packages must be installed inside dedicated virtual environments.

### A. Core Runtime Installation

**`[Debian:oppo$]`**
```bash
sudo apt update && sudo apt install -y python3-minimal python3-venv python3-pip
```

### B. Ephemeral RAM Redirection (`~/.bashrc`)

Route bytecode serialization (`.pyc`) and pip download tarballs to RAM tmpfs:

**`[Debian:oppo$]`**
```bash
cat << 'EOF' >> ~/.bashrc

# Ephemeral RAM redirection (UFS Flash Protection)
export PIP_CACHE_DIR="/dev/shm/.cache/pip"
export PYTHONPYCACHEPREFIX="/dev/shm/.pycache"
EOF

source ~/.bashrc
```

### C. Service Virtualenv Standard

To deploy any Python service under `01_SERVICES/`, isolate dependencies without mutating system packages:

**`[Debian:oppo$]`**
```bash
python3 -m venv /var/lib/[service_name]/venv
source /var/lib/[service_name]/venv/bin/activate
pip install -r requirements.txt
```

---

## 4. PROCESS SUPERVISION VIA RUNIT (SYSTEMD ALTERNATIVE)

Because the chroot environment lacks an active `systemd` init daemon, **`runit` (`runsvdir` + `svlogd`)** supervises all background daemons using pure C binaries (~7.6 MB total RSS across 9 supervisor/logger processes—replacing ~170 MB of Node.js runtime overhead and eliminating `/proc` polling slab churn).

### A. Isolated `runsvdir` Profile (`oppo`)

Debian's `runit` package ships default `/etc/service` symlinks (`ssh`, `default-syslog`) that collide with chroot `sshd`. Workloads run under an isolated `runsvchdir oppo` profile (`/etc/runit/runsvdir/oppo/`), managed cleanly via `register_runit_service` in `workloads/_lib/helpers.sh`.

### B. Service Lifecycle & Privilege Dropping

* **Root vs. Unprivileged Services:** `runsvdir` executes as `root`, while user-level daemons (like `docs`) drop privileges cleanly via `chpst -u oppo`.
* **Bounded RAM Logging:** Every service pairs with an embedded `log/run` running `svlogd` into `/dev/shm/svlog/<service>/` (`s524288`, `n2` = 1 MB ceiling per service).

**`[Debian:oppo$]`**
```bash
# Check status and PIDs of all supervised services
sudo sv status /etc/service/*

# Restart, stop, or start a service
sudo sv restart /etc/service/[service_name]
sudo sv down /etc/service/[service_name]
sudo sv up /etc/service/[service_name]

# Tail live bounded RAM logs
tail -n 50 -f /dev/shm/svlog/[service_name]/current
```

### C. Auto-Start Integration on Boot & Kernel Slab Tuning

On cold boot, `/data/adb/service.d/00_server_init.sh` invokes `/usr/local/bin/start-runit.sh`, which sets `vm.vfs_cache_pressure=300` (preventing `proc_inode_cache` / `selinux_inode_security` slab bloat) and idempotently launches `runsvdir`:

**`[Host:Android#]`**
```bash
/data/local/bin/chroot-debian.sh "/usr/local/bin/start-runit.sh"
```

---

## 5. SYSTEM INFORMATION & HARDWARE TELEMETRY (FASTFETCH)

For fast terminal system diagnostics without `systemd` or desktop dependencies, upstream `fastfetch` is used.

### Installation Standard (Flash Wear Protection)
Because Debian 12 Bookworm does not include `fastfetch` in its core repository, the upstream ARM64 release is staged strictly in RAM `tmpfs` (`/tmp`) before installation to prevent UFS flash wear:

```bash
curl -sL https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-aarch64.deb -o /tmp/fastfetch.deb
sudo apt install -y /tmp/fastfetch.deb
rm -f /tmp/fastfetch.deb
```

---

## 6. TRIAGE & FAILURE MODES

| Symptom | Probable Root Cause | Resolution Protocol |
| :--- | :--- | :--- |
| **`npm error code EACCES / mkdir '/usr/etc'`** | Executing `npm config set ... --global` as unprivileged user `oppo`. | Omit the `--global` flag so settings write to `/home/oppo/.npmrc`. |
| **`error: externally-managed-environment`** | Attempting to run `pip install` globally without an active virtual environment. | Create and activate a venv via `python3 -m venv /path/to/venv && source /path/to/venv/bin/activate`. **Do NOT** use `--break-system-packages`. |
| **Python or Node socket throws `[Errno 13] Permission denied` or `EACCES`** | User lacks Android kernel clearance group `aid_inet` (GID 3003). | Run `sudo usermod -aG aid_inet oppo`, log out of SSH, and reconnect. |
| **`sv: fatal: unable to control ... supervise/ok: file does not exist`** | `runsvdir` is not running or service symlink is missing from `/etc/service/`. | Run `sudo /usr/local/bin/start-runit.sh`, wait 5s for `runsvdir` scan, and recheck `sudo sv status /etc/service/*`. |