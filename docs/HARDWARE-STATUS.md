# Hardware Enablement Status — Lenovo Legion Y700 (2023 / `TB320FC`)

- **Target Device**: Lenovo Legion Y700 (2023), model `TB320FC`, codename `asphalt` (`SM8475` / Snapdragon 8+ Gen 1)
- **Kernel Base**: Official mainline **Linux `7.3.11`** + `patches/kernel/0001–0010` (`configs/y700-asphalt.defconfig`)
- **Verification Environment**: Ubuntu 26.04.1 LTS ARM64, GNOME 50.1 Wayland, Mesa 26.2.4 Turnip
- **Self-Test Status**: **25/25** hardware checks passing across cold boot and `s2idle` suspend/resume (`systemctl --failed` = `0`, zero UFS/SMMU/Iris faults)

> **Scope Note**: Due to copyright, vendor firmware licensing, and security compliance constraints, this repository publishes only the open-source kernel patches, device tree, and selected upstream fixes. Compiling the kernel alone brings up hardware drivers, while the complete tablet desktop integration and custom hardware workflows live outside this repo (see [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)).

## Subsystem Matrix

| Subsystem | Status | Driver / Stack | Verified Result |
|---|---|---|---|
| Display (2560×1600) | ✅ Working | `panel-novatek-nt36523` + `ktz8866` + `msm` DPU | Live **`30 / 60 / 120 / 144 Hz`** switching, hardware CABC & outdoor HBM, zero-overhead DPU 3×3 CTM color profiles, clean off-sequence |
| Multi-Touch | ✅ Working | `novatek-nt36523n-spi` | Synced TDDI touch timing across refresh rates; hardened resume wake packets |
| Active Stylus | 🟡 Driver ready (pending pen test) | `novatek-nt36523n-spi` (`pen_enable`) | SPI protocol (`0x7b 0x01`), 4096-level pressure, ±60° tilt, hover, dual side buttons implemented; awaiting physical pen testing |
| GPU (Adreno 730) | ✅ Working | `msm` + Mesa 26.2.4 Turnip / Freedreno | Vulkan 1.4 & OpenGL ES 3.2 unlocked to **`900 MHz` (`TURBO_L1`)**; patch `0009` fixes A730 UBWC `SP_NC_MODE_CNTL` compute scrambling, GMU HFI IRQ bit-stealing (`0` spurious `hfi` IRQs) & SMMU fault-capture AB-BA deadlock; **global `TU_DEBUG=flushall` removed with zero GTK4 text artifacts** |
| Video Encode (VPU20) | ✅ Working | `qcom-iris` + clean-room `iris_secure_arp.c` | Static **`2 MiB no-map`** Secure ARP pool (`0xb0200000` → IOVA `0x1000000..0x1200000`, `&iris` `dma-coherent` preserved): **1080p H.264 `149 FPS`**, **1080p HEVC `242 FPS`**, **4K HEVC `79.1 FPS`**, **VA-API HEVC `246.9 FPS`**, 10/10 session reuse & post-`s2idle` encode PASS ([details](VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Video Decode (Iris) | ✅ Working | `qcom-iris` V4L2 M2M + VA-API (`msm`) | 1080p60 H.264/HEVC/VP9, **100 Mbps 4K60 HEVC** (`107 fps` headless, `0` drops live @ 144 Hz), and Brave Wayland **8K30 8-bit/10-bit HEVC `30.0 FPS` `0` drops** with `patches/userspace/0006`; clean `s2idle` resume |
| Hardware Writable RTC | ✅ Working | `rtc-pm8xxx` + `pmk8350_sdam_2` (`rtc-offset@74`) | Persistent 4-byte `nvmem` offset survives **cold reboot and 10s hard reset**, restoring accurate 2026 wall clock at kernel `t=0.21s` before rootfs/NTP; `rtcwake -m freeze` alarm wake verified ([details](VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Deep Sleep (`s2idle` AOP) | ✅ Working | `rpmhpd` + `qcom_stats` + `pmk8350_rtc` + `qcom_battmgr` | Short-press wake `< 7 ms`; `~80–82%` `AOSD/CXSD/DDR LPM`, `CDSP 100%`, `SLPI 99.9%` (~`1.3%/h` standby); patch `0010` adds `wl2864c`/`fsa4480` sleep PM; patch `0008` adds **USB plug-in wakeup** |
| CPU & Memory Bus Scaling | ✅ Working | SM8475 `cpufreq` + dual `qcom-bwmon` | Full 2.02 / 2.75 / 3.19 GHz clocks; DDR + CPU→LLCC dynamic hardware scaling (`2.2–12.8` / `4.6–16.3 GB/s`) |
| UFS 3.1 Storage | ✅ Working | `ufs-qcom` + auto SLC WriteBooster | HS-G4 dual-lane with **`850 MHz` Turbo OPP** (`1,407–1,619 MB/s` cold read, `474–798 MB/s` direct write), quiesce deadlock fixed, post-`s2idle` SHA-256 verified |
| Dual Speakers & Factory Cal | ✅ Working | Dual `cs35l45` Halo DSP + AudioReach | Reapplies per-device `persist` impedance calibration across hardware hibernate; live voice-coil temperature readback |
| Mic, USB-C Audio & DP Audio | ✅ Working | `wcd938x` + dual `fsa4480` + `MultiMedia5` | Onboard mic loopback SNR up to `1033×`, SoundWire IRQ null-deref fixed, USB-C DisplayPort hardware audio via `Lenovo-Y700` topology |
| Dual X-Axis HD Haptics | ✅ Working | Dual `aw86927` | 8V auto-braking SRAM waveforms, hardware BEMF F0 resonant auto-calibration, VBAT/impedance ADC, dual 24 kHz stereo PCM RTP |
| Triple Cameras, AF & Flash | ✅ Working | `qcom-camss` + `asphalt-sensors` + `dw9768` + `leds-qcom-flash` | 13MP `hi1339` / 8MP `s5k4h7` / 2MP `sc202cs` at 30 fps with custom AWB/CCM (`libcamera` GPU SoftISP), `0.21–0.26 s` hot lens switch, VCM AF, V4L2 flash & VPU20 HW encode |
| Wi-Fi 6E & Bluetooth 5.3 | ✅ Working | `ath11k_pci` (WCN6855) + `hci_qca` | Full-speed Wi-Fi 6E (`869 Mbps`, disable L1.1/L1.2 ASPM substates), TCP BBR + FQ, Bluetooth 5.3 (`hci0` clean across `s2idle`) |
| Dual USB-C, DP & MicroSD | ✅ Working | PMIC GLINK UCSI + `typec_displayport` + `TLMM GPIO 88` mux + `sdhc_2` | Long-edge 10 Gbps dock, DisplayPort Alt-Mode & USB-C NCM; short-edge PD PPS fast charge, bypass, **480 Mbps USB 2.0 (`GPIO 88` + `eusb2_repeater` C2 tuning)** & **jump-start-free GameSir G8 `SC2150` rescue** ([details](SHORT-EDGE-USB-AND-G8-FIX.md)); MicroSD ready |
| Charging & PMIC Bypass | ✅ Working | `qcom_battmgr` | PD PPS 2:1 charge pump (`+5,528 mA / 24.1 W` net), hardware `inhibit-charge` bypass (`0 mA`) & `force-discharge` cap fallback |
| SLPI Sensors, Gyro DSU & CDSP | ✅ Working | `slpi`/`adsp`/`cdsp` + `libssc` + `hexagonrpcd` | All 5 SLPI sensors, 500 ms debounced auto-rotate, **`50.3 Hz` 6-axis Gyroscope DSU daemon** (5s idle zero-power), **Hexagon 790 CDSP FastRPC** (`8 MiB VTCM`, live `fastrpc_shell_3` User PD callback), Hall cover |
| Board Thermals & TRNG | ✅ Working | `pmk8350_adc_tm` + `qcom-rng` | 8 board thermistors exposed via thermal zones + hardware `/dev/hwrng` |

## Known Silicon & Firmware Boundaries

1. **No Silicon AV1 Hardware Codec**: Snapdragon 8+ Gen 1 (`SM8475` / VPU20) only has hardware decode/encode blocks for H.264, HEVC, and VP9 (decode); AV1 decoding/encoding runs on CPU. Additionally, VPU20 firmware requires 128-pixel width alignment for hardware encode.
2. **Active Stylus (`NT36523N`)**: Patch `0003` enables active stylus scanning and input reporting based on the factory SPI protocol; real-pen physical validation and pressure-curve verification remain pending.
3. **Short-Edge `SC2150` TCPC (`adsp.b14`) VCONN Bug**: Signed ADSP firmware enables `VCONN` (`0x1C`) before switching CC polarity (`0x19`) while leaving `ROLE_CONTROL (0x1A)` in `DRP` (`0x6A`), causing cold-start pass-through USB-C controllers presenting `CC1=Ra, CC2=Rd` (such as GameSir G8 Galileo) to drop CC `2.5 ms` after 5V OTG enable on both stock Android and Linux. Resolved via fingerprint-triggered `TLMM GPIO 28/29` OTG hold + `GPIO 88` USB2 mux; see [SHORT-EDGE-USB-AND-G8-FIX.md](SHORT-EDGE-USB-AND-G8-FIX.md).
4. **Proprietary Vendor Firmware**: No Qualcomm or Lenovo proprietary firmware blobs (Wi-Fi, Bluetooth, DSP, haptic SRAM, or `persist` speaker calibration) are redistributed in this repository. Builders must extract them locally from their own device partitions.
