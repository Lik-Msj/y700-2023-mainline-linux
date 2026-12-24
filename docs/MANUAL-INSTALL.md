# Manual End-to-End Bring-Up Guide (From Source)

English | [简体中文](MANUAL-INSTALL.zh-CN.md)

This guide explains how an experienced Linux user can go from this open-source repository to a bootable mainline Linux `7.3` + ARM64 Ubuntu 26.04 (`resolute`) installation on a **Lenovo Legion Y700 (2023 / `TB320FC` / `asphalt`)** without using any turnkey installer or pre-built rootfs image.

> [!CAUTION]
> Repartitioning UFS storage and flashing boot partitions can erase all Android user data or leave the tablet unbootable if done carelessly. Back up your personal data and low-level partitions **before** modifying anything.

---

## Prerequisites

- **Unlocked Bootloader**: `fastboot getvar unlocked` must return `yes`. You can run a read-only local browser check first at [tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight).
- **Safe Battery Level**: Keep charge `≥ 50%` (Fastboot voltage `≥ 3.85 V`) and use a reliable direct USB cable on a rear motherboard port.
- **Linux Build Host**: x86_64 or ARM64 Linux with `git`, `make`, `bc`, `bison`, `flex`, `libssl-dev`, `libelf-dev`, `gcc-aarch64-linux-gnu`, `debootstrap`, `qemu-user-static` (on x86_64 hosts), `android-sdk-libsparse-utils` / `mkbootimg`, and `adb` / `fastboot`.

---

## Step 0 — Mandatory Backups (Do Not Skip)

1. **Back up Android personal files** (photos, app data, game saves). Because Android `userdata` (`sda15`) uses File-Based Encryption (FBE), online non-destructive shrinking is not supported; creating a dedicated Linux partition requires formatting `userdata`.
2. **Back up the primary/backup GPT and critical factory partitions** (via rooted Android shell, custom recovery, or EDL/9008 backup):
   - Primary & backup GPT of `/dev/block/sda`
   - `boot_a`, `boot_b`, `vendor_boot_a`, `vendor_boot_b`, `vbmeta_a`, `vbmeta_b`, `dtbo_a`, `dtbo_b`
   - `persist` (contains per-unit CS35L45 speaker factory impedance calibration)
3. Verify you have never flashed a shared/public `sn.img` and store all backups safely off the tablet.

---

## Step 1 — Build Mainline Kernel, DTB & Modules

Clone this repository and run the reproducible build script:

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

Verify the generated artifacts in `./out/`:

- `out/Image` — uncompressed ARM64 kernel image
- `out/sm8475-lenovo-asphalt.dtb` — compiled device tree blob
- `out/modules/lib/modules/<kernelrelease>/` — stripped kernel modules
- `out/SHA256SUMS.txt` — checksums

---

## Step 2 — Extract Proprietary Vendor Firmware from Your Tablet

No Qualcomm or Lenovo copyrighted firmware binaries are redistributed in this repository. Copy them locally from your own tablet's stock Android partitions (`vendor`, `modem`/`image`, and `persist`) into `/lib/firmware/` inside your Linux rootfs.

The exact firmware paths referenced by `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` and the subsystem drivers are:

