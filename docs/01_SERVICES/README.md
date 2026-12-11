# 01_SERVICES (Dynamic Workload Dashboard)

> **Role:** Parent management dashboard for userland servers, developer tooling, IoT brokers, and resilience daemons running inside the Debian 12 ARM64 container.  
> **Blast Radius:** **LOW (ISOLATED)**. Failures here impact only specific userland applications. The underlying Linux kernel, Android host OS, network layer, and physical power delivery remain 100% stable.

---

## 1. DYNAMIC WORKLOAD DISCOVERY

Never hardcode service names into master monitoring scripts. Run these commands from your management workstation (over wireless ADB) or inside an elevated Android shell to inspect container state dynamically:

### A. Discover All Listening Ports and PIDs

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "ss -tulpn | grep LISTEN"
'@ | adb -s 192.168.1.35:5555 shell su
```

### B. Discover Top Memory & CPU Consuming Container Services

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "ps -eo pid,user,rss,%mem,%cpu,comm --sort=-rss | head -n 15"
'@ | adb -s 192.168.1.35:5555 shell su
```

### C. Check `runit` Supervised Workloads

**`[Workstation:PS>]`**
```powershell
@'
/data/local/bin/chroot-debian.sh "sv status /etc/service/*"
'@ | adb -s 192.168.1.35:5555 shell su
```

---

## 2. WORKLOAD HYGIENE RULES

### The Systemd Absence Constraint

Because the Debian userland runs inside an Android-managed Linux mount namespace without systemd as PID 1, all `systemctl` commands will fail. All background daemons and scripts must be supervised via:

* **`runit` (`runsvdir` + `svlogd`):** Default lightweight C process supervisor for all persistent services (`/etc/sv/` linked into `/etc/runit/runsvdir/oppo/`).  
* **Traditional POSIX `/etc/init.d/` Scripts:** Fallback for legacy packages when foreground supervision isn't appropriate.  
* **Standalone Foreground Wrappers:** Launched within persistent terminal multiplexers (`tmux` / `screen`) with direct PID capture.

### Network Namespace Parity

The Debian chroot shares the network stack, loopback interface, and local IP (`192.168.1.35`) directly with the Android host:

* **Port Collision Rule:** **NEVER** bind a container service to port `5555` (permanently reserved for host ADB).  
* **Privileged Ports:** Container services running under root (UID 0) can bind directly to standard low ports (e.g., `:22`, `:80`, `:123`, `:1883`, `:20128`).

### Flash Wear Minimization (UFS 2.1 Longevity)

The device uses soldered, non-replaceable UFS 2.1 NAND flash:

* All high-frequency runtime logs stream via `svlogd` directly to volatile RAM in `/dev/shm/svlog/<service_name>/` (tmpfs).  
* Every `svlogd` logger is bounded via `config` (`s524288`, `n2`: 512 KB per file, 2 retained = **1 MB ceiling** per service) to prevent `/dev/shm` tmpfs memory exhaustion.

### The Headless Automation & Scraper Boundary

* **STRICT PROHIBITION:** Never deploy full headless browser runtimes (`chromium`, `puppeteer`, `playwright`) or Android GUI automation (`uiautomator`) inside this machine.  
* **Reasoning:** Android kernel namespace restrictions (`CLONE_NEWUSER`) break Chromium sandbox models, heavy browser processes trigger thermal throttling on Cortex-A73 cores, and running GUI tools requires resurrecting Android’s Zygote (wasting ~3.5 GB of RAM).  
* **Ingestion Architectural Standard:** Workloads requiring web extraction (such as the AliExpress evaluation engine) must use client-side browser DOM extraction (Bookmarklets / Tampermonkey scripts on your workstation) that send structured JSON payloads to local container API endpoints.

---

## 3. ACTIVE PORT & SERVICE REGISTRY

| Service / Daemon | Port / Endpoint | Protocol / User | Lifecycle Supervisor |
| :--- | :--- | :--- | :--- |
| **Host ADB Daemon** | TCP `:5555` | Android Host (`adbd`) | Android init (`00_server_init.sh`) |
| **Debian OpenSSH** | TCP `:22` | Debian Root / `oppo` | `chroot-debian.sh` (`/usr/sbin/sshd`) |
| **Tailscale Daemon** | WireGuard / Mesh (`100.x.y.z`) | Debian Root | `runit` (`tailscaled`) |
| **Chrony NTP** | UDP `:123` (Client) | Debian Root | `runit` (`chrony`) |
| **Network Watchdog** | Layer 3 Keepalive | Debian Root | `runit` (`net-watchdog`) |
| **Documentation Portal** | TCP `:8080` | Debian (`oppo` via `chpst`) | `runit` (`docs`) |

---

## 4. THE MODULAR WORKLOAD ARCHITECTURE

To protect system integrity and eliminate documentation drift, application workloads are decoupled from the public platform documentation:

1. **Autonomous Workload Units (`workloads/<name>/`):**  
   Every userland service, background daemon, or tooling suite is deployed as a modular package containing:
   * `install.sh`: Idempotent installation script using flash-safe `runit` and APT helpers from `workloads/_lib/helpers.sh`.
   * `uninstall.sh`: Clean, reversible teardown script purging packages, `runit` symlinks/loggers, and state.
   * `docs.md`: Dedicated service runbook, port bindings, and health checks.
2. **Unified Documentation Overlay (`:8080`):**  
   All `docs.md` files from `workloads/` (and private uncommitted modules in `workloads/_local/`) are dynamically compiled into the Documentation Portal at `/var/www/docs/apps/` via `sync_docs.ps1` and served alongside platform runbooks on port `8080`.
3. **Blueprint Standard:**  
   When drafting a new workload, use `workloads/_TEMPLATE/` as the implementation template and `docs/01_SERVICES/_TEMPLATE.md` as the operational contract reference.