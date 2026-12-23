# Lenovo Legion Y700 (2023 / `TB320FC`) Short-Edge USB-C Data & GameSir G8 Jump-Start-Free Fix

English | [简体中文](SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md)

This document details two hardware-level reverse-engineering findings and the pure-software fix implemented for the **Lenovo Legion Y700 2nd Gen (2023)** (`TB320FC` / `asphalt` / `SM8475`) in our mainline Linux `7.3` + Ubuntu `26.04.1` system:

1. **Short-Edge (`port1` / C2) USB 2.0 Data Enablement**: Uncovering Lenovo's undocumented **`TLMM GPIO 88`** USB 2.0 `D+/D-` mux switch and dual **`eusb2_repeater@4f`** tuning profiles (`C1` vs `C2`), bringing full 480 Mbps High-Speed USB 2.0 host/device support to the short-edge Type-C port on mainline Linux.
2. **Jump-Start-Free Fix for GameSir G8 Galileo & Pass-Through Controllers on the Short Edge**: Diagnosing the exact root cause inside Lenovo's RSA-signed ADSP firmware (`adsp.b14`) and Southchip **`SC2150`** TCPC that makes pass-through controllers (`CC1=Ra, CC2=Rd`) blink endlessly on the short edge—even on stock Android—and resolving it purely in software via fingerprint-triggered **`TLMM GPIO 28/29`** OTG rescue without affecting docks, chargers, long-edge peripherals, or deep sleep.