| Target Path in Linux Rootfs (`/lib/firmware/...`) | Purpose | Typical Stock Source on Your Tablet |
|---|---|---|
| `qcom/sm8475/lenovo/tb320fc/a730_zap.mdt` (+ `.b*`) | Adreno 730 GPU ZAP shader | `/vendor/firmware_mnt/image/a730_zap.*` |
| `qcom/sm8475/lenovo/tb320fc/vpu20_4v.mbn` | Qualcomm Iris VPU20 hardware video decode | `/vendor/firmware/vpu20_4v.mbn` |
| `qcom/sm8475/lenovo/tb320fc/adsp.mdt` (+ `.b*`, `adsp*.jsn`) | Audio DSP (AudioReach / sound / charging GLINK) | `/vendor/firmware_mnt/image/adsp*` |
| `qcom/sm8475/lenovo/tb320fc/cdsp.mdt` (+ `.b*`, `cdsp*.jsn`) | Compute DSP (FastRPC) | `/vendor/firmware_mnt/image/cdsp*` |
| `qcom/sm8475/lenovo/tb320fc/slpi.mdt` (+ `.b*`, `slpi*.jsn`) | Sensor Low Power Island (IMU, ALS, Hall) | `/vendor/firmware_mnt/image/slpi*` |
| `novatek/lenovo-tb320fc.bin` | NT36523N TDDI touch & active stylus firmware | `/vendor/firmware/novatek_ts_fw.bin` (rename to target path) |
| `cirrus/cs35l45-dsp1-spk-prot-spk1-cs35l45.{wmfw,bin}`<br>`cirrus/cs35l45-dsp1-spk-prot-spk2-cs35l45.{wmfw,bin}` | Dual CS35L45A speaker amp Halo DSP firmware | `/vendor/firmware/` (`cs35l45*`) + per-device calibration from `persist` |
| `ath11k/WCN6855/hw2.1/` | Wi-Fi 6E firmware & board data (`board-2.bin`) | Upstream `linux-firmware` + stock `bdwlan*` / `board-2.bin` |
| `qca/` | Bluetooth 5.3 firmware (`hpbtfw*.tlv`, `hpnv*.b*`) | Upstream `linux-firmware` + stock NV file |

> [!NOTE]
> Dual AW86927 HD haptics 8V SRAM waveforms are driven directly by patch `0004` (`drivers/input/misc/aw86927.c`); no separate `.bin` waveform blob is required for basic operation.

---

## Step 3 — Assemble a Minimal ARM64 Ubuntu 26.04 Rootfs

### 3.1 Bootstrap Base Rootfs

Create an `ext4` image (or mount a target `PARTLABEL=ubuntu` partition directly) and bootstrap ARM64 Ubuntu 26.04 (`resolute`):

```bash
sudo debootstrap --arch=arm64 resolute /mnt/y700-root http://ports.ubuntu.com/ubuntu-ports/
```

Install the compiled kernel modules from Step 1 and the extracted firmware from Step 2:

```bash
sudo cp -a out/modules/lib/modules/* /mnt/y700-root/lib/modules/
# Copy your locally extracted firmware tree into /mnt/y700-root/lib/firmware/
```

### 3.2 Essential Qualcomm & Desktop Packages (Inside `chroot`)

Inside a `systemd-nspawn` or `chroot` session (with `/dev`, `/proc`, `/sys` bind-mounted):

1. Install base networking, Qualcomm peripheral daemons, graphics, and initramfs tooling:
   - `linux-firmware`, `initramfs-tools`, `systemd-timesyncd`, `network-manager`, `bluez`, `wpasupplicant`
   - Qualcomm userspace services: `qrtr-tools`, `protection-domain-mapper` (`pd-mapper`), `rmtfs`, `tqftpserv`
   - Mesa Turnip Vulkan/EGL (`mesa-vulkan-drivers`, `libgl1-mesa-dri`, `mesa-va-drivers`) and your chosen Wayland desktop (e.g. `ubuntu-desktop-minimal` or `gnome-core`)
2. Configure `/etc/fstab` to mount `PARTLABEL=ubuntu` on `/` (`ext4`, `noatime`) and set hostname/user/locale/SSH.
3. Generate an initramfs matching the kernel version (`KREL`) from Step 1:
   ```bash
   update-initramfs -c -k <KREL>
   ```
   Make sure UFS (`ufs_qcom`, `phy_qcom_qmp_ufs`), ext4, and critical storage/clock modules are included (or built-in via `configs/y700-asphalt.fragment`).

### 3.3 Apply Companion Userspace Patches (`patches/userspace/`)

For full hardware parity (upright rotated camera preview, race-free debounced auto-rotation, USB-C DisplayPort audio, and tuned triple-camera ISP), rebuild and install the 5 upstream patches documented in [patches/userspace/README.md](../patches/userspace/README.md):

1. `PipeWire` (`0001-pipewire-libspa-libcamera-dynamic-display-orientation.patch`)
2. `iio-sensor-proxy` (`0002` + `0003`)
3. `audioreach-topology` (`0004-audioreach-y700-displayport-audio-topology.patch`) + ALSA UCM2 (`Lenovo-Y700`)
4. `libcamera` 0.7.0 (`0005-libcamera-softisp-awb-ccm-agc-and-y700-sensors.patch`)

