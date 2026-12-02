# Dice A Million 安卓局域网联机移植 — 项目交接文档

> **项目根目录：** `D:\game\DiceAMillion-LAN`  
> **当前状态：** 已完成安卓真机/MuMu 模拟器（`2400×1080`）全流程实测、同热点免中继双人 P2P 联机、20:9 无黑边无拉伸全屏、全量汉化及 6×2 选人界面重构；最新已签名安装包位于 `output\DiceAMillion-LAN-v1.1.0.8.apk`，开源代码与文档已发布至公开 GitHub 仓库。

---

## 1. 背景与核心技术结论

1. **为什么没有直接改官方安卓安装包 `apk\yizhibaiwan.apk`：**
   * `yizhibaiwan.apk`（版本 `1.1.5`）是 GameMaker `[LLVM-Android]` **YYC 原生编译**，其 `assets\game.droid` 缺失 `CODE`/`VARI`/`FUNC` 字节码块，逻辑全部编入 `32.14 MB` 的 `lib\arm64-v8a\libyoyo.so`，`UndertaleModTool` 无法注入 GML。
2. **最终采用的方案（PC 版 VM 字节码跨端 + 官方同代 VM 安卓 Runner 壳）：**
   * **PC 源目录：** `D:\Game\Dice A Million\Dice A Million`（版本 `1.1.0.8`，`data.win` 为完整 VM 字节码，且自身已包含 `check_if_mobile()` 触控分支与 22 个内置 GLSL ES 着色器源码；外部资源 `mus.dat`、`snd.dat`、`resources\eb.mp4` 及两款 NotoSans 字体与安卓版完全一致）。
   * **Runner 壳来源：** 在本机安装了 `GameMaker LTS 2026 (2026.0.0.16)`，通过用户免费账号授权使用 `Igor.exe` 拉取了 `2026.0.0.23` 官方 `android` VM 运行时模块，并用模板构建出独立的 Gradle 安卓工程 `tools\AndroidRunnerBuild`（含 `arm64-v8a` 与 `armeabi-v7a` 双架构 VM 版 `libyoyo.so`）。
   * **联机 Mod 基础：** 基于开源项目 `Pildu/multidice`（已克隆至 `mod\multidice`），改写并适配至 `mod\android_lan\`。

---

## 2. 目录与关键文件清单

| 路径 | 用途说明 |
| :--- | :--- |
| `D:\game\DiceAMillion-LAN\output\DiceAMillion-LAN-v1.1.0.8.apk` | 最新构建并签名的安卓 APK（约 202.4 MB，包名 `com.countlessnights.diceamillionlan`） |
| `D:\game\DiceAMillion-LAN\apk\yizhibaiwan.apk` | 用户提供的原版 YYC 安卓 APK（仅用于提取应用图标 `icon.png` / `adaptive_*` 与开屏图 `splash.png` / `portrait_splash.png`） |
| `D:\Game\Dice A Million\Dice A Million\` | PC 原版游戏目录（`data.win`、`mus.dat`、`snd.dat`、`resources\`、`text\`） |
| `D:\game\DiceAMillion-LAN\extracted\data_orig.win` | PC 原版 `data.win` 的干净备份（每次重新打补丁都应以此为输入） |
| `D:\game\DiceAMillion-LAN\extracted\game.droid` | 打完补丁后的最新安卓 VM 字节码输出 |
| `D:\game\DiceAMillion-LAN\extracted\pc_decompiled\` | 反编译参考脚本（含 `_steam_refs.txt`、`obj_main_menu_*`、`obj_mouse_Step_0` 等） |
| `D:\game\DiceAMillion-LAN\mod\multidice\` | 上游 `Pildu/multidice` 原始仓库 |
| `D:\game\DiceAMillion-LAN\mod\android_lan\patch_android_lan.csx` | 安卓 LAN 移植专用 UTMT 补丁脚本 |
| `D:\game\DiceAMillion-LAN\mod\android_lan\gml\` | 适配安卓触屏与动态 IP 的联机 GML 脚本与对象（28 个文件） |
| `D:\game\DiceAMillion-LAN\relay\server.py` | 局域网 TCP 中继服务端（默认监听 `0.0.0.0:7777`，日志写到同目录 `sessions.log`） |
| `D:\game\DiceAMillion-LAN\relay\start_lan_relay.bat` | Windows 一键启动中继脚本（自动打印本机局域网 IP） |
| `D:\game\DiceAMillion-LAN\tools\utmt-cli\UndertaleModCli.exe` | UndertaleModCli `v0.9.2.0`（运行前需管道传入空标准输入以避免阻塞） |
| `D:\game\DiceAMillion-LAN\tools\AndroidRunnerBuild\` | 独立 Gradle Runner 构建工程（已配置阿里云 Maven 镜像以绕过构建下载握手问题） |
| `D:\game\DiceAMillion-LAN\tools\android.keystore` | 主签名密钥文件（已被 `.gitignore` 忽略，仅存于本机） |
| `D:\game\DiceAMillion-LAN\keystore\android.keystore` | 本地冗余备份签名密钥（配合 `keystore.properties` 与 `SIGNING_INFO.txt` 一起仅存于本机） |
| `D:\game\DiceAMillion-LAN\build_apk.ps1` | 一键重新注入 GML + Gradle 编译签名 + `apksigner` 验签脚本 |
| `D:\game\DiceAMillion-LAN\tools\GameMaker\` | 本机安装的 GameMaker LTS 2026 (`2026.0.0.16`) |

---

## 3. 本机工具链环境

* **JDK 17：** `C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot`
* **Android SDK：** `C:\Users\L\AppData\Local\Android\Sdk`（`build-tools\35.0.0`、`platforms\android-35`、`platform-tools\adb.exe`）
* **Android NDK：** `C:\Users\L\AppData\Local\Android\Sdk\ndk\30.0.15729638`
* **GameMaker 2026.0.0.23 Runtime：** `C:\ProgramData\GameMakerStudio2-LTS2026\Cache\runtimes\runtime-2026.0.0.23`
* **Python：** `C:\Users\L\anaconda3\python.exe`

---

## 4. 已完成的移植改动详情（`mod\android_lan\`）

1. **Steamworks 去依赖桩函数：**
   * `patch_android_lan.csx` 会清空 `Data.Extensions`（移除 `Steamworks v2.1.5`）及对应的 13 个扩展函数表项。
   * 在 10 个引用过 `steam_*` 的脚本/对象事件中，将全部 13 个调用替换为 `gml_GlobalScript_scr_steam_stubs.gml` 中的 `mob_steam_*` 安全空桩函数。
2. **UTMT 0.9.2.0 编译器兼容修复：**
   * `gml_GlobalScript_scr_coop_net.gml` 中 struct 字面量字段 `mod:` 改为 `"mod":`（否则新版本 UTMT 会报关键字错误）。
3. **免中继手机直连（同热点/局域网 P2P）+ UDP 自动发现：**
   * `coop_host_start()` 在房主端直接通过 `network_create_server_raw(network_socket_tcp, 7777, 2)` 监听 TCP 7777 端口，同时每 1 秒通过 UDP 7778 广播 `DICE_LAN_BEACON`；两台手机连同一热点或 Wi-Fi 即可直接联机，**不再需要电脑跑中继脚本**。
   * 访客点击「加入房间」后通过 `coop_lan_browse_start()` 监听 UDP 7778 自动发现房主 IP 并一键加入；同时保留「房主 IP」手动修改（持久化至可写目录 `game_save_id + "coop_relay.txt"`）与「手动直连」兜底按钮。
4. **全屏无黑边无拉伸 + 联机 Mod 全量汉化：**
   * 安卓端 [RunnerActivity.java](file:///D:/game/DiceAMillion-LAN/tools/AndroidRunnerBuild/com.countlessnights.diceamillionlan/src/main/java/com/countlessnights/diceamillionlan/RunnerActivity.java) 启用 `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES` 消除刘海/挖孔黑边；GML 端 `coop_update_widescreen_view()` 在 `obj_settings_Step_0` 中按屏幕实际宽高比扩展相机视野并同步 `application_surface` 与 `display_set_gui_size`，实现满屏无黑边且 1:1 无变形。
   * 联机按钮、大厅界面、选人界面、顶部状态横幅、投掷/商店等待提示、地图投票标签全部汉化，并使用经字库校验 100% 覆盖的 `fnt_cjk` 字体渲染。
   * 已修复单人模式未打开 CO-OP 时 `global.coop` 未定义崩溃、连接失败 Socket 泄漏锁死、以及 `1.1.0.8` 版本 4 处脚本差异回退（`coppermind` 戒指、`obj_faceweight_medal` 清理、`save_master`、移动端右键防护等）。
5. **安卓 Runner 工程关键配置（`AndroidRunnerBuild`）：**
   * `assets\options.ini` 已设为 `UseShaders=True`、`OrientLandscape=-1`、`OrientLandscapeFlipped=-1`。
   * `build.gradle` 已配置 `useLegacyPackaging true` 及 `androidResources { noCompress += ['mp4', 'png'] }`，确保 `eb.mp4` 与 `splash.png` 不被压缩（`compress_type=0`）。

---

## 5. 修改后如何重新编译 APK（一键流程与签名说明）

### 一键打包（推荐，后续接手 AI 直接执行）

```powershell
# 完整流程：UTMT 注入 -> 同步 game.droid -> Gradle assembleRelease 签名 -> apksigner 验签 -> 输出到 output\
powershell -ExecutionPolicy Bypass -File "D:\game\DiceAMillion-LAN\build_apk.ps1"

