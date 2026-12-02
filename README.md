<div align="center">

# 🎲 Dice A Million — 安卓双人局域网联机移植 (Android LAN Co-op)

**免中继同热点直连 · 全屏 20:9 无黑边零拉伸 · 全量中文联机 UI · 基于 GameMaker VM 跨端注入**

[简体中文](README.md) | [English](README_EN.md)

[![Platform](https://img.shields.io/badge/Platform-Android%20(arm64%20%2F%20armeabi--v7a)-3DDC84?logo=android&logoColor=white)](#)
[![Base](https://img.shields.io/badge/Game%20Version-v1.1.0.8%20(VM)-blueviolet)](#)
[![Co-op](https://img.shields.io/badge/Mode-2P%20Hotspot%20P2P%20%2F%20LAN%20Relay-orange)](#)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

<img src="docs/images/menu.png" width="820" alt="主菜单 20:9 全屏效果" />

</div>

---

## ✨ 核心特性

- **📱 手机同热点 / 同 Wi-Fi 免电脑直连**：房主内置 TCP `7777` 服务端与 UDP `7778` 局域网广播发现，两台手机连同一热点或 Wi-Fi 即可**一人建房、另一人自动发现加入**（同时保留手动输入房主 IP 与 Python TCP 中继兜底模式）。
- **🖥️ 真全屏无黑边、1:1 零拉伸变形**：
  - 安卓端启用 `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES`，完整铺满挖孔/刘海屏。
  - 引擎端自动按设备真实宽高比扩展视野，并在渲染合成阶段无缝续接当前房间背景色与动态纹理，彻底消除 `19.5:9 / 20:9 / 21:9` 手机左右黑边，同时核心 `1366×768` 棋盘与 UI 保持 1:1 原始比例不拉伸。
- **🇨🇳 联机 Mod 全量汉化与重设计 UI**：
  - 全部联机界面、提示横幅、等待动效、投票标签均使用内置 `fnt_cjk`（Noto Sans SC）字库全量中文化。
  - 重设计 **6×2 十二角色卡片选择界面**，完整展示全部 12 位角色（白掌、红掌、绿掌、紫掌、双色掌、蓝掌、静噪掌、黄掌、空掌、苍白掌、黑手、青掌），含「队友 / 已选」角标与底部属性/能力中文预览栏。
- **🤝 深度合作同步机制**（基于 [Pildu/multidice](https://github.com/Pildu/multidice) 适配与修复）：
  - **4 倍合作目标 + 共享池同步**：双方所有点数 / 筹码变动实时双向 Delta 同步，回合结算与商店退出采用双端屏障等待。
  - **双人联合掷骰**：双方选定骰子后通过 `ROLL_COMMIT` 注入对方桌面作为真实 `obj_dice` 协同结算，支持全部戒指/附魔/特殊骰联动。
  - **路线与跳关共识**：地图分支选择与 `投掷 / 跳过` 采用投票 + 确定性种子裁决，避免双端进度脱节。
  - **Steamworks 彻底解耦**：移除 Windows `Steamworks` 扩展并以安全 GML 桩函数替代全部 13 个调用；完整保留 `1.1.0.8` 原版 `coppermind` 戒指、`obj_faceweight_medal` 清理等逻辑。

---

## 📸 实机画面预览（MuMu 模拟器 `2400×1080` 20:9 实测）

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/lobby.png" alt="双人合作大厅" /><br/>
      <sub><b>1. 双人合作大厅</b>：创建房间 / 自动搜索 / 手动输入房主 IP 直连</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/charselect.png" alt="12角色中文选择界面" /><br/>
      <sub><b>2. 重设计的 12 角色选人界面</b>：支持中文属性与能力说明预览</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/paired.png" alt="配对就绪" /><br/>
      <sub><b>3. 双方配对与准备</b>：实时显示双方所选中文角色与准备状态</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/ingame.png" alt="局内合作对局" /><br/>
      <sub><b>4. 局内双人合作（20:9 全屏）</b>：4 倍合作目标 + 原生触控操作</sub>
    </td>
  </tr>
</table>

---

## 📖 使用方法（手机双端同热点联机）

1. **连接同一网络**：两台安卓设备连接同一个 Wi-Fi，或由一台手机开启移动热点让另一台连接。
2. **房主创建房间**：进入主界面下方 **「双人合作」→「创建房间」**，本机自动开放 `7777` 端口等待加入。
3. **队友加入房间**：
   - 正常情况：点击 **「加入房间」**，等待 1~2 秒列表自动出现房主 IP 后点击加入。
   - 若手机热点禁止 UDP 广播：在界面下方点击 **「房主 IP」** 填入房主手机局域网 IP（例如安卓热点常见网关 `192.168.43.1`），再点 **「手动直连」**。
4. **选角开局**：双方分别点击 **「选择角色」** 并点击 **「准备就绪」**，房主端自动统一下发随机种子开启双人局。

> 💡 **可选电脑中继模式**：仓库内 [relay/server.py](relay/server.py) 与 [relay/start_lan_relay.bat](relay/start_lan_relay.bat) 保留了上游轻量级 TCP 中继服务端，供需要经电脑/公网服务器转发的场景使用。

---

## 🏗️ 移植原理与架构说明

官方安卓版 `1.1.5` 使用 GameMaker `[LLVM-Android]` **YYC 原生编译**，业务逻辑已编入 `libyoyo.so`，无法直接注入 GML Mod。本项目采用 **PC VM 字节码跨端注入 + 同代官方 Android VM Runner** 方案：

1. **字节码层**：基于 Steam PC 正版 `v1.1.0.8` 的 `data.win`（内含完整 VM 字节码、触控分支与 22 个 GLSL ES 着色器），通过 [patch_android_lan.csx](mod/android_lan/patch_android_lan.csx) 移除 `Steamworks` 扩展、注入联机对象与全屏适配补丁，生成 `game.droid`。
2. **运行时壳**：使用 GameMaker LTS `2026.0.0.23` 官方 Android VM 运行时模板构建 Gradle 工程，并将外部音频/视频（非压缩存储 `eb.mp4`）/字体打包为标准签名 APK（支持 `arm64-v8a` 与 `armeabi-v7a`）。

详细技术交接与打包排坑记录请参考：[HANDOFF.md](HANDOFF.md)。

---

## 📂 仓库目录结构

```text
DiceAMillion-LAN/
├── mod/android_lan/                 # 安卓 LAN 联机 Mod 核心源码与 UTMT 注入脚本
│   ├── patch_android_lan.csx        # UndertaleModCli 自动化补丁脚本
│   └── gml/                         # 联机网络、P2P 直连、20:9 全屏适配、中文选人/大厅 UI (31 个 GML)
├── relay/                           # 可选 Python 局域网 TCP 中继服务端
│   ├── server.py                    # 异步 TCP 帧转发服务端 (默认监听 0.0.0.0:7777)
│   └── start_lan_relay.bat          # Windows 一键启动并显示本机局域网 IP
├── tools/AndroidRunnerBuild/        # 安卓 Gradle Runner 工程配置与刘海屏全屏补丁
├── docs/images/                     # MuMu 模拟器 20:9 实机截图
├── HANDOFF.md                       # 完整技术交接与构建维护手册
├── README.md                        # 中文说明文档
└── README_EN.md                     # English Documentation
```

> ⚠️ **版权声明**：本仓库仅包含开源 Mod 脚本、补丁源码与工程配置文件，**不包含**《Dice A Million》原版商业游戏程序、音频、视频、字体或成品 APK。自行构建时请使用个人合法购买的 Steam PC 正版游戏资源与官方 GameMaker Android Runtime。

---

## 🛠️ 自行编译指南（Windows）

### 准备环境
- 正版 Steam PC 版《Dice A Million》（`v1.1.0.8`）目录内的 `data.win`、`mus.dat`、`snd.dat`、`resources/`、`text/`
- [UndertaleModCli](https://github.com/UnderminersTeam/UndertaleModTool) `v0.9.2.0+`
- JDK 17、Android SDK (`build-tools 35.0.0`)、GameMaker LTS 2026 (`android` VM Runtime)

### 三步出包命令

```powershell
# 1. 对干净的 data_orig.win 注入联机与全屏汉化补丁，生成 game.droid
"" | & ".\tools\utmt-cli\UndertaleModCli.exe" load ".\extracted\data_orig.win" --scripts ".\mod\android_lan\patch_android_lan.csx" -o ".\extracted\game.droid" --overwrite -v

# 2. 将 game.droid 与正版游戏资源同步至 Gradle assets 目录
Copy-Item ".\extracted\game.droid" ".\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\assets\game.droid" -Force

# 3. 编译并签名 Release APK
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
Push-Location ".\tools\AndroidRunnerBuild"
.\gradlew.bat assembleRelease --no-daemon
Pop-Location
```

---

## 🙏 致谢

- 原版游戏开发者：**countlessnights** ([Dice A Million on Steam](https://store.steampowered.com/app/3430340))
- 上游 PC 联机 Mod 基础：**Pildu** ([Pildu/multidice](https://github.com/Pildu/multidice))
- 字节码注入工具：**UnderminersTeam** ([UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool))
