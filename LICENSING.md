# Licensing, Attribution & Firmware

English | [简体中文](LICENSING.zh-CN.md)

## 1. Open-Source Components in This Repository

All source files, patches, configs, and scripts in this repository are distributed under their respective open-source licenses with original copyright notices and SPDX identifiers preserved. Refer to individual source files when in doubt.

| Path / Component | License | Notes |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` | `GPL-2.0-only` | Linux kernel device tree (see [LICENSE](LICENSE)) |
| `patches/kernel/*` | `GPL-2.0` (plus per-file SPDX dual licenses where marked) | 10 subsystem kernel patches against vanilla Linux 7.3.11 |
| `configs/y700-asphalt.defconfig`, `configs/y700-asphalt.fragment` | `GPL-2.0` | Kernel defconfig and Kconfig fragment |
| `scripts/apply-patches.sh`, `scripts/build-kernel.sh` | `GPL-2.0` | Patch helper and cross-build script |
| `patches/userspace/0001-pipewire-*` | `MIT` | Upstream PipeWire license |
| `patches/userspace/0002-*`, `0003-*` | `GPL-3.0` | Upstream `iio-sensor-proxy` license |
| `patches/userspace/0004-audioreach-*` | `BSD-3-Clause` | Upstream Linaro `audioreach-topology` license |
| `patches/userspace/0005-libcamera-*` | `LGPL-2.1-or-later` | Upstream `libcamera` license |
| `patches/userspace/0006-libva-v4l2-*` | `MIT` | Upstream `qcom-va-driver` (`libva-v4l2`) license |

## 2. Proprietary Vendor Firmware & Per-Device Calibration

Proprietary firmware from Qualcomm, Lenovo, Cirrus Logic, Novatek, or other hardware vendors (Wi-Fi, Bluetooth, ADSP/CDSP/SLPI, GPU ZAP, VPU20, touch firmware) and per-unit `persist` speaker factory calibration are **not** redistributed here. Extract them locally from your own tablet's partitions (see [docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)).

## 3. Software Maintained Outside This Repository

The desktop control center, background daemons, multi-OS launcher, and flashing tooling shown on [codecodev.com](https://codecodev.com/en/y700-ubuntu/) are maintained separately outside this repository and carry their own release terms where distributed.

Nothing outside this repository adds restrictions to or modifies the open-source rights granted by the licenses listed in Section 1 for files inside this repository.

## 4. Disclaimer

Independent personal project; not affiliated with Lenovo or Qualcomm. All trademarks belong to their respective owners. Software is provided **"AS IS"**, without warranty of any kind.
