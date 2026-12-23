# Power & Thermals

Running a phone plugged in 24/7 isn't great for a lithium pouch battery, so this setup supports two ways to power it safely, plus basic passive cooling notes.

---

## Two Ways to Power It

```text
                       Power Setup Options
                                |
           +--------------------+--------------------+
           |                                         |
           v                                         v
+---------------------------+             +---------------------------+
| Option 1: Keep Battery    |             | Option 2: Dummy Battery   |
| (No soldering required)   |             | (Dedicated 24/7 build)    |
+---------------------------+             +---------------------------+
| - OEM cell stays inside   |             | - Pouch cell removed      |
| - Plugged into USB-C      |             | - 4.00V DC buck converter |
| - Charge capped at 60-70% |             | - No battery swelling     |
| - Controlled via sysfs    |             | - Oppo A91 walkthrough:   |
|   or Magisk ACC module    |             |   docs/hardware/          |
|                           |             |   oppo_a91.md             |
+---------------------------+             +---------------------------+
```

---

## Option 1: Software Charge Limiting (Battery Retained)

If you want to leave the stock battery inside without opening the phone:

* **Why bother:** Sitting at 100% (`4.35V - 4.40V`) around the clock wears out lithium cells quickly and eventually makes them swell.
* **Target range:** Keep charge between **60% and 70%**.
* **Sysfs toggles:** Depending on the phone/kernel, one of these usually cuts charging:
  ```bash
  echo 0 > /sys/class/power_supply/battery/charging_enabled 2>/dev/null || true
  echo 0 > /sys/class/power_supply/battery/battery_charging_enabled 2>/dev/null || true
  echo 1 > /sys/class/power_supply/battery/store_mode 2>/dev/null || true
  ```
* If you don't want to script this yourself, the **ACC (Advanced Charging Controller)** Magisk/KernelSU module handles threshold cycling automatically.

---

## Option 2: Dummy Battery (Regulated DC)

For a dedicated server build with the pouch cell removed:

* Desolder the cell tabs from the stock battery protection board (BMS) and feed it a regulated **3.95V - 4.00V DC** from a buck converter.
* Wiring details, voltage tuning, waking up a locked BMS board, and BROM recovery notes for the Oppo A91 live in **[Oppo A91 Hardware Notes](../hardware/oppo_a91.md)**.

---

## Cooling & Thermals

1. **Give it airflow:** Stand the phone upright or prop it up on small standoffs so heat can rise off the back/shields instead of trapping against a desk.
2. **Rough temp targets:** Mobile Cortex performance cores usually start throttling around `~55C - 65C`. Sitting below `45C` at idle is comfortable.
3. **Reading temps directly:**
   ```bash
   cat /sys/class/thermal/thermal_zone*/temp
   ```

---

## USB & Backfeed Notes

When running off an external buck converter:

* **Power the buck first (`V_IN >= 9.0V` before PC USB):** Always turn on the external supply before plugging a USB data cable into a computer. Otherwise current can backfeed through the converter's body diode.
* **Don't cut the USB 5V (`V_BUS`) wire:** Most phone PMICs check `VBUS_DET` to wake up the USB controller. If that wire is cut, ADB and BootROM mode won't enumerate.