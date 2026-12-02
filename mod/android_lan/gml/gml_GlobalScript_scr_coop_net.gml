// Multidice co-op networking helpers.
//
// Protocol: TCP to relay (host:port configured below), length-prefixed frames:
//   uint32 LE length + UTF-8 JSON payload.
//
// All state lives on global.coop — a struct created once by obj_netctrl.Create.
//
// RELAY ADDRESS: before building the mod, set `coop_relay_host()` to the
// IP or hostname of your relay server (see relay/server.py). Both players
// must connect to the same relay to find each other. The relay does not
// parse game state — it just forwards frames between paired peers.

// UTMT's GMS2 compiler doesn't reliably propagate #macro across imported files, so we
// expose these as regular functions — guaranteed globally visible at runtime.
// Parse user input like "192.168.187.1", "192.168.187.1:7777", or Chinese punctuation "192。168。187。1：7777".
function coop_parse_host_port(_raw, _default_port = 7777)
{
    var _s = string_trim(string(_raw));
    _s = string_replace_all(_s, "。", ".");
    _s = string_replace_all(_s, "：", ":");
    _s = string_replace_all(_s, " ", "");
    var _host = _s;
    var _port = _default_port;
    var _colon = string_pos(":", _s);
    if (_colon > 1)
    {
        _host = string_copy(_s, 1, _colon - 1);
        var _pstr = string_copy(_s, _colon + 1, string_length(_s) - _colon);
        if (_pstr != "")
        {
            try
            {
                var _pv = real(_pstr);
                if (_pv >= 1 && _pv <= 65535)
                    _port = floor(_pv);
            }
            catch (_e) {}
        }
    }
    return { host: _host, port: _port };
}

function coop_relay_host()
{
    if (variable_global_exists("coop_relay_host_cache") && is_string(global.coop_relay_host_cache))
        return global.coop_relay_host_cache;
    var _cfg = game_save_id + "coop_relay.txt";
    if (!file_exists(_cfg))
        _cfg = working_directory + "coop_relay.txt";
    var _host = "";
    if (file_exists(_cfg))
    {
        try
        {
            var _f = file_text_open_read(_cfg);
            var _line = string_trim(file_text_read_string(_f));
            file_text_close(_f);
            if (_line != "")
                _host = _line;
        }
        catch (_e) {}
    }
    global.coop_relay_host_cache = _host;
    return _host;
}
function coop_set_relay_host(_ip)
{
    var _parsed = coop_parse_host_port(_ip, coop_relay_port());
    if (_parsed.host == "") return;
    var _saved = (_parsed.port != coop_relay_port())
        ? (_parsed.host + ":" + string(_parsed.port))
        : _parsed.host;
    global.coop_relay_host_cache = _saved;
    try
    {
        var _f = file_text_open_write(game_save_id + "coop_relay.txt");
        file_text_write_string(_f, _saved);
        file_text_close(_f);
    }
    catch (_e) {}
    coop_log("relay host updated -> " + _saved);
}
function coop_relay_port() { return 7777; }
function coop_cloud_default_host() { return "127.0.0.1:7777"; }
function coop_cloud_host()
{
    if (variable_global_exists("coop_cloud_host_cache") && is_string(global.coop_cloud_host_cache) && global.coop_cloud_host_cache != "")
        return global.coop_cloud_host_cache;
    var _cfg = game_save_id + "coop_cloud.txt";
    var _host = coop_cloud_default_host();
    if (file_exists(_cfg))
    {
        try
        {
            var _f = file_text_open_read(_cfg);
            var _line = string_trim(file_text_read_string(_f));
            file_text_close(_f);
            if (_line != "")
                _host = _line;
        }
        catch (_e) {}
    }
    global.coop_cloud_host_cache = _host;
    return _host;
}
function coop_set_cloud_host(_raw)
{
    var _parsed = coop_parse_host_port(_raw, coop_relay_port());
    if (_parsed.host == "") return;
    var _saved = _parsed.host + ":" + string(_parsed.port);
    global.coop_cloud_host_cache = _saved;
    try
    {
        var _f = file_text_open_write(game_save_id + "coop_cloud.txt");
        file_text_write_string(_f, _saved);
        file_text_close(_f);
    }
    catch (_e) {}
    coop_log("cloud relay host updated -> " + _saved);
}
function coop_relay_display()
{
    var _h = coop_relay_host();
    if (_h == "") return "点击输入房主 IP";
    var _p = coop_parse_host_port(_h, coop_relay_port());
    return _p.host + ":" + string(_p.port);
}
function coop_lan_beacon_port() { return 7778; }
function coop_proto_version() { return 1; }
function coop_mod_version() { return "0.34.0"; }

// Read real local hotspot / Wi-Fi IPv4 addresses written by Android RunnerActivity (lan_ips.txt).
// Format per line: "<ip>|<broadcast>|<iface>" sorted with hotspot AP first, then Wi-Fi/LAN.
function coop_refresh_local_ips(_force = false)
{
    if (!variable_global_exists("coop_local_ips"))
        global.coop_local_ips = [];
    if (!variable_global_exists("coop_local_ips_ts"))
        global.coop_local_ips_ts = -99999;
    if (!_force && (current_time - global.coop_local_ips_ts) < 2000)
        return global.coop_local_ips;
    global.coop_local_ips_ts = current_time;

    var _path = game_save_id + "lan_ips.txt";
    var _list = [];
    if (file_exists(_path))
    {
        try
        {
            var _f = file_text_open_read(_path);
            while (!file_text_eof(_f))
            {
                var _line = string_trim(file_text_readln(_f));
                if (_line == "") continue;
                var _p1 = string_pos("|", _line);
                if (_p1 <= 1)
                {
                    array_push(_list, { ip: _line, bcast: "", iface: "" });
                }
                else
                {
                    var _ip = string_copy(_line, 1, _p1 - 1);
                    var _rest = string_copy(_line, _p1 + 1, string_length(_line) - _p1);
                    var _p2 = string_pos("|", _rest);
                    var _bcast = (_p2 > 0) ? string_copy(_rest, 1, _p2 - 1) : _rest;
                    var _iface = (_p2 > 0) ? string_copy(_rest, _p2 + 1, string_length(_rest) - _p2) : "";
                    if (_ip != "")
                        array_push(_list, { ip: _ip, bcast: _bcast, iface: _iface });
                }
            }
            file_text_close(_f);
        }
        catch (_e) {}
    }
    global.coop_local_ips = _list;
    return _list;
}

function coop_get_local_ips()
{
    return coop_refresh_local_ips(false);
}

function coop_host_address_label()
{
    var _ips = coop_get_local_ips();
    if (array_length(_ips) > 0)
        return _ips[0].ip + ":" + string(coop_relay_port());
    return "";
}

// Fullscreen widescreen adapter: fills the entire Android screen with ZERO black bars
// and ZERO stretching/distortion by expanding the camera view width (or height) around
// the centered 1366x768 playfield, and letting obj_display_Draw_64 draw application_surface
// edge-to-edge across the full GUI.
function coop_update_widescreen_view()
{
    var _ww = window_get_width();
    var _wh = window_get_height();
    if (_ww <= 0 || _wh <= 0) return;
    if (variable_global_exists("_ws_last_w")
        && global._ws_last_w == _ww
        && global._ws_last_h == _wh
        && global._ws_last_room == room)
    {
        // Self-heal camera position/size if screen_shake, achievement popup, or any native effect drifted it off-center!
        if (!instance_exists(obj_screenshake) && !instance_exists(obj_screenwave)
            && variable_global_exists("_ws_cam_x") && variable_global_exists("_ws_cam_w"))
        {
            var _c0 = view_camera[0];
            if (_c0 != -1)
            {
                if (camera_get_view_width(_c0) != global._ws_cam_w || camera_get_view_height(_c0) != global._ws_cam_h)
                    camera_set_view_size(_c0, global._ws_cam_w, global._ws_cam_h);
                if (camera_get_view_x(_c0) != global._ws_cam_x || camera_get_view_y(_c0) != global._ws_cam_y)
                    camera_set_view_pos(_c0, global._ws_cam_x, global._ws_cam_y);
            }
        }
        return;
    }
    global._ws_last_w = _ww;
    global._ws_last_h = _wh;
    global._ws_last_room = room;

    var _base_w = 1366;
    var _base_h = 768;
    var _target_aspect = _ww / _wh;
    var _base_aspect = _base_w / _base_h;

    var _cam_w = _base_w;
    var _cam_h = _base_h;
    var _cam_x = 0;
    var _cam_y = 0;

    if (_target_aspect > _base_aspect + 0.0001)
    {
        _cam_h = _base_h;
        _cam_w = round(_base_h * _target_aspect);
        _cam_x = round((_base_w - _cam_w) * 0.5);
        _cam_y = 0;
    }
    else if (_target_aspect < _base_aspect - 0.0001)
    {
        _cam_w = _base_w;
        _cam_h = round(_base_w / _target_aspect);
        _cam_x = 0;
        _cam_y = round((_base_h - _cam_h) * 0.5);
    }

    global._ws_cam_x = _cam_x;
    global._ws_cam_y = _cam_y;
    global._ws_cam_w = _cam_w;
    global._ws_cam_h = _cam_h;

    view_enabled = true;
    view_set_visible(0, true);
    var _cam = view_camera[0];
    if (_cam != -1)
    {
        camera_set_view_size(_cam, _cam_w, _cam_h);
        camera_set_view_pos(_cam, _cam_x, _cam_y);
    }
    view_wport[0] = _ww;
    view_hport[0] = _wh;

    if (surface_exists(application_surface))
    {
        if (surface_get_width(application_surface) != _cam_w || surface_get_height(application_surface) != _cam_h)
            surface_resize(application_surface, _cam_w, _cam_h);
    }
    application_surface_draw_enable(false);
    display_set_gui_maximize(1, 1, 0, 0);
    if (layer_exists("blackbars"))
        layer_set_visible("blackbars", false);
    show_debug_message("[coop][ws] win=" + string(_ww) + "x" + string(_wh) + " cam=" + string(_cam_x) + "," + string(_cam_y) + " " + string(_cam_w) + "x" + string(_cam_h) + " gui=" + string(display_get_gui_width()) + "x" + string(display_get_gui_height()));
}

// Render application_surface edge-to-edge in obj_display_Draw_64 with seamless animated wings
// on ultra-wide screens (>16:9), eliminating Layer-FX clipping black bars without stretching.
function coop_draw_widescreen_display()
{
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _cam = view_camera[0];
    var _cam_w = (_cam != -1) ? camera_get_view_width(_cam) : 1366;
    var _cam_x = (_cam != -1) ? camera_get_view_x(_cam) : 0;

    if (_cam_w <= 1368 || !surface_exists(application_surface))
    {
        if (surface_exists(application_surface))
            draw_surface_stretched(application_surface, 0, 0, _gw, _gh);
        return;
    }

    var _app_w = surface_get_width(application_surface);
    var _app_h = surface_get_height(application_surface);
    var _scale_y = _gh / max(1, _app_h);
    var _px_per_unit = _app_w / _cam_w;
    var _src_cx = max(0, -_cam_x) * _px_per_unit;
    var _src_cw = min(_app_w - _src_cx, 1366 * _px_per_unit);
    var _dst_cx = (_src_cx / _app_w) * _gw;
    var _dst_cw = (_src_cw / _app_w) * _gw;
    var _right_x = _dst_cx + _dst_cw;
    var _right_w = max(0, _gw - _right_x);

    // Resolve current room background color.
    var _bg_col = 6972850; // room_main_menu exact RGB(178,101,106)
    if (room == Room1)
    {
        if (instance_exists(obj_bg_color_ctrl))
            _bg_col = obj_bg_color_ctrl.bg_color;
        try
        {
            var _lid = layer_get_id("Background");
            if (_lid != -1)
            {
                var _bid = layer_background_get_id(_lid);
                var _bcol = layer_background_get_blend(_bid);
                if (_bcol != 16777215 && _bcol != 0)
                    _bg_col = _bcol;
            }
        }
        catch (_e) {}
    }

    var _old_col = draw_get_color();
    var _old_alpha = draw_get_alpha();
    // Draw wings with standard shader (avoid shd_horrifi UV edge-clamping streaks on sub-parts).
    horrifi_reset();
    draw_set_alpha(1);
    draw_set_color(_bg_col);
    if (_dst_cx > 0)
        draw_rectangle(0, 0, ceil(_dst_cx) + 2, _gh, false);
    if (_right_w > 0)
        draw_rectangle(floor(_right_x) - 2, 0, _gw, _gh, false);

    if (instance_exists(obj_bg) && surface_exists(obj_bg.surf))
    {
        var _sw = surface_get_width(obj_bg.surf);
        var _sh = surface_get_height(obj_bg.surf);
        var _s_scale = _gh / max(1, _sh);
        var _ba = obj_bg.alpha;
        if (_dst_cx > 0)
        {
            var _need_src_l = min(_sw, ceil(_dst_cx / _s_scale) + 2);
            draw_surface_part_ext(obj_bg.surf, _sw - _need_src_l, 0, _need_src_l, _sh, _dst_cx - (_need_src_l * _s_scale), 0, _s_scale, _s_scale, c_white, _ba);
        }
        if (_right_w > 0)
        {
            var _need_src_r = min(_sw, ceil(_right_w / _s_scale) + 2);
            draw_surface_part_ext(obj_bg.surf, 0, 0, _need_src_r, _sh, _right_x, 0, _s_scale, _s_scale, c_white, _ba);
        }
    }

    if (instance_exists(obj_coop_charselect))
    {
        draw_set_color(1052688);
        draw_set_alpha(0.9 * obj_coop_charselect.alpha);
        if (_dst_cx > 0)
            draw_rectangle(0, 0, ceil(_dst_cx) + 2, _gh, false);
        if (_right_w > 0)
            draw_rectangle(floor(_right_x) - 2, 0, _gw, _gh, false);
    }

    draw_set_alpha(1);
    draw_set_color(c_white);
    horrifi_vignette_enable(false);
    horrifi_set();
    draw_surface_part_ext(application_surface, _src_cx, 0, _src_cw, _app_h, _dst_cx, 0, _dst_cw / _src_cw, _scale_y, c_white, 1);

    draw_set_color(_old_col);
    draw_set_alpha(_old_alpha);
}

