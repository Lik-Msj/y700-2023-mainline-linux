# 手工安装与启动指南（从源码）

[English](MANUAL-INSTALL.md) | 简体中文

本文面向熟悉 Linux 系统构建的开发者，说明如何基于本仓库的内核补丁、设备树与构建脚本，在**联想拯救者 Y700 二代（2023 / `TB320FC` / `asphalt`）**上构建主线 Linux `7.3.11`，结合本机提取的闭源固件与最小 ARM64 Ubuntu 26.04（`resolute`）根文件系统完成启动。

> [!CAUTION]
> 修改 UFS 分区表和刷写启动槽有清除安卓数据或无法开机的风险。动手前务必先完整备份个人数据和底层分区。

---

## 准备条件

- **编译宿主机**（编译本身不需要平板解锁）：x86_64 或 ARM64 Linux，安装 `git`、`curl`、`xz-utils`、`make`、`bc`、`bison`、`flex`、`libssl-dev`、`libelf-dev`、`gcc-aarch64-linux-gnu`。
- **制盘与刷机工具**：`debootstrap`、`qemu-user-static`（x86_64 宿主机跨架构 chroot 需要）、支持 Header v4 的 `mkbootimg` / `unpack_bootimg`、`adb`、`fastboot`。
- **平板状态**：Bootloader 已解锁（`fastboot getvar unlocked` 返回 `yes`），电量建议 `≥ 50%`（Fastboot 电压 `≥ 3.85 V`），数据线优先插电脑主板后置 USB 口。动手前也可以先用这个纯本地浏览器只读页面核对底层型号和槽位：[tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)。

---

## 第 0 步：先备份（别跳过）

1. **导出安卓个人数据**：照片、聊天记录、游戏存档全部拷走。安卓 `userdata` 开启了 FBE 加密，重建分区给 Linux 腾空间后，安卓侧需要格式化重来。
2. **备份原厂关键分区到电脑**（通过已 root 的安卓 shell、第三方 Recovery 或 9008/EDL）：
   - `/dev/block/sda` 的主/备 GPT 分区表（并记清实际 `userdata` 分区号与起始扇区，不要盲目假设）
   - `boot_a`、`boot_b`、`vendor_boot_a`、`vendor_boot_b`、`vbmeta_a`、`vbmeta_b`、`dtbo_a`、`dtbo_b`
   - **`persist`**：存着这台机器独有的双 CS35L45A 扬声器出厂阻抗校准数据，丢了没法从别处补
3. **关闭安卓自动系统更新**：后续如果把 Linux 装在 B 槽，安卓 OTA 会直接往非活动槽（B 槽）写更新，覆盖掉你的 Linux 启动镜像。

---

## 第 1 步：编译内核、设备树与模块

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

脚本会从 kernel.org 下载 `linux-7.3.11.tar.xz` 并校验 SHA-256，按 `patches/kernel/series` 依次打补丁，再按 `configs/y700-asphalt.defconfig` 编译。产物在 `out/`：

- `out/Image`：未压缩 ARM64 内核
- `out/sm8475-lenovo-asphalt.dtb`：设备树二进制
- `out/kernel.config`：实际参与编译的 `.config`
- `out/modules/lib/modules/<KREL>/`：已 strip 的内核模块（`<KREL>` 从这个目录名读）
- `out/SHA256SUMS.txt`：`Image`、DTB 和 `kernel.config` 的校验和（不含模块目录）

---

## 第 2 步：从自己的平板提取闭源固件

高通、联想等厂商固件不随本仓库分发，需要从你自己平板的原厂分区（`vendor`、`modem` / `firmware_mnt`、`persist`）拷贝到 Linux 根文件系统的 `/lib/firmware/` 下。原厂路径可能因 ROM 版本略有差异，请以本机分区实际文件为准。

