# Mainline Linux 7.3 for Lenovo Legion Y700 (2023 / `TB320FC`)

English | [简体中文](README.zh-CN.md)

[![Kernel](https://img.shields.io/badge/Linux-7.3--rc3-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![Hardware Checks](https://img.shields.io/badge/Self--Test-25%2F25%20Passing-2ea043.svg)](docs/HARDWARE-STATUS.md)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

Mainline Linux `7.3` device tree, 11 hardware subsystem kernel patches, kernel configuration fragment, 6 companion upstream userspace patches, low-level tuning notes, and reproducible cross-build scripts for the **Lenovo Legion Y700 2nd Gen (2023)** (`TB320FC` / codename `asphalt` / Qualcomm Snapdragon 8+ Gen 1 `SM8475`).

Maintained by the author of [codecodev.com](https://codecodev.com/en/y700-ubuntu/).

<p align="center">
  <img src="assets/en/hero-desktop.jpg" alt="Lenovo Legion Y700 (2023) running Ubuntu 26.04.1 LTS on mainline Linux 7.3.0-rc3" width="960">
</p>

---

## Beyond the Kernel: Extensive System Customizations & Live Demos

This GitHub repository open-sources the **reproducible mainline Linux 7.3 kernel, device tree, and upstream companion patches** so developers and advanced Linux users can build and inspect the full hardware stack from source (see [docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)).

On top of this open-source kernel foundation, we have built **extensive tablet-focused system and desktop customizations** for everyday usability, PC gaming, media decode, and touch ergonomics. If you would like to explore the full customized build, watch all 6 real-time on-device video demos, or follow the turnkey release and visual WebUSB flasher, visit **[codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)**:

| Layer | Open-Source Base (This Repository) | Full Customized Experience ([codecodev.com](https://codecodev.com/en/y700-ubuntu/)) |
|---|---|---|
| **Kernel & Drivers** | Full `sm8475-lenovo-asphalt.dts`, 11 kernel patches (including Adreno 730 UBWC & GMU HFI/deadlock fixes), 6 upstream userspace patches (incl. 8K30 browser VA-API optimization), and cross-build scripts | Built directly from this open kernel tree with ongoing hardware benchmarks and troubleshooting guides |
| **Hardware Control & Desktop UX** | Sysfs / DPU / PMIC / DSP interfaces, [short-edge USB-C & GameSir G8 reverse-engineering notes](docs/SHORT-EDGE-USB-AND-G8-FIX.md), and [low-level tuning notes](docs/TUNING-NOTES.md) | Native GTK4 Hardware Control Center (`y700-control`), custom GNOME 50 Quick Settings tiles (60/120/144 Hz switching, `0 mA` PMIC bypass, DPU color profiles, CS35L45A acoustic EQ, dual X-axis haptic calibration), 144 Hz anti-flicker, and automatic **short-edge USB 2.0 mux (`GPIO 88`) + GameSir G8 jump-start-free auto-rescue** |
| **PC Gaming & Graphics** | Adreno 730 Turnip baseline and tuning notes | Pre-tuned ARM64 Steam + FEX-Emu native Turnip Vulkan Thunking, big-core scheduling, and custom large-font 10 Hz SteamOS HUD (*Sekiro* sustained `35–42 FPS` on device) |
| **Touch Input & Native Apps** | Minimal DIY Ubuntu 26.04 bring-up steps | Frosted glass OSK + zero-translation native ARM64 WeType input method (Shuangpin & voice), native GTK4 triple-camera touch app (`y700-camera`), Waydroid container, and ARM64 dev environment |
| **Multi-Boot & Flashing** | Manual partitioning and `fastboot` bring-up guide | Standalone `CodeBoot` multi-OS launcher, free browser [WebUSB Pre-Flight Check](https://tool.codecodev.com/adb/#preflight), and visual WebUSB auto-partition flasher in active development |

### On-Device Showcase (Click Any Tablet to Watch All 6 Videos on codecodev.com)

<table>
  <tr>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/sekiro.jpg" alt="Sekiro running at 35-42 FPS on Legion Y700 Ubuntu with SteamOS HUD">
      </a><br>
      <sub><b>Sekiro 35–42 FPS Live Gameplay · Custom SteamOS HUD</b><br>ARM64 Mesa Turnip Vulkan Thunking + 10 Hz enlarged HUD</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/4k60-hevc.jpg" alt="100 Mbps 4K 60fps HEVC hardware decode via Qualcomm Iris VA-API">
      </a><br>
      <sub><b>100 Mbps 4K 60fps HEVC Zero-Drop Hardware Decode</b><br>Jellyfin 100 Mbps (114 Mbps peak) · <code>HW: vaapi</code> · 144 Hz</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/en/control-center.jpg" alt="Y700 Control Center — 144Hz, Performance Profiles & Hardware Bypass">
      </a><br>
      <sub><b>GNOME 50 Quick Tiles &amp; Native GTK4 Control Center</b><br>Live 144 Hz, 0 mA PMIC hardware bypass, DPU color &amp; audio EQ</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/vscode-144hz.jpg" alt="Native ARM64 VS Code editing mainline DTS with 144Hz zero-flicker resize">
      </a><br>
      <sub><b>Native ARM64 VS Code DTS Dev &amp; 144 Hz Anti-Flicker</b><br>Editing <code>sm8475-lenovo-asphalt.dts</code> on-device with zero-flicker resize</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/3d-deep-sleep.jpg" alt="Adreno 730 1,322 FPS 3D acceleration and SM8475 s2idle deep-sleep telemetry">
      </a><br>
      <sub><b>Adreno 730 3D Acceleration (1,322 FPS) &amp; Deep-Sleep AOP</b><br>Real <code>s2idle</code> residency <code>AOSD/CXSD 82%</code> (~<code>1.3%/h</code> standby)</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/en/steam-gaming.jpg" alt="Steam Big Picture on Legion Y700 (2023) ARM64 Linux">
      </a><br>
      <sub><b>Steam Big Picture &amp; Frosted Touch Input Stack</b><br><a href="https://codecodev.com/en/y700-ubuntu/#showcase">Watch all 6 full on-device videos on codecodev.com →</a></sub>
    </td>
  </tr>
</table>

---

## Hardware Support Summary

Verified on physical `TB320FC` hardware running Linux `7.3.0-rc3` + Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland) with **25/25** cold-boot and `s2idle` sleep/wake self-tests passing, zero failed systemd units, zero kernel `WARN` taints, and zero UFS errors. See [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) and [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for complete details.

| Area | Status | Highlight |
|---|---|---|
| Display & Touch | ✅ | 2560×1600 live 60 / 120 / 144 Hz + TDDI sync, hardware CABC/HBM, DPU 3×3 color matrix |
| Deep Sleep (`s2idle`) | ✅ | Sub-7 ms wake; `82.2%` `CXSD`/`AOSD` AOP deep-sleep residency (~`1.3%/h` standby), `wl2864c`/`fsa4480` sleep PM |
| GPU (Adreno 730) | ✅ | Mesa 26.2.4 Turnip Vulkan 1.4 / OpenGL ES 3.2 (`220–862 MHz`, peak scene `1,322 FPS`), A730 UBWC `SP_NC_MODE_CNTL` restore & GMU HFI/SMMU deadlock fixes |
| Video Hardware Decode | ✅ | Qualcomm Iris V4L2 M2M + VA-API (`msm`): 100 Mbps 4K60 HEVC `0` drops (`107 fps` headless) & Brave 144 Hz browser **8K30 8-bit/10-bit HEVC `30.0 FPS` `0` drops** (`libva-v4l2` patch `0006`) |
| Video Hardware Encode | ❌ | VPU20 Gen2 non-secure encode requires TZ-owned `venus_sec_non_pixel` ARP SMMU context; safely disabled |
| Audio & DP Audio | ✅ | Dual CS35L45A with persistent `persist` factory calibration, WCD938x mic (`1033×` SNR), USB-C DP audio |
| Dual X-Axis Haptics | ✅ | Dual AW86927 8V auto-braking SRAM waveforms, BEMF F0 calibration, 24 kHz stereo PCM RTP |
| Triple Cameras & AF | ✅ | 13MP/8MP/2MP 30 fps (`libcamera` GPU SoftISP AWB/CCM), `0.21–0.26 s` hot switch, GT9768 VCM AF & V4L2 flash |
| Power & USB-C | ✅ | Short-edge PD PPS (`+24.1 W` net), `0 mA` PMIC bypass, **480 Mbps short-edge USB 2.0 (`TLMM GPIO 88`) + jump-start-free GameSir G8 fix** ([deep-dive](docs/SHORT-EDGE-USB-AND-G8-FIX.md)); long-edge 10 Gbps dock + DP Alt-Mode |
| Storage & Memory Bus | ✅ | UFS 3.1 (`1,889 / 1,280 MB/s`, auto WriteBooster, quiesce fix) + dual `qcom-bwmon` DDR/LLCC scaling |
| Wi-Fi 6E / BT 5.3 / Sensors | ✅ | `869 Mbps` Wi-Fi 6E, BT 5.3, all 5 SLPI sensors + 500 ms debounced auto-rotate, Hall cover, 8 thermistors, TRNG |
| Active Stylus (`NT36523N`) | 🟡 | Driver implemented (`0x7b 0x01`, 4096 pressure, ±60° tilt, hover, 2 side buttons); pending physical pen test |

---

## Repository Layout

```text
├── arch/arm64/boot/dts/qcom/
│   └── sm8475-lenovo-asphalt.dts   # Final device tree snapshot for direct browsing
├── assets/
│   ├── en/ & zh/                   # Framed Legion Y700 (2023) desktop screenshots
│   └── demos/                      # Framed on-device demo stills (full videos on codecodev.com)
├── configs/
│   └── y700-asphalt.fragment       # Kconfig fragment merged over upstream sm8475.config
├── patches/
│   ├── kernel/                     # 11 clean subsystem patches + series (against 6c58ad812979)
│   └── userspace/                  # Companion patches for PipeWire, iio-sensor-proxy, AudioReach, libcamera, libva-v4l2
├── scripts/
│   ├── apply-patches.sh            # Validates and applies patches/kernel/series
│   └── build-kernel.sh             # Reproducible ARM64 Image, DTB, and modules build script
├── docs/
│   ├── HARDWARE-STATUS.md          # Complete hardware matrix & silicon boundaries
│   ├── BENCHMARKS.md               # Verified y700-bench performance & power data
│   ├── SHORT-EDGE-USB-AND-G8-FIX.md        # Short-edge GPIO 88 mux & SC2150/GameSir G8 fix (EN)
│   ├── SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md  # 短边 GPIO 88 数据开关与小鸡 G8 免搭电根治详解（中文）
│   ├── TUNING-NOTES.md             # 4K60 VA-API / 144Hz anti-flicker / FEX Turnip / s2idle notes
│   ├── TUNING-NOTES.zh-CN.md       # 桌面、影音与游戏底层调优笔记（简体中文）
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

This repository provides the open-source kernel, device tree, and upstream userspace patches only. For full step-by-step instructions—including exact `/lib/firmware/` extraction paths from your own tablet, ARM64 Ubuntu 26.04 `debootstrap` setup, applying `patches/userspace/`, UFS `PARTLABEL=ubuntu` partitioning, Android Boot Header v4 `mkbootimg` packing (`≤ 48.9 MiB`), and non-destructive `fastboot boot` testing—see **[docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)** ([中文版](docs/MANUAL-INSTALL.zh-CN.md)), paired with **[docs/TUNING-NOTES.md](docs/TUNING-NOTES.md)** for media decode and 144 Hz desktop configuration.

---

## Website, Companion Tools & Progress

- **Full Custom Build Overview, 6 Video Demos & Devlog**: [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/) ([中文版](https://rom.codecodev.com/y700-ubuntu/))
- **Free Browser WebUSB Pre-Flight Check** (read-only local check for real hardware model, bootloader unlock, A/B slot, and battery threshold): [tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)
- **Hardware Bring-Up, Short-Edge USB-C & Recovery Guides**: [Hardware Deep-Dive](https://codecodev.com/en/guides/y700-ubuntu-hardware/) · [Short-Edge USB-C & GameSir G8 Fix](https://codecodev.com/en/guides/y700-short-edge-usb-g8/) · [Multi-Boot & Unbrick Guide](https://codecodev.com/en/guides/y700-multiboot/)
- **Sponsor & Early-Bird Flasher Updates (Afdian)**: [ifdian.net/a/codecodev](https://ifdian.net/a/codecodev)

If you prefer not to cross-compile the kernel, assemble a desktop rootfs, and manually repartition UFS, visit [codecodev.com](https://codecodev.com/en/y700-ubuntu/) to explore the full customized desktop experience, watch all on-device recordings, and follow the upcoming standalone multi-boot launcher and visual WebUSB auto-partition flasher.

---

## Credits & License

- Kernel patches, device tree, and build scripts are licensed under **GPL-2.0** (see [LICENSE](LICENSE)). Companion userspace patches follow their respective upstream licenses (see [patches/userspace/README.md](patches/userspace/README.md)).
- For full component attribution, vendor firmware boundaries, and the commercial / anti-resale policy covering separately published companion tooling and turnkey distributions, see **[LICENSING.md](LICENSING.md)** ([中文版](LICENSING.zh-CN.md)).
- Upstream gratitude: [`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline), the `linux-msm` / Qualcomm mainline community, Linaro `audioreach-topology`, `libcamera`, `PipeWire`, and `iio-sensor-proxy`.
- Independent community project; not affiliated with Lenovo or Qualcomm.
