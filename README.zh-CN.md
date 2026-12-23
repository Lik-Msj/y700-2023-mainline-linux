# 联想拯救者 Y700 二代（`TB320FC`）主线 Linux 7.3 内核与设备树

[English](README.md) | 简体中文

[![Kernel](https://img.shields.io/badge/Linux-7.3--rc3-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![Hardware Checks](https://img.shields.io/badge/实机自检-25%2F25%20全部通过-2ea043.svg)](docs/HARDWARE-STATUS.md)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

本仓库包含**联想拯救者 Y700 二代（2023 款）**（`TB320FC` / 代号 `asphalt` / 骁龙 8+ Gen 1 `SM8475`）的主线 Linux `7.3` 设备树（DTS）、硬件驱动补丁集、内核配置片段、上游用户态配套补丁及可复现交叉编译脚本。

由 [codecodev.com](https://rom.codecodev.com/y700-ubuntu/) 独立维护。

<p align="center">
  <img src="assets/zh/hero-desktop.jpg" alt="联想拯救者 Y700 二代运行主线 Linux 7.3 与 Ubuntu 26.04.1 LTS" width="960">
</p>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/zh/control-center.jpg" alt="144Hz 刷新率、性能调度与 PMIC 硬件旁路控制中心"><br>
      <sub><b>144 Hz 切刷、性能档位与 PMIC 硬件旁路控制中心</b><br>（<a href="https://rom.codecodev.com/y700-ubuntu/">codecodev.com</a> 开箱即用桌面体验展示）</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/zh/steam-gaming.jpg" alt="Y700 二代运行 Steam 大屏模式"><br>
      <sub><b>Steam 大屏模式（Adreno 730 Turnip Vulkan 1.4）</b><br>原生 ARM64 Ubuntu 26.04.1 LTS + FEX-Emu</sub>
    </td>
  </tr>
</table>

---

## 硬件适配概况

在物理 `TB320FC` 真机（Linux `7.3.0-rc3` + Ubuntu 26.04.1 LTS ARM64 GNOME 50.1 Wayland）上已完成冷启动与 `s2idle` 休眠唤醒 **25/25 项自检全部通过**（`systemctl --failed = 0`、无内核 `WARN`、UFS `0` 误码）。完整明细与跑分见 [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) 与 [docs/BENCHMARKS.md](docs/BENCHMARKS.md)。

| 子系统 | 状态 | 实机验证结果 |
|---|---|---|
| 显示屏与触控 | ✅ | 2560×1600 支持 60 / 120 / 144 Hz 实时切换并同步 TDDI 触控、硬件 CABC/HBM、DPU 3×3 硬件色彩矩阵 |
| 深度休眠（`s2idle`） | ✅ | 短按电源键 `< 7 ms` 亮灭屏；纯电池深睡 `CXSD/AOSD 82.2%` 驻留，折算待机约 `1.3%/小时` |
| GPU（Adreno 730） | ✅ | Mesa 26.2.4 Turnip Vulkan 1.4 / OpenGL ES 3.2（`220–862 MHz`） |
| 硬件视频解码 | ✅ | 高通 Iris V4L2 M2M + VA-API（`msm`）：1080p60 H.264 `6.98×–7.74×`、4K60 HEVC `5.08×` |
| 硬件视频编码 | ❌ | 实机验证 VPU20 Gen2 编码受 TrustZone 安全 SMMU 上下文限制，内核已安全关闭（录屏改用多核 `x264enc`） |
| 双扬声器与 DP 音频 | ✅ | 双 CS35L45A 跨休眠持久化 `persist` 出厂校准、WCD938x 麦克风（`1033×` SNR）、USB-C DisplayPort 硬件音频 |
| 双 X 轴 HD 马达 | ✅ | 双 AW86927 原厂 8V 自动刹车 SRAM 波形、BEMF F0 谐振自校准与 24 kHz 立体声 PCM RTP |
| 三摄像头与对焦 | ✅ | 13MP / 8MP / 2MP 全 30 fps（`libcamera` GPU SoftISP 调色）、`0.21–0.26 s` 热切镜、GT9768 VCM 对焦与 V4L2 闪光灯 |
| 供电与双 USB-C | ✅ | 短边 PD PPS 电荷泵净充 `+24.1 W` 与 `0 mA` PMIC 硬件旁路；长边 10 Gbps 扩展坞 + DisplayPort 外接屏 |
| 存储与内存总线 | ✅ | UFS 3.1（顺序 `1,889 / 1,280 MB/s`、自动 WriteBooster、调频死锁修复）+ 双路 `qcom-bwmon` 动态调频 |
| 无线网络与传感器 | ✅ | Wi-Fi 6E `869 Mbps`、蓝牙 5.3、5 项 SLPI 传感器（500 ms 防抖旋转）、霍尔翻盖、8 路板级热区与硬件 TRNG |
| 主动式手写笔（`NT36523N`） | 🟡 | 驱动已编写（`0x7b 0x01` 激活、4096 级压感、±60° 倾角、悬停、双侧键），待拿到实体笔实测验收 |

---

## 仓库目录结构

```text
├── arch/arm64/boot/dts/qcom/
│   └── sm8475-lenovo-asphalt.dts   # 最终设备树源码，方便在线直接查阅
├── assets/                         # 真机内录套壳展示图（zh/ 与 en/）
├── configs/
│   └── y700-asphalt.fragment       # 基于上游 sm8475.config 的内核配置增量
├── patches/
│   ├── kernel/                     # 8 个按子系统拆分的内核补丁与 series（基于 6c58ad812979）
│   └── userspace/                  # PipeWire / iio-sensor-proxy / AudioReach / libcamera 上游补丁
├── scripts/
│   ├── apply-patches.sh            # 校验并按序合入全部内核补丁
│   └── build-kernel.sh             # 可复现 ARM64 内核、DTB 与模块交叉编译脚本
├── docs/
│   ├── HARDWARE-STATUS.md          # 完整硬件状态与已知硅片边界
│   ├── BENCHMARKS.md               # y700-bench 实测基准数据
│   ├── MANUAL-INSTALL.zh-CN.md     # 从源码手工搭建与启动指南（简体中文）
│   └── MANUAL-INSTALL.md           # Manual DIY bring-up guide (English)
├── LICENSE                         # Linux 内核 GPL-2.0 协议
├── LICENSING.zh-CN.md              # 开源许可、归属与商业/防倒卖说明
└── LICENSING.md                    # Open-source & commercial policy (English)
```

---

## 从源码编译内核

### 环境要求

- Linux（x86_64 或 ARM64）构建机，已安装 `git`、`make`、`bc`、`bison`、`flex`、`libssl-dev`、`libelf-dev`、`gcc-aarch64-linux-gnu`
- 已解锁 Bootloader 的联想拯救者 Y700 二代（`TB320FC`，`fastboot getvar unlocked` 返回 `yes`）

### 1. 编译内核镜像、DTB 与模块

`scripts/build-kernel.sh` 会自动拉取固定版本的上游基线（[`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline) @ `6c58ad81297913ccb911dca5934354051d3ae483`），合入 `patches/kernel/series`，合并 `configs/y700-asphalt.fragment`，并将产物输出至 `./out/`：

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

编译产物：

- `out/Image`：未压缩 ARM64 Linux 内核镜像
- `out/sm8475-lenovo-asphalt.dtb`：设备树二进制
- `out/modules/lib/modules/<kernelrelease>/`：已裁剪内核模块
- `out/SHA256SUMS.txt`：产物校验文件

### 2. 从源码手工组装完整可启动系统（DIY 指南）

本仓库仅包含开源内核、设备树与上游用户态补丁。如果你具备 Linux 折腾经验，想完全从零复现——包括从本机分区提取原厂闭源固件的精确 `/lib/firmware/` 路径清单、ARM64 Ubuntu 26.04 `debootstrap` 建根、`patches/userspace/` 补丁合入、UFS `PARTLABEL=ubuntu` 划分、Android Boot Header v4 `mkbootimg` 打包（≤ 48.9 MiB 限制）以及 `fastboot boot` 零写入试启与救砖命令——请阅读完整步骤文档：**[docs/MANUAL-INSTALL.zh-CN.md](docs/MANUAL-INSTALL.zh-CN.md)**（[English](docs/MANUAL-INSTALL.md)）。

---

## 配套工具、开发进度与教程

- **免费浏览器 WebUSB 刷前体检**（纯本地只读核验真机型号、BL 锁态、A/B 槽位与电量阈值）：[tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)
- **实时开发进度看板与更新日志**：[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)
- **深度实测与救砖排障教程**：[25 项硬件实测与排查](https://codecodev.com/guides/y700-ubuntu-hardware/) · [多系统架构与 Fastboot 救砖说明](https://codecodev.com/guides/y700-multiboot/)

- **爱发电主页（支持开发与早鸟首发动态）**：[ifdian.net/a/codecodev](https://ifdian.net/a/codecodev)

如果不希望手动交叉编译内核、拼装桌面环境及手动计算 UFS 分区，基于本内核仓库构建的**网页版可视化自动分区一键刷机工具与开箱即用包**目前正在 [codecodev.com](https://rom.codecodev.com/y700-ubuntu/) 同步推进中，后续早鸟首发与项目赞助支持可通过 [爱发电](https://ifdian.net/a/codecodev) 获取。

---

## 致谢与协议

- 本仓库内核补丁、设备树与构建脚本采用 **GPL-2.0** 协议（见 [LICENSE](LICENSE)）；配套用户态补丁遵循各自上游开源协议（见 [patches/userspace/README.md](patches/userspace/README.md)）。
- 完整组件许可归属、厂商闭源固件边界，以及另行发布的独立配套工具与成品包的**商业与防倒卖授权条款**，请见 **[LICENSING.zh-CN.md](LICENSING.zh-CN.md)**（[English](LICENSING.md)）。
- 致谢上游社区：[`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline)、`linux-msm` 高通主线维护者、Linaro `audioreach-topology`、`libcamera`、`PipeWire` 与 `iio-sensor-proxy`。
- 本项目为个人独立技术研究，与联想、高通等厂商无官方关联。
