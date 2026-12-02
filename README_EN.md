<div align="center">

# 🎲 Dice A Million — Android LAN Co-op

**Android 2-Player LAN Co-op Port for *Dice A Million***

Zero-Relay Hotspot P2P · Adaptive Borderless Fullscreen · Localized Co-op UI · GameMaker VM Injection

<p>
  <a href="README.md">简体中文</a> &nbsp;·&nbsp;
  <a href="README_EN.md"><b>English</b></a>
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
  <a href="#features">Features</a> &nbsp;•&nbsp;
  <a href="#screenshots">Screenshots</a> &nbsp;•&nbsp;
  <a href="#quick-start">Quick Start</a> &nbsp;•&nbsp;
  <a href="#display-adaptation">Display Scaling</a> &nbsp;•&nbsp;
  <a href="#architecture">Architecture</a> &nbsp;•&nbsp;
  <a href="#build">Build</a> &nbsp;•&nbsp;
  <a href="#faq">FAQ</a>
</p>

<br />

<img src="docs/images/menu.png" width="820" alt="Main menu running edge-to-edge on 20:9" />
<br />
<sub>▲ Verified on MuMu Android 12 (<code>2400×1080</code>, 20:9 landscape): edge-to-edge borderless rendering with zero stretching</sub>

</div>

---

> [!IMPORTANT]
> **Legal & Copyright Notice**: This repository contains **only** the open-source mod patch scripts, GML source additions, optional relay server, and Gradle configuration. **No** commercial game binaries, audio, video, fonts, or prebuilt APKs are distributed here. You must supply your own legitimate copy of *Dice A Million* (`v1.1.0.8` PC assets) and the official GameMaker Android Runtime to build an APK.

---

<a id="features"></a>
## ✨ Key Features

- **📱 Zero-Relay Phone-to-Phone P2P (Hotspot / LAN)**: The host phone opens an embedded TCP server (`7777`) and broadcasts a UDP discovery beacon (`7778`) every second. Two phones on the same Wi-Fi or mobile hotspot can pair directly **without any PC or cloud server** (manual IP direct connect & optional Python TCP relay are also supported).
- **🖥️ Adaptive Borderless Fullscreen with 1:1 Aspect Ratio**:
  - Forces `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES` on Android 9+ to fill notch and punch-hole regions cleanly.
  - Dynamically measures each device's actual window aspect ratio at runtime, keeping the core `1366×768` playfield 1:1 while extending side/vertical wings with the room's live background color and animated texture — **zero black bars, zero stretching**.
- **🎨 Redesigned 6×2 Character Picker & Localized Co-op UI**:
  - Clean **6×2 character card grid** showcasing all 12 hands with color-tinted borders, self/teammate badges, and a bottom stats & ability preview panel rendered with `fnt_cjk`.
  - Localized lobby, top status banner, roll/shop waiting barriers, and map vote indicators.
- **💾 Isolated Co-op Saves & Anytime Resume**:
  - Co-op progress is automatically saved to an isolated `coop_run_<profile>.sav` file without ever touching your solo `run_<profile>.sav`.
  - When both players reconnect in the lobby, matching `run_id` saves unlock a one-tap **Resume Co-op Run** button for the host.
- **🔄 Heartbeat & Mid-Run Reconnect**:
  - 3s `PING/PONG` heartbeat with 12s silent-drop detection prevents freezes when a phone locks or switches apps.
  - Mid-run disconnects auto-save on both devices; the host keeps listening and broadcasts an `[In-Run]` beacon while the guest auto-retries every 2.5s (or rejoins from the room list after an app restart), automatically reconciling shared currency and active barriers.
