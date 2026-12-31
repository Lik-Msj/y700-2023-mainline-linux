# Hardware Status — Lenovo Legion Y700 (2023 / `TB320FC`)

- **Device**: Lenovo Legion Y700 2nd Gen (2023), `TB320FC`, codename `asphalt` (`SM8475` / Snapdragon 8+ Gen 1)
- **Kernel**: Official Linux `7.3.11` + `patches/kernel/0001–0011` (`configs/y700-asphalt.defconfig`)
- **Test OS**: Ubuntu 26.04.1 LTS ARM64, GNOME 50.1 Wayland, Mesa `26.2.4` Turnip

The **Requires** column below explicitly separates what comes directly from this kernel tree from what needs vendor firmware, companion patches in `patches/userspace/`, or external desktop services maintained outside this repository.

## Subsystem Matrix

| Subsystem | Status | Driver / Stack | Requires | Notes |
|---|---|---|---|---|
| Display (2560×1600) | ✅ Working | `panel-novatek-nt36523`, `ktz8866`, `msm` DPU | Kernel + DTS | Seamless zero-black-screen DFPS VFP switching across 48 / 60 / 120 / 144 Hz (patch `0011`), hardware CABC/HBM, DRM 3×3 CTM color matrix |
| Multi-Touch | ✅ Working | `novatek-nt36523n-spi` | Kernel + touch firmware | Syncs with refresh-rate changes; wake packet sequence hardened across suspend |
| Active Stylus | 🟡 Untested | `novatek-nt36523n-spi` (`pen_enable`) | Kernel + touch firmware | SPI protocol (`0x7b 0x01`), 4096 pressure, ±60° tilt, hover, 2 side buttons implemented; no physical pen test yet |
| GPU (Adreno 730) | ✅ Working | `msm` + Mesa `26.2.4` Turnip / Freedreno | Kernel + ZAP firmware + Mesa | Vulkan 1.4 / GLES 3.2 up to 900 MHz (`TURBO_L1`); patch `0009` fixes UBWC restore, GMU HFI IRQ bit-stealing, and SMMU fault AB-BA deadlock; global `TU_DEBUG=flushall` no longer needed on Mesa 26.2.4 |
| Video Encode (VPU20) | ✅ Working | `qcom-iris` + `iris_secure_arp.c` | Kernel + `vpu20_4v.mbn` | H.264 / HEVC via static 2 MiB `no-map` Secure ARP pool (`&iris` keeps `dma-coherent`), 128-px width alignment required ([details](VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Video Decode (Iris) | ✅ Working | `qcom-iris` V4L2 M2M + `qcom-va-driver` | Kernel + `vpu20_4v.mbn` (+ userspace `0006` for browser 8K30) | 4K60 100 Mbps HEVC zero drops in `mpv`; browser 4K60/8K30 fast-path needs userspace patch `0006` |
| Writable RTC | ✅ Working | `rtc-pm8xxx` + `pmk8350_sdam_2@0x74` | Kernel + DTS + initial NTP sync | 4-byte NVMEM offset survives cold reboot and 10s hard reset; `rtcwake -m freeze` tested ([details](VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Deep Sleep (`s2idle`) | ✅ Working | `rpmhpd`, `qcom_stats`, `qcom_battmgr`, `wl2864c`/`fsa4480` PM | Kernel + DSP firmware | Enters AOP deep sleep (~80–82% AOSD/CXSD/DDR on battery); USB plug-in wakeup added in patch `0008` |
| CPU & Bus Scaling | ✅ Working | SM8475 `cpufreq` + dual `qcom-bwmon` | Kernel + DTS | Full 2.02 / 2.75 / 3.19 GHz clusters; DDR and CPU→LLCC bandwidth scaling |
| UFS 3.1 Storage | ✅ Working | `ufs-qcom` + auto SLC WriteBooster | Kernel + DTS | 850 MHz Turbo OPP added; clock-scaling quiesce deadlock fixed; post-`s2idle` SHA-256 checked |
| Speakers & Factory Cal | ✅ Working | Dual `cs35l45` + AudioReach | Kernel + ADSP/CS35L45 firmware + `persist` cal + ALSA UCM2 | Uses per-unit `persist` impedance calibration; automatic reload across hibernate relies on userspace tooling |
| Mic & USB-C / DP Audio | ✅ Working | `wcd938x`, dual `fsa4480`, `MultiMedia5` | Kernel + ADSP firmware (+ userspace `0004` + UCM2 for DP audio) | Dual onboard analog mic capture (AMIC1 + AMIC4) plus USB-C analog headset mic (AMIC2) retained; UCM2 capture routing updated to `SWR_MIC4/5/8` for ADC1/2/3; active LPASS TX decimators map dynamically for `DEC0`/`DEC1` or `DEC2`/`DEC5`; Q6APM capture still requires at least 2 hardware channels, so mono clients use PipeWire or `plughw`; DP audio needs topology patch `0004` |
| Dual X-Axis Haptics | ✅ Working | Dual `aw86927` | Kernel + DTS | 8V SRAM waveforms, BEMF F0 calibration, 24 kHz stereo RTP; keyboard/UI triggers live in external daemon |
| Triple Cameras, AF & Flash | ✅ Working | `qcom-camss`, `hi1339`/`s5k4h7`/`sc202cs`, `dw9768`, `leds-qcom-flash` | Kernel + userspace `0001` & `0005` (`libcamera` 0.7.0 / PipeWire) + `udmabuf`/`dma_heap` udev rule | 13MP/8MP/2MP at 30 fps, VCM AF, flash; color tuning and 4-way rotation require userspace patches `0001` & `0005` |
| Wi-Fi 6E & Bluetooth 5.3 | ✅ Working | `ath11k_pci` (WCN6855) + `hci_qca` | Kernel + NFA765_IOE + local `board-2.bin` (`qmi-chip-id=18/2`) + BT firmware + ASPM/BD_ADDR init | Wi-Fi 6E and BT 5.3 survive `s2idle`; disable L1.1/L1.2 ASPM substates and provision unique BT BD_ADDR from `HCI_UNCONFIGURED` |
| Long-Edge USB-C, DP & MicroSD | ✅ Working | PMIC GLINK UCSI, `typec_displayport`, `sdhc_2` | Kernel + ADSP firmware | 10 Gbps USB 3 dock, DisplayPort Alt-Mode, USB gadget NCM, MicroSD slot |
| Short-Edge USB 2.0 & GameSir G8 | 🟡 Requires userspace switch | `f100000.pinctrl` (`GPIO 88`, `28`, `29`) + `eusb2_repeater@4f` | Kernel exposes GPIO/I2C; automation lives in external daemon (`y700-usb-autorole`) | Short-edge USB 2.0 requires toggling `TLMM GPIO 88`; GameSir G8 `SC2150` rescue documented in [SHORT-EDGE-USB-AND-G8-FIX.md](SHORT-EDGE-USB-AND-G8-FIX.md) |
| Charging & PMIC Bypass | ✅ Working | `qcom_battmgr` | Kernel + ADSP firmware (policy UI/daemon is external) | PD PPS fast charge, hardware `inhibit-charge` (0 mA) and `force-discharge` exposed via `power_supply` sysfs |
| SLPI Sensors & CDSP | ✅ Working | `slpi`/`cdsp` + `libssc` + `hexagonrpcd` | Kernel + DSP firmware (+ userspace `0009` cumulative for auto-rotate/ALS, `0008` for Hall lid/`SW_TABLET_MODE`) | 5 SLPI sensors, Hall switch, Hexagon 790 CDSP FastRPC (`8 MiB VTCM`); Cemuhook DSU gyro bridge is an external service |
| Board Thermals & TRNG | ✅ Working | `pmk8350_adc_tm` + `qcom-rng` | Kernel + DTS | 8 board thermal zones + `/dev/hwrng` |

The WCD938x/LPASS microphone capture fixes in patch `0007` are adapted from [ting-aaa/y700-linux-os](https://github.com/ting-aaa/y700-linux-os) dev13.0 (`112398c568`), specifically its `config/kernel/asphalt-wcd938x-tx-clk-rate.patch`, `asphalt-wcd938x-stream-channels.patch`, `asphalt-lpass-tx-stereo.patch` and `asphalt-tx3-dma-map.patch`.

**UCM2 capture routing note:** With `qcom,tx-port-mapping = <2 3 2 3>`, capture routes must select `SWR_MIC4` for AMIC1/ADC1, `SWR_MIC5` for AMIC2/ADC2 and `SWR_MIC8` for AMIC4/ADC3 on the LPASS TX macro. Update existing UCM2 capture sequences that still use `SWR_MIC0`/`SWR_MIC1`. The machine driver derives the CPU channel map from the active TX decimators, so both `DEC0`/`DEC1` and `DEC2`/`DEC5` layouts work. The Q6APM capture front end still enforces at least 2 hardware channels on this setup; direct hardware 1-channel capture is not supported, so mono clients must go through PipeWire or an ALSA `plughw` device.

## Known Hardware & Firmware Limits

1. **VPU20 hardware encode alignment**: `vpu20_4v.mbn` requires 128-pixel output width alignment for hardware H.264 / HEVC encoding.
2. **Active stylus (`NT36523N`)**: Kernel scanning and input reporting are wired in patch `0003`, but real-pen validation is still pending.
3. **10-bit `p010` zero-copy DMABUF on Turnip**: Direct `vaapi[p010]` DMABUF import into Turnip Vulkan can currently trigger an SMMU/GPU reset on SM8475; use `mpv --hwdec=vaapi-copy` for 10-bit HEVC until upstream Turnip matures.
4. **Short-edge `SC2150` (`adsp.b14`) VCONN bug**: Lenovo's signed ADSP firmware toggles VCONN before CC polarity while leaving DRP enabled, causing cold-start pass-through controllers (`CC1=Ra, CC2=Rd`) to drop every 2.5 ms on both Android and Linux. Hardware details and software workaround are documented in [SHORT-EDGE-USB-AND-G8-FIX.md](SHORT-EDGE-USB-AND-G8-FIX.md).
5. **Proprietary firmware excluded**: Qualcomm, Lenovo, Cirrus Logic, and Novatek binary blobs and per-unit `persist` calibration data are not distributed here; extract them from your own tablet.
