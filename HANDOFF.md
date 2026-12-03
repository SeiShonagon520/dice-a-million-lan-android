# Dice A Million 安卓局域网联机移植 — 项目交接文档（HANDOFF）

> **项目根目录：** `D:\Game\DiceAMillion-LAN`  
> **GitHub 公开仓库：** `https://github.com/SeiShonagon520/dice-a-million-lan-android`（分支 `main`，已隔离版权资产、签名密钥与私服地址；最新代码基线 `bd7c693`）  
> **当前版本与最新状态：**
> - **安卓客户端：** `versionName=1.1.14`（`versionCode=1010014` / `coop_mod_version="0.34.0"` / `proto=1`），最新已签名安装包位于 `output\DiceAMillion-LAN-v1.1.0.8.apk`（`202.7 MB`，构建于 `2026-12-03 01:27`）。
> - **云端服务（阿里云）：** SSH 别名 `aliyun`，systemd 服务 `dice-coop.service`（`/opt/dice-coop/`），已部署至最新提交 `bd7c693` 并处于 `active` 状态；单端口 `7777` 自动复用 TCP 联机中继、智能云端合作机器人与 Web 战术控制台（6 位 PIN 鉴权）。

---

## 0. 新对话接手快速指南（给下一任 AI）

### 0.1 隐私与安全红线（最高优先级）
- **绝对禁止**将私人云服务器的 IP、域名、Web PIN 码写入任何被 Git 跟踪的文件、提交信息、README 或交接文档中。
- 本地构建时，私人云服地址仅存于被 `.gitignore` 忽略的 `D:\Game\DiceAMillion-LAN\cloud_server.local.txt`（由 `patch_android_lan.csx` 打包时内存注入）；云端则通过 `/etc/systemd/system/dice-coop.service` 的环境变量 `PUBLIC_RELAY_ADDR` 注入，PIN 存于 `/opt/dice-coop/web_pin.txt`。
- 推送 Git 前务必检查 `git status` 和 `git diff`，确保零隐私泄露。

