# Desktop, Media & Gaming Tuning Notes (SM8475 / Adreno 730)

English | [简体中文](TUNING-NOTES.zh-CN.md)

These notes document practical low-level runtime settings verified on physical **Lenovo Legion Y700 (2023 / `TB320FC`)** hardware running **Linux `7.3.11`**, Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland), and Mesa `26.2.4` Turnip. They complement the DIY bring-up steps in [MANUAL-INSTALL.md](MANUAL-INSTALL.md).

---

## 1. Zero-Drop 100 Mbps 4K 60fps HEVC Hardware Decode (`mpv` + Iris VA-API)

With `patches/kernel/0005` (`dma-coherent` + `mc_virt SLAVE_EBI1`), Qualcomm Iris VPU20 decodes high-bitrate 4K 60fps H.265/HEVC well ahead of real time (`107 fps / 1.79×` for 8-bit Main and `103 fps / 1.72×` for 10-bit Main 10 in headless `ffmpeg -hwaccel vaapi` benchmarks on official Jellyfin 100 Mbps test clips).

For smooth live 144 Hz Wayland playback without compositor/swapchain stalls, use Vulkan presentation with an 8-bit render target in `/etc/mpv/mpv.conf`:

```ini
# SM8475 Qualcomm Iris VA-API + Adreno 730 Wayland Vulkan profile
profile=fast
vo=gpu
gpu-api=vulkan
fbo-format=rgba8
hwdec=vaapi
```

**Measured live playback result** (`Jellyfin_4K60_HEVC_100M.mp4`, 3840×2160 @ 60 fps, 99.9 Mbps avg / 114.3 Mbps peak, 8-bit `nv12` over `waylandvk` at 143.999 Hz):
- `HW: vaapi` active
- `Dropped Frames: 0 (decoder)`
- Steady-state GPU frame timing: `~1.27 ms` fresh / `0.50 ms` redraw

> [!WARNING]
> **10-bit `p010` DMABUF caveat on Turnip Vulkan:** Although headless VA-API decodes 10-bit HEVC (`Main 10`) cleanly at `103 fps`, directly importing zero-copy `vaapi[p010]` DMABUF surfaces into Mesa Turnip Vulkan on an active display currently risks an SMMU/GPU reset on SM8475 (likely due to `P010`/`TP10` modifier handling). For 10-bit HEVC live playback in `mpv`, pass `--hwdec=vaapi-copy` until upstream Turnip `p010` import matures.

### Browser 4K60 & 8K30 VA-API Acceleration (`patches/userspace/0006`)

Chromium/Brave's cached `NativePixmap` pool triggers persistent surface copies inside `libva-v4l2` (`qcom_drv_video.so`). On SM8475 (`dma-coherent` Iris + `MSM_BO_CACHED_COHERENT` GEM buffers), the default synchronous Freedreno `glCopyImageSubData` + `glFinish()` path stalls `vaEndPicture()` for `16–49 ms` at 8K30 while saturating the GPU at `862 MHz` against 144 Hz Wayland compositing. Additionally, `hevc_bitstream()` previously stripped and re-inserted emulation-prevention bytes across the entire 250–400 KB CABAC payload per frame.

Applying `patches/userspace/0006-libva-v4l2-coherent-bigcore-copy-and-hevc-fastpath.patch` adds big-core-pinned (`cpu_capacity` auto-discovered, 3 big cores by default) work-stealing coherent CPU copy plus a bit-exact HEVC/H.264 slice-header fast path:

- **Brave 4K60 HEVC + 144 Hz overlay**: `40–44 FPS` (`6.3–8.3 ms` GPU copy) → **`60.0 FPS` locked** (`1.27 ms` copy median, GPU `252 MHz`)
- **Brave 8K30 8-bit HEVC (69 Mbps) + 144 Hz overlay**: `14–17 FPS` (`16.3 ms` med / `90.3 ms` max, GPU `862 MHz`) → **`30.0 FPS` locked, `0` drops** (`3.34 ms` med / `8.74 ms` max, GPU `220 MHz`)
- **Brave 8K30 10-bit Main10 (`P010`, 99.5 MB/frame) + 144 Hz overlay**: `<15 FPS` → **`30.0 FPS` locked, `0` drops** (`6.57 ms` copy median)

