# Measured Benchmarks — Lenovo Legion Y700 (2023 / `TB320FC`)

All numbers below were measured on my physical `TB320FC` running Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland, Mesa `26.2.4` Turnip). Rows that rely on companion patches in `patches/userspace/` or external desktop services outside this repo are marked explicitly.

## Linux `7.3.0-rc3` → Linux `7.3.11` Same-Device A/B Comparison

| Area | Earlier `7.3.0-rc3` | Current Linux `7.3.11` (no `TU_DEBUG=flushall`) | Change |
|---|---|---|---|
| UFS bus clock | Max `300 MHz` | Max `850 MHz` (`TURBO`) | `2.83×` bus clock |
| UFS direct write (`O_DIRECT`, `fdatasync`) | `395 MB/s` (128 MiB) | `474 MB/s` (128 MiB) · peak `798 MB/s` (256 MiB seq) | `+20.0%` to `+102%` |
| UFS cold direct read (`/dev/sda16`) | `1,334 MB/s` (256 MiB) | `1,407 MB/s` (256 MiB) · peak `1,619 MB/s` (512 MiB) | `+5.5%` to `+21.4%` |
| GPU peak clock & cache policy | `862 MHz` + global `TU_DEBUG=flushall` | `900 MHz` (`TURBO_L1`), `TU_DEBUG=flushall` removed | `+4.4%` clock, no forced flush |
| GPU off-screen (`glmark2`, `balanced`) | GLES `337` (`[build]` `320 FPS`); Turnip `[build]` `502 FPS` | GLES `444` (`[build]` `799 FPS`); Turnip `[build]` `585 FPS` | `+31.8%` GLES · `2.5×` `[build]` · `+16.5%` Turnip `[build]` |
| VPU20 hardware video encode | Disabled | 1080p H.264 `149.0 FPS` · 1080p HEVC `242.2 FPS` · 4K HEVC `79.1 FPS` · VA-API HEVC `246.9 FPS` | Enabled (`dma-coherent` preserved) |
| Offline cold-boot wall clock | Reset to `1970-03-13` until NTP | Restored at kernel `t=0.21s` via `pmk8350_sdam_2@0x74` | Survives cold & 10s hard reset |
| Minimum display refresh rate | `60 Hz` | `30 Hz` (`30 / 60 / 120 / 144 Hz`) | Adds low-refresh reading mode |

## System Measurements

| Benchmark | Measured Result | Scope / Notes |
|---|---|---|
| CPU `sysbench` (`prime=20000`) | `1,354 ev/s` (1T) · `6,496 ev/s` (8T) | Kernel (`2.02 / 2.75 / 3.19 GHz`) |
| CPU 7-Zip | `6,637 MIPS` (1T) · `31,842 MIPS` (8T) | Kernel |
| 20s all-core load (`stress-ng --cpu 8`) | Clocks held at `2.02 / 2.75 / 3.19 GHz` | CPU `80.4 °C`; battery `28.0 °C` in PMIC bypass (~24 °C ambient) |
| OpenSSL ARMv8 Crypto (16 KB) | SHA-256 `2.00 / 7.51 GB/s` · AES-256-GCM `4.37 / 12.03 GB/s` | Kernel (ARMv8 crypto extensions) |
| UFS 3.1 (`850 MHz` OPP) | Cold read `1,619 MB/s` (512 MiB) · direct write `798 MB/s` · `fio` 4K QD32 `125K / 155K IOPS` | Kernel; post-`s2idle` SHA-256 verified |
| Deep sleep (`s2idle` on battery) | `APSS 95–98%` · `DDR/CXSD/AOSD ~80–82%` · `CDSP 100%` · `SLPI 99.9%` | Kernel + DSP firmware (~`1.3%/h` standby) |
| LPDDR5X & dual `qcom-bwmon` | `23.3 GiB/s` (1T) · `102.0 GiB/s` (8T); DDR `2.2–12.8` / LLCC `4.6–16.3 GB/s` | Kernel |
| VPU20 hardware encode (`iris_secure_arp.c`) | GStreamer: 1080p H.264 `149.0 FPS`, 1080p HEVC `242.2 FPS`, 4K HEVC `79.1 FPS`; FFmpeg VA-API: `140.7` / `246.9 FPS` | Kernel + `vpu20_4v.mbn` ([details](VPU20-HW-ENCODE-AND-SDAM-RTC.md)) |
| Iris 4K60 100 Mbps & 8K30 HEVC decode | `mpv` 4K60 100 Mbps: `107 fps` headless, `0` drops @ 144 Hz; Brave 8K30 8-bit/10-bit HEVC: `30.0 FPS`, `0` drops | Kernel + `vpu20_4v.mbn` + `patches/userspace/0006` for browser 8K30 |
| PC gaming (Steam + FEX-Emu Turnip) | *Sekiro: Shadows Die Twice* `35–42 FPS` | External gaming setup (Steam/FEX/Proton + Turnip thunking + PMIC bypass) |
| SLPI 6-axis Gyroscope DSU | `50.3 Hz` (`127.0.0.1:26760`, protocol `1001`, 5s idle stop) | Kernel SLPI interface + external `y700-gyro-bridge` daemon |
| Hexagon 790 CDSP FastRPC | Hexagon v69 (`0x01008c69`), `8.0 MiB VTCM`, `UNSIGNED_PD_SUPPORT=1` | Kernel + CDSP firmware (`fastrpc_shell_3` User PD callback verified) |
| PD PPS charging & PMIC bypass | `9.19 V` bus, `+5,528 mA / 24.1 W` net into battery; `0 mA` bypass | Kernel `qcom_battmgr` sysfs |
| LAN throughput (Wi-Fi 6E ↔ wired GbE dock) | `869 Mbps` RX (`0` retransmits) · `762 Mbps` avg / `885 Mbps` peak TX | Kernel + Wi-Fi firmware + ASPM udev rule |
