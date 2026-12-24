# 桌面、影音与游戏底层调优笔记（SM8475 / Adreno 730）

[English](TUNING-NOTES.md) | 简体中文

本文整理了几项在**联想拯救者 Y700 二代（`TB320FC`）**真机（**Linux `7.3.11`** + Ubuntu 26.04.1 LTS ARM64 GNOME 50.1 Wayland + Mesa `26.2.4` Turnip）上实测验证的底层运行参数与踩坑记录，供按 [MANUAL-INSTALL.zh-CN.md](MANUAL-INSTALL.zh-CN.md) 自行折腾的开发者参考。

---

## 1. 100 Mbps 4K 60fps HEVC 零丢帧硬解（`mpv` + Iris VA-API）

合入 `patches/kernel/0005`（启用 `dma-coherent` 并路由至 `mc_virt SLAVE_EBI1`）后，高通 Iris VPU20 在高码率 4K60 H.265/HEVC 上拥有充足的硬件余量：使用 Jellyfin 官方 100 Mbps 测试片执行无头 `ffmpeg -hwaccel vaapi` 基准，8-bit Main 可达 `107 fps（1.79×）`，10-bit Main 10 可达 `103 fps（1.72×）`。

要在 144 Hz Wayland 桌面下实现无卡顿、零解码丢帧的实机播放，建议在 `/etc/mpv/mpv.conf` 中使用 Vulkan 渲染与 `rgba8` 帧缓冲配置：

```ini
# SM8475 高通 Iris VA-API + Adreno 730 Wayland Vulkan 零丢帧配置
profile=fast
vo=gpu
gpu-api=vulkan
fbo-format=rgba8
hwdec=vaapi
```

**实机实测结果**（`Jellyfin_4K60_HEVC_100M.mp4`，3840×2160 @ 60 fps，均码 99.9 Mbps / 峰值 114.3 Mbps，8-bit `nv12`，`waylandvk` 143.999 Hz）：
- `HW: vaapi` 全程生效；
- `Dropped Frames: 0 (decoder)`（稳态输出零丢帧）；
- 单帧 GPU 渲染耗时约 `1.27 ms`（重绘 `0.50 ms`）。

> [!WARNING]
> **10-bit `p010` DMABUF 导入注意事项**：虽然无头 VA-API 可稳定以 `103 fps` 硬解 10-bit `Main 10` 片源，但在亮屏状态下直接将 10-bit `vaapi[p010]` 零拷贝 DMABUF 导入 Mesa Turnip Vulkan 目前可能触发 SM8475 SMMU/GPU 复位（与 `P010`/`TP10` modifier 协商相关）。在桌面使用 `mpv` 直接播放 10-bit HEVC 片源时，建议显式使用 `--hwdec=vaapi-copy` 规避，待上游 Turnip 完善支持后再切回零拷贝。

### 浏览器 4K60 与 8K30 VA-API 提速（`patches/userspace/0006`）

Chromium / Brave 复用预导出的 `NativePixmap` 缓冲池，会在 `libva-v4l2`（`qcom_drv_video.so`）内触发每帧持久表面拷贝。在 SM8475（`dma-coherent` Iris + `MSM_BO_CACHED_COHERENT` 一致性 GEM）上，原有同步 Freedreno `glCopyImageSubData` + `glFinish()` 路径在 8K30 下会使 `vaEndPicture()` 阻塞 `16–49 ms` 并把 GPU 顶满至 `862 MHz`，与 144 Hz Wayland 浏览器合成产生严重抢占；同时 `hevc_bitstream()` 每帧都会对整段 250–400 KB CABAC 载荷做两遍逐字节防竞争字节剥离与回填。

合入 `patches/userspace/0006-libva-v4l2-coherent-bigcore-copy-and-hevc-fastpath.patch` 后，通过 `cpu_capacity` 自动发现大核并启用 3 大核工作窃取一致性拷贝与比特级等价的 HEVC/H.264 切片头快路径，Brave 144 Hz 弹幕叠层下实测提升显著：