### 0.2 日常构建、测试与部署命令
1. **一键打包与验签安卓 APK（改 GML / Java / Gradle 后执行）：**
   ```powershell
   powershell -ExecutionPolicy Bypass -File "D:\Game\DiceAMillion-LAN\build_apk.ps1"
   ```
   - 仅修改 Java/Gradle/资源、未改动 `mod\android_lan\` 时可加 `-SkipPatch`。
   - 脚本会自动通过 `UndertaleModCli` 注入补丁（含 `fnt_cjk` 缺字检测与自动补齐）、同步 `game.droid`、执行 `gradlew.bat assembleRelease --no-daemon` 签名与 `apksigner verify` 验签，输出至 `output\DiceAMillion-LAN-v1.1.0.8.apk`。
   - 调用 `UndertaleModCli.exe` 时务必管道传入空标准输入 `"" |`。
2. **云端机器人与中继回归测试：**
   ```powershell
   python D:\Game\DiceAMillion-LAN\relay\test_cloud_bot.py
   ```
3. **部署云端服务到阿里云（仅改 `relay/` 时，免重打包 APK）：**
   ```powershell
   scp relay\bot_engine.py relay\server.py relay\web_console.py relay\web_ui.html aliyun:/opt/dice-coop/
   ssh aliyun "systemctl restart dice-coop.service && sleep 1 && systemctl is-active dice-coop.service"
   ```

---

## 1. 核心架构与最新状态

### 1.1 双模式严格隔离（AI 机器人模式 vs 真人联机模式）
系统通过双保险机制将「AI 队友」与「真人联机」完全隔离，互不污染：
- **协议与运行时标志：** `global.coop.peer_is_bot`（仅在云端机器人加入时置 `true`，真人局恒为 `false`）；合作存档元数据写入 `is_bot_run`，防止 AI 局存档与真人局存档互相误读。
- **目标倍率隔离：**
  - **真人联机（`peer_is_bot == false`）：** 沿用原 `4×` 关卡目标与双边 `SPEND` 共享经济；`ROLL_COMMIT` / `BARRIER_READY` 保持纯净协议字段。
  - **AI 机器人模式（`peer_is_bot == true`）：** 采用公平 `2×` 关卡目标；机器人商店完全独立成长（`0` 扣除房主 `SPEND`）；仅在 `peer_is_bot == true` 时附带 AI 专用的 `rings` / `boss_ide` / `flor_local_level` / `pips` 遥测字段。

### 1.2 云端智能合作机器人 & Web 战术台（`relay/`）
- **`relay/server.py`**：单端口 `7777` 自动探测协议（TCP 4 字节小端长度帧 = 游戏联机；HTTP 报文 = Web 控制台），内置连接/房间上限、`WRITE_TIMEOUT` 防慢连接、访客离开保持房主大厅存活、对局中 `409` 防误驱逐机器人。
- **`relay/extract_catalog.py` & `relay/game_catalog.json`**：精确括号深度解析原版 `data_orig.win` 的全部 12 角色完整起手牌库、145 颗骰子、7 种附魔与 `d100` 均面期望。
- **`relay/bot_engine.py`**：
  - 互补选角、三档强度预设（`稳健搭档` / `强力带飞` / `爽局大佬`）、无毒化 Carry 构筑池（杜绝自毁/垃圾骰与伪等级升级）。
  - **整手联动乘区求解器**：读取房主 `ROLL_COMMIT` 中的 `dice`、`rings`、`boss_ide`，结合原版 `set_rolls()` 公式精确枚举最优出骰组合（兼顾奇偶限制、乘区叠加与永久增益）。
  - 云端存档持久化于 `/opt/dice-coop/bot_saves/<run_id>.json`。
- **`relay/web_console.py` & `relay/web_ui.html`**：6 位 PIN 鉴权（`X-Bot-Token`）、零 `innerHTML` 防 DOM XSS、多房间切换、移动端适配、逐行存档对账与清理。

### 1.3 最近一轮关键 Bug 修复清单
1. **商店离开崩溃修复**：修复 `scr_coop_net.gml` 中误用未定义函数 `coop_num_to_wire` 导致的崩溃，统一改为 `coop_big_to_str`。
2. **宽屏偏移（右侧大片空白）彻底修复**：
   - 根因：原版 `scr_screen_shake`、`obj_screenshake_Create_0`、`obj_screenwave_Create_0` 在触发成就弹窗或投骰子震屏时，将相机重置回 `camera_set_view_pos(view_camera[0], 0, 0)`，破坏了宽屏居中偏移 `_ws_cam_x`。
   - 修复：在 `patch_android_lan.csx` 修正震屏基准点，并在 `coop_update_widescreen_view()` 增加每帧相机位置/尺寸自愈兜底。
3. **`F3 L21`（第 3 层第 6 关商店后）通关大门 `obj_shop.state_door` 卡死修复（`bd7c693`）**：
   - **根因**：进入 `state_door` 后房间内同时存在两个 `obj_rollbutton` 实例——开局创建的战斗按钮（`door == false`，ID 更小先跑 Step）与新建的大门按钮（`door == true`，ID 更大后跑 Step）。旧版 `gml_Object_obj_rollbutton_Step_0.gml` 先调用 `coop_barrier_passed("roll")` 再判断 `_coop_click_pending`，导致机器人回复 `ROLL_COMMIT` 后，下一帧战斗按钮抢先消费清空了屏障信号，大门按钮永远无法执行 `fire_roll()`。
   - **服务端免重装热修复（已部署上线）**：`bot_engine.py` 在收到 `F3 L6` 离开商店的 `BARRIER_READY(shop)` 时，回复后立刻**预发送**一条空 `ROLL_COMMIT {dice: []}`，让房主点击大门按钮的**同一帧内**直接同步触发 `fire_roll()`，不给战斗按钮下一帧抢跑的机会；同时不向过场广播 `ROLLS=5`，且快速连点不丢 `ROLL_COMMIT`。
   - **客户端根治修复（已提交 Git，待下次出包编入）**：`mod/android_lan/gml/gml_Object_obj_rollbutton_Step_0.gml` 已调换顺序，仅 `_coop_click_pending == true` 的实例才能消费 `coop_barrier_passed("roll")`。

---

## 2. 目录与关键文件清单

| 路径 | 用途说明 |
| :--- | :--- |
| `build_apk.ps1` / `build_apk.bat` | 一键打包脚本（UTMT 注入 -> 同步 `game.droid` -> Gradle Release 签名 -> `apksigner` 验签） |
| `output\DiceAMillion-LAN-v1.1.0.8.apk` | 最新已签名安卓 APK（`202.7 MB`，`v1.1.14`，包名 `com.countlessnights.diceamillionlan`） |
| `cloud_server.local.txt` | **（已忽略，仅本机）** 私有云服 `IP:Port`，打包时由 `patch_android_lan.csx` 读取注入 |
| `mod\android_lan\patch_android_lan.csx` | 安卓 LAN 移植专用 UTMT 补丁脚本（含 Steam 去依赖、宽屏震屏修正、`fnt_cjk` 补字校验） |
| `mod\android_lan\gml\` | 联机、宽屏、汉化、触屏与一键召唤机器人 GML 脚本与对象 |
| `relay\server.py` | 单端口 `7777` 多路复用 TCP 游戏协议 + HTTP Web 控制台入口 |
| `relay\bot_engine.py` | 智能云端合作机器人核心（完整起手、Carry 商店构筑、整手乘区求解、存档与过场处理） |
| `relay\web_console.py` / `relay\web_ui.html` | Web 战术控制台后端与前端页面 |
| `relay\extract_catalog.py` / `relay\game_catalog.json` | 原版数据提取脚本与静态游戏图鉴数据 |
| `relay\test_cloud_bot.py` | 云端中继、机器人与 Web 控制台自动化回归测试套件 |
| `extracted\data_orig.win` | **（已忽略，仅本机）** PC `1.1.0.8` 原版 `data.win` 干净备份（打补丁输入） |
| `extracted\game.droid` | **（已忽略，仅本机）** 打补丁输出的最新安卓 VM 字节码 |
| `tools\AndroidRunnerBuild\` | 独立 Gradle Runner 工程（含 `arm64-v8a` / `armeabi-v7a` 双架构 VM `libyoyo.so`） |
| `tools\utmt-cli\UndertaleModCli.exe` | UndertaleModCli `v0.9.2.0` |
| `tools\android.keystore` / `keystore\` | **（已忽略，仅本机）** APK 签名密钥与备份（SHA-256: `10:B9:30:14:26:2D:EE:B2:DB:1D:02:A5:A0:03:9C:E6:F9:33:0C:6E:9A:99:DE:60:09:F2:68:38:87:FB:3C:96`） |
| `README.md` / `README_EN.md` / `docs\images\` | 开源仓库中英文文档与实机截图 |

---

## 3. 本机工具链环境

* **JDK 17：** `C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot`
* **Android SDK：** `C:\Users\L\AppData\Local\Android\Sdk`（`build-tools\35.0.0`、`platforms\android-35`、`platform-tools\adb.exe`）
* **Android NDK：** `C:\Users\L\AppData\Local\Android\Sdk\ndk\30.0.15729638`
* **GameMaker 2026.0.0.23 Runtime：** `C:\ProgramData\GameMakerStudio2-LTS2026\Cache\runtimes\runtime-2026.0.0.23`
* **Python：** `C:\Users\L\anaconda3\python.exe`

---

## 4. 待验证与下一阶段任务

1. **待用户实机验证 `F3 L21` 通关大门修复：**
   - 阿里云已热更新至 `bd7c693`，存档 `946143560_9908` 仍在 `/opt/dice-coop/bot_saves/946143560_9908.json`。用户重进游戏读档、离开商店并点击大门按钮后，应一次直接触发通关 / 解锁过场动画。
2. **可选：无尽模式（Endless Mode）兼容检查：**
   - 当前 `bot_engine.py` 在收到 `GAME_OVER`（含 `winmode: true`）后会将 `self.in_run = False` 并清理云端存档。如果后续希望通关后在胜利界面点「无尽模式」继续和云端机器人玩，需调整为 `winmode: true` 时保留 `in_run = True`（直到收到 `PEER_EXIT_MENU` 才结束并清档）。
3. **下次打包 APK 自动合入客户端根治补丁：**
   - 当前 `output\DiceAMillion-LAN-v1.1.0.8.apk` 构建于 `bd7c693` 之前，AI 模式已靠服务端预放行完全解决；若后续有其他客户端改动需要执行 `.\build_apk.ps1` 出新包，本次已提交的 `gml_Object_obj_rollbutton_Step_0.gml` 修复会自动一并编入（届时真人双人联机的 `F3 L6` 大门也将彻底根治）。
4. **持续验证项：**
   - 真机多屏幕比例（刘海屏/折叠屏/平板）宽屏显示与震屏自愈验证；
   - 双真机同热点完整联机压测，以及后续若需扩展 PC `1.1.0.8` 跨端联机的协议对齐。
