# Y700 二代 Ubuntu 使用与调优笔记（SM8475 / Adreno 730）

[English](TUNING-NOTES.md) | 简体中文

这篇记录我在联想拯救者 Y700 二代（`TB320FC`，Linux `7.3.11` + Ubuntu 26.04.1 LTS + GNOME 50.1 Wayland + Mesa `26.2.4` Turnip）上日常踩过的坑和实测配置，配合 [MANUAL-INSTALL.zh-CN.md](MANUAL-INSTALL.zh-CN.md) 一起看。

---

## 1. `mpv` 播放 HEVC 与 10-bit `p010` 避坑

设备树里的 `&iris` 保留了 `dma-coherent` 并把视频数据通路接到 `mc_virt SLAVE_EBI1`（板级配置在 `patches/kernel/0001`，Iris 编解码驱动修改在 `0005`）。

我目前在 Wayland 下用的 `/etc/mpv/mpv.conf`：

```ini
profile=fast
vo=gpu
gpu-api=vulkan
fbo-format=rgba8
hwdec=vaapi
```

用 Jellyfin 官方 100 Mbps 测试片（`Jellyfin_4K60_HEVC_100M.mp4`，8-bit `nv12`，144 Hz `waylandvk`）实测可以零解码丢帧跑满（无头 `ffmpeg -hwaccel vaapi` 8-bit 约 `107 fps`、10-bit 约 `103 fps`；亮屏单帧 GPU 渲染约 `1.27 ms`）。

> [!WARNING]
> **10-bit `p010` DMABUF 问题**：虽然无头 VA-API 硬解 10-bit Main 10 没问题，但亮屏时把 10-bit `vaapi[p010]` 零拷贝 DMABUF 直接导入 Turnip Vulkan，目前在 SM8475 上容易触发 SMMU / GPU 复位（和 `P010`/`TP10` modifier 处理有关）。播 10-bit HEVC 时先用回退参数：
> ```bash
> mpv --hwdec=vaapi-copy video.mkv
> ```

---

## 2. Chromium / Brave 浏览器 VA-API 4K60 与 8K30 提速（`patches/userspace/0006`）

Chromium / Brave 会复用预导出的 `NativePixmap` 缓冲池，在 `libva-v4l2`（`qcom_drv_video.so`）里触发每帧表面拷贝。默认同步 Freedreno `glCopyImageSubData` + `glFinish()` 在 8K30 下会把 `vaEndPicture()` 卡住 `16–49 ms`，并把 GPU 拉满到 `862 MHz` 与 144 Hz Wayland 合成抢资源；同时 `hevc_bitstream()` 原本会对每帧整段 250–400 KB CABAC 载荷做两遍防竞争字节剥离和回填。

合入 `patches/userspace/0006-libva-v4l2-coherent-bigcore-copy-and-hevc-fastpath.patch`（按 `cpu_capacity` 自动识别大核做 3 线程一致性拷贝，并只重写 HEVC/H.264 切片头）后，在 Brave 144 Hz + 弹幕叠层下测到的对比如下（本仓库 `0006` 数据的参考位置）：

- **4K60 HEVC**：`40–44 FPS`（GPU 拷贝 `6.3–8.3 ms`）→ **`60.0 FPS`**（拷贝中位 `1.27 ms`，GPU 降到 `252 MHz`）
- **8K30 8-bit HEVC（69 Mbps）**：`14–17 FPS`（中位 `16.3 ms` / 峰值 `90.3 ms`，GPU `862 MHz`）→ **`30.0 FPS` 零丢帧**（中位 `3.34 ms` / 峰值 `8.74 ms`，GPU 降到 `220 MHz`）
- **8K30 10-bit Main10（`P010`，99.5 MB/帧）**：`<15 FPS` → **`30.0 FPS` 零丢帧**（拷贝中位 `6.57 ms`）

---

## 3. GTK4 文字残影与 `TU_DEBUG=flushall`

在早期的 `7.3.0-rc3` 上，GTK4 窗口动态缩放偶尔会留下文字残影，所以我当时在 `/etc/environment` 里全局加了 `TU_DEBUG=flushall`。

