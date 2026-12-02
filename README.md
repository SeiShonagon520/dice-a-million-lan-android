<div align="center">

# 🎲 Dice A Million — Android LAN Co-op

**《Dice A Million》安卓双人局域网联机移植版**

免电脑同热点 P2P 直连 · 全比例自适应无黑边零拉伸 · 全量中文联机 UI · 基于 GameMaker VM 跨端注入

<p>
  <a href="README.md"><b>简体中文</b></a> &nbsp;·&nbsp;
  <a href="README_EN.md">English</a>
</p>

<p>
  <a href="https://github.com/SeiShonagon520/dice-a-million-lan-android/stargazers">
    <img src="https://img.shields.io/github/stars/SeiShonagon520/dice-a-million-lan-android?style=flat-square&logo=github&label=Stars" alt="GitHub Stars" />
  </a>
  <a href="#architecture">
    <img src="https://img.shields.io/badge/Platform-Android%20(arm64%20%2F%20armeabi--v7a)-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Platform Android" />
  </a>
  <a href="#architecture">
    <img src="https://img.shields.io/badge/Base%20Game-v1.1.0.8%20(VM)-6E56CF?style=flat-square" alt="Base Game Version" />
  </a>
  <a href="#quick-start">
    <img src="https://img.shields.io/badge/Co--op-2P%20Hotspot%20P2P%20%2F%20Relay-F97316?style=flat-square" alt="Co-op Mode" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-2563EB?style=flat-square" alt="MIT License" />
  </a>
</p>

<p>
  <a href="#features">核心特性</a> &nbsp;•&nbsp;
  <a href="#screenshots">实机预览</a> &nbsp;•&nbsp;
  <a href="#quick-start">联机教程</a> &nbsp;•&nbsp;
  <a href="#display-adaptation">全比例适配</a> &nbsp;•&nbsp;
  <a href="#architecture">移植架构</a> &nbsp;•&nbsp;
  <a href="#build">自行编译</a> &nbsp;•&nbsp;
  <a href="#faq">常见问题</a>
</p>

<br />

<img src="docs/images/menu.png" width="820" alt="主菜单 20:9 全屏实机效果" />
<br />
<sub>▲ MuMu 模拟器 Android 12（<code>2400×1080</code> 20:9 横屏）实测：真全屏无黑边、无拉伸、原生中文联机入口</sub>

</div>

---

> [!IMPORTANT]
> **版权与合法性声明**：本仓库**仅包含**开源 Mod 补丁脚本、GML 源码、可选中继服务端与 Gradle 工程配置，**不分发**《Dice A Million》任何商业游戏程序、音频、视频、字体或预编译 APK。自行构建时请使用您合法购买的 Steam PC 正版游戏资源与官方 GameMaker Android Runtime。

---

<a id="features"></a>
## ✨ 核心特性

- **📱 同热点 / 同 Wi-Fi 免电脑直连**：房主手机内置 TCP `7777` 服务端与每秒一次的 UDP `7778` 局域网广播。两台手机连同一热点或 Wi-Fi 即可**一人建房、另一人自动发现加入**，无需电脑或公网服务器；同时保留手动输入 IP 与 Python TCP 中继兜底模式。
- **🖥️ 全比例动态自适应，零黑边、1:1 不拉伸**：
  - 安卓端启用 `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES`，完整铺满刘海/挖孔屏。
  - 引擎端运行时实时读取每台设备的屏幕分辨率与宽高比，以 `1366×768` 为核心游玩区动态扩展视口并无缝续接房间底色与动态背景纹理，彻底告别黑边与拉伸变形。
- **🇨🇳 全量中文联机 UI 与重设计 6×2 选人界面**：
  - 全部联机大厅、顶部状态横幅、投掷/商店等待屏障、地图投票标签均基于内置 `fnt_cjk`（Noto Sans SC）全量汉化。
  - 重设计 **6×2 十二角色卡片界面**（白掌、红掌、绿掌、紫掌、双色掌、蓝掌、静噪掌、黄掌、空掌、苍白掌、黑手、青掌），带「已选 / 队友」实时角标与底部中文属性/能力说明栏。