| Linux 根文件系统目标路径（`/lib/firmware/...`） | 用途 | 原厂常见来源 |
|---|---|---|
| `qcom/sm8475/lenovo/tb320fc/a730_zap.mdt`（及 `.b*`） | Adreno 730 GPU ZAP 固件 | `/vendor/firmware_mnt/image/a730_zap.*` |
| `qcom/sm8475/lenovo/tb320fc/vpu20_4v.mbn` | Iris VPU20 视频编解码固件 | `/vendor/firmware/vpu20_4v.mbn` |
| `qcom/sm8475/lenovo/tb320fc/adsp.mdt`（及 `.b*`、`adsp*.jsn`） | 音频 / 充电 GLINK DSP | `/vendor/firmware_mnt/image/adsp*` |
| `qcom/sm8475/lenovo/tb320fc/cdsp.mdt`（及 `.b*`、`cdsp*.jsn`） | 计算 DSP（FastRPC） | `/vendor/firmware_mnt/image/cdsp*` |
| `qcom/sm8475/lenovo/tb320fc/slpi.mdt`（及 `.b*`、`slpi*.jsn`） | 传感器协处理器（IMU / 光感 / 霍尔） | `/vendor/firmware_mnt/image/slpi*` |
| `novatek/lenovo-tb320fc.bin` | NT36523N 触控与手写笔固件 | `/vendor/firmware/novatek_ts_fw.bin`（重命名） |
| `cirrus/cs35l45-dsp1-spk-prot-spk1-cs35l45.{wmfw,bin}`<br>`cirrus/cs35l45-dsp1-spk-prot-spk2-cs35l45.{wmfw,bin}` | 双 CS35L45A 功放固件 | `/vendor/firmware/cs35l45*` + 本机 `persist` 校准 |
| `ath11k/WCN6855/hw2.1/` | Wi-Fi 6E 固件与 `board-2.bin` | 上游 `linux-firmware` + 本机 `bdwlan*` / `board-2.bin` |
| `qca/` | 蓝牙 5.3 固件（`hpbtfw*.tlv`、`hpnv*.b*`） | 上游 `linux-firmware` + 本机 NV 文件 |

双 AW86927 线性马达的 8V SRAM 波形已由内核补丁 `0004` 直接驱动，基础震动不需要单独提波形 `.bin`。

---

## 第 3 步：准备最小 ARM64 Ubuntu 26.04 根文件系统

### 3.1 初始化基础 rootfs

在挂载好的目标 ext4 分区或镜像目录 `/mnt/y700-root` 下初始化 Ubuntu 26.04（`resolute`）：

```bash
# ARM64 宿主机或已配置 binfmt/qemu-user-static 的 x86_64 宿主机：
sudo debootstrap --arch=arm64 resolute /mnt/y700-root http://ports.ubuntu.com/ubuntu-ports/
```

（如果 x86_64 宿主机没配自动 binfmt，请按 `debootstrap --foreign` + `qemu-aarch64-static` 两阶段完成。）

把第 1 步编好的模块和第 2 步提好的固件放进去：

```bash
sudo cp -a out/modules/lib/modules/* /mnt/y700-root/lib/modules/
# 再把本机提取的固件复制到 /mnt/y700-root/lib/firmware/
```

### 3.2 安装高通外设服务与图形组件（在 `chroot` 内）

挂载 `/dev`、`/proc`、`/sys` 进入 `chroot`（或用 `systemd-nspawn`）：

1. 安装基础网络、高通外设守护进程、Mesa 图形栈与 Wayland 桌面：
   - `linux-firmware`、`initramfs-tools`、`systemd-timesyncd`、`network-manager`、`bluez`、`wpasupplicant`
   - 高通外设服务：`qrtr-tools`、`protection-domain-mapper`（`pd-mapper`）、`rmtfs`、`tqftpserv`
   - Mesa 图形驱动：`mesa-vulkan-drivers`、`libgl1-mesa-dri`（注意：Iris VPU20 的 VA-API 后端来自 `qcom-va-driver` / `libva-v4l2`，不包含在普通 `mesa-va-drivers` 里）
   - 桌面环境：如 `gnome-core` 或 `ubuntu-desktop-minimal`
2. 配置 `/etc/fstab` 将 `PARTLABEL=ubuntu` 挂载到 `/`（`ext4,noatime`），建好用户、主机名、时区和 SSH。
3. 生成对应 `<KREL>` 的 initramfs：
   ```bash
   update-initramfs -c -k <KREL>
   ```
   确认 UFS 和 `ext4` 驱动已内建或打入 initramfs（使用本仓库 `configs/y700-asphalt.defconfig` 时 `ufs-qcom` 和 `ext4` 默认已内建 `=y`）。