// Helper: draw localized Chinese text cleanly with fnt_cjk and a subtle drop shadow.
function coop_draw_cjk(_x, _y, _str, _col, _scale)
{
    draw_set_font(fnt_cjk);
    var _old_col = draw_get_color();
    var _old_alpha = draw_get_alpha();
    draw_set_color(c_black);
    draw_set_alpha(_old_alpha * 0.7);
    draw_text_transformed(_x + 2, _y + 2, _str, _scale, _scale, 0);
    draw_set_color(_col);
    draw_set_alpha(_old_alpha);
    draw_text_transformed(_x, _y, _str, _scale, _scale, 0);
    draw_set_color(_old_col);
}

// Helper: localized Chinese character name from ide (e.g. "red" -> "红掌").
function coop_char_cn_name(_ide)
{
    if (_ide == "" || _ide == undefined) return "(未选择)";
    switch (_ide)
    {
        case "white":  return "白掌";
        case "red":    return "红掌";
        case "green":  return "绿掌";
        case "purple": return "紫掌";
        case "binary": return "双色掌";
        case "blue":   return "蓝掌";
        case "static": return "静噪掌";
        case "yellow": return "黄掌";
        case "hollow": return "空掌";
        case "pink":   return "苍白掌";
        case "black":  return "黑手";
        case "cyan":   return "青掌";
    }
    return string(_ide);
}

// Helper: clean scribble formatting tags (e.g. [c_aqua], [/c], [spr_pip_small]) for plain CJK preview text.
function coop_strip_tags(_s)
{
    var _out = "";
    var _in_tag = false;
    var _len = string_length(_s);
    for (var i = 1; i <= _len; i++)
    {
        var _ch = string_char_at(_s, i);
        if (_ch == "[") { _in_tag = true; continue; }
        if (_ch == "]") { _in_tag = false; continue; }
        if (!_in_tag) _out += _ch;
    }
    return string_trim(_out);
}

// v0.28 CRITICAL FIX: explicit "scoring locally done" signal.
//
// Problem in v0.25-0.27: my_scoring was auto-derived from state==state_rolled
// in obj_netctrl.Step. But my round_end barrier *blocks the state transition
// out of state_rolled*. So both clients reached scoring-complete, both stayed
// state_rolled (blocked), both had my_scoring=true, both had peer_scoring=true
// → coop_round_end_allowed returned false forever → deadlock.
//
// Fix: my_scoring is now set TRUE only via auto-detect (state enters rolled),
// and set FALSE only via THIS explicit helper — called right before the
// round_end barrier check. Once both clients call it, both peer_scoring flip
// false, barrier opens, round_end fires on both sides.
function coop_mark_scoring_done()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    if (!global.coop.my_scoring) return;  // already done
    global.coop.my_scoring = false;
    coop_send({ type: "STATE_SYNC", scoring: false });
}

// v0.27: request a refresh of the open-lobbies list from the relay. Used
// by obj_coop_lobby in "browse" mode. Relay responds with a LOBBIES msg
// listing the codes of rooms that have no guest yet.
function coop_request_lobbies()
{
    if (global.coop.socket < 0) return;
    if (global.coop.state != "browsing") return;
    coop_send({ type: "LIST_REQUEST" });
}

// v0.27: from the browse list, the user clicked a lobby — promote our
// existing browse socket into a guest of that room. Relay answers with
// the usual ROOM frame which transitions state to "paired".
function coop_join_from_browse(_code)
{
    if (global.coop.socket < 0) return;
    if (global.coop.state != "browsing") return;
    coop_log("UI: JOIN from browse, code=" + _code);
    global.coop.code = _code;
    coop_send({ type: "JOIN", code: _code });
}

// v0.17: shim for legacy FindReplace (no longer used — kept so that a
// previously-patched data.win with the replacement still links). Always
// returns place_meeting result without filtering — behaves identically to
// the original pre-replace code. Safe to remove once data.win is rebuilt
// from a clean source.
function coop_real_dice_overlap(_x, _y, _self)
{
    return place_meeting(_x, _y, obj_dice);
}

// ---- logging ----

// coop_log writes to three sinks: show_debug_message (stdout), local coop_mod.log,
// and (when the relay socket is up) a {"type":"LOG"} message sent to the server so the
// developer can read both clients' logs from the VM without exchanging files.
// Always safe to call, even before global.coop exists — sinks fail open.
function coop_log(_msg)
{
    var _h = current_hour;
    var _m = current_minute;
    var _s = current_second;
    var _ts = (_h < 10 ? "0" : "") + string(_h) + ":"
            + (_m < 10 ? "0" : "") + string(_m) + ":"
            + (_s < 10 ? "0" : "") + string(_s);
    var _line = "[" + _ts + "][coop] " + string(_msg);
    show_debug_message(_line);
    try
    {
        var _f = file_text_open_append(game_save_id + "coop_mod.log");
        file_text_write_string(_f, _line);
        file_text_writeln(_f);
        file_text_close(_f);
    }
    catch (_e) {}

    // Remote sink: only in relay mode once past HELLO handshake.
    if (variable_global_exists("coop")
        && global.coop != undefined
        && global.coop.net_mode == "relay"
        && global.coop.socket >= 0
        && (global.coop.state == "paired_wait"
         || global.coop.state == "paired"
         || global.coop.state == "in_run"))
    {
        try
        {
            var _frame = coop_pack_frame({ type: "LOG", line: _line });
            var _sz = buffer_get_size(_frame);
            network_send_raw(global.coop.socket, _frame, _sz);
            buffer_delete(_frame);
        }
        catch (_e) {}
    }
}

// Dump a struct/value as json for logging. Handles things json_stringify chokes on.
function coop_log_json(_label, _obj)
{
    var _s;
    try { _s = json_stringify(_obj); } catch (_e) { _s = "<unjson>"; }
    coop_log(_label + ": " + _s);
}

// ---- frame pack/unpack ----

// Build a wire frame from a GML struct: 4-byte LE length + JSON bytes.
// Returns a fresh buffer the caller must delete.
function coop_pack_frame(_obj)
{
    var _json = json_stringify(_obj);
    var _bytes = buffer_create(1, buffer_grow, 1);
    buffer_write(_bytes, buffer_text, _json);
    var _len = buffer_tell(_bytes);
    var _frame = buffer_create(4 + _len, buffer_fixed, 1);
    buffer_write(_frame, buffer_u32, _len);
    buffer_copy(_bytes, 0, _len, _frame, 4);
    buffer_delete(_bytes);
    return _frame;
}

// Append bytes from an async_load networking buffer into global.coop.rx_buf at the
// current fill offset, then advance the fill count. buffer_copy uses explicit offsets
// on a buffer_grow-typed destination, which grows as needed.
function coop_rx_append(_src_buffer, _src_size)
{
    buffer_copy(_src_buffer, 0, _src_size, global.coop.rx_buf, global.coop.rx_filled);
    global.coop.rx_filled += _src_size;
}

// Try to parse one complete frame from global.coop.rx_buf.
// Returns the decoded struct, or undefined if there isn't a full frame yet.
// On success, shifts remaining bytes to the start of rx_buf.
function coop_rx_try_pop()
{
    if (global.coop.rx_filled < 4)
        return undefined;
    buffer_seek(global.coop.rx_buf, buffer_seek_start, 0);
    var _ln = buffer_read(global.coop.rx_buf, buffer_u32);
    if (_ln == 0 || _ln > 524288)
    {
        coop_log("invalid frame length: " + string(_ln) + ", resetting rx_buf");
        global.coop.rx_filled = 0;
        return undefined;
    }
    if (global.coop.rx_filled < (4 + _ln))
        return undefined;

    // Copy the JSON bytes into a fresh fixed buffer with a trailing NUL so buffer_text works.
    var _tmp = buffer_create(_ln + 1, buffer_fixed, 1);
    buffer_copy(global.coop.rx_buf, 4, _ln, _tmp, 0);
    buffer_poke(_tmp, _ln, buffer_u8, 0);
    buffer_seek(_tmp, buffer_seek_start, 0);
    var _str = buffer_read(_tmp, buffer_text);
    buffer_delete(_tmp);

    // Shift remaining bytes (if any) to the start of rx_buf via a tiny carry buffer.
    var _consumed = 4 + _ln;
    var _remaining = global.coop.rx_filled - _consumed;
    if (_remaining > 0)
    {
        var _carry = buffer_create(_remaining, buffer_fixed, 1);
        buffer_copy(global.coop.rx_buf, _consumed, _remaining, _carry, 0);
        buffer_copy(_carry, 0, _remaining, global.coop.rx_buf, 0);
        buffer_delete(_carry);
    }
    global.coop.rx_filled = _remaining;

    try
    {
        return json_parse(_str);
    }
    catch (_e)
    {
        coop_log("bad json: " + _str);
        return undefined;
    }
}

// Send a struct as one framed message. No-op if the socket isn't up.
// We write the frame to the socket BEFORE logging, so that HELLO (and every other
// payload) gets flushed ahead of any LOG frame coop_log might append. Otherwise the
// remote LOG piggyback can race the primary message and the relay will reject the
// connection with "first frame must be HELLO".
function coop_send(_obj)
{
    if (global.coop.socket < 0 || global.coop.state == "idle" || global.coop.state == "connecting")
    {
        coop_log_json("send DROPPED (state=" + global.coop.state + ")", _obj);
        return;
    }
    var _frame = coop_pack_frame(_obj);
    var _sz = buffer_get_size(_frame);
    var _rc = network_send_raw(global.coop.socket, _frame, _sz);
    buffer_delete(_frame);
    if (!variable_struct_exists(_obj, "type") || (_obj.type != "PING" && _obj.type != "PONG"))
        coop_log_json("tx", _obj);
    if (_rc < 0)
        coop_log("send failed rc=" + string(_rc));
}

// ---- connection lifecycle ----

// Direct LAN P2P: Host starts an embedded TCP server on port 7777 + UDP beacon on port 7778.
// Works directly over the same Wi-Fi or mobile hotspot with ZERO external PC/relay required.
function coop_host_start()
{
    coop_disconnect();
    coop_refresh_local_ips(true);
    var _srv = network_create_server_raw(network_socket_tcp, coop_relay_port(), 2);
    if (_srv < 0)
    {
        global.coop.last_error = "端口 " + string(coop_relay_port()) + " 被占用";
        coop_log("direct host failed to bind TCP port " + string(coop_relay_port()));
        return false;
    }
    global.coop.server_socket = _srv;
    global.coop.udp_beacon_socket = network_create_socket(network_socket_udp);
    global.coop.net_mode = "direct";
    global.coop.mode = "host";
    global.coop.role = "host";
    var _addr = coop_host_address_label();
    global.coop.code = (_addr != "") ? _addr : ("端口:" + string(coop_relay_port()));
    global.coop.state = "paired_wait";
    global.coop.last_error = "";
    global.coop.beacon_timer = 0;
    coop_log("direct LAN host started on TCP:" + string(coop_relay_port()) + " addr=" + global.coop.code);
    return true;
}

function coop_send_lan_beacon()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (global.coop.net_mode != "direct" || global.coop.role != "host") return;
    var _waiting_lobby = (global.coop.state == "paired_wait");
    var _waiting_rejoin = (global.coop.state == "in_run" && global.coop.is_coop_run && global.coop.peer_disconnected);
    if (!_waiting_lobby && !_waiting_rejoin) return;
    if (global.coop.udp_beacon_socket < 0) return;
    try
    {
        var _ips = coop_get_local_ips();
        var _primary_ip = (array_length(_ips) > 0) ? _ips[0].ip : "";
        var _payload = {
            type: "DICE_LAN_BEACON",
            proto: coop_proto_version(),
            "mod": coop_mod_version(),
            port: coop_relay_port(),
            host_ip: _primary_ip,
            in_run: _waiting_rejoin,
            run_id: _waiting_rejoin ? global.coop.run_id : "",
            flor: (_waiting_rejoin && instance_exists(obj_runctrl)) ? obj_runctrl.flor : 0,
            level: (_waiting_rejoin && instance_exists(obj_runctrl)) ? obj_runctrl.level : 0
        };
        var _json = json_stringify(_payload);
        var _buf = buffer_create(1, buffer_grow, 1);
        buffer_write(_buf, buffer_text, _json);
        var _sz = buffer_tell(_buf);
        // 1. Standard global broadcast (255.255.255.255).
        network_send_broadcast(global.coop.udp_beacon_socket, coop_lan_beacon_port(), _buf, _sz);
        // 2. Subnet-directed broadcasts (e.g. 192.168.x.255) so Android hotspots with mobile data enabled
        //    always forward discovery beacons onto the hotspot AP interface instead of cellular.
        for (var _i = 0; _i < array_length(_ips); _i++)
        {
            var _bc = _ips[_i].bcast;
            if (_bc != "" && _bc != "255.255.255.255")
            {
                try { network_send_udp_raw(global.coop.udp_beacon_socket, _bc, coop_lan_beacon_port(), _buf, _sz); } catch (_eb) {}
            }
        }
        buffer_delete(_buf);
    }
    catch (_e) {}
}

