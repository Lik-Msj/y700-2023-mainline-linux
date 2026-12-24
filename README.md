# Mainline Linux 7.3.11 for Lenovo Legion Y700 (2023 / `TB320FC`)

English | [简体中文](README.zh-CN.md)

[![Kernel](https://img.shields.io/badge/Linux-7.3.11-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![Hardware Checks](https://img.shields.io/badge/Self--Test-25%2F25%20Passing-2ea043.svg)](docs/HARDWARE-STATUS.md)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

Clean mainline **Linux `7.3.11`** device tree, 10 subsystem kernel patches (including clean-room `2 MiB no-map` Static Secure ARP VPU20 hardware encoding, PMK8350 hardware writable RTC via `sdam_2@0x74`, `30/60/120/144 Hz` panel modes, Adreno 730 `900 MHz` + UBWC/GMU fixes, and UFS `850 MHz` Turbo), verified kernel defconfig, 6 upstream userspace patches, and reproducible cross-build scripts for the **Lenovo Legion Y700 2nd Gen (2023)** (`TB320FC` / codename `asphalt` / Qualcomm Snapdragon 8+ Gen 1 `SM8475`).

Maintained by the author of [codecodev.com](https://codecodev.com/en/y700-ubuntu/).

<p align="center">
  <img src="assets/en/hero-desktop.jpg" alt="Lenovo Legion Y700 (2023) running Ubuntu 26.04.1 LTS on mainline Linux 7.3.11" width="960">
</p>

---

## Important Note: Scope of This Open-Source Kernel Repository

> [!IMPORTANT]
> **Compiling this open-source kernel repository alone will NOT reproduce the complete desktop experience, hardware workflows, or showcase results demonstrated on our website.**
>
> Due to **copyright, vendor firmware licensing boundaries, and security/redistribution constraints**, we can only publish the clean open-source mainline kernel patches, device tree, and selected upstream fixes in this GitHub repository—we cannot redistribute proprietary vendor firmware, full system images, or the tightly coupled system integration stack here.
>
> If you would like to learn more about our complete Linux system engineering work, live demos, architecture notes, and progress log, please visit **[codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)**.

---

## Beyond Stock Android: Linux-Exclusive Capabilities We Built & Verified

Rather than treating mainline Linux as a minimal "it boots" experiment, we engineered a dedicated Linux edition for the Legion Y700 (2023) that introduces **capabilities not even available on stock Android / ZUI**, all verified directly on physical `TB320FC` hardware:

### Capabilities Even Stock Android Does Not Have

| Capability | Stock Android (ZUI) | Our Y700 Linux Edition (Live-Verified) |
|---|---|---|
| **Short-Edge USB-C Gamepad Support (GameSir G8 / X2 Pro)** | Short-edge `SC2150` TCPC `VCONN` firmware bug causes pass-through controllers to flash/disconnect every 2.5 ms unless jump-started with a power bank | **Pure-software root-cause fix (`TLMM GPIO 88` mux + `GPIO 28/29` fingerprint-guarded hold)**: clamp GameSir G8 or X2 Pro directly into the short-edge port with zero jump-start, while keeping long-edge `0 mA` bypass charging simultaneously ([deep-dive](docs/SHORT-EDGE-USB-AND-G8-FIX.md)) |
| **Granular Hardware Bypass & Charge Limits** | Basic fixed charge-separation mode | **PMIC `inhibit-charge` (`0 mA` battery current)** + custom **`60% / 80% / 100%`** ceilings + active **`force-discharge`** fallback above ceiling + **1-tap Gaming Mode** (`Beast + 144 Hz + Bypass + Vivid`, auto-restoring on exit) + **1-tap Anti-Sleep** |
| **Native `30 Hz` Ultra-Low-Refresh + Full 4-Step Control** | Fixed 60 / 120 / 144 Hz presets | Hardware panel timing extended to **`30 / 60 / 120 / 144 Hz`** live switching directly from GNOME Quick Settings and GTK4 Hardware Control Center |
| **Hardware DPU 3×3 Color Matrix & Acoustic Auto-Flip** | Software/preset display modes | Zero-overhead **Qualcomm MSM DPU 3×3 hardware CTM** (`Standard / Vivid / Eyecare / Cinema` at 144 Hz) + **automatic stereo speaker L/R channel mirror on 180° landscape flip** + dual X-axis `AW86927` **BEMF F0 self-calibration & left/right tactile balance** |
| **Full Desktop Workstation + Native PC Gaming + 2.5K 144 Hz Touch Second Monitor** | Mobile sandbox only | Native **Ubuntu 26.04.1 LTS ARM64**, native ARM64 VS Code / Docker / toolchains, **Steam + Proton + FEX-Emu Turnip Vulkan Thunking** (*Sekiro* `35–42 FPS`), and turnkey **2.5K 144 Hz touch portable monitor** (`y700-monitor`) |
| **Open-Standard Hardware Pipeline Access** | Locked inside vendor HALs | **Clean-room VPU20 H.264/HEVC hardware encode** (up to `246.9 FPS` 1080p / `79.1 FPS` 4K HEVC), **hardware writable PMK8350 SDAM RTC** (`0.21s` cold-boot wall clock), **SLPI 6-axis Gyroscope Cemuhook DSU (`50.3 Hz`, 5s idle zero-power)**, and **Hexagon 790 CDSP FastRPC channel (`8 MiB VTCM`)** |

### What Is Open-Sourced Here vs. Full System Engineering

| Layer | Open-Source Kernel Base (This Repository) | Complete Y700 Linux System Work ([codecodev.com](https://codecodev.com/en/y700-ubuntu/)) |
|---|---|---|
| **Kernel & Drivers** | Official Linux `7.3.11` + 10 clean subsystem patches (`iris_secure_arp.c`, PMK8350 `sdam_2@0x74` RTC, 30–144 Hz panel, Adreno 730 `900 MHz` + UBWC/GMU fixes, UFS `850 MHz` Turbo, USB wakeup), DTS & build script | Built directly from this open kernel tree, with full hardware matrices, benchmarks, and engineering writeups |
| **Hardware Orchestration & Desktop UX** | Kernel sysfs / DPU / PMIC / DSP interfaces, [short-edge USB-C & G8 notes](docs/SHORT-EDGE-USB-AND-G8-FIX.md), [VPU20 & SDAM RTC deep-dive](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.md), [tuning notes](docs/TUNING-NOTES.md) | Native GTK4 Hardware Control Center (`y700-control`), GNOME 50 Quick Settings tiles (`30/60/120/144 Hz`, `0 mA` bypass, DPU color, EQ, anti-sleep), auto-flip speakers, spatial haptics, short-edge G8 auto-rescue, and zero-`TU_DEBUG=flushall` full-speed Turnip desktop |
| **Media, Sensors & Input** | `patches/userspace/` (6 upstream patches incl. 8K30 browser VA-API fast path) | Native GTK4 triple-camera app with `● HW` VPU20 hardware encode indicator (`y700-camera`), SLPI 6-axis Gyroscope DSU daemon (`50.3 Hz`), frosted OSK (`?123` symbols) + zero-translation ARM64 WeType input method |
| **Gaming & Multi-Boot** | Manual DIY bring-up steps ([docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)) | Pre-tuned Steam + FEX-Emu Turnip Thunking + enlarged 10 Hz SteamOS HUD, `CodeBoot` multi-OS launcher, and free browser [WebUSB Pre-Flight Check](https://tool.codecodev.com/adb/#preflight) |

### On-Device Showcase (Visit codecodev.com for Full Live Recordings)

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
        <img src="assets/en/control-center.jpg" alt="Y700 Control Center — 30/60/120/144Hz, Performance Profiles & Hardware Bypass">
      </a><br>
      <sub><b>GNOME 50 Quick Tiles &amp; Native GTK4 Control Center</b><br>Live 30–144 Hz, 0 mA PMIC hardware bypass, DPU color &amp; audio EQ</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/vscode-144hz.jpg" alt="Native ARM64 VS Code editing mainline DTS on Legion Y700">
      </a><br>
      <sub><b>Native ARM64 VS Code &amp; Linux Workstation</b><br>Editing <code>sm8475-lenovo-asphalt.dts</code> directly on-device at 144 Hz</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/demos/3d-deep-sleep.jpg" alt="Adreno 730 3D acceleration and SM8475 s2idle deep-sleep telemetry">
      </a><br>
      <sub><b>Adreno 730 900 MHz Acceleration &amp; Deep-Sleep AOP</b><br>Real <code>s2idle</code> residency <code>AOSD/CXSD ~80–82%</code> (~<code>1.3%/h</code> standby)</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://codecodev.com/en/y700-ubuntu/#showcase">
        <img src="assets/en/steam-gaming.jpg" alt="Steam Big Picture on Legion Y700 (2023) ARM64 Linux">
      </a><br>
      <sub><b>Steam Big Picture &amp; Full System Overview</b><br><a href="https://codecodev.com/en/y700-ubuntu/#showcase">Explore full demos &amp; progress on codecodev.com →</a></sub>
    </td>
  </tr>
</table>

---

## Hardware Support Summary (Verified on Linux `7.3.11`)

Verified directly on physical `TB320FC` hardware running **Linux `7.3.11`** + Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland, Mesa 26.2.4 Turnip). See [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) and [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for full measurements.

| Area | Status | Verified Result |
|---|---|---|
| Display & Touch | ✅ | 2560×1600 live **`30 / 60 / 120 / 144 Hz`** + TDDI sync, hardware CABC/HBM, DPU 3×3 color matrix |
| Video Hardware Encode (VPU20) | ✅ | **Clean-room `2 MiB no-map` Static Secure ARP (`iris_secure_arp.c`)** keeping `&iris` `dma-coherent`: 1080p H.264 **`149 FPS`**, 1080p HEVC **`242 FPS`**, 4K HEVC **`79.1 FPS`**, VA-API HEVC **`246.9 FPS`**, 10/10 reuse & post-`s2idle` PASS ([deep-dive](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Video Hardware Decode (Iris) | ✅ | 100 Mbps 4K60 HEVC `0` drops (`107 fps` headless) & Brave 144 Hz browser **8K30 8-bit/10-bit HEVC `30.0 FPS` `0` drops** (`patches/userspace/0006`); *no silicon AV1 hardware codec* |
| Hardware Writable RTC | ✅ | **PMK8350 `sdam_2@0x74` `rtc_offset`**: survives cold reboot & 10s hard reset, restores accurate 2026 wall clock at kernel `t=0.21s` + `rtcwake` alarm ([deep-dive](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| GPU (Adreno 730) | ✅ | Mesa 26.2.4 Turnip Vulkan 1.4 / GLES 3.2 unlocked to **`900 MHz` (`TURBO_L1`)**, global `TU_DEBUG=flushall` removed with zero GTK4 text artifacts (`+31.8%` GLES score, `2.5×` geometry upload, `+16.5%` Turnip Vulkan `[build]`), UBWC & GMU HFI/deadlock fixes |
| UFS 3.1 Storage & Bus | ✅ | **`850 MHz` Turbo OPP** (`1,407–1,619 MB/s` cold seq read, `474–798 MB/s` direct write, `s2idle` SHA-256 verified) + dual `qcom-bwmon` DDR/LLCC scaling |
| Deep Sleep (`s2idle`) & Wake | ✅ | Sub-7 ms wake; `~80–82%` `AOSD/CXSD/DDR` AOP residency, `CDSP 100%`, `SLPI 99.9%`; `wl2864c`/`fsa4480` sleep PM + **USB plug-in wakeup (`qcom_battmgr`)** |
| Audio & Dual X-Axis Haptics | ✅ | Dual CS35L45A persistent `persist` factory calibration, WCD938x mic (`1033×` SNR), USB-C DP audio; dual AW86927 8V SRAM, BEMF F0 calibration, 24 kHz stereo RTP |
| Triple Cameras, AF & Flash | ✅ | 13MP/8MP/2MP 30 fps (`libcamera` GPU SoftISP AWB/CCM), `0.21–0.26 s` hot switch, GT9768 VCM AF, V4L2 flash, `y700-camera` `● HW` VPU20 encode |
| Power & Dual USB-C | ✅ | Short-edge PD PPS (`+24.1 W` net), `0 mA` PMIC bypass, **480 Mbps short-edge USB 2.0 (`GPIO 88`) + jump-start-free GameSir G8 fix** ([deep-dive](docs/SHORT-EDGE-USB-AND-G8-FIX.md)); long-edge 10 Gbps dock + DP Alt-Mode |
| Wi-Fi 6E / BT 5.3 / SLPI / CDSP | ✅ | `869 Mbps` Wi-Fi 6E, BT 5.3, 5 SLPI sensors + **`50.3 Hz` 6-axis Gyroscope DSU daemon** (5s idle zero-power), **Hexagon 790 CDSP FastRPC channel** (`8 MiB VTCM`, live `fastrpc_shell_3` User PD), Hall cover, 8 thermistors, TRNG |
| Active Stylus (`NT36523N`) | 🟡 | Driver implemented (`0x7b 0x01`, 4096 pressure, ±60° tilt, hover, 2 side buttons); pending physical pen test |

---

## Repository Layout

```text
├── arch/arm64/boot/dts/qcom/
│   └── sm8475-lenovo-asphalt.dts   # Final Linux 7.3.11 device tree snapshot
├── assets/
│   ├── en/ & zh/                   # Framed Legion Y700 (2023) desktop screenshots
│   └── demos/                      # Framed on-device demo stills
├── configs/
│   ├── y700-asphalt.defconfig      # Verified Linux 7.3.11 savedefconfig
│   └── y700-asphalt.fragment       # Reference Kconfig feature fragment
├── patches/
│   ├── kernel/                     # 10 clean subsystem patches + series (against vanilla Linux 7.3.11)
│   └── userspace/                  # 6 companion upstream patches (PipeWire, iio-sensor-proxy, AudioReach, libcamera, libva-v4l2)
├── scripts/
│   ├── apply-patches.sh            # Validates and applies patches/kernel/series
│   └── build-kernel.sh             # Reproducible ARM64 Image, DTB, and modules build on official Linux 7.3.11
├── docs/
│   ├── HARDWARE-STATUS.md                  # Complete hardware matrix & silicon boundaries
│   ├── BENCHMARKS.md                       # Verified performance & A/B comparison data
│   ├── VPU20-HW-ENCODE-AND-SDAM-RTC.md     # Clean-room 2 MiB no-map Secure ARP & PMK8350 SDAM RTC (EN)
│   ├── VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md # 自研 VPU20 硬件编码与 PMK8350 硬件可写 RTC 详解（中文）
│   ├── SHORT-EDGE-USB-AND-G8-FIX.md        # Short-edge GPIO 88 mux & SC2150/GameSir G8 fix (EN)
│   ├── SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md  # 短边 GPIO 88 数据开关与小鸡 G8 免搭电根治详解（中文）
│   ├── TUNING-NOTES.md / .zh-CN.md         # Desktop, media & gaming low-level tuning notes
│   └── MANUAL-INSTALL.md / .zh-CN.md       # Step-by-step DIY bring-up guide
├── LICENSE                         # Linux kernel GPL-2.0 license
└── LICENSING.md / .zh-CN.md        # Open-source scope & redistribution policy
```

---

## Building the Kernel from Source

### Prerequisites

- Linux x86_64 or ARM64 build host with `curl`, `tar`, `xz`, `git`, `make`, `bc`, `bison`, `flex`, `libssl-dev`, `libelf-dev`, `gcc-aarch64-linux-gnu`
- Unlocked Lenovo Legion Y700 (2023 / `TB320FC`) Bootloader (`fastboot getvar unlocked` → `yes`)

### 1. Build `Image`, `sm8475-lenovo-asphalt.dtb`, and Modules

`scripts/build-kernel.sh` downloads official `kernel.org` **Linux `7.3.11`** (verifying SHA-256), applies `patches/kernel/series`, configures from `configs/y700-asphalt.defconfig`, and writes build artifacts to `./out/`:

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

Build outputs:

- `out/Image` — uncompressed ARM64 Linux `7.3.11` kernel
- `out/sm8475-lenovo-asphalt.dtb` — compiled device tree blob
- `out/modules/lib/modules/<kernelrelease>/` — stripped loadable kernel modules
- `out/SHA256SUMS.txt` — artifact checksums

### 2. Building a Complete Bootable OS (DIY Guide)

Because copyright and security boundaries prevent redistributing vendor firmware or pre-built rootfs images in this repository, DIY builders must extract firmware from their own tablet and assemble the userspace stack. See **[docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)** ([中文版](docs/MANUAL-INSTALL.zh-CN.md)) and **[docs/TUNING-NOTES.md](docs/TUNING-NOTES.md)** for full bring-up details.

---

## Website, Technical Guides & Progress

- **Project Overview, Live Demos & Progress Log**: [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/) ([中文版](https://rom.codecodev.com/y700-ubuntu/))
- **Free Browser WebUSB Pre-Flight Check** (100% local read-only hardware/BL check): [tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)
- **Technical Deep-Dives**: [VPU20 Hardware Encode & PMK8350 Writable RTC](https://codecodev.com/en/guides/y700-vpu20-encode-and-rtc/) · [Short-Edge USB-C & GameSir G8 Fix](https://codecodev.com/en/guides/y700-short-edge-usb-g8/) · [Hardware Parity Deep-Dive](https://codecodev.com/en/guides/y700-ubuntu-hardware/) · [Multi-Boot & Unbrick Guide](https://codecodev.com/en/guides/y700-multiboot/)

---

## Credits & License

- Kernel patches, device tree, and build scripts are licensed under **GPL-2.0** (see [LICENSE](LICENSE)). Companion userspace patches follow their respective upstream licenses (see [patches/userspace/README.md](patches/userspace/README.md)).
- For full component attribution and vendor firmware / redistribution boundaries, see **[LICENSING.md](LICENSING.md)** ([中文版](LICENSING.zh-CN.md)).
- Upstream gratitude: [`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline), the `linux-msm` / Qualcomm mainline community, Linaro `audioreach-topology`, `libcamera`, `PipeWire`, and `iio-sensor-proxy`.
- Independent community project; not affiliated with Lenovo or Qualcomm.
