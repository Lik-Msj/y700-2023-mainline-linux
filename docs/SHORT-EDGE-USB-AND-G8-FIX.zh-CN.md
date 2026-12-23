# 联想拯救者 Y700 二代（`TB320FC`）短边 USB-C 数据通路与小鸡 G8 免搭电直连技术详解

[English](SHORT-EDGE-USB-AND-G8-FIX.md) | 简体中文

本文完整记录我们在**联想拯救者 Y700 二代（2023 / `TB320FC` / `asphalt` / `SM8475`）**主线 Linux `7.3` + Ubuntu `26.04.1` 系统中完成的两项底层逆向与纯软件修复：

1. **打通主线 Linux 短边（`port1` / C2）USB 2.0 数据通路**：逆向联想原厂内核模块，挖出未写入设备树 DTS 的 **`TLMM GPIO 88`** 双口 USB 2.0 `D+/D-` 切换开关与 **`eusb2_repeater@4f`** C1/C2 双套调参，让短边口稳定支持 480 Mbps 高速外设与扩展坞。
2. **纯软件根治小鸡 G8（GameSir G8）等带直通充电口手柄的短边闪灯死循环**：反汇编高通签名 ADSP 固件（`adsp.b14`）与实机 ULOG，查明连联想原厂安卓也长期依赖“插线搭电（Jump-Start）”绕过的南芯 **`SC2150`** `VCONN` 2.5 ms 闪断根因，并通过精准指纹触发的 **`TLMM GPIO 28/29`** 5V OTG 接管方案实现**裸夹秒连、免搭电直用**，且零影响普通扩展坞、快充、长边外设与深度休眠。

