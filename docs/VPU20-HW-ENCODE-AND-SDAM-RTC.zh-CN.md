# SM8475 VPU20 硬件编码与 PMK8350 可写 RTC 实现记录

[English](VPU20-HW-ENCODE-AND-SDAM-RTC.md) | 简体中文

本文记录联想拯救者 Y700 二代（`TB320FC` / `SM8475`）主线 Linux `7.3.11` 移植中两项偏底层的硬件适配工作：

1. **VPU20 硬件编码**：Iris 解码链路可用，但开启 H.264 / HEVC 编码后在第 0 帧即触发硬件复位；
2. **PMK8350 可写 RTC**：联网后系统时间正常，但断网冷启会回落至 `1970-03-13`，且 PMIC 原始时钟寄存器对 HLOS 只读。

对应的内核改动在 `patches/kernel/0001`（设备树）和 `patches/kernel/0005`（`iris_secure_arp.c` 及 Iris 编码接线）。

---

## 一、VPU20 硬件编码：2 MiB `no-map` 静态 Secure ARP 内存池

### 为什么编码第一帧就会复位

哪怕编码的是普通非加密 H.264 / HEVC 视频流，联想签名版 `vpu20_4v.mbn` 固件依然要求分配 `HFI_BUFFER_ARP`，而且硬件会通过 TrustZone 管理的 `venus_sec_non_pixel` SMMU 上下文（`SID 0x2184`，`VMID 0x0b`）访问这块缓冲。把普通 HLOS DMA 内存递过去，第 0 帧就会触发 TrustZone / XPU 保护复位。

如果为了图省事走动态 `dma_alloc_attrs()` 并顺手去掉 `&iris` 的 `dma-coherent`，会有两个麻烦：
- 这段已经交给安全 VMID 的物理页还留在 Linux 常规线性映射里；
- 去掉 `dma-coherent` 会影响高码率 4K60 / 8K30 解码的一致性拷贝路径。

### 现在的做法（`iris_secure_arp.c`）

1. **划出一块 `2 MiB no-map` 保留物理内存**：
   - 在我的 `TB320FC` 上核对 `/proc/iomem`，`ramoops@b0000000..b01fffff` 后面 `0xb0200000..0xb7ffffff` 是一段连续的 126 MiB 空闲物理内存；
   - 在 `sm8475-lenovo-asphalt.dts` 里声明 `iris_secure_arp_mem: memory@b0200000 { reg = <0x0 0xb0200000 0x0 0x200000>; no-map; };`，让这段内存不进入内核线性映射。
2. **驱动探测时一次性 SCM 授权 + 固定 IOVA 区间**：
   - probe 阶段通过 `qcom_scm_assign_mem()` 把这 2 MiB 移交给安全域，并映射到安全 SMMU 上下文的半开区间 `[0x01000000, 0x01200000)`，再用 `gen_pool` 按会话切分；
   - 正常情况下，编码会话结束后把对应的 IOVA 切片归还给内存池。如果固件会话释放失败或安全域状态无法确认，驱动会把该段切片标记隔离、不再复用；设备卸载时如果还有活动或被隔离的切片，会保留上下文直到重启，避免触发非法回收或 `gen_pool_destroy()` 报错。
3. **保留 `&iris` 的 `dma-coherent`**：
   - 不改动解码链路的一致性属性。

### 在 `TB320FC` 上的测试结果（Linux `7.3.11`）

启动日志：

```text
iris-secure-arp aa00000.video-codec:secure-arp: static no-map secure ARP ready: phys 0x00000000b0200000 (2048 KiB) -> IOVA 0x1000000..0x1200000
```

编码基准（作为本仓库 VPU20 编码数据的参考位置）：
- **GStreamer（`v4l2h264enc` / `v4l2h265enc`）**：1080p H.264 `149.0 FPS`，1080p HEVC `242.2 FPS`，4K HEVC（3840×2160）`79.1 FPS`
- **FFmpeg VA-API（`h264_vaapi` / `hevc_vaapi`）**：1080p H.264 `140.7 FPS`，1080p HEVC `246.9 FPS`