### 3.3 按需编译 6 个上游用户态补丁（对应 5 个项目）

不打这些补丁系统也能正常开机，但对应的 4 项外设体验会受限。需要哪项就拉对应上游源码打补丁编译（明细见 [patches/userspace/README.md](../patches/userspace/README.md)）：

| 补丁 | 上游项目 | 作用 |
|---|---|---|
| `0001` | PipeWire | 摄像头预览跟随 4 向屏幕旋转 |
| `0002` | `iio-sensor-proxy` | 修复 SSC 传感器初始化与 D-Bus 注册竞态 |
| `0003` | `iio-sensor-proxy` | 自动旋转增加 500 ms 防抖 |
| `0004` | Linaro `audioreach-topology` | USB-C DisplayPort 硬件音频拓扑（需配合本机 ALSA UCM2 配置，本仓未打包 UCM2） |
| `0005` | `libcamera` 0.7.0 | 三摄传感器参数与 GPU SoftISP 调色 |
| `0006` | `qcom-va-driver`（`libva-v4l2`） | 浏览器 4K60 / 8K30 VA-API 一致性大核拷贝与码流快路径 |

### 3.4 几项建议顺手配好的系统参数

- **WCN6855 PCIe ASPM**：新建 `/etc/udev/rules.d/99-y700-ath11k-aspm.rules`，关闭 L1.1 / L1.2 子状态避免 PCIe AER 告警刷屏：
  ```udev
  ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x17cb", ATTR{device}=="0x1103", \
    ATTR{link/l1_1_aspm}="0", ATTR{link/l1_2_aspm}="0", \
    ATTR{link/l1_1_pcipm}="0", ATTR{link/l1_2_pcipm}="0"
  ```
- **Adreno 730 与 `TU_DEBUG=flushall`**：在 Linux `7.3.11` + `patches/kernel/0009` + Mesa `26.2.4` 下，我这边已经去掉了全局 `TU_DEBUG=flushall`。如果用较旧版本 Mesa 遇到 GTK4 残影，再按单应用临时加环境变量即可。
- **硬件 RTC**：启用 `systemd-timesyncd`，首次联网校时后会把 4 字节偏移写入 `pmk8350_sdam_2@0x74`，后续断网冷重启可直接恢复时间。

---

## 第 4 步：准备分区并打包三份启动镜像

### 4.1 划出 `PARTLABEL=ubuntu` 分区

确认第 0 步备份完好后，在 Recovery 或维护环境里操作：

1. 先用 `gdisk` / `parted` 核对本机实际的 `userdata` 分区号、起始扇区和分区属性（常见在 `/dev/block/sda15`）。
2. 重建一个更小容量的 `userdata`（保留原起始扇区与属性），再在剩余空间新建 ext4 分区，**GPT 分区名设为 `ubuntu`**（即 `PARTLABEL=ubuntu`）。注意：这是分区重建，会清空原有安卓用户数据，首次回安卓需格式化 `userdata`。
3. 把第 3 步做好的根文件系统同步进去：`rsync -aHAX --numeric-ids /mnt/y700-root/ /mnt/ubuntu-part/`。

### 4.2 打包 `boot_b`、`vendor_boot_b` 和 `dtbo_b`

TB320FC 的 ABL 使用 **Android Boot Header v4**：

- 内核和通用 initramfs 放在 `boot` 分区；
- **设备树（DTB）、内核命令行（`--vendor_cmdline`）和 bootconfig 从 `vendor_boot` 分区读取**；
- 原厂 `dtbo` 带有 Gunyah HypOverlay，叠到主线设备树上会直接卡死。

所以**不能**把 DTB 拼在 `Image.gz` 后面只刷一个 `boot.img`——那样会卡在开机 Logo。下面假设 **A 槽保留原厂安卓不动，B 槽用来装 Linux**，打包三份镜像。

先解包第 0 步备份的原厂 `vendor_boot_b.img`，核对本机的页大小与加载地址（在我实机的 TB320FC 上分别是 `pagesize=4096`、`base=0x00000000`、`kernel_offset=0x00008000`、`ramdisk_offset=0x01000000`、`tags_offset=0x00000100`、`dtb_offset=0x01f00000`）：

