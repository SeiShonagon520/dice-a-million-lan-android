"""
Smart Co-op Bot engine for Dice A Million (proto=1 / coop_mod_version=0.34.0).

Upgraded "True Carry" Architecture:
  - Full 12-character starter kits (with explicit `hidden` expansion & D2 gray rules)
  - Injection-verified Carry Dice Pool (zero toxic/broken/false-strong dice)
  - Whole-hand multiplicative synergy solver reading host's live ROLL_COMMIT
  - Targeted native-effective enchants ONLY (`echo` on mid multipliers, `wealth` on high-base)
  - Real deck thinning (no fake generic `level` upgrades) + D6 spend-before-halve economy
  - Exact native `set_rolls()` calculation & convergent ROLLS negotiation
  - Real-time Web tactical console control + atomic per-run_id save persistence
"""

from __future__ import annotations

import asyncio
import itertools
import json
import logging
import os
import random
import re
import time
from collections import deque
from dataclasses import dataclass
from pathlib import Path
from typing import Awaitable, Callable

log = logging.getLogger("coop_bot")

RUN_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,64}$")


def validate_run_id(run_id: str) -> str | None:
    rid = str(run_id or "").strip()
    if RUN_ID_RE.match(rid):
        return rid
    return None


def _safe_int(val, default: int = 0) -> int:
    try:
        return int(val)
    except (TypeError, ValueError):
        return default


def _atomic_write_text(path: Path, text: str) -> bool:
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(path.suffix + ".tmp")
        tmp.write_text(text, encoding="utf-8")
        os.replace(tmp, path)
        return True
    except Exception as e:
        log.warning("atomic write failed (%s): %s", path, e)
        return False


BASE_DIR = Path(__file__).resolve().parent
CATALOG_PATH = BASE_DIR / "game_catalog.json"
SAVES_DIR = BASE_DIR / "bot_saves"
CONFIG_PATH = BASE_DIR / "bot_config.json"

CHAR_CN_NAMES: dict[str, str] = {
    "white": "白掌",
    "red": "红掌",
    "green": "绿掌",
    "purple": "紫掌",
    "binary": "双色掌",
    "blue": "蓝掌",
    "static": "静噪掌",
    "yellow": "黄掌",
    "hollow": "空掌",
    "pink": "苍白掌",
    "black": "黑手",
    "cyan": "青掌",
}

CHAR_TRAITS: dict[str, str] = {
    "white": "均衡百搭 · 5投5手",
    "red": "商店八折 · 5投5手",
    "green": "大牌库高产出 · 4投7手",
    "purple": "多投精简 · 6投3手",
    "binary": "奇偶专精 · 5投6手",
    "blue": "稳健控场 · 5投4手",
    "static": "高风险双倍价 · 5投5手",
    "yellow": "单投高爆发 · 1投5手",
    "hollow": "自带3玻璃乘区 · 5投5手",
    "pink": "半价商店+象牙成长 · 5投5手",
    "black": "高投掷强起手 · 6投4手",
    "cyan": "超高投掷8次 · 8投1手",
}

ENCHANT_CN_NAMES: dict[str, str] = {
    "none": "",
    "loyalty": "忠诚",
    "eternal": "永恒",
    "wealth": "富饶",
    "laconism": "简明",
    "echo": "回响",
    "perennial": "常青",
}

STRATEGY_PRESETS: dict[str, dict] = {
    "saver": {
        "label": "稳健搭档",
        "desc": "绝不花你的共享点数！机器人每关独立成长：稳步换乘区并精简初始骰，陪你体验平衡合作",
        "tier_boost": 0,
        "enchant_every": 2,
        "thin_per_shop": 1,
    },
    "balanced": {
        "label": "强力带飞",
        "desc": "绝不花你的共享点数！每关稳定购入玻璃/黄金/钻石全桌乘区并精准贴回响/富饶，中后期强力放大你的输出",
        "tier_boost": 1,
        "enchant_every": 1,
        "thin_per_shop": 2,
    },
    "carry": {
        "label": "爽局大佬",
        "desc": "绝不花你的共享点数！第 1 关起极速成型回响玻璃(×4)/回响钻石(×25)+富饶d100，专治卡关纯粹爽玩",
        "tier_boost": 2,
        "enchant_every": 1,
        "thin_per_shop": 3,
    },
}

# ------------------------------------------------------------------
# Injection-Verified Carry Dice Pool (ZERO toxic/broken/false-strong dice!)
# Explicitly EXCLUDED:
#   - multidiv (0 face zeroes entire table + host rings)
#   - mega / bottle (add_dice() pollutes host's deck with hollow/bottlecaps)
#   - eveninverse / oddinverse (self-discards on mixed parity -> ~1.25 EV)
#   - decimal (only rounds up to 10s, misleading 35 avg_face)
#   - cosmos (2% lottery on 50 faces), ascendant (clone resets every roll)
#   - loyalty enchant (spawns un-isolated host dice), laconism/perennial (no peer benefit)
# ------------------------------------------------------------------
SAFE_POOL_BY_TIER: dict[int, list[str]] = {
    0: ["even", "odd", "d10", "d8", "d7", "d6"],
    1: ["glass", "joined", "d20", "d12", "sudoku"],
    2: ["gold", "ivory", "d100", "d4translucid", "magic8", "dumbbell"],
    3: ["diamond", "d20translucid"],
}

# Real multiplier / permanent-scaling dice whose native `func="mid"` triggers multiply the table!
# Value tuple: (table_mult_base, echo_mult_total, is_same_face_mult, is_perm_scaler)
MULTIPLIER_PROFILES: dict[str, tuple[float, float, bool, bool]] = {
    "diamond":       (5.0, 25.0, False, False),  # Full table x5 (with echo: x25!)
    "glass":         (2.0,  4.0, False, False),  # Full table x2 (with echo: x4!)
    "d20translucid": (2.4,  5.5, False, False),  # Area mult + 1-20 high base
    "d4translucid":  (1.75, 3.0, False, False),  # Area mult
    "gold":          (1.0,  1.0, True,  False),  # Same-face dice x5 (modeled dynamically by face overlap)
    "ivory":         (1.0,  1.0, False, True),   # Permanent +0.2 face multiplier on host (+0.4 with echo!)
}

# Dice that genuinely benefit from `echo` (repeats `func="mid"` effect)
ECHO_TARGET_DICE = {"diamond", "glass", "gold", "ivory", "d20translucid", "d4translucid"}

# High-base anchor dice that genuinely benefit from `wealth` (x2 scored points)
WEALTH_TARGET_DICE = {"d100", "joined", "d20", "d12", "even", "odd", "magic8", "d10", "d20translucid"}

# Fragile multipliers that can also benefit from `eternal`
ETERNAL_TARGET_DICE = {"diamond", "glass", "ivory"}

# Weak/junk starter dice prioritized for real deck thinning
JUNK_DICE = {"gray", "hollow", "bottlecap", "d3", "d4"}

# Effective native enchants ONLY: (ide, number_ide)
ENCHANT_ECHO = ("echo", 5)
ENCHANT_WEALTH = ("wealth", 3)
ENCHANT_ETERNAL = ("eternal", 2)

# Expansion pool for `hidden` starter dice (static / black)
HIDDEN_EXPANSION_POOL = ["d6", "d7", "d8", "d10", "odd", "even", "d12", "d20", "glass"]

# Native-aligned tier base prices (divided by charm, scaled gently by floor)
TIER_BASE_PRICE = {0: 8, 1: 28, 2: 95, 3: 280}
ENCHANT_BASE_PRICE = 55
THIN_BASE_PRICE = 24