// Direct LAN P2P: Guest opens UDP listener on port 7778 to auto-discover hosts on same Wi-Fi/hotspot.
function coop_lan_browse_start()
{
    coop_disconnect();
    coop_refresh_local_ips(true);
    global.coop.net_mode = "direct";
    global.coop.mode = "browse";
    global.coop.state = "browsing";
    global.coop.lan_hosts = [];
    global.coop.last_error = "";
    var _udp = network_create_server_raw(network_socket_udp, coop_lan_beacon_port(), 8);
    global.coop.udp_listen_socket = _udp;
    if (_udp < 0)
        global.coop.last_error = "自动查找失败，可直接点右下角输入 IP 直连";
    coop_log("direct LAN browse started, udp_listen=" + string(_udp));
}

// Direct LAN P2P: Guest connects directly to Host's TCP server (ip:port).
// Returns true if connection attempt started, false if input was invalid.
function coop_connect_direct(_ip, _port)
{
    var _parsed = coop_parse_host_port(_ip, _port);
    var _clean = _parsed.host;
    var _use_port = _parsed.port;
    if (_clean == "")
    {
        global.coop.last_error = "请先点击上方输入房主显示的 IP:端口";
        return false;
    }
    coop_set_relay_host(_clean + ":" + string(_use_port));
    if (global.coop.udp_listen_socket >= 0)
    {
        network_destroy(global.coop.udp_listen_socket);
        global.coop.udp_listen_socket = -1;
    }
    if (global.coop.socket >= 0)
    {
        network_destroy(global.coop.socket);
        global.coop.socket = -1;
    }
    global.coop.rx_filled = 0;
    global.coop.net_mode = "direct";
    global.coop.mode = "direct";
    global.coop.role = "guest";
    global.coop.code = _clean + ":" + string(_use_port);
    global.coop.state = "connecting";
    global.coop.connect_started_at = current_time;
    global.coop.last_error = "";
    global.coop.socket = network_create_socket(network_socket_tcp);
    var _rc = network_connect_raw_async(global.coop.socket, _clean, _use_port);
    global.coop.connect_async_id = _rc;
    coop_log("direct connect start -> " + _clean + ":" + string(_use_port) + " sock=" + string(global.coop.socket));
    return true;
}

// Mid-run silent auto-reconnect for Guest: keeps is_coop_run & state="in_run" intact.
function coop_reconnect_direct_in_run()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run || global.coop.role != "guest") return;
    if (!global.coop.peer_disconnected) return;
    var _raw = (global.coop.code != "") ? global.coop.code : coop_relay_host();
    var _parsed = coop_parse_host_port(_raw, coop_relay_port());
    if (_parsed.host == "") return;
    if (global.coop.socket >= 0)
    {
        network_destroy(global.coop.socket);
        global.coop.socket = -1;
    }
    global.coop.rx_filled = 0;
    global.coop.connect_started_at = current_time;
    global.coop.socket = network_create_socket(network_socket_tcp);
    var _rc = network_connect_raw_async(global.coop.socket, _parsed.host, _parsed.port);
    global.coop.connect_async_id = _rc;
    coop_log("in_run auto-reconnect -> " + _parsed.host + ":" + string(_parsed.port) + " sock=" + string(global.coop.socket));
}

function coop_connect(_mode, _code)
{
    if (global.coop.socket >= 0)
    {
        coop_log("connect called but socket already up, ignoring");
        return;
    }
    var _parsed = coop_parse_host_port(coop_cloud_host(), coop_relay_port());
    coop_log("cloud connect start: mode=" + _mode + " code=" + string(_code) + " host=" + _parsed.host + ":" + string(_parsed.port));
    global.coop.rx_filled = 0;
    global.coop.net_mode = "relay";
    global.coop.mode = _mode;
    global.coop.code = _code;
    global.coop.role = (_mode == "create" || _mode == "create_bot") ? "host" : ((_mode == "join") ? "guest" : "");
    global.coop.state = "connecting";
    global.coop.connect_started_at = current_time;
    global.coop.last_error = "";
    global.coop.lobby_list = [];
    global.coop.socket = network_create_socket(network_socket_tcp);
    var _rc = network_connect_raw_async(global.coop.socket, _parsed.host, _parsed.port);
    coop_log("cloud connect_async started, async_id=" + string(_rc) + " socket=" + string(global.coop.socket));
    global.coop.connect_async_id = _rc;
}

function coop_cloud_connect(_mode, _code = "")
{
    coop_disconnect();
    coop_connect(_mode, _code);
    return true;
}

function coop_summon_bot()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (global.coop.net_mode != "relay" || global.coop.role != "host" || global.coop.state != "paired_wait") return;
    coop_log("UI: sending SUMMON_BOT");
    coop_send({ type: "SUMMON_BOT" });
}

function coop_dismiss_bot()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (global.coop.net_mode != "relay" || global.coop.role != "host" || !global.coop.peer_is_bot) return;
    coop_log("UI: sending DISMISS_BOT");
    coop_send({ type: "DISMISS_BOT" });
}

function coop_disconnect()
{
    coop_log("disconnect called (socket=" + string(global.coop.socket) + " state=" + global.coop.state + ")");
    if (global.coop.socket >= 0)
    {
        network_destroy(global.coop.socket);
        global.coop.socket = -1;
    }
    if (global.coop.server_socket >= 0)
    {
        network_destroy(global.coop.server_socket);
        global.coop.server_socket = -1;
    }
    if (global.coop.udp_beacon_socket >= 0)
    {
        network_destroy(global.coop.udp_beacon_socket);
        global.coop.udp_beacon_socket = -1;
    }
    if (global.coop.udp_listen_socket >= 0)
    {
        network_destroy(global.coop.udp_listen_socket);
        global.coop.udp_listen_socket = -1;
    }
    if (buffer_exists(global.coop.rx_buf))
        buffer_delete(global.coop.rx_buf);
    global.coop.rx_buf = buffer_create(64, buffer_grow, 1);
    global.coop.rx_filled = 0;
    global.coop.state = "idle";
    global.coop.net_mode = "direct";
    global.coop.role = "";
    global.coop.code = "";
    global.coop.peer_present = false;
    global.coop.peer_is_bot = false;
    global.coop.my_char_ide = "";
    global.coop.peer_char_ide = "";
    global.coop.host_char_ide = "";
    global.coop.guest_char_ide = "";
    global.coop.my_ready = false;
    global.coop.peer_ready = false;
    global.coop.run_id = "";
    global.coop.is_coop_run = false;
    global.coop.peer_disconnected = false;
    global.coop.peer_exited_menu = false;
    global.coop.reconnect_timer = 0;
    global.coop.connect_started_at = 0;
    global.coop.last_rx_time = 0;
    global.coop.ping_timer = 0;
    global.coop.peer_save_meta = undefined;
    global.coop.pending_run = undefined;
    global.coop.pending_resume = undefined;
    global.coop.pending_live_sync = undefined;
    global.coop.pending_unlocks = [];
    global.coop.pending_collects = [];
    global.coop._applying_remote_unlock = false;
    global.coop._applying_remote_collect = false;
    global.coop._send_rejoin_loaded_after_resume = false;
    global.coop.last_autosave_key = "";
    global.coop.my_scoring = false;
    global.coop.peer_scoring = false;
    global.coop.peer_scoring_since = 0;
    global.coop.my_roll_queued = false;
    global.coop.peer_roll_committed = false;
    global.coop.my_shop_queued = false;
    global.coop.peer_shop_ready_gate = false;
    global.coop.peer_committed_dice = [];
    global.coop.my_board_pick = undefined;
    global.coop.peer_board_pick = undefined;
    global.coop.board_applied = false;
    global.coop.pending_gameover = false;
    global.coop.pending_gameover_winmode = false;
    global.coop.gameover_broadcasted = false;
    global.coop.pending_peer_rolls = undefined;
    global.coop.roll_counter = 0;
    global.coop.my_map_vote = "";
    global.coop.peer_map_vote = "";
    global.coop.map_vote_resolved = false;
    global.coop.map_vote_winner = "";
    global.coop.shared_branch_wins = { flor: -1, lvl: -1, up: false, down: false, from_card: false, popup_shown: false };
    global.coop.lobby_list = [];
    global.coop.lan_hosts = [];
}

function coop_on_connected()
{
    global.coop.state = "connected";
    coop_send({
        type: "HELLO",
        proto: coop_proto_version(),
        "mod": coop_mod_version(),
        mode: global.coop.mode,
        code: global.coop.code
    });
    // v0.27: for mode=list the relay doesn't send a ROOM frame back; it
    // just keeps the socket open and waits for LIST_REQUEST/JOIN. Transition
    // straight to "browsing" so the refresh timer in obj_coop_lobby fires.
    if (global.coop.mode == "list")
    {
        global.coop.state = "browsing";
        global.coop.lobby_list = [];
    }
}

// ---- game-level messages (lobby) ----

function coop_send_char_pick(_ide)
{
    coop_log("UI: picked char " + _ide);
    global.coop.my_char_ide = _ide;
    coop_send({ type: "CHAR_PICK", ide: _ide });
}

function coop_send_ready(_state)
{
    coop_log("UI: ready toggled to " + string(_state));
    global.coop.my_ready = _state;
    coop_send({ type: "READY", state: _state });
}

function coop_send_run_start(_seed, _host_ide, _guest_ide, _difficulty, _run_id = "")
{
    coop_send({
        type: "RUN_START",
        seed: _seed,
        host_ide: _host_ide,
        guest_ide: _guest_ide,
        difficulty: _difficulty,
        run_id: _run_id
    });
}

// ---- v0.3 shared team state ----

// Serialize a "big-like" value (in this game's non-bignumber mode all the Big* APIs
// actually operate on plain numbers, so string() works and handles negatives
// correctly — which BigToDecimalString does NOT, it wraps negatives to 2^64-X).
// We keep the is_array branch for theoretical bignumber-array mode, but the game
// never enables it (obj_settings.Create sets global.bignumbers = false).
function coop_big_to_str(_big)
{
    if (is_array(_big))
        return BigToDecimalString(_big, false);
    return string(_big);
}

// Parse a decimal string. `real()` handles negatives and empty strings (→0).
// Using BigFromDecimalString here is what caused the v0.3–v0.7 score-sync crashes:
// it calls BigZero() which returns 0 (not an array) when bignumbers are off, then
// BigAddInt32 tries to index that 0 and fails.
function coop_big_from_str(_s)
{
    if (_s == "" || _s == undefined)
        return 0;
    return real(_s);
}

// Compare two "big-like" values (number or array).
function coop_num_equal(_a, _b)
{
    if (is_array(_a) && is_array(_b)) return array_equals(_a, _b);
    if (is_array(_a) || is_array(_b)) return false;
    return _a == _b;
}

// v0.8.2: snap last_seen trackers to the current values so the next diff-check
// sees no change and doesn't emit a DELTA. Call this right after a LOCAL-ONLY
// change to score/pips — i.e. an action the game's code runs on BOTH clients
// simultaneously (round-end quota pay_f, end-of-run reset, etc). Without rebase,
// both clients would subtract locally AND echo the subtraction to each other
// via DELTA, doubling the deduction out of the shared pool.
function coop_rebase()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    // v0.24 C2 fix: snap ALL trackers, not just legacy last_seen_*. The
    // v0.17+ DELTA model used last_seen; v0.22+ uses last_spend_* +
    // last_sent_*. Without updating them, pay_f's symmetric subtract is
    // detected as user-initiated SPEND on both clients, each broadcasts
    // SPEND{pips_d:-quota}, peer re-subtracts → round quota deducted twice
    // from the shared pool. Same for any other "both clients run this
    // code locally" mutation (back_to_menu reset, round_end pay, etc).
    if (instance_exists(obj_runctrl))
    {
        global.coop.last_seen_score = obj_runctrl.total_score;
        global.coop.last_sent_score = obj_runctrl.total_score;
        global.coop.last_spend_score = obj_runctrl.total_score;
    }
    if (variable_global_exists("score"))
    {
        global.coop.last_seen_pips = global.score;
        global.coop.last_sent_pips = global.score;
        global.coop.last_spend_pips = global.score;
    }
    if (instance_exists(obj_deckctrl))
    {
        global.coop.last_sent_cubes = obj_deckctrl.cubes;
        global.coop.last_spend_cubes = obj_deckctrl.cubes;
    }
}

// ============================================================================
// Shared Extra Map Branch Trigger (Card "reward" & Dice-Roll Condition Win)
// ============================================================================

function coop_reset_shared_branch_wins()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    global.coop.shared_branch_wins = { flor: -1, lvl: -1, up: false, down: false, from_card: false, popup_shown: false };
}

function coop_broadcast_branch_card()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run || global.coop.socket < 0 || global.coop.peer_disconnected) return;
    if (!instance_exists(obj_runctrl)) return;
    coop_log("branch card 'reward' used -> broadcasting MAP_BRANCH_CARD F" + string(obj_runctrl.flor) + " L" + string(obj_runctrl.flor_local_level));
    coop_send({
        type: "MAP_BRANCH_CARD",
        flor: obj_runctrl.flor,
        lvl: obj_runctrl.flor_local_level
    });
}

