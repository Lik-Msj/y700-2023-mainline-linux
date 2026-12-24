# Clean-Room SM8475 VPU20 Hardware Encoding (`2 MiB no-map` Static Secure ARP) & PMK8350 Hardware Writable RTC (`sdam_2@0x74`)

English | [简体中文](VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)

Two hardware features on the **Lenovo Legion Y700 (2023 / `TB320FC` / Snapdragon 8+ Gen 1 `SM8475`)** were widely assumed to be blocked on mainline Linux due to Qualcomm TrustZone / PMIC security boundaries:

1. **Qualcomm Iris VPU20 Gen2 Hardware Video Encoding** (previously disabled because `HFI_BUFFER_ARP` accesses a TrustZone-owned SMMU context);
2. **Hardware Writable PMK8350 RTC** (previously read-only in HLOS, causing offline cold reboots to start at `1970-03-13` until NTP synced).

In our **Linux `7.3.11`** patch series (`patches/kernel/0001` & `0005`), both are solved cleanly and verified directly on physical `TB320FC` silicon.

---

## Part 1 — Clean-Room `2 MiB no-map` Static Secure ARP for VPU20 Hardware Encoding

### Why VPU20 Encoding Previously Failed

When encoding even a non-secure H.264 or HEVC stream, Lenovo's signed `vpu20_4v.mbn` firmware strictly demands `HFI_BUFFER_ARP`, which hardware accesses through the TrustZone-owned `venus_sec_non_pixel` SMMU context (`SID 0x2184`, `VMID 0x0b`). Passing a standard HLOS DMA buffer triggers an immediate TrustZone/XPU reset on frame 0.

Early workarounds tried dynamic `dma_alloc_attrs()` paired with removing `dma-coherent` from `&iris`, which carried two serious flaws:
- Linux kept linear-map kernel aliases to physical pages assigned to a secure VMID (`VMID 0x0b`), risking speculative-access XPU violations;
- Removing `dma-coherent` degraded high-bitrate 4K60/8K30 decode coherence and forced expensive manual cache maintenance.

### Our Clean-Room Architecture (`iris_secure_arp.c`)

1. **Dedicated `2 MiB no-map` Carved-Out Physical Memory**:
   - Inspecting live `/proc/iomem` confirmed `0xb0200000..0xb7ffffff` is 126 MiB of clean free RAM immediately following `ramoops@b0000000..b01fffff`.
   - `sm8475-lenovo-asphalt.dts` reserves `iris_secure_arp_mem: memory@b0200000 { reg = <0x0 0xb0200000 0x0 0x200000>; no-map; };` — completely outside the Linux linear map (zero alias risk).
2. **Static SCM Ownership + Fixed IOVA Window**:
   - On probe, `iris_secure_arp.c` assigns the `2 MiB` carved-out region once via `qcom_scm_assign_mem()` to `QCOM_SCM_VMID_CP_SEC_DISPLAY` / `CP_NON_PIXEL` and maps it into the secure SMMU context at a fixed IOVA window (`0x1000000..0x1200000`), backed by a `gen_pool` sub-allocator.
   - If a firmware session faults or fails to release cleanly, leaked slices are **quarantined** rather than calling `gen_pool_destroy()` or unsafe SCM rollback—preventing kernel `BUG_ON` or XPU faults.
3. **`&iris` Stays `dma-coherent`**:
   - Decode coherence and zero-overhead `libva-v4l2` 4K60/8K30 fast paths remain 100% intact.

### Live Verification on `TB320FC` (`Linux 7.3.11`)

- Boot log:
  ```text
  iris-secure-arp aa00000.video-codec:secure-arp: static no-map secure ARP ready: phys 0x00000000b0200000 (2048 KiB) -> IOVA 0x1000000..0x1200000
  ```
