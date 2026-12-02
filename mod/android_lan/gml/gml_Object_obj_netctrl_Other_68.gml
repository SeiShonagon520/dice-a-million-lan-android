// Async Networking event. async_load is a ds_map in this game's GMS2 runtime.

var _type = ds_map_find_value(async_load, "type");
var _sock = ds_map_find_value(async_load, "id");

// 1. Direct LAN Host: accept incoming TCP guest on server_socket.
if (global.coop.server_socket >= 0 && _sock == global.coop.server_socket)
{
    if (_type == network_type_connect)
    {
        var _client_sock = ds_map_find_value(async_load, "socket");
        var _client_ip = ds_map_exists(async_load, "ip") ? string(ds_map_find_value(async_load, "ip")) : "";
        if (global.coop.socket >= 0)
        {
            coop_log("direct host: rejecting extra client " + _client_ip);
            network_destroy(_client_sock);
            exit;
        }
        global.coop.socket = _client_sock;
        global.coop.rx_filled = 0;
        global.coop.peer_present = true;
        global.coop.peer_is_bot = false;
        global.coop.last_rx_time = current_time;
        global.coop.ping_timer = 180;
        global.coop.last_error = "";
        if (global.coop.is_coop_run && global.coop.state == "in_run")
        {
            // Mid-run reconnect from Guest (either silent retry or restarted app).
            global.coop.peer_disconnected = false;
            global.coop.peer_exited_menu = false;
            coop_log("direct host: guest reconnected mid-run from " + _client_ip + " sock=" + string(_client_sock));
            var _offer = coop_build_live_sync();
            _offer.type = "RUN_SYNC_OFFER";
            coop_send(_offer);
            coop_resend_active_barriers();
        }
        else
        {
            global.coop.state = "paired";
            global.coop.peer_save_meta = undefined;
            coop_log("direct host: guest connected from " + _client_ip + " sock=" + string(_client_sock));
            coop_send_save_info();
        }
    }
    exit;
}

// 2. Direct LAN Browse: receive UDP beacons from hosts on the same Wi-Fi/hotspot.
if (global.coop.udp_listen_socket >= 0 && _sock == global.coop.udp_listen_socket)
{
    if (_type == network_type_data)
    {
        var _ubuf = ds_map_find_value(async_load, "buffer");
        var _usz = ds_map_find_value(async_load, "size");
        var _uip = ds_map_exists(async_load, "ip") ? string(ds_map_find_value(async_load, "ip")) : "";
        if (_usz > 0 && _usz < 1024)
        {
            try
            {
                var _tmp = buffer_create(_usz + 1, buffer_fixed, 1);
                buffer_copy(_ubuf, 0, _usz, _tmp, 0);
                buffer_poke(_tmp, _usz, buffer_u8, 0);
                buffer_seek(_tmp, buffer_seek_start, 0);
                var _ustr = buffer_read(_tmp, buffer_text);
                buffer_delete(_tmp);
                var _umsg = json_parse(_ustr);
                if (is_struct(_umsg) && variable_struct_exists(_umsg, "type") && _umsg.type == "DICE_LAN_BEACON")
                {
                    if (_uip == "" && variable_struct_exists(_umsg, "host_ip"))
                        _uip = string(_umsg.host_ip);
                    if (_uip == "") exit;
                    var _uport = variable_struct_exists(_umsg, "port") ? _umsg.port : coop_relay_port();
                    var _uinrun = variable_struct_exists(_umsg, "in_run") && _umsg.in_run;
                    var _urunid = variable_struct_exists(_umsg, "run_id") ? string(_umsg.run_id) : "";
                    var _uflor = variable_struct_exists(_umsg, "flor") ? _umsg.flor : 0;
                    var _ulvl = variable_struct_exists(_umsg, "level") ? _umsg.level : 0;
                    var _found = false;
                    for (var _li = 0; _li < array_length(global.coop.lan_hosts); _li++)
                    {
                        if (global.coop.lan_hosts[_li].ip == _uip)
                        {
                            global.coop.lan_hosts[_li].port = _uport;
                            global.coop.lan_hosts[_li].last_seen = current_time;
                            global.coop.lan_hosts[_li].in_run = _uinrun;
                            global.coop.lan_hosts[_li].run_id = _urunid;
                            global.coop.lan_hosts[_li].flor = _uflor;
                            global.coop.lan_hosts[_li].level = _ulvl;
                            _found = true;
                            break;
                        }
                    }
                    if (!_found)
                    {
                        array_push(global.coop.lan_hosts, {
                            ip: _uip,
                            port: _uport,
                            last_seen: current_time,
                            in_run: _uinrun,
                            run_id: _urunid,
                            flor: _uflor,
                            level: _ulvl
                        });
                        coop_log("LAN host discovered: " + _uip + ":" + string(_uport) + " in_run=" + string(_uinrun));
                    }
                }
            }
            catch (_e) {}
        }
    }
    exit;
}