function coop_broadcast_branch_win(_mappoint)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run || global.coop.socket < 0 || global.coop.peer_disconnected) return;
    if (!instance_exists(obj_runctrl)) return;
    var _fi = obj_runctrl.flor - 1;
    var _li = obj_runctrl.flor_local_level + 1;
    if (_fi < 0 || _fi >= array_length(obj_runctrl.map)) return;
    if (_li < 0 || _li >= array_length(obj_runctrl.map[_fi])) return;
    var _node = obj_runctrl.map[_fi][_li];
    var _dir = -1;
    if (_node.up == _mappoint) _dir = 0;
    else if (_node.down == _mappoint) _dir = 1;
    if (_dir < 0) return;
    coop_log("branch cond won dir=" + string(_dir) + " -> broadcasting MAP_BRANCH_WIN F" + string(obj_runctrl.flor) + " L" + string(obj_runctrl.flor_local_level));
    coop_send({
        type: "MAP_BRANCH_WIN",
        flor: obj_runctrl.flor,
        lvl: obj_runctrl.flor_local_level,
        dir: _dir
    });
}

function coop_record_branch_win(_flor, _lvl, _up, _down, _from_card)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    var _sb = global.coop.shared_branch_wins;
    if (!is_struct(_sb) || _sb.flor != _flor || _sb.lvl != _lvl)
    {
        _sb = { flor: _flor, lvl: _lvl, up: false, down: false, from_card: false, popup_shown: false };
    }
    var _added = false;
    if (_up && !_sb.up) { _sb.up = true; _added = true; }
    if (_down && !_sb.down) { _sb.down = true; _added = true; }
    if (_from_card)
    {
        _sb.from_card = true;
        _sb.popup_shown = false; // always ensure peer gets the card trigger popup
    }
    else if (_added)
    {
        _sb.popup_shown = false; // allow opening picker for newly won branch
    }
    global.coop.shared_branch_wins = _sb;
}

function coop_sync_branch_wins_tick()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    if (!instance_exists(obj_runctrl) || !instance_exists(obj_shop)) return;
    var _sb = global.coop.shared_branch_wins;
    if (!is_struct(_sb) || (_sb.flor < 0)) return;
    if (!_sb.up && !_sb.down && !_sb.from_card) return;

    // Clear once we move past that floor/level into battle.
    if (obj_shop.state == obj_shop.state_sleep || obj_runctrl.flor > _sb.flor
        || (obj_runctrl.flor == _sb.flor && obj_runctrl.flor_local_level > _sb.lvl))
    {
        coop_reset_shared_branch_wins();
        return;
    }

    // Apply only when on the matching map node (and map is interactive, not leaving).
    if (obj_shop.state != obj_shop.state_map || !instance_exists(obj_map) || !obj_map.timed || obj_map.nextwave)
        return;
    if (obj_runctrl.flor != _sb.flor || obj_runctrl.flor_local_level != _sb.lvl)
        return;

    var _fi = obj_runctrl.flor - 1;
    var _li = obj_runctrl.flor_local_level + 1;
    if (_fi < 0 || _fi >= array_length(obj_runctrl.map)) return;
    if (_li < 0 || _li >= array_length(obj_runctrl.map[_fi])) return;

    var _node = obj_runctrl.map[_fi][_li];
    var _p_up = _node.up;
    var _p_down = _node.down;
    if (_p_up.ide == "none" && _p_down.ide == "none") return;

    var _want_up = (_p_up.ide != "none") && (_sb.up || _sb.from_card);
    var _want_down = (_p_down.ide != "none") && (_sb.down || _sb.from_card);
    if (!_want_up && !_want_down) return;

    // Check if local player has already merged a branch on this node.
    var _merged_any = false;
    with (obj_map_point)
    {
        if (num == _li && (merged[0] || merged[1]))
            _merged_any = true;
    }
    if (_merged_any)
    {
        _sb.popup_shown = true;
        return;
    }

    // Force-apply "won" state + mark all face icons green so local dice misses cannot overwrite it.
    if (_want_up)
    {
        _p_up.cond.state = "won";
        if (variable_struct_exists(_p_up.cond, "state_face") && is_array(_p_up.cond.state_face))
        {
            for (var _k = 0; _k < array_length(_p_up.cond.state_face); _k++)
                _p_up.cond.state_face[_k] = 1;
        }
    }
    if (_want_down)
    {
        _p_down.cond.state = "won";
        if (variable_struct_exists(_p_down.cond, "state_face") && is_array(_p_down.cond.state_face))
        {
            for (var _k = 0; _k < array_length(_p_down.cond.state_face); _k++)
                _p_down.cond.state_face[_k] = 1;
        }
    }

    // If peer used the "reward" card, or if local isn't inside obj_diceroll yet (e.g. failed & closed),
    // open obj_diceroll straight into branch selection (dice_done = true) once!
    if (!_sb.popup_shown)
    {
        if (_sb.from_card)
        {
            _sb.popup_shown = true;
            if (instance_exists(obj_diceroll))
            {
                if (instance_exists(obj_map_nextbutton)) instance_destroy(obj_map_nextbutton);
                with (obj_diceroll_dice) exiting = true;
                obj_diceroll.dice_done = true;
            }
            else
            {
                var _dic = instance_create_layer(0, 0, "hud", obj_diceroll);
                _dic.dice_done = true;
            }
            if (!instance_exists(obj_skipbutton))
            {
                var _sk = instance_create_layer(1170, 100, "hud_dice", obj_skipbutton);
                _sk.always_usable = true;
                _sk.f = function()
                {
                    instance_destroy(obj_diceroll);
                    instance_destroy();
                };
            }
            audio_play_sound(snd_score, 10, false);
            coop_show_toast("队友触发了路线分支，快选择奖励路线！", 200);
        }
        else if (!instance_exists(obj_diceroll))
        {
            _sb.popup_shown = true;
            var _dic2 = instance_create_layer(0, 0, "hud", obj_diceroll);
            _dic2.dice_done = true;
            if (!instance_exists(obj_skipbutton))
            {
                var _sk2 = instance_create_layer(1170, 100, "hud_dice", obj_skipbutton);
                _sk2.always_usable = true;
                _sk2.f = function()
                {
                    instance_destroy(obj_diceroll);
                    instance_destroy();
                };
            }
            audio_play_sound(snd_score, 10, false);
            coop_show_toast("队友已解锁额外路线，快选择奖励路线！", 200);
        }
    }
}

// Capture the current obj_runctrl.target / target_n as the "solo" baseline once.
// Safe to call any number of times — snapshot is taken only the first time.
function coop_ensure_solo_targets_snapshotted()
{
    if (global.coop.solo_target != undefined)
        return;
    if (!instance_exists(obj_runctrl))
        return;
    global.coop.solo_target = variable_clone(obj_runctrl.target);
    global.coop.solo_target_n = variable_clone(obj_runctrl.target_n);
    coop_log("snapshotted solo targets: target len=" + string(array_length(obj_runctrl.target))
        + ", target_n len=" + string(array_length(obj_runctrl.target_n)));
}

// Restore target arrays from the solo snapshot and, if we're in a coop run,
// multiply every goal by 2 (per design: two players → double the bar).
function coop_apply_coop_targets()
{
    coop_ensure_solo_targets_snapshotted();
    if (global.coop.solo_target == undefined)
    {
        coop_log("apply_coop_targets: no snapshot, skipping");
        return;
    }
    obj_runctrl.target = variable_clone(global.coop.solo_target);
    obj_runctrl.target_n = variable_clone(global.coop.solo_target_n);
    if (global.coop.is_coop_run)
    {
        // v0.33: x4 quota for human-to-human (two clients + two ring sets).
        // Cloud Bot runs headless with a single local ring set on host, so use
        // fair x2 targets when paired with the cloud bot!
        var _mult = global.coop.peer_is_bot ? 2 : 4;
        for (var _i = 0; _i < array_length(obj_runctrl.target); _i++)
            obj_runctrl.target[_i] *= _mult;
        for (var _i = 0; _i < array_length(obj_runctrl.target_n); _i++)
        {
            for (var _j = 0; _j < array_length(obj_runctrl.target_n[_i]); _j++)
                obj_runctrl.target_n[_i][_j] *= _mult;
        }
        coop_log("apply_coop_targets: x" + string(_mult) + " goals (peer_is_bot=" + string(global.coop.peer_is_bot) + ")");
    }
}

// v0.18: host-authoritative absolute score broadcast.
// v0.32: now only carries boss_hp. Score/pips/cubes moved to pure
// bilateral DELTA (see coop_broadcast_spend_if_changed) — each side
// broadcasts its local pip changes, receiver applies bilaterally. That
// implements "shared pool" semantics: both players' rings contribute to
// the shared wallet, both players' chest clicks stack (balances v0.3's
// x2 targets). Deterministic symmetric events (pay_f, back_to_menu)
// suppress broadcast via coop_rebase() so the same event isn't counted
// twice from both sides. Host-authoritative absolute was incompatible
// with shared-pool since it would overwrite guest's local ring gains.
// boss_hp stays absolute because it's a single authoritative enemy
// state, not a shared resource — delta semantics don't apply.
function coop_host_broadcast_score_if_changed()
{
    if (global.coop.role != "host")
        return;
    if (global.coop.state != "in_run")
        return;
    if (!global.coop.is_coop_run)
        return;
    if (!instance_exists(obj_runctrl))
        return;

    var _boss_hp = -1;
    if (instance_exists(obj_finalboss))
        _boss_hp = obj_finalboss.hp;

    if (_boss_hp == global.coop.last_sent_boss_hp)
        return;

    global.coop.last_sent_boss_hp = _boss_hp;
    coop_send({
        type: "SCORE_SET",
        boss_hp: _boss_hp
    });
}

// Guest: apply authoritative boss_hp from host. Score/pips/cubes fields
// may be present in messages from older hosts but are ignored — v0.32
// moved them to bilateral DELTA (see coop_apply_spend). Only boss_hp
// is still absolute-authoritative.
function coop_guest_apply_score_set(_msg)
{
    if (global.coop.role == "host")
        return;
    if (!instance_exists(obj_runctrl))
        return;
    try
    {
        if (variable_struct_exists(_msg, "boss_hp")
            && _msg.boss_hp >= 1
            && instance_exists(obj_finalboss))
        {
            obj_finalboss.hp = _msg.boss_hp;
        }
    }
    catch (_e)
    {
        coop_log("apply_score_set failed: " + string(_e));
    }
}

// v0.17 legacy stubs — pre-v0.18 call sites continue to link without
// broadcasting. The Step loop calls coop_host_broadcast_score_if_changed now.
function coop_host_broadcast_state_if_changed() {}
function coop_guest_apply_state(_msg) {}

// v0.13: rolls consensus. Each hand has its own calculate_diceperturn() result,
// which can differ between characters — e.g. host picked a 3-roll hand and
// guest picked a 2-roll hand. Without a consensus, whoever is lower runs out
// of rolls first and ends the round for themselves. Design decision (user):
// both sides should end up with floor((a+b)/2) at the start of each round.
//
// Protocol: any client whose deckctrl.rolls changes (detected per frame in
// obj_netctrl.Step) broadcasts ROLLS {rolls:N}. Receiver stores peer_rolls;
// once we have peer_rolls AND peer_rolls != last_applied_peer_rolls, both
// sides compute avg = floor((my + peer) / 2) and apply if different.
//
// avg(avg, avg) = avg, so the two-way echo converges in at most one round
// trip and never oscillates. Barrier-driven rolls-- in fire_roll stays in sync
// afterwards because both sides decrement simultaneously.
function coop_broadcast_rolls_if_changed()
{
    if (global.coop.state != "in_run") return;
    if (!global.coop.is_coop_run) return;
    if (!instance_exists(obj_deckctrl)) return;
    // v0.17: don't broadcast pre-setup rolls. Until hand_setup=true, rolls
    // holds stale-or-zero values from the previous round and advertising them
    // makes the peer average incorrect numbers.
    if (!obj_deckctrl.hand_setup) return;
    var _r = obj_deckctrl.rolls;
    if (_r == global.coop.last_sent_rolls) return;
    global.coop.last_sent_rolls = _r;
    coop_send({ type: "ROLLS", rolls: _r });
}

function coop_apply_rolls_average()
{
    if (!instance_exists(obj_deckctrl)) return;
    if (global.coop.pending_peer_rolls == undefined) return;
    // v0.17: guard against race where peer's ROLLS arrives before our own
    // hand_setup has assigned rolls. Previously this averaged 0 (stale) with
    // peer's real value, collapsing both sides to a smaller number (seen in
    // v0.16 logs as `avg: mine=0 peer=3 -> 1`). Wait until we're ready.
    if (!obj_deckctrl.hand_setup) return;
    var _peer = global.coop.pending_peer_rolls;
    global.coop.pending_peer_rolls = undefined;
    var _mine = obj_deckctrl.rolls;
    var _avg = floor((_mine + _peer) / 2);
    if (_avg == _mine) return;
    coop_log("rolls avg: mine=" + string(_mine) + " peer=" + string(_peer) + " -> " + string(_avg));
    obj_deckctrl.rolls = _avg;
    global.coop.last_sent_rolls = _avg;
    coop_send({ type: "ROLLS", rolls: _avg });
}

// v0.18 legacy stub — DELTA broadcast removed, host authority replaced it.
function coop_guest_send_deltas_if_changed() {}