- **4K60 HEVC + 144 Hz 弹幕**：`40–44 FPS`（GPU 拷贝 `6.3–8.3 ms`）→ **锁满 `60.0 FPS`**（拷贝中位 `1.27 ms`，GPU 降至 `252 MHz`）
- **8K30 8-bit HEVC（69 Mbps）+ 144 Hz 弹幕**：`14–17 FPS`（中位 `16.3 ms` / 峰值 `90.3 ms`，GPU `862 MHz`）→ **锁满 `30.0 FPS` 零丢帧**（中位 `3.34 ms` / 峰值 `8.74 ms`，GPU 降至 `220 MHz`）
- **8K30 10-bit Main10（`P010`，99.5 MB/帧）+ 144 Hz 弹幕**：`<15 FPS` → **锁满 `30.0 FPS` 零丢帧**（拷贝中位 `6.57 ms`）

---

## 2. Adreno 730 `900 MHz`（`TURBO_L1`）与摘除全局 `TU_DEBUG=flushall`

早期 `7.3.0-rc3` 阶段曾在 `/etc/environment` 全局配置 `TU_DEBUG=flushall` 以规避 Adreno 730 Turnip 下 GTK4 动态缩放文字残影。在 **Linux `7.3.11` + `patches/kernel/0009`**（补齐 Adreno 730 UBWC `SP_NC_MODE_CNTL` 恢复与 GMU HFI/死锁修复）配合 Mesa `26.2.4` Turnip 上实测：

- **摘除全局 `TU_DEBUG=flushall` 后，桌面 GTK4 应用（设置、文件管理器、浏览器、相机）已无文字残影或条纹**，同时消除每次 Vulkan 绘制后的强制 UCHE/CCU 全刷开销；
- 叠加解锁 Adreno 730 **`900 MHz`（`TURBO_L1`）**，同机离屏 `glmark2` 基准下 GLES 综合分提升 **`+31.8%`**（`337 → 444`，`[build]` 几何上传 `320 → 799 FPS`），Turnip Vulkan `[build]` 提升 **`+16.5%`**（`502 → 585 FPS`）。
- 若你在较老版本 Mesa 上遇到 GTK4 异常，仍可单独在 `~/.config/environment.d/` 按需重新开启 `TU_DEBUG=flushall`。

---

## 3. ARM64 Steam 与 FEX-Emu 原生 Turnip Vulkan Thunking

在 ARM64 Linux 平板上通过 `FEX-Emu` 运行 Steam（`SteamLinuxRuntime_4` + Proton）Windows x86_64 游戏时：

- **启用 Vulkan Thunking 直通宿主机 ARM64 Mesa Turnip**：避免在 x86 转译层内部再做图形驱动转译，将 Vulkan 调用直接转发给宿主机原生 ARM64 Mesa `26.2.4` Turnip，大幅降低 CPU 开销；
- **搭配 PMIC 硬件旁路供电**：通过 `qcom_battmgr` 开启 `inhibit-charge`（电池净电流 `0 mA`），长时间高负载游戏时电池温度可稳定在约 `28 °C`，减少整机积热导致的 SM8475 大核降频；
- **实机参考**：《只狼：影逝二度》在物理 `TB320FC` 真机上可稳定运行在 `35–42 FPS`。

---

## 4. `s2idle` 深度休眠与 Wi-Fi 6E `ath11k` 核验

### 验证 SM8475 AOP 真深睡

拔掉 USB 后静置息屏 60–300 秒，读取 `/sys/kernel/debug/qcom_stats/soc_sleep_stats` 与 `subsystem_sleep_stats`：

- 合入 `patches/kernel/0008` 后的纯电池实测驻留参考：**`AOSD ≥ 80%`**、**`CXSD ≥ 80%`**、**`DDR LPM ≥ 80%`**、**`APSS ≥ 95%`**（折算待机约 `1.3%/小时`，短按电源键亮屏 `< 7 ms`）。
- 若 `CXSD`/`AOSD` 长期为 `0%`，优先排查是否仍插着 USB 数据线、外设或存在未释放的音频/摄像头流。

### 消除 WCN6855（`ath11k_pci`）PCIe 可纠正告警