```bash
unpack_bootimg --boot_img backup/vendor_boot_b.img --out out/stock-vb --format=mkbootimg
```

确认地址一致后，打包三份镜像（`<KREL>` 换成第 1 步对应的内核版本目录名）：

```bash
KREL="$(ls out/modules/lib/modules | head -n 1)"
INITRD="/mnt/y700-root/boot/initrd.img-${KREL}"

# 空 vendor_ramdisk 与最小 bootconfig
mkdir -p out/vempty
(cd out/vempty && echo -n "" | cpio -o -H newc 2>/dev/null | gzip -6 > ../empty_vendor_ramdisk.gz)
printf "y700.linux=1\n" > out/vendor_bootconfig.txt

CMDLINE="bootconfig root=PARTLABEL=ubuntu rw rootwait console=tty0 fbcon=rotate:1 loglevel=4 clk_ignore_unused pd_ignore_unused"

mkbootimg \
  --header_version 4 \
  --kernel out/Image \
  --ramdisk "$INITRD" \
  --os_version 13.0.0 \
  --os_patch_level 2025-02 \
  --cmdline "" \
  --out out/boot_b.img \
  --pagesize 4096 \
  --base 0x00000000 \
  --kernel_offset 0x00008000 \
  --ramdisk_offset 0x01000000 \
  --tags_offset 0x00000100 \
  --dtb out/sm8475-lenovo-asphalt.dtb \
  --dtb_offset 0x01f00000 \
  --vendor_cmdline "$CMDLINE" \
  --vendor_ramdisk out/empty_vendor_ramdisk.gz \
  --vendor_bootconfig out/vendor_bootconfig.txt \
  --vendor_boot out/vendor_boot_b.img

# 4 KiB 全零 dtbo_b，跳过原厂 Gunyah HypOverlay
dd if=/dev/zero of=out/dtbo_b.img bs=4096 count=1 status=none
```

说明：
- 联想 ABL 对 `boot` 分区有约 **48.9 MiB** 限制。如果标准的 `initrd.img` 过大导致 `out/boot_b.img` 超过 48 MiB，可以改用压缩内核 `gzip -9 -c out/Image > out/Image.gz` 传给 `--kernel`，或者精简 initramfs（`MODULES=dep` / 最小 busybox initramfs）。
- 打包完建议用 `unpack_bootimg --boot_img out/boot_b.img` 和 `unpack_bootimg --boot_img out/vendor_boot_b.img` 检查一遍，确认 DTB、cmdline 和大小都没问题再刷。

### 4.3 刷入 B 槽启动

Header v4 下，单纯 `fastboot boot` 不会替换当前活动槽的 `vendor_boot` 和 `dtbo`，拿来测试主线内核通常会直接卡在 Logo。稳妥的做法是确认当前安卓在 A 槽后，只写 B 槽的三个分区：

```bash
fastboot getvar current-slot   # 确认原厂安卓在 a 槽；如果当前在 b 槽，请把下面全部改用另一槽
fastboot getvar unlocked       # 必须为 yes

fastboot flash boot_b        out/boot_b.img
fastboot flash vendor_boot_b out/vendor_boot_b.img
fastboot flash dtbo_b        out/dtbo_b.img
```

确认三条 `flash` 全部 `OKAY` 后再切槽重启（任意一条报错就先别切槽）：

```bash
fastboot set_active b
fastboot reboot
```

### 4.4 切回安卓与恢复

按住 **电源键 + 音量减** 进入 Fastboot：

- **切回 A 槽原厂安卓**：
  ```bash
  fastboot set_active a
  fastboot reboot
  ```
- **把 B 槽还原成原厂备份**：
  ```bash
  fastboot flash boot_b        backup/boot_b.img
  fastboot flash vendor_boot_b backup/vendor_boot_b.img
  fastboot flash dtbo_b        backup/dtbo_b.img
  ```
- 注意：切换槽位不会还原此前改动过的 GPT 分区表或已经清空的安卓用户数据。

---

我自己在平板上日常用的完整桌面环境（包含控制中心、快捷磁贴和独立后台服务）不在这个仓库里，演示和开发记录见 [rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)。
