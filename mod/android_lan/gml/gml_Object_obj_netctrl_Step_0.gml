// Direct LAN P2P: broadcast UDP discovery beacon every ~1s while host waits for a peer
// (both in lobby and while waiting for a disconnected peer to rejoin mid-run).
if (global.coop.net_mode == "direct" && global.coop.role == "host"
    && (global.coop.state == "paired_wait"
        || (global.coop.state == "in_run" && global.coop.is_coop_run && global.coop.peer_disconnected && !global.coop.peer_exited_menu)))
{
    global.coop.beacon_timer -= 1;
    if (global.coop.beacon_timer <= 0)
    {
        global.coop.beacon_timer = 60;
        coop_send_lan_beacon();
    }
}

// Toast countdown.
if (global.coop.status_toast_timer > 0)
{
    global.coop.status_toast_timer -= 1;
    if (global.coop.status_toast_timer <= 0)
        global.coop.status_toast = "";
}

// TCP connect & cloud handshake timeout (8s) so a bad IP or hung relay never freezes the lobby.
if ((global.coop.state == "connecting" || (global.coop.net_mode == "relay" && global.coop.state == "connected"))
    && global.coop.connect_started_at > 0
    && (current_time - global.coop.connect_started_at > 8000))
{
    coop_log("TCP/handshake timeout (8s) state=" + string(global.coop.state));
    if (global.coop.socket >= 0)
    {
        network_destroy(global.coop.socket);
        global.coop.socket = -1;
    }
    global.coop.connect_started_at = 0;
    global.coop.state = "idle";
    global.coop.last_error = (global.coop.net_mode == "relay")
        ? "连接云端超时，请检查网络"
        : "连接超时，请确认房主 IP 与同一热点";
}

// Heartbeat PING/PONG & silent-drop detection (12s timeout) during paired, in_run, or cloud waiting.
if ((global.coop.state == "paired" || global.coop.state == "in_run"
     || (global.coop.net_mode == "relay" && (global.coop.state == "paired_wait" || global.coop.state == "browsing")))
    && global.coop.socket >= 0
    && !global.coop.peer_disconnected)
{
    if (global.coop.last_rx_time == 0)
        global.coop.last_rx_time = current_time;
    global.coop.ping_timer -= 1;
    if (global.coop.ping_timer <= 0)
    {
        global.coop.ping_timer = 180; // every ~3 seconds
        coop_send({ type: "PING", t: current_time });
    }
    if (current_time - global.coop.last_rx_time > 12000)
    {
        coop_log("heartbeat timeout (>12s without rx)");
        coop_handle_peer_disconnect("连接超时");
    }
}

// Guest mid-run auto-reconnect timer (only if Host didn't intentionally exit to menu).
if (global.coop.is_coop_run
    && global.coop.state == "in_run"
    && global.coop.role == "guest"
    && global.coop.net_mode == "direct"
    && global.coop.peer_disconnected
    && !global.coop.peer_exited_menu
    && global.coop.socket < 0)
{
    global.coop.reconnect_timer -= 1;
    if (global.coop.reconnect_timer <= 0)
    {
        global.coop.reconnect_timer = 180;
        coop_reconnect_direct_in_run();
    }
}
else if (global.coop.is_coop_run
    && global.coop.state == "in_run"
    && global.coop.role == "guest"
    && global.coop.peer_disconnected
    && global.coop.socket >= 0
    && global.coop.connect_started_at > 0
    && (current_time - global.coop.connect_started_at > 6000))
{
    // In-run reconnect attempt timed out: clean socket and retry next cycle.
    network_destroy(global.coop.socket);
    global.coop.socket = -1;
    global.coop.connect_started_at = 0;
    global.coop.reconnect_timer = 120;
}

// Prune stale discovered LAN hosts (>5s since last beacon).
if (global.coop.state == "browsing" && array_length(global.coop.lan_hosts) > 0)
{
    var _now = current_time;
    for (var _hi = array_length(global.coop.lan_hosts) - 1; _hi >= 0; _hi--)
    {
        if (_now - global.coop.lan_hosts[_hi].last_seen > 5000)
            array_delete(global.coop.lan_hosts, _hi, 1);
    }
}