### 3.4 Recommended Runtime Tuning

- **Adreno 730 GTK4 & Turnip**: On Linux `7.3.11` with `patches/kernel/0009` + Mesa `26.2.4`, global `TU_DEBUG=flushall` is **no longer needed** (zero GTK4 text artifacts verified, unlocking full Turnip Vulkan performance).
- **WCN6855 PCIe ASPM**: Disable `L1.1` / `L1.2` ASPM substates on the WCN6855 PCIe link via a udev rule or systemd unit to eliminate PCIe correctable warnings.
- **Hardware Writable RTC**: `pmk8350_rtc` now writes its 4-byte wall-clock offset into `pmk8350_sdam_2@0x74`, restoring real wall-clock time at kernel `t=0.21s` across cold reboots; keep `systemd-timesyncd` enabled to sync initial offset and drift.

---

## Step 4 — Partition UFS & Pack Boot Image

### 4.1 Create `PARTLABEL=ubuntu` (`sda16`)

From a recovery environment or Linux live shell (only **after** completing Step 0 backups):

1. Delete and recreate `sda15` (`userdata`) at your desired Android size (e.g., 128 GiB), preserving its exact start sector and partition type/attributes.
2. Create `sda16` in the remaining space with GPT partition name `ubuntu` (`PARTLABEL=ubuntu`) and format it as `ext4`.
3. Transfer your assembled rootfs onto `sda16` (`rsync -aHAX --numeric-ids ...`).
4. Note: Android will require a factory reset / `userdata` format on next boot due to FBE.

### 4.2 Pack Android Boot Header v4 Image

Lenovo ABL enforces a strict boot partition size limit (`boot` ≤ **48.9 MiB**), so compress `out/Image` (`gzip -9 -c out/Image > Image.gz`) and concatenate the DTB (`cat Image.gz out/sm8475-lenovo-asphalt.dtb > Image.gz-dtb`), then pack with `mkbootimg` (header version `4`):

```bash
gzip -9 -c out/Image > out/Image.gz
cat out/Image.gz out/sm8475-lenovo-asphalt.dtb > out/Image.gz-dtb

mkbootimg \
  --header_version 4 \
  --kernel out/Image.gz-dtb \
  --ramdisk /mnt/y700-root/boot/initrd.img-<KREL> \
  --cmdline "root=PARTLABEL=ubuntu rw rootwait console=tty0 clk_ignore_unused pd_ignore_unused" \
  --os_version 14.0.0 \
  --os_patch_level 2026-01 \
  --output out/boot-linux.img
```

Check that `out/boot-linux.img` is comfortably below 48 MiB.

### 4.3 Test Non-Destructively First (`fastboot boot`)

Enter Bootloader (`Power + Vol-`) and test in RAM **before** writing any boot slot:

```bash
fastboot boot out/boot-linux.img
```

If it boots cleanly into your Linux rootfs and passes hardware checks, you can optionally flash `out/boot-linux.img` to your inactive slot (for example `boot_b`) while keeping your backed-up stock Android `boot_a` intact:

```bash
fastboot flash boot_b out/boot-linux.img
fastboot set_active b
fastboot reboot
```

### 4.4 Fastboot Recovery Back to Stock Android

To return to Android at any time (or recover from a bad boot image), hold `Power + Vol-` to enter Fastboot:

```bash
fastboot set_active a
# If boot_a was modified, restore your Step 0 backup:
# fastboot flash boot_a boot_a_backup.img
fastboot reboot
```

---

## Prefer Not to Assemble Everything Manually?

Everything needed to compile the mainline kernel, device tree, and upstream patches from source is open in this repository. If you prefer to skip manual cross-compilation, rootfs assembly, firmware wiring, and UFS repartitioning, an independent **browser WebUSB visual flasher** and **pre-configured Ubuntu 26.04 desktop package** (built on top of this kernel tree) are tracked on [codecodev.com/en/y700-ubuntu/](https://codecodev.com/en/y700-ubuntu/) with early-bird access and project sponsorship on [Afdian](https://ifdian.net/a/codecodev).