// v0.22: bilateral spend-tracking for the shop / pack phase. User reported
// that when guest buys but host is still scoring, guest's cubes go down
// locally but host's SCORE_SET broadcast overwrites them back to the higher
// value — guest's purchase is lost.
//
// Fix: whenever local obj_deckctrl.cubes DECREASES (or obj_runctrl.total_score
// decreases — some donations cost score), broadcast SPEND {cubes_d, score_d}.
// Peer applies the delta (subtracts from local). Host's next SCORE_SET will
// carry the updated authoritative values as usual.
//
// Why only decreases: increases happen through scoring (ring/dice effects)
// on both clients simultaneously (seed-synced). Broadcasting those would
// double-count. Decreases only happen through user action (buy click) which
// is single-client, so bilateral SPEND is safe.
function coop_broadcast_spend_if_changed()
{
    if (global.coop.state != "in_run") return;
    if (!global.coop.is_coop_run) return;
    if (!instance_exists(obj_deckctrl)) return;
    if (!instance_exists(obj_runctrl)) return;
    if (!variable_global_exists("score")) return;

    var _cubes = obj_deckctrl.cubes;
    var _score = obj_runctrl.total_score;
    var _pips  = global.score;

    if (global.coop.last_spend_cubes == undefined) global.coop.last_spend_cubes = _cubes;
    if (global.coop.last_spend_score == undefined) global.coop.last_spend_score = _score;
    if (global.coop.last_spend_pips  == undefined) global.coop.last_spend_pips  = _pips;

    var _dc = _cubes - global.coop.last_spend_cubes;
    var _ds = coop_num_equal(_score, global.coop.last_spend_score) ? 0 : (_score - global.coop.last_spend_score);
    var _dp = coop_num_equal(_pips,  global.coop.last_spend_pips)  ? 0 : (_pips  - global.coop.last_spend_pips);

    global.coop.last_spend_cubes = _cubes;
    global.coop.last_spend_score = _score;
    global.coop.last_spend_pips  = _pips;

    // v0.32: broadcast ANY non-zero delta, both directions. Peer applies
    // the signed delta bilaterally ("shared pool" semantics):
    //  - Spends (user buys): broadcast negative delta, peer deducts too.
    //  - Gains (ring on one side only, chest-reward click on one side):
    //    broadcast positive delta, peer adds too. Combined with v0.3's x2
    //    targets, this balances out correctly — each chest / ring gain
    //    contributes to the shared wallet exactly once per player click.
    // Deterministic symmetric events (pay_f round-quota, back_to_menu
    // reset) call coop_rebase() right after mutating to snap last_spend_*
    // to the post-event value, so the next frame's change detector sees
    // no delta and no broadcast fires — both sides already agree.
    // Cubes (Boss special currency) are per-player independent so both players
    // receive and spend their own cubes freely in the Boss Shop.
    var _changed = (is_real(_ds) && _ds != 0)
                || (is_real(_dp) && _dp != 0);
    if (_changed)
    {
        coop_send({
            type: "SPEND",
            cubes_d: 0,
            score_d: is_real(_ds) ? coop_big_to_str(_ds) : "0",
            pips_d:  is_real(_dp) ? coop_big_to_str(_dp) : "0"
        });
    }
}

// v0.23: invoked from obj_boardmap.Draw_0 click handler (via FindReplace) to
// decide whether to apply a board pick locally. Solo → true, apply normally.
// Coop → false, queue our pick; obj_netctrl.Step will apply the authoritative
// resolved pick once both sides have clicked.
//
// Conflict resolution: host's pick wins (option Y from design chat).
// See obj_netctrl_Step_0.gml where the apply block runs.
// v0.25: returns true if it's OK for THIS client to fire round_end() (the
// transition out of state_rolled into state_menu which opens shop/reward UI).
// Returns false if we're in coop and peer is still scoring — blocks the
// transition so peer doesn't race ahead into the shop while host still
// animates scoring. Re-checked every frame; once peer finishes (STATE_SYNC
// flips their scoring to false), this returns true and round_end fires.
function coop_round_end_allowed()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return true;
    if (!global.coop.is_coop_run) return true;
    if (!global.coop.peer_scoring) return true;
    // Peer still mid-scoring → hold, BUT with a 30-second timeout so that
    // a silently dropped peer socket doesn't freeze this client in state_rolled
    // forever. If peer_scoring has been stuck on for 30s, release the gate.
    if (global.coop.peer_scoring_since == 0)
        global.coop.peer_scoring_since = current_time;
    if (current_time - global.coop.peer_scoring_since > 30000)
    {
        coop_log("round_end timeout: peer stuck in scoring for 30s, releasing");
        global.coop.peer_scoring = false;
        global.coop.peer_scoring_since = 0;
        return true;
    }
    return false;
}

// v0.33: obj_map roll/skip vote. Each player casts exactly one vote per
// map screen. When both votes are in, coop_map_vote_try_resolve computes
// the winner (matching votes pass through, mismatched vote uses a shared
// deterministic RNG seeded from runctrl.seed + level so both clients agree
// without extra message). The winning action then fires symmetrically on
// both sides: local subtract_score + level advance + reward pack. Since
// it's symmetric + immediately followed by coop_rebase(), the price is
// only paid once (not 2x despite bilateral SPEND broadcast otherwise).
function coop_should_intercept_map_click()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return false;
    if (!global.coop.is_coop_run) return false;
    return global.coop.my_map_vote == "" && !global.coop.map_vote_resolved;
}

function coop_cast_map_vote(_vote)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    if (global.coop.my_map_vote != "") return; // already voted
    global.coop.my_map_vote = _vote;
    coop_send({ type: "MAP_VOTE", vote: _vote });
    coop_log("map vote cast: " + _vote);
    coop_map_vote_try_resolve();
}

function coop_map_vote_try_resolve()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (global.coop.map_vote_resolved) return;
    if (global.coop.my_map_vote == "") return;
    if (global.coop.peer_map_vote == "") return;

    var _mine = global.coop.my_map_vote;
    var _peer = global.coop.peer_map_vote;
    var _winner;
    if (_mine == _peer)
    {
        _winner = _mine;
    }
    else
    {
        // Mismatch — shared RNG so both clients pick the same winner.
        // Seeded from runctrl.seed + level + flor_local_level to vary
        // each map screen while staying deterministic across clients.
        var _seed = 0;
        if (instance_exists(obj_runctrl))
            _seed = obj_runctrl.seed + (obj_runctrl.level * 7919) + (obj_runctrl.flor_local_level * 13);
        var _saved = random_get_seed();
        random_set_seed(_seed);
        _winner = (irandom(1) == 0) ? "roll" : "skip";
        random_set_seed(_saved);
    }
    global.coop.map_vote_winner = _winner;
    global.coop.map_vote_resolved = true;
    coop_log("map vote resolved: mine=" + _mine + " peer=" + _peer + " winner=" + _winner);
}

function coop_clear_map_vote()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    global.coop.my_map_vote = "";
    global.coop.peer_map_vote = "";
    global.coop.map_vote_resolved = false;
    global.coop.map_vote_winner = "";
}

function coop_board_pick_or_queue(_delta, _branch)
{
    // v0.24 C1 fix: `global.coop` only exists after the user opens the coop
    // lobby. A solo run that never touches the CO-OP button never instantiates
    // obj_netctrl, so `global.coop` is undefined. Without this guard the
    // board-map click throws "accessed before being set" and crashes solo.
    if (!variable_global_exists("coop") || global.coop == undefined) return true;
    if (!global.coop.is_coop_run) return true;
    if (!instance_exists(obj_runctrl)) return true;
    var _pos = obj_runctrl.board_pos + _delta;
    _pos = clamp(_pos, 0, array_length(obj_runctrl.board[obj_runctrl.flor].tiles) - 1);
    global.coop.my_board_pick = { pos: _pos, branch: _branch };
    global.coop.board_applied = false;
    coop_send({ type: "BOARD_PICK", pos: _pos, branch: _branch, role: global.coop.role });
    coop_log("board pick queued: pos=" + string(_pos) + " branch=" + string(_branch));
    return false;
}

function coop_apply_spend(_msg)
{
    if (!instance_exists(obj_deckctrl)) return;
    if (!instance_exists(obj_runctrl)) return;
    if (!variable_global_exists("score")) return;
    try
    {
        // v0.32+: apply signed deltas for shared score/pips only.
        // Boss special currency (cubes) is kept independent per player.
        if (variable_struct_exists(_msg, "score_d"))
        {
            var _ds = coop_big_from_str(_msg.score_d);
            if (!coop_num_equal(_ds, 0))
            {
                obj_runctrl.total_score = obj_runctrl.total_score + _ds;
                global.coop.last_spend_score = obj_runctrl.total_score;
            }
        }
        if (variable_struct_exists(_msg, "pips_d"))
        {
            var _dp = coop_big_from_str(_msg.pips_d);
            if (!coop_num_equal(_dp, 0))
            {
                global.score = global.score + _dp;
                global.coop.last_spend_pips = global.score;
            }
        }
    }
    catch (_e)
    {
        coop_log("apply_spend failed: " + string(_e));
    }
}

// ---- v0.17 ROLL_COMMIT / peer-dice injection ----
// Replaces the old ghost visualization (ROLL_DIE + coop_receive_roll_die).
// At barrier-fire on "roll", each client collects its selected dice and
// sends a ROLL_COMMIT. The peer injects those dice as REAL obj_dice with
// selected=true into its own obj_deckctrl, so the game's own state_rolling
// picks them up natively — no custom physics, no ghost prepend, no halo
// hacks. Peer dice get a coop_peer=true flag for visual tinting only.
//
// Stub kept for compatibility with any queued-build path that still calls it.
function coop_send_roll_die() {}

// Collect a serialisable summary of every currently selected obj_dice. Called
// at the moment the player clicks Roll, so selection is final.
function coop_collect_selected_dice()
{
    var _out = [];
    for (var i = 0; i < instance_number(obj_dice); i++)
    {
        var _d = instance_find(obj_dice, i);
        if (!_d.selected) continue;
        // Skip boss dice: they live on the boss side and aren't owned by either
        // player's deck, so we don't transmit them.
        if (variable_instance_exists(_d, "boss") && _d.boss) continue;
        // v0.24 M6 fix: skip peer dice — they were force-selected=true by
        // our prepend, so they'd be re-broadcast back to the peer which
        // would inject them again as double-peer dice.
        if (variable_instance_exists(_d, "coop_peer") && _d.coop_peer) continue;
        var _ent = {
            ide: _d.die.ide,
            level: variable_struct_exists(_d.die, "level") ? _d.die.level : 0,
            enchant_ide: "none",
            enchant_type: "none",
            enchant_number_ide: 0
        };
        try
        {
            if (variable_struct_exists(_d.die, "enchant") && _d.die.enchant != undefined)
            {
                _ent.enchant_ide = _d.die.enchant.ide;
                _ent.enchant_type = _d.die.enchant.type;
                _ent.enchant_number_ide = _d.die.enchant.number_ide;
            }
        }
        catch (_e) {}
        array_push(_out, _ent);
    }
    return _out;
}

// Send our selected dice as ROLL_COMMIT + signal "roll" barrier ready.
// Called from coop_request_barrier("roll").
function coop_send_roll_commit()
{
    if (!variable_global_exists("coop") || global.coop == undefined)
        return;
    if (global.coop.state != "in_run" || !global.coop.is_coop_run)
        return;
    var _dice = coop_collect_selected_dice();
    var _msg = {
        type: "ROLL_COMMIT",
        dice: _dice,
        owner: global.coop.role
    };
    // AI-only telemetry: keep human-to-human packets minimal and strictly isolated
    if (global.coop.peer_is_bot)
    {
        if (instance_exists(obj_runctrl))
        {
            _msg.flor = obj_runctrl.flor;
            _msg.level = obj_runctrl.level;
        }
        if (instance_exists(obj_boss) && variable_instance_exists(obj_boss, "boss") && is_struct(obj_boss.boss) && variable_struct_exists(obj_boss.boss, "ide"))
            _msg.boss_ide = obj_boss.boss.ide;
        if (instance_exists(obj_deckctrl) && variable_instance_exists(obj_deckctrl, "rings") && is_array(obj_deckctrl.rings))
        {
            var _ring_ids = [];
            for (var _ri = 0; _ri < array_length(obj_deckctrl.rings); _ri++)
            {
                var _robj = obj_deckctrl.rings[_ri];
                if (instance_exists(_robj) && variable_instance_exists(_robj, "ring") && is_struct(_robj.ring) && variable_struct_exists(_robj.ring, "ide"))
                    array_push(_ring_ids, _robj.ring.ide);
            }
            _msg.rings = _ring_ids;
        }
    }
    coop_send(_msg);
}

// Receiver — stash peer's committed selection. Actual spawn is deferred to
// coop_inject_peer_dice(), called from coop_barrier_passed("roll") on the
// frame both sides are ready, right before fire_roll().
function coop_receive_roll_commit(_msg)
{
    if (!global.coop.is_coop_run)
        return;
    var _dice = variable_struct_exists(_msg, "dice") ? _msg.dice : [];
    global.coop.peer_committed_dice = _dice;
    global.coop.peer_roll_committed = true;
    coop_log("received ROLL_COMMIT from peer: " + string(array_length(_dice)) + " dice");
}