板载 WCN6855 Wi-Fi 6E 网卡在启用激进 PCIe L1 子状态时易在 `dmesg` 刷出 AER Correctable 告警。为 `ath11k_pci` 设备关闭 `L1.1`/`L1.2` 子状态（保留常规 L0s/L1）即可彻底消除日志告警，同时不影响 `s2idle` 深度休眠与无线吞吐（实测 `869 Mbps` 下行、`0` 重传）。

---

## 5. VPU20 硬件编码、PMK8350 硬件可写 RTC、UFS `850 MHz` 与 Adreno 730 稳定性修复（`0001 / 0005 / 0008–0010`）

- **自研洁净版 VPU20 硬件编码（`0005`）**：使用独立 **`2 MiB no-map`** 静态 Secure ARP 物理池（`0xb0200000` → IOVA `0x1000000..0x1200000`，`iris_secure_arp.c`），完整保留 `&iris` `dma-coherent`（1080p H.264 `149 FPS`、1080p HEVC `242 FPS`、4K HEVC `79.1 FPS`、VA-API HEVC `246.9 FPS`）。注意 `vpu20_4v.mbn` 要求编码宽度按 128 像素对齐。详见 **[VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md](VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)**。
- **PMK8350 硬件可写 RTC（`0001`）**：通过 `pmk8350_sdam_2` 的 `rtc-offset@74` 持久保存 4 字节偏移，跨冷重启与 10 秒强重启保真，内核 `t=0.21s` 直接还原真实 2026 年时间。详见 **[VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md](VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)**。
- **UFS `850 MHz` Turbo 与 USB 插电唤醒（`0008`）**：解锁 UFS `850 MHz` 频点（冷读 `1,407–1,619 MB/s`、直写 `474–798 MB/s`，经 `s2idle` 唤醒 SHA-256 校验零错），并在 `qcom_battmgr` 补齐 USB 插电唤醒源。
- **Adreno 730 UBWC 花屏与 GMU HFI/死锁修复（`0009`）**：修正 `a6xx_set_ubwc_config()` 顺序并加入 `a730_pwrup_reglist`（计算误码率 `0.00%`），收敛 `a6xx_hfi_irq()` 中断确认至 `A6XX_HFI_IRQ_MASK`（`0` 次异常 `hfi` 中断），消除 `adreno_fault_handler()` AB-BA 死锁。
- **摄像头稳压器与 Type-C 开关休眠 PM（`0010`）**：为 `wl2864c-regulator` 与 `fsa4480` 补齐 `SYSTEM_SLEEP_PM_OPS`。

---

## 6. 短边 USB 2.0 开关（`TLMM GPIO 88`）与小鸡 G8 免搭电直连修复

联想原厂 `ucsi_glink.ko` 将共享 DWC3 的双口 USB 2.0 `D+/D-` 切换开关 `TLMM GPIO 88`（`0 = 长边 C1`，`1 = 短边 C2`）硬编码在驱动内且未写入 DTS，并配套了 `eusb2_repeater@4f` 的 C1/C2 两组均衡参数；同时，签名版 ADSP 固件 `adsp.b14` 在驱动短边南芯 `SC2150` 时存在 `VCONN` 时序缺陷，导致冷启动呈现 `CC1=Ra, CC2=Rd` 的直通充电手柄（如盖世小鸡 G8）在开启 5V 后 `2.5 ms` 即掉线循环。

完整硬件引脚图、ADSP ULOG 实机抓包、`adsp.b14` 反汇编证据以及零误伤的 `TLMM GPIO 28/29` 纯软件接管机制（支持短边裸夹 G8 与长边 `0 mA` 旁路供电并发），请阅读专项技术文档：**[SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md](SHORT-EDGE-USB-AND-G8-FIX.zh-CN.md)**。

---

## 想进一步了解完整整机工程？

受限于版权与安全性边界，本 GitHub 仓库仅发布开源内核补丁与 DIY 技术文档。若想进一步了解我们在 Y700 Linux 整机系统上的完整功能设计、实机演示视频与更新进度，请访问 **[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)**。
