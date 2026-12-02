"""
Zero-dependency asyncio HTTP server for the Cloud Bot Web Tactical Console.
Runs inside the same event loop as relay/server.py (adds ~2 MB RAM).
"""

from __future__ import annotations

import asyncio
import hmac
import json
import logging
import os
import secrets
from pathlib import Path
from typing import Callable

from bot_engine import (
    CHAR_CN_NAMES,
    CHAR_TRAITS,
    STRATEGY_PRESETS,
    delete_saved_run,
    list_saved_runs,
    load_bot_config,
    save_bot_config,
    validate_run_id,
)

log = logging.getLogger("web_console")

BASE_DIR = Path(__file__).resolve().parent
WEB_HTML_PATH = BASE_DIR / "web_ui.html"
PIN_PATH = BASE_DIR / "web_pin.txt"
PUBLIC_RELAY_ADDR = os.environ.get("PUBLIC_RELAY_ADDR", "127.0.0.1:7777")
MAX_HTTP_HEADER = 16384
MAX_HTTP_BODY = 65536
WRITE_TIMEOUT = 5.0


def load_or_create_web_token() -> str:
    env_tok = os.environ.get("WEB_TOKEN", "").strip()
    if env_tok:
        return env_tok
    if PIN_PATH.exists():
        try:
            tok = PIN_PATH.read_text(encoding="utf-8").strip()
            if tok:
                return tok
        except Exception:
            pass
    tok = "".join(str(secrets.randbelow(10)) for _ in range(6))
    try:
        PIN_PATH.write_text(tok + "\n", encoding="utf-8")
        try:
            os.chmod(PIN_PATH, 0o600)
        except Exception:
            pass
    except Exception as e:
        log.warning("failed to persist web_pin.txt: %s", e)
    return tok