完整定制系统与真机录屏演示：**[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)** · 官网图文详解：**[codecodev.com/guides/y700-short-edge-usb-g8/](https://codecodev.com/guides/y700-short-edge-usb-g8/)**

---

## 一、Y700 二代双 Type-C 硬件架构拆解

Y700 二代机身虽有两个 Type-C 接口，但骁龙 8+ Gen 1（`SM8475`）仅有一颗 DWC3 USB 控制器（`a600000.usb`）。联想将两个口拆分给两套不同的 Type-C 控制芯片，并共用 USB 2.0 数据链路：

| 接口 | 机身位置 | Type-C / PD 控制芯片 | 数据与供电能力 | OTG 5V / 过流控制（ADSP） |
|---|---|---|---|---|
| `port0`（`C1`） | 长边（横屏下侧） | 高通 `PM8350B` 原生 Type-C / VCONN | USB 3.1/3.2 10 Gbps + DP 外接屏 + USB 2.0 + NCM | `TLMM GPIO 87`（`c1 ocp`）、`GPIO 54`（`c1 otg`） |
| `port1`（`C2`） | 短边（横屏右侧） | 外挂南芯 **`SC2150`** TCPC（`I2C bus 0x0a`，地址 `0x4e`，中断 `GPIO 34`） | USB 2.0（480 Mbps）+ PD PPS 2:1 电荷泵快充与旁路 | `TLMM GPIO 28`（`c2 ocp`）、`GPIO 29`（`c2 otg`） |

### 完整 Type-C / 供电 TLMM GPIO 映射（提取自 `adsp.b14` 与原厂模块）

| TLMM GPIO | 信号 / 功能 | 原厂控制方 | 说明 |
|---|---|---|---|
| `GPIO 28` | `c2 ocp` | ADSP `HandleCommandSourceVbus` | 短边 OTG 过流/防倒灌负载开关（`1 = 开`） |
| `GPIO 29` | `c2 otg` | ADSP `HandleCommandSourceVbus` | 短边 5.2V OTG 升压使能（`1 = 开`） |
| `GPIO 34` | `SC2150_IrqPin_Cb` | ADSP | 南芯 SC2150 TCPC 中断脚 |
| `GPIO 54` | `c1 otg` | ADSP | 长边 OTG 升压使能 |
| `GPIO 87` | `c1 ocp` | ADSP | 长边 OTG OCP 负载开关 |
| `GPIO 88` | **C1 / C2 USB 2.0 `D+/D-` 模拟开关** | 原厂 `ucsi_glink.ko`（DTS 中缺失） | `0 = 长边 C1`，`1 = 短边 C2` |
| `GPIO 90` | `fsa4480_logic_switch` | WCD 模拟音频开关 | 与 USB 2.0 数据路由无关 |

---

## 二、发现一：主线 Linux 短边原本“只供电不通数据”的原因

在主线 Linux `7.3` 下，把普通 USB-C 扩展坞（仅挂 `Rd`、`vconn=no`）插进短边（`port1`）时，5.2V 供电稳如磐石（`GPIO 28=1, GPIO 29=1`），但 `a600000.usb`（`usb1-port1`）始终停留在 `not attached`。

反编译联想原厂安卓 `vendor_ramdisk00` 中的 `ucsi_glink.ko` 与 `repeater-i2c-eusb2.ko` 后，定位到两处未出现在 DTS 中的隐藏逻辑：

1. **硬编码的 `TLMM GPIO 88` 双口 USB 2.0 开关**：原厂 `ucsi_glink.ko` 直接操作 Linux GPIO `389`（`0x185` = 原厂 TLMM 基址 `301` + `88` → **`TLMM GPIO 88`**）：
   - `GPIO 88 = 0`（延时 `10 ms`）：`D+/D-` 切向**长边（`C1` / `port0`）**；
   - `GPIO 88 = 1`（延时 `50 ms`）：`D+/D-` 切向**短边（`C2` / `port1`）**。
2. **`eusb2_repeater@4f`（I2C-1 地址 `0x4f`）双口独立调参**：原厂 `repeater-i2c-eusb2.ko` 按当前数据口切换 5 组信号均衡寄存器：
   - **`C1`（长边 `port0`）**：`0x06=0x44, 0x07=0x12, 0x08=0x65, 0x09=0x02, 0x0A=0x03`
   - **`C2`（短边 `port1`）**：`0x06=0x44, 0x07=0x33, 0x08=0x66, 0x09=0x02, 0x0A=0x03`

### 实机验证（短边插普通 USB-C 扩展坞）

通过 Linux GPIO v2 chardev ioctl（`f100000.pinctrl`）将 `TLMM GPIO 88` 拉高为 `1` 并写入 `C2` 调参后，短边扩展坞在 0.5 秒内稳定以 480 Mbps 高速枚举：

```text
y700-usb-autorole: switched -> host (via port1, usb2_mux=port1 gpio88=1)
Bus 001 Device 004: ID 2109:2817 VIA Labs, Inc. USB2.0 Hub  (480M High-Speed)
```

---

## 三、发现二：小鸡 G8 在短边“一直闪灯连不上”的真正根因

拉高 `GPIO 88 = 1` 后，普通扩展坞在短边已完全正常，但将带直通充电口的**盖世小鸡 G8（GameSir G8 Galileo）**裸夹在短边时，手柄指示灯依然每 ~600 ms 闪烁一次无法识别——这与联想原厂安卓下国内外玩家长期吐槽的通病一模一样（全网社区此前普遍只能靠“拿充电线给 G8 底部通一下电再拔掉”的物理搭电法绕过）。

但同一支小鸡 G8 插在**长边（`port0`，`PM8350B`）**无需搭电即可直接识别。

### 实机抓包：ADSP 内部 ULOG 时间线（`/dev/rpmsg0`，`PMIC_LOGS_ADSP_APPS`）

先核对确认：平板安卓 `modem_a` 分区与 Linux `/usr/lib/firmware/` 中的 `adsp.b14`（SC2150 驱动段）**逐字节完全一致**。直接从运行中的 Hexagon ADSP 抓到完整的接入→掉线微秒级日志（19.2 MHz QTimer 节拍）：

```text
0xE8155AD5  SC2150:cc_status(0x1D):09, role_ctrl(0x1A):6A     # CC1=Ra(1), CC2=Rd(2), DRP=1
0xE816A765  TCPM update: ConnectPartnerType=4 (CABLE_AND_UFP), bRaPresent=1
0xE816A823  sc2150_typec_set_vconn_control: En:1, Ctrl:1, CcOrientation:0
0xE8177501  HandleCommandSourceVbus: set c2 ocp::SourceVbus= 1  (GPIO 28 = 1)
0xE8177575  HandleCommandSourceVbus: set c2 otg::SourceVbus= 1  (GPIO 29 = 1)
   --- 拉高 c2 otg 仅 +2.5 ms 后（5V VBUS 甚至还没升到位！）---
0xE818306D  SC2150_IrqPin_Cb:: Events: 000001 (CCStChgIrq)
0xE818C33B  SC2150:cc_status(0x1D):30, role_ctrl(0x1A):6A     # Looking4Connection=1, CC=0/0!
0xE818C37D  SC2150-TYPEC:[CC_State] 1/2 -> 15/15 (DRP_TOGGLING)
0xE818C3EB  SC2150-TYPEC:move state: 7 (Attached.SRC) --> 2 (UnattachedWait.SRC)
0xE8197411  SC2150-TYPEC:[Power_State] VBUS_LEVEL: 2 (5.2V)   # 晚了 2.7 ms 才升到位
   --- +35 ms 后 ADSP 拉低 GPIO 28/29 断电 → 等 456 ms 泄放到 vSafe0V → 陷入死循环 ---
```

### 签名固件 `adsp.b14` 反汇编定位的两处缺陷

使用 `llvm-objdump` 反汇编 `adsp.b14` 确认：

1. **`sc2150_typec_set_vconn_control`（`0x600cd494..0x600cd4bc`）VCONN 使能与极性时序缺陷**：
   - 固件在开启 VCONN 时，先写 `reg 0x1C |= 0x01` 打开 VCONN，**之后才写 `reg 0x19 |= 0x01` 切换 CC 极性**，且 `SC2150` 的 `ROLE_CONTROL (0x1A)` 仍停留在 `0x6A`（`DRP = 1`）。
   - 小鸡 G8 因内置直通快充 PD 控制器，冷启动时向主机呈现 **`CC1=Ra, CC2=Rd`**（请求开 `VCONN`），踩中该分支后在 `c2 otg` 开启仅 `2.5 ms` 时就触发 `CC_STATUS=0x30`（`Looking4Connection=1`），`SC2150` 误判拔出并切断 5V，导致 G8 的 MCU 永远来不及完成上电启动。
   - 这也彻底解释了为什么“插一下充电线再拔掉”就能恢复：外接 5V 先把 G8 内部的 PD 芯片唤醒，G8 立刻与 `SC2150` 协商进入 **`mode=usb_power_delivery`、`vconn=no`** 正常受电态，不再拉 `Ra` 请求 `VCONN`，拔线后短边 5V 即可平滑接管。
2. **`PmSchgTypec_SetPortRole`（`0x60095064`）越界拦截**：
   - `PmSchgTypec_SetPortRole` 校验 `if (pmic_index > 8) return INVALID_ARGUMENT`，而 `SC2150` 编号正好为 `9`；加之 `adsp.b14` 为高通 Secure Boot RSA 签名镜像且 `SC2150` I2C 总线（`0x0a`）由 ADSP 独占，无法通过修改固件或 UCSI 命令关闭其 `VCONN` / `DRP`。

---

## 四、纯软件根治方案：精准指纹触发的 `GPIO 28/29` C2 5V OTG 接管

继续反汇编 `adsp.b14` 发现了绕过该缺陷的干净路径：

- 整个 `adsp.b14` 中，**`GPIO 28`（`c2 ocp`）与 `GPIO 29`（`c2 otg`）仅在 `HandleCommandSourceVbus`（`0x601123b4..0x60112520`）状态切换时被写入**，空闲期 ADSP 不会去轮询或覆写这两个引脚。
- 反汇编 `typec_handle_ps_change`（`0x600c945c`，状态 `6 = AttachWait.SRC`）确认：只要 `VBUS_LEVEL = 2`（5.2V 在线）且 CC 线为 `Ra+Rd`，**`SC2150` 会安静停留在 `AttachWait.SRC`（持续在 CC2 上给出标准 `Rp` 声明）**，既不会进入状态 `7` 踩中有 bug 的 `VCONN` 路径，也不会拉低 `GPIO 28/29`，更不会误判为充电器。
- 同时，短边 USB 2.0 `D+/D-` 经 `fsa4480_2`（`1-0042`）→ `TLMM GPIO 88` → `eusb2_repeater@4f` 直连 `a600000.usb`，完全不经过 `SC2150`。

### 自动检测逻辑与四重安全兜底

我们在定制版 `y700-usb-autorole` 守护进程中监听内核级 `typec` + `usb` 事件（`udevadm monitor --kernel`），采用零误伤的状态机：

1. **精准闪断指纹（零误伤其他设备）**：
   - 仅当短边 `port1` 连续 **2 次**出现 `port1-partner` 的 `add → remove` 脉冲，单次时长落在 **`12–220 ms`**（实测 `38–48 ms`）、两次间隔 **`0.25–1.60 s`**（实测 `590–630 ms`），且接入时为 `power_role = [source]`、同时 `/sys/bus/usb/devices/1-1` 未枚举出设备时，才判定命中 `SC2150` `VCONN` 闪断缺陷。
   - 普通扩展坞（`vconn=no` 稳定在线）、充电器（`power_role = [sink]`）及长边外设均完全走原厂原生路径，绝不触发接管。
2. **有序上电接管**：
   - 第 2 次闪断后等待 `60 ms`（确认 ADSP 已写完 `GPIO 28/29 = 0` 且 `port1` 非充电输入），依次切换 `GPIO 88 = 1` + `eusb2_repeater` `C2` 调参 + `a600000.usb` `host` 模式，再按顺序拉高 **`GPIO 28 = 1`（`c2 ocp`）** → 延时 `5 ms` → **`GPIO 29 = 1`（`c2 otg`）**。
3. **四重硬件/软件安全退出**：
   - **2.5 秒未枚举自动断电 + 8 秒冷却**：拉高 5.2V 后 2.5 秒内若 `/sys/bus/usb/devices/1-1` 未出现 USB 设备，立刻按反序拉低 `GPIO 29 = 0` → `GPIO 28 = 0` 并释放 GPIO 句柄交还 ADSP，进入 8 秒冷却避免反复拉电。
   - **拔出 `< 10 ms` 瞬断**：直接监听内核 `/usb1/1-1` 的 `usb remove` 事件（辅以 1 秒兜底巡检），拔出手柄瞬间切断 `GPIO 29/28` 并归还引脚，绝不在空口残留 5V。
   - **充电 / 冲突即时避让**：若 `port1` 变为 `[sink]`（例如给 G8 底部插入充电线）、长边 `port0` 插入 Host 外设、手动覆写或服务退出，立即断电释放引脚。
   - **硬件 OCP 限流保护**：`GPIO 28` 本身控制板载短边 OTG 过流/防倒灌开关，且仅在 `SC2150` 刚刚确认短边为无外电 `source` 连接后才触发。
4. **双口并发优先级（Host 优先于纯充电 Sink）**：
   - `port1` 处于 Host 外设（手柄/扩展坞）时，**长边 `port0` 插入充电器开启 `0 mA` 硬件旁路供电不会抢走 `GPIO 88` 数据开关**，实现“长边旁路直供 + 短边裸夹 G8”同时工作。

### 真机实测记录（短边裸夹小鸡 G8，全程零充电线）

```text
01:21:14 y700-usb-autorole: SC2150 VCONN-drop loop detected on port1; engaging C2 5V OTG rescue (gpio28=1 gpio29=1 gpio88=1)
01:21:15 y700-usb-autorole: port1 rescue succeeded -> enumerated 054c:0ce6 (GameSir-G8)
```

- **USB 枚举与输入设备**：`Bus 001 Device 010: ID 054c:0ce6 Sony Corp. DualSense wireless controller (PS5)`（`GameSir-G8`，生成 `/dev/input/js0`、`/dev/input/event10`、`/dev/hidraw0`；安卓/HID 模式 `3537:0108` 同样验证通过）。
- **电源与充电遥测**：`qcom-battmgr-usb/online = 0`，`battery/status = Discharging`，整机电流 `-229 mA`（无自充回环、无 ADSP 抢脚冲突，`a600000.usb/power/control = auto`）。
- **拔出与回归**：拔出手柄后毫秒级释放 `GPIO 29/28/88`，短边立刻恢复原生 `SC2150` 控制，后续插 PD PPS 快充或普通扩展坞均正常。

---

## 五、关于安卓 Root 端（ZUI / ColorOS 17）的可移植性说明

由于原厂安卓与主线 Linux 运行的是**同一份 `adsp.b14` 固件**，这套方案在已 Root 的安卓系统（Magisk / KernelSU / APatch）上同样具备完整可行性；核对原厂安卓设备树与内核模块后仅需处理一处软件限制：

- 原厂 **`dwc3-msm.ko`** 已暴露 `/sys/devices/platform/soc/a600000.ssusb/mode`（支持 root 写入 `host` / `none`）；
- 原厂 **`ucsi_glink.ko`** 写 `GPIO 88`（`389`）未占用 `gpio_request`，用户态 `/dev/gpiochip*` 可直接控制；
- **唯一软件门槛**：原厂安卓设备树声明了 `qcom,gpios-reserved = <0x1c 0x1d 0x1e 0x1f>`（GPIO 28–31），导致安卓的 `pinctrl-msm.ko` 拒绝用户态访问 `GPIO 28/29`——但我们在 Linux 上已实证**硬件 TrustZone 并未锁死这两个引脚**。只要在 `dtbo`/`vendor_boot` 中移除 `0x1c 0x1d`，或借助一个极小的 KSU/APatch 内核模块直接写 TLMM `0x0F11C004` / `0x0F11D004`，即可在安卓下复现完全一致的免搭电直连体验。

---

## 了解完整定制系统

上述短边 USB 2.0 自动切换与小鸡 G8 免搭电直连能力已内置于我们的 **Y700 主线 Ubuntu 26.04** 定制系统中，与 144 Hz 高刷切刷、0 mA PMIC 硬件旁路、4K60 / 8K30 硬解与原生 ARM64 Turnip PC 游戏栈开箱即用。欢迎前往 **[rom.codecodev.com/y700-ubuntu/](https://rom.codecodev.com/y700-ubuntu/)** 查看 6 支实机演示视频与最新开发进度。
