# Mainline Linux 7.3 for Lenovo Legion Y700 (2023 / `TB320FC`)

English | [简体中文](README.zh-CN.md)

[![Kernel](https://img.shields.io/badge/Linux-7.3--rc3-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![Hardware Checks](https://img.shields.io/badge/Self--Test-25%2F25%20Passing-2ea043.svg)](docs/HARDWARE-STATUS.md)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

Mainline Linux `7.3` device tree, hardware driver patches, kernel configuration fragment, companion upstream userspace patches, and reproducible cross-build scripts for the **Lenovo Legion Y700 2nd Gen (2023)** (`TB320FC` / codename `asphalt` / Qualcomm Snapdragon 8+ Gen 1 `SM8475`).

Maintained by the author of [codecodev.com](https://codecodev.com/en/y700-ubuntu/).

<p align="center">
  <img src="assets/en/hero-desktop.jpg" alt="Lenovo Legion Y700 (2023) running Ubuntu 26.04.1 LTS on mainline Linux 7.3.0-rc3" width="960">
</p>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/en/control-center.jpg" alt="Y700 Control Center — 144Hz, Performance Profiles & Hardware Bypass"><br>
      <sub><b>144 Hz, Performance Profiles &amp; PMIC Hardware Bypass</b><br>(Turnkey desktop showcase on <a href="https://codecodev.com/en/y700-ubuntu/">codecodev.com</a>)</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/en/steam-gaming.jpg" alt="Steam Big Picture on Legion Y700 (2023) ARM64 Linux"><br>
      <sub><b>Steam Big Picture on Adreno 730 (Turnip Vulkan 1.4)</b><br>Native ARM64 Ubuntu 26.04.1 LTS + FEX-Emu</sub>
    </td>
  </tr>
</table>

---

## Hardware Support Summary

Verified on physical `TB320FC` hardware running Linux `7.3.0-rc3` + Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland) with **25/25** cold-boot and `s2idle` sleep/wake self-tests passing, zero failed systemd units, zero kernel `WARN` taints, and zero UFS errors. See [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) and [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for complete details.

| Area | Status | Highlight |
|---|---|---|
| Display & Touch | ✅ | 2560×1600 live 60 / 120 / 144 Hz + TDDI sync, hardware CABC/HBM, DPU 3×3 color matrix |
| Deep Sleep (`s2idle`) | ✅ | Sub-7 ms wake; `82.2%` `CXSD`/`AOSD` AOP deep-sleep residency (~`1.3%/h` standby) |
| GPU (Adreno 730) | ✅ | Mesa 26.2.4 Turnip Vulkan 1.4 / OpenGL ES 3.2 (`220–862 MHz`) |
| Video Hardware Decode | ✅ | Qualcomm Iris V4L2 M2M + VA-API (`msm`): 1080p60 H.264 `6.98×–7.74×`, 4K60 HEVC `5.08×` |
| Video Hardware Encode | ❌ | VPU20 Gen2 non-secure encode requires TZ-owned `venus_sec_non_pixel` ARP SMMU context; safely disabled |
| Audio & DP Audio | ✅ | Dual CS35L45A with persistent `persist` factory calibration, WCD938x mic (`1033×` SNR), USB-C DP audio |
| Dual X-Axis Haptics | ✅ | Dual AW86927 8V auto-braking SRAM waveforms, BEMF F0 calibration, 24 kHz stereo PCM RTP |
| Triple Cameras & AF | ✅ | 13MP/8MP/2MP 30 fps (`libcamera` GPU SoftISP AWB/CCM), `0.21–0.26 s` hot switch, GT9768 VCM AF & V4L2 flash |
| Power & USB-C | ✅ | Short-edge PD PPS (`+24.1 W` net) + `0 mA` PMIC bypass; long-edge 10 Gbps dock + DisplayPort Alt-Mode |
| Storage & Memory Bus | ✅ | UFS 3.1 (`1,889 / 1,280 MB/s`, auto WriteBooster, quiesce fix) + dual `qcom-bwmon` DDR/LLCC scaling |
| Wi-Fi 6E / BT 5.3 / Sensors | ✅ | `869 Mbps` Wi-Fi 6E, BT 5.3, all 5 SLPI sensors + 500 ms debounced auto-rotate, Hall cover, 8 thermistors, TRNG |
| Active Stylus (`NT36523N`) | 🟡 | Driver implemented (`0x7b 0x01`, 4096 pressure, ±60° tilt, hover, 2 side buttons); pending physical pen test |

---

## Repository Layout

```text
├── arch/arm64/boot/dts/qcom/
│   └── sm8475-lenovo-asphalt.dts   # Final device tree snapshot for direct browsing
├── assets/                         # Framed Legion Y700 (2023) screenshots (en/ and zh/)
├── configs/
│   └── y700-asphalt.fragment       # Kconfig fragment merged over upstream sm8475.config
├── patches/
│   ├── kernel/                     # 8 clean subsystem patches + series (against 6c58ad812979)
│   └── userspace/                  # Companion patches for PipeWire, iio-sensor-proxy, AudioReach, libcamera
├── scripts/
│   ├── apply-patches.sh            # Validates and applies patches/kernel/series
│   └── build-kernel.sh             # Reproducible ARM64 Image, DTB, and modules build script
├── docs/
│   ├── HARDWARE-STATUS.md          # Complete hardware matrix & silicon boundaries
│   ├── BENCHMARKS.md               # Verified y700-bench performance & power data
│   ├── MANUAL-INSTALL.md           # Step-by-step DIY bring-up guide (English)
│   └── MANUAL-INSTALL.zh-CN.md     # Step-by-step DIY bring-up guide (简体中文)
├── LICENSE                         # Linux kernel GPL-2.0 license
├── LICENSING.md                    # Open-source scope & commercial/anti-resale policy
└── LICENSING.zh-CN.md              # 开源许可与商业/防倒卖说明
```

---

## Building the Kernel from Source

### Prerequisites

- Linux x86_64 or ARM64 build host with `git`, `make`, `bc`, `bison`, `flex`, `libssl-dev`, `libelf-dev`, `gcc-aarch64-linux-gnu`
- Unlocked Lenovo Legion Y700 (2023 / `TB320FC`) Bootloader (`fastboot getvar unlocked` → `yes`)

### 1. Build `Image`, `sm8475-lenovo-asphalt.dtb`, and Modules

`scripts/build-kernel.sh` fetches the pinned upstream base ([`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline) @ `6c58ad81297913ccb911dca5934354051d3ae483`), applies `patches/kernel/series`, merges `configs/y700-asphalt.fragment` onto `arch/arm64/configs/sm8475.config`, and writes artifacts to `./out/`:

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

Build outputs:

- `out/Image` — uncompressed ARM64 Linux kernel
- `out/sm8475-lenovo-asphalt.dtb` — compiled device tree blob
- `out/modules/lib/modules/<kernelrelease>/` — stripped loadable kernel modules
- `out/SHA256SUMS.txt` — artifact checksums

### 2. Building a Complete Bootable OS (DIY Guide)

This repository provides the open-source kernel, device tree, and upstream userspace patches only. For full step-by-step instructions—including exact `/lib/firmware/` extraction paths from your own tablet, ARM64 Ubuntu 26.04 `debootstrap` setup, applying `patches/userspace/`, UFS `PARTLABEL=ubuntu` partitioning, Android Boot Header v4 `mkbootimg` packing (`≤ 48.9 MiB`), and non-destructive `fastboot boot` testing—see **[docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)** ([中文版](docs/MANUAL-INSTALL.zh-CN.md)).

---

## Companion Tools, Progress & Guides

- **Free Browser WebUSB Pre-Flight Check** (read-only local check for real hardware model, bootloader unlock, A/B slot, and battery threshold): [tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)
- **Live Development Progress, Benchmarks & Changelog**: [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/) ([中文版](https://rom.codecodev.com/y700-ubuntu/))
- **Hardware Bring-Up & Multi-Boot Recovery Guides**: [Hardware Deep-Dive](https://codecodev.com/en/guides/y700-ubuntu-hardware/) · [Multi-Boot & Unbrick Guide](https://codecodev.com/en/guides/y700-multiboot/)

- **Sponsor & Early-Bird Flasher Updates (Afdian)**: [ifdian.net/a/codecodev](https://ifdian.net/a/codecodev)

If you prefer not to cross-compile the kernel, assemble a desktop rootfs, and manually repartition UFS, a turnkey package and visual WebUSB auto-partition flasher (built directly from this kernel tree) are in active development on [codecodev.com](https://codecodev.com/en/y700-ubuntu/) with early-bird access and ongoing project sponsorship on [Afdian](https://ifdian.net/a/codecodev).

---

## Credits & License

- Kernel patches, device tree, and build scripts are licensed under **GPL-2.0** (see [LICENSE](LICENSE)). Companion userspace patches follow their respective upstream licenses (see [patches/userspace/README.md](patches/userspace/README.md)).
- For full component attribution, vendor firmware boundaries, and the commercial / anti-resale policy covering separately published companion tooling and turnkey distributions, see **[LICENSING.md](LICENSING.md)** ([中文版](LICENSING.zh-CN.md)).
- Upstream gratitude: [`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline), the `linux-msm` / Qualcomm mainline community, Linaro `audioreach-topology`, `libcamera`, `PipeWire`, and `iio-sensor-proxy`.
- Independent community project; not affiliated with Lenovo or Qualcomm.