// Spawn peer's committed dice as REAL obj_dice in my hand with selected=true.
// Called once per round right before fire_roll() so they enter state_rolling
// together with my own selected dice and the game scores them natively.
function coop_inject_peer_dice()
{
    if (!instance_exists(obj_deckctrl)) return;
    var _list = global.coop.peer_committed_dice;
    if (!is_array(_list)) return;
    // Destroy any leftover peer dice from previous rounds before spawning
    // new ones. Peer dice have reroll_on_hand=false so the game's state_menu
    // sweep doesn't clean them.
    // v0.19: collect ids first, then destroy outside `with`. Inside `with`
    // the destroy is queued to end-of-event, and iterator state during the
    // rest of this frame can still include those zombie instances — caused
    // the v0.18 peer crash at obj_dice.Step_0:315 reading .deck_num on a
    // pending-destroy instance.
    var _to_kill = [];
    with (obj_dice)
    {
        if (variable_instance_exists(self, "coop_peer") && coop_peer)
            array_push(_to_kill, id);
    }
    for (var _k = 0; _k < array_length(_to_kill); _k++)
        if (instance_exists(_to_kill[_k])) instance_destroy(_to_kill[_k]);
    var _peer_owner = global.coop.role == "host" ? "guest" : "host";
    var _layer = layer_exists("dice") ? "dice" : "Instances";
    var _count = 0;
    for (var i = 0; i < array_length(_list); i++)
    {
        var _ent = _list[i];
        var _tpl = coop_find_die_template_by_ide(_ent.ide);
        if (_tpl == undefined)
        {
            coop_log("inject_peer_dice: unknown ide " + string(_ent.ide) + ", skipping");
            continue;
        }
        var _die = variable_clone(_tpl);
        if (variable_struct_exists(_ent, "level")) _die.level = _ent.level;
        // v0.30: fields that add_dice() initialises but raw template doesn't.
        // dice_effect reads die.times_rolled unconditionally for matrioshka
        // and a few other die types, so a missing field crashes with
        // "Variable <unknown_object>.times_rolled not set" (observed in the
        // host log at 17:20:55 when peer rolled a matrioshka). Seed all the
        // fields add_dice() normally sets so peer dice survive dice_effect.
        _die.times_rolled = 0;
        if (!variable_struct_exists(_die, "extra_value")) _die.extra_value = BigZero();
        if (_die.ide == "crypto" && !variable_struct_exists(_die, "value"))
            _die.value = 0; // deterministic; host's actual value will come via face_value in future.
        if (_die.ide == "foam" && !variable_struct_exists(_die, "base_color"))
            _die.base_color = 16777215; // white; host visual irrelevant for scoring.
        // Rebind enchant by ide (dicelist default is enchantlist[0] = none).
        var _ei = variable_struct_exists(_ent, "enchant_ide") ? _ent.enchant_ide : "none";
        var _et = variable_struct_exists(_ent, "enchant_type") ? _ent.enchant_type : "none";
        if (_ei != "none")
        {
            var _src = (_et == "curse") ? global.curselist : global.enchantlist;
            for (var j = 0; j < array_length(_src); j++)
            {
                if (_src[j].ide == _ei) { _die.enchant = _src[j]; break; }
            }
        }
        // Negative .num keeps peer's die out of the local global.deck index space.
        _die.num = -1000 - i;
        // Protect shared RNG from obj_dice.Create's irandom_range(default_face).
        var _seed = random_get_seed();
        // v0.22: stagger spawn position per peer die (spread 40px × 40px grid)
        // so the game's `x=612;y=612;motion_set(...)` block at Step_0:407 (run
        // ONCE per die via roll_setup guard) doesn't pin all peer dice to the
        // exact same starting coordinate. Without this they spawn concentric
        // and frequently end the roll stacked on top of each other.
        var _stagger_x = ((i mod 5) - 2) * 40;
        var _stagger_y = (((i + 2) mod 5) - 2) * 40;
        var _inst = instance_create_layer(_stagger_x, _stagger_y, _layer, obj_dice, {
            die: _die,
            deck_num: 500 + i
        });
        random_set_seed(_seed);
        if (_inst == noone) continue;
        _inst.coop_peer = true;
        // BUG C fix: owner is carried by the ROLL_COMMIT top-level field
        // (not per-entry). Derive from my role: the peer is whoever I'm not.
        _inst.coop_peer_owner = _peer_owner;
        _inst.selected = true;
        _inst.intro = true;
        _inst.intro_anim = 0;
        _inst.setup = true;
        _inst.pos_setup = true;
        _inst.alpha = 1;
        _inst.spawn_warp = 0;
        _inst.spawn_warp_speed = 0;
        // v0.20 #3: mark peer die with the game's built-in `exhaust` flag.
        // During state_rolled scoring, obj_dice.Step_0:654 sees exhaust=true,
        // invokes deffect_exhaust(self) (explosion + particle + snd_exhaust
        // + "exhausted" text) and skips the array_push to discards (line 646
        // guard `(!exhaust || check_for_enchant(die, "eternal"))`). Net effect:
        // peer dice vanish with the native game animation and NEVER end up
        // in my global.deck via the discards→replenish_deck path.
        _inst.exhaust = true;
        // Co-op collection discovery: rolling peer's dice also discovers those dice & enchants locally.
        coop_mark_local_collected("dice", _die.ide, true);
        if (_ei != "none")
            coop_mark_local_collected(_et, _ei, true);
        _count++;
        // Game's Step will pick up this instance in state_rolling, run
        // rolling_setup, push into selected_dice, motion_set → all native.
    }
    coop_log("injected " + string(_count) + " peer dice (requested "
        + string(array_length(_list)) + ")");
    global.coop.peer_committed_dice = [];
}

// Look up a die template by its ide string.
// v0.12: also search global.dicelist_hidden — that array holds "secret"/unlockable
// templates like matrioshka2, paperpaper, etc. Earlier versions missed these and
// logged "unknown die ide" whenever a peer rolled one.
function coop_find_die_template_by_ide(_ide)
{
    if (variable_global_exists("dicelist"))
    {
        for (var i = 0; i < array_length(global.dicelist); i++)
        {
            if (global.dicelist[i].ide == _ide)
                return global.dicelist[i];
        }
    }
    if (variable_global_exists("dicelist_hidden"))
    {
        for (var i = 0; i < array_length(global.dicelist_hidden); i++)
        {
            if (global.dicelist_hidden[i].ide == _ide)
                return global.dicelist_hidden[i];
        }
    }
    return undefined;
}

// v0.17 legacy stub.
function coop_send_clear_roll() {}

// v0.8 — per-barrier signalling. id is one of: "roll", "shop".
// v0.17: "roll" barrier now carries the ROLL_COMMIT payload (selected dice).
// When both sides have committed, coop_barrier_passed("roll") returns true
// and the caller (obj_rollbutton) first calls coop_inject_peer_dice() then
// fire_roll(). Other barriers (shop) still use BARRIER_READY.
function coop_request_barrier(_id)
{
    if (!variable_global_exists("coop") || global.coop == undefined)
        return true;
    if (global.coop.state != "in_run" || !global.coop.is_coop_run)
        return true; // no gate in solo — let caller proceed immediately
    switch (_id)
    {
        case "roll":
            global.coop.my_roll_queued = true;
            // ROLL_COMMIT implicitly signals "ready for roll" AND carries the
            // list of dice the peer should inject.
            coop_send_roll_commit();
            break;
        case "shop":
            global.coop.my_shop_queued = true;
            var _shop_msg = { type: "BARRIER_READY", id: _id };
            // AI-only shop telemetry: human-to-human stays pure {type, id}
            if (global.coop.peer_is_bot)
            {
                if (variable_global_exists("score"))
                    _shop_msg.pips = coop_big_to_str(global.score);
                if (instance_exists(obj_runctrl))
                {
                    _shop_msg.flor = obj_runctrl.flor;
                    _shop_msg.level = obj_runctrl.level;
                    if (variable_instance_exists(obj_runctrl, "flor_local_level"))
                        _shop_msg.flor_local_level = obj_runctrl.flor_local_level;
                }
                if (instance_exists(obj_shop) && variable_instance_exists(obj_shop, "state"))
                    _shop_msg.static_shop = (check_map() == "staticshop");
            }
            coop_send(_shop_msg);
            break;
    }
    return false; // peer must also be ready for action to proceed
}

// Called every frame by a gated button: returns true if BOTH sides are ready.
// Clears flags when returning true so the action fires once.
// v0.17: for "roll", injects peer's dice into our hand immediately before
// returning true, so fire_roll() operates on the combined hand.
function coop_barrier_passed(_id)
{
    if (!variable_global_exists("coop") || global.coop == undefined)
        return true;
    if (global.coop.state != "in_run" || !global.coop.is_coop_run)
        return true;
    switch (_id)
    {
        case "roll":
            if (global.coop.my_roll_queued && global.coop.peer_roll_committed)
            {
                coop_inject_peer_dice();
                // v0.18: shared RNG seed before state_rolling. Game's own
                // state_rolled block calls irandom_range for roll_ang + roll_power
                // on each selected die. Seeding from obj_runctrl.seed + per-roll
                // counter keeps both clients' RNG streams aligned so the tumble
                // result and any irandom-driven ring effects match.
                if (instance_exists(obj_runctrl))
                {
                    global.coop.roll_counter += 1;
                    random_set_seed(obj_runctrl.seed + global.coop.roll_counter * 7919);
                }
                global.coop.my_roll_queued = false;
                global.coop.peer_roll_committed = false;
                return true;
            }
            return false;
        case "shop":
            if (global.coop.my_shop_queued && global.coop.peer_shop_ready_gate)
            {
                global.coop.my_shop_queued = false;
                global.coop.peer_shop_ready_gate = false;
                return true;
            }
            return false;
    }
    return true;
}

function coop_my_barrier_pending(_id)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return false;
    if (!global.coop.is_coop_run) return false;
    switch (_id)
    {
        case "roll": return global.coop.my_roll_queued;
        case "shop": return global.coop.my_shop_queued;
    }
    return false;
}

// Legacy shims for v0.7 that are no longer used, kept to avoid compile errors if
// referenced elsewhere. The pre-v0.8 hooks on obj_diceroll were on the wrong object.
function coop_send_ready_roll() {}
function coop_send_roll_used() {}

// v0.17 legacy stubs — peer dice are now spawned by coop_inject_peer_dice()
// from a ROLL_COMMIT message, not one-by-one ROLL_DIE messages.
function coop_receive_roll_die(_msg) {}
function coop_receive_clear_roll() {}

// v0.18 legacy stub — DELTA handler removed (host authority replaced it).
function coop_host_apply_delta(_msg) {}

// Look up a character struct in global.charlist by its "ide" tag.
// Returns undefined if not found.
function coop_find_char_by_ide(_ide)
{
    for (var i = 0; i < array_length(global.charlist); i++)
    {
        if (global.charlist[i].ide == _ide)
            return global.charlist[i];
    }
    return undefined;
}

// Kick off the standard solo-run start flow with the given character + seed.
// Mirrors the sequence in obj_main_menu Step when state == "play".
// Called on both clients simultaneously when the host emits RUN_START.
function coop_start_run(_char, _difficulty, _seed, _run_id = "", _host_ide = "", _guest_ide = "")
{
    if (_char == undefined)
    {
        coop_log("start_run ABORT: char is undefined");
        return;
    }
    coop_log("start_run: char=" + _char.ide + " difficulty=" + string(_difficulty) + " seed=" + string(_seed) + " run_id=" + string(_run_id));
    obj_runctrl.char = _char;
    obj_runctrl.difficulty = _difficulty;
    // v0.5: store the host-supplied seed on obj_runctrl. The patched run_setup block
    // in obj_runctrl.Step (see patch.csx) will call random_set_seed() with this value
    // instead of the default randomize(), so both clients generate identical maps,
    // bosses, and shop content from the same RNG stream.
    obj_runctrl.seed = _seed;
    global.coop.run_seed = _seed;
    global.coop.run_id = (_run_id != "") ? _run_id : (string(_seed) + "_" + string(current_time));
    if (_host_ide != "") global.coop.host_char_ide = _host_ide;
    if (_guest_ide != "") global.coop.guest_char_ide = _guest_ide;
    obj_runctrl.loading = false;
    obj_runctrl.run_setup = false;
    global.coop.state = "in_run";
    global.coop.peer_disconnected = false;
    global.coop.peer_exited_menu = false;
    global.coop.reconnect_timer = 0;
    global.coop.last_rx_time = current_time;
    global.coop.ping_timer = 180;

    // Starting a brand-new coop run replaces any previous unfinished coop save.
    coop_delete_saved_run();

    // v0.3: mark this as a coop run and apply x2 targets.
    global.coop.is_coop_run = true;
    coop_apply_coop_targets();
    // v0.11: reset game-over guard for the new run (previous run's flag may
    // still be set if user started another coop session without fully resetting).
    global.coop.gameover_broadcasted = false;
    global.coop.pending_gameover = false;
    // v0.18: force-init total_score/global.score so both clients start from
    // identical baselines. Reset the host-authority trackers to undefined —
    // first broadcast fires and establishes new baseline. Also reset the
    // roll_counter so RNG seed derivation starts from 0 each run.
    if (instance_exists(obj_runctrl))
        obj_runctrl.total_score = BigZero();
    global.score = BigZero();
    global.coop.last_sent_score = undefined;
    global.coop.last_sent_pips = undefined;
    global.coop.last_sent_cubes = -1;
    global.coop.last_sent_boss_hp = -1;
    global.coop.last_spend_cubes = undefined;
    global.coop.last_spend_score = undefined;
    global.coop.last_spend_pips = undefined;
    global.coop.my_scoring = false;
    global.coop.peer_scoring = false;
    global.coop.peer_scoring_since = 0;
    global.coop.my_board_pick = undefined;
    global.coop.peer_board_pick = undefined;
    global.coop.board_applied = false;
    global.coop.last_seen_score = undefined;
    global.coop.last_seen_pips = undefined;
    global.coop.roll_counter = 0;
    // v0.33: map-vote init for new run.
    global.coop.my_map_vote = "";
    global.coop.peer_map_vote = "";
    global.coop.map_vote_resolved = false;
    global.coop.map_vote_winner = "";
    global.coop.shared_branch_wins = { flor: -1, lvl: -1, up: false, down: false, from_card: false, popup_shown: false };

    var _inst = instance_create_layer(0, 0, "transition", obj_transition);
    _inst.func = function()
    {
        coop_log("start_run: transition func running; creating obj_deckctrl");
        if (instance_exists(obj_dice))
            instance_destroy(obj_dice);
        instance_create_layer(0, 0, "controllers", obj_deckctrl);
        choose_music();
    };
}

