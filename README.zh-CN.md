# 联想拯救者 Y700 二代（TB320FC）主线 Linux

[English](README.md) | 简体中文

[![Kernel](https://img.shields.io/badge/Linux-7.3.11-blue.svg)](https://kernel.org/)
[![SoC](https://img.shields.io/badge/SoC-SM8475%20%2F%20asphalt-6e56cf.svg)](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts)
[![License](https://img.shields.io/badge/License-GPL--2.0-orange.svg)](LICENSE)

面向**联想拯救者 Y700 二代（2023 款，`TB320FC` / `asphalt` / 骁龙 8+ Gen 1 `SM8475`）**的官方主线 **Linux 7.3.11** 移植仓库，包含完整设备树、11 组按子系统拆分的内核补丁、实机验证的 `defconfig`，以及 9 个需要修改上游源码的用户态补丁。

在消费级高通平板上做主线 Linux，真正的分水岭不在“点亮屏幕”，而在把显示时序、存储与 GPU 频点、TrustZone 安全域下的视频编解码、AOP 深度休眠和双口供电逻辑全部拉齐到可长期日用的状态。我平时在这台平板上以 ARM64 Ubuntu 26.04.1 LTS（GNOME 50 Wayland）作为主力环境，这个仓库沉淀的正是其中的**内核与硬件驱动底座**——配合从本机提取的闭源固件、标准根文件系统与匹配的 Header v4 启动镜像，**基于本仓即可从源码构建并正常启动原生 Linux 桌面**。

需要提前厘清的架构边界在于：厂商闭源固件受限于版权与分发约束无法随仓发布，面向平板日常交互的桌面集成层（硬件控制中心、GNOME 快捷磁贴、后台硬件守护进程、输入法集成及多系统引导等）也在本仓之外独立维护。因此单编本仓拿到的是完整的硬件支撑层，而非官网演示里的整机桌面成品。

<p align="center">
  <img src="assets/zh/hero-desktop.jpg" alt="Y700 二代运行 Ubuntu 26.04.1（完整桌面环境）" width="960">
  <br>
  <sub>截图环境为作者日常使用的完整 Ubuntu 桌面，包含本仓库之外的顶栏磁贴与平板交互工具，具体边界见下文。</sub>
</p>

## 仓库结构

| 内容 | 路径 |
|---|---|
| 基于官方 Linux 7.3.11 的 11 组内核补丁 | [patches/kernel/](patches/kernel/)（顺序见 [series](patches/kernel/series)） |
| Y700 二代完整设备树参考 | [sm8475-lenovo-asphalt.dts](arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts) |
| 实机在用的内核配置 | [configs/y700-asphalt.defconfig](configs/y700-asphalt.defconfig)（增量参考见 `y700-asphalt.fragment`） |
| 9 个上游用户态补丁（对应 7 个项目） | [patches/userspace/](patches/userspace/) |
| 下载源码、打补丁和交叉编译脚本 | [scripts/](scripts/) |
| 安装步骤、排查记录和调优笔记 | [docs/](docs/) |

内核源码由构建脚本直接从 kernel.org 拉取并校验 SHA-256，不需要另找厂商内核。构建时用的是补丁打进内核树里的 DTS，根目录下的独立 `.dts` 文件用于直接查阅，修改它不会自动同步到已解压的内核源码树。

`patches/userspace/` 里的 9 个补丁分别对应 PipeWire、`iio-sensor-proxy`（累计补丁 `0009` 已合并 `0002`/`0003`）、AudioReach DP 音频拓扑、libcamera 0.7.0、`qcom-va-driver`（`libva-v4l2`）、MangoHud `v0.8.4` 和 `tb322fc-hall-lid`（`tb322fc-archlinux`），需要自己拉对应上游源码编译，内核构建脚本不会处理它们。

## 内核与驱动支持范围

按 [手工安装与启动指南](docs/MANUAL-INSTALL.zh-CN.md) 完成内核编译、本机固件提取与三镜像打包后，设备可正常启动进入 Ubuntu Wayland，核心硬件在驱动层均已跑通。

下表仅列出本仓库内核补丁与 9 个上游用户态补丁所覆盖的能力（基于 Linux 7.3.11 + Ubuntu 26.04.1 + Mesa 26.2.4 实测）。完整子系统状态与测试数据见 [docs/HARDWARE-STATUS.md](docs/HARDWARE-STATUS.md) 和 [docs/BENCHMARKS.md](docs/BENCHMARKS.md)。

| 硬件 | 状态 | 说明 |
|---|---|---|
| 屏幕与触控 | ✅ | 2560×1600，支持 48 / 60 / 120 / 144 Hz 零黑屏 DFPS VFP 无缝刷新率切换（补丁 0011，统一 144 Hz DSI 时钟，触控全程同步）；支持 CABC / HBM 与 DPU 3×3 色彩矩阵（DRM CTM） |
| 主动式手写笔 | ✅ | 补丁 0003 更新 NT36523N SPI 驱动（压感、倾角、悬停、侧键）；已用 Lenovo Tab Pen Plus 实测压感/倾角/悬停，笔坐标需面板运行在 120 Hz。手写笔模式默认关闭，需通过设备的 `pen_mode` sysfs 属性或 `novatek_nt36523n.pen_enabled=1` 开启 |
| GPU | ✅ | Adreno 730，最高 900 MHz。补丁 0009 修了 UBWC 配置、GMU HFI 中断竞态与故障死锁；配合 Mesa 26.2.4 已不再需要全局 `TU_DEBUG=flushall` |
| 存储 | ✅ | UFS 3.1，支持 850 MHz OPP（顺序冷读约 1.4–1.6 GB/s），已测 `s2idle` 唤醒后的读写一致性 |
| 视频解码 | ✅ | Iris VA-API，100 Mbps 4K60 HEVC 不丢帧；浏览器播 8K30 需要用户态补丁 0006 |
| 视频编码 | ✅ | Iris VPU20 H.264 / HEVC，用一块 2 MiB `no-map` 保留内存做 Secure ARP 缓冲（`iris_secure_arp.c`），1080p HEVC 约 242 FPS（宽度需 128 对齐），见 [VPU20 与 RTC 文档](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md) |
| RTC | ✅ | PMK8350 原始 RTC 在 Linux 下只读，改用 `pmk8350_sdam_2@0x74` 保存 4 字节偏移，断网冷重启和长按强重启都能保留时间 |
| 休眠与唤醒 | ✅ | `s2idle` 可进 AOP 深睡（纯电池驻留约 80%，待机约 1.3%/h），支持 USB 插电唤醒和 `rtcwake` |
| 充电与旁路 | ✅ | 短边 PD/PPS 快充；PMIC 旁路供电（`inhibit-charge` / `force-discharge`）通过 `power_supply` sysfs 暴露 |
| 双 USB-C 与扩展 | ✅ | 长边 USB 3（10 Gbps）+ DP 外接屏；短边 USB 2.0 需切 `TLMM GPIO 88`；MicroSD 卡槽可用 |
| 音频与马达 | ✅ | 双 CS35L45A 扬声器（需提取本机 `persist` 校准）、WCD938x 麦克风、双 AW86927 线性马达（含 F0 校准）；DP 音频需用户态补丁 0004 和 UCM2 |
| 摄像头 | ✅ | 13MP / 8MP / 2MP 三摄均能出 30 fps，支持 VCM 对焦和闪光灯；正常色彩与四向旋转需用户态补丁 0001 和 0005 |
| 无线与传感器 | ✅ | Wi-Fi 6E（ath11k）、蓝牙 5.3、SLPI 传感器、霍尔开关与 CDSP FastRPC 接口；平滑自动旋转、防罗盘空广播与光感死区需用户态补丁 `0009`（累计补丁） |

自己从源码组装时，有四件事绕不开：

1. **提取本机固件**：高通、联想等厂商的闭源固件不能放在这个仓库里，需要从自己平板的 `vendor` / `modem` / `persist` 分区提取（路径对照见安装指南第 2 步）。
2. **编译用户态补丁**：不打 `patches/userspace/` 也能正常开机，但上面标明依赖它们的几项（DP 音频、自动旋转、摄像头调色、浏览器 8K30）会受影响。
3. **按 Header v4 打三份启动镜像**：TB320FC 的 ABL 从 `vendor_boot` 读 DTB 和内核命令行，原厂 `dtbo` 还带 Gunyah HypOverlay。只把 DTB 拼在内核后面刷单个 `boot.img` 会卡在开机 Logo，B 槽需要配套刷 `boot_b.img`、`vendor_boot_b.img` 和 4 KiB 全零 `dtbo_b.img`。
4. **短边 USB-C 和小鸡 G8**：两个 C 口共用一条 USB 2.0 数据通路（由 `TLMM GPIO 88` 切换）。我一开始以为切通数据线小鸡 G8 就能用了，实际测下来普通扩展坞已经能认，G8 还是反复闪灯断连，顺着抓 ADSP 日志才翻出南芯 `SC2150` 的 VCONN 时序问题。排查过程、引脚和日志都在 [短边 USB-C 与小鸡 G8 逆向记录](docs/SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md) 里，但日常负责自动切换和救援的是用户态服务 `y700-usb-autorole`，没有包含在本仓库中。

## 架构边界：本仓库之外的桌面集成层

内核只管把硬件和接口跑通；为了让平板日常真的顺手，我另外在 Ubuntu 桌面层写了一套配套工具和后台服务，这些没有放在这个仓库里：

- 图形硬件控制中心 `y700-control`、命令行工具 `y700ctl`，以及 GNOME 50 快捷磁贴与状态栏布局
- 后台守护进程：`y700-smartd`（性能与游戏联动）、`y700-charge-daemon`（充电上限与旁路守护）、`y700-hapticd`（输入法/系统震动）、`y700-audio-cal`（跨休眠重注扬声器校准）、`y700-usb-autorole`（短边 USB 切换与 G8 救援）、`y700-gyro-bridge`（SLPI 六轴陀螺仪 DSU 服务）
- 开源 Fcitx5 中文输入法集成与毛玻璃软键盘
- `y700-camera` 触控相机、`y700-screenrec` 录屏工具、`y700-monitor` 触控副屏
- Steam / FEX-Emu / Proton / Turnip 游戏环境配置与放大字号 SteamOS HUD
- `CodeBoot` 多系统启动器与浏览器 WebUSB 统一多系统刷机工具（[tool.codecodev.com/y700-flash/](https://tool.codecodev.com/y700-flash/?from=gh_readme_zh)）

没有一起放进这个仓库，一方面是因为完整系统镜像和出厂校准涉及厂商闭源固件版权与设备安全，无法直接二次分发；另一方面桌面交互与工具层本身也是单独维护的。内核补丁、设备树和必要的上游用户态修复会持续在这里开源更新。

相关站点与实机演示：

- 完整 Ubuntu 桌面演示与开发记录：[codecodev.com/y700-ubuntu/](https://codecodev.com/y700-ubuntu/?from=gh_readme_zh)
- 同机型 ColorOS 17 免费原包与离线授权：[tb320fc.rom.codecodev.com](https://tb320fc.rom.codecodev.com/?from=gh_readme_zh)
- 已解锁 BL 统一多系统 WebUSB 刷机工具：[tool.codecodev.com/y700-flash/](https://tool.codecodev.com/y700-flash/?from=gh_readme_zh)（支持单系统、双系统或三分区多系统一键刷入；本仓内核持续开源、原包免费分享，网页一键工具作为爱发电赞赏回馈提供给希望省去手工折腾的朋友）

## 编译内核

在 x86_64 或 ARM64 Linux 主机上都可以编译。以 Debian / Ubuntu 为例：

```bash
sudo apt install build-essential git curl xz-utils bc bison flex \
  libssl-dev libelf-dev gcc-aarch64-linux-gnu
```

拉取仓库并运行编译脚本：

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

脚本会从 kernel.org 下载 Linux 7.3.11 并校验 SHA-256，按 `patches/kernel/series` 打补丁，套用 `configs/y700-asphalt.defconfig` 编译，产物输出在 `out/`：

```text
out/
├── Image
├── sm8475-lenovo-asphalt.dtb
├── kernel.config
├── modules/lib/modules/<kernelrelease>/
└── SHA256SUMS.txt
```

如果在已经打好补丁的同一份源码树上改完重新编，可以加 `SKIP_PATCH=1 ./scripts/build-kernel.sh`。如果暂时不想配置交叉编译环境，也可以直接从 [GitHub Releases](https://github.com/Lik-Msj/y700-2023-mainline-linux/releases) 下载由该脚本构建的纯开源预编译内核、设备树与模块包（不含任何厂商闭源固件）。

## 在平板上安装与启动

刷机前需要解锁 Bootloader（`fastboot getvar unlocked` 返回 `yes`）。动手前如果只想先核对底层型号、槽位和锁状态，可以用这个纯浏览器本地只读工具：[tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/?from=gh_readme_zh#preflight)。

从备份、提固件、做 Ubuntu 根文件系统、分区、打包 `boot_b` / `vendor_boot_b` / `dtbo_b` 到切槽救砖的完整步骤，见 **[docs/MANUAL-INSTALL.zh-CN.md](docs/MANUAL-INSTALL.zh-CN.md)**。

**动手前务必完整备份 `persist` 分区**，里面存着每台机器独有的双扬声器出厂校准数据，弄丢了没法拿别人机器的补。

## 技术文档与排查记录

- [手工安装与启动指南](docs/MANUAL-INSTALL.zh-CN.md) — 固件路径、Ubuntu rootfs、三镜像打包与恢复
- [硬件适配状态](docs/HARDWARE-STATUS.md) — 各子系统驱动、依赖条件和已知限制
- [性能测试记录](docs/BENCHMARKS.md) — 7.3.0-rc3 到 7.3.11 同机对比和整机基准
- [桌面、影音与游戏调优笔记](docs/TUNING-NOTES.zh-CN.md) — mpv、浏览器 VA-API、Turnip、休眠和 Wi-Fi 排障
- [VPU20 硬件编码与 PMK8350 RTC](docs/VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md) — 为什么硬编首帧会复位，以及为什么 `rtc-offset@bc` 会报 `-ERANGE`
- [短边 USB-C 与小鸡 G8 逆向记录](docs/SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md) — `GPIO 88`、ADSP 日志、SC2150 固件分析与 `GPIO 28/29` 接管思路
- [用户态补丁说明](patches/userspace/README.md) — 9 个补丁对应的上游项目与许可

## 实机截图

以下截图拍自我平时使用的完整 Ubuntu 桌面环境（包含上文提到的控制中心、快捷磁贴和桌面工具），只编本仓库内核加原生 Ubuntu 界面会不一样。完整录屏在 [codecodev.com/y700-ubuntu/#showcase](https://codecodev.com/y700-ubuntu/?from=gh_readme_zh#showcase)。

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/zh/control-center.jpg" alt="硬件控制中心与快捷磁贴"><br>
      <sub>硬件控制中心与快捷磁贴（桌面层组件，不在本仓库）</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/demos/vscode-144hz.jpg" alt="在平板上用 VS Code 编辑设备树"><br>
      <sub>在平板上直接用 ARM64 VS Code 改设备树</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/demos/4k60-hevc.jpg" alt="mpv 使用 VA-API 播放 4K60 HEVC 视频"><br>
      <sub>mpv + Iris VA-API 硬解 100 Mbps 4K60 HEVC</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/demos/3d-deep-sleep.jpg" alt="GPU 3D 渲染与 s2idle 深睡统计"><br>
      <sub>GPU 3D 渲染与 s2idle 深睡统计</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/zh/steam-gaming.jpg" alt="Steam 大屏模式"><br>
      <sub>Steam 大屏模式</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/demos/sekiro.jpg" alt="通过 FEX-Emu 和 Proton 运行《只狼》"><br>
      <sub>Steam + Proton + FEX-Emu（Turnip Vulkan Thunking）运行《只狼》</sub>
    </td>
  </tr>
</table>

## 许可与致谢

- 内核补丁、设备树、配置和脚本遵循 Linux 内核许可（GPL-2.0，见 [LICENSE](LICENSE)，各文件保留原有 SPDX 标识）；用户态补丁遵循对应上游项目的开源协议。详情见 [LICENSING.zh-CN.md](LICENSING.zh-CN.md)。
- 感谢 [alghiffaryfa19/asphalt-mainline](https://github.com/alghiffaryfa19/asphalt-mainline) 打下的基础、[Alchemist-Aloha/tb322fc-archlinux](https://github.com/Alchemist-Aloha/tb322fc-archlinux) 的霍尔皮套桥接程序，以及 `linux-msm`、Mesa、PipeWire、`libcamera`、`iio-sensor-proxy`、MangoHud 和 Linaro `audioreach-topology` 的维护者。
- 这是个人维护的项目，与联想、高通没有任何官方关联。
