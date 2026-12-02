# Dice A Million 安卓局域网联机移植 — 项目交接文档（HANDOFF）

> **项目根目录：** `D:\game\DiceAMillion-LAN`  
> **GitHub 公开仓库：** `https://github.com/SeiShonagon520/dice-a-million-lan-android`（分支 `main`，已隔离版权资产与签名密钥；最新提交 `afe3030`）  
> **当前版本与最新状态：** `versionName=1.1.14`（`versionCode=1010014` / `coop_mod_version="0.34.0"` / `proto=1`）。在原有同热点免中继 P2P 联机、隔离联机存档续玩、心跳重连、独立 Boss 币与成就图鉴同步基础上，新增**云端公网中继 + 一键召唤智能合作机器人 + 单端口复用 Web 战术台**（支持异地房间码联机、互补选角、整手联动乘区构筑、顺从让经济、跟随投票、云端存档续玩与 6 位访问口令保护；私服地址通过已忽略的本地文件 `cloud_server.local.txt` 与服务端环境变量 `PUBLIC_RELAY_ADDR` 注入，绝不写入 Git）、`fnt_cjk` 缺失字形自动补齐与严格校验、以及游戏界面作者署名（诺子小姐）；最新已签名安装包位于 `output\DiceAMillion-LAN-v1.1.0.8.apk`。

---

## 0. 新对话接手快速指南（给下一任 AI）

