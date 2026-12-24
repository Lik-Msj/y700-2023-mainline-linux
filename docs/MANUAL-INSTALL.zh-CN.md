# 从源码手工搭建与启动指南（DIY 完整流程）

[English](MANUAL-INSTALL.md) | 简体中文

本文面向具备 Linux 折腾经验的开发者与玩家，说明如何仅凭本开源仓库，在 **联想拯救者 Y700 二代（2023 / `TB320FC` / `asphalt`）** 上从零交叉编译主线 Linux `7.3` 内核、提取本机闭源固件、组装 ARM64 Ubuntu 26.04（`resolute`）最小根文件系统并验证启动。

> [!CAUTION]
> 调整 UFS 分区表与刷写 `boot` 分区存在清除安卓全部个人数据及导致无法开机的风险。动手前务必完整备份个人数据与底层关键分区。

---

## 准备条件

- **已解锁 Bootloader**：`fastboot getvar unlocked` 必须返回 `yes`。动手前可先用纯本地浏览器工具做一遍只读核验：[tool.codecodev.com/adb/#preflight](https://tool.codecodev.com/adb/#preflight)。
- **安全电量与线材**：电量保持 `≥ 50%`（Fastboot 电压 `≥ 3.85 V`），优先插主板后置 USB 口，避开松动扩展坞。
- **Linux 构建宿主机**：x86_64 或 ARM64 Linux，安装 `git`、`make`、`bc`、`bison`、`flex`、`libssl-dev`、`libelf-dev`、`gcc-aarch64-linux-gnu`、`debootstrap`、`qemu-user-static`（x86_64 宿主机需要）、`mkbootimg`、`adb` 与 `fastboot`。

---

## 第 0 步：必须先做的备份（严禁跳过）

1. **导出安卓个人数据**（照片、聊天记录、应用与游戏存档）。安卓 `userdata`（`sda15`）开启了文件级加密（FBE），常规无法在线无损缩容；为 Linux 划出独立分区后需要格式化安卓数据区。
2. **备份底层分区表与原厂关键分区**（通过已 root 的安卓 shell、自定义 Recovery 或 9008/EDL 备份并拷出到电脑）：
   - `/dev/block/sda` 的主/备 GPT 分区表
   - `boot_a`、`boot_b`、`vendor_boot_a`、`vendor_boot_b`、`vbmeta_a`、`vbmeta_b`、`dtbo_a`、`dtbo_b`
   - `persist`（包含每台机器独有的 CS35L45 双扬声器出厂阻抗校准数据）
3. 确认平板未曾误刷公用 `sn.img`，并把备份妥善保存在平板以外的电脑硬盘上。

---

## 第 1 步：交叉编译主线内核、DTB 与模块

拉取本仓库并运行可复现编译脚本：

```bash
git clone https://github.com/Lik-Msj/y700-2023-mainline-linux.git
cd y700-2023-mainline-linux
./scripts/build-kernel.sh
```

核对 `./out/` 产物：

- `out/Image`：未压缩 ARM64 Linux 内核镜像
- `out/sm8475-lenovo-asphalt.dtb`：设备树二进制
- `out/modules/lib/modules/<kernelrelease>/`：已裁剪内核模块
- `out/SHA256SUMS.txt`：产物校验清单

---

## 第 2 步：从自己平板本地提取专有闭源固件

高通与联想专有固件受版权保护，本仓库**不进行二次分发**。请从你本机原厂分区（`vendor`、`modem`/`image`、`persist`）本地提取，并放入 Linux 根文件系统的 `/lib/firmware/` 对应路径。

以下是 `arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts` 及驱动实际加载的精确固件路径：

| Linux 根文件系统目标路径（`/lib/firmware/...`） | 作用 | 本机原厂常见来源 |
|---|---|---|
| `qcom/sm8475/lenovo/tb320fc/a730_zap.mdt`（及 `.b*`） | Adreno 730 GPU ZAP 着色器固件 | `/vendor/firmware_mnt/image/a730_zap.*` |
| `qcom/sm8475/lenovo/tb320fc/vpu20_4v.mbn` | 高通 Iris VPU20 硬件视频解码固件 | `/vendor/firmware/vpu20_4v.mbn` |
| `qcom/sm8475/lenovo/tb320fc/adsp.mdt`（及 `.b*`、`adsp*.jsn`） | 音频 DSP（AudioReach / 声音 / 充电 GLINK） | `/vendor/firmware_mnt/image/adsp*` |
| `qcom/sm8475/lenovo/tb320fc/cdsp.mdt`（及 `.b*`、`cdsp*.jsn`） | 计算 DSP（FastRPC） | `/vendor/firmware_mnt/image/cdsp*` |
| `qcom/sm8475/lenovo/tb320fc/slpi.mdt`（及 `.b*`、`slpi*.jsn`） | 传感器低功耗协处理器（陀螺仪 / 光感 / 霍尔） | `/vendor/firmware_mnt/image/slpi*` |
| `novatek/lenovo-tb320fc.bin` | NT36523N TDDI 触控与主动式手写笔固件 | `/vendor/firmware/novatek_ts_fw.bin`（复制并重命名） |
| `cirrus/cs35l45-dsp1-spk-prot-spk1-cs35l45.{wmfw,bin}`<br>`cirrus/cs35l45-dsp1-spk-prot-spk2-cs35l45.{wmfw,bin}` | 双 CS35L45A 功放 Halo DSP 固件 | `/vendor/firmware/`（`cs35l45*`）+ 本机 `persist` 校准 |
| `ath11k/WCN6855/hw2.1/` | Wi-Fi 6E 固件与板级校准（`board-2.bin`） | 上游 `linux-firmware` + 本机 `bdwlan*` / `board-2.bin` |
| `qca/` | 蓝牙 5.3 固件（`hpbtfw*.tlv`、`hpnv*.b*`） | 上游 `linux-firmware` + 本机 NV 文件 |

> [!NOTE]
> 双 AW86927 X 轴 HD 马达的 8V 自动刹车 SRAM 波形已由内核补丁 `0004`（`drivers/input/misc/aw86927.c`）直接驱动，基础震动无需额外 `.bin` 波形文件。

---

## 第 3 步：组装最小 ARM64 Ubuntu 26.04 根文件系统

### 3.1 初始化基础系统

准备目标 `ext4` 镜像或已挂载的 `PARTLABEL=ubuntu` 分区，用 `debootstrap` 初始化 ARM64 Ubuntu 26.04（`resolute`）：

```bash
sudo debootstrap --arch=arm64 resolute /mnt/y700-root http://ports.ubuntu.com/ubuntu-ports/
```

写入第 1 步编译的内核模块与第 2 步提取的固件：

```bash
sudo cp -a out/modules/lib/modules/* /mnt/y700-root/lib/modules/
# 将本地提取的固件树复制到 /mnt/y700-root/lib/firmware/
```

### 3.2 安装高通外设服务与图形组件（在 `chroot` 内）

挂载 `/dev`、`/proc`、`/sys` 进入 `chroot`（或使用 `systemd-nspawn`）：

1. 安装基础网络、高通外设守护进程、GPU 驱动与 initramfs 工具：
   - `linux-firmware`、`initramfs-tools`、`systemd-timesyncd`、`network-manager`、`bluez`、`wpasupplicant`
   - 高通用户态外设服务：`qrtr-tools`、`protection-domain-mapper`（`pd-mapper`）、`rmtfs`、`tqftpserv`
   - Mesa Turnip Vulkan / OpenGL / VA-API 驱动（`mesa-vulkan-drivers`、`libgl1-mesa-dri`、`mesa-va-drivers`）与 Wayland 桌面环境（如 `ubuntu-desktop-minimal` 或 `gnome-core`）
2. 配置 `/etc/fstab` 将 `PARTLABEL=ubuntu` 挂载至 `/`（`ext4,noatime`），并设置主机名、用户、区域与 SSH。
3. 为第 1 步编译出的内核版本（`<KREL>`）生成 initramfs：
   ```bash
   update-initramfs -c -k <KREL>
   ```
   确认 UFS 存储与 `ext4` 相关驱动已内建或打入 initramfs。

### 3.3 合入用户态配套补丁（`patches/userspace/`）

如需完整实现四向旋转不倒转的摄像头预览、500 ms 防抖自动旋转、USB-C DisplayPort 硬件音频及三摄 ISP 调色，请按 [patches/userspace/README.md](../patches/userspace/README.md) 分别重新编译安装这 5 组上游补丁：

1. `PipeWire`（`0001-pipewire-libspa-libcamera-dynamic-display-orientation.patch`）
2. `iio-sensor-proxy`（`0002` + `0003`）
3. `audioreach-topology`（`0004-audioreach-y700-displayport-audio-topology.patch`）与 `Lenovo-Y700` ALSA UCM2 配置
4. `libcamera` 0.7.0（`0005-libcamera-softisp-awb-ccm-agc-and-y700-sensors.patch`）

### 3.4 建议的运行时调优

- **Adreno 730 GTK4 与 Turnip**：在 Linux `7.3.11` + `patches/kernel/0009` + Mesa `26.2.4` 环境下，**已无需再设置全局 `TU_DEBUG=flushall`**（实测无 GTK4 文字残影，可释放完整 Turnip Vulkan 性能）。
- **WCN6855 PCIe ASPM**：通过 udev 规则或 systemd 服务关闭 WCN6855 PCIe 链路的 `L1.1`/`L1.2` 子状态，消除内核 PCIe 可纠正告警。
- **硬件可写 RTC**：`pmk8350_rtc` 已通过 `pmk8350_sdam_2@0x74` 持久保存 4 字节时钟偏移，冷重启 `t=0.21s` 即自动还原真实时间；保持 `systemd-timesyncd` 启用即可自动完成首次写入与漂移校准。

---

## 第 4 步：划分 UFS 分区并打包启动镜像

### 4.1 划分 `PARTLABEL=ubuntu`（`sda16`）

**务必先完成第 0 步全部备份**，再在 Recovery 或 Linux 维护环境中操作：

1. 保留 `sda15`（`userdata`）原有起始扇区与属性，将其缩小到计划留给安卓的容量（例如 128 GiB）。
2. 在剩余空间新建 `sda16`，GPT 分区名设为 `ubuntu`（`PARTLABEL=ubuntu`）并格式化为 `ext4`。
3. 将第 3 步组装好的根文件系统同步到 `sda16`（`rsync -aHAX --numeric-ids ...`）。
4. 提示：由于安卓 FBE 加密限制，缩容后首次回到安卓需格式化 `userdata`。

### 4.2 打包 Android Boot Header v4 镜像

联想 ABL 对 `boot` 分区有严格体积上限（≤ **48.9 MiB**）。先压缩内核并拼接 DTB，再用 `mkbootimg` 按 Header v4 打包：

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

确认生成的 `out/boot-linux.img` 体积稳妥小于 48 MiB。

### 4.3 先用 `fastboot boot` 零写入试启动

强制关机后按住 **电源键 + 音量减** 进入 Fastboot，优先加载到内存试启，不改写任何分区：

```bash
fastboot boot out/boot-linux.img
```

确认能够稳定进入 Linux 并完成基础硬件验证后，可将其刷入非活动槽位（例如把 `boot_b` 作为独立 Linux 槽，原机安卓 `boot_a` 保持不动）：

```bash
fastboot flash boot_b out/boot-linux.img
fastboot set_active b
fastboot reboot
```

### 4.4 Fastboot 随时切回原厂安卓

需要切回安卓或排查无法启动时，按住 **电源键 + 音量减** 进入 Fastboot 执行：

```bash
fastboot set_active a
# 若曾修改过 boot_a，用第 0 步备份还原：
# fastboot flash boot_a boot_a_backup.img
fastboot reboot
```

---

## 不想从零编译与手动切分区？

本仓库已完整公开内核、设备树与上游用户态补丁源码，具备 Linux 经验的玩家可以随时按上述步骤自行复现。如果你更希望省去交叉编译、桌面调教、固件接线和手动算分区的繁琐流程，基于本内核仓库构建的**独立网页版可视化一键刷机工具与开箱即用 Ubuntu 26.04 成品包**正在 [rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/) 持续推进，早鸟首发动态与开发赞助可通过 [爱发电](https://ifdian.net/a/codecodev) 获取。
