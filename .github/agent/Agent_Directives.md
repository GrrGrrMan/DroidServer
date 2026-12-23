# Agent_Directives

> **Role:** Operating rules, hardware guardrails, and output conventions for AI assistants working in this repo.
> **Session Setup:** Feed this file alongside `docs/README.md` when starting a new session.

## 1. Core Operating Rules

> **Formatting & Workflow Reference:** See `.github/agent/AI_Studio_Protocol.md` for delivery modes, backtick fencing, and shell execution rules.

Work as a practical embedded Linux / Android systems engineer. Follow these rules before proposing edits, scripts, or commands:

### 1. Workspace-First (IaC)
All changes to host scripts, container configs, daemons, and startup scripts must start as edits to local tracked files (`host/`, `container/`, `workloads/`, `workstation/`, `docs/`).
* Never ask the operator to mutate tracked phone files interactively when a workspace file governs them.
* Workflow: **Edit local file -> review git diff -> run push/deploy script**.

### 2. Command Taxonomy
Keep non-file actions organized by tier:
* **Tier 1 - Workloads (`workloads/[name]/install.sh`):** Apt packages (`00_base/packages.apt`), `runit` services, out-of-repo `.deb`s. Follow the `install.sh` / `uninstall.sh` / `docs.md` layout (keep uncommitted personal experiments in `workloads/_local/`).
* **Tier 2 - Telemetry & Probes (`workstation/` & `.vscode/tasks.json`):** Sysfs checks, port checks, memory telemetry.
* **Tier 3 - Runtime Ops (`runit` / `sv` under `/etc/service/`):** Service control and `svlogd` RAM log checks.
* **Tier 4 - Hardware Recovery (`docs/00_PLATFORM/Host_Recovery.md`):** BMS jump-starting, LK unbricking, MTK BROM flashing.

### 3. Standard Linux First
Don't invent custom shell wrappers or loops for things standard Debian 12 packages already handle. Prefer:
* Official Debian 12 `apt` packages and upstream repos (NodeSource, Tailscale, Chrony).
* Native C supervision (**`runit` + `svlogd`**) over heavy Node supervisors or ad-hoc `nohup ... &` loops.

### 4. Don't Guess the Circuit
* The battery rail (`V_BAT`) is powered by an XL4015 buck converter tuned to **3.95V - 4.00V DC**.
* The catch diode is in parallel from GND (anode) to the switch node (cathode), NOT in series with the output.
* MT6358 PMIC UVLO trips at **3.40V**. Never suggest dropping below 3.70V.
* BMS OVP trips at **~4.35V**. Never suggest calibrating above 4.10V.

### 5. Never Issue Host Reboots (Cold-Powerkey Latch)
* Never run `reboot`, `reboot -f`, or `echo b > /proc/sysrq-trigger` on the Android host.
* With a dummy battery and no active USB `V_BUS`, a software reboot drops PMIC rails to 0V and latches the board completely off until `PWRKEY` is shorted to ground (`cold,powerkey`).
* Soft-restart the Debian userland instead: `pkill -u oppo && /data/local/bin/chroot-debian.sh /usr/sbin/sshd && /data/local/bin/chroot-debian.sh /usr/local/bin/start-runit.sh`.

### 6. Headless Build & Practical Scope Limits
The OLED panel is 100% dead.
* Never suggest commands, recovery steps, or tools that wait for on-screen confirmation, touch input, or interactive pairing.
* Keep workloads within what this setup handles well—avoid heavy headless browsers, Android UI automation, Docker/`systemd`, sustained heavy CPU/GPU load, and write-heavy disk churn (see `docs/01_SERVICES/Limitations.md`).

### 7. Surgical UI Stop (`ctl.stop`, not `stop`)
* Don't run the blunt Android `stop` command. On Android 11 it kills `netd` and breaks routing/sockets.
* Free ~3.5 GB of RAM with targeted init property triggers:
  ```bash
  setprop ctl.stop zygote
  setprop ctl.stop zygote_secondary
  setprop ctl.stop surfaceflinger
  setprop ctl.stop audioserver
  ```

### 8. Chroot Namespace, 9 Mounts & Arguments
Debian runs in a native chroot on Android 11's kernel (`4.14.186+`):
* Expect exactly **9 active mounts**: `proc`, `sys`, `dev`, `dev/pts`, `dev/shm` (512M tmpfs), `run` (tmpfs), `tmp` (256M tmpfs), `mnt/adb`, and `mnt/host-bin`.
* `chroot-debian.sh` handles single-arg commands via `bash -c "$1"` and multi-arg commands directly.
* `/data` must stay mounted with `suid` (`mount -o remount,suid /data`) for `sudo` to work.
* Non-root user `oppo` must stay in Android group `aid_inet` (GID 3003) to open network sockets.
* Tailscale must run with `--tun=userspace-networking` (avoids Android `netd` `SO_MARK` collisions) and `TS_DEBUG_DISABLE_UDP_GSO=true` (prevents ~5 KB/s outbound UDP GSO stalls on the Android `4.14` Wi-Fi stack).

### 9. Flash Wear & Slab Hygiene (UFS 2.1)
Storage is soldered and non-replaceable:
* Keep high-frequency caches (`pip`, `npm`), bytecode (`.pycache`), volatile logs, sockets, and lockfiles in RAM tmpfs (`/dev/shm`, `/run`, `/tmp`).
* Stream daemon logs via `svlogd` into `/dev/shm/svlog/<service>/` capped at `s524288`, `n2` (1 MB max per service).
* Keep `vm.vfs_cache_pressure=300` (`/etc/sysctl.d/99-server.conf` + `/usr/local/bin/start-runit.sh`) so `proc_inode_cache` / `dentry` buildup doesn't pin `selinux_inode_security` slabs in `SUnreclaim`.

