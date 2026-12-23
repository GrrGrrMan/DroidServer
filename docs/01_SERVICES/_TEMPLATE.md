# Service Name

Short one-line description of what this service does.

* **Port / Socket:** `TCP :XXXX` (or local socket path)
* **Health check:** `curl -sI http://127.0.0.1:XXXX | head -n 1`
* **Supervisor:** `runit` (`/etc/service/[service_name]`, registered via `register_runit_service` in `workloads/_lib/helpers.sh`; drop privileges with `chpst -u oppo` when root isn't needed)

---

## Common Commands

**`[Debian:oppo$]`**
```bash
# Start / stop / restart
sudo sv up /etc/service/[service_name]
sudo sv down /etc/service/[service_name]
sudo sv restart /etc/service/[service_name]

# Follow logs (RAM buffer)
tail -n 50 -f /dev/shm/svlog/[service_name]/current
```

---

## Paths

| Item | Path (Inside Chroot) | Notes |
| :--- | :--- | :--- |
| **Binary / script** | `/usr/bin/[service_name]` or `/usr/local/bin/[service_name]` | Main executable |
| **Config** | `/etc/[service_name]/[service_name].conf` | Configuration file |
| **Data** | `/var/lib/[service_name]/` | Persistent state, DB, keys |
| **RAM Logs** | `/dev/shm/svlog/[service_name]/current` | Capped at 512 KB x 2 via `svlogd` |
| **Service dir** | `/etc/sv/[service_name]/` | Symlinked into `/etc/service/` |

---

## Common Problems

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| **Connection refused or hangs** | Crashed on start, out of RAM, or port already in use. | Check `free -m`, read `/dev/shm/svlog/[service_name]/current`, check `ss -tulpn \| grep :XXXX`, and restart. |
| **High CPU (>90%)** | Stuck loop or retry storm after an upstream timeout. | Find it with `ps -eo pid,user,comm,%cpu --sort=-%cpu \| head -n 5`, run `sudo sv down /etc/service/[service_name]`, and check upstream connectivity. |
| **`Permission denied` opening sockets** | User isn't in Android's `aid_inet` group. | Run `sudo usermod -aG aid_inet [user]` and restart the service. |

---

## Removal

Prefer `deploy_workload.ps1 -Module <name> -Action uninstall`, or manually:

**`[Debian:oppo$]`**
```bash
sudo sv down /etc/service/[service_name] 2>/dev/null || true
sudo rm -rf /etc/service/[service_name] /etc/sv/[service_name] /dev/shm/svlog/[service_name]

# If installed via apt:
sudo apt-get purge -y [package_name] && sudo apt-get autoremove -y

sudo rm -rf /etc/[service_name]
sudo rm -rf /var/lib/[service_name]
```