# What This Setup Isn't Built For

A repurposed phone running Debian inside an Android chroot is great for quiet, always-on background services, light APIs, dashboards, schedulers, and quick Linux jobs. It also has very real hardware and kernel limits. Knowing where the wall is saves a lot of debugging time.

---

## Things to Avoid

| Workload | Why It Goes Badly Here |
| :--- | :--- |
| **Headless browsers & heavy GUI automation** | Desktop browser engines expect Linux namespace/sandboxing features (`CLONE_NEWUSER`) that stock Android kernels often disable or restrict. Disabling the sandbox is a security mess, and multi-process browser tabs chew through RAM and heat up a passively cooled mobile SoC fast. |
| **Android UI automation** | Requires Android's display stack (`Zygote` / `SurfaceFlinger`) to be running, which defeats freeing up ~3.5 GB of RAM and doesn't work well on a dead-screen build anyway. |
| **Docker / nested containers / systemd** | Android's `4.14` kernel isn't configured like a standard server kernel for Docker/Podman networking and cgroups, and Debian in a chroot isn't PID 1 so `systemd` won't run. Use `runit`, native packages, or Python virtualenvs instead. |
| **Kernel-level VPNs or custom firewall tooling** | The chroot shares the network stack with Android's `netd`. Tools that create raw kernel TUN devices or manipulate routing marks (`SO_MARK`) tend to collide with Android policy routing. That's why Tailscale runs with `--tun=userspace-networking` here. |
| **Sustained heavy CPU/GPU jobs** | Video transcoding, heavy compiling, large media indexing, and local AI inference quickly heat-soak a phone chassis and throttle down. Mobile GPUs also lack straightforward desktop-style Linux driver support in this setup. |
| **Write-heavy databases & unbuffered logging** | Internal UFS/eMMC flash is soldered to the board. When it wears out, the phone is done. Avoid noisy apps writing nonstop to disk; push logs and scratch files to tmpfs (`/dev/shm`, `/run`, `/tmp`) whenever possible. |
| **Interactive display prompts** | The OLED panel is dead. Anything expecting a local monitor, window popup, or touchscreen tap will just stall. |

---

## A Better Pattern for Heavy Tasks

If a project needs browser rendering, scraping, heavy compiling, or GPU work, split the job:

```text
[Workstation / Desktop / Main PC]
  - Runs the heavy part (browser, compiler, GPU, big build)
  - Produces a clean result or small JSON payload
        |
        |  (LAN or Tailscale)
        v
[Phone Server]
  - Always on, low power, quiet
  - Stores data, serves APIs/dashboards, runs lightweight jobs and alerts
```

Let your main machine handle the bursts, and let the phone do what it's actually good at: staying online 24/7 using almost no electricity.