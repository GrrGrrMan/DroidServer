# _TEMPLATE (Sub-Tab: 01_SERVICES)

> **Scope:** [One-line executive summary of application purpose and function].  
> **Port / Endpoint:** Protocol, port number, or local UNIX socket (e.g., `TCP :1883`, `TCP :20128`).  
> **Health Check:** `curl -sI http://127.0.0.1:[PORT] | head -n 1` *(or protocol-specific ping command)*

---

## 1. LIFECYCLE (OPERATIONS)

All lifecycle operations are executed inside the Debian container userland. Persistent services are supervised via `runit` (`/etc/service/[service_name]`) using `register_runit_service` in `workloads/_lib/helpers.sh` (dropping privileges via `chpst -u oppo` when root isn't required).

### Start Daemon

**`[Debian:oppo$]`**
```bash
sudo sv up /etc/service/[service_name]
```

### Stop Daemon

**`[Debian:oppo$]`**
```bash
sudo sv down /etc/service/[service_name]
```

### Restart Daemon

**`[Debian:oppo$]`**
```bash
sudo sv restart /etc/service/[service_name]
```

### View Live Logs (RAM Buffer)

**`[Debian:oppo$]`**
```bash
tail -n 50 -f /dev/shm/svlog/[service_name]/current
```

---

## 2. CONFIGURATION & PATHS

| Component | Absolute Path (Inside Chroot) | Description |
| :--- | :--- | :--- |
| **Binary Executable** | `/usr/bin/[service_name]` or `/usr/local/bin/[service_name]` | Primary binary or Node/Python entry script |
| **Configuration File** | `/etc/[service_name]/[service_name].conf` | Main application configuration file |
| **Persistent Data Dir** | `/var/lib/[service_name]/` | Database, keys, and state stored safely on UFS flash |
| **Volatile Logs** | `/dev/shm/svlog/[service_name]/current` | In-memory runtime output capped at 512 KB × 2 via `svlogd` |
| **Runit Service Dir** | `/etc/sv/[service_name]/` | Service & logger scripts symlinked into `/etc/service/` |

---

## 3. TRIAGE & FAILURE MODES

| Symptom | Probable Root Cause | Resolution Protocol |
| :--- | :--- | :--- |
| **Endpoint connection refused or socket hang** | Process crashed on startup, exceeded memory quota, or encountered port collision. | 1. Check free memory: `free -m`<br>2. Inspect logs: `tail -n 50 /dev/shm/svlog/[service_name]/current`<br>3. Verify port availability: `ss -tulpn \| grep :[PORT]`<br>4. Restart service. |
| **Process consumes >90% CPU on Cortex-A73 cores** | Unhandled loop, thread deadlock, or upstream network socket timeout. | 1. Identify runaway PID: `ps -eo pid,user,comm,%cpu --sort=-%cpu \| head -n 5`<br>2. Stop service: `sudo sv down /etc/service/[service_name]`<br>3. Verify network upstream reachability before restarting. |
| **Socket throws `[Errno 13] Permission denied`** | Service user lacks Android kernel network group clearance. | Add service user to Android socket group: `sudo usermod -aG aid_inet [user]`, then restart daemon. |

---

## 4. PURGE & CLEANUP

To completely remove the service and release all system resources (prefer `deploy_workload.ps1 -Module <name> -Action uninstall`):

**`[Debian:oppo$]`**
```bash
# 1. Stop and unregister runit service
sudo sv down /etc/service/[service_name] 2>/dev/null || true
sudo rm -rf /etc/service/[service_name] /etc/sv/[service_name] /dev/shm/svlog/[service_name]

# 2. Purge Debian package (if installed via APT)
sudo apt-get purge -y [package_name] && sudo apt-get autoremove -y

# 3. Clean filesystems (configuration and persistent data)
sudo rm -rf /etc/[service_name]
sudo rm -rf /var/lib/[service_name]
```