1. **所有改码与打包都在本机 `D:\game\DiceAMillion-LAN` 下进行**（如果默认终端 CWD 在临时目录，请显式使用 `D:\game\DiceAMillion-LAN` 或先切换目录）。
2. **修改 GML 或 Java/Gradle 后，直接执行一键打包与验签脚本：**
   ```powershell
   powershell -ExecutionPolicy Bypass -File "D:\game\DiceAMillion-LAN\build_apk.ps1"
   ```
   - 仅修改了 Java/Gradle/资源、未改动 `mod\android_lan\` 时可加 `-SkipPatch`。
   - 新手或新机器可直接双击 `build_apk.bat`（或拖入 Steam 游戏目录），脚本会自动检测 JDK 17 / Android SDK / Steam 游戏文件、自动恢复或首次生成 `tools\android.keystore`，执行 `UndertaleModCli` 注入、`game.droid` 同步、`gradlew.bat assembleRelease --no-daemon` 签名、`apksigner.bat verify` 验签，并输出至 `output\DiceAMillion-LAN-v1.1.0.8.apk`。
3. **Git 同步说明：**
   - `.gitignore` 已自动忽略本地编译产物与私有密钥（`apk/`、`extracted/`、`output/`、`keystore/`、`tools/android.keystore` 等），推送前用 `git -C D:\game\DiceAMillion-LAN status` 确认工作区干净即可。

---

## 1. 背景与核心技术结论

1. **为什么没有直接改官方安卓安装包 `apk\yizhibaiwan.apk`：**
   * `yizhibaiwan.apk`（版本 `1.1.5`）是 GameMaker `[LLVM-Android]` **YYC 原生编译**，其 `assets\game.droid` 缺失 `CODE`/`VARI`/`FUNC` 字节码块，逻辑全部编入 `32.14 MB` 的 `lib\arm64-v8a\libyoyo.so`，`UndertaleModTool` 无法注入 GML。
2. **最终采用的方案（PC 版 VM 字节码跨端 + 官方同代 VM 安卓 Runner 壳）：**
   * **PC 源目录：** `D:\Game\Dice A Million\Dice A Million`（版本 `1.1.0.8`，`data.win` 为完整 VM 字节码，自身已含 `check_if_mobile()` 触控分支与 22 个 GLSL ES 着色器源码；外部资源 `mus.dat`、`snd.dat`、`resources\eb.mp4` 及字体与安卓版兼容）。
   * **Runner 壳来源：** 本机安装了 `GameMaker LTS 2026 (2026.0.0.16)`，通过 `Igor.exe` 拉取 `2026.0.0.23` 官方 `android` VM 运行时模块，构建出独立 Gradle 安卓工程 `tools\AndroidRunnerBuild`（含 `arm64-v8a` 与 `armeabi-v7a` 双架构 VM 版 `libyoyo.so`）。
   * **联机 Mod 基础：** 基于开源项目 `Pildu/multidice`（本地保留于 `mod\multidice`，已加 `.gitignore`），深度改写为 `mod\android_lan\`。

---

## 2. 目录与关键文件清单

| 路径 | 用途说明 |
| :--- | :--- |
| `D:\game\DiceAMillion-LAN\build_apk.ps1` | **一键打包脚本**：UTMT 注入 -> 同步 `game.droid` -> Gradle Release 签名 -> `apksigner` 验签 -> 输出 APK |
| `D:\game\DiceAMillion-LAN\output\DiceAMillion-LAN-v1.1.0.8.apk` | 最新已签名安卓 APK（`202.7 MB`，对应 `v1.1.14` / PC `1.1.0.8` 底座，包名 `com.countlessnights.diceamillionlan`） |
| `D:\game\DiceAMillion-LAN\tools\android.keystore` | 主签名密钥文件（PKCS12，`alias: default_alias`，仅存于本机） |
| `D:\game\DiceAMillion-LAN\keystore\android.keystore` | 本地冗余备份密钥（同目录附 `keystore.properties` 与 `SIGNING_INFO.txt`，仅存于本机） |
| `D:\game\DiceAMillion-LAN\apk\yizhibaiwan.apk` | 原版 YYC 安卓 APK（仅用于提取图标与开屏图） |
| `D:\game\DiceAMillion-LAN\extracted\data_orig.win` | PC `1.1.0.8` 原版 `data.win` 干净备份（每次打补丁的输入） |
| `D:\game\DiceAMillion-LAN\extracted\game.droid` | 打完补丁后的最新安卓 VM 字节码输出 |
| `D:\game\DiceAMillion-LAN\extracted\pc_decompiled\` | 反编译参考脚本（含 `_steam_refs.txt`、`obj_main_menu_*`、`obj_mouse_Step_0` 等） |
| `D:\game\DiceAMillion-LAN\mod\android_lan\patch_android_lan.csx` | 安卓 LAN 移植专用 UTMT 补丁脚本 |
| `D:\game\DiceAMillion-LAN\mod\android_lan\gml\` | 联机、宽屏、汉化与触屏适配 GML 脚本与对象（31 个文件） |
| `D:\game\DiceAMillion-LAN\relay\server.py` | 局域网 TCP 中继服务端（可选兜底方案，监听 `0.0.0.0:7777`） |
| `D:\game\DiceAMillion-LAN\relay\start_lan_relay.bat` | Windows 一键启动中继脚本 |
| `D:\game\DiceAMillion-LAN\tools\utmt-cli\UndertaleModCli.exe` | UndertaleModCli `v0.9.2.0`（调用时需管道传入 `"" |` 空标准输入） |
| `D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild\` | 独立 Gradle Runner 构建工程（已配置阿里云 Maven 镜像及 `keystore.properties` 自动读取） |
| `D:\game\DiceAMillion-LAN\docs\images\` | GitHub README 使用的 5 张 MuMu `2400×1080` 实机验收截图 |
| `D:\game\DiceAMillion-LAN\README.md` / `README_EN.md` | 中英文图文开源文档 |

---

## 3. 本机工具链环境

* **JDK 17：** `C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot`
* **Android SDK：** `C:\Users\L\AppData\Local\Android\Sdk`（`build-tools\35.0.0`、`platforms\android-35`、`platform-tools\adb.exe`）
* **Android NDK：** `C:\Users\L\AppData\Local\Android\Sdk\ndk\30.0.15729638`
* **GameMaker 2026.0.0.23 Runtime：** `C:\ProgramData\GameMakerStudio2-LTS2026\Cache\runtimes\runtime-2026.0.0.23`
* **Python：** `C:\Users\L\anaconda3\python.exe`

---

## 4. 已完成的移植改动详情（`mod\android_lan\` + `AndroidRunnerBuild`）

1. **Steamworks 去依赖桩函数：**
   * `patch_android_lan.csx` 清空 `Data.Extensions`（移除 `Steamworks v2.1.5`）及 13 个扩展函数表项，并替换为 `gml_GlobalScript_scr_steam_stubs.gml` 中的 `mob_steam_*` 安全空桩函数。
2. **UTMT 0.9.2.0 编译器兼容与核心 Bug 修复：**
   * `gml_GlobalScript_scr_coop_net.gml` 中 struct 字面量字段 `mod:` 改为 `"mod":`。
   * 修复单人模式未点开联机时 `global.coop` 未定义崩溃、Android `working_directory` 只读改为 `game_save_id`、直连失败 Socket 泄漏、以及 `1.1.0.8` 与上游脚本差异的 4 处兼容问题（`coppermind` 戒指、`obj_faceweight_medal` 清理、`save_master`、移动端右键防护）。
3. **免中继手机直连（同热点/局域网 P2P）+ UDP 自动发现：**
   * `coop_host_start()` 在房主端直接 `network_create_server_raw(network_socket_tcp, 7777, 2)` 监听 TCP 7777，并每秒通过 UDP 7778 广播 `DICE_LAN_BEACON`；两台手机连接同一热点或 Wi-Fi 即可直连。
   * 访客点击「加入房间」通过 `coop_lan_browse_start()` 监听 UDP 7778 自动发现房主，支持一键加入或手动输入 IP 直连（配置保存在 `game_save_id + "coop_relay.txt"`）。
4. **多设备动态屏幕适应（无黑边、不拉伸变形）：**
   * 安卓端 `RunnerActivity.java` 开启 `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES`（兼容 Android 9+ 刘海与 Android 11+/14+ 边到边设置），`AndroidManifest.xml` 开启 `android:resizeable="true"`。
   * GML 端 `coop_update_widescreen_view()` 在 `obj_settings_Step_0` 按每台设备实时的 `window_get_width()` / `window_get_height()` 围绕 `1366×768` 核心区自适应扩展视野：
     * `> 16:9`（如 `19.5:9`、`20:9`、`21:9` 手机）：拉宽相机并用 `coop_draw_widescreen_display()` + `obj_ws_bg` 将当前房间底色与 `obj_bg.surf` 动态背景纹理自然补齐左右两翼。
     * `= 16:9`：原生 `1366×768` 1:1 满屏。
     * `< 16:9`（如 `16:10` / `4:3` 平板、折叠屏内屏）：拉高相机并由 `obj_ws_bg` 填满上下扩展区底色。
   * GUI 层 `obj_netctrl_Draw_64` 根据 `display_get_gui_width()` / `display_get_gui_height()` 动态缩放顶部联机状态横幅与字号。
5. **联机全量汉化与 6×2 选人弹窗重构：**
   * 联机按钮、大厅、6×2 十二角色网格弹窗（含顶部「你 / 队友」已选状态、汉字角色名、属性栏与中文角色介绍预览）、顶部状态横幅、地图路线/投票等待提示全部汉化，统一使用经字库校验 100% 覆盖的 `fnt_cjk` 字体渲染。
6. **安卓 Runner 工程关键配置（`AndroidRunnerBuild`）：**
   * `assets\options.ini` 设为 `UseShaders=True`、`OrientLandscape=-1`、`OrientLandscapeFlipped=-1`。
   * `build.gradle` 配置 `useLegacyPackaging true` 及 `androidResources { noCompress += ['mp4', 'png'] }`，且优先读取 `keystore\keystore.properties`，自动回退 `tools\android.keystore` 与 `keystore\android.keystore`。

---

## 5. 本地签名密钥与手动打包参考

### 本地签名密钥（仅存于本机，不入 Git）
* **主密钥：** `D:\game\DiceAMillion-LAN\tools\android.keystore`
* **本地备份：** `D:\game\DiceAMillion-LAN\keystore\android.keystore`
* **密钥信息与配置文件：** `D:\game\DiceAMillion-LAN\keystore\keystore.properties`、`D:\game\DiceAMillion-LAN\keystore\SIGNING_INFO.txt`
* **签名指纹（SHA-256）：** `10:B9:30:14:26:2D:EE:B2:DB:1D:02:A5:A0:03:9C:E6:F9:33:0C:6E:9A:99:DE:60:09:F2:68:38:87:FB:3C:96`

### 手动分步命令（仅作备用，日常优先用 `.\build_apk.ps1`）
```powershell
# 1. 重新生成 game.droid
"" | & "D:\game\DiceAMillion-LAN\tools\utmt-cli\UndertaleModCli.exe" load "D:\game\DiceAMillion-LAN\extracted\data_orig.win" --scripts "D:\game\DiceAMillion-LAN\mod\android_lan\patch_android_lan.csx" -o "D:\game\DiceAMillion-LAN\extracted\game.droid" --overwrite -v

