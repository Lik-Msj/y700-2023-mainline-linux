# 自研洁净版 SM8475 VPU20 硬件编码（`2 MiB no-map` 静态 Secure ARP）与 PMK8350 硬件可写 RTC（`sdam_2@0x74`）实战

[English](VPU20-HW-ENCODE-AND-SDAM-RTC.md) | 简体中文

在**联想拯救者 Y700 二代（2023 / `TB320FC` / 骁龙 8+ Gen 1 `SM8475`）**主线 Linux 移植中，有两项能力此前一直被社区视为高通 TrustZone / PMIC 权限封锁的硬骨头：

1. **高通 Iris VPU20 Gen2 硬件视频编码**（此前因 `HFI_BUFFER_ARP` 访问 TrustZone 管理的 SMMU 上下文，被迫禁用编码器）；
2. **PMK8350 硬件可写 RTC 墙钟**（此前 HLOS 侧原始时钟寄存器只读，每次断网冷开机都掉回 `1970-03-13`）。

在本次 **Linux `7.3.11`** 补丁集（`patches/kernel/0001` 与 `0005`）中，我们以完全洁净的内核方案同时攻克了这两项，并在物理 `TB320FC` 真机上通过全量实测验证。

---

## 一、自研 `2 MiB no-map` 静态 Secure ARP：打通 VPU20 硬件编码并保留 `dma-coherent`

### 为什么此前 VPU20 硬编会直接复位？

即使编码普通的非安全 H.264 / HEVC 视频流，联想签名版 `vpu20_4v.mbn` 固件也强制要求分配 `HFI_BUFFER_ARP`，且硬件会通过 TrustZone 所属的 `venus_sec_non_pixel` SMMU 上下文（`SID 0x2184`，`VMID 0x0b`）访问该缓冲区。直接传入普通 HLOS DMA 缓冲会在第 0 帧触发 TrustZone / XPU 保护复位。

早期过渡做法依赖动态 `dma_alloc_attrs()` 并被迫删掉 `&iris` 的 `dma-coherent`，存在两处明显隐患：
- Linux 仍保留指向安全物理页的内核线性映射别名，存在推测执行触碰 XPU 的风险；
- 删掉 `dma-coherent` 会拉低 4K60 / 8K30 高码率硬解的一致性拷贝效率。

### 我们的洁净架构设计（`iris_secure_arp.c`）

1. **独立 `2 MiB no-map` 静态保留物理内存**：
   - 核查真机 `/proc/iomem` 确认 `ramoops@b0000000..b01fffff` 之后的 `0xb0200000..0xb7ffffff` 为连续 126 MiB 干净空闲内存；
   - 在 `sm8475-lenovo-asphalt.dts` 中静态划出 `iris_secure_arp_mem: memory@b0200000 { reg = <0x0 0xb0200000 0x0 0x200000>; no-map; };`，彻底排除在内核线性映射之外，零别名隐患。
2. **一次性 SCM 授权 + 固定 IOVA 窗口 + 异常隔离**：
   - 驱动探测阶段一次性通过 `qcom_scm_assign_mem()` 完成安全域移交，并固定映射至安全 SMMU 上下文的 `IOVA 0x1000000..0x1200000`，上层通过 `gen_pool` 按需切分；
   - 若会话异常释放失败，驱动采用**隔离（quarantine）策略**保留该段不再回收，绝不调用危险回滚或触发 `gen_pool_destroy()` 崩溃。
3. **完整保留 `&iris` `dma-coherent`**：
   - 4K60 100 Mbps 与 8K30 浏览器硬解快路径零回退。

### `TB320FC` 真机实测数据（Linux `7.3.11`）

- 启动内核日志：
  ```text
  iris-secure-arp aa00000.video-codec:secure-arp: static no-map secure ARP ready: phys 0x00000000b0200000 (2048 KiB) -> IOVA 0x1000000..0x1200000
  ```
- **GStreamer VPU20（`v4l2h264enc` / `v4l2h265enc`）**：
  - 1080p H.264：**`149.0 FPS`**
  - 1080p HEVC：**`242.2 FPS`**
  - 4K HEVC（3840×2160）：**`79.1 FPS`**
