"""
End-to-end automated tests for Cloud Relay + Upgraded Carry Bot + Multiplexed Web Console.
Covers real Android GML wire contracts, Carry AI synergy/shop/starter kits, and HTTP auth/security.
"""

from __future__ import annotations

import asyncio
import json
import struct
import tempfile
from pathlib import Path

import bot_engine
import server
import web_console

BANNED_DICE = {"multidiv", "mega", "bottle", "eveninverse", "oddinverse", "decimal", "cosmos", "ascendant"}
BANNED_ENCHANTS = {"loyalty", "laconism", "perennial"}


async def send_msg(w: asyncio.StreamWriter, obj: dict) -> None:
    raw = json.dumps(obj, separators=(",", ":")).encode("utf-8")
    w.write(struct.pack("<I", len(raw)) + raw)
    await w.drain()


async def recv_msg(r: asyncio.StreamReader, timeout: float = 3.0) -> dict:
    hdr = await asyncio.wait_for(r.readexactly(4), timeout=timeout)
    (ln,) = struct.unpack("<I", hdr)
    body = await asyncio.wait_for(r.readexactly(ln), timeout=timeout)
    return json.loads(body.decode("utf-8"))


async def wait_for_type(r: asyncio.StreamReader, want: str, timeout: float = 3.0) -> tuple[dict, list[dict]]:
    seen = []
    deadline = asyncio.get_event_loop().time() + timeout
    while True:
        rem = deadline - asyncio.get_event_loop().time()
        if rem <= 0:
            raise TimeoutError(f"timed out waiting for {want}; seen={[m.get('type') for m in seen]}")
        m = await recv_msg(r, timeout=rem)
        seen.append(m)
        if m.get("type") == want:
            return m, seen


async def http_req(port: int, method: str, path: str, headers: dict | None = None, body: str = "") -> tuple[int, bytes]:
    r, w = await asyncio.open_connection("127.0.0.1", port)
    hdrs = {"Host": f"127.0.0.1:{port}"}
    if headers:
        hdrs.update(headers)
    body_b = body.encode("utf-8")
    if body_b:
        hdrs.setdefault("Content-Length", str(len(body_b)))
    lines = [f"{method} {path} HTTP/1.1"] + [f"{k}: {v}" for k, v in hdrs.items()]
    raw = ("\r\n".join(lines) + "\r\n\r\n").encode("utf-8") + body_b
    w.write(raw)
    await w.drain()
    resp = await asyncio.wait_for(r.read(), timeout=3.0)
    w.close()
    head, _, payload = resp.partition(b"\r\n\r\n")
    status_code = int(head.split(b" ", 2)[1])
    return status_code, payload


