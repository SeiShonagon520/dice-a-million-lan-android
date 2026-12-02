"""
Multidice Cloud Relay + Integrated Smart Co-op Bot Server.

TCP, length-prefixed frames: 4-byte little-endian uint32 length + UTF-8 JSON payload.

Service messages (client <-> relay):
  -> {"type":"HELLO","proto":1,"mod":"<ver>","mode":"create"|"join"|"list","code":"ABC123"?}
  <- {"type":"ROOM","code":"ABC123","role":"host"|"guest"}
  <- {"type":"PEER_JOINED","is_bot":false|true}  # to host when human guest or bot arrives
  <- {"type":"PEER_LEFT"}                         # peer dropped or bot dismissed
  <- {"type":"ERROR","msg":"..."}

Bot control messages (host -> relay):
  -> {"type":"SUMMON_BOT"}                        # attach smart cloud bot as guest
  -> {"type":"DISMISS_BOT"}                       # remove bot from lobby, reopen room

Browse flow (mode=list):
  -> HELLO mode=list          — keep socket, no room yet
  -> LIST_REQUEST             — ask for open lobbies
  <- LOBBIES {codes:[...]}    — list of rooms with no guest and no bot
  -> JOIN {code}              — promote to guest of that room
  <- ROOM + PEER_JOINED        — same as a normal mode=join connection

After pairing with a human peer, any game frame is forwarded verbatim to the peer.
After summoning the cloud bot, game frames from host are handled directly by CoopBotSession.
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import secrets
import string
import struct
import time
from dataclasses import dataclass

from bot_engine import CoopBotSession, get_catalog
from web_console import create_web_handler

HOST = os.environ.get("RELAY_HOST", "0.0.0.0")
PORT = int(os.environ.get("RELAY_PORT", "7777"))
WEB_PORT = int(os.environ.get("WEB_PORT", "8080"))
PROTO = 1
MAX_FRAME = 1 << 16  # 64 KiB is plenty for this game
ROOM_CODE_LEN = 6
ROOM_CODE_ALPHABET = string.ascii_uppercase.replace("O", "").replace("I", "") + "23456789"
HELLO_TIMEOUT = 10.0
IDLE_TIMEOUT = 1800.0  # drop silent sockets after 30m so leaked rooms reap themselves
WRITE_TIMEOUT = 5.0
MAX_ROOMS = 64
MAX_CONNS = 200
MAX_LOBBY_LIST = 50
SESSION_LOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sessions.log")
BOT_FAST_MODE = os.environ.get("BOT_FAST_MODE", "0") == "1"

log = logging.getLogger("relay")


def write_session_line(client: "Client", text: str) -> None:
    """Append a line to the shared session log, tagged with room + role + addr."""
    room_code = client.room.code if client.room else "-"
    role = client.role or "?"
    ts = time.strftime("%Y-%m-%d %H:%M:%S")
    line = f"[{ts}] room={room_code} role={role} addr={client.addr}: {text}\n"
    try:
        with open(SESSION_LOG, "a", encoding="utf-8") as f:
            f.write(line)
    except Exception as e:
        log.warning("session log write failed: %s", e)


@dataclass
class Client:
    writer: asyncio.StreamWriter
    addr: str
    room: "Room | None" = None
    role: str = ""  # "host" or "guest"


@dataclass
class Room:
    code: str
    host: Client
    guest: Client | None = None
    bot: CoopBotSession | None = None

    @property
    def is_open(self) -> bool:
        return self.guest is None and self.bot is None


rooms: dict[str, Room] = {}
_active_conns: int = 0
_web_handler = None
HTTP_PREFIXES = (b"GET ", b"POST", b"HEAD", b"OPTI", b"PUT ", b"DELE")


def new_code() -> str:
    while True:
        c = "".join(secrets.choice(ROOM_CODE_ALPHABET) for _ in range(ROOM_CODE_LEN))
        if c not in rooms:
            return c


async def read_frame(reader: asyncio.StreamReader) -> bytes:
    hdr = await reader.readexactly(4)
    (ln,) = struct.unpack("<I", hdr)
    if ln == 0 or ln > MAX_FRAME:
        raise ValueError(f"bad frame length {ln}")
    return await reader.readexactly(ln)


def pack_frame(payload: bytes) -> bytes:
    return struct.pack("<I", len(payload)) + payload


async def send_json(w: asyncio.StreamWriter, obj: dict) -> None:
    data = json.dumps(obj, separators=(",", ":")).encode("utf-8")
    w.write(pack_frame(data))
    await asyncio.wait_for(w.drain(), timeout=WRITE_TIMEOUT)


async def send_error(w: asyncio.StreamWriter, msg: str) -> None:
    try:
        await send_json(w, {"type": "ERROR", "msg": msg})
    except Exception:
        pass


def peer_of(room: Room, c: Client) -> Client | None:
    return room.guest if c is room.host else room.host


async def attach_bot_to_room(room: Room) -> bool:
    if not room.is_open:
        return False
    host_w = room.host.writer

    async def _send_bot_to_host(payload: dict, _w=host_w) -> None:
        await send_json(_w, payload)

    bot = CoopBotSession(
        room_code=room.code,
        send_to_host=_send_bot_to_host,
        fast_mode=BOT_FAST_MODE,
    )
    room.bot = bot
    await send_json(host_w, {"type": "PEER_JOINED", "is_bot": True})
    log.info("room %s attached cloud bot", room.code)
    asyncio.create_task(bot.on_joined())
    return True


async def dismiss_bot_from_room(code: str, allow_in_run: bool = False) -> tuple[bool, str]:
    room = rooms.get(code)
    if room is None or room.bot is None:
        return False, "not_found"
    if room.bot.in_run and not allow_in_run:
        return False, "in_run"
    await room.bot.close()
    room.bot = None
    try:
        await send_json(room.host.writer, {"type": "PEER_LEFT"})
    except Exception:
        pass
    log.info("room %s dismissed cloud bot", room.code)
    return True, "ok"


async def close_room(room: Room, reason: str) -> None:
    log.info("room %s closed: %s", room.code, reason)
    rooms.pop(room.code, None)
    if room.bot is not None:
        try:
            await room.bot.close()
        except Exception:
            pass
        room.bot = None
    for c in (room.host, room.guest):
        if c is None:
            continue
        try:
            c.writer.close()
        except Exception:
            pass


async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    global _active_conns
    if _active_conns >= MAX_CONNS:
        try:
            writer.close()
        except Exception:
            pass
        return
    _active_conns += 1
    peer = writer.get_extra_info("peername")
    addr = f"{peer[0]}:{peer[1]}" if peer else "?"
    client = Client(writer=writer, addr=addr)
    is_http = False

    try:
        try:
            hdr = await asyncio.wait_for(reader.readexactly(4), timeout=HELLO_TIMEOUT)
        except asyncio.TimeoutError:
            await send_error(writer, "HELLO timeout")
            return

        # Auto-detect HTTP on the same port (7777) so Web Console needs no extra firewall port!
        if hdr in HTTP_PREFIXES and _web_handler is not None:
            is_http = True
            await _web_handler(reader, writer, prefix=hdr)
            return

        log.info("conn %s", addr)

        (ln,) = struct.unpack("<I", hdr)
        if ln == 0 or ln > MAX_FRAME:
            raise ValueError(f"bad frame length {ln}")
        try:
            hello_raw = await asyncio.wait_for(reader.readexactly(ln), timeout=HELLO_TIMEOUT)
        except asyncio.TimeoutError:
            await send_error(writer, "HELLO timeout")
            return

        try:
            hello = json.loads(hello_raw.decode("utf-8"))
        except Exception:
            await send_error(writer, "HELLO not JSON")
            return

        if not isinstance(hello, dict):
            await send_error(writer, "HELLO must be JSON object")
            return

        if hello.get("type") != "HELLO":
            await send_error(writer, "first frame must be HELLO")
            return
        if hello.get("proto") != PROTO:
            await send_error(writer, f"proto mismatch, relay={PROTO}")
            return

        mode = hello.get("mode")
        if mode in ("create", "create_bot"):
            if len(rooms) >= MAX_ROOMS:
                await send_error(writer, "服务器房间已满，请稍后再试")
                return
            code = new_code()
            room = Room(code=code, host=client)
            rooms[code] = room
            client.room = room
            client.role = "host"
            await send_json(writer, {"type": "ROOM", "code": code, "role": "host"})
            log.info("room %s created by %s (mode=%s)", code, addr, mode)
            if mode == "create_bot":
                await attach_bot_to_room(room)
        elif mode == "join":
            raw_code = hello.get("code")
            code = raw_code.strip().upper() if isinstance(raw_code, str) else ""
            room = rooms.get(code)
            if room is None:
                await send_error(writer, "房间不存在")
                return
            if not room.is_open:
                await send_error(writer, "房间已满")
                return
            room.guest = client
            client.room = room
            client.role = "guest"
            await send_json(writer, {"type": "ROOM", "code": code, "role": "guest"})
            await send_json(room.host.writer, {"type": "PEER_JOINED", "is_bot": False})
            log.info("room %s joined by %s", code, addr)
        elif mode == "list":
            log.info("list-mode browse session from %s", addr)
            while client.room is None:
                try:
                    lframe = await asyncio.wait_for(read_frame(reader), timeout=IDLE_TIMEOUT)
                except asyncio.TimeoutError:
                    log.info("browse idle timeout on %s", addr)
                    return
                try:
                    lmsg = json.loads(lframe.decode("utf-8"))
                except Exception:
                    await send_error(writer, "browse frame not JSON")
                    continue
                lt = lmsg.get("type") if isinstance(lmsg, dict) else None
                if lt == "PING":
                    await send_json(writer, {"type": "PONG", "t": lmsg.get("t", 0)})
                elif lt == "LIST_REQUEST":
                    open_codes = [r.code for r in rooms.values() if r.is_open][:MAX_LOBBY_LIST]
                    await send_json(writer, {"type": "LOBBIES", "codes": open_codes})
                elif lt == "JOIN":
                    raw_code = lmsg.get("code")
                    code = raw_code.strip().upper() if isinstance(raw_code, str) else ""
                    room = rooms.get(code)
                    if room is None:
                        await send_error(writer, "房间不存在")
                        continue
                    if not room.is_open:
                        await send_error(writer, "房间已满")
                        continue
                    room.guest = client
                    client.room = room
                    client.role = "guest"
                    await send_json(writer, {"type": "ROOM", "code": code, "role": "guest"})
                    await send_json(room.host.writer, {"type": "PEER_JOINED", "is_bot": False})
                    log.info("room %s joined (via browse) by %s", code, addr)
                    break
                else:
                    await send_error(writer, f"unknown browse msg {lt}")
        else:
            await send_error(writer, "bad mode")
            return

        # Main relay / bot loop
        while True:
            try:
                frame = await asyncio.wait_for(read_frame(reader), timeout=IDLE_TIMEOUT)
            except asyncio.TimeoutError:
                log.info("idle timeout on %s", addr)
                break

            msg = None
            try:
                parsed = json.loads(frame.decode("utf-8"))
                if isinstance(parsed, dict):
                    msg = parsed
            except (UnicodeDecodeError, json.JSONDecodeError):
                pass

            msg_type = msg.get("type") if msg is not None else None

            if msg_type == "LOG":
                write_session_line(client, str(msg.get("line", "")))
                continue

            room = client.room
            if room is None:
                break

            # Host summons cloud co-op bot
            if msg_type == "SUMMON_BOT":
                if client.role != "host":
                    await send_error(writer, "仅房主可召唤机器人")
                    continue
                if not await attach_bot_to_room(room):
                    await send_error(writer, "房间已有队友")
                continue

            # Host dismisses cloud bot in lobby
            if msg_type == "DISMISS_BOT":
                if client.role == "host" and room.bot is not None:
                    await dismiss_bot_from_room(room.code)
                continue

            # If paired with cloud bot, deliver directly to bot engine
            if room.bot is not None and client is room.host:
                if msg is not None:
                    await room.bot.handle_host_message(msg)
                continue

            peer_c = peer_of(room, client)
            if peer_c is None:
                # Keep unpaired waiting host alive on heartbeat pings
                if msg_type == "PING":
                    await send_json(writer, {"type": "PONG", "t": msg.get("t", 0)})
                elif msg_type != "PONG":
                    await send_error(writer, "等待队友加入中")
                continue

            peer_c.writer.write(pack_frame(frame))
            try:
                await asyncio.wait_for(peer_c.writer.drain(), timeout=WRITE_TIMEOUT)
            except (ConnectionError, asyncio.TimeoutError):
                break

    except (asyncio.IncompleteReadError, ConnectionError):
        pass
    except Exception as e:
        log.exception("error on %s: %s", addr, e)
    finally:
        _active_conns = max(0, _active_conns - 1)
        if not is_http:
            log.info("disc %s", addr)
        try:
            writer.close()
        except Exception:
            pass
        room = client.room
        if room is not None:
            if client is room.guest and room.host is not None:
                # Guest left: keep the cloud room open for host (and notify PEER_LEFT)
                room.guest = None
                try:
                    await send_json(room.host.writer, {"type": "PEER_LEFT"})
                except Exception:
                    await close_room(room, "host unreachable after guest left")
            else:
                peer_c = peer_of(room, client)
                if peer_c is not None:
                    try:
                        await send_json(peer_c.writer, {"type": "PEER_LEFT"})
                    except Exception:
                        pass
                await close_room(room, f"{client.role} disconnected")


async def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
    )
    # Preload catalog at startup to fail fast if missing
    cat = get_catalog()
    log.info(
        "catalog loaded: %d chars, %d dice, %d enchants",
        len(cat.chars), len(cat.dice), len(cat.enchants),
    )
    global _web_handler
    _web_handler = create_web_handler(lambda: rooms, dismiss_bot_from_room)
    server = await asyncio.start_server(handle_client, HOST, PORT)
    log.info("cloud relay + bot + web console listening on %s:%d (proto=%d)", HOST, PORT, PROTO)

    servers = [server]
    if WEB_PORT > 0 and WEB_PORT != PORT:
        try:
            web_server = await asyncio.start_server(_web_handler, HOST, WEB_PORT)
            servers.append(web_server)
            log.info("web tactical console alias listening on http://%s:%d", HOST, WEB_PORT)
        except OSError as e:
            log.warning("optional web alias port %d unavailable (%s); continuing on port %d", WEB_PORT, e, PORT)

    try:
        await asyncio.gather(*(s.serve_forever() for s in servers))
    finally:
        for s in servers:
            s.close()


if __name__ == "__main__":
    asyncio.run(main())
