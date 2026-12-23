# Licensing, Attribution & Commercial Policy

English | [简体中文](LICENSING.zh-CN.md)

## 1. Open-Source Components in This Repository

Everything in this repository is freely available for personal use, study, building from source, and community contribution under its respective open-source license:

| Path / Component | License | Notes |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` | `GPL-2.0` | Linux kernel device tree (see [LICENSE](LICENSE)) |
| `patches/kernel/*` & `configs/y700-asphalt.fragment` | `GPL-2.0` | Linux kernel subsystem patches and Kconfig fragment |
| `scripts/apply-patches.sh`, `scripts/build-kernel.sh` | `GPL-2.0` | Reproducible kernel build and patch helpers |
| `patches/userspace/0001-pipewire-*` | `MIT` | Upstream PipeWire license |
| `patches/userspace/0002-*`, `0003-*` | `GPL-3.0` | Upstream `iio-sensor-proxy` license |
| `patches/userspace/0004-audioreach-*` | `BSD-3-Clause` | Upstream Linaro `audioreach-topology` license |
| `patches/userspace/0005-libcamera-*` | `LGPL-2.1` | Upstream `libcamera` license |

Original attribution, copyright notices, and upstream commit provenance are preserved across all files.

---

## 2. Proprietary Vendor Firmware (Excluded)

Proprietary binary firmware from Qualcomm, Lenovo, Cirrus Logic, Novatek, or other hardware vendors (including Wi-Fi, Bluetooth, DSP images, touch firmware, and per-device `persist` calibration data) is **not** redistributed in this repository. Users must extract those files locally from their own legally owned device partitions (see [docs/MANUAL-INSTALL.md](docs/MANUAL-INSTALL.md)).

---

## 3. Commercial & Anti-Resale Policy (Independent Companion Tooling)

In addition to this open-source kernel repository, CodeCodeV independently develops original companion software and turnkey distributions published via [codecodev.com](https://codecodev.com/en/y700-ubuntu/) and [Afdian](https://ifdian.net/a/codecodev) (such as the visual WebUSB auto-partition flasher, independent multi-boot tooling, desktop companion utilities, and pre-built turnkey packages).

For those independent original companion works (not distributed under GPL in this repository):

- **Allowed**: Personal non-commercial use and non-commercial community discussion.
- **Prior Written Authorization Required**: Commercial resale or redistribution, paid device-flashing services, selling devices pre-installed with CodeCodeV turnkey packages/tooling, and reselling or sharing paid access codes.

> [!IMPORTANT]
> **No Restriction on Open-Source Rights:** This commercial policy applies **only** to independent original companion works published separately by CodeCodeV. It does **not** modify, narrow, or add restrictions to any rights granted under `GPL-2.0`, `LGPL-2.1`, `GPL-3.0`, `MIT`, or `BSD-3-Clause` for any file in this repository.

---

## 4. Disclaimer

This is an independent community research project and is not affiliated with, endorsed by, or sponsored by Lenovo Group Limited or Qualcomm Incorporated. All trademarks belong to their respective owners. Software is provided **"AS IS"** without warranty of any kind.
