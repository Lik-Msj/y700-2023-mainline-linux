# 联想拯救者 Y700 二代（`TB320FC`）主线 Linux 7.3.11 内核与设备树

[English](README.md) | 简体中文

[![Kernel](https://img.shields.io/badge/Linux-7.3.11-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![Hardware Checks](https://img.shields.io/badge/实机自检-25%2F25%20全部通过-2ea043.svg)](docs/HARDWARE-STATUS.md)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

本仓库包含**联想拯救者 Y700 二代（2023 款）**（`TB320FC` / 代号 `asphalt` / 骁龙 8+ Gen 1 `SM8475`）基于官方主线 **Linux `7.3.11`** 的完整设备树（DTS）、10 组按子系统拆分的内核补丁（含自研 `2 MiB no-map` 静态 Secure ARP VPU20 硬件编码、PMK8350 `sdam_2@0x74` 硬件可写 RTC、`30/60/120/144 Hz` 显示模式、Adreno 730 `900 MHz` + UBWC/GMU 修复与 UFS `850 MHz` Turbo）、已验证内核配置、6 组上游用户态配套补丁及可复现交叉编译脚本。

由 [codecodev.com](https://rom.codecodev.com/y700-ubuntu/) 独立维护。

<p align="center">
  <img src="assets/zh/hero-desktop.jpg" alt="联想拯救者 Y700 二代运行主线 Linux 7.3.11 与 Ubuntu 26.04.1 LTS" width="960">
</p>

---

## 重要说明：关于本开源仓库的边界

> [!IMPORTANT]
> **仅编译本仓库公开的开源内核，并不能直接达到我们演示的完整桌面体验与整机效果。**
>
> **受限于原厂固件版权、二次分发合规与安全性边界，我们在 GitHub 上只能发布干净的开源主线内核补丁、设备树与部分上游修复，其余整机系统集成、专属用户态服务与相关配套内容无法在开源仓库中直接发布。**
>
> 如果你想进一步了解我们在 Y700 Linux 专属定制版上完成的全部工作、实机演示视频、架构文档与开发进度，请前往官网 **[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)** 查看。

---

## 超越原厂安卓：我们为 Y700 Linux 专属版本打造的独家能力与实测效果

我们不是只做了一个“能进桌面”的主线 Linux 移植，而是针对 Y700 二代硬件与日常使用场景，开发了大量**连原厂安卓（ZUI）都没有的独家功能**。以下内容**全部已在物理 `TB320FC` 真机实测验证**：

### 连原厂安卓都没有的功能

| 功能 | 原厂安卓（ZUI） | 我们的 Y700 Linux 专属版本（真机实测） |
|---|---|---|
| **短边 USB-C 直插背夹手柄（小鸡 G8 / X2 Pro）** | 受短边 `SC2150` 芯片 `VCONN` 固件缺陷影响，冷插直通充电手柄 2.5 ms 即反复闪灯断连，必须外接充电宝“搭电” | **纯软件根治（`TLMM GPIO 88` 数据开关 + `GPIO 28/29` 指纹触发安全接管）**：小鸡 G8、X2 Pro 直接裸夹短边 2 秒常亮工作，同时可并发长边 `0 mA` 旁路供电（[逆向长文](docs/SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md)） |
| **精细化硬件旁路供电与防休眠** | 仅提供基础旁路开关 | **PMIC 底层 `inhibit-charge`（`0 mA` 电池零电流）** + 自定义 **`60% / 80% / 100%`** 护电上限 + 高于上限主动 **`force-discharge`** 回落 + **一键游戏模式**（野兽 + 144 Hz + 旁路 + 鲜艳，退出自动还原）+ **一键防休眠** |
| **原厂未开放的 `30 Hz` 超低刷 + 四档自由切刷** | 仅 60 / 120 / 144 Hz | 内核补齐 **`30 / 60 / 120 / 144 Hz`** 全四档，可在快捷磁贴与硬件控制中心一键切换（阅读长续航直降 30 Hz） |
| **DPU 3×3 硬件色彩矩阵、双扬声器翻转镜像与线性马达自校准** | 常规软件预设 | 高通 **MSM DPU 3×3 硬件矩阵调色**（144 Hz 零额外功耗）+ **横屏 180° 翻转自动交换左右声道** + 双 X 轴 `AW86927` **硬件 BEMF F0 谐振自校准与左右体感平衡** |
| **完整桌面生产力 + 本地 PC 游戏 + 2.5K 144 Hz 触控副屏** | 移动端沙盒环境 | 原生 **Ubuntu 26.04.1 LTS ARM64**（原生 VS Code / Docker / 完整工具链）、**本地 Steam + Proton + FEX-Emu Turnip Vulkan Thunking**（《只狼》实机 `35–42 FPS`）与开箱即用的 **2.5K 144 Hz 触控便携副屏**（`y700-monitor`） |
| **全面开放的底层硬件算力与传感器通路** | 封闭在厂商私有 HAL 内 | **自研 VPU20 H.264/HEVC 硬件编码**（1080p 最高 `246.9 FPS` / 4K HEVC `79.1 FPS`）、**PMK8350 硬件可写 RTC**（冷启 `0.21s` 还原真实时间）、**UFS `850 MHz` / GPU `900 MHz`**、**SLPI 六轴陀螺仪 DSU 体感（`50.3 Hz`，空闲 5 秒自动停流零功耗）**与 **Hexagon 790 CDSP 底层通道（`8 MiB VTCM`）** |

### 本仓库开源底座 vs. 整机系统工程范围

| 层级 | 本 GitHub 仓库（合规开源底座） | 完整 Y700 Linux 整机工程（[codecodev.com](https://rom.codecodev.com/y700-ubuntu/)） |
|---|---|---|
| **内核与硬件驱动** | 官方主线 Linux `7.3.11` + 10 组子系统补丁（自研 `iris_secure_arp.c`、PMK8350 `sdam_2@0x74` RTC、30–144 Hz、Adreno 730 `900 MHz` + UBWC/GMU 修复、UFS `850 MHz` Turbo、USB 插电唤醒）、完整 DTS 与构建脚本 | 基于同一套开源内核，完整汇总硬件适配矩阵、实机对比基准与架构文档 |
| **硬件协同与桌面交互** | 底层 sysfs / DPU / PMIC / DSP 接口、[短边 USB-C 与小鸡 G8 详解](docs/SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md)、[VPU20 硬编与硬件 RTC 详解](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md) 与 [底层调优笔记](docs/TUNING-NOTES.zh-CN.md) | 原生 GTK4 硬件控制中心（`y700-control`）、GNOME 50 快捷磁贴（`30/60/120/144 Hz`、`0 mA` 旁路、DPU 调色、声学调音、一键防休眠）、翻转声道自动镜像、立体声马达反馈、短边 G8 自动救援、无 `TU_DEBUG=flushall` 满血 Turnip 桌面 |
| **影音、传感器与输入** | `patches/userspace/`（6 组上游补丁，含浏览器 8K30 VA-API 快路径） | 原生三摄触控相机（`y700-camera`，已接入 VPU20 硬编并显示 `● HW`）、SLPI 六轴陀螺仪 DSU 守护进程（`50.3 Hz`）、磨砂软键盘（含 `?123` 符号）与零转译原生 ARM64 微信输入法 |
| **游戏与双系统引导** | [手工组装 DIY 指南](docs/MANUAL-INSTALL.zh-CN.md) | 预调优 ARM64 Steam + FEX-Emu Turnip Thunking + 定制放大字号 10 Hz SteamOS 浮窗、`CodeBoot` 多系统启动器与免费纯浏览器 [WebUSB 刷前体检](https://tool.codecodev.com/adb/#preflight) |

### 真机实录画面（点击前往官网查看完整演示与开发进度）

<table>
  <tr>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/demos/sekiro.jpg" alt="Y700 二代 Ubuntu 运行《只狼》35-42 FPS 实机与 SteamOS 浮窗">
      </a><br>
      <sub><b>《只狼》35–42 FPS 实机游玩 · 定制 SteamOS 浮窗</b><br>ARM64 Mesa Turnip Vulkan Thunking + 10 Hz 放大字号 HUD</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/demos/4k60-hevc.jpg" alt="Y700 二代 100 Mbps 4K 60fps HEVC 高通 Iris VA-API 硬解">
      </a><br>
      <sub><b>4K 60fps 100 Mbps HEVC 零丢帧硬解</b><br>Jellyfin 100 Mbps（峰值 114 Mbps）· <code>HW: vaapi</code> · 144 Hz</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/zh/control-center.jpg" alt="30/60/120/144Hz 刷新率、性能调度与 PMIC 硬件旁路控制中心">
      </a><br>
      <sub><b>GNOME 50 快捷磁贴与原生 GTK4 硬件控制中心</b><br>30–144 Hz 切刷、0 mA PMIC 硬件旁路、DPU 色彩与声学调音</sub>
    </td>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/demos/vscode-144hz.jpg" alt="VS Code 主线设备树开发与 144Hz 桌面工作站">
      </a><br>
      <sub><b>ARM64 VS Code 本机开发工作站</b><br>直接在平板 144 Hz 下编辑 <code>sm8475-lenovo-asphalt.dts</code></sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/demos/3d-deep-sleep.jpg" alt="Adreno 730 3D 渲染与 SM8475 深度休眠 AOP 遥测">
      </a><br>
      <sub><b>Adreno 730 900 MHz 加速与深度休眠遥测</b><br>实测 <code>s2idle</code> 深度驻留 <code>AOSD/CXSD ~80–82%</code>、待机约 <code>1.3%/h</code></sub>
    </td>
    <td width="50%" align="center">
      <a href="https://rom.codecodev.com/y700-ubuntu/#showcase">
        <img src="assets/zh/steam-gaming.jpg" alt="Y700 二代运行 Steam 大屏模式">
      </a><br>
      <sub><b>Steam 大屏模式与完整项目进展</b><br><a href="https://rom.codecodev.com/y700-ubuntu/#showcase">前往 codecodev.com 查看完整演示与更新日志 →</a></sub>
    </td>
  </tr>
</table>

---

## 硬件适配概况（Linux `7.3.11` 真机实测）

全部数据均采集自物理 `TB320FC` 真机（**Linux `7.3.11`** + Ubuntu 26.04.1 LTS ARM64 GNOME 50.1 Wayland + Mesa 26.2.4 Turnip）。完整明细与实测基准见 [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) 与 [docs/BENCHMARKS.md](docs/BENCHMARKS.md)。

| 子系统 | 状态 | 实机验证结果 |
|---|---|---|
| 显示屏与触控 | ✅ | 2560×1600 支持 **`30 / 60 / 120 / 144 Hz`** 实时切换并同步 TDDI 触控、硬件 CABC/HBM、DPU 3×3 硬件色彩矩阵 |
| 硬件视频编码（VPU20） | ✅ | **自研洁净版 `2 MiB no-map` 静态 Secure ARP（`iris_secure_arp.c`）**并保留 `&iris` `dma-coherent`：1080p H.264 **`149 FPS`**、1080p HEVC **`242 FPS`**、4K HEVC **`79.1 FPS`**、VA-API HEVC **`246.9 FPS`**、10/10 次会话复用与 `s2idle` 唤醒后零错（[技术详解](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)） |
| 硬件视频解码（Iris） | ✅ | 100 Mbps 4K60 HEVC `0` 丢帧（无头 `107 fps`）；配合 `patches/userspace/0006`，Brave 144 Hz 弹幕下 **8K30 8-bit/10-bit HEVC 锁满 `30.0 FPS` 零丢帧**（*芯片物理无 AV1 硬编硬解*） |
| 硬件可写 RTC 时钟 | ✅ | **PMK8350 `sdam_2@0x74` `rtc_offset`**：实测跨冷重启与 10 秒强重启保真，内核 `t=0.21s` 直接还原真实 2026 年时间并支持 `rtcwake` 闹钟（[技术详解](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)） |
| GPU（Adreno 730） | ✅ | Mesa 26.2.4 Turnip Vulkan 1.4 / GLES 3.2 解锁 **`900 MHz`（`TURBO_L1`）**，已摘除全局 `TU_DEBUG=flushall` 且肉眼确认无 GTK4 文字残影（同机离屏 GLES 综合 `+31.8%`、几何上传 `2.5×`、Turnip Vulkan `[build]` `+16.5%`），含 UBWC 与 GMU HFI/死锁修复 |
| UFS 3.1 存储与总线 | ✅ | **`850 MHz` Turbo OPP**（同机冷读 **`1,407–1,619 MB/s`**、直写 **`474–798 MB/s`**，`s2idle` 唤醒后 SHA-256 校验零错）+ 双路 `qcom-bwmon` 动态调频 |
| 深度休眠（`s2idle`）与唤醒 | ✅ | `< 7 ms` 亮灭屏；纯电池深睡 `AOSD/CXSD/DDR ~80–82%`、`CDSP 100%`、`SLPI 99.9%`；含 `wl2864c`/`fsa4480` 休眠 PM 与 **USB 插电唤醒（`qcom_battmgr`）** |
| 双扬声器、DP 音频与马达 | ✅ | 双 CS35L45A 持久化 `persist` 出厂校准、WCD938x 麦克风（`1033×` SNR）、USB-C DP 硬件音频；双 AW86927 8V SRAM、BEMF F0 自校准与 24 kHz 立体声 RTP |
| 三摄像头、对焦与闪光灯 | ✅ | 13MP / 8MP / 2MP 全 30 fps（`libcamera` GPU SoftISP 调色）、`0.21–0.26 s` 热切镜、GT9768 VCM 对焦、V4L2 闪光灯、`y700-camera` `● HW` VPU20 硬编录像 |
| 供电与双 USB-C | ✅ | 短边 PD PPS 净充 `+24.1 W`、`0 mA` PMIC 硬件旁路、**短边 480M USB 2.0（`GPIO 88`）+ 小鸡 G8 免搭电直连**（[技术详解](docs/SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md)）；长边 10 Gbps 扩展坞 + DP 外接屏 |
| 无线、SLPI 陀螺仪与 CDSP | ✅ | Wi-Fi 6E `869 Mbps`、蓝牙 5.3、5 项 SLPI 传感器 + **`50.3 Hz` 六轴陀螺仪 DSU 体感服务**（空闲 5 秒自动停流零功耗）、**Hexagon 790 CDSP 底层通道**（`8 MiB VTCM` + `fastrpc_shell_3` User PD 实测回调）、霍尔翻盖、8 路板级热区与 TRNG |
| 主动式手写笔（`NT36523N`） | 🟡 | 驱动已编写（`0x7b 0x01`、4096 级压感、±60° 倾角、悬停、双侧键），待实体笔实测标定 |

---

## 仓库目录结构

```text
├── arch/arm64/boot/dts/qcom/
│   └── sm8475-lenovo-asphalt.dts   # 最终 Linux 7.3.11 设备树源码
├── assets/
│   ├── zh/ & en/                   # 中英文真机套壳展示图
│   └── demos/                      # 真机实录演示缩略图
├── configs/
│   ├── y700-asphalt.defconfig      # 真机实测验证的 Linux 7.3.11 defconfig
│   └── y700-asphalt.fragment       # 参考内核特性配置增量
├── patches/
│   ├── kernel/                     # 基于官方主线 Linux 7.3.11 的 10 组子系统补丁与 series
│   └── userspace/                  # 6 组上游用户态补丁（PipeWire / iio-sensor-proxy / AudioReach / libcamera / libva-v4l2）
├── scripts/
│   ├── apply-patches.sh            # 校验并按序合入全部内核补丁
│   └── build-kernel.sh             # 基于官方 Linux 7.3.11 的可复现 ARM64 交叉编译脚本
├── docs/
│   ├── HARDWARE-STATUS.md                  # 完整硬件状态与已知硅片边界
│   ├── BENCHMARKS.md                       # 实测基准与升级前后对比数据
│   ├── VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md # 自研 VPU20 硬件编码与 PMK8350 硬件可写 RTC 详解（中文）
│   ├── VPU20-HW-ENCODE-AND-SDAM-RTC.md     # Clean-room VPU20 HW Encode & PMK8350 SDAM RTC (EN)
│   ├── SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md  # 短边 GPIO 88 数据开关与小鸡 G8 免搭电根治详解（中文）
│   ├── SHORT-EDGE-USB-AND-G8-FIX.md        # Short-edge GPIO 88 mux & SC2150/GameSir G8 fix (EN)
│   ├── TUNING-NOTES.zh-CN.md / .md         # 桌面、影音与游戏底层调优笔记
│   └── MANUAL-INSTALL.zh-CN.md / .md       # 从源码手工搭建与启动指南
├── LICENSE                         # Linux 内核 GPL-2.0 协议
└── LICENSING.zh-CN.md / .md        # 开源许可与分发边界说明
```

---

## 从源码编译内核

### 环境要求

- Linux（x86_64 或 ARM64）构建机，已安装 `curl`、`tar`、`xz`、`git`、`make`、`bc`、`bison`、`flex`、`libssl-dev`、`libelf-dev`、`gcc-aarch64-linux-gnu`
- 已解锁 Bootloader 的联想拯救者 Y700 二代（`TB320FC`，`fastboot getvar unlocked` 返回 `yes`）

### 1. 编译内核镜像、DTB 与模块

`scripts/build-kernel.sh` 会自动下载官方 `kernel.org` **Linux `7.3.11`** 源码包并校验 SHA-256，合入 `patches/kernel/series`，应用 `configs/y700-asphalt.defconfig`，并将产物输出至 `./out/`：

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

编译产物：

- `out/Image`：未压缩 ARM64 Linux `7.3.11` 内核镜像
- `out/sm8475-lenovo-asphalt.dtb`：设备树二进制
- `out/modules/lib/modules/<kernelrelease>/`：已裁剪内核模块
- `out/SHA256SUMS.txt`：产物校验文件

### 2. 从源码手工组装完整系统（DIY 指南）

由于版权与安全边界限制，本仓库不包含原厂闭源固件或预打包系统镜像；开发者需从本机分区自行提取固件并按需搭建用户态桌面。完整步骤请参阅 **[docs/MANUAL-INSTALL.zh-CN.md](docs/MANUAL-INSTALL.zh-CN.md)**（[English](docs/MANUAL-INSTALL.md)）及 **[docs/TUNING-NOTES.zh-CN.md](docs/TUNING-NOTES.zh-CN.md)**。

---

## 官网、技术专栏与开发进度

- **完整项目介绍、实机演示与开发进度**：[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)
- **免费浏览器 WebUSB 刷前体检**（纯本地只读核验型号与 BL 锁态）：[tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)
- **深度技术长文**：[自研 VPU20 硬编与 PMK8350 硬件可写 RTC](https://codecodev.com/guides/y700-vpu20-encode-and-rtc/) · [短边 USB-C 与小鸡 G8 免搭电直连](https://codecodev.com/guides/y700-short-edge-usb-g8/) · [25 项硬件实测与排查](https://codecodev.com/guides/y700-ubuntu-hardware/) · [多系统架构与救砖说明](https://codecodev.com/guides/y700-multiboot/)

---

## 致谢与协议

- 本仓库内核补丁、设备树与构建脚本采用 **GPL-2.0** 协议（见 [LICENSE](LICENSE)）；配套用户态补丁遵循各自上游开源协议（见 [patches/userspace/README.md](patches/userspace/README.md)）。
- 完整组件许可归属与厂商固件/分发边界说明见 **[LICENSING.zh-CN.md](LICENSING.zh-CN.md)**（[English](LICENSING.md)）。
- 致谢上游社区：[`alghiffaryfa19/asphalt-mainline`](https://github.com/alghiffaryfa19/asphalt-mainline)、`linux-msm` 高通主线维护者、Linaro `audioreach-topology`、`libcamera`、`PipeWire` 与 `iio-sensor-proxy`。
- 本项目为个人独立技术研究，与联想、高通等厂商无官方关联。