- **FFmpeg VA-API（`h264_vaapi` / `hevc_vaapi`）**：
  - 1080p H.264 VA-API：**`140.7 FPS`**
  - 1080p HEVC VA-API：**`246.9 FPS`**
- **稳定性实测**：
  - 连续 **10/10** 次会话创建/释放复用，**0 SMMU / ARP / Iris 报错**；
  - `s2idle` 深度休眠唤醒后执行 VPU20 硬编：**PASS**；
  - 原生相机 `y700-camera` 录像期间实测 `video_cc_mvs0_gdsc` / `video_cc_mvs0c_gdsc` 硬件电源域由 `off-0 → on` 激活（界面显示 `● HW` 标识）。
- **芯片物理边界说明**：VPU20 硬件支持 H.264 / HEVC 编码（要求编码宽度按 128 像素对齐）；SM8475 芯片本身不包含 AV1 硬件编解码模块。

---

## 二、PMK8350 硬件可写 RTC（`pmk8350_sdam_2@0x74`）

### PMK8350 上容易踩坑的 `nvmem->size = 0x80` 边界

SM8475 平台的 PMK8350 原始 RTC 寄存器（`0x6140`）被 TrustZone/AOP 锁为 HLOS 只读。主线 `drivers/rtc/rtc-pm8xxx.c` 原生支持在 SPMI SDAM 中挂一个 4 字节 `nvmem` 单元（`nvmem-cell-names = "offset"`），读写时自动计算 `offset = wall_time - raw_rtc`。

但如果照搬 192 字节 SDAM 机型（如 `PMK8280`/`PMK8550`）的 `rtc-offset@bc`，在 PMK8350 上会**直接报 `-ERANGE` 失败**：
- `qcom-spmi-sdam.c` 读出 PMK8350 的 `SDAM_SIZE = 4`，因此 `nvmem->size = 4 * 32 = 128 (0x80)`；
- 上游 `drivers/nvmem/core.c` 在调用读写回调前会校验 `offset > nvmem->size || bytes > nvmem->size - offset`；
- 任何 `>= 0x7d` 的偏移都会在 `nvmem` 核心层被直接拒绝！

### 零改动上游驱动的干净落点：`0x74..0x77`

对照原厂 DTBO 与真机 `spmi_sdam1`（`pmk8350_sdam_2 @ 0x7100`）全量转储：
- `0x48`：`reboot_reason`（HLOS 可写）
- `0x7c`：`cl_brake`（马达）
- **`0x74..0x77`**：4 字节全零、原厂 DTBO 未使用、HLOS 可写，且满足 `0x74 + 4 = 0x78 <= 0x80`！

在 `&pmk8350_sdam_2` 下声明 `rtc_offset: rtc-offset@74 { reg = <0x74 0x4>; };`，**无需改动任何一行上游 `rtc-pm8xxx.c`、`qcom-spmi-sdam.c` 或 `nvmem/core.c`** 即可直接工作。

### `TB320FC` 跨冷重启 + 跨强重启实测铁证

1. 校时自动向 `pmk8350_sdam_2@0x74` 写入偏移 `0x6aced8e9`（`1791940841 s`）后，执行 `rtcwake -m freeze -s 30` 可直接使用真实 2026 年硬件闹钟准时唤醒；
2. 经历**常规冷重启与 10 秒长按电源键强制重启**后，`SDAM_2@0x74` 中的 `e9 d8 ce 6a` 依然完好保留（未被 XBL/ABL 清零），内核在挂载 rootfs 与联网前的 **`t=0.21s`** 直接还原真实时间：
   ```text
   [    0.213146] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: registered as rtc0
   [    0.213180] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: setting system clock to 2026-12-24T15:37:51 UTC (1798126671)
   ```
3. **双系统零冲突**：原厂安卓 / ColorOS 17 依然只读原始 `0x6148` 并叠加自身 `/data/vendor/time/ats_2` 偏移，双方互不干扰。

---

*完整项目介绍、实机演示与开发进度见官网：[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)。*
