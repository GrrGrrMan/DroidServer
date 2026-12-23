# Runtimes & runit

There's no `systemd` inside an Android chroot, so background services run under `runit` (`runsvdir` + `svlogd`). Everything else is standard Debian 12 packages with caches pointed at RAM tmpfs.

---

## What's Installed

| Tool | Path | Source / Version | Flash / RAM Note |
| :--- | :--- | :--- | :--- |
| **runit** | `/usr/bin/runsvdir`, `sv`, `svlogd` | Debian 12 (`2.1.2`) | Pure C supervisor (~7.6 MB total); logs capped at 512 KB x 2 in `/dev/shm/svlog/` |
| **Node.js** | `/usr/bin/node` | NodeSource (`v24.x` LTS) | `npm` cache in `/dev/shm/.npm` |
| **npm** | `/usr/bin/npm` | Bundled (`v11.x+`) | Configured per-user (`~/.npmrc`) |
| **Python 3** | `/usr/bin/python3` | Debian 12 (`v3.11.2`) | Bytecode in `/dev/shm/.pycache` |
| **pip** | `/usr/bin/pip3` | Debian 12 (PEP 668) | Cache in `/dev/shm/.cache/pip` |
| **CLI tools** | `sqlite3`, `jq`, `htop`, `tmux`, `ncdu`, `ping` | Debian 12 (`workloads/00_base`) | Listed in `packages.apt`; apt cache cleaned after install |
| **fastfetch** | `/usr/bin/fastfetch` | Upstream ARM64 `.deb` (`workloads/04_fastfetch`) | Downloaded via `/tmp` tmpfs |

---

## Node.js 24 LTS (NodeSource)

NodeSource ships pre-built ARM64 binaries compatible with Debian 12's `glibc 2.36`, so there's no compiling on the phone.

### Install

**`[Debian:oppo$]`**
```bash
sudo apt update && sudo apt install -y ca-certificates curl gnupg

sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg

echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list

sudo apt update && sudo apt install -y nodejs
```

### Point npm Cache to RAM

Set it per-user (without `--global`) so files in `/dev/shm/.npm` stay owned by `oppo`:

**`[Debian:oppo$]`**
```bash
npm config set cache /dev/shm/.npm
rm -rf ~/.npm
npm config get cache
# Expect: /dev/shm/.npm
```

---

## Python 3.11 (PEP 668 / Virtualenvs)

Debian 12 blocks global `pip install` by default to keep apt packages clean. Use virtualenvs for apps instead of `--break-system-packages`.

### Install

**`[Debian:oppo$]`**
```bash
sudo apt update && sudo apt install -y python3-minimal python3-venv python3-pip
```

### Point pip & Bytecode Caches to RAM

Add to `~/.bashrc` (already included in `container/home/oppo/.bashrc`):

**`[Debian:oppo$]`**
```bash
cat << 'EOF' >> ~/.bashrc

# Route caches and bytecode to RAM (tmpfs)
export PIP_CACHE_DIR="/dev/shm/.cache/pip"
export PYTHONPYCACHEPREFIX="/dev/shm/.pycache"
EOF

source ~/.bashrc
```

### App Virtualenv Pattern

**`[Debian:oppo$]`**
```bash
python3 -m venv /var/lib/[service_name]/venv
source /var/lib/[service_name]/venv/bin/activate
pip install -r requirements.txt
```

---

## Process Supervision with `runit`

Because `systemd` isn't PID 1 here, services are managed with `runit`. It's tiny (~7.6 MB total RSS across the supervisor and loggers—much lighter than PM2/Node—and avoids constant `/proc` polling).

### Isolated Profile (`runsvchdir oppo`)

Debian's `runit` package pre-links `default-syslog` and `ssh` into `/etc/runit/runsvdir/default`, which conflicts with the `sshd` started by `00_server_init.sh`. This setup switches `/etc/service` to a separate profile at `/etc/runit/runsvdir/oppo/` (handled automatically by `register_runit_service` in `workloads/_lib/helpers.sh`).

### Privileges & Logs

* `runsvdir` runs as `root`. Services that don't need root (like `docs`) drop to `oppo` using `chpst -u oppo`.
* Each service includes a `log/run` script sending output through `svlogd` into `/dev/shm/svlog/<service>/`, capped at `s524288` x `n2` (1 MB max per service).

**`[Debian:oppo$]`**
```bash
# Check status of all services
sudo sv status /etc/service/*

# Start / stop / restart
sudo sv up /etc/service/[service_name]
sudo sv down /etc/service/[service_name]
sudo sv restart /etc/service/[service_name]

# Follow RAM logs
tail -n 50 -f /dev/shm/svlog/[service_name]/current
```

### Starting on Boot

`00_server_init.sh` calls `/usr/local/bin/start-runit.sh`, which applies `sysctl` tuning (`vm.vfs_cache_pressure=300`, `vm.swappiness=10`) and launches `runsvdir` if it isn't already running:

**`[Host:Android#]`**
```bash
/data/local/bin/chroot-debian.sh "/usr/local/bin/start-runit.sh"
```

---

## Fastfetch

Not in Debian 12's apt repos, so stage the ARM64 `.deb` in RAM (`/tmp`) and clean it up after installing:

```bash
curl -sL https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-aarch64.deb -o /tmp/fastfetch.deb
sudo apt install -y /tmp/fastfetch.deb
rm -f /tmp/fastfetch.deb
```

---

## Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **`npm error code EACCES / mkdir '/usr/etc'`** | Running `npm config set ... --global` as `oppo`. | Drop `--global` so it writes to `/home/oppo/.npmrc`. |
| **`error: externally-managed-environment`** | Running `pip install` outside a venv. | Make a venv with `python3 -m venv /path/to/venv` and activate it. Skip `--break-system-packages`. |
| **Python or Node gets `Permission denied` / `EACCES` on sockets** | User isn't in Android's `aid_inet` group (GID 3003). | Run `sudo usermod -aG aid_inet oppo`, log out, and SSH back in. |
| **`sv: fatal: ... supervise/ok: file does not exist`** | `runsvdir` isn't running or the service isn't linked into `/etc/service/`. | Run `sudo /usr/local/bin/start-runit.sh`, wait a few seconds, and check `sudo sv status /etc/service/*`. |