升级到 Linux `7.3.11` 并合入 `patches/kernel/0009`（修复 Adreno 730 UBWC `SP_NC_MODE_CNTL` 恢复、GMU HFI 中断竞态与故障死锁）后，配合 Mesa `26.2.4`，我这边已经删掉了全局 `TU_DEBUG=flushall`，日常用设置、文件管理器、浏览器没再看到残影，同时消除了每次 Vulkan 绘制后的强制全刷开销（同机跑分变化见 [BENCHMARKS.md](BENCHMARKS.md)）。

如果你在较旧版本 Mesa 上还遇到文字残影，建议先对单个程序测试：

```bash
TU_DEBUG=flushall your-application
```

---

## 4. 检查 `s2idle` 是否进入 AOP 深睡

注意区分“仅息屏”和“真正挂起进 `s2idle`”。检查步骤：

1. 拔掉 USB 线和所有外设，确认没有后台音频流或摄像头占用；
2. 挂起前先读一次 `/sys/kernel/debug/qcom_stats/soc_sleep_stats` 和 `subsystem_sleep_stats`；
3. 确认 `/sys/power/mem_sleep` 为 `s2idle`，执行挂起（如 `systemctl suspend` 或 `rtcwake -m freeze -s 120`）；
4. 唤醒后再读一次 `soc_sleep_stats` / `subsystem_sleep_stats`，按前后计数差值计算驻留比例。

在我的纯电池实测里，合入 `patches/kernel/0008` 与 `0010` 后，较长的 `s2idle` 驻留大约在 `AOSD/CXSD/DDR ~80–82%`、`APSS ~95–98%`（折算待机掉电约 `1.3%/h`；面板唤醒与亮屏响应在毫秒级）。如果 `CXSD` / `AOSD` 一直为 `0%`，优先查 USB 外设、充电线或未释放的媒体流。

---

## 5. WCN6855（`ath11k_pci`）PCIe AER 告警处理

我的 WCN6855 在开启激进 PCIe L1 子状态时会反复在 `dmesg` 打 AER Correctable 告警。在 `/etc/udev/rules.d/99-y700-ath11k-aspm.rules` 写入下面这条规则关闭 `L1.1`/`L1.2`（保留常规 L1 给 `s2idle`）：

```udev
ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x17cb", ATTR{device}=="0x1103", \
  ATTR{link/l1_1_aspm}="0", ATTR{link/l1_2_aspm}="0", \
  ATTR{link/l1_1_pcipm}="0", ATTR{link/l1_2_pcipm}="0"
```

生效后我这边 `dmesg` 不再刷 AER Correctable，改完建议顺手复测一次无线吞吐和 `s2idle` 驻留。

---

## 6. Steam 与 `FEX-Emu` 通用说明

这里只记录思路，我整机里的 Steam / FEX 预配置和放大字号 HUD 不在本仓库里：

- 在 ARM64 Linux 下通过 `FEX-Emu` 跑 Steam（`SteamLinuxRuntime_4` + Proton）时，需要启用 **Vulkan Thunking** 把 Vulkan 调用直接转发给宿主机原生 ARM64 Mesa Turnip，避免在 x86 层再做图形转译；
- 长时间玩游戏时可以配合 `qcom_battmgr` 的硬件旁路（`inhibit-charge`）把电池电流压到 `0 mA`，减少电池发热导致的降频（我这边室温约 24 °C、旁路开启跑满载时电池约 28 °C）。实测游戏帧率见 [BENCHMARKS.md](BENCHMARKS.md)。

---

## 7. 相关内核补丁与专题索引

| 补丁 / 文档 | 涉及范围 | 说明 |
|---|---|---|
| `0001` / `0005` + [VPU20 与 RTC 文档](VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md) | DTS / Iris / RTC | 2 MiB `no-map` Secure ARP 硬件编码、`pmk8350_sdam_2@0x74` 硬件可写 RTC |
| `0008` | UFS / `qcom_battmgr` | UFS `850 MHz` OPP、休眠挂起修复、USB 插电唤醒 |
| `0009` | Adreno 730 (`drm/msm`) | `900 MHz` OPP、UBWC 恢复、GMU HFI 中断与故障死锁修复 |
| `0010` | `wl2864c` / `fsa4480` | 摄像头稳压器与 Type-C 音频开关休眠 PM |
| [短边 USB-C 与小鸡 G8](SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md) | 双口 USB 2.0 / `SC2150` | `TLMM GPIO 88` 切换与 `GPIO 28/29` 接管原理（自动守护进程不在本仓） |

完整桌面环境的演示与更新记录见 [rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)。