// Consume any pending run-start payload on the main thread (outside the async event).
if (global.coop.pending_run != undefined)
{
    var _p = global.coop.pending_run;
    global.coop.pending_run = undefined;
    coop_log("Step: consuming deferred RUN_START (char=" + _p.char_ide + ", seed=" + string(_p.seed) + ")");
    var _char = coop_find_char_by_ide(_p.char_ide);
    var _rid = variable_struct_exists(_p, "run_id") ? _p.run_id : "";
    var _hide = variable_struct_exists(_p, "host_ide") ? _p.host_ide : "";
    var _gide = variable_struct_exists(_p, "guest_ide") ? _p.guest_ide : _p.char_ide;
    coop_start_run(_char, _p.difficulty, _p.seed, _rid, _hide, _gide);
}

// Consume deferred coop save resume / mid-run rejoin load on the main thread.
if (global.coop.pending_resume != undefined)
{
    var _pr = global.coop.pending_resume;
    global.coop.pending_resume = undefined;
    coop_resume_run(_pr.save_data, _pr.sync_override);
}

// Consume deferred live shared-state sync on the main thread.
if (global.coop.pending_live_sync != undefined)
{
    var _ls = global.coop.pending_live_sync;
    global.coop.pending_live_sync = undefined;
    coop_apply_live_sync(_ls);
}

// Consume deferred mutual achievement unlocks & collection discoveries on the main thread.
coop_process_pending_unlocks();

// Apply shared extra-branch triggers (peer's "reward" card or dice-roll branch win) on the main thread.
coop_sync_branch_wins_tick();

// Periodic checkpoint autosave during active co-op run (guards mid-roll / transition).
coop_maybe_autosave();

// Defensive cleanup: clear stale LOCAL barrier / vote flags once we have moved to an incompatible phase.
// Never blindly wipe peer_* flags during transitions where a faster teammate can pre-click 1-2s early;
// peer_map_vote / peer_board_pick are only wiped once battle actively enters rolling/rolled.
if (global.coop.is_coop_run && instance_exists(obj_shop))
{
    var _in_battle = (obj_shop.state == obj_shop.state_sleep || obj_shop.state == obj_shop.state_bossrush);
    var _in_post_battle = (obj_shop.state == obj_shop.state_shop || obj_shop.state == obj_shop.state_booster || obj_shop.state == obj_shop.state_map);
    var _battle_rolling = (instance_exists(obj_deckctrl)
        && (obj_deckctrl.state == obj_deckctrl.state_rolling || obj_deckctrl.state == obj_deckctrl.state_rolled));

    if (_in_battle)
    {
        if (!instance_exists(obj_map) || !obj_map.timed)
        {
            global.coop.my_map_vote = "";
            global.coop.map_vote_resolved = false;
            global.coop.map_vote_winner = "";
            if (_battle_rolling)
                global.coop.peer_map_vote = "";
        }
        if (!instance_exists(obj_boardmap))
        {
            global.coop.my_board_pick = undefined;
            global.coop.board_applied = false;
            if (_battle_rolling)
                global.coop.peer_board_pick = undefined;
        }
        global.coop.my_shop_queued = false;
        if (_battle_rolling)
            global.coop.peer_shop_ready_gate = false;
    }
    else if (_in_post_battle)
    {
        global.coop.my_roll_queued = false;
        global.coop.my_scoring = false;
        if (obj_shop.state == obj_shop.state_shop || obj_shop.state == obj_shop.state_booster)
        {
            global.coop.peer_scoring = false;
            global.coop.peer_scoring_since = 0;
        }
    }
}

// v0.17: pending_roll_dice queue is no longer used (ROLL_DIE replaced by
// ROLL_COMMIT which is processed synchronously in coop_receive_roll_commit
// and spawned inside coop_barrier_passed("roll")).

// v0.26 CRITICAL: order matters. SPEND first, then SCORE_SET.
// If SCORE_SET fires first when local value just decreased, it broadcasts
// the post-spend absolute value (e.g. pips:90 after -10 spend). Then SPEND
// follows with pips_d:-10. Peer applies BOTH → pips = 90-10 = 80, wrong.
// Running SPEND first updates last_sent_* to the new value, so SCORE_SET's
// change-detector sees no change → no double broadcast. Deterministic sync.
coop_broadcast_spend_if_changed();
coop_host_broadcast_score_if_changed();

