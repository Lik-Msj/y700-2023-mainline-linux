# 许可、归属与固件说明

[English](LICENSING.md) | 简体中文

## 1. 本仓库内的开源文件

本仓库里的源码、补丁、配置和脚本均按各自开源协议开放，保留原有版权声明与 SPDX 标识；具体许可请以对应文件为准。

| 路径 / 组件 | 协议 | 说明 |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` | `GPL-2.0-only` | Y700 二代 Linux 设备树（见 [LICENSE](LICENSE)） |
| `patches/kernel/*` | `GPL-2.0`（及各文件 SPDX 标注的双许可） | 基于官方 Linux 7.3.11 的 10 组内核子系统补丁 |
| `configs/y700-asphalt.defconfig`、`configs/y700-asphalt.fragment` | `GPL-2.0` | 内核配置文件与特性参考 |
| `scripts/apply-patches.sh`、`scripts/build-kernel.sh` | `GPL-2.0` | 补丁合入与交叉编译脚本 |
| `patches/userspace/0001-pipewire-*` | `MIT` | 遵循上游 PipeWire 协议 |
| `patches/userspace/0002-*`、`0003-*` | `GPL-3.0` | 遵循上游 `iio-sensor-proxy` 协议 |
| `patches/userspace/0004-audioreach-*` | `BSD-3-Clause` | 遵循上游 Linaro `audioreach-topology` 协议 |
| `patches/userspace/0005-libcamera-*` | `LGPL-2.1-or-later` | 遵循上游 `libcamera` 协议 |
| `patches/userspace/0006-libva-v4l2-*` | `MIT` | 遵循上游 `qcom-va-driver`（`libva-v4l2`）协议 |

## 2. 厂商闭源固件与单机校准数据

高通、联想、Cirrus Logic、Novatek 等厂商的闭源固件（Wi-Fi、蓝牙、ADSP/CDSP/SLPI、GPU ZAP、VPU20、触控固件）以及每台平板独有的 `persist` 扬声器出厂校准数据，**都不随本仓库分发**。安装时请从自己合法拥有的平板分区提取，路径对照见 [docs/MANUAL-INSTALL.zh-CN.md](docs/MANUAL-INSTALL.zh-CN.md)。

## 3. 本仓库之外的桌面层与工具

官网演示里的图形控制中心、后台守护进程、多系统启动器和刷机工具由我单独维护，不在本仓库中发布，也不适用本仓库的许可证；它们的使用条件以各自发布页或随附说明为准。

本仓库内所有开源文件的使用、修改和再分发权利，仅受上表对应的开源许可证约束，不附加额外限制。

## 4. 声明

这是个人维护的技术移植项目，与联想、高通等厂商无任何官方关联。各商标归其相应权利人所有。本仓库软件按“现状（AS IS）”提供，不附带任何担保。
