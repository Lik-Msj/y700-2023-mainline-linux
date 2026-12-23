# Hardware Enablement Status — Lenovo Legion Y700 (2023 / `TB320FC`)

- **Target Device**: Lenovo Legion Y700 (2023), model `TB320FC`, codename `asphalt` (`SM8475` / Snapdragon 8+ Gen 1)
- **Kernel Base**: Linux `7.3.0-rc3` (`alghiffaryfa19/asphalt-mainline @ 6c58ad812979`) + `patches/kernel/0001–0011`
- **Verification Environment**: Ubuntu 26.04.1 LTS ARM64, GNOME 50.1 Wayland, Mesa 26.2.4 Turnip
- **Self-Test Status**: **25/25** checks passing across cold boot and `s2idle` suspend/resume (`systemctl --failed` = `0`, zero kernel `WARN` taints, zero UFS errors)

## Subsystem Matrix

| Subsystem | Status | Driver / Stack | Verified Result |
|---|---|---|---|
| Display (2560×1600) | ✅ Working | `panel-novatek-nt36523` + `ktz8866` + `msm` DPU | Live 60 / 120 / 144 Hz switching, hardware CABC & outdoor HBM, zero-overhead DPU 3×3 CTM color profiles, clean off-sequence |
| Multi-Touch | ✅ Working | `novatek-nt36523n-spi` | Synced 60 / 120 / 144 Hz TDDI touch timing; hardened resume wake packets |
| Active Stylus | 🟡 Driver ready (pending pen test) | `novatek-nt36523n-spi` (`pen_enable`) | SPI protocol (`0x7b 0x01`), 4096-level pressure, ±60° tilt, hover, dual side buttons implemented; awaiting physical pen testing |
| GPU (Adreno 730) | ✅ Working | `msm` + Mesa 26.2.4 Turnip / Freedreno | Vulkan 1.4 & OpenGL ES 3.2 (220–862 MHz); patch `0009` fixes A730 UBWC `SP_NC_MODE_CNTL` compute scrambling, patch `0010` fixes GMU HFI IRQ bit-stealing (`0` spurious `hfi` IRQs) & SMMU fault-capture AB-BA deadlock; `TU_DEBUG=flushall` avoids GTK4 dynamic resize flicker |
| Deep Sleep (`s2idle` AOP) | ✅ Working | `rpmhpd` + `qcom_stats` + `pmk8350_rtc` | Short-press wake `< 7 ms`; 300s battery suspend reaches `APSS 98.2%`, `DDR LPM 82.3%`, `CXSD 82.2%`, `AOSD 82.2%` (~`1.3%/h` standby); patch `0011` adds `wl2864c` & `fsa4480` system-sleep PM |
| CPU & Memory Bus Scaling | ✅ Working | SM8475 `cpufreq` + dual `qcom-bwmon` | Full 2.02 / 2.75 / 3.19 GHz clocks; DDR + CPU→LLCC dynamic hardware scaling (`2.2–12.8` / `4.6–16.3 GB/s`) |
| Video Decode (Iris) | ✅ Working | `qcom-iris` V4L2 M2M + VA-API (`msm`) | 1080p60 H.264/HEVC/VP9, **100 Mbps 4K60 HEVC** (`107 fps` headless, `0` drops live @ 144 Hz), and Brave Wayland **8K30 8-bit/10-bit HEVC `30.0 FPS` `0` drops** with `patches/userspace/0006`; clean `s2idle` resume |
| Video Encode (VPU20) | ❌ Silicon limit | `qcom-iris` (`no_encoder = true`) | Hardware routes mandatory `HFI_BUFFER_ARP` via TrustZone-owned `venus_sec_non_pixel` SMMU context; `/dev/video1` safely disabled (use multi-core `x264enc`) |
| Dual Speakers & Factory Cal | ✅ Working | Dual `cs35l45` Halo DSP + AudioReach | Reapplies per-device `persist` impedance calibration across hardware hibernate; live voice-coil temperature readback |
| Mic, USB-C Audio & DP Audio | ✅ Working | `wcd938x` + dual `fsa4480` + `MultiMedia5` | Onboard mic loopback SNR up to `1033×`, SoundWire IRQ null-deref fixed, USB-C DisplayPort hardware audio via `Lenovo-Y700` topology |
| Dual X-Axis HD Haptics | ✅ Working | Dual `aw86927` | 8V auto-braking SRAM waveforms, hardware BEMF F0 resonant auto-calibration, VBAT/impedance ADC, dual 24 kHz stereo PCM RTP |
| Triple Cameras, AF & Flash | ✅ Working | `qcom-camss` + `asphalt-sensors` + `dw9768` + `leds-qcom-flash` | 13MP `hi1339` / 8MP `s5k4h7` / 2MP `sc202cs` at 30 fps with custom AWB/CCM (`libcamera` GPU SoftISP), `0.21–0.26 s` hot lens switch, VCM AF & V4L2 flash |
| Wi-Fi 6E & Bluetooth 5.3 | ✅ Working | `ath11k_pci` (WCN6855) + `hci_qca` | Full-speed Wi-Fi 6E (disable L1.1/L1.2 ASPM substates to eliminate PCIe correctable warnings), TCP BBR + FQ, Bluetooth A2DP |
| Dual USB-C, DP & MicroSD | ✅ Working | PMIC GLINK UCSI + `typec_displayport` + `TLMM GPIO 88` mux + `sdhc_2` | Long-edge 10 Gbps dock, DisplayPort Alt-Mode external display & USB-C NCM; short-edge PD PPS fast charge, bypass, **480 Mbps USB 2.0 (`GPIO 88` + `eusb2_repeater` C2 tuning)** & **jump-start-free GameSir G8 `SC2150` rescue** ([details](SHORT-EDGE-USB-AND-G8-FIX.md)); MicroSD ready |
| Charging & PMIC Bypass | ✅ Working | `qcom_battmgr` | PD PPS 2:1 charge pump (`+5,528 mA / 24.1 W` net), hardware `inhibit-charge` bypass (`0 mA`) & `force-discharge` cap fallback |
| UFS 3.1 Storage | ✅ Working | `ufs-qcom` + auto SLC WriteBooster | HS-G4 dual-lane, clock-scaling quiesce deadlock fixed, zero errors |
| Sensors, DSP & Hall Cover | ✅ Working | `slpi`/`adsp`/`cdsp` + `libssc` + `iio-sensor-proxy` | All 5 SLPI sensors, CDSP FastRPC (`/dev/fastrpc-cdsp`), 500 ms debounced auto-rotate, magnetic Hall cover |
| Board Thermals & TRNG | ✅ Working | `pmk8350_adc_tm` + `qcom-rng` | 8 board thermistors exposed via thermal zones + hardware `/dev/hwrng` |
| Hardware RTC Write | ⚠️ Read-only | `pmk8350_rtc` | HLOS read-only (`wakealarm` suspend wake works normally); wall clock synced via NTP |