if (_sock != global.coop.socket)
    exit;

switch (_type)
{
    case network_type_non_blocking_connect:
    {
        var _succ = ds_map_find_value(async_load, "succeeded");
        global.coop.connect_started_at = 0;
        if (_succ)
        {
            if (global.coop.net_mode == "direct")
            {
                global.coop.role = "guest";
                global.coop.peer_present = true;
                global.coop.peer_is_bot = false;
                global.coop.last_rx_time = current_time;
                global.coop.ping_timer = 180;
                global.coop.last_error = "";
                if (global.coop.is_coop_run && global.coop.state == "in_run")
                {
                    // Mid-run silent auto-reconnect succeeded!
                    global.coop.peer_disconnected = false;
                    global.coop.peer_exited_menu = false;
                    global.coop.reconnect_timer = 0;
                    coop_log("direct TCP mid-run reconnect succeeded -> sending REJOIN");
                    coop_send({ type: "REJOIN", run_id: global.coop.run_id });
                }
                else
                {
                    global.coop.state = "paired";
                    global.coop.peer_save_meta = undefined;
                    coop_log("direct TCP connected -> state=paired");
                    coop_send_save_info();
                }
            }
            else
            {
                global.coop.connect_started_at = current_time;
                coop_log("tcp connected; sending HELLO");
                coop_on_connected();
            }
        }
        else
        {
            if (global.coop.socket >= 0)
            {
                network_destroy(global.coop.socket);
                global.coop.socket = -1;
            }
            global.coop.rx_filled = 0;
            if (global.coop.is_coop_run && global.coop.state == "in_run")
            {
                // Keep waiting & auto-retry in 2.5s.
                global.coop.peer_disconnected = true;
                global.coop.reconnect_timer = 150;
                coop_log("in_run auto-reconnect attempt failed, retrying in 2.5s");
            }
            else
            {
                global.coop.last_error = (global.coop.net_mode == "relay")
                    ? "无法连接云端服务器，请检查网络"
                    : "连接失败，请确认房主 IP";
                global.coop.state = "idle";
                coop_log("tcp connect FAILED");
            }
        }
        break;
    }
    case network_type_data:
    {
        var _rx = ds_map_find_value(async_load, "buffer");
        var _sz = ds_map_find_value(async_load, "size");
        global.coop.last_rx_time = current_time;
        coop_rx_append(_rx, _sz);
        while (true)
        {
            var _msg = coop_rx_try_pop();
            if (_msg == undefined)
                break;
            var _t = variable_struct_get(_msg, "type");
            if (_t != "PING" && _t != "PONG")
                coop_log_json("rx msg", _msg);
            if (_t == "PING")
            {
                coop_send({ type: "PONG", t: variable_struct_exists(_msg, "t") ? _msg.t : 0 });
            }
            else if (_t == "PONG")
            {
                // last_rx_time already updated above.
            }
            else if (_t == "COOP_SAVE_INFO")
            {
                if (variable_struct_exists(_msg, "has_save") && _msg.has_save && variable_struct_exists(_msg, "meta"))
                    global.coop.peer_save_meta = _msg.meta;
                else
                    global.coop.peer_save_meta = undefined;
            }
            else if (_t == "ROOM")
            {
                global.coop.connect_started_at = 0;
                global.coop.role = _msg.role;
                global.coop.code = _msg.code;
                global.coop.last_rx_time = current_time;
                global.coop.ping_timer = 180;
                global.coop.last_error = "";
                // Guest receives ROOM only when a host was already waiting -> paired immediately.
                // Host receives ROOM on create and must still wait for PEER_JOINED.
                if (_msg.role == "guest")
                {
                    global.coop.peer_present = true;
                    global.coop.peer_is_bot = false;
                    global.coop.peer_save_meta = undefined;
                    global.coop.state = "paired";
                    coop_log("state -> paired (role=guest, host was waiting)");
                    coop_send_save_info();
                }
                else
                {
                    global.coop.state = "paired_wait";
                    coop_log("state -> paired_wait (role=host, code=" + global.coop.code + ")");
                }
            }
            else if (_t == "PEER_JOINED")
            {
                global.coop.peer_present = true;
                global.coop.peer_is_bot = (variable_struct_exists(_msg, "is_bot") && _msg.is_bot);
                global.coop.peer_save_meta = undefined;
                global.coop.peer_char_ide = "";
                global.coop.peer_ready = false;
                global.coop.last_rx_time = current_time;
                global.coop.ping_timer = 180;
                global.coop.last_error = "";
                global.coop.state = "paired";
                coop_log("state -> paired (PEER_JOINED is_bot=" + string(global.coop.peer_is_bot) + ")");
                coop_send_save_info();
                if (global.coop.my_char_ide != "")
                    coop_send({ type: "CHAR_PICK", ide: global.coop.my_char_ide });
            }
            else if (_t == "PEER_LEFT")
            {
                if (global.coop.state == "in_run" && global.coop.is_coop_run)
                {
                    coop_handle_peer_disconnect("队友已断开");
                }
                else
                {
                    global.coop.peer_present = false;
                    global.coop.peer_is_bot = false;
                    global.coop.peer_char_ide = "";
                    global.coop.peer_ready = false;
                    global.coop.my_ready = false;
                    global.coop.peer_save_meta = undefined;
                    global.coop.state = "paired_wait";
                    coop_log("state -> paired_wait (PEER_LEFT)");
                }
            }
            else if (_t == "ERROR")
            {
                global.coop.last_error = _msg.msg;
                if (global.coop.state == "connecting" || global.coop.state == "connected")
                {
                    if (global.coop.socket >= 0)
                    {
                        network_destroy(global.coop.socket);
                        global.coop.socket = -1;
                    }
                    global.coop.state = "idle";
                }
                coop_log("relay ERROR: " + string(_msg.msg));
            }
            else if (_t == "CHAR_PICK")
            {
                global.coop.peer_char_ide = _msg.ide;
                coop_log("peer picked char: " + _msg.ide);
            }
            else if (_t == "READY")
            {
                global.coop.peer_ready = _msg.state;
                coop_log("peer ready=" + string(_msg.state));
            }
            else if (_t == "RUN_START")
            {
                coop_log("RUN_START received, deferring to next Step");
                if (global.coop.role == "guest")
                {
                    global.coop.pending_run = {
                        char_ide: _msg.guest_ide,
                        host_ide: variable_struct_exists(_msg, "host_ide") ? _msg.host_ide : "",
                        guest_ide: _msg.guest_ide,
                        difficulty: _msg.difficulty,
                        seed: _msg.seed,
                        run_id: variable_struct_exists(_msg, "run_id") ? _msg.run_id : ""
                    };
                }
                else
                {
                    coop_log("RUN_START ignored (host already started locally)");
                }
            }
            else if (_t == "RUN_RESUME")
            {
                // Host initiated resuming the matched coop save from the lobby.
                if (global.coop.role == "guest")
                {
                    var _sv = coop_load_saved_run();
                    if (_sv != undefined && variable_struct_exists(_sv, "coop_meta")
                        && variable_struct_exists(_msg, "run_id")
                        && _sv.coop_meta.run_id == _msg.run_id)
                    {
                        global.coop.pending_resume = { save_data: _sv, sync_override: _msg };
                    }
                    else
                    {
                        global.coop.last_error = "本地合作存档不一致，无法继续";
                        coop_log("RUN_RESUME rejected: local save mismatch");
                    }
                }
            }
            else if (_t == "RUN_SYNC_OFFER")
            {
                // Host accepted our connection while Host is already in an active co-op run.
                if (global.coop.is_coop_run && global.coop.state == "in_run")
                {
                    // Guest was still in-run and reconnected.
                    global.coop.peer_disconnected = false;
                    global.coop.peer_exited_menu = false;
                    global.coop.pending_live_sync = _msg;
                    coop_resend_active_barriers();
                    coop_show_toast("已重新连接，进度已同步！", 200);
                }
                else
                {
                    // Guest restarted app and tapped Host's in-run room from Lobby!
                    var _sv = coop_load_saved_run();
                    if (_sv != undefined && variable_struct_exists(_sv, "coop_meta")
                        && variable_struct_exists(_msg, "run_id")
                        && _sv.coop_meta.run_id == _msg.run_id)
                    {
                        coop_log("RUN_SYNC_OFFER matched local coop save -> resuming into live match!");
                        global.coop._send_rejoin_loaded_after_resume = true;
                        global.coop.pending_resume = { save_data: _sv, sync_override: _msg };
                    }
                    else
                    {
                        coop_log("RUN_SYNC_OFFER: no matching local save for run_id=" + string(variable_struct_exists(_msg, "run_id") ? _msg.run_id : ""));
                        coop_disconnect();
                        global.coop.last_error = "本地无该局存档，无法重连加入";
                    }
                }
            }
            else if (_t == "REJOIN")
            {
                // Guest reconnected mid-run and sent REJOIN.
                if (global.coop.role == "host")
                {
                    if (global.coop.is_coop_run && global.coop.state == "in_run")
                    {
                        global.coop.peer_disconnected = false;
                        global.coop.peer_exited_menu = false;
                        var _ok = coop_build_live_sync();
                        _ok.type = "REJOIN_OK";
                        coop_send(_ok);
                        coop_resend_active_barriers();
                        coop_show_toast("队友已重新连接！", 200);
                    }
                    else
                    {
                        coop_send({ type: "REJOIN_HOST_IN_LOBBY" });
                        global.coop.last_error = "队友在旧对局中，请让队友先返回主菜单再加入";
                    }
                }
            }
            else if (_t == "REJOIN_OK")
            {
                global.coop.peer_disconnected = false;
                global.coop.peer_exited_menu = false;
                global.coop.pending_live_sync = _msg;
                coop_resend_active_barriers();
                coop_show_toast("已重新连接，进度已同步！", 200);
            }
            else if (_t == "REJOIN_LOADED")
            {
                global.coop.peer_disconnected = false;
                global.coop.peer_exited_menu = false;
                if (global.coop.role == "host" && global.coop.is_coop_run && global.coop.state == "in_run")
                {
                    var _ok2 = coop_build_live_sync();
                    _ok2.type = "REJOIN_OK";
                    coop_send(_ok2);
                }
                coop_resend_active_barriers();
                coop_show_toast("队友已重回对局！", 200);
            }
            else if (_t == "REJOIN_HOST_IN_LOBBY")
            {
                coop_save_current_run();
                if (global.coop.socket >= 0)
                {
                    network_destroy(global.coop.socket);
                    global.coop.socket = -1;
                }
                global.coop.peer_disconnected = true;
                global.coop.peer_exited_menu = true;
                global.coop.reconnect_timer = 0;
                coop_show_toast("房主已回主菜单，进度已保存", 240);
            }
            else if (_t == "PEER_EXIT_MENU")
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
                global.coop.peer_exited_menu = true;
                global.coop.reconnect_timer = 0;
                coop_show_toast("队友已返回主菜单，合作进度已保存", 240);
            }
            else if (_t == "SCORE_SET")
            {
                // v0.18 — host-authoritative absolute-value score sync.
                coop_guest_apply_score_set(_msg);
            }
            else if (_t == "SPEND")
            {
                // v0.22 — peer spent cubes/score/pips (shop or donation).
                coop_apply_spend(_msg);
            }
            else if (_t == "STATE_SYNC")
            {
                // v0.23 — peer flipped scoring / not-scoring. Used for the
                // round-end WAITING overlay rendered by obj_netctrl.Draw_64.
                if (variable_struct_exists(_msg, "scoring"))
                {
                    var _was_scoring = global.coop.peer_scoring;
                    global.coop.peer_scoring = _msg.scoring;
                    // v0.26: timestamp when peer ENTERS scoring (for timeout).
                    // Reset when they leave so the next round's check starts clean.
                    if (_msg.scoring && !_was_scoring)
                        global.coop.peer_scoring_since = current_time;
                    else if (!_msg.scoring)
                        global.coop.peer_scoring_since = 0;
                }
            }
            else if (_t == "BOARD_PICK")
            {
                // v0.23 — peer clicked a map branch. Store; will be applied
                // once both sides have picked (see obj_netctrl.Step_0).
                if (variable_struct_exists(_msg, "pos")
                    && variable_struct_exists(_msg, "branch"))
                {
                    global.coop.peer_board_pick = { pos: _msg.pos, branch: _msg.branch };
                    global.coop.board_applied = false;
                }
            }
            else if (_t == "MAP_VOTE")
            {
                // v0.33 — peer voted roll or skip on the obj_map screen.
                // Try to resolve now (in case local already voted).
                if (variable_struct_exists(_msg, "vote"))
                {
                    global.coop.peer_map_vote = _msg.vote;
                    coop_log("map vote rx: peer=" + _msg.vote);
                    coop_map_vote_try_resolve();
                }
            }
            else if (_t == "MAP_VOTE_CLEAR")
            {
                coop_log("map vote cleared by peer leaving map");
                global.coop.peer_map_vote = "";
                if (!global.coop.map_vote_resolved)
                    global.coop.my_map_vote = "";
            }
            else if (_t == "MAP_BRANCH_CARD")
            {
                var _bf = variable_struct_exists(_msg, "flor") ? _msg.flor : -1;
                var _bl = variable_struct_exists(_msg, "lvl") ? _msg.lvl : -1;
                coop_log("rx MAP_BRANCH_CARD F" + string(_bf) + " L" + string(_bl));
                coop_record_branch_win(_bf, _bl, true, true, true);
            }
            else if (_t == "MAP_BRANCH_WIN")
            {
                var _wf = variable_struct_exists(_msg, "flor") ? _msg.flor : -1;
                var _wl = variable_struct_exists(_msg, "lvl") ? _msg.lvl : -1;
                var _wd = variable_struct_exists(_msg, "dir") ? _msg.dir : -1;
                coop_log("rx MAP_BRANCH_WIN F" + string(_wf) + " L" + string(_wl) + " dir=" + string(_wd));
                coop_record_branch_win(_wf, _wl, (_wd == 0), (_wd == 1), false);
            }
            else if (_t == "STATE" || _t == "DELTA")
            {
                // v0.18 legacy — silently drop frames from pre-v0.18 peers.
            }
            else if (_t == "ROLL_COMMIT")
            {
                // v0.17 — peer sent list of their selected dice + signal ready
                // for the "roll" barrier. Actual spawn (coop_inject_peer_dice)
                // is deferred to coop_barrier_passed("roll") so it runs on the
                // main thread, not inside the async event.
                coop_receive_roll_commit(_msg);
            }
            else if (_t == "ROLL_DIE" || _t == "CLEAR_ROLL")
            {
                // v0.17 legacy — no-op. Old mod versions on peer side may still
                // emit these during the handshake transition. Silently drop.
            }
            else if (_t == "GAME_OVER")
            {
                // Peer's run ended (win or loss). Defer instance creation
                // to Step to avoid async-event spawn hazards. v0.24 H1:
                // capture winmode so a host WIN doesn't render as guest LOSS.
                global.coop.pending_gameover = true;
                global.coop.pending_gameover_winmode = variable_struct_exists(_msg, "winmode") && _msg.winmode;
            }
            else if (_t == "LOBBIES")
            {
                // v0.27 — relay's response to LIST_REQUEST during browse mode.
                var _codes = variable_struct_exists(_msg, "codes") ? _msg.codes : [];
                global.coop.lobby_list = _codes;
            }
            else if (_t == "ROLLS")
            {
                // v0.13 — peer's current obj_deckctrl.rolls. Step will average
                // with ours and apply + rebroadcast (converges in 1 round trip).
                var _pr = variable_struct_exists(_msg, "rolls") ? _msg.rolls : undefined;
                if (_pr != undefined)
                    global.coop.pending_peer_rolls = _pr;
            }
            else if (_t == "BARRIER_READY")
            {
                // v0.8 — peer has clicked and is waiting for us. Set the gate flag so
                // our button's Step will see both signals and fire the action.
                var _id = variable_struct_exists(_msg, "id") ? _msg.id : "";
                if (_id == "roll") global.coop.peer_roll_ready_gate = true;
                else if (_id == "shop") global.coop.peer_shop_ready_gate = true;
                else coop_log("unknown barrier id: " + string(_id));
            }
            else if (_t == "COOP_UNLOCK")
            {
                if (variable_struct_exists(_msg, "utype") && variable_struct_exists(_msg, "ide"))
                    array_push(global.coop.pending_unlocks, { utype: string(_msg.utype), ide: string(_msg.ide) });
            }
            else if (_t == "COOP_COLLECT")
            {
                if (variable_struct_exists(_msg, "ctype") && variable_struct_exists(_msg, "ide"))
                    array_push(global.coop.pending_collects, { ctype: string(_msg.ctype), ide: string(_msg.ide) });
            }
            else
            {
                coop_log("unknown msg type: " + string(_t));
            }
        }
        break;
    }
    case network_type_disconnect:
    {
        coop_log("socket closed by peer/relay");
        coop_handle_peer_disconnect("队友已断开连接");
        break;
    }
    default:
    {
        coop_log("async net: unhandled type=" + string(_type));
    }
}
