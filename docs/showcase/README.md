# Field Notes & Showcase

Random builds, uptime milestones, and odd jobs that ended up being handled by a retired phone running Debian 12.

| Item | What Happened | Related Docs |
| :--- | :--- | :--- |
| **USB OTG BIOS Recovery** | Used the phone + a cheap CH341A programmer over OTG to reflash a bricked Chromebook | [Hardware Power](../00_PLATFORM/Hardware_Power.md) |
| **83+ Days Uptime** | Bare Oppo A91 board idling at ~857 MiB / 7.5 GiB RAM on a 4.0V buck converter | [Oppo A91 Notes](../hardware/oppo_a91.md) |
| **Self-Hosted Docs** | This Docsify site served by `runit` (~7.6 MB supervisor footprint) with logs in RAM | [Docs Portal](../01_SERVICES/Docs_Portal.md) |

---

## 2026-12-23 -- Unbricking a Chromebook Over USB OTG

Yes, the photo looks like a prop from a low-budget thriller: open phone chassis, Kapton tape, loose jumper wires, and a glowing red `4.0` readout sitting on a kitchen tablecloth. In reality, it's just a simple bench setup that saved a bricked laptop.

After a Chromebook firmware update died mid-write, the phone was already sitting there running Debian. Toggling the Oplus charger driver into USB host mode (`otg_switch=1`) let it power a CH341A programmer and 1.8V adapter straight from its USB-C port. Running `flashrom` inside the chroot pulled two matching 16 MiB dumps into `/dev/shm` (RAM), wrote back a clean image to the `Winbond 25Q128FWSF` chip, and got the laptop booting again.

At the time this was taken, the phone had been up for 83+ days on a 3.98V buck rail (about 3 mV sag under load).

![Oppo A91 unbricking an Acer Chromebook C732 motherboard via CH341A and USB OTG](assets/otg-ch341a-unbrick.webp)

### What You're Actually Looking At

* **Left (green PCB):** Acer Chromebook C732 motherboard waiting for a clean BIOS image.
* **Middle (ribbon cable):** Standard SOIC-8 test clip clamped right onto the 1.8V SPI flash chip so nothing had to be desoldered.
* **Right (plugged into phone):** A cheap CH341A USB programmer with a 1.8V adapter board, powered directly off the phone's USB OTG port.
* **Top right (open phone):** Oppo A91 with stick-on heatsinks over the SoC/PMIC shields and an XL4015 buck converter taped into the empty battery bay. The bright red `4.0` LED is just showing the regulated rail voltage in volts (not a countdown).

*Related: [Hardware Power](../00_PLATFORM/Hardware_Power.md) | [Chroot Setup](../00_PLATFORM/Chroot_Engine.md)*

---

## 2026-12-23 -- Nearly 84 Days Up, ~857 MiB RAM Used

After stopping the Android UI stack and keeping background services on `runit`, the whole Debian 12 userland sits around **857 MiB / 7.50 GiB RAM (11%)**, `0 B` swap used, and ~1% CPU at idle.

Ignore the `Battery: 1%` readout—that's normal on a dummy battery board with no fuel-gauge cell hooked up.

![fastfetch output showing 83 days uptime and 856.95 MiB / 7.50 GiB memory used](assets/fastfetch_ram_uptime.png)

*Related: [Chroot Setup](../00_PLATFORM/Chroot_Engine.md) | [Runtimes & runit](../00_PLATFORM/Runtime_Essentials.md)*

---

## 2026-12-23 -- Hosting Its Own Docs Portal

The phone serves this Docsify site itself on port `:8080` using Python's built-in HTTP server under `runit`, with request logs capped in RAM (`/dev/shm/svlog/docs/`). Local workload docs from `workloads/` get merged into the same sidebar automatically whenever `sync_docs.ps1` runs.

![Self-hosted DroidServer Docsify portal running on 192.168.1.35:8080](assets/webserver_host.png)

*Related: [Docs Portal](../01_SERVICES/Docs_Portal.md) | [Services Dashboard](../01_SERVICES/README.md)*

---

<!--
## YYYY-MM-DD -- Next Entry

Short couple of sentences on what the phone did. Keep screenshots and photos free of private Tailscale IPs or credentials.

![Alt text](assets/YYYY-MM-DD-short-name.png)
-->