# 若仅修改了 Java/Gradle 未改 GML，可跳过 UTMT 注入：
powershell -ExecutionPolicy Bypass -File "D:\game\DiceAMillion-LAN\build_apk.ps1" -SkipPatch
```

### 本地签名密钥保存位置（不入 Git）

* **主密钥路径：** `D:\game\DiceAMillion-LAN\tools\android.keystore`
* **本地备份路径：** `D:\game\DiceAMillion-LAN\keystore\android.keystore`（同目录下附带 `keystore.properties` 与 `SIGNING_INFO.txt`，均已加入 `.gitignore`）
* **自动兜底：** `build.gradle` 会优先读取 `keystore\keystore.properties`，若缺失则依次回退至 `tools\android.keystore` 与 `keystore\android.keystore`；`build_apk.ps1` 若检测到 `tools\android.keystore` 丢失也会自动从 `keystore\android.keystore` 恢复。

### 手动分步命令参考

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

> **提示：** `UndertaleModCli.exe` 运行时必须在前面管道传入 `"" |`（空标准输入），否则在部分无交互终端下可能等待控制台输入而挂起。

---

## 6. 已验证项与仓库说明

### 已验证
- `patch_android_lan.csx` 编译注入通过（零报错，`QueueFindReplace` 全部命中）。
- Gradle `assembleRelease` 与 `apksigner verify --print-certs` v1/v2 签名验证通过；`eb.mp4` 为非压缩存储。
- MuMu 模拟器（`2400×1080` 横屏）实测：启动播放、主菜单 `双人联机` 入口、6×2 角色选择弹窗、同机/局域网 UDP 自动发现与 TCP 7777 联机配对、入局实景、20:9 无黑边无拉伸全屏、中文 `fnt_cjk` 渲染均通过验证。
- 开源仓库已发布至 `https://github.com/SeiShonagon520/dice-a-million-lan-android`（已通过 `.gitignore` 严格隔离原版版权二进制、APK 与签名密钥）。
