# Ubuntu Tuning & Troubleshooting Notes (SM8475 / Adreno 730)

[简体中文](TUNING-NOTES.zh-CN.md) | English

Runtime settings and workarounds collected on my Lenovo Legion Y700 (2023 / `TB320FC`) running Linux `7.3.11`, Ubuntu 26.04.1 LTS (GNOME 50.1 Wayland), and Mesa `26.2.4` Turnip. Pair this with [MANUAL-INSTALL.md](MANUAL-INSTALL.md).

---

## 1. `mpv` HEVC Playback & the 10-bit `p010` Caveat

In the device tree (`patches/kernel/0001`), `&iris` keeps `dma-coherent` and routes video memory traffic through `mc_virt SLAVE_EBI1`; Iris codec changes live in `patches/kernel/0005`.

My `/etc/mpv/mpv.conf` on Wayland:

```ini
profile=fast
vo=gpu
gpu-api=vulkan
fbo-format=rgba8
hwdec=vaapi
```

On the official Jellyfin 100 Mbps 4K60 8-bit HEVC clip (`Jellyfin_4K60_HEVC_100M.mp4`, `nv12`, 144 Hz `waylandvk`), playback runs with zero decoder drops (~`1.27 ms` GPU frame time; headless `ffmpeg -hwaccel vaapi` reaches ~`107 fps` 8-bit and ~`103 fps` 10-bit).

> [!WARNING]
> **10-bit `p010` DMABUF caveat**: headless VA-API decodes 10-bit Main 10 cleanly, but importing zero-copy `vaapi[p010]` DMABUF surfaces directly into Turnip Vulkan on an active display currently risks an SMMU/GPU reset on SM8475. Use the copy fallback for 10-bit clips:
> ```bash
> mpv --hwdec=vaapi-copy video.mkv
> ```

---

## 2. Chromium / Brave 4K60 & 8K30 VA-API (`patches/userspace/0006`)

Chromium/Brave's persistent `NativePixmap` pool forces a per-frame copy inside `libva-v4l2` (`qcom_drv_video.so`). The default synchronous Freedreno `glCopyImageSubData` + `glFinish()` path stalls `vaEndPicture()` for `16–49 ms` at 8K30 and pins the GPU at `862 MHz` against 144 Hz Wayland compositing. `hevc_bitstream()` also scanned and re-escaped the entire 250–400 KB CABAC payload per frame.

Applying `patches/userspace/0006-libva-v4l2-coherent-bigcore-copy-and-hevc-fastpath.patch` (auto-detected 3 big-core coherent CPU copy + slice-header-only rewrite) produced these results in Brave at 144 Hz with overlay rendering (canonical reference for patch `0006`):

- **4K60 HEVC**: `40–44 FPS` (`6.3–8.3 ms` GPU copy) → **`60.0 FPS`** (`1.27 ms` median copy, GPU down to `252 MHz`)
- **8K30 8-bit HEVC (69 Mbps)**: `14–17 FPS` (`16.3 ms` med / `90.3 ms` max, GPU `862 MHz`) → **`30.0 FPS`, 0 drops** (`3.34 ms` med / `8.74 ms` max, GPU down to `220 MHz`)
- **8K30 10-bit Main10 (`P010`, 99.5 MB/frame)**: `<15 FPS` → **`30.0 FPS`, 0 drops** (`6.57 ms` median copy)

---

## 3. GTK4 Text Glitches & `TU_DEBUG=flushall`

On earlier `7.3.0-rc3` builds, resizing GTK4 windows occasionally left text artifacts, so I kept `TU_DEBUG=flushall` in `/etc/environment`.

After moving to Linux `7.3.11` with `patches/kernel/0009` (Adreno 730 UBWC `SP_NC_MODE_CNTL` restore, GMU HFI IRQ fix, and fault-capture deadlock fix) and Mesa `26.2.4`, I removed global `TU_DEBUG=flushall` with no text artifacts in GNOME Settings, Files, or browsers—avoiding forced cache flushes on every draw (see [BENCHMARKS.md](BENCHMARKS.md) for A/B numbers).