- **GStreamer VPU20 (`v4l2h264enc` / `v4l2h265enc`)**:
  - 1080p H.264: **`149.0 FPS`**
  - 1080p HEVC: **`242.2 FPS`**
  - 4K HEVC (3840×2160): **`79.1 FPS`**
- **FFmpeg VA-API (`h264_vaapi` / `hevc_vaapi`)**:
  - 1080p H.264 VA-API: **`140.7 FPS`**
  - 1080p HEVC VA-API: **`246.9 FPS`**
- **Stress & Sleep Stability**:
  - **10/10** consecutive encode session open/close reuses with **0 SMMU / ARP / Iris errors**;
  - Post-`s2idle` resume hardware H.264 encode: **PASS**;
  - Hardware power domain `video_cc_mvs0_gdsc` / `video_cc_mvs0c_gdsc` verified transitioning `off-0 → on` during live `y700-camera` recording (`● HW` indicator).
- **Silicon Note**: VPU20 supports H.264 & HEVC hardware encoding with 128-pixel width alignment; SM8475 silicon has no AV1 hardware codec.

---

## Part 2 — PMK8350 Hardware Writable RTC via `pmk8350_sdam_2@0x74`

### The `nvmem->size = 0x80` Trap on PMK8350

On SM8475, the PMK8350 raw RTC time registers (`0x6140`) are locked read-only to HLOS by TrustZone/AOP. Upstream `drivers/rtc/rtc-pm8xxx.c` already supports storing a 4-byte `offset = wall_time - raw_rtc` in an SPMI SDAM `nvmem` cell (`nvmem-cell-names = "offset"`).

However, copying the `rtc-offset@bc` offset used on 192-byte `PMK8280`/`PMK8550` SDAM blocks **silently fails with `-ERANGE` on PMK8350**:
- `qcom-spmi-sdam.c` reads `SDAM_SIZE = 4` → `nvmem->size = 4 * 32 = 128 (0x80)`.
- `drivers/nvmem/core.c` validates `offset > nvmem->size || bytes > nvmem->size - offset` before calling `sdam_read()`/`sdam_write()`.
- Therefore, any offset `>= 0x7d` is rejected by `nvmem/core.c` with `-ERANGE`!

### The Clean Solution (`0x74..0x77`)

Auditing both Lenovo's stock DTBO and live `spmi_sdam1` (`pmk8350_sdam_2 @ 0x7100`) dumps on `TB320FC` showed:
- `0x48`: `reboot_reason` (HLOS-writable)
- `0x7c`: `cl_brake` (haptics)
- **`0x74..0x77`**: 4 bytes, all-zero, unused by stock DTBO, HLOS-writable, and satisfies `0x74 + 4 = 0x78 <= 0x80`!

Binding `rtc_offset: rtc-offset@74 { reg = <0x74 0x4>; };` inside `&pmk8350_sdam_2` works with **100% unmodified upstream `rtc-pm8xxx.c`, `qcom-spmi-sdam.c`, and `nvmem/core.c`**.

### Live Persistence Proof on `TB320FC`

1. After NTP sync wrote offset `0x6aced8e9` (`1791940841 s`) into `pmk8350_sdam_2@0x74`, `rtcwake -m freeze -s 30` scheduled and woke cleanly using real 2026 wall-clock alarm time.
2. Across **both normal cold reboot and a 10-second hard force-reboot**, `SDAM_2@0x74` retained `e9 d8 ce 6a` intact (never cleared by XBL/ABL), and early kernel boot set accurate time **before rootfs mount or networking**:
   ```text
   [    0.213146] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: registered as rtc0
   [    0.213180] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: setting system clock to 2026-12-24T15:37:51 UTC (1798126671)
   ```
3. Dual-boot friendly: Stock Android / ColorOS 17 still reads raw `0x6148` plus its own `/data/vendor/time/ats_2` offset, so both OSes coexist without conflict.

---

*For the full Y700 Linux system showcase, live progress log, and companion guides, visit [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/).*
