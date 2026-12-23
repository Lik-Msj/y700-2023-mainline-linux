# 开源许可、归属与商业授权说明

[English](LICENSING.md) | 简体中文

## 一、本仓库内的开源组件

本仓库中的所有源码、补丁与构建脚本均按各自开源协议免费开放，欢迎个人学习、自行从源码编译与社区交流贡献：

| 路径 / 组件 | 协议 | 说明 |
|---|---|---|
| `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` | `GPL-2.0` | Linux 内核设备树（见 [LICENSE](LICENSE)） |
| `patches/kernel/*` 与 `configs/y700-asphalt.fragment` | `GPL-2.0` | Linux 内核子系统补丁与配置片段 |
| `scripts/apply-patches.sh`、`scripts/build-kernel.sh` | `GPL-2.0` | 可复现内核交叉编译与补丁合入脚本 |
| `patches/userspace/0001-pipewire-*` | `MIT` | 遵循上游 PipeWire 协议 |
| `patches/userspace/0002-*`、`0003-*` | `GPL-3.0` | 遵循上游 `iio-sensor-proxy` 协议 |
| `patches/userspace/0004-audioreach-*` | `BSD-3-Clause` | 遵循上游 Linaro `audioreach-topology` 协议 |
| `patches/userspace/0005-libcamera-*` | `LGPL-2.1` | 遵循上游 `libcamera` 协议 |

所有修改均保留原有版权声明与上游来源署名。

---

## 二、厂商专有闭源固件（不随本仓库分发）

高通、联想、Cirrus Logic、Novatek 等硬件厂商的专有闭源固件（包括 Wi-Fi、蓝牙、DSP 镜像、触控固件与单机 `persist` 扬声器出厂校准数据）**均不随本仓库二次分发**。请自行从合法拥有的本机原厂分区本地提取（详见 [docs/MANUAL-INSTALL.zh-CN.md](docs/MANUAL-INSTALL.zh-CN.md)）。

---

## 三、独立原创配套工具与成品包的商业与防倒卖政策

除本开源内核仓库外，CodeCodeV 还通过 [codecodev.com](https://rom.codecodev.com/y700-ubuntu/) 与 [爱发电](https://ifdian.net/a/codecodev) 另行维护独立原创的配套工程与成品体验（例如网页版可视化自动分区一键刷机工具、独立原创多系统启动与桌面配套套件、预集成开箱即用成品包等）。

对于上述**另行发布的独立原创配套作品**：

- **允许**：个人非商业自用与非商业交流。
- **未经书面授权禁止商用**：禁止用于收费代刷服务、预装系统售卖整机、二次打包倒卖成品镜像或工具，以及转卖/公开共享付费授权码。

> [!IMPORTANT]
> **不限制任何既定开源权利**：本商业授权条款**仅适用**于 CodeCodeV 另行发布的独立原创闭源配套工具与成品服务，**绝不改变、缩减或附加任何条件**于本仓库内按 `GPL-2.0`、`LGPL-2.1`、`GPL-3.0`、`MIT`、`BSD-3-Clause` 发布的内核补丁、设备树与上游用户态补丁所赋予的开源权利。

---

## 四、免责声明

本项目为个人独立技术研究，与联想（Lenovo）、高通（Qualcomm）等厂商无任何官方关联或背书。文中商标归各自权利人所有。本仓库软件按“现状（AS IS）”提供，不附带任何明示或暗示担保。