Full project overview & live demos: **[codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)** · Web guide: **[codecodev.com/en/guides/y700-short-edge-usb-g8/](https://codecodev.com/en/guides/y700-short-edge-usb-g8/)**

---

## 1. Dual Type-C Hardware Architecture on `TB320FC`

Although the Legion Y700 (2023) has two physical USB-C ports, Snapdragon 8+ Gen 1 (`SM8475`) provides a single DWC3 USB controller (`a600000.usb`). Lenovo splits the two ports across two completely different Type-C controllers and a shared USB 2.0 data path:

| Port | Physical Location | Type-C / PD Controller | USB Capabilities | OTG 5V / OCP Control (ADSP) |
|---|---|---|---|---|
| `port0` (`C1`) | Long edge (bottom in landscape) | Qualcomm `PM8350B` native Type-C / VCONN | USB 3.1/3.2 10 Gbps + DP Alt-Mode + USB 2.0 + NCM | `TLMM GPIO 87` (`c1 ocp`), `GPIO 54` (`c1 otg`) |
| `port1` (`C2`) | Short edge (right side in landscape) | External Southchip **`SC2150`** TCPC (`I2C bus 0x0a`, addr `0x4e`, INT `GPIO 34`) | USB 2.0 (480 Mbps) + PD PPS 2:1 fast charge & bypass | `TLMM GPIO 28` (`c2 ocp`), `GPIO 29` (`c2 otg`) |

### Complete Type-C / Power TLMM GPIO Map (Extracted from `adsp.b14` & Stock Modules)

| TLMM GPIO | Signal / Role | Owner | Notes |
|---|---|---|---|
| `GPIO 28` | `c2 ocp` | ADSP `HandleCommandSourceVbus` | Short-edge OTG over-current / load switch (`1 = on`) |
| `GPIO 29` | `c2 otg` | ADSP `HandleCommandSourceVbus` | Short-edge 5.2V OTG boost enable (`1 = on`) |
| `GPIO 34` | `SC2150_IrqPin_Cb` | ADSP | Southchip SC2150 TCPC interrupt input |
| `GPIO 54` | `c1 otg` | ADSP | Long-edge OTG boost enable |
| `GPIO 87` | `c1 ocp` | ADSP | Long-edge OTG OCP load switch |
| `GPIO 88` | **C1 / C2 USB 2.0 `D+/D-` mux** | Stock `ucsi_glink.ko` (absent from DTS) | `0 = C1 (long edge)`, `1 = C2 (short edge)` |
| `GPIO 90` | `fsa4480_logic_switch` | Audio / WCD analog mux | Unrelated to USB 2.0 data routing |

---

## 2. Discovery #1: Why Short-Edge USB 2.0 Data Was Dead on Mainline Linux

On mainline Linux `7.3`, plugging an ordinary USB-C dock (`Rd`-only, `vconn=no`) into the short-edge port (`port1`) powered the dock stably (`GPIO 28=1, GPIO 29=1`, 5.2V VBUS), yet `a600000.usb` (`usb1-port1`) remained permanently `not attached`.

Disassembling Lenovo's stock Android modules (`ucsi_glink.ko` and `repeater-i2c-eusb2.ko` from `vendor_ramdisk00`) revealed two undocumented vendor behaviors omitted from the device tree:

1. **Hardcoded `TLMM GPIO 88` USB 2.0 Mux**: Stock `ucsi_glink.ko` directly toggles Linux GPIO `389` (`0x185` = TLMM base `301` + `88` → **`TLMM GPIO 88`**) without declaring it in DTS:
   - `GPIO 88 = 0` (`10 ms` settle): routes `D+/D-` to **long edge (`C1` / `port0`)**;
   - `GPIO 88 = 1` (`50 ms` settle): routes `D+/D-` to **short edge (`C2` / `port1`)** when `C1` is not actively claiming host data.
2. **Port-Specific `eusb2_repeater@4f` (I2C bus 1, addr `0x4f`) Tuning**: Stock `repeater-i2c-eusb2.ko` switches five tuning registers between `C1` and `C2`:
   - **`C1` (`port0`)**: `0x06=0x44, 0x07=0x12, 0x08=0x65, 0x09=0x02, 0x0A=0x03`
   - **`C2` (`port1`)**: `0x06=0x44, 0x07=0x33, 0x08=0x66, 0x09=0x02, 0x0A=0x03`

### Live Verification (USB-C Dock on Short Edge)

Driving `TLMM GPIO 88 = 1` via Linux GPIO v2 chardev ioctl (`GPIO_V2_GET_LINE_IOCTL` on `f100000.pinctrl`) and applying `C2` tuning immediately brought the short-edge dock online at 480 Mbps High-Speed with zero disconnects:

```text
y700-usb-autorole: switched -> host (via port1, usb2_mux=port1 gpio88=1)
Bus 001 Device 004: ID 2109:2817 VIA Labs, Inc. USB2.0 Hub  (480M High-Speed)
```

---

## 3. Discovery #2: Root Cause of the GameSir G8 Short-Edge Blinking Loop

Even after enabling `TLMM GPIO 88 = 1`, clamping a **GameSir G8 Galileo** telescopic USB-C controller directly into the short-edge port (`port1`) without an external charger caused its LED to blink continuously every ~600 ms without enumerating—matching the well-known issue widely reported on stock Android (where users have to "jump-start" the controller by briefly plugging a charger into the G8's pass-through port or bridging a C-to-C cable from the long edge).

Crucially, the exact same GameSir G8 works bare on the **long edge (`port0`, `PM8350B`)**, and an ordinary dock works stably on the **short edge (`port1`, `SC2150`)**.

### Live ADSP ULOG Trace (`/dev/rpmsg0`, `PMIC_LOGS_ADSP_APPS`)

Capturing the full attach→drop cycle directly from the Hexagon ADSP (`adsp.b14` is bit-for-bit identical between Android's `modem_a` partition and Linux `/usr/lib/firmware/`) pinpointed the exact failure sequence to the microsecond (19.2 MHz QTimer ticks):

```text
0xE8155AD5  SC2150:cc_status(0x1D):09, role_ctrl(0x1A):6A     # CC1=Ra(1), CC2=Rd(2), DRP=1
0xE816A765  TCPM update: ConnectPartnerType=4 (CABLE_AND_UFP), bRaPresent=1
0xE816A823  sc2150_typec_set_vconn_control: En:1, Ctrl:1, CcOrientation:0
0xE8177501  HandleCommandSourceVbus: set c2 ocp::SourceVbus= 1  (GPIO 28 = 1)
0xE8177575  HandleCommandSourceVbus: set c2 otg::SourceVbus= 1  (GPIO 29 = 1)
   --- ONLY +2.5 ms AFTER c2 otg = 1 (BEFORE VBUS EVEN REACHES 5V!) ---
0xE818306D  SC2150_IrqPin_Cb:: Events: 000001 (CCStChgIrq)
0xE818C33B  SC2150:cc_status(0x1D):30, role_ctrl(0x1A):6A     # Looking4Connection=1, CC=0/0!
0xE818C37D  SC2150-TYPEC:[CC_State] 1/2 -> 15/15 (DRP_TOGGLING)
0xE818C3EB  SC2150-TYPEC:move state: 7 (Attached.SRC) --> 2 (UnattachedWait.SRC)
0xE8197411  SC2150-TYPEC:[Power_State] VBUS_LEVEL: 2 (5.2V)   # Arrives +2.7 ms too late
   --- +35 ms later: ADSP cuts GPIO 28=0, GPIO 29=0 -> waits 456 ms for vSafe0V -> loops ---
```

### Disassembly Evidence Inside Signed `adsp.b14`

Hexagon disassembly (`llvm-objdump`) of `adsp.b14` exposed two firmware bugs in Lenovo's `SC2150` integration:

1. **VCONN Enable vs. Polarity Ordering Bug (`sc2150_typec_set_vconn_control`, `0x600cd494..0x600cd4bc`)**:
   - The firmware enables `VCONN` (`reg 0x1C |= 0x01`) **before** setting `TCPC_CONTROL` plug orientation (`reg 0x19 |= 0x01`), while `SC2150` `ROLE_CONTROL (0x1A)` remains at `0x6A` (`DRP = 1`).
   - Because a cold-start GameSir G8 (equipped with an internal USB PD pass-through charging controller) presents **`CC1=Ra, CC2=Rd`** instead of a plain `Rd`, `SC2150` enters this `VCONN` path, trips `Looking4Connection = 1` (`0x1D = 0x30`) `2.5 ms` after `c2 otg` turns on, and aborts before G8's MCU can even finish booting—trapping it in a ~600 ms power-cycle loop.
   - This also explains why the community **"Jump-Start"** charger trick works: external 5V wakes G8's internal PD MCU, which immediately negotiates USB PD (`mode=usb_power_delivery`, `vconn=no`), leaving the cold-start `Ra` state behind so `SC2150` hands over 5V source power cleanly when the charger is unplugged.
2. **Broken `PmSchgTypec_SetPortRole` Bounds Check (`0x60095064`)**:
   - `PmSchgTypec_SetPortRole` rejects `pmic_index > 8` (`INVALID_ARGUMENT`), whereas `SC2150` is registered as `pmic_index = 9`. Combined with `adsp.b14` being RSA-signed by Qualcomm Secure Boot (unmodifiable) and `SC2150`'s I2C bus (`0x0a`) being ADSP-private, ADSP cannot be told to disable `VCONN` or `DRP` over UCSI.

---

## 4. Pure-Software Fix: Fingerprint-Triggered `GPIO 28/29` C2 5V OTG Rescue

Further disassembly of `adsp.b14` revealed the clean, hardware-safe escape hatch:

- Across the entire ADSP image, **`GPIO 28` (`c2 ocp`)** and **`GPIO 29` (`c2 otg`)** are only written inside `HandleCommandSourceVbus` (`0x601123b4..0x60112520`) on attach/detach transitions—ADSP never polls or fights those pins once idle.
- In `typec_handle_ps_change` (`0x600c945c`, state `6 = AttachWait.SRC`), when `VBUS_LEVEL = 2` (5.2V) is already present while `CC1=Ra, CC2=Rd`, **`SC2150` remains quietly in `AttachWait.SRC`** (presenting valid `Rp` pull-up on `CC2`), **never enters state `7` (`Attached.SRC`), never triggers the buggy `VCONN` path, never touches `GPIO 28/29`, and never falsely triggers battery charging**.
- Meanwhile, `port1` USB 2.0 `D+/D-` routes through `fsa4480_2` (`1-0042`, steady in USB pass-through mode) → `TLMM GPIO 88` → `eusb2_repeater@4f` → `a600000.usb`, completely bypassing `SC2150`.

### Automatic Detection & Four-Layer Safety Architecture

Our customized `y700-usb-autorole` daemon monitors kernel `typec` + `usb` uevents (`udevadm monitor --kernel`) and runs a strict, zero-false-positive state machine:

1. **Exact Loop Fingerprint (Zero False Positives)**:
   - Triggers **only** when `port1` emits **2 consecutive** `port1-partner` `add → remove` pulses lasting **`12–220 ms`** (observed: `38–48 ms`), spaced **`0.25–1.60 s`** apart (observed: `590–630 ms`), where `port1` reported `power_role = [source]` and `/sys/bus/usb/devices/1-1` did not enumerate.
   - Ordinary USB-C docks (`vconn=no`), USB-C chargers (`power_role = [sink]`), and all long-edge (`port0`) devices never match this signature and run 100% natively.
2. **Clean Sequenced Bring-Up**:
   - Waits `60 ms` after the 2nd drop (confirming `port1-partner` is absent and `port1` is not sinking), switches `GPIO 88 = 1` + `eusb2_repeater` `C2` tuning + `a600000.usb` `host` mode, then drives **`GPIO 28 = 1` (`c2 ocp`)** followed `5 ms` later by **`GPIO 29 = 1` (`c2 otg`)**.
3. **Four-Layer Hardware & Software Fail-Safes**:
   - **2.5 s Enumeration Timeout + 8 s Cooldown**: If no USB 2.0 device appears at `/sys/bus/usb/devices/1-1` within `2.5 s`, immediately cuts `GPIO 29 = 0` → `GPIO 28 = 0`, releases the GPIO v2 line descriptor back to ADSP, and enters an `8 s` cooldown.
   - **Sub-10 ms Unplug Teardown**: Listens directly to kernel `usb` `remove` uevents on `/usb1/1-1` (plus a 1 s poll fallback), cutting `GPIO 29 = 0` → `GPIO 28 = 0` and releasing the pins immediately on unplug so no 5V ever remains on an empty port.
   - **Sink / Conflict Yield**: Immediately releases `GPIO 29/28` if `port1` reports `[sink]` (e.g., pass-through charger plugged into G8), `port0` attaches a host device, manual override is set, or the daemon exits.
   - **Hardware OCP Switch**: `GPIO 28` itself controls the hardware C2 OTG OCP load switch, and rescue never activates unless `SC2150` itself has just confirmed `port1` is an unpowered `source` attach.
4. **Dual-Port Concurrency Priority (Host > Device)**:
   - Active USB host peripherals on `port1` take USB 2.0 mux priority over pure charging sinks on `port0`, enabling **short-edge bare GameSir G8 + long-edge 0 mA PMIC hardware bypass charging** at the exact same time.

### Live Verification on Physical `TB320FC` (Bare GameSir G8, Zero External Charger)

```text
01:21:14 y700-usb-autorole: SC2150 VCONN-drop loop detected on port1; engaging C2 5V OTG rescue (gpio28=1 gpio29=1 gpio88=1)
01:21:15 y700-usb-autorole: port1 rescue succeeded -> enumerated 054c:0ce6 (GameSir-G8)
```

- **USB enumeration**: `Bus 001 Device 010: ID 054c:0ce6 Sony Corp. DualSense wireless controller (PS5)` (`GameSir-G8`, `/dev/input/js0`, `/dev/input/event10`, `/dev/hidraw0`; Android/HID mode `3537:0108` also verified).
- **Power & charger telemetry**: `qcom-battmgr-usb/online = 0`, `battery/status = Discharging`, `battery/current_now = -229 mA` (zero self-charging loop, zero ADSP conflict, `a600000.usb/power/control = auto`).
- **Unplug & regression**: Immediately restores `GPIO 29=0, 28=0, 88=0` and hands control cleanly back to ADSP so short-edge PD PPS fast charging and USB-C docks continue working natively.

---

## 5. Portability Note for Rooted Android (`ZUI` / `ColorOS 17`)

Because stock Android runs the exact same signed `adsp.b14` firmware, this same mechanism is portable to rooted Android on `TB320FC` (Magisk / KernelSU / APatch) with one extra software detail confirmed in stock Android's device tree and modules:

- **`dwc3-msm.ko`** exposes `/sys/devices/platform/soc/a600000.ssusb/mode` (`host` / `none`) directly to root.
- **`ucsi_glink.ko`** writes `GPIO 88` (`389`) via `gpiod_set_raw_value` without requesting exclusive ownership.
- **One software gate to clear**: Stock Android DTS lists `qcom,gpios-reserved = <0x1c 0x1d 0x1e 0x1f>` (`GPIO 28–31`), causing `pinctrl-msm.ko` to block `/dev/gpiochip*` access to `GPIO 28/29` even though hardware TrustZone does **not** lock them (as proven on mainline Linux). Clearing `0x1c 0x1d` in `dtbo`/`vendor_boot`—or writing TLMM `0x0F11C004` / `0x0F11D004` via a tiny KSU/APatch KPM/LKM—unlocks the exact same jump-start-free behavior under Android.

---

## Explore the Full Customized Build

This short-edge USB 2.0 mux + GameSir G8 jump-start-free auto-rescue comes built into our customized **Y700 Ubuntu 26.04** desktop image alongside 144 Hz switching, 0 mA PMIC bypass, 100 Mbps 4K60 / 8K30 VA-API decode, and native ARM64 Turnip PC gaming. Visit **[codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)** for all 6 on-device demos and development updates.