// v0.13: rolls consensus. Broadcast own rolls on change, then if a peer value
// is pending, compute avg and apply. Order matters: apply_rolls_average may
// mutate rolls and bump last_sent_rolls itself, so do it AFTER broadcast.
coop_broadcast_rolls_if_changed();
coop_apply_rolls_average();

// v0.23/v0.28/v0.29: track deckctrl state transitions.
// v0.29 fix: auto-detect uses EDGE of state transition (not snapshot).
// Previously `if (_now_scoring && !my_scoring)` re-fired every frame after
// coop_mark_scoring_done set my_scoring=false while we're still stuck in
// state_rolled (barrier holding). Result: 2 STATE_SYNC per frame forever
// — 681 true/false pairs observed in the 16:19 session. Fix: only flip
// my_scoring=true when state JUST entered state_rolled/state_rolling from
// something else. Leaving state_rolled is handled by mark_done explicitly.
if (global.coop.is_coop_run && instance_exists(obj_deckctrl))
{
    var _state_now = obj_deckctrl.state;
    var _prev = global.coop.last_deckctrl_state;
    var _now_scoring = (_state_now == obj_deckctrl.state_rolled)
                   || (_state_now == obj_deckctrl.state_rolling);
    var _prev_scoring = (_prev == obj_deckctrl.state_rolled)
                    || (_prev == obj_deckctrl.state_rolling);
    // Transition: leaving state_rolled → fade peer dice via exhaust_on_hand.
    if ((_prev == obj_deckctrl.state_rolled) && !_now_scoring)
    {
        with (obj_dice)
        {
            if (variable_instance_exists(self, "coop_peer") && coop_peer)
                exhaust_on_hand = true;
        }
    }
    // Edge-trigger on ENTRY to scoring (not snapshot). Fires once per round.
    if (_now_scoring && !_prev_scoring)
    {
        global.coop.my_scoring = true;
        coop_send({ type: "STATE_SYNC", scoring: true });
    }
    global.coop.last_deckctrl_state = _state_now;
}

// v0.23: apply pending board pick once both sides have clicked. Host's
// values win if the two picks differ (user's option Y: both click, host
// resolves conflict).
if (global.coop.is_coop_run
    && global.coop.my_board_pick != undefined
    && global.coop.peer_board_pick != undefined
    && !global.coop.board_applied
    && instance_exists(obj_runctrl)
    && instance_exists(obj_boardmap))
{
    var _pick = global.coop.role == "host" ? global.coop.my_board_pick : global.coop.peer_board_pick;
    // (Guest's peer_board_pick IS the host's pick, since only host's pick wins.)
    coop_log("board pick applied: pos=" + string(_pick.pos) + " branch=" + string(_pick.branch));
    obj_runctrl.board_pos = _pick.pos;
    obj_runctrl.board_pos = clamp(obj_runctrl.board_pos, 0, array_length(obj_runctrl.board[obj_runctrl.flor].tiles) - 1);
    obj_runctrl.board_branch = _pick.branch;
    global.ui_busy = true;
    with (obj_boardmap) exiting = true;
    global.coop.board_applied = true;
    global.coop.my_board_pick = undefined;
    global.coop.peer_board_pick = undefined;
}

// v0.11 / v0.24: consume deferred GAME_OVER from peer. Propagate winmode
// so a host WIN shows as a guest WIN (previously always rendered as loss).
// v0.31: skip if we've already left gameplay — the Step runs from a
// persistent netctrl, so a GAME_OVER that arrives after the local client
// returned to menu would crash on instance_create_layer("hud_over")
// because the main-menu room has no such layer. Drop the pending flag.
if (global.coop.pending_gameover)
{
    if (!instance_exists(obj_runctrl) || !layer_exists(layer_get_id("hud_over")))
    {
        global.coop.pending_gameover = false;
    }
    else if (!instance_exists(obj_gameover))
    {
        global.coop.pending_gameover = false;
        global.coop.gameover_broadcasted = true;
        coop_delete_saved_run();
        if (global.coop.pending_gameover_winmode)
        {
            try { ach_check_win(); } catch (_ew) {}
        }
        var _inst = instance_create_layer(683, 384, "hud_over", obj_gameover);
        if (_inst != noone)
            _inst.winmode = global.coop.pending_gameover_winmode;
    }
}

// v0.7 obj_diceroll freezing was removed in v0.8 — those hooks were on the wrong
// object. Real barriers now live in patched obj_rollbutton and obj_shop_nextround.