async def test_carry_ai_unit() -> None:
    """Verify full starter kits, zero toxic/fake purchases, synergy hand solver, and native rolls."""
    cat = bot_engine.get_catalog()
    expected_kit_sizes = {
        "pink": 15, "cyan": 12, "purple": 12, "black": 15,
        "static": 15, "hollow": 25, "binary": 16, "green": 30,
    }
    for char_ide, want_n in expected_kit_sizes.items():
        bot = bot_engine.CoopBotSession("UNIT01", lambda m: asyncio.sleep(0), fast_mode=True)
        bot._init_run(seed=101, host_ide="white", guest_ide=char_ide, difficulty=0, run_id=f"unit_{char_ide}")
        assert len(bot.deck) == want_n, f"{char_ide} kit expected {want_n}, got {len(bot.deck)}"
        if char_ide == "hollow":
            assert sum(1 for d in bot.deck if d.ide == "glass") == 3

    # D2 adds 2 gray dice
    bot_d2 = bot_engine.CoopBotSession("UNIT02", lambda m: asyncio.sleep(0), fast_mode=True)
    bot_d2._init_run(seed=202, host_ide="white", guest_ide="pink", difficulty=2, run_id="unit_d2")
    assert len(bot_d2.deck) == 17 and sum(1 for d in bot_d2.deck if d.ide == "gray") == 2

    # Native set_rolls() check: cyan(8) L1->6, L2->7, L3 D0->8, L3 D1->7; yellow(1) L3 D1->1
    bot_r = bot_engine.CoopBotSession("UNIT03", lambda m: asyncio.sleep(0), fast_mode=True)
    bot_r._init_run(seed=303, host_ide="yellow", guest_ide="cyan", difficulty=1, run_id="unit_rolls")
    assert bot_r.calc_round_rolls(1) == 6
    assert bot_r.calc_round_rolls(2) == 7
    assert bot_r.calc_round_rolls(3) == 7
    bot_r.difficulty = 0
    assert bot_r.calc_round_rolls(3) == 8

    # Shop distribution check across 60 simulated shops: ZERO banned dice, ZERO banned enchants, ZERO fake levels!
    bot_s = bot_engine.CoopBotSession("UNIT04", lambda m: asyncio.sleep(0), fast_mode=True)
    bot_s.strategy = "carry"
    bot_s._init_run(seed=404, host_ide="white", guest_ide="pink", difficulty=3, run_id="unit_shop")
    bought_mults = 0
    for step in range(1, 16):
        bot_s.flor = 1 + (step - 1) // 5
        bot_s.level = step
        bot_s.shared_pips_est = 3000.0
        bot_s._shop_decide_and_buy(static_shop=False)
    for d in bot_s.deck:
        assert d.ide not in BANNED_DICE, f"Bought banned die: {d.ide}"
        assert d.enchant_ide not in BANNED_ENCHANTS, f"Applied banned enchant: {d.enchant_ide}"
        assert d.level == 0, f"Unexpected fake generic level upgrade on {d.ide}: +{d.level}"
        if d.enchant_ide == "echo":
            assert d.ide in bot_engine.ECHO_TARGET_DICE, f"Wasted echo on non-mid die {d.ide}"
        if d.ide in bot_engine.MULTIPLIER_PROFILES:
            bought_mults += 1
    assert bought_mults >= 3, f"Carry bot should accumulate real multipliers, got {bought_mults}"

    # Synergy hand check 1: host=binary rolling pure odd -> Bot picks odd dice over even dice
    bot_syn = bot_engine.CoopBotSession("UNIT05", lambda m: asyncio.sleep(0), fast_mode=True)
    bot_syn._init_run(seed=505, host_ide="binary", guest_ide="binary", difficulty=0, run_id="unit_syn1")
    bot_syn.handsize = 3
    bot_syn.diceperturn = 6
    bot_syn.deck = [
        bot_engine.BotDeckDie("odd"), bot_engine.BotDeckDie("odd"), bot_engine.BotDeckDie("odd"),
        bot_engine.BotDeckDie("even"), bot_engine.BotDeckDie("even"), bot_engine.BotDeckDie("even"),
    ]
    bot_syn._refill_draw_pile()
    chosen_odd = bot_syn._draw_and_select_dice(
        host_dice=[{"ide": "odd", "enchant_ide": "none"}, {"ide": "odd", "enchant_ide": "none"}],
        boss_ide="",
    )
    assert all(d["ide"] == "odd" for d in chosen_odd), f"Expected odd synergy for binary host, got {chosen_odd}"

    # Synergy hand check 2: host commits d100 -> Bot prioritizes diamond & glass multipliers over flat d10
    bot_syn2 = bot_engine.CoopBotSession("UNIT06", lambda m: asyncio.sleep(0), fast_mode=True)
    bot_syn2._init_run(seed=606, host_ide="white", guest_ide="pink", difficulty=0, run_id="unit_syn2")
    bot_syn2.handsize = 2
    bot_syn2.diceperturn = 5
    bot_syn2.deck = [
        bot_engine.BotDeckDie("diamond"),
        bot_engine.BotDeckDie("glass"),
        bot_engine.BotDeckDie("d10"),
        bot_engine.BotDeckDie("d8"),
        bot_engine.BotDeckDie("d6"),
    ]
    bot_syn2._refill_draw_pile()
    chosen_mult = bot_syn2._draw_and_select_dice(
        host_dice=[{"ide": "d100", "enchant_ide": "wealth"}],
        boss_ide="",
    )
    chosen_ides = {d["ide"] for d in chosen_mult}
    assert chosen_ides == {"diamond", "glass"}, f"Expected diamond+glass to multiply host d100, got {chosen_ides}"
    print("[PASS] Unit: Full kits, zero toxic dice/enchants/fake levels, native rolls, and synergy hand solver")