// ============================================================================
// Isolated Co-op Save / Resume & Mid-Run Reconnect System
// ============================================================================

function coop_show_toast(_msg, _frames = 180)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    global.coop.status_toast = string(_msg);
    global.coop.status_toast_timer = _frames;
}

function coop_save_path()
{
    var _prof = (instance_exists(obj_settings) && variable_instance_exists(obj_settings, "profile")) ? obj_settings.profile : 1;
    return game_save_id + "coop_run_" + string(_prof) + ".sav";
}

function coop_delete_saved_run()
{
    var _p = coop_save_path();
    try
    {
        if (file_exists(_p))
            file_delete(_p);
    }
    catch (_e) {}
    if (variable_global_exists("coop") && global.coop != undefined)
        global.coop.local_save_meta = undefined;
    coop_log("deleted coop save: " + _p);
}

// Save the active co-op run into its own isolated file (coop_run_<profile>.sav)
// without touching the player's solo run_<profile>.sav or retrieved_run slot.
function coop_save_current_run()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return false;
    if (!global.coop.is_coop_run) return false;
    if (!instance_exists(obj_runctrl) || !instance_exists(obj_deckctrl) || !instance_exists(obj_shop) || !instance_exists(obj_settings))
        return false;
    if (instance_exists(obj_gameover))
    {
        coop_delete_saved_run();
        return false;
    }
    if (instance_exists(obj_introreward) || instance_exists(obj_shop_hollowoffer) || instance_exists(obj_transition))
        return false;
    if (obj_shop.state == obj_shop.state_map && !instance_exists(obj_map))
        return false;
    if (obj_shop.state == obj_shop.state_booster && !instance_exists(obj_roundreward))
        return false;
    if (!check_if_run_can_be_saved())
        return false;
    // Do not overwrite a clean pre-roll checkpoint with a mid-animation roll state.
    if (obj_deckctrl.state == obj_deckctrl.state_rolling || obj_deckctrl.state == obj_deckctrl.state_rolled)
        return false;

    var _prof_idx = obj_settings.profile - 1;
    var _saved_solo_slot = obj_settings.retrieved_run[_prof_idx];
    var _snap = undefined;
    try
    {
        _snap = save_run(true);
    }
    catch (_e)
    {
        coop_log("coop_save_current_run: save_run(true) failed: " + string(_e));
    }
    // Always restore solo slot in memory so solo Continue is never polluted.
    obj_settings.retrieved_run[_prof_idx] = _saved_solo_slot;

    if (!is_struct(_snap) || !check_if_run_is_valid(_snap))
        return false;

    var _meta = {
        run_id: global.coop.run_id,
        role: global.coop.role,
        seed: global.coop.run_seed,
        host_ide: global.coop.host_char_ide,
        guest_ide: global.coop.guest_char_ide,
        roll_counter: global.coop.roll_counter,
        flor: obj_runctrl.flor,
        level: obj_runctrl.level,
        flor_local_level: obj_runctrl.flor_local_level,
        is_bot_run: global.coop.peer_is_bot,
        state: _snap.state
    };
    _snap.coop_meta = _meta;

    try
    {
        var _json = json_stringify(_snap);
        if (!is_string(_json) || string_length(_json) < 10)
            return false;
        var _buf = buffer_create(1, buffer_grow, 1);
        buffer_write(_buf, buffer_text, _json);
        var _sz = buffer_tell(_buf);
        var _comp = buffer_compress(_buf, 0, _sz);
        buffer_delete(_buf);
        if (_comp < 0)
            return false;
        buffer_save(_comp, coop_save_path());
        buffer_delete(_comp);
        global.coop.local_save_meta = _meta;
        coop_log("saved coop run: id=" + string(_meta.run_id) + " F" + string(_meta.flor) + " L" + string(_meta.level) + " state=" + string(_meta.state));
        return true;
    }
    catch (_e)
    {
        coop_log("coop_save_current_run write failed: " + string(_e));
        return false;
    }
}

function coop_load_saved_run()
{
    var _p = coop_save_path();
    if (!file_exists(_p))
        return undefined;
    try
    {
        var _raw = buffer_load(_p);
        if (_raw < 0) return undefined;
        var _dec = buffer_decompress(_raw);
        buffer_delete(_raw);
        if (_dec < 0) return undefined;
        var _dsz = buffer_get_size(_dec);
        if (_dsz <= 0)
        {
            buffer_delete(_dec);
            return undefined;
        }
        // Copy into a NUL-terminated fixed buffer so buffer_read(..., buffer_text) never reads garbage.
        var _tmp = buffer_create(_dsz + 1, buffer_fixed, 1);
        buffer_copy(_dec, 0, _dsz, _tmp, 0);
        buffer_poke(_tmp, _dsz, buffer_u8, 0);
        buffer_delete(_dec);
        buffer_seek(_tmp, buffer_seek_start, 0);
        var _str = buffer_read(_tmp, buffer_text);
        buffer_delete(_tmp);
        var _data = json_parse(_str);
        if (!is_struct(_data) || !check_if_run_is_valid(_data) || !variable_struct_exists(_data, "coop_meta"))
            return undefined;
        return _data;
    }
    catch (_e)
    {
        coop_log("coop_load_saved_run failed: " + string(_e));
        return undefined;
    }
}

function coop_refresh_local_save_meta()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return undefined;
    var _data = coop_load_saved_run();
    if (_data != undefined && variable_struct_exists(_data, "coop_meta"))
        global.coop.local_save_meta = _data.coop_meta;
    else
        global.coop.local_save_meta = undefined;
    return global.coop.local_save_meta;
}

function coop_send_save_info()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    var _meta = coop_refresh_local_save_meta();
    coop_send({
        type: "COOP_SAVE_INFO",
        has_save: (_meta != undefined),
        meta: (_meta != undefined) ? _meta : {}
    });
}

function coop_can_resume_save()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return false;
    var _loc = global.coop.local_save_meta;
    var _pr = global.coop.peer_save_meta;
    if (!is_struct(_loc) || !is_struct(_pr)) return false;
    if (!variable_struct_exists(_loc, "run_id") || !variable_struct_exists(_pr, "run_id")) return false;
    if (_loc.run_id == "" || _loc.run_id != _pr.run_id) return false;
    // Double-isolation guard: AI (2x) saves and human (4x) saves can never cross-resume
    if (variable_struct_exists(_loc, "is_bot_run") && (_loc.is_bot_run != global.coop.peer_is_bot))
        return false;
    return true;
}

// Build authoritative shared-state snapshot (from Host) for mid-run reconnect or lobby resume.
function coop_build_live_sync(_from_save = undefined)
{
    var _out = {
        run_id: global.coop.run_id,
        seed: global.coop.run_seed,
        host_ide: global.coop.host_char_ide,
        guest_ide: global.coop.guest_char_ide,
        roll_counter: global.coop.roll_counter,
        flor: 1,
        level: 1,
        flor_local_level: 0,
        pips: "0",
        score: "0",
        cubes: 0,
        rolls: 0,
        boss_hp: -1
    };
    if (_from_save != undefined && is_struct(_from_save))
    {
        if (variable_struct_exists(_from_save, "coop_meta"))
        {
            _out.run_id = _from_save.coop_meta.run_id;
            _out.seed = _from_save.coop_meta.seed;
            _out.host_ide = _from_save.coop_meta.host_ide;
            _out.guest_ide = _from_save.coop_meta.guest_ide;
            _out.roll_counter = _from_save.coop_meta.roll_counter;
            _out.flor = _from_save.coop_meta.flor;
            _out.level = _from_save.coop_meta.level;
            _out.flor_local_level = _from_save.coop_meta.flor_local_level;
        }
        if (variable_struct_exists(_from_save, "general"))
        {
            _out.pips = coop_big_to_str(_from_save.general.scored);
            _out.score = coop_big_to_str(_from_save.general.total_score);
            _out.cubes = _from_save.general.cubes;
            _out.rolls = _from_save.general.rolls;
        }
        if (variable_struct_exists(_from_save, "finalbosshp"))
            _out.boss_hp = _from_save.finalbosshp;
        return _out;
    }
    if (instance_exists(obj_runctrl))
    {
        _out.flor = obj_runctrl.flor;
        _out.level = obj_runctrl.level;
        _out.flor_local_level = obj_runctrl.flor_local_level;
        _out.score = coop_big_to_str(obj_runctrl.total_score);
    }
    if (variable_global_exists("score"))
        _out.pips = coop_big_to_str(global.score);
    if (instance_exists(obj_deckctrl))
    {
        _out.cubes = obj_deckctrl.cubes;
        _out.rolls = obj_deckctrl.rolls;
    }
    if (instance_exists(obj_finalboss))
        _out.boss_hp = obj_finalboss.hp;
    return _out;
}

// Apply Host's authoritative shared pool snapshot on Guest (after rejoin or resume).
function coop_apply_live_sync(_msg)
{
    if (!is_struct(_msg)) return;
    if (!instance_exists(obj_runctrl) || !instance_exists(obj_deckctrl)) return;
    try
    {
        if (variable_struct_exists(_msg, "pips"))
            global.score = coop_big_from_str(_msg.pips);
        if (variable_struct_exists(_msg, "score"))
            obj_runctrl.total_score = coop_big_from_str(_msg.score);
        // Cubes are per-player independent: keep local obj_deckctrl.cubes untouched on reconnect/resume.
        if (variable_struct_exists(_msg, "rolls") && is_real(_msg.rolls) && _msg.rolls >= 0)
        {
            obj_deckctrl.rolls = _msg.rolls;
            global.coop.last_sent_rolls = _msg.rolls;
        }
        if (variable_struct_exists(_msg, "roll_counter") && is_real(_msg.roll_counter))
            global.coop.roll_counter = _msg.roll_counter;
        if (variable_struct_exists(_msg, "boss_hp") && is_real(_msg.boss_hp) && _msg.boss_hp >= 1 && instance_exists(obj_finalboss))
            obj_finalboss.hp = _msg.boss_hp;
        coop_rebase();
        coop_log("applied live sync: pips=" + string(global.score) + " cubes=" + string(obj_deckctrl.cubes) + " rolls=" + string(obj_deckctrl.rolls));
    }
    catch (_e)
    {
        coop_log("coop_apply_live_sync failed: " + string(_e));
    }
}

// After a mid-run reconnect, re-broadcast any active local barrier/vote/scoring state
// so neither side gets stuck waiting on a message lost during the disconnect.
function coop_resend_active_barriers()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run || global.coop.socket < 0) return;
    if (global.coop.my_roll_queued && instance_exists(obj_rollbutton))
        coop_send_roll_commit();
    if (global.coop.my_shop_queued && instance_exists(obj_shop_nextround))
        coop_send({ type: "BARRIER_READY", id: "shop" });
    if (global.coop.my_map_vote != "" && instance_exists(obj_map) && obj_map.timed && !obj_map.nextwave)
        coop_send({ type: "MAP_VOTE", vote: global.coop.my_map_vote });
    if (global.coop.my_board_pick != undefined && instance_exists(obj_boardmap))
        coop_send({ type: "BOARD_PICK", pos: global.coop.my_board_pick.pos, branch: global.coop.my_board_pick.branch, role: global.coop.role });
    coop_send({ type: "STATE_SYNC", scoring: global.coop.my_scoring });
}