# 2. 同步 game.droid 到 Gradle assets 目录
Copy-Item "D:\game\DiceAMillion-LAN\extracted\game.droid" "D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\assets\game.droid" -Force

# 3. 编译打包并拷贝到 output
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
Push-Location "D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild"
.\gradlew.bat assembleRelease --no-daemon
Pop-Location
Copy-Item "D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\build\outputs\apk\release\com.countlessnights.diceamillionlan-release.apk" "D:\game\DiceAMillion-LAN\output\DiceAMillion-LAN-v1.1.0.8.apk" -Force
```

---

## 6. 已验证状态与后续可推进任务

### 已验证
- `build_apk.ps1` 一键全流程跑通并经 `apksigner verify --print-certs` 验签通过（`202.45 MB`，`versionCode=1010012` / `versionName=1.1.12`），`patch_android_lan.csx` 内置 `fnt_cjk` 字库覆盖自动校验（`100% OK`）。
- 已修复真机点击「加入房间」瞬时闪退：补齐 `AndroidManifest.xml` 中 `CHANGE_WIFI_MULTICAST_STATE` 与 `ACCESS_WIFI_STATE` 权限，并加固 `RunnerJNILib.AcquireMulticastLock/ReleaseMulticastLock` 的异常捕获与空指针保护。
- 已上线安卓真实热点/局域网 `IP:端口` 自动检测展示（`RunnerActivity.refreshLanIpsAsync()` -> `lan_ips.txt`）+ 子网定向 UDP 广播 + 支持 `IP:端口` 与中文标点容错输入。
- 已完成双人联机可靠性、存档续玩、货币与分支规则、以及成就/图鉴同步升级：
  - **独立联机存档与安全检查点自动保存**：每回合静默节点自动保存 `coop_run_<profile>.sav`（防覆盖单人存档，避开投掷/过渡窗口，NUL 结尾解压防脏字节），重新配对核对 `run_id` 后在大厅一键「继续上次合作」；对局结束自动清理。
  - **心跳保活、断线重连防竞态与 UI 提示门控**：3 秒 `PING/PONG` + 12 秒超时检测、8 秒 TCP 连接超时；修复访客重启重连 `REJOIN_LOADED` 提前发送冲掉屏障、大厅访客断线房主 UI 滞留、地图投票重复点击绕过与离场残留横幅等全部提示边界问题。
  - **Boss 专用货币（方块 / `cubes`）独立化**：`obj_cubesconverter` 换算时 `coop_rebase()` 防互抽剩余点数，`cubes` 改为双方各自领取、各自独立消费，互不干扰。
  - **额外分支道路触发双人共享**：挂载 `reward` 特殊卡片（`MAP_BRANCH_CARD`）与地图投掷分支达成（`MAP_BRANCH_WIN`），任一方触发额外分支条件，队友均同步解锁并弹出选择。
  - **联机成就与收藏图鉴互相同步**：挂载 `unlock()` 与骰子/戒指/卡牌/附魔/诅咒发现逻辑（含队友投出骰子），通过 `COOP_UNLOCK` / `COOP_COLLECT` 实时双向同步并在主线程弹窗落盘，通关同步触发 `ach_check_win()`。
- 公开 GitHub 仓库已推送更新（`https://github.com/SeiShonagon520/dice-a-million-lan-android`），Topics 与中英文 README 已就位。