async def _send_http(
    writer: asyncio.StreamWriter,
    status: str,
    content_type: str,
    body: bytes,
) -> None:
    hdr = (
        f"HTTP/1.1 {status}\r\n"
        f"Content-Type: {content_type}\r\n"
        f"Content-Length: {len(body)}\r\n"
        f"Cache-Control: no-store\r\n"
        f"X-Content-Type-Options: nosniff\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("ascii")
    writer.write(hdr + body)
    await asyncio.wait_for(writer.drain(), timeout=WRITE_TIMEOUT)


async def _send_json(writer: asyncio.StreamWriter, status: str, obj: dict) -> None:
    await _send_http(
        writer,
        status,
        "application/json; charset=utf-8",
        json.dumps(obj, ensure_ascii=False).encode("utf-8"),
    )


def create_web_handler(
    get_rooms: Callable[[], dict],
    dismiss_bot_fn: Callable[[str], asyncio.Future | asyncio.Task | object],
    web_token: str | None = None,
):
    expected_token = web_token if web_token is not None else load_or_create_web_token()
    log.info("web tactical console access PIN active (len=%d)", len(expected_token))

    async def handle_http(
        reader: asyncio.StreamReader,
        writer: asyncio.StreamWriter,
        prefix: bytes = b"",
    ) -> None:
        try:
            try:
                raw_tail = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), timeout=5.0)
            except asyncio.LimitOverrunError:
                await _send_json(writer, "431 Request Header Fields Too Large", {"ok": False, "error": "请求头过大"})
                return
            except Exception:
                return

            raw_hdr = prefix + raw_tail
            if len(raw_hdr) > MAX_HTTP_HEADER:
                await _send_json(writer, "431 Request Header Fields Too Large", {"ok": False, "error": "请求头过大"})
                return

            lines = raw_hdr.decode("utf-8", errors="replace").split("\r\n")
            req_parts = lines[0].split(" ")
            if len(req_parts) != 3 or not req_parts[2].startswith("HTTP/"):
                await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的 HTTP 请求"})
                return

            method = req_parts[0].upper()
            path = req_parts[1].split("?", 1)[0]

            headers: dict[str, str] = {}
            content_len: int | None = None
            for ln in lines[1:]:
                if not ln:
                    continue
                if ":" not in ln:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的请求头"})
                    return
                k, v = ln.split(":", 1)
                kl = k.strip().lower()
                vs = v.strip()
                if kl == "transfer-encoding":
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "不支持的传输编码"})
                    return
                if kl == "content-length":
                    if content_len is not None:
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "重复的 Content-Length"})
                        return
                    try:
                        parsed_cl = int(vs)
                    except ValueError:
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的 Content-Length"})
                        return
                    if parsed_cl < 0:
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的 Content-Length"})
                        return
                    if parsed_cl > MAX_HTTP_BODY:
                        await _send_json(writer, "413 Payload Too Large", {"ok": False, "error": "请求体过大"})
                        return
                    content_len = parsed_cl
                else:
                    headers[kl] = vs

            body_bytes = b""
            if content_len and content_len > 0:
                try:
                    body_bytes = await asyncio.wait_for(reader.readexactly(content_len), timeout=5.0)
                except Exception:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "请求体读取不完整"})
                    return

            # Static HTML page is public (only renders PIN prompt until authenticated)
            if method == "GET" and (path == "/" or path == "/index.html"):
                html = WEB_HTML_PATH.read_bytes()
                await _send_http(writer, "200 OK", "text/html; charset=utf-8", html)
                return

            # All /api/* endpoints require valid access token
            if path.startswith("/api/"):
                supplied = headers.get("x-bot-token", "")
                if not expected_token or not hmac.compare_digest(supplied, expected_token):
                    await _send_json(writer, "401 Unauthorized", {"ok": False, "error": "需要访问口令", "auth_required": True})
                    return

            if method == "GET" and path == "/api/status":
                rooms = get_rooms()
                active_bots = []
                human_rooms = 0
                for r in rooms.values():
                    if r.bot is not None:
                        active_bots.append(r.bot.snapshot())
                    else:
                        human_rooms += 1

                payload = {
                    "ok": True,
                    "relay_addr": PUBLIC_RELAY_ADDR,
                    "config": load_bot_config(),
                    "active_bot": active_bots[0] if active_bots else None,
                    "active_bots": active_bots,
                    "human_rooms": human_rooms,
                    "strategies": {
                        k: {"label": v["label"], "desc": v["desc"]}
                        for k, v in STRATEGY_PRESETS.items()
                    },
                    "chars": [
                        {"ide": ide, "cn": cn, "trait": CHAR_TRAITS.get(ide, "")}
                        for ide, cn in CHAR_CN_NAMES.items()
                    ],
                    "saves": list_saved_runs(),
                }
                await _send_json(writer, "200 OK", payload)
                return

            if method == "POST" and path == "/api/config":
                try:
                    patch = json.loads(body_bytes.decode("utf-8") or "{}")
                except Exception:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "JSON 格式错误"})
                    return
                if not isinstance(patch, dict):
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "请求体必须为 JSON 对象"})
                    return

                cfg = load_bot_config()
                if "strategy" in patch:
                    if patch["strategy"] not in STRATEGY_PRESETS:
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的策略选项"})
                        return
                    cfg["strategy"] = patch["strategy"]
                if "preferred_char" in patch:
                    pc = patch["preferred_char"]
                    if pc != "auto" and pc not in CHAR_CN_NAMES:
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的角色选项"})
                        return
                    cfg["preferred_char"] = pc
                if "pause_spending" in patch:
                    if not isinstance(patch["pause_spending"], bool):
                        await _send_json(writer, "400 Bad Request", {"ok": False, "error": "pause_spending 必须为布尔值"})
                        return
                    cfg["pause_spending"] = patch["pause_spending"]

                saved, write_ok = save_bot_config(cfg)
                if not write_ok:
                    await _send_json(writer, "500 Internal Server Error", {"ok": False, "error": "保存配置失败"})
                    return

                target_room = patch.get("room_code")
                if isinstance(target_room, str) and target_room.strip():
                    rc = target_room.strip().upper()
                    r = get_rooms().get(rc)
                    if r is not None and r.bot is not None:
                        r.bot.apply_live_config(saved)
                else:
                    for r in get_rooms().values():
                        if r.bot is not None:
                            r.bot.apply_live_config(saved)

                await _send_json(writer, "200 OK", {"ok": True, "config": saved})
                return

            if method == "POST" and path == "/api/dismiss_bot":
                try:
                    req = json.loads(body_bytes.decode("utf-8") or "{}")
                except Exception:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "JSON 格式错误"})
                    return
                if not isinstance(req, dict):
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "请求体必须为 JSON 对象"})
                    return
                code = str(req.get("room_code", "")).strip().upper()
                if not code:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "缺少房间码"})
                    return
                res = await dismiss_bot_fn(code)
                if isinstance(res, tuple):
                    ok, reason = res
                else:
                    ok, reason = bool(res), ("ok" if res else "not_found")
                if not ok and reason == "in_run":
                    await _send_json(writer, "409 Conflict", {"ok": False, "error": "对局进行中，无法请离机器人"})
                    return
                if not ok:
                    await _send_json(writer, "404 Not Found", {"ok": False, "error": "该房间当前没有在线机器人"})
                    return
                await _send_json(writer, "200 OK", {"ok": True})
                return

            if method == "POST" and path == "/api/delete_save":
                try:
                    req = json.loads(body_bytes.decode("utf-8") or "{}")
                except Exception:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "JSON 格式错误"})
                    return
                if not isinstance(req, dict):
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "请求体必须为 JSON 对象"})
                    return
                rid = validate_run_id(str(req.get("run_id", "")))
                if not rid:
                    await _send_json(writer, "400 Bad Request", {"ok": False, "error": "无效的存档标识"})
                    return
                ok = delete_saved_run(rid)
                if not ok:
                    await _send_json(writer, "404 Not Found", {"ok": False, "error": "存档不存在或已删除"})
                    return
                await _send_json(writer, "200 OK", {"ok": True})
                return

            await _send_json(writer, "404 Not Found", {"ok": False, "error": "接口不存在"})
        except Exception as e:
            log.warning("web_console error: %s", e)
            try:
                await _send_json(writer, "500 Internal Server Error", {"ok": False, "error": "服务器内部错误"})
            except Exception:
                pass
        finally:
            try:
                writer.close()
            except Exception:
                pass

    return handle_http
