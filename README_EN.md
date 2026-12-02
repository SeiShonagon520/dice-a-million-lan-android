<div align="center">

# 🎲 Dice A Million — Android LAN Co-op Port

**Zero-Relay Hotspot P2P · Borderless 20:9 Fullscreen · Localized Co-op UI · GameMaker VM Injection**

[简体中文](README.md) | [English](README_EN.md)

[![Platform](https://img.shields.io/badge/Platform-Android%20(arm64%20%2F%20armeabi--v7a)-3DDC84?logo=android&logoColor=white)](#)
[![Base](https://img.shields.io/badge/Game%20Version-v1.1.0.8%20(VM)-blueviolet)](#)
[![Co-op](https://img.shields.io/badge/Mode-2P%20Hotspot%20P2P%20%2F%20LAN%20Relay-orange)](#)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

<img src="docs/images/menu.png" width="820" alt="Main menu running edge-to-edge on 20:9" />

</div>

---

## ✨ Key Features

- **📱 Direct Phone-to-Phone P2P (Hotspot / LAN)**: The host phone opens an embedded TCP server (`7777`) and broadcasts a UDP discovery beacon (`7778`) every second. Two phones on the same Wi-Fi or mobile hotspot can pair directly **without any PC relay** (manual IP direct connect & optional Python TCP relay are also supported).
- **🖥️ True Borderless Fullscreen with 1:1 Aspect Ratio**:
  - Forces `LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES` on Android 9+ to cover notch/punch-hole regions cleanly.
  - Dynamically expands the camera view width to match ultra-wide displays (`19.5:9 / 20:9 / 21:9`) and seamlessly renders animated background wings in `obj_display_Draw_64` — **zero black bars, zero stretching distortion**.
- **🎨 Redesigned 12-Character Modal & Localized Co-op UI**:
  - Clean **6×2 character card grid** showcasing all 12 hands with color-tinted borders, teammate/self badges, and a bottom preview panel displaying stats and abilities via `fnt_cjk`.
  - Localized lobby, waiting banners, roll/shop barriers, and map vote indicators.
- **🤝 Full Co-op Gameplay Sync** (adapted & hardened from [Pildu/multidice](https://github.com/Pildu/multidice)):
  - **x4 Shared Goals & Bilateral Delta Sync**: Both players share pips/cubes via signed deltas and synchronize round-end / shop-exit barriers.
  - **Real Peer Dice Injection**: Peer dice are spawned locally as real `obj_dice` instances (`coop_peer=true`) so native physics, scoring, and ring synergies trigger cleanly.
  - **Branch & Map Vote Consensus**: Map ROLL/SKIP choices and branch picks resolve deterministically across clients.
  - **Steamworks Decoupled & `v1.1.0.8` Parity**: Strips the Windows `Steamworks` extension via safe GML stubs while preserving `v1.1.0.8` fixes (`coppermind` ring, `obj_faceweight_medal` cleanup, mobile touch guards).

---

## 📸 Screenshots (Verified on MuMu Android 12 @ `2400×1080`)

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/lobby.png" alt="Co-op Lobby" /><br/>
      <sub><b>1. Direct LAN Lobby</b>: Host, auto-discover, or connect by manual IP</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/charselect.png" alt="Character Select Grid" /><br/>
      <sub><b>2. Redesigned 12-Character Picker</b>: Badges + live stats & ability preview</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/paired.png" alt="Paired Ready State" /><br/>
      <sub><b>3. Paired Lobby State</b>: Real-time character & ready sync over TCP</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/ingame.png" alt="In-Game Co-op Run" /><br/>
      <sub><b>4. In-Game 20:9 Co-op Match</b>: x4 shared targets & native touch controls</sub>
    </td>
  </tr>
</table>

---

## 📖 Quick Start (Two Phones on One Hotspot)

1. Connect both Android devices to the same Wi-Fi network or mobile hotspot.
2. **Host**: Tap **「双人合作 (Co-op)」→「创建房间 (Create Room)」** to listen on TCP port `7777`.
3. **Guest**: Tap **「加入房间 (Join Room)」** and select the auto-discovered host, or enter the host's LAN IP (e.g., `192.168.43.1`) and tap **「手动直连 (Direct Connect)」**.
4. Both players pick their character, toggle **Ready**, and the host launches the synchronized run.

> 💡 **Optional Relay Server**: [relay/server.py](relay/server.py) and [relay/start_lan_relay.bat](relay/start_lan_relay.bat) are included if you prefer routing traffic through a PC or VPS relay.

---

## 🏗️ Architecture & Porting Notes

The official Android `1.1.5` APK is compiled with GameMaker YYC (`libyoyo.so`), stripping GML bytecode. Instead, this project targets the **PC `v1.1.0.8` VM `data.win`** (which already contains mobile touch branches and GLSL ES shaders) and packages it into an official **GameMaker LTS `2026.0.0.23` Android VM Runner** (`arm64-v8a` + `armeabi-v7a`).

See [HANDOFF.md](HANDOFF.md) for the complete technical handoff and build notes.

---

## 📂 Repository Layout

```text
DiceAMillion-LAN/
├── mod/android_lan/                 # Android LAN co-op GML source & UTMT patcher
│   ├── patch_android_lan.csx        # Automated UndertaleModCli injection script
│   └── gml/                         # P2P host/discovery, widescreen renderer, UI modals (31 GML files)
├── relay/                           # Optional Python 3 async TCP relay server
├── tools/AndroidRunnerBuild/        # Gradle & RunnerActivity config (cutout + packaging rules)
├── docs/images/                     # Verified 20:9 emulator screenshots
├── HANDOFF.md                       # Technical handoff & build documentation
├── README.md                        # Chinese README
└── README_EN.md                     # English README
```

> ⚠️ **Legal / Copyright Notice**: This repository contains **only** the open-source mod patch scripts, GML additions, relay server, and Gradle configuration. No commercial game binaries, audio, video, fonts, or prebuilt APKs are distributed here. You must supply your own legitimate copy of *Dice A Million* (`v1.1.0.8` PC `data.win` and assets) and the official GameMaker Android Runtime to build an APK.

---

## 🛠️ Building from Source (Windows)

```powershell
# 1. Patch a clean PC v1.1.0.8 data.win into game.droid
"" | & ".\tools\utmt-cli\UndertaleModCli.exe" load ".\extracted\data_orig.win" --scripts ".\mod\android_lan\patch_android_lan.csx" -o ".\extracted\game.droid" --overwrite -v

# 2. Copy game.droid (and your legitimate game assets) into AndroidRunnerBuild assets/
Copy-Item ".\extracted\game.droid" ".\tools\AndroidRunnerBuild\com.countlessnights.diceamillionlan\src\main\assets\game.droid" -Force

# 3. Build & sign Release APK
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
Push-Location ".\tools\AndroidRunnerBuild"
.\gradlew.bat assembleRelease --no-daemon
Pop-Location
```

---

## 🙏 Credits

- Original game: **countlessnights** ([Dice A Million on Steam](https://store.steampowered.com/app/3430340))
- Upstream co-op mod foundation: **Pildu** ([Pildu/multidice](https://github.com/Pildu/multidice))
- Bytecode modding tool: **UnderminersTeam** ([UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool))