- **💾 独立联机存档与随时续玩**：
  - 联机进度自动隔离保存至独立文件 `coop_run_<profile>.sav`，**绝不覆盖单人模式存档**。
  - 双方随时可退出到主菜单或关闭游戏；下次重新配对进大厅后自动校验 `run_id`，房主端一键点击 **「继续上次合作 (第X层 第Y关)」** 即可从上次中断处继续。
- **🔄 心跳保活与局内断线重连**：
  - 内置 3 秒 `PING/PONG` 心跳与 12 秒静默断线检测，防止手机锁屏/切后台导致卡死。
  - **短暂断网**：双方自动保存进度，访客端每 2.5 秒自动静默重连，重连后自动校准共享池并重发未完成的投掷/商店/投票屏障。
  - **闪退或杀后台重开**：房主保持对局监听并广播 `[对局中 第X层 - 点击重连]`，访客重开游戏进入「加入房间」即可一键重回当前对局。
- **🤝 深度双人合作机制**（基于 [Pildu/multidice](https://github.com/Pildu/multidice) 适配与加固）：
  - **4 倍合作目标 + 双向 Delta 同步**：双方点数/筹码实时双向同步，回合结算与商店离开采用双端屏障等待。
  - **真实骰子注入协同**：队友选定的骰子通过 `ROLL_COMMIT` 注入对方桌面生成真实 `obj_dice` 实例参与本地物理与算分，完整兼容戒指、附魔与特殊骰联动。
  - **路线与跳关共识**：地图分支选择与 `投掷 / 跳过` 通过投票 + 确定性随机种子同步裁决，双端进度零脱节。
  - **Steamworks 完全解耦**：移除 Windows `Steamworks` 扩展并用安全 GML 桩函数替换全部 13 处调用，完整保留 `v1.1.0.8` 原版 `coppermind` 戒指、`obj_faceweight_medal` 清理与触控逻辑。

---

<a id="screenshots"></a>
## 📸 实机画面预览

以下画面均在 MuMu 模拟器 Android 12（`2400×1080` 20:9 横屏）实机运行截取：

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/lobby.png" alt="双人合作大厅" /><br />
      <sub><b>1. 双人合作大厅</b>：一键创建房间 / UDP 自动发现 / 手动输入 IP 直连</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/charselect.png" alt="12 角色中文选择界面" /><br />
      <sub><b>2. 重设计的 6×2 十二角色界面</b>：实时角标 + 底部中文属性与能力预览</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/paired.png" alt="双方配对就绪" /><br />
      <sub><b>3. 双方配对与准备状态</b>：TCP 实时同步所选角色与准备状态</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/ingame.png" alt="局内双人合作对局" /><br />
      <sub><b>4. 局内合作对局（20:9 全屏）</b>：4 倍合作目标 + 原生触控体验</sub>
    </td>
  </tr>
</table>

---

<a id="quick-start"></a>
## 📖 快速上手（手机双端联机）

### 连接方式对比

| 模式 | 适用场景 | 所需端口 / 依赖 | 特点 |
| :--- | :--- | :--- | :--- |
| **同热点 / Wi-Fi 自动发现（推荐）** | 两台手机在同一热点或路由器下 | TCP `7777` + UDP `7778` | 零配置，支持子网定向广播，房主建房后队友 1~2 秒自动搜到 |
| **手动输入房主 IP 直连** | 手机热点禁用了 UDP 广播时 | TCP `7777` | 房主界面直接显示本机热点 `IP:端口`，队友照填即可直连 |
| **Python TCP 中继模式** | 跨网段、校园网隔离或公网联机 | 运行 `relay/server.py`（默认 `7777`） | 支持房间码配对与大厅列表，详见 [relay/server.py](relay/server.py) |

### 四步开局流程

1. **接入同一网络**：两台安卓设备连接同一个 Wi-Fi，或由一台手机开启个人热点让另一台接入。
2. **房主创建房间**：点击主界面下方 **「双人合作」→「创建房间」**，本机自动监听 TCP `7777`、发送子网定向广播，并在界面高亮展示 **本机真实热点/局域网 `IP:7777`**。
3. **队友加入房间**：
   - **自动发现**：点击 **「加入房间」**，等待 1~2 秒列表中出现房主 `IP:端口` 后直接点击加入。
   - **手动直连**：若热点隔离了 UDP 广播，点击下方 **「点击输入房主 IP:端口」** 填入房主屏幕显示的 `IP:端口`（支持自动兼容中文标点），再点 **「手动直连」**。
4. **选角开局**：双方分别点击 **「选择角色」** 并勾选 **「准备就绪」**，房主端自动统一下发随机种子进入双人合作局（对局中双方成就解锁与图鉴收藏互相同步）。

> [!TIP]
> 手机输入的房主 IP 会自动持久化保存在应用可写目录 `coop_relay.txt` 中，下次打开无需重复输入。如需在 Windows 上启动可选中继服务端，直接双击 [relay/start_lan_relay.bat](relay/start_lan_relay.bat) 即可自动显示本机局域网 IP 并启动监听。

### 断线重连与续玩未完存档

- **中途想停下，改天继续玩**：双方直接通过暂停菜单返回主菜单即可，进度会自动保存到独立的合作存档文件（不会影响单人存档）。下次两人重新连接配对后，房主端会出现绿色按钮 **「继续上次合作 (第X层 第Y关)」**，点击即可接着玩。
- **打到一半有人锁屏/掉线**：
  - 房主界面顶部会提示 `队友已断线，等待重连（进度已保存，也可回主菜单）`，无需退出等待队友即可。
  - 访客若未关闭 App，网络恢复后 **2.5 秒内自动重连**；若 App 已闪退关闭，重新打开点 **「双人合作」→「加入房间」**，点击绿色高亮的 **`[对局中 第X层 - 点击重连]`** 即可无缝回到局内。

---

<a id="display-adaptation"></a>
## 📐 多设备屏幕自适应说明

本作**并未写死为单一 20:9 分辨率**，而是在 `coop_update_widescreen_view()` 中按设备实际窗口比例动态计算相机与 GUI 缩放：

| 设备类型 | 常见比例 | 适配策略 |
| :--- | :--- | :--- |
| **全面屏 / 带鱼屏手机** | `19.5:9`、`20:9`、`21:9` | 固定逻辑高度 `768`，按设备宽高比动态扩展水平视野并居中，左右扩展区无缝续接当前房间底色与动态背景纹理 `obj_bg.surf` |
| **标准宽屏设备** | `16:9`（720p / 1080p / 2K） | 原生 `1366×768` 等比满屏渲染，零额外裁切或扩边 |
| **平板 / 折叠屏内屏** | `16:10`、`4:3`、`3:2` | 固定逻辑宽度 `1366`，按设备比例动态扩展垂直视野并居中，上下扩展区自动填充当前房间背景色 |
| **异形屏 / 挖孔屏** | Android 9+ 刘海/挖孔机型 | 系统层开启 `SHORT_EDGES` 边到边全屏 + `resizeable="true"`，联机顶部状态栏按 `display_get_gui_height() / 768` 等比缩放 |

---

<a id="architecture"></a>
## 🏗️ 移植原理与架构

官方安卓版（`v1.1.5`）使用 GameMaker `[LLVM-Android]` **YYC 原生编译**，GML 字节码已编译进 `libyoyo.so` 中，无法直接注入 Mod。本项目采用 **PC VM 字节码跨端注入 + 同代官方 Android VM Runner** 方案：

```mermaid
flowchart LR
    A["Steam PC 正版 data.win<br/>(v1.1.0.8 完整 VM 字节码)"] --> B["UndertaleModCli<br/>执行 patch_android_lan.csx"]
    B --> C["剥离 Steamworks 扩展<br/>注入 31 个联机/全屏/汉化 GML"]
    C --> D["输出 game.droid"]
    D --> E["GameMaker LTS 2026.0.0.23<br/>Android VM Runner Gradle 工程"]
    F["正版外部资源<br/>mus.dat / snd.dat / eb.mp4 / 字体"] --> E
    E --> G["arm64-v8a & armeabi-v7a<br/>签名 Release APK"]
```

局域网免中继直连通信流程：

```mermaid
sequenceDiagram
    participant Host as 房主手机 (TCP 7777 / UDP 7778)
    participant Guest as 队友手机

    Host->>Guest: UDP 7778 每秒广播 DICE_LAN_BEACON
    Guest->>Host: TCP 7777 建立直连并发送 HELLO
    Host-->>Guest: 同步房间角色与准备状态
    Host->>Guest: 统一下发随机种子，双方进入合作对局
    Host<-->Guest: 双向同步 Delta 筹码 / ROLL_COMMIT 骰子 / 地图与跳关投票
```

更多底层排坑细节与交接记录请参阅 [HANDOFF.md](HANDOFF.md)。

---

<a id="build"></a>
## 🛠️ 新手保姆级一键打包教程（Windows）

无需手动敲复杂命令，仓库已内置**自动环境检测 + 自动导入资源 + 自动生成签名密钥**的一键打包脚本 [build_apk.bat](build_apk.bat) / [build_apk.ps1](build_apk.ps1)。

### 第一步：准备基础工具（首次仅需配置一次）

1. **安装 JDK 17**：下载并安装 [Microsoft OpenJDK 17](https://learn.microsoft.com/java/openjdk/download#openjdk-17)（默认路径安装即可，脚本会自动识别）。
2. **安装 Android SDK**：安装 Android Studio 或命令行版 Android SDK（确保安装 `Android 15 (API 35)` 与任意版本 `Build-Tools`，默认位于 `%LOCALAPPDATA%\Android\Sdk`）。
3. **准备字节码注入工具**：下载 [UndertaleModCli](https://github.com/UnderminersTeam/UndertaleModTool/releases)（`v0.9.2.0` 或更新版本），解压到仓库的 `tools\utmt-cli\` 目录，确保存在 `tools\utmt-cli\UndertaleModCli.exe`。
4. **准备 GameMaker Android VM 运行时**：使用 GameMaker LTS `2026.0.0.23` 导出 Android VM 运行时库（`arm64-v8a` / `armeabi-v7a` 的 `libyoyo.so`）放入 `tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\jniLibs\`。

### 第二步：双击一键打包（最简单）

1. 从 **GitHub Releases** 下载最新的源码/补丁包并解压（或 `git clone` 本仓库）。
2. 确保电脑已安装 Steam 正版《Dice A Million》（`v1.1.0.8`）：
   - **懒人方式 A（推荐）**：直接**双击 [build_apk.bat](build_apk.bat)**，脚本会自动扫描常见 Steam 盘符中的 `Dice A Million` 目录，自动复制 `data.win` 与 `mus.dat` / `snd.dat` / `resources` / `text`，自动生成本地签名密钥 `tools\android.keystore`，并完成注入、编译、签名与验签！
   - **懒人方式 B（自定义目录）**：直接把你的 `Dice A Million` 游戏文件夹**拖到 [build_apk.bat](build_apk.bat) 图标上松手**即可自动开始打包。
3. 等待约 1 分钟，看到 `Build succeeded` 后，成品安装包位于：
   ```text
   output\DiceAMillion-LAN-v1.1.0.8.apk
   ```
4. 将 APK 发送到两台安卓手机安装（允许安装未知来源应用）即可开黑！

### 进阶命令行参数（可选）

```powershell
# 完整编译（自动检测 JDK / Android SDK / Steam 游戏目录 / 自动生成 keystore）
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1"

# 指定正版 Steam 游戏目录
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1" -GameDir "D:\SteamLibrary\steamapps\common\Dice A Million"

# 仅修改了 Java / Gradle 配置，跳过 GML 注入
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1" -SkipPatch

# 自定义本机 JDK / Android SDK 路径
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1" -JdkHome "C:\path\to\jdk-17" -AndroidSdk "C:\path\to\Android\Sdk"
```

<details>
<summary><b>方式二：手动分步编译命令（点击展开）</b></summary>

```powershell
# 1. 对干净的 data_orig.win 注入联机与全屏汉化补丁，生成 game.droid
#    注意：前面管道传入 "" 可避免 UndertaleModCli 在无交互终端下等待输入挂起
"" | & ".\tools\utmt-cli\UndertaleModCli.exe" load ".\extracted\data_orig.win" --scripts ".\mod\android_lan\patch_android_lan.csx" -o ".\extracted\game.droid" --overwrite -v

# 2. 将 game.droid 与正版游戏资源同步至 Gradle assets 目录
Copy-Item ".\extracted\game.droid" ".\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\assets\game.droid" -Force

# 3. 编译并签名 Release APK
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
Push-Location ".\tools\AndroidRunnerBuild"
.\gradlew.bat assembleRelease --no-daemon
Pop-Location
```

</details>

---

## 📂 仓库目录结构

```text
DiceAMillion-LAN/
├── mod/android_lan/                 # 安卓 LAN 联机 Mod 核心源码与 UTMT 注入脚本
│   ├── patch_android_lan.csx        # UndertaleModCli 自动化补丁脚本
│   └── gml/                         # P2P 直连、全比例屏幕适配、中文大厅与选人 UI (31 个 GML)
├── relay/                           # 可选 Python 3 异步 TCP 中继服务端
│   ├── server.py                    # 轻量级帧转发服务端 (默认监听 0.0.0.0:7777)
│   └── start_lan_relay.bat          # Windows 一键启动并显示本机局域网 IP
├── tools/AndroidRunnerBuild/        # 安卓 Gradle Runner 工程配置与刘海屏全屏补丁
├── docs/images/                     # 实机运行截图
├── build_apk.ps1                    # Windows 一键注入、构建、签名与验签脚本
├── HANDOFF.md                       # 完整技术交接与构建维护手册
├── README.md                        # 中文说明文档
└── README_EN.md                     # English Documentation
```

---

<a id="faq"></a>
## ❓ 常见问题（FAQ）

<details>
<summary><b>1. 队友点「加入房间」搜不到房主怎么办？</b></summary>

部分手机系统（尤其是部分国产 ROM 热点或校园网 Wi-Fi）会拦截 UDP 局域网广播。房主点击 **「创建房间」** 后界面会直接显示本机真实 `IP:端口`，请在队友端点击输入框直接照填，然后点击 **「手动直连」** 即可。

</details>

<details>
<summary><b>2. 为什么仓库里没有直接提供成品 APK 下载？</b></summary>

《Dice A Million》是商业付费独立游戏，成品 APK 会包含原版受版权保护的美术、音频、视频、字体与游戏主逻辑。为尊重原作者版权，本仓库仅开源联机补丁代码与构建脚本，请使用您自己购买的正版游戏文件自行构建。

</details>

<details>
<summary><b>3. 单人模式还能正常游玩吗？</b></summary>

可以。进入主界面后直接点原版开始按钮即可正常游玩单人模式；已修复未开启联机时 `global.coop` 未定义导致的报错，并完整保留了 `v1.1.0.8` 的原版游戏机制与触控操作。

</details>

<details>
<summary><b>4. 支持哪些安卓设备与屏幕比例？</b></summary>

支持 `arm64-v8a` 与 `armeabi-v7a` 架构的安卓设备。渲染层在运行时自动适配 `16:9`、`19.5:9`、`20:9`、`21:9` 全面屏手机及 `16:10` / `4:3` 平板与折叠屏，均保持核心区域 1:1 不拉伸。

</details>

---

## 🙏 致谢

- 原版游戏开发者：**countlessnights**（[Dice A Million on Steam](https://store.steampowered.com/app/3430340)）
- 上游 PC 联机 Mod 基础：**Pildu**（[Pildu/multidice](https://github.com/Pildu/multidice)）
- 字节码注入工具：**UnderminersTeam**（[UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool)）

---

<div align="center">
  <sub>如果这个移植项目帮到你和朋友成功开黑，欢迎点一个 ⭐ Star 支持一下！</sub>
</div>
