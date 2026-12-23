# Oppo A91 (CPH2021) Hardware Notes

Reference details for the actual Oppo A91 build: replacing the battery with a buck converter, waking up the stock BMS board, cooling, and MediaTek BROM recovery.

* **Model:** Oppo A91 (`CPH2021`)
* **SoC / PMIC:** MediaTek Helio P70 (`MT6771V`) / `MT6358`

---

## Parts Used

| Part | Spec | Purpose |
| :--- | :--- | :--- |
| **Wall Adapter** | 18W QC / PD USB-C | Supplies 9.0V DC input |
| **PD/QC Trigger** | Hardware decoy board | Requests fixed 9.0V from the adapter |
| **Buck Converter** | XL4015 5A step-down | Dialed in to **3.95V - 4.00V DC** |
| **Cap** | 1000 uF Low-ESR (16V) | Smooths out brief A73 load spikes |
| **BMS Board** | Stock battery protection PCB | Pouch cell removed; board stays attached |
| **Heatsinks** | 14 x 14 x 6 mm aluminum | Stuck onto the SoC and PMIC shields |

---

## Voltage Limits

```text
[ 4.35V ] --- BMS over-voltage cutoff (OVP) --- [SHUTS OFF]
    |
SAFE|   +-- 4.00V --- Upper target at idle
ZONE|   +-- 3.95V --- Lower target at idle
    |
    +--- 3.70V --- Floor under heavy A73 burst load
    |
[ 3.40V ] --- MT6358 PMIC under-voltage cutoff (UVLO) --- [SHUTS OFF]
```

* **Set the voltage before hooking it up:** Adjust the XL4015 multi-turn pot until it reads **3.95V - 4.00V DC** with a meter before connecting it to the phone.
* **Keep the leads short:** Use twisted 18-20 AWG wire under 10 cm (5-8 cm works well) between the buck output and the BMS tabs to avoid voltage sag on load spikes.

---

## Waking Up a Locked BMS Board

Cutting the pouch cell off trips the protection IC into sleep mode. If your buck reads 4.00V at the tabs (`B+` / `B-`) but the phone connector reads 0.00V:

1. Leave 4.00V DC connected to `B+` and `B-`.
2. Briefly jump **`B-` (cell negative)** to **`P-` (pack ground / shield)** with tweezers for about **1 second**.
3. Let go. The protection MOSFETs latch back on and the connector returns to 4.00V.

---

## Grounding Screw & Cooling

* **Keep chassis screw L2b A76 installed:** That's the silver screw right above the coin vibration motor. It pushes ground springs onto the volume button flex pads—without it, the volume buttons won't work for BROM capture.
* **Heatsinks:** Peel the copper tape off the SoC (`MT6771`) and PMIC (`MT6358`) shields and stick the finned heatsinks directly on top, oriented so air can flow naturally across the fins.

---

## Why Host Reboots Turn the Phone Off

* **What happens:** On a software reboot (`reboot`, `sysrq-b`), the MT6358 PMIC cuts power rails to 0V. When Little Kernel comes back up, it checks `BR_WDT_BY_PASS_PWK`. With no USB `V_BUS` charging voltage present, it assumes something is wrong with power and calls `pmic_power_off()`.
* **Workaround:** Don't reboot the Android host remotely. Restart the Debian userland instead:
  `pkill -u oppo && /data/local/bin/chroot-debian.sh /usr/sbin/sshd && /data/local/bin/chroot-debian.sh /usr/local/bin/start-runit.sh`

---

## BROM Recovery

If boot or partitions get corrupted:

1. Hold **Volume Up + Volume Down** together.
2. Plug in the PC USB cable (make sure the buck converter is powered first: `V_IN >= 9V`).
3. Use `mtkclient`:
   ```powershell
   python mtk printgpt
   python mtk w boot boot.img
   python mtk w vbmeta vbmeta.img.empty
   python mtk reset
   ```