- **🤝 Deep Co-op Gameplay Sync** (adapted & hardened from [Pildu/multidice](https://github.com/Pildu/multidice)):
  - **x4 Shared Goals & Bilateral Delta Sync**: Pips/cubes sync in real time via signed deltas, with two-player barriers on round completion and shop exit.
  - **Real Peer Dice Injection**: Peer dice are spawned locally as real `obj_dice` instances (`coop_peer=true`) via `ROLL_COMMIT` so native physics, scoring, and ring synergies trigger accurately.
  - **Deterministic Map & Skip Consensus**: Branch picks and ROLL/SKIP votes resolve deterministically across both devices.
  - **Steamworks Decoupled & `v1.1.0.8` Parity**: Strips the Windows `Steamworks` extension via safe GML stubs for all 13 calls while preserving `v1.1.0.8` fixes (`coppermind` ring, `obj_faceweight_medal` cleanup, mobile touch guards).

---

<a id="screenshots"></a>
## 📸 Screenshots

Captured on MuMu Android 12 (`2400×1080`, 20:9 landscape):

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/lobby.png" alt="Co-op Lobby" /><br />
      <sub><b>1. Direct LAN Lobby</b>: Host, auto-discover via UDP, or connect by manual IP</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/charselect.png" alt="Character Select Grid" /><br />
      <sub><b>2. Redesigned 6×2 Character Picker</b>: Live badges + stats & ability preview</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/paired.png" alt="Paired Ready State" /><br />
      <sub><b>3. Paired Lobby State</b>: Real-time character & ready sync over TCP</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/ingame.png" alt="In-Game Co-op Run" /><br />
      <sub><b>4. In-Game 20:9 Co-op Match</b>: x4 shared targets & native touch controls</sub>
    </td>
  </tr>
</table>

---

<a id="quick-start"></a>
## 📖 Quick Start (Two Phones on One Hotspot)

### Connection Modes

| Mode | Best For | Ports / Requirements | Highlights |
| :--- | :--- | :--- | :--- |
| **Hotspot / Wi-Fi Auto-Discovery (Recommended)** | Two phones on the same Wi-Fi or hotspot | TCP `7777` + UDP `7778` | Zero setup; subnet-directed UDP beacons discover host in 1–2s |
| **Manual IP Direct Connect** | Hotspots that block UDP broadcast | TCP `7777` | Host UI displays its live hotspot/LAN `IP:Port` for easy manual entry |
| **Python TCP Relay** | Cross-subnet, isolated Wi-Fi, or internet play | Run `relay/server.py` (`7777`) | Room codes & lobby listing; see [relay/server.py](relay/server.py) |

### 4-Step Pairing

1. **Join the same network**: Connect both Android devices to the same Wi-Fi router or one phone's mobile hotspot.
2. **Host creates a room**: Tap **「双人合作 (Co-op)」→「创建房间 (Create Room)」** to listen on TCP `7777`, broadcast subnet-directed LAN beacons, and display the host's **live hotspot/LAN `IP:7777`** right on screen.
3. **Guest joins the room**:
   - **Auto-discover**: Tap **「加入房间 (Join Room)」** and select the host once it appears.
   - **Manual IP**: If UDP broadcast is blocked by your hotspot, tap the address field, enter the exact `IP:Port` displayed on the host screen, and tap **「手动直连 (Direct Connect)」**.
4. **Pick characters & start**: Both players select a hand and toggle **Ready**; the host broadcasts the synchronized seed and launches the run (achievements and collection unlocks sync mutually during co-op).

> [!TIP]
> Custom host IPs are persisted automatically to `coop_relay.txt` in app storage so you don't need to retype them. To run the optional PC relay on Windows, launch [relay/start_lan_relay.bat](relay/start_lan_relay.bat).

---

<a id="display-adaptation"></a>
## 📐 Adaptive Display Scaling

Rather than hardcoding `20:9`, `coop_update_widescreen_view()` recalculates the camera and GUI scale dynamically per device:

| Device Class | Aspect Ratios | Scaling Behavior |
| :--- | :--- | :--- |
| **Ultrawide Phones** | `19.5:9`, `20:9`, `21:9` | Locks logical height to `768`, expands camera width proportionally, and fills left/right wings seamlessly with the room's live color & animated `obj_bg.surf` texture |
| **Standard Widescreen** | `16:9` (720p / 1080p / 2K) | Native `1366×768` 1:1 full-bleed scaling with zero cropping |
| **Tablets & Foldables** | `16:10`, `4:3`, `3:2` | Locks logical width to `1366`, expands vertical view proportionally, and fills top/bottom margins with the current room background color |
| **Notch / Punch-Hole** | Android 9+ cutouts | Enables `SHORT_EDGES` cutout mode + `resizeable="true"`; top co-op status bar scales dynamically by `display_get_gui_height() / 768` |

---

<a id="architecture"></a>
## 🏗️ Architecture & Porting Notes

The official Android `v1.1.5` APK is compiled with GameMaker `[LLVM-Android]` **YYC**, stripping GML bytecode into `libyoyo.so`. This project instead injects co-op GML into the **PC `v1.1.0.8` VM `data.win`** (which already includes mobile touch branches and 22 GLSL ES shaders) and packages it inside an official **GameMaker LTS `2026.0.0.23` Android VM Runner**:

```mermaid
flowchart LR
    A["Steam PC data.win<br/>(v1.1.0.8 VM Bytecode)"] --> B["UndertaleModCli<br/>patch_android_lan.csx"]
    B --> C["Strip Steamworks + Inject<br/>31 Co-op / Widescreen / UI GMLs"]
    C --> D["game.droid"]
    D --> E["GameMaker LTS 2026.0.0.23<br/>Android VM Runner Gradle Project"]
    F["Legitimate Game Assets<br/>mus.dat / snd.dat / eb.mp4 / Fonts"] --> E
    E --> G["Signed Release APK<br/>(arm64-v8a & armeabi-v7a)"]
```

Zero-relay hotspot P2P flow:

```mermaid
sequenceDiagram
    participant Host as Host Phone (TCP 7777 / UDP 7778)
    participant Guest as Guest Phone

    Host->>Guest: Broadcast DICE_LAN_BEACON on UDP 7778 (1s interval)
    Guest->>Host: Connect over TCP 7777 & send HELLO
    Host-->>Guest: Sync selected characters & ready flags
    Host->>Guest: Broadcast shared RNG seed & start co-op match
    Host<-->Guest: Sync bilateral deltas, ROLL_COMMIT peer dice & map votes
```

See [HANDOFF.md](HANDOFF.md) for full technical handoff and troubleshooting notes.

---

<a id="build"></a>
## 🛠️ Building from Source (Windows)

### Prerequisites

- **Legitimate game files**: `data.win` (saved as `extracted/data_orig.win`), `mus.dat`, `snd.dat`, `resources/`, and `text/` from Steam PC *Dice A Million* `v1.1.0.8`
- **Bytecode patcher**: [UndertaleModCli](https://github.com/UnderminersTeam/UndertaleModTool) `v0.9.2.0+` at `tools/utmt-cli/UndertaleModCli.exe`
- **Android toolchain**: JDK 17, Android SDK (`build-tools 35.0.0`, `platforms/android-35`), GameMaker LTS `2026.0.0.23` Android VM Runtime, and your signing keystore at `tools/android.keystore`

### Option 1: Turnkey Build Script (Recommended)

Use [build_apk.ps1](build_apk.ps1) to run **UTMT patching → `game.droid` sync → Gradle release signing → `apksigner` verification → output to `output/`** in one command:

```powershell
# Full build (GML patch + Gradle release + signature verification)
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1"

# Skip GML patching if you only edited Java/Gradle files
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1" -SkipPatch

# Override local JDK / Android SDK paths
powershell -ExecutionPolicy Bypass -File ".\build_apk.ps1" -JdkHome "C:\path\to\jdk-17" -AndroidSdk "C:\path\to\Android\Sdk"
```

<details>
<summary><b>Option 2: Manual Step-by-Step Commands (click to expand)</b></summary>

```powershell
# 1. Patch a clean PC v1.1.0.8 data.win into game.droid
#    Piping "" avoids UndertaleModCli hanging for stdin in non-interactive shells
"" | & ".\tools\utmt-cli\UndertaleModCli.exe" load ".\extracted\data_orig.win" --scripts ".\mod\android_lan\patch_android_lan.csx" -o ".\extracted\game.droid" --overwrite -v

# 2. Copy game.droid (and your legitimate game assets) into AndroidRunnerBuild assets/
Copy-Item ".\extracted\game.droid" ".\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\assets\game.droid" -Force

# 3. Build & sign Release APK
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
Push-Location ".\tools\AndroidRunnerBuild"
.\gradlew.bat assembleRelease --no-daemon
Pop-Location
```

</details>

---

## 📂 Repository Layout

```text
DiceAMillion-LAN/
├── mod/android_lan/                 # Android LAN co-op GML source & UTMT patcher
│   ├── patch_android_lan.csx        # Automated UndertaleModCli injection script
│   └── gml/                         # P2P host/discovery, adaptive widescreen, UI modals (31 GML files)
├── relay/                           # Optional Python 3 async TCP relay server
│   ├── server.py                    # Lightweight frame relay (default 0.0.0.0:7777)
│   └── start_lan_relay.bat          # Windows launcher displaying local LAN IP
├── tools/AndroidRunnerBuild/        # Gradle & RunnerActivity config (cutout + packaging rules)
├── docs/images/                     # Verified 20:9 emulator screenshots
├── build_apk.ps1                    # Turnkey Windows patch, build, sign & verify script
├── HANDOFF.md                       # Technical handoff & build documentation
├── README.md                        # Chinese README
└── README_EN.md                     # English README
```

---

<a id="faq"></a>
## ❓ FAQ

<details>
<summary><b>1. Why can't the guest auto-discover the host on my hotspot?</b></summary>

Some mobile ROMs or campus Wi-Fi networks block UDP broadcast packets. When the host taps **「创建房间 (Create Room)」**, the screen displays the device's live `IP:Port`. Enter that exact `IP:Port` on the guest phone and tap **「手动直连 (Direct Connect)」**.

</details>

<details>
<summary><b>2. Why are there no prebuilt APKs in Releases?</b></summary>

*Dice A Million* is a commercial indie game. Distributing a compiled APK would redistribute copyrighted game assets and binaries. This repository only distributes open-source mod code and build scripts so owners of the legitimate game can build their own copy.

</details>

<details>
<summary><b>3. Does single-player mode still work normally?</b></summary>

Yes. Start a normal run from the main menu to play solo; `global.coop` uninitialized guards and all `v1.1.0.8` gameplay/touch fixes remain intact.

</details>

<details>
<summary><b>4. Which Android devices and aspect ratios are supported?</b></summary>

Both `arm64-v8a` and `armeabi-v7a` Android devices are supported. The renderer adapts dynamically at runtime to `16:9`, `19.5:9`, `20:9`, `21:9` phones as well as `16:10` / `4:3` tablets and foldables without stretching the core playfield.

</details>

---

## 🙏 Credits

- Original game: **countlessnights** ([Dice A Million on Steam](https://store.steampowered.com/app/3430340))
- Upstream co-op mod foundation: **Pildu** ([Pildu/multidice](https://github.com/Pildu/multidice))
- Bytecode modding tool: **UnderminersTeam** ([UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool))

---

<div align="center">
  <sub>If this port helped you play co-op with friends on Android, consider giving the repo a ⭐ Star!</sub>
</div>