async def run_tests() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        bot_engine.SAVES_DIR = Path(tmp) / "saves"
        bot_engine.CONFIG_PATH = Path(tmp) / "bot_config.json"
        server.BOT_FAST_MODE = True
        server._web_handler = web_console.create_web_handler(
            lambda: server.rooms,
            server.dismiss_bot_from_room,
            web_token="246810",
        )

        await test_carry_ai_unit()

        srv = await asyncio.start_server(server.handle_client, "127.0.0.1", 0)
        port = srv.sockets[0].getsockname()[1]
        print(f"[TEST] Server started on 127.0.0.1:{port}")

        try:
            # --- Test 1: Public Relay human-to-human + guest disconnect keeps lobby room open ---
            hr, hw = await asyncio.open_connection("127.0.0.1", port)
            await send_msg(hw, {"type": "HELLO", "proto": 1, "mod": "0.34.0", "mode": "create", "code": ""})
            rm = await recv_msg(hr)
            assert rm["type"] == "ROOM" and rm["role"] == "host"
            code = rm["code"]

            await send_msg(hw, {"type": "PING", "t": 123})
            pong = await recv_msg(hr)
            assert pong["type"] == "PONG" and pong["t"] == 123

            gr, gw = await asyncio.open_connection("127.0.0.1", port)
            await send_msg(gw, {"type": "HELLO", "proto": 1, "mod": "0.34.0", "mode": "list", "code": ""})
            await send_msg(gw, {"type": "LIST_REQUEST"})
            lb = await recv_msg(gr)
            assert code in lb["codes"]

            await send_msg(gw, {"type": "JOIN", "code": code})
            grm = await recv_msg(gr)
            assert grm["type"] == "ROOM" and grm["role"] == "guest"
            pj = await recv_msg(hr)
            assert pj["type"] == "PEER_JOINED" and pj["is_bot"] is False

            gw.close()
            pl = await recv_msg(hr)
            assert pl["type"] == "PEER_LEFT"
            assert code in server.rooms and server.rooms[code].is_open
            hw.close()
            await asyncio.sleep(0.05)
            print("[PASS] Test 1: Human relay, browse/join, and guest-leave keeps room open")

            # --- Test 2: Real Android GML contract (create_bot, ROLL_COMMIT, native ROLLS, shop barrier) ---
            hr, hw = await asyncio.open_connection("127.0.0.1", port)
            await send_msg(hw, {"type": "HELLO", "proto": 1, "mod": "0.34.0", "mode": "create_bot"})
            rm = await recv_msg(hr)
            assert rm["type"] == "ROOM" and rm["role"] == "host"
            bot_room_code = rm["code"]
            pj = await recv_msg(hr)
            assert pj["type"] == "PEER_JOINED" and pj["is_bot"] is True

            await send_msg(hw, {"type": "CHAR_PICK", "ide": "yellow"})
            cp, _ = await wait_for_type(hr, "CHAR_PICK")
            if cp["ide"] != "cyan":
                cp, _ = await wait_for_type(hr, "CHAR_PICK")
            assert cp["ide"] == "cyan"

            await send_msg(hw, {"type": "READY", "state": True})
            rd, _ = await wait_for_type(hr, "READY")
            assert rd["state"] is True

            run_id = "test_android_contract_01"
            await send_msg(hw, {
                "type": "RUN_START",
                "seed": 424242,
                "host_ide": "yellow",
                "guest_ide": "cyan",
                "difficulty": 0,
                "run_id": run_id,
            })
            # Native level 1 for cyan (8 - 2 = 6)!
            rolls_msg, _ = await wait_for_type(hr, "ROLLS")
            assert rolls_msg["rolls"] == 6, f"Expected native L1 cyan rolls=6, got {rolls_msg['rolls']}"

            # Convergent rolls averaging: host (1) + bot (6) -> 3; bot adopts 3 without re-echoing 6
            await send_msg(hw, {"type": "ROLLS", "rolls": 3})
            await asyncio.sleep(0.05)
            assert server.rooms[bot_room_code].bot.current_rolls == 3

            # REAL Android roll trigger: ONLY sends ROLL_COMMIT (with flor/level/dice)
            await send_msg(hw, {
                "type": "ROLL_COMMIT",
                "dice": [{"ide": "d4", "level": 0, "enchant_ide": "none"}],
                "owner": "host",
                "flor": 1,
                "level": 1,
            })
            rc, _ = await wait_for_type(hr, "ROLL_COMMIT")
            assert len(rc["dice"]) >= 1
            s1, _ = await wait_for_type(hr, "STATE_SYNC")
            assert s1["scoring"] is True
            s2, _ = await wait_for_type(hr, "STATE_SYNC")
            assert s2["scoring"] is False

            # Shop barrier with independent growth: Bot NEVER drains host's shared pips (0 SPEND!),
            # yet ALWAYS upgrades its deck every shop visit!
            deck_before = [d.to_wire() for d in server.rooms[bot_room_code].bot.deck]
            await send_msg(hw, {"type": "BARRIER_READY", "id": "shop", "pips": "10", "flor": 1, "level": 1, "static_shop": False})
            sb, seen_low = await wait_for_type(hr, "BARRIER_READY")
            assert sb["id"] == "shop"
            assert not any(m.get("type") == "SPEND" for m in seen_low), "Independent bot must never drain host pips!"
            deck_after = [d.to_wire() for d in server.rooms[bot_room_code].bot.deck]
            assert deck_after != deck_before, "Bot must grow its deck even when host has low pips!"
            r_next, _ = await wait_for_type(hr, "ROLLS")
            assert r_next["rolls"] == 7, f"Expected native L2 cyan rolls=7, got {r_next['rolls']}"
            # Host echoes averaged L2 rolls=4 -> bot MUST NOT echo 7 again!
            await send_msg(hw, {"type": "ROLLS", "rolls": 4})
            await asyncio.sleep(0.05)
            assert server.rooms[bot_room_code].bot.current_rolls == 4

            # Second shop visit also grows independently with 0 host SPEND
            await send_msg(hw, {"type": "BARRIER_READY", "id": "shop", "pips": "800", "flor": 1, "level": 2, "static_shop": False})
            sb2, seen_high = await wait_for_type(hr, "BARRIER_READY")
            assert sb2["id"] == "shop"
            assert not any(m.get("type") == "SPEND" for m in seen_high)
            assert server.rooms[bot_room_code].bot.snapshot()["mult_count"] >= 1

            # --- Regression: F3 L21 finale cutscene (flor=3, flor_local_level=6, rapid back-to-back empty ROLL_COMMIT) ---
            await send_msg(hw, {"type": "BARRIER_READY", "id": "shop", "pips": "0", "flor": 3, "level": 21, "flor_local_level": 6, "static_shop": False})
            sb3, _ = await wait_for_type(hr, "BARRIER_READY")
            assert sb3["id"] == "shop"
            # F3 L6 shop -> state_door: bot must IMMEDIATELY pre-send empty ROLL_COMMIT so the
            # door obj_rollbutton (door=true) fires synchronously on first tap without battle button stealing it!
            rc_pre, _ = await wait_for_type(hr, "ROLL_COMMIT")
            assert rc_pre["dice"] == [], f"F3 L6 door pre-commit must have empty dice, got {rc_pre['dice']}"
            # Host taps door button -> sends empty ROLL_COMMIT -> bot consumes _door_precommitted silently (no duplicate!)
            await send_msg(hw, {"type": "ROLL_COMMIT", "dice": [], "owner": "host", "flor": 3, "level": 21})
            await asyncio.sleep(0.05)
            # Fallback: if a second empty ROLL_COMMIT arrives without pre-commit, bot sends clear + pre-arm
            await send_msg(hw, {"type": "ROLL_COMMIT", "dice": [], "owner": "host", "flor": 3, "level": 21})
            rc_c1, _ = await wait_for_type(hr, "ROLL_COMMIT")
            rc_c2, _ = await wait_for_type(hr, "ROLL_COMMIT")
            assert rc_c1["dice"] == [] and rc_c2["dice"] == [], "Fallback cutscene pre-arm must send empty dice"

            # --- Test 3: Multiplexed HTTP on SAME port (auth, 401/409/400/413) ---
            sc, html_b = await http_req(port, "GET", "/")
            assert sc == 200 and b"<!DOCTYPE html>" in html_b

            sc_unauth, _ = await http_req(port, "GET", "/api/status")
            assert sc_unauth == 401

            sc_ok, body_ok = await http_req(port, "GET", "/api/status", {"X-Bot-Token": "246810"})
            assert sc_ok == 200
            st = json.loads(body_ok.decode("utf-8"))
            assert len(st["active_bots"]) == 1 and st["active_bots"][0]["room_code"] == bot_room_code

            sc_409, _ = await http_req(
                port, "POST", "/api/dismiss_bot",
                {"X-Bot-Token": "246810"},
                json.dumps({"room_code": bot_room_code}),
            )
            assert sc_409 == 409

            sc_400, _ = await http_req(
                port, "POST", "/api/delete_save",
                {"X-Bot-Token": "246810"},
                json.dumps({"run_id": "<script>alert(1)</script>"}),
            )
            assert sc_400 == 400

            sc_413, _ = await http_req(
                port, "POST", "/api/config",
                {"X-Bot-Token": "246810", "Content-Length": "999999"},
                "",
            )
            assert sc_413 == 413

            await send_msg(hw, {"type": "GAME_OVER", "winmode": True})
            await asyncio.sleep(0.05)
            assert not (bot_engine.SAVES_DIR / f"{run_id}.json").exists()
            hw.close()
            await asyncio.sleep(0.05)
            print("[PASS] Test 2 & 3: Real Android contract, native rolls, carry shop, and HTTP auth/security")

            print("ALL TESTS PASSED!")
        finally:
            srv.close()
            await srv.wait_closed()


if __name__ == "__main__":
    asyncio.run(run_tests())