If you hit GTK4 glitches on an older Mesa build, test per-process first instead of globally:

```bash
TU_DEBUG=flushall your-application
```

---

## 4. Checking `s2idle` AOP Deep-Sleep Residency

Note that turning the screen off is not the same as entering `s2idle` suspend. To verify real deep sleep:

1. Unplug USB cables/peripherals and make sure no audio or camera stream is active.
2. Snapshot `/sys/kernel/debug/qcom_stats/soc_sleep_stats` and `subsystem_sleep_stats`.
3. Confirm `/sys/power/mem_sleep` selects `s2idle`, then suspend (e.g., `systemctl suspend` or `rtcwake -m freeze -s 120`).
4. Read `soc_sleep_stats` / `subsystem_sleep_stats` again after waking and compute residency from the deltas.

On battery with `patches/kernel/0008` and `0010`, longer `s2idle` windows typically land around `~80–82%` `AOSD`/`CXSD`/`DDR` and `~95–98%` `APSS` (~`1.3%/h` standby drain). If `CXSD`/`AOSD` stay at `0%`, check for attached USB devices or active media/wake locks first.

---

## 5. Silencing WCN6855 (`ath11k_pci`) PCIe AER Warnings

My WCN6855 Wi-Fi card emits periodic PCIe AER Correctable warnings under aggressive L1 substates. Adding `/etc/udev/rules.d/99-y700-ath11k-aspm.rules` disables `L1.1`/`L1.2` while keeping standard L1 active for `s2idle`:

```udev
ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x17cb", ATTR{device}=="0x1103", \
  ATTR{link/l1_1_aspm}="0", ATTR{link/l1_2_aspm}="0", \
  ATTR{link/l1_1_pcipm}="0", ATTR{link/l1_2_pcipm}="0"
```

After applying it, AER Correctable warnings stopped in `dmesg`. Recheck Wi-Fi throughput and `s2idle` residency after changing PCIe link settings.

---

## 6. Steam & `FEX-Emu` General Notes

General approach only—my pre-tuned Steam/FEX setup and custom HUD are not part of this repository:

- When running Steam (`SteamLinuxRuntime_4` + Proton) under `FEX-Emu` on ARM64, enable **Vulkan Thunking** so Vulkan calls forward straight to host ARM64 Mesa Turnip rather than translating an x86 graphics stack.
- Pair long gaming sessions with `qcom_battmgr` hardware bypass (`inhibit-charge`, `0 mA` battery current) to keep battery heat down (~28 °C under sustained load at ~24 °C ambient on my unit). See [BENCHMARKS.md](BENCHMARKS.md) for measured numbers.

---

## 7. Related Patches & Deep-Dives

| Patch / Doc | Area | Summary |
|---|---|---|
| `0001` / `0005` + [VPU20 & RTC notes](VPU20-HW-ENCODE-AND-SDAM-RTC.md) | DTS / Iris / RTC | Static 2 MiB `no-map` Secure ARP encode, `pmk8350_sdam_2@0x74` writable RTC |
| `0008` | UFS / `qcom_battmgr` | UFS `850 MHz` OPP, quiesce fix, USB plug-in wakeup |
| `0009` | Adreno 730 (`drm/msm`) | `900 MHz` OPP, UBWC restore, GMU HFI IRQ & deadlock fixes |
| `0010` | `wl2864c` / `fsa4480` | Camera regulator & Type-C switch system-sleep PM |
| [Short-Edge USB-C & GameSir G8](SHORT-EDGE-USB-AND-G8-FIX.md) | USB 2.0 mux / `SC2150` | `TLMM GPIO 88` mux & `GPIO 28/29` handling (auto-daemon lives outside this repo) |

Demos and updates for my full desktop setup live at [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/).