// Resume an unfinished co-op save from main menu (or after Guest app restart rejoin).
function coop_resume_run(_save_data, _sync_override = undefined)
{
    if (!is_struct(_save_data) || !variable_struct_exists(_save_data, "coop_meta"))
    {
        coop_log("coop_resume_run ABORT: invalid save data");
        return;
    }
    if (instance_exists(obj_transition))
    {
        coop_log("coop_resume_run skipped: transition already active");
        return;
    }
    var _meta = _save_data.coop_meta;
    coop_log("coop_resume_run: id=" + string(_meta.run_id) + " F" + string(_meta.flor) + " L" + string(_meta.level));

    obj_runctrl.loading = true;
    obj_runctrl.run_setup = false;
    global.coop.is_coop_run = true;
    global.coop.state = "in_run";
    global.coop.run_id = _meta.run_id;
    global.coop.run_seed = _meta.seed;
    global.coop.host_char_ide = _meta.host_ide;
    global.coop.guest_char_ide = _meta.guest_ide;
    global.coop.roll_counter = _meta.roll_counter;
    global.coop.peer_disconnected = false;
    global.coop.peer_exited_menu = false;
    global.coop.reconnect_timer = 0;
    global.coop.last_rx_time = current_time;
    global.coop.ping_timer = 180;
    global.coop.last_autosave_key = "";

    // Apply x4 coop targets BEFORE load_run() calls set_target().
    coop_apply_coop_targets();

    global.coop.gameover_broadcasted = false;
    global.coop.pending_gameover = false;
    global.coop.my_scoring = false;
    global.coop.peer_scoring = false;
    global.coop.peer_scoring_since = 0;
    global.coop.my_roll_queued = false;
    global.coop.peer_roll_committed = false;
    global.coop.peer_committed_dice = [];
    global.coop.my_shop_queued = false;
    global.coop.peer_shop_ready_gate = false;
    global.coop.my_board_pick = undefined;
    global.coop.peer_board_pick = undefined;
    global.coop.board_applied = false;
    global.coop.my_map_vote = "";
    global.coop.peer_map_vote = "";
    global.coop.map_vote_resolved = false;
    global.coop.map_vote_winner = "";
    global.coop.shared_branch_wins = { flor: -1, lvl: -1, up: false, down: false, from_card: false, popup_shown: false };
    global.coop.pending_peer_rolls = undefined;

    // Stash payload on global.coop so transition closure can access it cleanly.
    global.coop._resume_payload = _save_data;
    global.coop._resume_sync = _sync_override;

    var _inst = instance_create_layer(0, 0, "transition", obj_transition);
    _inst.func = function()
    {
        coop_log("coop_resume_run: transition func loading coop save");
        if (instance_exists(obj_dice))
            instance_destroy(obj_dice);
        instance_create_layer(0, 0, "controllers", obj_deckctrl);

        var _prof_idx = obj_settings.profile - 1;
        var _orig_solo = obj_settings.retrieved_run[_prof_idx];
        obj_settings.retrieved_run[_prof_idx] = global.coop._resume_payload;
        load_run();
        obj_settings.retrieved_run[_prof_idx] = _orig_solo;

        if (global.coop._resume_sync != undefined)
            coop_apply_live_sync(global.coop._resume_sync);
        else
        {
            coop_rebase();
            if (instance_exists(obj_deckctrl))
                global.coop.last_sent_rolls = obj_deckctrl.rolls;
        }
        global.coop._resume_payload = undefined;
        global.coop._resume_sync = undefined;
        // If this resume was a mid-run rejoin after Guest restarted app, notify Host NOW
        // (after load_run finished and barriers were cleared) so Host sends fresh live sync + barriers.
        if (global.coop._send_rejoin_loaded_after_resume)
        {
            global.coop._send_rejoin_loaded_after_resume = false;
            coop_send({ type: "REJOIN_LOADED", run_id: global.coop.run_id });
        }
        choose_music();
        coop_show_toast("合作存档已读取！", 200);
    };
}

// Periodic checkpoint autosave during active co-op run so even a Round-1 crash has a valid save.
function coop_maybe_autosave()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run || global.coop.state != "in_run") return;
    if (!instance_exists(obj_runctrl) || !instance_exists(obj_deckctrl) || !instance_exists(obj_shop)) return;
    if (instance_exists(obj_gameover) || instance_exists(obj_transition)) return;

    var _clean_battle = (obj_shop.state == obj_shop.state_sleep
        && obj_deckctrl.state == obj_deckctrl.state_menu
        && obj_deckctrl.hand_setup
        && obj_deckctrl.rolls > 0);
    var _clean_shop = (obj_shop.state == obj_shop.state_shop && !obj_shop.opening);
    var _clean_booster = (obj_shop.state == obj_shop.state_booster && instance_exists(obj_roundreward));
    var _clean_map = (obj_shop.state == obj_shop.state_map && instance_exists(obj_map));
    if (!_clean_battle && !_clean_shop && !_clean_booster && !_clean_map) return;

    var _key = string(obj_runctrl.flor) + ":" + string(obj_runctrl.level)
        + ":" + string(obj_shop.state) + ":" + string(obj_deckctrl.rolls);
    if (_key == global.coop.last_autosave_key) return;
    if (coop_save_current_run())
        global.coop.last_autosave_key = _key;
}

// ============================================================================
// Mutual Achievement & Collection Unlock Sync (Co-op Shared Progression)
// ============================================================================

function coop_broadcast_unlock(_utype, _ide)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    if (global.coop._applying_remote_unlock) return;
    if (global.coop.socket < 0 || global.coop.peer_disconnected) return;
    coop_send({
        type: "COOP_UNLOCK",
        utype: string(_utype),
        ide: string(_ide)
    });
}

function coop_apply_remote_unlock(_utype, _ide)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (_ide == "" || _utype == "") return;
    try
    {
        var _elem = undefined;
        var _need = false;
        if (_utype == "dice")
        {
            _elem = get_dice(_ide);
            if (is_struct(_elem) && variable_struct_exists(_elem, "status") && _elem.status == "locked")
                _need = true;
        }
        else if (_utype == "ring")
        {
            _elem = get_ring(_ide);
            if (is_struct(_elem) && variable_struct_exists(_elem, "status") && _elem.status == "locked")
                _need = true;
        }
        else if (_utype == "card")
        {
            _elem = get_card(_ide);
            if (is_struct(_elem) && variable_struct_exists(_elem, "status") && _elem.status == "locked")
                _need = true;
        }
        else if (_utype == "char")
        {
            _elem = get_char(_ide);
            if (is_struct(_elem) && variable_struct_exists(_elem, "status_lock") && _elem.status_lock == "locked")
                _need = true;
        }
        else if (_utype == "challenge")
        {
            _elem = get_challenge(_ide);
            if (is_struct(_elem) && variable_struct_exists(_elem, "status") && _elem.status == 0)
                _need = true;
        }
        if (_need && _elem != undefined)
        {
            global.coop._applying_remote_unlock = true;
            try
            {
                unlock(_elem, _utype, false, false);
                if (_utype == "challenge")
                    _elem.status = 1;
                coop_log("remote unlock applied: " + _utype + "/" + _ide);
            }
            catch (_e2)
            {
                coop_log("remote unlock error: " + string(_e2));
            }
            global.coop._applying_remote_unlock = false;
        }
    }
    catch (_e)
    {
        global.coop._applying_remote_unlock = false;
        coop_log("coop_apply_remote_unlock failed: " + string(_e));
    }
}

function coop_broadcast_collect(_ctype, _ide)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (!global.coop.is_coop_run) return;
    if (global.coop._applying_remote_collect) return;
    if (global.coop.socket < 0 || global.coop.peer_disconnected) return;
    coop_send({
        type: "COOP_COLLECT",
        ctype: string(_ctype),
        ide: string(_ide)
    });
}

function coop_mark_local_collected(_ctype, _ide, _from_remote = false)
{
    if (_ide == "" || _ide == "none") return false;
    var _changed = false;
    try
    {
        if (_ctype == "dice" && variable_global_exists("dicelist"))
        {
            for (var i = 0; i < array_length(global.dicelist); i++)
            {
                if (global.dicelist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.dicelist[i], "status") && global.dicelist[i].status == "unseen")
                    {
                        global.dicelist[i].status = "new";
                        _changed = true;
                    }
                    break;
                }
            }
        }
        else if (_ctype == "ring" && variable_global_exists("ringlist"))
        {
            for (var i = 0; i < array_length(global.ringlist); i++)
            {
                if (global.ringlist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.ringlist[i], "status") && global.ringlist[i].status == "unseen")
                    {
                        global.ringlist[i].status = "new";
                        _changed = true;
                    }
                    break;
                }
            }
        }
        else if (_ctype == "card" && variable_global_exists("cardlist"))
        {
            for (var i = 0; i < array_length(global.cardlist); i++)
            {
                if (global.cardlist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.cardlist[i], "status") && global.cardlist[i].status == "unseen")
                    {
                        global.cardlist[i].status = "new";
                        _changed = true;
                    }
                    break;
                }
            }
        }
        else if (_ctype == "enchant" && variable_global_exists("enchantlist"))
        {
            for (var i = 0; i < array_length(global.enchantlist); i++)
            {
                if (global.enchantlist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.enchantlist[i], "status") && global.enchantlist[i].status == "unseen")
                    {
                        global.enchantlist[i].status = "new";
                        _changed = true;
                    }
                    break;
                }
            }
        }
        else if (_ctype == "curse" && variable_global_exists("curselist"))
        {
            for (var i = 0; i < array_length(global.curselist); i++)
            {
                if (global.curselist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.curselist[i], "status") && global.curselist[i].status == "unseen")
                    {
                        global.curselist[i].status = "new";
                        _changed = true;
                    }
                    break;
                }
            }
        }
        else if (_ctype == "boss" && variable_global_exists("bosslist"))
        {
            for (var i = 0; i < array_length(global.bosslist); i++)
            {
                if (global.bosslist[i].ide == _ide)
                {
                    if (variable_struct_exists(global.bosslist[i], "status") && global.bosslist[i].status == "unseen")
                    {
                        global.bosslist[i].status = "seen";
                        _changed = true;
                    }
                    break;
                }
            }
        }
    }
    catch (_e) {}

    if (_changed)
    {
        coop_log("collection discovered (" + (_from_remote ? "peer" : "local") + "): " + _ctype + "/" + _ide);
        try { save_master(false, true, false); } catch (_es) {}
        if (!_from_remote)
            coop_broadcast_collect(_ctype, _ide);
    }
    return _changed;
}

function coop_process_pending_unlocks()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (is_array(global.coop.pending_unlocks) && array_length(global.coop.pending_unlocks) > 0)
    {
        var _ul = global.coop.pending_unlocks;
        global.coop.pending_unlocks = [];
        for (var i = 0; i < array_length(_ul); i++)
            coop_apply_remote_unlock(_ul[i].utype, _ul[i].ide);
    }
    if (is_array(global.coop.pending_collects) && array_length(global.coop.pending_collects) > 0)
    {
        var _cl = global.coop.pending_collects;
        global.coop.pending_collects = [];
        global.coop._applying_remote_collect = true;
        for (var i = 0; i < array_length(_cl); i++)
            coop_mark_local_collected(_cl[i].ctype, _cl[i].ide, true);
        global.coop._applying_remote_collect = false;
    }
}

// Host initiates resuming the matched coop save for both players.
function coop_host_start_resume()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return false;
    if (global.coop.role != "host") return false;
    if (!coop_can_resume_save()) return false;
    var _save = coop_load_saved_run();
    if (_save == undefined) return false;
    var _sync = coop_build_live_sync(_save);
    _sync.type = "RUN_RESUME";
    coop_send(_sync);
    coop_resume_run(_save, undefined);
    return true;
}

// Handle unexpected peer disconnect (socket close or heartbeat timeout).
// During an active co-op run, preserve the run + auto-save and wait/auto-reconnect!
function coop_handle_peer_disconnect(_reason)
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    coop_log("handle_peer_disconnect: reason=" + string(_reason) + " state=" + global.coop.state + " in_run=" + string(global.coop.is_coop_run));

    if (global.coop.is_coop_run && global.coop.state == "in_run")
    {
        coop_save_current_run();
        if (global.coop.socket >= 0)
        {
            network_destroy(global.coop.socket);
            global.coop.socket = -1;
        }
        global.coop.rx_filled = 0;
        global.coop.peer_present = false;
        global.coop.peer_disconnected = true;
        global.coop.peer_scoring = false;
        global.coop.peer_scoring_since = 0;

        if (global.coop.role == "host" && global.coop.net_mode == "direct")
        {
            // Keep server_socket + UDP beacon alive so Guest can seamlessly reconnect.
            if (global.coop.server_socket < 0)
                global.coop.server_socket = network_create_server_raw(network_socket_tcp, coop_relay_port(), 2);
            if (global.coop.udp_beacon_socket < 0)
                global.coop.udp_beacon_socket = network_create_socket(network_socket_udp);
            global.coop.beacon_timer = 0;
        }
        else if (global.coop.role == "guest" && global.coop.net_mode == "direct")
        {
            global.coop.reconnect_timer = 120; // auto-retry every 2s
        }
        return;
    }

    // Lobby disconnect handling.
    if (global.coop.net_mode == "direct" && global.coop.role == "host" && global.coop.state == "paired" && !global.coop.is_coop_run)
    {
        if (global.coop.socket >= 0)
        {
            network_destroy(global.coop.socket);
            global.coop.socket = -1;
        }
        global.coop.rx_filled = 0;
        global.coop.peer_present = false;
        global.coop.peer_char_ide = "";
        global.coop.peer_ready = false;
        global.coop.my_ready = false;
        global.coop.peer_save_meta = undefined;
        global.coop.state = "paired_wait";
        global.coop.last_error = "队友已断开，等待重新加入";
    }
    else
    {
        coop_disconnect();
        global.coop.last_error = (_reason != "") ? _reason : "连接已断开";
    }
}

// Called from back_to_menu() right after obj_runctrl.total_score = BigZero().
// Cleanly notifies peer, closes sockets, restores solo 1x targets, and refreshes save meta.
function coop_on_back_to_menu()
{
    if (!variable_global_exists("coop") || global.coop == undefined) return;
    if (global.coop.is_coop_run)
    {
        coop_rebase();
        if (global.coop.socket >= 0 && !global.coop.peer_disconnected)
            coop_send({ type: "PEER_EXIT_MENU" });
        coop_disconnect();
        // Restore 1x solo targets so subsequent single-player runs aren't stuck at 4x!
        coop_apply_coop_targets();
        coop_refresh_local_save_meta();
    }
}