---

## 2. Adreno 730 `900 MHz` (`TURBO_L1`) & Removing Global `TU_DEBUG=flushall`

Earlier `7.3.0-rc3` bring-up used `TU_DEBUG=flushall` globally in `/etc/environment` to guard against dynamic GTK4 tile-cache flicker on Adreno 730. With **Linux `7.3.11` + `patches/kernel/0009`** (fixing Adreno 730 UBWC `SP_NC_MODE_CNTL` restore and GMU HFI/deadlock bugs) and Mesa `26.2.4` Turnip:

- Removing global `TU_DEBUG=flushall` yields **zero GTK4 text or resize artifacts** in daily GNOME 50 Wayland use (verified across Settings, Files, browser, and camera), while eliminating forced UCHE/CCU cache flushes after every Vulkan draw call.
- Combined with unlocking Adreno 730 **`900 MHz` (`TURBO_L1`)**, same-device off-screen `glmark2` benchmarks improve by **`+31.8%`** overall GLES score (`337` → `444`, `[build]` geometry upload `320` → `799 FPS`) and **`+16.5%`** on Turnip Vulkan `[build]` (`502` → `585 FPS`).
- If you ever encounter GTK4 artifacts on an older Mesa build, you can re-enable `TU_DEBUG=flushall` per-app or in `~/.config/environment.d/`.

---

## 3. ARM64 Steam & FEX-Emu Native Turnip Vulkan Thunking

When running x86_64 Windows PC titles via Steam (`SteamLinuxRuntime_4` + Proton) inside `FEX-Emu` on ARM64 Linux:

- **Enable Vulkan Thunking to host ARM64 Mesa Turnip** instead of translating an x86_64 software/Vulkan driver stack. Thunking forwards Vulkan API calls directly to the native ARM64 Mesa `26.2.4` Turnip driver on Adreno 730, drastically cutting CPU translation overhead.
- **Pair sustained gaming with PMIC hardware bypass**: enabling hardware `inhibit-charge` (`0 mA` battery current) via `qcom_battmgr` keeps battery temperature around `~28 °C` under sustained all-core + GPU load, preventing thermal throttling of the SM8475 prime/gold clusters.
- **Reference result**: *Sekiro: Shadows Die Twice* sustains `35–42 FPS` on physical `TB320FC` hardware with native ARM64 Turnip thunking.

---

## 4. Deep Sleep (`s2idle`) & Wi-Fi 6E `ath11k` PCIe Verification

### Confirming Real SM8475 AOP Deep Sleep

After unplugging USB and letting the tablet sleep for 60–300 seconds, check `/sys/kernel/debug/qcom_stats/subsystem_sleep_stats` and `/sys/kernel/debug/qcom_stats/soc_sleep_stats` (or `/sys/power/suspend_stats`):

- Target residency on battery with `patches/kernel/0008`: **`AOSD >= 80%`**, **`CXSD >= 80%`**, **`DDR LPM >= 80%`**, **`APSS >= 95%`** (~`1.3%/h` standby drain, `< 7 ms` wake).
- If `CXSD` / `AOSD` stays at `0%`, verify that `usb` host/gadget devices are disconnected and no background service holds a wake lock or active audio/camera stream.

### Silencing WCN6855 (`ath11k_pci`) PCIe Correctable Errors

The onboard WCN6855 Wi-Fi 6E card can emit periodic PCIe AER correctable warnings under aggressive L1 substates. Disabling PCIe `L1.1` / `L1.2` substates for the `ath11k_pci` device (while keeping normal L0s/L1 link power management) eliminates AER log spam without impacting `s2idle` AOP deep sleep or throughput (`869 Mbps` RX, `0` retransmits).