## Known Silicon & Firmware Boundaries

1. **Qualcomm Iris VPU20 Gen2 Hardware Encoder**: Direct hardware experiments against Lenovo's `vpu20_4v.mbn` confirmed that even non-secure encoding strictly requires `HFI_BUFFER_ARP`, which hardware accesses through the TrustZone-owned `venus_sec_non_pixel` SMMU context (`SID 0x2184`, `VMID 0x0b`). Because mainline `arm-smmu` does not implement QTEE secure page-table mapping, non-secure ARP triggers an XPU/TrustZone reset on frame 0. Patch `0005` sets `.no_encoder = true` on `sm8450_data` cleanly so userspace falls back to fast 8-core software encoding (`x264enc`).
2. **Active Stylus (`NT36523N`)**: Patch `0003` enables active stylus scanning and input reporting based on the factory SPI protocol; real-pen physical validation and pressure-curve verification remain pending.
3. **Short-Edge `SC2150` TCPC (`adsp.b14`) VCONN Bug**: Signed ADSP firmware enables `VCONN` (`0x1C`) before switching CC polarity (`0x19`) while leaving `ROLE_CONTROL (0x1A)` in `DRP` (`0x6A`), causing pass-through USB-C controllers presenting `CC1=Ra, CC2=Rd` (such as GameSir G8 Galileo) to drop CC `2.5 ms` after 5V OTG enable on both stock Android and Linux. Resolved cleanly in userspace via fingerprint-triggered `TLMM GPIO 28/29` OTG hold + `GPIO 88` USB2 mux; see [SHORT-EDGE-USB-AND-G8-FIX.md](SHORT-EDGE-USB-AND-G8-FIX.md).
4. **Proprietary Vendor Firmware**: No Qualcomm or Lenovo proprietary firmware blobs (Wi-Fi, Bluetooth, DSP, haptic SRAM, or `persist` speaker calibration) are redistributed in this repository. Builders must extract them locally from their own device partitions.