# Smart character complement map:
# Prioritizes strong starter decks (`hollow` starts with 3x glass full-table x2 right on Turn 1!
# `black` gives 6 rolls + 10 d6 + 5 strong expanded dice; `cyan` boosts yellow/green rolls!)
COMPLEMENT_MAP: dict[str, list[str]] = {
    "yellow": ["cyan", "black", "hollow"],      # yellow(1 roll) + cyan(8 rolls) -> 4 rolls!
    "green":  ["cyan", "hollow", "black"],      # green(4 rolls) + cyan(8 rolls) -> 6 rolls!
    "static": ["hollow", "black", "pink"],      # hollow brings 3x glass immediately!
    "binary": ["binary", "hollow", "black"],    # pure odd/even starter deck protects host binary!
    "cyan":   ["hollow", "black", "green"],     # cyan(8 rolls, 1 hand) loves hollow(3x glass, 5 hand)
    "purple": ["hollow", "black", "green"],     # purple(6 rolls, 3 hand) pairs with hollow(3x glass)
    "blue":   ["hollow", "black", "pink"],
    "hollow": ["black", "cyan", "pink"],
    "white":  ["hollow", "black", "cyan"],      # white + hollow = instant Turn 1 x2/x4/x8 glass!
    "red":    ["hollow", "black", "cyan"],
    "pink":   ["hollow", "black", "cyan"],
    "black":  ["hollow", "cyan", "pink"],
}


def load_bot_config() -> dict:
    default = {
        "strategy": "balanced",
        "preferred_char": "auto",
        "pause_spending": False,
    }
    if CONFIG_PATH.exists():
        try:
            raw = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                if raw.get("strategy") in STRATEGY_PRESETS:
                    default["strategy"] = raw["strategy"]
                if raw.get("preferred_char") == "auto" or raw.get("preferred_char") in CHAR_CN_NAMES:
                    default["preferred_char"] = raw["preferred_char"]
                default["pause_spending"] = bool(raw.get("pause_spending", False))
        except Exception:
            pass
    return default


def save_bot_config(cfg: dict) -> tuple[dict, bool]:
    clean = {
        "strategy": cfg.get("strategy") if cfg.get("strategy") in STRATEGY_PRESETS else "balanced",
        "preferred_char": (
            cfg.get("preferred_char")
            if (cfg.get("preferred_char") == "auto" or cfg.get("preferred_char") in CHAR_CN_NAMES)
            else "auto"
        ),
        "pause_spending": bool(cfg.get("pause_spending", False)),
    }
    ok = _atomic_write_text(CONFIG_PATH, json.dumps(clean, ensure_ascii=False, indent=2))
    return clean, ok


def list_saved_runs() -> list[dict]:
    if not SAVES_DIR.exists():
        return []
    items = []
    for p in sorted(SAVES_DIR.glob("*.json"), key=lambda x: x.stat().st_mtime, reverse=True):
        if not validate_run_id(p.stem):
            continue
        try:
            d = json.loads(p.read_text(encoding="utf-8"))
            rid = validate_run_id(d.get("run_id", p.stem)) or p.stem
            items.append(
                {
                    "run_id": rid,
                    "flor": _safe_int(d.get("flor", 1), 1),
                    "level": _safe_int(d.get("level", 1), 1),
                    "difficulty": _safe_int(d.get("difficulty", 0), 0),
                    "host_char": str(d.get("host_char_ide", "")),
                    "host_char_cn": CHAR_CN_NAMES.get(d.get("host_char_ide", ""), "未知"),
                    "bot_char": str(d.get("my_char_ide", "pink")),
                    "bot_char_cn": CHAR_CN_NAMES.get(d.get("my_char_ide", "pink"), "苍白掌"),
                    "deck_size": len(d.get("deck", [])),
                    "saved_at": _safe_int(d.get("saved_at", int(p.stat().st_mtime)), 0),
                }
            )
        except Exception:
            continue
    return items


def delete_saved_run(run_id: str) -> bool:
    safe = validate_run_id(run_id)
    if not safe:
        return False
    p = SAVES_DIR / f"{safe}.json"
    try:
        if p.exists():
            p.unlink()
            return True
    except Exception as e:
        log.warning("delete_saved_run failed (%s): %s", safe, e)
    return False


class GameCatalog:
    def __init__(self, path: Path = CATALOG_PATH) -> None:
        data = json.loads(path.read_text(encoding="utf-8"))
        self.chars: dict[str, dict] = {c["ide"]: c for c in data["chars"]}
        self.dice: dict[str, dict] = {d["ide"]: d for d in data["dice"]}
        self.enchants: dict[str, dict] = {e["ide"]: e for e in data["enchants"]}

        # Synthetic metadata for hidden starter/difficulty dice (exist in dicelist_hidden in-game)
        self.hidden_dice_meta: dict[str, dict] = {
            "gray": {"ide": "gray", "rarity": 0, "func": "none", "avg_face": 0.5, "faces_desc": "0/1", "all_odd": False, "all_even": False, "has_odd": True, "has_even": True, "is_mult": False},
            "hollow": {"ide": "hollow", "rarity": 0, "func": "none", "avg_face": 0.5, "faces_desc": "0/1", "all_odd": False, "all_even": False, "has_odd": True, "has_even": True, "is_mult": False},
        }

        self.safe_tiers: dict[int, list[str]] = {}
        for tier, ides in SAFE_POOL_BY_TIER.items():
            self.safe_tiers[tier] = [ide for ide in ides if ide in self.dice]

    def get_die_info(self, ide: str) -> dict | None:
        return self.dice.get(ide) or self.hidden_dice_meta.get(ide)

    def die_base_ev(self, ide: str) -> float:
        info = self.get_die_info(ide)
        if not info:
            return 2.0
        if ide == "d100":
            return 50.5
        if ide in ("gray", "hollow"):
            return 0.5
        return max(0.5, float(info.get("avg_face", 3.0)))

    def die_score(self, die: dict) -> float:
        """
        True native-effective power rating for sorting/deck display & thinning.
        No fake `level` multiplier (native engine has no generic +55%/lvl scaling).
        """
        ide = die["ide"]
        if ide in ("gray", "hollow"):
            return 0.2
        base = self.die_base_ev(ide)
        ench = die.get("enchant_ide", "none")

        # Multiplier / scaling dice dominate real co-op scoring!
        if ide in MULTIPLIER_PROFILES:
            m_base, m_echo, is_same, is_perm = MULTIPLIER_PROFILES[ide]
            if is_same:
                # gold: same-face x5 (~2.5x expected table impact, x6 with echo)
                power = 48.0 * (2.2 if ench == "echo" else 1.0) + base
            elif is_perm:
                # ivory: permanent +0.2 face mult to host (+0.4 with echo)
                power = 44.0 * (1.9 if ench == "echo" else 1.0) + base
            else:
                eff_m = m_echo if ench == "echo" else m_base
                power = 26.0 * eff_m + base
            if ench == "eternal":
                power += 8.0
            elif ench == "wealth":
                power += base
            return power

        # Clean base anchor dice (d100, joined, d20, odd, even, etc.)
        val = base
        if ench == "wealth":
            val *= 2.0
        elif ench == "echo" and (self.get_die_info(ide) or {}).get("func") == "mid":
            val *= 1.35
        elif ench == "eternal":
            val += 2.0
        return val


_CATALOG: GameCatalog | None = None


def get_catalog() -> GameCatalog:
    global _CATALOG
    if _CATALOG is None:
        _CATALOG = GameCatalog()
    return _CATALOG


def parse_big_num(raw: object) -> float:
    if isinstance(raw, (int, float)):
        return float(raw)
    if not isinstance(raw, str):
        return 0.0
    s = raw.strip()
    if not s:
        return 0.0
    try:
        return float(s)
    except ValueError:
        return 0.0