---

## 5. Adreno 730 Stability (`0009`), VPU20 Hardware Encode & PMK8350 Writable RTC (`0001`/`0005`)

- **Clean-room VPU20 Hardware Encode (`0005`)**: Uses a static **`2 MiB no-map`** Secure ARP pool (`0xb0200000` → IOVA `0x1000000..0x1200000`, `iris_secure_arp.c`) while preserving `&iris` `dma-coherent` (1080p H.264 `149 FPS`, 1080p HEVC `242 FPS`, 4K HEVC `79.1 FPS`, VA-API HEVC `246.9 FPS`). Remember to align output width to 128 pixels for `vpu20_4v.mbn`. See **[VPU20-HW-ENCODE-AND-SDAM-RTC.md](VPU20-HW-ENCODE-AND-SDAM-RTC.md)**.
- **PMK8350 Hardware Writable RTC (`0001`)**: Uses `pmk8350_sdam_2` (`rtc-offset@74`) to store the 4-byte wall-clock offset across cold reboots and 10s hard resets, restoring accurate time at kernel `t=0.21s` before rootfs mount. See **[VPU20-HW-ENCODE-AND-SDAM-RTC.md](VPU20-HW-ENCODE-AND-SDAM-RTC.md)**.
- **UFS `850 MHz` Turbo & USB Plug-in Wakeup (`0008`)**: Unlocks UFS `850 MHz` Turbo OPP (`1,407–1,619 MB/s` cold read, `474–798 MB/s` direct write, verified across `s2idle`) and wires `qcom_battmgr` USB plug-in wakeup.
- **UBWC compute/DXVK macrotile corruption & GMU HFI/SMMU deadlock (`0009`)**: Fixes `a6xx_set_ubwc_config()` ordering + `a730_pwrup_reglist` (`0.00%` compute mismatch), restricts `a6xx_hfi_irq()` acks to `A6XX_HFI_IRQ_MASK` (`0` spurious `hfi` IRQs), and eliminates the `adreno_fault_handler()` AB-BA deadlock.
- **Camera regulator & Type-C mux sleep PM (`0010`)**: Adds `SYSTEM_SLEEP_PM_OPS` to `wl2864c-regulator` and `fsa4480` (defers UCSI I2C updates arriving while `i2c-1` is suspended).

---

## 6. Short-Edge USB 2.0 Mux (`TLMM GPIO 88`) & Jump-Start-Free GameSir G8 Fix

Lenovo's stock Android `ucsi_glink.ko` hardcodes `TLMM GPIO 88` (omitted from DTS) to route shared DWC3 USB 2.0 `D+/D-` between the long-edge (`0 = C1 / port0`) and short-edge (`1 = C2 / port1`) ports, paired with port-specific `eusb2_repeater@4f` tuning registers. In addition, Lenovo's signed `adsp.b14` firmware for the short-edge Southchip `SC2150` TCPC drops CC `2.5 ms` after enabling 5V OTG whenever a cold-start pass-through controller (e.g. GameSir G8 Galileo) presents `CC1=Ra, CC2=Rd` (`VCONN` request).

For the full hardware map, live ADSP ULOG capture, disassembly evidence, and our safe `TLMM GPIO 28/29` fingerprint-triggered software rescue (allowing bare-clamped short-edge GameSir G8 play simultaneously with long-edge `0 mA` bypass charging), see **[SHORT-EDGE-USB-AND-G8-FIX.md](SHORT-EDGE-USB-AND-G8-FIX.md)**.

---

## Want to Learn More About the Full System Work?

Because of copyright and security boundaries, this GitHub repository only distributes the open-source kernel patches and DIY documentation. To explore the complete Y700 Linux system integration, on-device demos, and ongoing engineering notes, visit **[codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/)**.
