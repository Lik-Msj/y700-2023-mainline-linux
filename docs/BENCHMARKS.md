# Measured Benchmarks — Lenovo Legion Y700 (2023 / `TB320FC`)

All measurements were collected directly on physical `TB320FC` hardware running Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland, Mesa `26.2.4` Turnip). The Linux `7.3.11` (`k25`) upgrade introduces substantial storage, GPU, and hardware video encoding gains over our earlier `7.3.0-rc3` (`k23/k24`) baseline.

## Linux `7.3.0-rc3` → Linux `7.3.11` Same-Device A/B Gains

| Area | Earlier `7.3.0-rc3` Baseline | Current **Linux `7.3.11`** (No `TU_DEBUG=flushall`) | Measured Delta |
|---|---|---|---|
| **UFS Bus Clock** | Max `300 MHz` | Max **`850 MHz` (`TURBO`)** | **2.83×** bus clock |
| **UFS Direct Write (`O_DIRECT`, `fdatasync`)** | `395 MB/s` (128 MiB) | **`474 MB/s`** (128 MiB) · peak **`798 MB/s`** (256 MiB seq) | **`+20.0%` to `+102%`** |
| **UFS Cold-Cache Direct Read (`/dev/sda16`)** | `1,334 MB/s` (256 MiB) | **`1,407 MB/s`** (256 MiB) · peak **`1,619 MB/s`** (512 MiB) | **`+5.5%` to `+21.4%`** |
| **GPU Peak Clock & Cache Policy** | `862 MHz` + global `TU_DEBUG=flushall` | **`900 MHz` (`TURBO_L1`)** + global `TU_DEBUG=flushall` removed | **`+4.4%`** clock + zero forced UCHE flush |
| **GPU Off-Screen (`glmark2`, `balanced`)** | GLES Score `337` (`[build]` `320 FPS`); Turnip Vulkan `[build]` `502 FPS` | GLES Score **`444`** (`[build]` **`799 FPS`**); Turnip Vulkan `[build]` **`585 FPS`** | **`+31.8%`** GLES · **`2.5×`** geometry upload · **`+16.5%`** Turnip `[build]` |
| **VPU20 Hardware Video Encode** | Disabled (`0` HW encode) | **1080p H.264 `149.0 FPS` · 1080p HEVC `242.2 FPS` · 4K HEVC `79.1 FPS` · VA-API HEVC `246.9 FPS`** | Full silicon encode unlocked (`dma-coherent` intact) |
| **Hardware Cold-Boot Wall Clock** | `1970-03-13` until NTP | **`2026-12-24` at `t=0.21s`** (`pmk8350_sdam_2@0x74`, survives cold & 10s hard reset) | Instant offline accurate RTC |
| **Display Min Refresh Rate** | `60 Hz` | Native **`30 Hz`** (`30 / 60 / 120 / 144 Hz`) | Ultra-low-refresh reading tier |

## Full System Benchmark Table

| Benchmark | Measured Result | Reference / Notes |
|---|---|---|
| CPU `sysbench` (`prime=20000`) | `1,354 ev/s` (1T) · `6,496 ev/s` (8T) | Full SM8475 clocks (3.19 GHz Cortex-X2) |
| CPU 7-Zip | `6,637 MIPS` (1T) · `31,842 MIPS` (8T) | Full prime / gold / silver cluster scaling |
| 20s All-Core Load (`stress-ng --cpu 8`) | Zero throttling (`2.02 / 2.75 / 3.19 GHz` locked) | CPU `80.4 °C`; battery held at `28.0 °C` in PMIC bypass |
| OpenSSL ARMv8 Crypto (16 KB) | SHA-256 `2.00 / 7.51 GB/s` · AES-256-GCM `4.37 / 12.03 GB/s` | ARMv8 crypto extensions active |
| UFS 3.1 (`850 MHz` Turbo, `s2idle` verified) | Cold read **`1,619 MB/s`** (512 MiB) · Direct write **`798 MB/s`** · `fio` 4K QD32 `125K / 155K IOPS` | Zero UFS errors; post-`s2idle` SHA-256 verified |
| Deep Sleep (`s2idle` on battery) | `APSS 95–98%` · `DDR LPM ~80–82%` · `CXSD ~80–82%` · `AOSD ~80–82%` · `CDSP 100%` · `SLPI 99.9%` | True SM8475 AOP deep sleep (~`1.3%/h` standby drain, `< 7 ms` wake) |
| LPDDR5X & Dual `qcom-bwmon` | `23.3 GiB/s` (1T) · `102.0 GiB/s` (8T); DDR `2.2–12.8` / LLCC `4.6–16.3 GB/s` | Auto-scales back to idle OPP within `0.5 s` |
| VPU20 Hardware Video Encode (`iris_secure_arp.c`) | GStreamer: 1080p H.264 **`149.0 FPS`**, 1080p HEVC **`242.2 FPS`**, 4K HEVC **`79.1 FPS`**; FFmpeg VA-API: `h264_vaapi` **`140.7 FPS`**, `hevc_vaapi` **`246.9 FPS`** | Static `2 MiB no-map` Secure ARP pool, `dma-coherent` preserved, 10/10 session reuse & post-`s2idle` PASS |
| Iris 4K60 100 Mbps & 8K30 HEVC Decode | 4K60 100 Mbps: `107 fps` headless, `0` drops live @ 144 Hz; Brave 8K30 8-bit/10-bit HEVC: **`30.0 FPS` `0` drops** (`patches/userspace/0006`) | GPU drops to `220 MHz` during 8K30 browser playback |
| PC Gaming (Steam + FEX-Emu Turnip) | *Sekiro: Shadows Die Twice* `35–42 FPS` sustained | Native ARM64 Mesa Turnip Vulkan Thunking + PMIC hardware bypass |
| SLPI 6-Axis Gyroscope DSU | **`50.3 Hz`** live 6-axis IMU stream (`127.0.0.1:26760`, protocol `1001`) | 5s idle auto-close to `0%` standby overhead |
| Hexagon 790 CDSP FastRPC | Hexagon v69 (`0x01008c69`), **`8.0 MiB VTCM`**, `UNSIGNED_PD_SUPPORT=1` | Live `fastrpc_shell_3` User PD boot & reverse-RPC callback verified |
| PD PPS Charge Pump & Hardware Bypass | `9.19 V` bus, `+5,528 mA / 24.1 W` net into battery; `0 mA` bypass | Active `force-discharge` fallback above charge ceiling |
| LAN Throughput (Wi-Fi 6E ↔ Wired GbE Dock) | `869 Mbps` RX (`0` retransmits) · `762 Mbps` avg / `885 Mbps` peak TX | Wired gateway `0.63 ms` · Wi-Fi 6E `3.79 ms` |
