# SM8475 VPU20 Hardware Encoding & PMK8350 Writable RTC Notes

English | [简体中文](VPU20-HW-ENCODE-AND-SDAM-RTC.zh-CN.md)

This note documents two low-level problems solved while bringing up Linux `7.3.11` on the Lenovo Legion Y700 (2023 / `TB320FC` / `SM8475`):

1. **VPU20 hardware video encoding**: Iris decode worked, but starting H.264 or HEVC encode reset the device on frame 0.
2. **PMK8350 RTC**: system time was fine once NTP synced, yet offline cold reboots jumped back to `1970-03-13`, and the raw PMIC RTC registers are read-only from HLOS.

The corresponding changes live in `patches/kernel/0001` (device tree) and `patches/kernel/0005` (`iris_secure_arp.c` and Iris encoder wiring).

---

## Part 1 — Static `2 MiB no-map` Secure ARP Pool for VPU20 Encoding

### Why Frame 0 Reset the Device

Even when encoding a plain non-secure H.264 or HEVC stream, Lenovo's signed `vpu20_4v.mbn` firmware requires `HFI_BUFFER_ARP`, which the hardware accesses through the TrustZone-owned `venus_sec_non_pixel` SMMU context (`SID 0x2184`, `VMID 0x0b`). Passing a regular HLOS DMA buffer triggers an immediate TrustZone/XPU reset on frame 0.

Early dynamic `dma_alloc_attrs()` workarounds that also dropped `dma-coherent` from `&iris` had two drawbacks:
- physical pages handed to a secure VMID remained present in the normal Linux linear map;
- dropping `dma-coherent` slowed down high-bitrate 4K60 / 8K30 decode copies.

### Implementation (`iris_secure_arp.c`)

1. **Dedicated `2 MiB no-map` reserved memory**:
   - Checking `/proc/iomem` on my `TB320FC` showed `0xb0200000..0xb7ffffff` (126 MiB) free immediately after `ramoops@b0000000..b01fffff`.
   - `sm8475-lenovo-asphalt.dts` reserves `iris_secure_arp_mem: memory@b0200000 { reg = <0x0 0xb0200000 0x0 0x200000>; no-map; };`, keeping the region out of the kernel linear map.
2. **One-time SCM assignment + fixed IOVA window**:
   - On probe, `iris_secure_arp.c` hands the 2 MiB region to the secure VMID once via `qcom_scm_assign_mem()`, maps it into the secure SMMU context across the half-open range `[0x01000000, 0x01200000)`, and sub-allocates slices with `gen_pool`.
   - When an encode session closes normally, its slice returns to the pool. If a firmware session fails to release or secure-domain state cannot be confirmed, that slice is quarantined instead of reused; if active or quarantined slices remain on device removal, the context is retained until reboot rather than calling an unsafe teardown.
3. **`&iris` keeps `dma-coherent`**:
   - Decode cache-coherence paths stay unchanged.

### Verification on `TB320FC` (Linux `7.3.11`)

Boot message:

```text
iris-secure-arp aa00000.video-codec:secure-arp: static no-map secure ARP ready: phys 0x00000000b0200000 (2048 KiB) -> IOVA 0x1000000..0x1200000
```

Encode measurements (canonical reference for this repository):
- **GStreamer (`v4l2h264enc` / `v4l2h265enc`)**: 1080p H.264 `149.0 FPS`, 1080p HEVC `242.2 FPS`, 4K HEVC (3840×2160) `79.1 FPS`
- **FFmpeg VA-API (`h264_vaapi` / `hevc_vaapi`)**: 1080p H.264 `140.7 FPS`, 1080p HEVC `246.9 FPS`

Stability checks:
- 10/10 consecutive encode session open/encode/close cycles with zero SMMU / ARP / Iris errors;
- hardware encode after `s2idle` resume passes;
- running `gst-launch-1.0 videotestsrc num-buffers=120 ! video/x-raw,format=NV12,width=1920,height=1080 ! v4l2h265enc ! fakesink` transitions `video_cc_mvs0_gdsc` / `video_cc_mvs0c_gdsc` in `/sys/kernel/debug/pm_genpd/pm_genpd_summary` from `off-0` to `on`.

### Known Limits

- Output width must be **128-pixel aligned** for `vpu20_4v.mbn`.
- SM8475 has no hardware AV1 codec.
- Any slice quarantined after an abnormal firmware failure stays unavailable until reboot.
- `0xb0200000` was chosen from `TB320FC`'s `/proc/iomem`; do not copy it blindly to another SM8475 device without auditing its memory map first.

---

## Part 2 — PMK8350 Writable RTC (`pmk8350_sdam_2@0x74`)

### Why Copying `rtc-offset@bc` Fails with `-ERANGE`

PMK8350's raw RTC registers (`0x6140`) are read-only from HLOS. Upstream `drivers/rtc/rtc-pm8xxx.c` already supports persisting a 4-byte NVMEM offset:

```text
read:  wall_time = raw_rtc + offset
write: offset    = wall_time - raw_rtc
```

At first I copied `rtc-offset@bc` from `PMK8280`/`PMK8550` (192-byte SDAM), which failed immediately with `-ERANGE`:
- `qcom-spmi-sdam.c` reads `SDAM_SIZE = 4` on PMK8350 → `nvmem->size = 4 * 32 = 128` (`0x80`);
- `drivers/nvmem/core.c` checks `offset > nvmem->size || bytes > nvmem->size - offset` before calling read/write;
- for a 4-byte cell, any offset above `0x7c` is rejected in `nvmem/core.c`.

### Why `0x74..0x77`

Checking stock DTBO and a live dump of `spmi_sdam1` (`pmk8350_sdam_2 @ 0x7100`) on `TB320FC`:
- `0x48`: `reboot_reason` (HLOS-writable)
- `0x7c`: `cl_brake` (haptics)
- `0x74..0x77`: 4 zero bytes, unused in stock DTBO, HLOS-writable, and `0x74 + 4 = 0x78 <= 0x80`.

Binding it in DTS works with unmodified upstream `rtc-pm8xxx.c`, `qcom-spmi-sdam.c`, and `nvmem/core.c`:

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

### Reboot Test Log

1. After NTP wrote offset `0x6aced8e9` (`1791940841 s`), `rtcwake -m freeze -s 30` woke the tablet on schedule.
2. Across both normal cold reboots and a 10-second hard force-reboot, `SDAM_2@0x74` kept all 4 bytes intact (not wiped by XBL/ABL), and early kernel boot restored wall-clock time before mounting rootfs or bringing up networking:
   ```text
   [    0.213146] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: registered as rtc0
   [    0.213180] rtc-pm8xxx c400000.spmi:pmic@0:rtc@6100: setting system clock to 2026-12-24T15:37:51 UTC (1798126671)
   ```
3. On dual-boot setups I tested (stock ZUI and third-party Android ROMs), Android still reads raw `0x6148` with its own `/data/vendor/time/ats_2` offset, so neither OS interferes with the other.
