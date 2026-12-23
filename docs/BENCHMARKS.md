# Measured Benchmarks — Lenovo Legion Y700 (2023 / `TB320FC`)

All measurements were collected directly on physical `TB320FC` hardware running Linux `7.3.0-rc3` with `patches/kernel/0001–0008` and Ubuntu 26.04.1 LTS ARM64 (GNOME 50.1 Wayland, Mesa `26.2.4` Turnip).

| Benchmark | Mainline Linux 7.3 Result | Reference / Notes |
|---|---|---|
| CPU `sysbench` (`prime=20000`) | `1,354 ev/s` (1T) · `6,496 ev/s` (8T) | Full SM8475 clocks (3.19 GHz Cortex-X2) |
| CPU 7-Zip | `6,637 MIPS` (1T) · `31,842 MIPS` (8T) | Full prime / gold / silver cluster scaling |
| 20s All-Core Load (`stress-ng --cpu 8`) | Zero throttling (`2.02 / 2.75 / 3.19 GHz` locked) | CPU `80.4 °C`; battery held at `28.0 °C` in PMIC bypass |
| OpenSSL ARMv8 Crypto (16 KB) | SHA-256 `2.00 / 7.51 GB/s` · AES-256-GCM `4.37 / 12.03 GB/s` | ARMv8 crypto extensions active |
| UFS 3.1 Sequential (`fio 1M QD32 direct`) | `1,889.3 MB/s` Read · `1,280.0 MB/s` Write | 75/150/300 MHz OPP + auto SLC WriteBooster, `0` errors |
| UFS 3.1 Random 4K (`fio 4K QD32 direct`) | `489.2 MB/s` (125K IOPS) R · `605.9 MB/s` (155K IOPS) W | Native ext4 without Android FBE encryption overhead |
| Deep Sleep (`s2idle`, 300s on battery) | `APSS 98.2%` · `DDR LPM 82.3%` · `CXSD 82.2%` · `AOSD 82.2%` | True SM8475 AOP deep sleep (~`1.3%/h` standby drain, `< 7 ms` wake) |
| LPDDR5X & Dual `qcom-bwmon` | `23.3 GiB/s` (1T) · `102.0 GiB/s` (8T); DDR `2.2–12.8` / LLCC `4.6–16.3 GB/s` | Auto-scales back to idle OPP within `0.5 s` |
| Adreno 730 (`glmark2-es2-wayland`) | Score `977` (peak scene `1,322 FPS`, texture `925 FPS`, shadow `583 FPS`) | Mesa 26.2.4 Turnip Vulkan 1.4 / GLES 3.2 (`220–862 MHz`) |
| Iris 4K60 100 Mbps HEVC (VA-API `msm`) | Headless `107 fps / 1.79×` (8-bit) · `103 fps / 1.72×` (10-bit); Live `0` decoder drops (`1.27 ms/frame`) | Official Jellyfin 4K60 100 Mbps (peak `114.3 Mbps`) via `mpv` `waylandvk` @ 144 Hz; see [TUNING-NOTES.md](TUNING-NOTES.md) |
| Iris 1080p60 / V4L2 M2M Decode | VA-API: H.264 `6.98×`, HEVC `3.51×`, VP9 `3.18×`; V4L2 M2M: H.264 `7.74×`, HEVC `11.6×`, 4K60 HEVC `5.08×` | `dma-coherent` + `mc_virt SLAVE_EBI1`, clean across `s2idle` suspend/resume |
| PC Gaming (Steam + FEX-Emu Turnip) | *Sekiro: Shadows Die Twice* `35–42 FPS` sustained | Native ARM64 Mesa Turnip Vulkan Thunking + PMIC hardware bypass |
| PD PPS Charge Pump & Hardware Bypass | `9.19 V` bus, `+5,528 mA / 24.1 W` net into battery; `0 mA` bypass | Active `force-discharge` fallback above charge ceiling |
| LAN Throughput (Wi-Fi 6E ↔ Wired GbE Dock) | `869 Mbps` RX (`0` retransmits) · `762 Mbps` avg / `885 Mbps` peak TX | Wired gateway `0.63 ms` · Wi-Fi 6E `3.79 ms` |
