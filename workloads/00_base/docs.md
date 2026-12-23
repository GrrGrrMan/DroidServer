# Base Packages (`00_base`)

Basic CLI tools and process utilities installed from Debian apt via `packages.apt`. Apt cache is cleared right after installing to keep flash writes down.

## Included Packages

| Package | Command | What It's For |
| :--- | :--- | :--- |
| **htop** | `htop` | Live process and per-core CPU view (A73 vs A53) |
| **tmux** | `tmux` | Keeps shell sessions alive if SSH drops |
| **curl** | `curl` | Quick HTTP checks and downloads |
| **jq** | `jq` | Reading/filtering JSON in shell scripts |
| **ncdu** | `ncdu` | Finding what's eating disk space |
| **iputils-ping** | `ping` | ICMP ping (also used by `01_net_watchdog`) |
| **procps** | `ps`, `free`, `uptime`, `sysctl` | Standard process and memory tools |
| **runit** | `runsvdir`, `sv`, `svlogd` | Lightweight C process supervisor with capped RAM logs |

## Adding a Package

1. Add the Debian package name to `workloads/00_base/packages.apt`.
2. Run `Phone: Deploy Workloads` from VS Code (`Ctrl+Shift+B`).