@dataclass
class BotDeckDie:
    ide: str
    level: int = 0
    enchant_ide: str = "none"
    enchant_type: str = "none"
    enchant_number_ide: int = 0

    def to_wire(self) -> dict:
        return {
            "ide": self.ide,
            "level": self.level,
            "enchant_ide": self.enchant_ide,
            "enchant_type": self.enchant_type,
            "enchant_number_ide": self.enchant_number_ide,
        }

    @staticmethod
    def from_dict(d: dict) -> "BotDeckDie":
        ench_ide = str(d.get("enchant_ide", "none"))
        # Strip legacy toxic/ineffective enchants from old saves safely
        if ench_ide in ("loyalty", "laconism", "perennial"):
            ench_ide = "none"
        return BotDeckDie(
            ide=str(d.get("ide", "d6")),
            level=_safe_int(d.get("level", 0), 0),
            enchant_ide=ench_ide,
            enchant_type="none" if ench_ide == "none" else str(d.get("enchant_type", "enchant")),
            enchant_number_ide=0 if ench_ide == "none" else _safe_int(d.get("enchant_number_ide", 0), 0),
        )


class CoopBotSession:
    """Protocol-level smart co-op partner with whole-hand synergy & live Web console control."""

    def __init__(
        self,
        room_code: str,
        send_to_host: Callable[[dict], Awaitable[None]],
        fast_mode: bool = False,
    ) -> None:
        self.room_code = room_code
        self.send_to_host = send_to_host
        self.fast_mode = fast_mode
        self.catalog = get_catalog()
        self.closed = False

        # Live controllable tactical config
        cfg = load_bot_config()
        self.strategy: str = cfg["strategy"]
        self.preferred_char: str = cfg["preferred_char"]
        self.pause_spending: bool = bool(cfg.get("pause_spending", False))

        # Lobby state
        self.host_char_ide: str = ""
        self.my_char_ide: str = ""
        self.host_ready: bool = False
        self.my_ready: bool = False

        # Run state (global `level` & `flor`, matching obj_runctrl)
        self.in_run: bool = False
        self.run_id: str = ""
        self.seed: int = 0
        self.difficulty: int = 0
        self.flor: int = 1
        self.level: int = 1
        self.char_base_rolls: int = 5
        self.rolls_base: int = 5
        self.current_rolls: int = 5
        self._rolls_advertised: bool = False
        self._roll_in_flight: bool = False
        self.handsize: int = 5
        self.diceperturn: int = 8
        self.charm: float = 1.0
        self.rolls_in_round: int = 0

        # Virtual deck & last committed roll
        self.deck: list[BotDeckDie] = []
        self.draw_pile: list[BotDeckDie] = []
        self.last_committed: list[dict] = []

        # Economy & decision log
        self.shared_pips_est: float = 0.0
        self.bot_total_spent: float = 0.0
        self.shop_visits: int = 0
        self.events: deque[dict] = deque(maxlen=40)

        self._tasks: set[asyncio.Task] = set()
        self._char_pick_task: asyncio.Task | None = None
        self._ready_task: asyncio.Task | None = None
        self._state_sync_task: asyncio.Task | None = None
        self._last_roll_commit_ts: float = 0.0
        self._door_precommitted: bool = False

    def _record(self, text: str, kind: str = "info") -> None:
        self.events.appendleft(
            {
                "ts": time.strftime("%H:%M:%S"),
                "kind": kind,
                "text": text,
            }
        )

    def calc_round_rolls(self, global_level: int | None = None) -> int:
        """Exact native set_rolls() formula from obj_deckctrl_Create_0.gml:1719."""
        lvl = self.level if global_level is None else max(1, int(global_level))
        r = self.char_base_rolls
        if lvl == 1:
            r -= 2
        elif lvl == 2:
            r -= 1
        r = max(1, min(99, r))
        if self.difficulty >= 1 and lvl > 2 and self.my_char_ide != "yellow":
            r = max(1, r - 1)
        return r

    def apply_live_config(self, cfg: dict) -> None:
        """Apply live changes from Web console immediately without disrupting gameplay."""
        old_strategy = self.strategy
        old_pause = self.pause_spending
        old_pref = self.preferred_char

        if cfg.get("strategy") in STRATEGY_PRESETS:
            self.strategy = cfg["strategy"]
        if cfg.get("preferred_char") == "auto" or cfg.get("preferred_char") in CHAR_CN_NAMES:
            self.preferred_char = cfg["preferred_char"]
        if "pause_spending" in cfg:
            self.pause_spending = bool(cfg["pause_spending"])

        if self.strategy != old_strategy:
            self._record(f"策略已切换为「{STRATEGY_PRESETS[self.strategy]['label']}」", "config")
        if self.pause_spending != old_pause:
            self._record("已暂停商店消费，全部点数留给你" if self.pause_spending else "已恢复商店自动构筑", "config")

        if not self.in_run and self.preferred_char != old_pref:
            target = (
                self._choose_complementary_char(self.host_char_ide)
                if self.preferred_char == "auto"
                else self.preferred_char
            )
            self._schedule_char_pick(target)

    def _schedule_char_pick(self, ide: str) -> None:
        if self._char_pick_task is not None and not self._char_pick_task.done():
            self._char_pick_task.cancel()
        if not self.closed:
            t = asyncio.create_task(self._delayed_char_pick(ide))
            self._char_pick_task = t
            self._tasks.add(t)
            t.add_done_callback(self._tasks.discard)

    def _schedule_ready_sync(self, want_ready: bool) -> None:
        if self._ready_task is not None and not self._ready_task.done():
            self._ready_task.cancel()
        if not self.closed:
            t = asyncio.create_task(self._sync_ready_with_host(want_ready))
            self._ready_task = t
            self._tasks.add(t)
            t.add_done_callback(self._tasks.discard)

    def snapshot(self) -> dict:
        """Build a clean, self-explanatory JSON snapshot for the Web tactical console."""
        deck_view = []
        for d in sorted(self.deck, key=lambda x: self.catalog.die_score(x.to_wire()), reverse=True):
            info = self.catalog.get_die_info(d.ide) or {}
            deck_view.append(
                {
                    "ide": d.ide,
                    "level": d.level,
                    "rarity": int(info.get("rarity", 0)),
                    "faces_desc": info.get("faces_desc", ""),
                    "enchant_ide": d.enchant_ide,
                    "enchant_cn": ENCHANT_CN_NAMES.get(d.enchant_ide, ""),
                    "score": round(self.catalog.die_score(d.to_wire()), 1),
                }
            )
        return {
            "room_code": self.room_code,
            "phase": "in_run" if self.in_run else "lobby",
            "host_char": self.host_char_ide,
            "host_char_cn": CHAR_CN_NAMES.get(self.host_char_ide, "未选"),
            "bot_char": self.my_char_ide,
            "bot_char_cn": CHAR_CN_NAMES.get(self.my_char_ide, "未选"),
            "bot_ready": self.my_ready,
            "host_ready": self.host_ready,
            "run_id": self.run_id,
            "flor": self.flor,
            "level": self.level,
            "difficulty": self.difficulty,
            "rolls_base": self.rolls_base,
            "handsize": self.handsize,
            "diceperturn": self.diceperturn,
            "charm": self.charm,
            "shared_pips_est": round(self.shared_pips_est),
            "bot_total_spent": round(self.bot_total_spent),
            "mult_count": sum(1 for d in self.deck if d.ide in MULTIPLIER_PROFILES),
            "strategy": self.strategy,
            "preferred_char": self.preferred_char,
            "pause_spending": self.pause_spending,
            "deck_size": len(self.deck),
            "deck": deck_view,
            "last_committed": self.last_committed,
            "events": list(self.events),
        }

    def _spawn(self, coro: Awaitable[None]) -> None:
        if self.closed:
            return
        t = asyncio.create_task(coro)
        self._tasks.add(t)
        t.add_done_callback(self._tasks.discard)

    async def _sleep(self, sec: float) -> None:
        if self.fast_mode:
            await asyncio.sleep(0)
        else:
            await asyncio.sleep(sec)

    async def close(self) -> None:
        self.closed = True
        if self.in_run and self.run_id:
            self._save_state()
        for t in list(self._tasks):
            t.cancel()
        self._tasks.clear()

    async def _send(self, msg: dict) -> None:
        if self.closed:
            return
        try:
            await self.send_to_host(msg)
        except Exception as e:
            log.warning("bot[%s] send failed: %s", self.room_code, e)

    # ------------------------------------------------------------------
    # Save persistence
    # ------------------------------------------------------------------
    def _save_path(self, run_id: str) -> Path | None:
        safe = validate_run_id(run_id)
        if not safe:
            return None
        return SAVES_DIR / f"{safe}.json"

    def _save_state(self) -> bool:
        p = self._save_path(self.run_id)
        if p is None:
            return False
        payload = {
            "run_id": validate_run_id(self.run_id),
            "seed": self.seed,
            "difficulty": self.difficulty,
            "host_char_ide": self.host_char_ide,
            "my_char_ide": self.my_char_ide,
            "flor": self.flor,
            "level": self.level,
            "char_base_rolls": self.char_base_rolls,
            "rolls_base": self.rolls_base,
            "current_rolls": self.current_rolls,
            "handsize": self.handsize,
            "diceperturn": self.diceperturn,
            "charm": self.charm,
            "shared_pips_est": self.shared_pips_est,
            "bot_total_spent": self.bot_total_spent,
            "shop_visits": self.shop_visits,
            "deck": [d.to_wire() for d in self.deck],
            "saved_at": int(time.time()),
        }
        return _atomic_write_text(p, json.dumps(payload, ensure_ascii=False, indent=2))

    def _load_state(self, run_id: str) -> dict | None:
        p = self._save_path(run_id)
        if p is None or not p.exists():
            return None
        try:
            return json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            return None

    def _delete_save(self, run_id: str) -> bool:
        p = self._save_path(run_id)
        if p is None:
            return False
        try:
            if p.exists():
                p.unlink()
                return True
        except Exception as e:
            log.warning("bot[%s] delete save failed: %s", self.room_code, e)
        return False

    # ------------------------------------------------------------------
    # Lobby & character selection
    # ------------------------------------------------------------------
    async def on_joined(self) -> None:
        log.info("bot[%s] joined room as guest", self.room_code)
        self._record(f"已加入云端房间 {self.room_code}，等待开局", "lobby")
        await self._sleep(0.25)
        if not self.my_char_ide and not self.in_run and not self.closed:
            initial = self.preferred_char if self.preferred_char != "auto" else "hollow"
            await self._pick_char(initial)

    def _choose_complementary_char(self, host_ide: str) -> str:
        if self.preferred_char != "auto" and self.preferred_char in self.catalog.chars:
            return self.preferred_char
        candidates = COMPLEMENT_MAP.get(host_ide, ["pink", "hollow", "black", "cyan"])
        for c in candidates:
            if c in self.catalog.chars:
                # Allow binary+binary (protects host binary parity!); avoid duplicate otherwise
                if c != host_ide or host_ide == "binary":
                    return c
        return "pink" if host_ide != "pink" else "hollow"

    async def _pick_char(self, ide: str) -> None:
        if ide not in self.catalog.chars:
            ide = "pink"
        self.my_char_ide = ide
        await self._send({"type": "CHAR_PICK", "ide": ide})
        cn = CHAR_CN_NAMES.get(ide, ide)
        if self.preferred_char == "auto" and self.host_char_ide:
            hcn = CHAR_CN_NAMES.get(self.host_char_ide, self.host_char_ide)
            self._record(f"根据你的「{hcn}」自动补位选择了「{cn}」", "lobby")
        else:
            self._record(f"已选择角色「{cn}」", "lobby")
        log.info("bot[%s] picked char=%s (for host=%s)", self.room_code, ide, self.host_char_ide or "?")

    # ------------------------------------------------------------------
    # Run initialization & full-kit deck management
    # ------------------------------------------------------------------
    def _init_run(self, seed: int, host_ide: str, guest_ide: str, difficulty: int, run_id: str) -> None:
        self.in_run = True
        self.seed = _safe_int(seed, 1)
        self.host_char_ide = host_ide if host_ide in self.catalog.chars else ""
        self.my_char_ide = guest_ide if guest_ide in self.catalog.chars else (self.my_char_ide or "pink")
        self.difficulty = max(0, min(6, _safe_int(difficulty, 0)))
        self.run_id = validate_run_id(run_id) or f"bot_{abs(self.seed)}"
        self.rng = random.Random(self.seed ^ 0x5A3C9E1)

        c = self.catalog.chars.get(self.my_char_ide, self.catalog.chars["pink"])
        self.char_base_rolls = max(1, int(c["rolls"]))
        self.flor = 1
        self.level = 1
        self.rolls_base = self.calc_round_rolls(self.level)
        self.current_rolls = self.rolls_base
        self._rolls_advertised = False
        self._roll_in_flight = False
        self._door_precommitted = False
        self.handsize = max(1, int(c["handsize"]) - (1 if (self.difficulty >= 5 and self.my_char_ide != "cyan") else 0))
        self.diceperturn = max(self.handsize, int(c["diceperturn"]) - (4 if (self.difficulty >= 5 and self.my_char_ide == "cyan") else 0))
        self.charm = max(0.5, float(c["charm"]))

        self.rolls_in_round = 0
        self.shared_pips_est = 0.0
        self.bot_total_spent = 0.0
        self.shop_visits = 0
        self.last_committed = []

        self.deck = []
        valid_hidden_pool = [ide for ide in HIDDEN_EXPANSION_POOL if ide in self.catalog.dice]
        for entry in c.get("kit_dice", []):
            ide = entry["ide"]
            qty = max(0, int(entry.get("q", 1)))
            if ide == "hidden":
                # Expand `hidden` deterministically into verified safe Tier 0/1 dice (static & black kits)
                for _ in range(qty):
                    picked = self.rng.choice(valid_hidden_pool) if valid_hidden_pool else "d6"
                    self.deck.append(BotDeckDie(ide=picked))
            elif self.catalog.get_die_info(ide) is not None:
                for _ in range(qty):
                    self.deck.append(BotDeckDie(ide=ide))

        if not self.deck:
            for _ in range(8):
                self.deck.append(BotDeckDie(ide="d6"))

        # Native Difficulty >= 2 adds 2 `gray` starter dice
        if self.difficulty >= 2:
            self.deck.append(BotDeckDie(ide="gray"))
            self.deck.append(BotDeckDie(ide="gray"))

        self._refill_draw_pile()
        self._save_state()
        self._record(
            f"合作对局开始！角色「{CHAR_CN_NAMES.get(self.my_char_ide, self.my_char_ide)}」，难度 {self.difficulty}，完整起手牌库 {len(self.deck)} 颗",
            "run",
        )

    def _restore_from_save(self, saved: dict, sync_msg: dict | None = None) -> None:
        self.in_run = True
        self.run_id = validate_run_id(str(saved.get("run_id", ""))) or "bot_resumed"
        self.seed = _safe_int(saved.get("seed", 1), 1)
        self.difficulty = max(0, min(6, _safe_int(saved.get("difficulty", 0), 0)))
        self.host_char_ide = str(saved.get("host_char_ide", ""))
        self.my_char_ide = str(saved.get("my_char_ide", "pink"))
        self.flor = max(1, _safe_int(saved.get("flor", 1), 1))
        self.level = max(1, _safe_int(saved.get("level", 1), 1))
        c = self.catalog.chars.get(self.my_char_ide, self.catalog.chars["pink"])
        self.char_base_rolls = _safe_int(saved.get("char_base_rolls", int(c["rolls"])), int(c["rolls"]))
        self.rolls_base = self.calc_round_rolls(self.level)
        self.current_rolls = _safe_int(saved.get("current_rolls", self.rolls_base), self.rolls_base)
        self._rolls_advertised = True
        self._roll_in_flight = False
        self._door_precommitted = False
        self.handsize = max(1, _safe_int(saved.get("handsize", 5), 5))
        self.diceperturn = max(self.handsize, _safe_int(saved.get("diceperturn", 8), 8))
        self.charm = max(0.5, float(saved.get("charm", 1.0)))
        self.shared_pips_est = max(0.0, float(saved.get("shared_pips_est", 0.0)))
        self.bot_total_spent = max(0.0, float(saved.get("bot_total_spent", 0.0)))
        self.shop_visits = _safe_int(saved.get("shop_visits", 0), 0)
        self.deck = [BotDeckDie.from_dict(d) for d in saved.get("deck", [])]
        if not self.deck:
            self.deck = [BotDeckDie(ide="d6") for _ in range(8)]
        if sync_msg:
            if "flor" in sync_msg:
                self.flor = max(1, _safe_int(sync_msg["flor"], self.flor))
            if "level" in sync_msg:
                self.level = max(1, _safe_int(sync_msg["level"], self.level))
                self.rolls_base = self.calc_round_rolls(self.level)
            if "pips" in sync_msg:
                self.shared_pips_est = max(0.0, parse_big_num(sync_msg["pips"]))
            if "rolls" in sync_msg:
                self.current_rolls = max(1, _safe_int(sync_msg["rolls"], self.current_rolls))
        self.rng = random.Random(self.seed ^ (self.flor * 131 + self.level * 17))
        self._refill_draw_pile()
        self._record(f"已从云端存档恢复对局（第{self.flor}层 第{self.level}关，牌库 {len(self.deck)} 颗）", "run")

    def _refill_draw_pile(self, exclude_ids: set[int] | None = None) -> None:
        if exclude_ids:
            self.draw_pile = [d for d in self.deck if id(d) not in exclude_ids]
        else:
            self.draw_pile = list(self.deck)
        self.rng.shuffle(self.draw_pile)

    # ------------------------------------------------------------------
    # Whole-Hand Multiplicative Synergy Solver (reads host's ROLL_COMMIT!)
    # ------------------------------------------------------------------
    def _analyze_host_hand(
        self,
        host_dice: list[dict],
        boss_ide: str,
        host_rings: list[str] | None = None,
    ) -> dict:
        host_base = 0.0
        host_mult = 1.0
        host_faces_1_6 = 0
        odd_only = True
        even_only = True
        has_any_host = len(host_dice) > 0
        ring_set = {str(r) for r in (host_rings or [])}

        for hd in host_dice:
            if not isinstance(hd, dict):
                continue
            ide = str(hd.get("ide", ""))
            ench = str(hd.get("enchant_ide", "none"))
            info = self.catalog.get_die_info(ide) or {}
            b = self.catalog.die_base_ev(ide)
            if ench == "wealth":
                b *= 2.0
            host_base += b
            if ide in MULTIPLIER_PROFILES:
                mb, me, _, _ = MULTIPLIER_PROFILES[ide]
                host_mult *= me if ench == "echo" else mb
            if float(info.get("max_face", 6.0)) <= 8.0 and b >= 1.0:
                host_faces_1_6 += 1
            if not info.get("all_odd", False):
                odd_only = False
            if not info.get("all_even", False):
                even_only = False

        # Determine if parity discipline matters (host is binary, has parity ring, or boss bans odd/even)
        prefer_parity: str | None = None
        if boss_ide == "odd":
            prefer_parity = "even"
        elif boss_ide == "even":
            prefer_parity = "odd"
        elif (self.host_char_ide == "binary" or "parity" in ring_set) and has_any_host:
            if odd_only and not even_only:
                prefer_parity = "odd"
            elif even_only and not odd_only:
                prefer_parity = "even"

        return {
            "host_base": max(4.0, host_base),
            "host_mult": host_mult,
            "host_faces_1_6": host_faces_1_6,
            "prefer_parity": prefer_parity,
            "boss_ide": boss_ide,
            "host_rings": ring_set,
        }

    def _score_hand_subset(self, subset: tuple[BotDeckDie, ...], ctx: dict) -> float:
        total_base = ctx["host_base"]
        table_mult = ctx["host_mult"]
        perm_bonus = 0.0
        parity_penalty = 1.0
        low_face_count = ctx["host_faces_1_6"]

        for d in subset:
            info = self.catalog.get_die_info(d.ide) or {}
            if float(info.get("max_face", 6.0)) <= 8.0 and d.ide not in ("gray", "hollow"):
                low_face_count += 1

        prefer_parity = ctx["prefer_parity"]

        for d in subset:
            info = self.catalog.get_die_info(d.ide) or {}
            b = self.catalog.die_base_ev(d.ide)
            if d.enchant_ide == "wealth":
                b *= 2.0
            total_base += b

            if d.ide in MULTIPLIER_PROFILES:
                m_base, m_echo, is_same, is_perm = MULTIPLIER_PROFILES[d.ide]
                if is_same:
                    # gold: multiplies same-face dice by x5 -> scales with 1-6 overlap on table
                    overlap = min(6, max(1, low_face_count - 1))
                    expected_hit = 1.0 + overlap * (0.45 if d.enchant_ide != "echo" else 1.15)
                    table_mult *= expected_hit
                elif is_perm:
                    # ivory: permanent +0.2 (+0.4 with echo) face mult to host's future rolls!
                    perm_bonus += 55.0 * (2.0 if d.enchant_ide == "echo" else 1.0)
                else:
                    table_mult *= m_echo if d.enchant_ide == "echo" else m_base

            # Protect host binary (or odd/even boss) from opposite-parity pollution!
            if prefer_parity == "odd" and info.get("has_even", False):
                parity_penalty *= 0.25 if d.ide not in ("diamond", "glass") else 0.55
            elif prefer_parity == "even" and info.get("has_odd", False):
                parity_penalty *= 0.25 if d.ide not in ("diamond", "glass") else 0.55

            # Discourage throwing zero-value junk dice when alternatives exist
            if d.ide in ("gray", "hollow"):
                perm_bonus -= 18.0

        return (total_base * table_mult + perm_bonus) * parity_penalty

    def _draw_and_select_dice(
        self,
        host_dice: list[dict] | None = None,
        boss_ide: str = "",
        host_rings: list[str] | None = None,
    ) -> list[dict]:
        hand: list[BotDeckDie] = []
        seen_ids: set[int] = set()
        need = min(self.diceperturn, max(1, len(self.deck)))
        for _ in range(need):
            if not self.draw_pile:
                self._refill_draw_pile(exclude_ids=seen_ids)
            while self.draw_pile:
                cand = self.draw_pile.pop()
                if id(cand) not in seen_ids:
                    seen_ids.add(id(cand))
                    hand.append(cand)
                    break

        k = max(1, min(self.handsize, len(hand)))
        if len(hand) <= k:
            chosen = hand
        else:
            # Keep top candidates (max 9 -> C(9,5)=126 subsets, <0.15ms) for exact subset synergy optimization
            ranked = sorted(hand, key=lambda d: self.catalog.die_score(d.to_wire()), reverse=True)
            pool = ranked[: min(len(ranked), max(k + 4, 9))]
            ctx = self._analyze_host_hand(host_dice or [], boss_ide, host_rings=host_rings)
            best_subset = max(
                itertools.combinations(pool, k),
                key=lambda sub: self._score_hand_subset(sub, ctx),
            )
            chosen = list(best_subset)

        wire = [d.to_wire() for d in chosen]
        self.last_committed = wire
        return wire

    # ------------------------------------------------------------------
    # High-ROI Carry Shop & Obedient Economy Logic
    # ------------------------------------------------------------------
    def _current_target_tier(self) -> int:
        # Global level progression: L1-2 -> T0/T1, L3-6 -> T1, L7-11 -> T2, L12+ or F3+ -> T3
        if self.flor >= 3 or self.level >= 11:
            return 3
        if self.flor >= 2 or self.level >= 6:
            return 2
        if self.level >= 2:
            return 1
        return 0

    def _tier_price(self, tier: int) -> int:
        base = TIER_BASE_PRICE[tier] + max(0, self.flor - 1) * (10 * (tier + 1))
        return max(4, round(base / self.charm))

    def _pick_shop_die(self, tier: int) -> str:
        """Choose a carry die balancing multipliers (~50%) and high-base anchors (~50%)."""
        mult_count = sum(1 for d in self.deck if d.ide in MULTIPLIER_PROFILES)
        anchor_count = sum(1 for d in self.deck if d.ide in WEALTH_TARGET_DICE)
        need_mult = mult_count <= anchor_count

        # Build candidate pool from current tier (and tier-1 for critical multipliers like glass/gold/ivory)
        candidates = list(self.catalog.safe_tiers.get(tier, []))
        if tier >= 2 and "glass" in self.catalog.dice and mult_count < 2:
            candidates.append("glass")
        if tier == 3 and "d100" in self.catalog.dice and anchor_count < 2:
            candidates.append("d100")
        if not candidates:
            candidates = ["glass", "d20", "d8"]

        def _cand_weight(ide: str) -> float:
            w = self.catalog.die_score({"ide": ide, "level": 0})
            is_m = ide in MULTIPLIER_PROFILES
            if need_mult and is_m:
                w *= 1.45
            elif (not need_mult) and ide in WEALTH_TARGET_DICE:
                w *= 1.35
            # If host is binary, strongly favor parity-pure dice & universal multipliers
            if self.host_char_ide == "binary":
                info = self.catalog.get_die_info(ide) or {}
                if info.get("all_odd") or info.get("all_even"):
                    w *= 1.35
            # Diminishing returns on too many duplicates of the same non-diamond die
            owned = sum(1 for d in self.deck if d.ide == ide)
            if ide != "diamond" and owned >= 2:
                w *= 0.72
            return w + self.rng.uniform(0.0, 6.0)

        return max(candidates, key=_cand_weight)

    def _find_best_enchant_target(self) -> tuple[BotDeckDie, tuple[str, int]] | None:
        """Pick the highest-impact un-enchanted core die and pair it with its TRUE matching enchant."""
        # Priority 1: `echo` on diamond / glass / gold / ivory / d20translucid (massive multiplicative jump!)
        echo_cands = [
            d for d in self.deck
            if d.enchant_ide == "none" and d.ide in ECHO_TARGET_DICE
        ]
        if echo_cands:
            best = max(echo_cands, key=lambda d: self.catalog.die_score(d.to_wire()))
            return best, ENCHANT_ECHO

        # Priority 2: `wealth` on d100 / joined / d20 (doubles huge base anchor!)
        wealth_cands = [
            d for d in self.deck
            if d.enchant_ide == "none" and d.ide in WEALTH_TARGET_DICE and self.catalog.die_base_ev(d.ide) >= 10.0
        ]
        if wealth_cands:
            best = max(wealth_cands, key=lambda d: self.catalog.die_base_ev(d.ide))
            return best, ENCHANT_WEALTH

        return None

    def _thin_weakest_dice(self, max_remove: int = 1, exclude: BotDeckDie | None = None) -> list[str]:
        """Actively remove weak junk dice so multipliers & anchors appear reliably every roll."""
        removed: list[str] = []
        min_deck = max(self.handsize + 2, 7)
        for _ in range(max_remove):
            if len(self.deck) <= min_deck:
                break
            cands = [d for d in self.deck if d is not exclude]
            if not cands:
                break
            weakest = min(cands, key=lambda d: self.catalog.die_score(d.to_wire()))
            # Only remove if it's genuinely weak junk or deck is bloated
            if weakest.ide in JUNK_DICE or len(self.deck) > max(self.diceperturn + 2, 11):
                self.deck.remove(weakest)
                removed.append(weakest.ide)
            else:
                break
        return removed

    def _shop_decide_and_buy(self, static_shop: bool = False) -> float:
        """
        Independent Bot Progression (ZERO drain on host's shared wallet!):
        - 100% of shared pips stay with the human player for rings & core dice.
        - Every single shop visit guarantees real, visible Bot deck growth scaled by
          the chosen Power Tier (`saver` 稳健搭档 / `balanced` 强力带飞 / `carry` 爽局大佬).
        """
        self.shop_visits += 1

        if self.pause_spending:
            self._record(f"第{self.flor}层 第{self.level}关商店：已暂停机器人自动构筑", "shop")
            self._save_state()
            return 0.0

        preset = STRATEGY_PRESETS.get(self.strategy, STRATEGY_PRESETS["balanced"])
        tier_boost = int(preset.get("tier_boost", 1))
        enchant_every = max(1, int(preset.get("enchant_every", 1)))
        thin_per_shop = max(1, int(preset.get("thin_per_shop", 2)))

        # Compute effective target tier:
        #   saver (boost=0):    L1->T1, L2-4->T1, L5-8->T2, L9+->T3
        #   balanced (boost=1): L1->T1(glass), L2-5->T2(gold/ivory/d100), L6+->T3(diamond/d20translucid)
        #   carry (boost=2):    L1->T2(gold/ivory/d100+glass), L3+->T3(diamond/d20translucid)
        base_tier = self._current_target_tier()
        eff_tier = min(3, max(1, base_tier + tier_boost))
        if self.strategy == "carry" and self.shop_visits >= 3:
            eff_tier = 3
        elif self.strategy == "balanced" and self.shop_visits >= 5:
            eff_tier = 3

        actions: list[str] = []

        # Action 1: ALWAYS add 1 verified Carry Core Die (multiplier or high-base anchor)
        new_ide = self._pick_shop_die(eff_tier)
        new_die = BotDeckDie(ide=new_ide, level=0)
        # In `carry` mode (or F2+ in `balanced`), newly bought core dice can arrive pre-enchanted!
        if self.strategy == "carry" or (self.strategy == "balanced" and self.shop_visits >= 3 and self.rng.random() < 0.45):
            if new_ide in ECHO_TARGET_DICE:
                new_die.enchant_ide, new_die.enchant_number_ide = ENCHANT_ECHO
                new_die.enchant_type = "enchant"
            elif new_ide in WEALTH_TARGET_DICE and self.catalog.die_base_ev(new_ide) >= 10.0:
                new_die.enchant_ide, new_die.enchant_number_ide = ENCHANT_WEALTH
                new_die.enchant_type = "enchant"
        self.deck.append(new_die)
        en_lbl = ENCHANT_CN_NAMES.get(new_die.enchant_ide, "")
        actions.append(f"加入核心 [{new_die.ide}{('·' + en_lbl) if en_lbl else ''}]")

        # Action 2: Targeted Enchant on an existing un-enchanted core die (`echo` on mults, `wealth` on d100/d20)
        if self.shop_visits % enchant_every == 0:
            ench_pick = self._find_best_enchant_target()
            if ench_pick is not None:
                target_die, (e_ide, e_num) = ench_pick
                target_die.enchant_ide = e_ide
                target_die.enchant_type = "enchant"
                target_die.enchant_number_ide = e_num
                actions.append(f"为 [{target_die.ide}] 贴上「{ENCHANT_CN_NAMES.get(e_ide, e_ide)}」")

        # Action 3: Actively thin weak starter junk (`d3`/`d4`/`bottlecap`/`gray`/`hollow`)
        thinned = self._thin_weakest_dice(thin_per_shop, exclude=new_die)
        if thinned:
            actions.append(f"清理低效骰 [{'、'.join(thinned)}]")

        self._record(f"第{self.flor}层 第{self.level}关独立成长（不花你的点数）：" + "，".join(actions), "shop")
        self._save_state()
        return 0.0

    # ------------------------------------------------------------------
    # Inbound frame handler
    # ------------------------------------------------------------------
    async def handle_host_message(self, msg: dict) -> None:
        if self.closed or not isinstance(msg, dict):
            return
        t = msg.get("type")

        if t == "PING":
            await self._send({"type": "PONG", "t": msg.get("t", 0)})
            return

        if t == "PONG":
            return

        if t == "COOP_SAVE_INFO":
            if msg.get("has_save") and isinstance(msg.get("meta"), dict):
                meta = msg["meta"]
                rid = validate_run_id(str(meta.get("run_id", "")))
                saved = self._load_state(rid) if rid else None
                if saved:
                    self._record(f"检测到可继续的合作存档（第{saved.get('flor', 1)}层 第{saved.get('level', 1)}关）", "lobby")
                    await self._send(
                        {
                            "type": "COOP_SAVE_INFO",
                            "has_save": True,
                            "meta": {
                                "run_id": rid,
                                "flor": saved.get("flor", meta.get("flor", 1)),
                                "level": saved.get("level", meta.get("level", 1)),
                                "difficulty": saved.get("difficulty", meta.get("difficulty", 0)),
                                "host_ide": saved.get("host_char_ide", ""),
                                "guest_ide": saved.get("my_char_ide", "pink"),
                            },
                        }
                    )
                    return
            await self._send({"type": "COOP_SAVE_INFO", "has_save": False})
            return

        if t == "CHAR_PICK":
            ide = str(msg.get("ide", ""))
            self.host_char_ide = ide if ide in self.catalog.chars else ""
            if not self.in_run:
                comp = self._choose_complementary_char(self.host_char_ide)
                self._schedule_char_pick(comp)
            return

        if t == "READY":
            self.host_ready = bool(msg.get("state", False))
            if not self.in_run:
                self._schedule_ready_sync(self.host_ready)
            return

        if t == "RUN_START":
            self._init_run(
                seed=_safe_int(msg.get("seed", 1), 1),
                host_ide=str(msg.get("host_ide", "")),
                guest_ide=str(msg.get("guest_ide", self.my_char_ide or "pink")),
                difficulty=_safe_int(msg.get("difficulty", 0), 0),
                run_id=str(msg.get("run_id", "")),
            )
            self._spawn(self._post_run_start_sync())
            return

        if t == "RUN_RESUME":
            rid = validate_run_id(str(msg.get("run_id", ""))) or ""
            saved = self._load_state(rid) if rid else None
            if saved:
                self._restore_from_save(saved, msg)
            else:
                self._init_run(
                    seed=_safe_int(msg.get("seed", 1), 1),
                    host_ide=str(msg.get("host_ide", "")),
                    guest_ide=str(msg.get("guest_ide", self.my_char_ide or "pink")),
                    difficulty=_safe_int(msg.get("difficulty", 0), 0),
                    run_id=rid,
                )
                self.flor = max(1, _safe_int(msg.get("flor", 1), 1))
                self.level = max(1, _safe_int(msg.get("level", 1), 1))
                self.rolls_base = self.calc_round_rolls(self.level)
                if "rolls" in msg:
                    self.current_rolls = max(1, _safe_int(msg["rolls"], self.rolls_base))
                    self._rolls_advertised = True
            self._spawn(self._post_run_start_sync())
            return

        if t == "RUN_SYNC_OFFER":
            if "flor" in msg:
                self.flor = max(1, _safe_int(msg["flor"], self.flor))
            if "level" in msg:
                self.level = max(1, _safe_int(msg["level"], self.level))
                self.rolls_base = self.calc_round_rolls(self.level)
            if "pips" in msg:
                self.shared_pips_est = max(0.0, parse_big_num(msg["pips"]))
            await self._send({"type": "REJOIN_LOADED"})
            return

        if t == "SPEND":
            dp = parse_big_num(msg.get("pips_d", "0"))
            self.shared_pips_est = max(0.0, self.shared_pips_est + dp)
            return

        if t == "SCORE_SET":
            if "pips" in msg:
                self.shared_pips_est = max(0.0, parse_big_num(msg["pips"]))
            return

        if t == "ROLLS":
            if self.in_run:
                raw_r = _safe_int(msg.get("rolls", self.current_rolls), self.current_rolls)
                if raw_r <= 0:
                    # Cutscene / finale / end-of-round 0 rolls: adopt 0 and never inflate!
                    self.current_rolls = 0
                    self._rolls_advertised = True
                elif not self._rolls_advertised:
                    self._rolls_advertised = True
                    await self._send({"type": "ROLLS", "rolls": self.rolls_base})
                    self.current_rolls = max(1, (self.rolls_base + raw_r) // 2)
                else:
                    self.current_rolls = raw_r
            return

        if t == "ROLL_COMMIT":
            if self.in_run:
                if "flor" in msg:
                    self.flor = max(1, _safe_int(msg["flor"], self.flor))
                if "level" in msg:
                    self.level = max(1, _safe_int(msg["level"], self.level))
                    self.rolls_base = self.calc_round_rolls(self.level)
                host_dice = msg.get("dice") if isinstance(msg.get("dice"), list) else []
                host_rings = msg.get("rings") if isinstance(msg.get("rings"), list) else []
                boss_ide = str(msg.get("boss_ide", ""))
                self._last_roll_commit_ts = time.monotonic()
                # NEVER drop a host ROLL_COMMIT! Even if previous STATE_SYNC is still sleeping,
                # respond immediately so fast rolls or cutscenes can never soft-lock.
                self._spawn(
                    self._handle_roll_barrier(
                        host_dice=host_dice,
                        boss_ide=boss_ide,
                        host_rings=host_rings,
                        empty_cutscene=(len(host_dice) == 0),
                    )
                )
            return

        if t == "BARRIER_READY":
            bid = str(msg.get("id", ""))
            if bid == "roll":
                # Only fallback for legacy clients that don't send ROLL_COMMIT
                if self.in_run and (time.monotonic() - self._last_roll_commit_ts > 0.5):
                    self._spawn(self._handle_roll_barrier(host_dice=[], boss_ide="", host_rings=[], empty_cutscene=False))
            elif bid == "shop":
                if "pips" in msg:
                    self.shared_pips_est = max(0.0, parse_big_num(msg["pips"]))
                if "flor" in msg:
                    self.flor = max(1, _safe_int(msg["flor"], self.flor))
                if "level" in msg:
                    self.level = max(1, _safe_int(msg["level"], self.level))
                flor_local_level = _safe_int(msg.get("flor_local_level", 0), 0)
                static_shop = bool(msg.get("static_shop", False))
                self._spawn(self._handle_shop_barrier(static_shop=static_shop, flor_local_level=flor_local_level))
            return

        if t == "MAP_VOTE":
            vote = str(msg.get("vote", "skip"))
            self._spawn(self._follow_map_vote(vote))
            return

        if t == "BOARD_PICK":
            pos = msg.get("pos")
            branch = msg.get("branch")
            if pos is not None and branch is not None:
                self._spawn(self._follow_board_pick(pos, branch))
            return

        if t == "GAME_OVER":
            win = bool(msg.get("winmode"))
            deleted = self._delete_save(self.run_id)
            if win:
                self._record("对局胜利！" + ("已自动清理本局云端存档" if deleted else ""), "run")
            else:
                self._record("对局结束" + ("，已清理本局云端存档" if deleted else ""), "run")
            self.in_run = False
            self.my_ready = False
            self.host_ready = False
            return

        if t == "PEER_EXIT_MENU":
            saved_ok = self._save_state()
            self._record(
                "你已返回主菜单，机器人牌库进度已自动保存" if saved_ok else "你已返回主菜单（存档保存异常）",
                "run",
            )
            self.in_run = False
            self.my_ready = False
            self.host_ready = False
            return

    # ------------------------------------------------------------------
    # Async choreographed responses
    # ------------------------------------------------------------------
    async def _delayed_char_pick(self, ide: str) -> None:
        await self._sleep(0.30)
        if self.in_run or self.closed:
            return
        desired = (
            self._choose_complementary_char(self.host_char_ide)
            if self.preferred_char == "auto"
            else self.preferred_char
        )
        if desired == self.my_char_ide:
            return
        if self.my_ready:
            self.my_ready = False
            await self._send({"type": "READY", "state": False})
        await self._pick_char(desired)
        if self.host_ready and not self.in_run:
            await self._sleep(0.25)
            if self.host_ready and not self.in_run and not self.closed:
                self.my_ready = True
                await self._send({"type": "READY", "state": True})

    async def _sync_ready_with_host(self, want_ready: bool) -> None:
        await self._sleep(0.35)
        if self.in_run or self.closed or self.host_ready != want_ready:
            return
        if want_ready and not self.my_char_ide:
            await self._pick_char(self._choose_complementary_char(self.host_char_ide))
        self.my_ready = want_ready
        await self._send({"type": "READY", "state": want_ready})

    async def _post_run_start_sync(self) -> None:
        await self._sleep(0.60)
        if not self.in_run or self.closed:
            return
        if not self._rolls_advertised:
            self._rolls_advertised = True
            await self._send({"type": "ROLLS", "rolls": self.rolls_base})
        else:
            await self._send({"type": "ROLLS", "rolls": self.current_rolls})

    async def _send_state_sync_tail(self, fast_cutscene: bool = False) -> None:
        try:
            await self._sleep(0.10 if fast_cutscene else 0.50)
            if not self.in_run or self.closed:
                return
            await self._send({"type": "STATE_SYNC", "scoring": True})
            await self._sleep(0.15 if fast_cutscene else 0.85)
            if not self.in_run or self.closed:
                return
            await self._send({"type": "STATE_SYNC", "scoring": False})
        except asyncio.CancelledError:
            # Ensure host's peer_scoring flag is never left stuck true if cancelled by next roll
            if self.in_run and not self.closed:
                await self._send({"type": "STATE_SYNC", "scoring": False})

    async def _handle_roll_barrier(
        self,
        host_dice: list[dict],
        boss_ide: str,
        host_rings: list[str] | None = None,
        empty_cutscene: bool = False,
    ) -> None:
        if not self.in_run or self.closed:
            return
        # Cancel any still-sleeping STATE_SYNC tail from the previous roll so fast rolls never block!
        if self._state_sync_task is not None and not self._state_sync_task.done():
            self._state_sync_task.cancel()

        if empty_cutscene:
            if self._door_precommitted:
                # Door roll button already consumed our pre-committed ROLL_COMMIT synchronously
                # inside its own click handler -> fire_roll() has already fired!
                self._door_precommitted = False
                self._record("终局大门已预放行，正在播放通关过场动画", "roll")
                return
            # Fallback if entered state_door without shop barrier: first reply clears the
            # swallowed barrier on battle obj_rollbutton, then pre-arm for the door button's next tap.
            await self._sleep(0.05)
            if not self.in_run or self.closed:
                return
            await self._send({"type": "ROLL_COMMIT", "dice": [], "owner": "guest"})
            await self._sleep(0.25)
            if not self.in_run or self.closed:
                return
            await self._send({"type": "ROLL_COMMIT", "dice": [], "owner": "guest"})
            self._door_precommitted = True
            self._record("已为过场大门预放行，再次点击即可开启通关动画", "roll")
            return
        else:
            self._door_precommitted = False
            await self._sleep(0.25)
            if not self.in_run or self.closed:
                return
            dice_payload = self._draw_and_select_dice(host_dice=host_dice, boss_ide=boss_ide, host_rings=host_rings)
            self.rolls_in_round += 1
            self.current_rolls = max(0, self.current_rolls - 1)
            await self._send({"type": "ROLL_COMMIT", "dice": dice_payload, "owner": "guest"})
            await self._send({"type": "BARRIER_READY", "id": "roll"})
            parts = []
            for d in dice_payload:
                en = ENCHANT_CN_NAMES.get(d.get("enchant_ide", "none"), "")
                parts.append(f"{d['ide']}({en})" if en else d["ide"])
            self._record(f"配合你本轮投出 {len(dice_payload)} 颗：{'、'.join(parts)}", "roll")

        # Run STATE_SYNC tail asynchronously without blocking subsequent ROLL_COMMITs!
        t = asyncio.create_task(self._send_state_sync_tail(fast_cutscene=empty_cutscene))
        self._state_sync_task = t
        self._tasks.add(t)
        t.add_done_callback(self._tasks.discard)

    async def _handle_shop_barrier(self, static_shop: bool = False, flor_local_level: int = 0) -> None:
        if not self.in_run:
            return
        self.rolls_in_round = 0
        await self._sleep(0.30)
        if not self.in_run or self.closed:
            return
        is_f3_finale = (self.flor == 3 and flor_local_level >= 6)
        if not is_f3_finale:
            spent = self._shop_decide_and_buy(static_shop=static_shop)
            # Rebuild draw pile AFTER shop changes so newly bought dice enter immediately & pruned dice are gone
            self._refill_draw_pile()
            if spent > 0:
                await self._send(
                    {
                        "type": "SPEND",
                        "cubes_d": 0,
                        "score_d": "0",
                        "pips_d": f"-{int(round(spent))}",
                    }
                )
                await self._sleep(0.15)
        else:
            self._record("进入第3层终局过场阶段，保持静默配合", "run")

        await self._send({"type": "BARRIER_READY", "id": "shop"})

        if is_f3_finale:
            # F3 L6 shop -> state_door (victory door cutscene):
            # 1) Do NOT advertise ROLLS=5 into the victory door cutscene.
            # 2) Immediately pre-send ROLL_COMMIT {dice: []} so host's peer_roll_committed
            #    is ALREADY true when the user taps the door obj_rollbutton (door=true).
            #    This lets door obj_rollbutton consume the barrier synchronously inside its
            #    own click handler before the offscreen battle obj_rollbutton (door=false)
            #    can steal it on the next frame!
            self._rolls_advertised = True
            self._door_precommitted = True
            await self._send({"type": "ROLL_COMMIT", "dice": [], "owner": "guest"})
            self._record("已预放行终局大门（点击投掷即可直接触发通关动画）", "run")
            self._save_state()
            return

        # Advance expected next global level for native set_rolls() and advertise ONCE (no double-echo!)
        self.level += 1
        self.rolls_base = self.calc_round_rolls(self.level)
        self.current_rolls = self.rolls_base
        self._rolls_advertised = True
        self._save_state()
        await self._sleep(0.45)
        if self.in_run and not self.closed:
            await self._send({"type": "ROLLS", "rolls": self.rolls_base})

    async def _follow_map_vote(self, vote: str) -> None:
        await self._sleep(0.25)
        if not self.in_run or self.closed:
            return
        await self._send({"type": "MAP_VOTE", "vote": vote})
        self._record(f"路线投票：顺从跟随你选择了 [{vote}]", "vote")

    async def _follow_board_pick(self, pos: object, branch: object) -> None:
        await self._sleep(0.25)
        if not self.in_run or self.closed:
            return
        await self._send({"type": "BOARD_PICK", "pos": pos, "branch": branch, "role": "guest"})
        self._record(f"地图选路：顺从跟随你前往节点 ({pos}, {branch})", "vote")