### 下一阶段可继续优化 / 测试的事项
1. **更多设备尺寸与刘海安全区实机验证：**
   * 在真机或不同比例模拟器（`16:9`、`16:10` / `4:3` 平板、折叠屏、真机挖孔屏）实测表现。
   * 如需增强 `< 16:9` 平板观感，可为 `obj_ws_bg` 上下延伸区补齐 `obj_bg.surf` 图案平铺；如有侧边深刘海遮挡边缘按钮的场景，可读取 Android `DisplayCutout` 安全边距做边缘 UI 微调。
2. **双真机长局域网/同热点整局压测：**
   * 使用两台真实手机连同一手机热点，完整走完多回合战斗、商店购买、路线选择/投票、遗物同步与断线重连体验，检查并打磨联机细节与报错提示。
3. **可选：PC `1.1.0.8` 跨端联机适配与 GitHub 同步：**
   * 若需要手机 ↔ PC 同玩，可为 PC 版 `data.win` 构建对齐协议的同版本 LAN Mod。
   * 后续每次有稳定功能更新时，使用 `.\build_apk.ps1` 出包实测后，同步更新 `README.md`、`README_EN.md` 与 `HANDOFF.md` 并推送到 GitHub `main` 分支。

---

## 7. 联机与单人数值平衡摸底备忘（供后续新想法直接引用）