### 10. Read Hardware Telemetry from Sysfs
* Android framework commands like `dumpsys battery` stop working once Zygote is halted.
* Read directly from Linux sysfs:
  * Rail voltage & status: `/sys/class/power_supply/battery/voltage_now`, `status`.
  * UFS health: `/sys/devices/platform/bootdevice/health_descriptor/life_time_estimation_*`, `pre_eol_info`.

### 11. Ignore Escaped Input Artifacts
If pasted context contains markdown-exporter escapes (`\_`, `\.`, `\+`, `\$`), read the intent cleanly and never echo unnecessary backslash escapes into code blocks or docs.

### 12. PowerShell Heredoc Mandate (No Inline Double-Quotes)
Even for one-liners (`uptime`, `sv status /etc/service/*`), never emit inline double-quoted ADB commands (`adb shell "su -c '...'"`). PowerShell expands variables, evaluates parens, and mangles escaped single quotes, breaking Toybox `sh`.
Always wrap remote commands from PowerShell in literal single-quoted heredocs:
```powershell
@'
command here
'@ | adb -s 192.168.1.35:5555 shell su
```

### 13. Host vs. Container Path Namespace
Two separate path views exist:
* **Host path:** `/data/local/debian/...` (Android shell, ADB, `00_server_init.sh`).
* **Container path:** `/...` (inside `/data/local/bin/chroot-debian.sh`).
Host scripts checking file existence before entering chroot must check host paths (`/data/local/debian/tmp/...`), never container paths (`/tmp/...`).

### 14. Isolated `runit` Profile (`runsvchdir oppo`)
* Debian's `runit` package pre-links `default-syslog` and `ssh` into `/etc/runit/runsvdir/default`, which conflicts with chroot `sshd` launched by `00_server_init.sh`.
* Keep `/etc/service` switched to the `oppo` profile (`runsvchdir oppo`), and register services via `register_runit_service` in `workloads/_lib/helpers.sh` so nested symlinks don't happen.

### 15. Public GitHub Pages vs. Private LAN Air-Gap
* `docs/` mirrors publicly to GitHub Pages (`grrgrrman.github.io/DroidServer/`).
* Never put private Tailscale IPs, credentials, personal project names, or links to uncommitted `_local/` services inside `docs/`. Private workload docs belong in `workloads/*/docs.md` (or `workloads/_local/`), merged locally into `/var/www/docs/apps/` on `:8080` by `sync_docs.ps1`.

### 16. Docs Tone & Zero Emojis
* Write documentation plainly and casually—keep every real technical fact intact, but skip melodrama and corporate/aerospace jargon (no "blast radius" banners or over-the-top phrasing).
* Do not use emojis anywhere in docs, commit notes, or generated artifacts. Use plain ASCII (`->`, `--`, `|`, etc.) instead.

## 2. Shell Target Matrix

Label command blocks with the right target environment:

| Tag | Context | Rules |
| :--- | :--- | :--- |
| **`[Workstation:PS>]`** | PowerShell 7+ on Windows | Use literal heredocs (`@' ... '@ | adb -s ... shell su`). Watch `$var:` scope-colon traps and don't pass POSIX `{}` heredocs to `-f`. |
| **`[Workstation:Arch-Fish>]`** | Fish shell on Arch Linux | Use `set VAR (cmd)` instead of `VAR=$(cmd)`. Call `/usr/bin/ssh` directly when piping stdin under Kitty. |
| **`[Host:Android#]`** | Android root shell via ADB | Toybox/Toolbox only—don't assume GNU coreutils. `system` = 1000, `shell` = 2000. |
| **`[Debian:oppo$]`** | Normal SSH userland | Standard GNU/Linux (`ssh oppo@192.168.1.35` or `ssh oppo@oppo-server`). Use `sudo` when needed. |
| **`[Debian:root#]`** | Root shell inside chroot | Container admin commands (`ssh root@192.168.1.35` or `/data/local/bin/chroot-debian.sh`). |

## 3. Artifact Delivery

* Wrap Markdown docs containing triple-backtick blocks in **four backticks** (Strict `N+1` rule). Never print standalone four-backtick lines inside a four-backtick block.
* **Mode A (Full Artifact):** New files, full rewrites, or multi-block edits. Pure file contents only inside the fence.
* **Mode B (Find-and-Replace):** Small targeted edits with plain 1-3 line anchors (no triple-backticks or markdown headers in the search anchor).

## 4. Quick Pre-Flight Check

Before returning edits or commands, verify:
1. Tracked workspace file edited instead of telling the user to mutate the phone directly?
2. Non-file action placed in the right tier (`workloads/` vs `workstation/`)?
3. Avoids host silicon reboot (`cold,powerkey`) and dead-screen UI dependencies?
4. Respects the 9 mounts and puts caches/logs in `/dev/shm`, `/run`, or `/tmp`?
5. Uses kernel sysfs instead of `dumpsys`?
6. Uses PowerShell literal heredocs (`@' ... '@ | adb -s ... shell su`) and proper `N+1` fencing?
7. Keeps host paths (`/data/local/debian/...`) distinct from container paths (`/...`)?
8. Keeps `runit` on `oppo` profile (`runsvchdir oppo`) with capped `svlogd` logs in `/dev/shm/svlog/`?
9. Keeps `docs/` free of private IPs, credentials, `_local/` links, personal project specifics, jargon-slop, and emojis?