复现与稳定性验证：
- 连续 10 次会话打开/编码/关闭，无 SMMU / ARP / Iris 报错；
- `s2idle` 休眠唤醒后再次执行硬件编码通过；
- 跑 `gst-launch-1.0 videotestsrc num-buffers=120 ! video/x-raw,format=NV12,width=1920,height=1080 ! v4l2h265enc ! fakesink` 时，可以观察到 `/sys/kernel/debug/pm_genpd/pm_genpd_summary` 中 `video_cc_mvs0_gdsc` / `video_cc_mvs0c_gdsc` 从 `off-0` 切到 `on`。

### 已知限制

- 固件要求输出宽度按 **128 像素对齐**；
- SM8475 芯片没有 AV1 硬件编解码模块；
- 异常释放被隔离的切片要等重启才会归还，正常会话退出不受影响；
- `0xb0200000` 是对照 `TB320FC` 的 `/proc/iomem` 选的地址，移植到其他 SM8475 机型前必须重新核对内存布局，不能照抄。

---

## 二、PMK8350 硬件可写 RTC（`pmk8350_sdam_2@0x74`）

### 为什么照抄 `rtc-offset@bc` 会报 `-ERANGE`

PMK8350 的原始 RTC 寄存器（`0x6140`）被 TrustZone / AOP 锁成了 HLOS 只读。好在上游 `drivers/rtc/rtc-pm8xxx.c` 本身就支持通过 NVMEM 保存 4 字节时间偏移：

```text
读时间：wall_time = raw_rtc + offset
写时间：offset    = wall_time - raw_rtc
```

我最开始参考了 `PMK8280` / `PMK8550`（192 字节 SDAM）的 `rtc-offset@bc`，结果在 PMK8350 上直接返回 `-ERANGE`。翻驱动才看到原因：
- `qcom-spmi-sdam.c` 从 PMK8350 读出的 `SDAM_SIZE = 4`，对应 `nvmem->size = 4 * 32 = 128`（`0x80`）；
- 上游 `drivers/nvmem/core.c` 会在读写前检查 `offset > nvmem->size || bytes > nvmem->size - offset`；
- 所以对 4 字节单元来说，偏移大于 `0x7c` 都会在 NVMEM 核心层被挡掉。

### 选 `0x74..0x77` 的依据

核对原厂 DTBO 和本机 `spmi_sdam1`（`pmk8350_sdam_2 @ 0x7100`）转储：
- `0x48`：`reboot_reason`（HLOS 可写）
- `0x7c`：`cl_brake`（马达）
- `0x74..0x77`：4 字节全零，原厂 DTBO 没占用，HLOS 可写，且 `0x74 + 4 = 0x78 <= 0x80`。

直接在设备树里挂上即可，不需要改任何一行 `rtc-pm8xxx.c`、`qcom-spmi-sdam.c` 或 `nvmem/core.c`：

```dts
&pmk8350_rtc {
	nvmem-cells = <&rtc_offset>;
	nvmem-cell-names = "offset";
	status = "okay";
};

&pmk8350_sdam_2 {
	rtc_offset: rtc-offset@74 {
		reg = <0x74 0x4>;
	};
};
```

### 重启测试记录

1. 校时写入偏移 `0x6aced8e9`（`1791940841 s`）后，`rtcwake -m freeze -s 30` 可以正常按时唤醒；
2. 常规冷重启和长按电源键 10 秒强制重启后，`SDAM_2@0x74` 里的 4 字节偏移未被 XBL / ABL 清零，内核在挂载根文件系统和联网之前就从 `rtc0` 恢复了系统时间：
   ```text
   [    0.213146] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: registered as rtc0
   [    0.213180] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: setting system clock to 2026-12-24T15:37:51 UTC (1798126671)
   ```
3. 在我的双系统测试里，Android 侧（原厂 ZUI 以及我自测的第三方安卓 ROM）仍然只读原始寄存器 `0x6148` 再叠自己的 `/data/vendor/time/ats_2` 偏移，两边互不干扰。