本轮已对照 `extracted\data_orig.win` 反编译源码与 `mod\android_lan\gml\` 核实核心数值机制，后续若要做难度、角色、联机倍率或新玩法改动，可直接参考以下定位：

1. **联机 4 倍目标逻辑（`mod\android_lan\gml\gml_GlobalScript_scr_coop_net.gml`）：**
   * `coop_apply_coop_targets()`（L1148–L1174）将 `obj_runctrl.target` 与 `target_n` 全部乘 `4`（v0.3 为 `2`，v0.33 改为 `4`）。
   * 成因：`coop_inject_peer_dice()`（L1592+）会把队友提交的骰子以真实 `obj_dice` 注入本机桌面，双端各自结算 `2x` 骰子，再经 `coop_broadcast_spend_if_changed()`（L1310–L1357）与 `coop_apply_spend()`（L1477–L1507）做双边 DELTA 累加，基础投掷产出天然放大约 `2×2 = 4` 倍。
   * 结构痛点（若后续想做平衡补丁可从此入手）：
     - 前两关（单人 `15 -> 50`，4 倍后 `60 -> 200`）受原版开局 `rolls -= 2` / `rolls--` 压制，弱势前期角色容易卡死；
     - `coop_apply_rolls_average()`（L1272–L1290）对双方 `rolls` 做 `floor((mine + peer) / 2)`，低 `rolls` 角色会拖累队友；
     - `obj_cubesconverter` 的 Boss 币换算阈值挂钩 `obj_deckctrl.obj`（`[0, obj/2, obj*2, obj*5, obj*50, ...]`），连带变成 4 倍门槛；
     - 共享 `global.score` 同时承担过关额度与商店消费，双方非对称构筑时容易互相挤占经济。
2. **单人原版平衡现状（`extracted\pc_decompiled\` 与 `extracted\data_orig.win`）：**
   * **目标陡增：** `obj_runctrl_Create_0.gml` 基础曲线从 `15 -> 500 -> 12,000 -> 500,000 -> 5,000,000`，强制淘汰纯加法构筑，后期高度依赖乘法叠加（甚至自带 `NaN`/`NaNeinf` 溢出保护）。
   * **角色面板与经济倍率差距大：** 商店全部售价均除以 `char.stats.charm`（`pink` 为 `2` 即全店半价，`red` 为 `1.25`，`static` 为 `0.5` 即全店双倍价）；行动面板跨度极大（如 `green` 为 `handsize=7, diceperturn=10, d6×30`，`yellow` 为 `rolls=1`，`cyan` 为 `handsize=1, rolls=8, diceperturn=12`，`binary` 抓骰仅 `6` 且奇偶同选会自毁弃牌）。
   * **高难度（Difficulty 1–6）逐级叠加惩罚：** `dif>=1` 减 `rolls` 且买投掷基础价翻倍；`dif>=2` 塞入 2 颗 `gray` 污染骰；`dif>=3` 新骰有 5% 诅咒概率；`dif>=4` 按 `_obj + _obj * level * (flor/30)` 膨胀目标（第 3 层 Boss 约 3.2 倍）；`dif>=5` `handsize--`（`cyan` 改为 `diceperturn -= 4`）；`dif>=6` 每次离开普通商店剩余点数直接减半。
