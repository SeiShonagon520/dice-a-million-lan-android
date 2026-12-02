alpha = min(alpha + 0.08, 1);

// Keep the main-menu colliders suppressed the whole time this panel is open.
global.ui_busy = true;

// Net state -> high-level mode_view transitions.
if (global.coop.state == "browsing" && mode_view != "browse")
    mode_view = "browse";
if (global.coop.state == "paired_wait" && mode_view != "paired_wait")
    mode_view = "paired_wait";
if (global.coop.state == "paired" && mode_view != "paired")
    mode_view = "paired";
if (global.coop.state == "in_run")
{
    coop_log("lobby: state in_run -> closing panel");
    global.ui_busy = false;
    instance_destroy();
    exit;
}
if (global.coop.state == "idle" && (mode_view == "paired_wait" || mode_view == "paired" || mode_view == "create_wait" || mode_view == "browse"))
    mode_view = "choose";

// Cloud browse: periodically request open lobby codes every 2 seconds.
if (mode_view == "browse" && global.coop.net_mode == "relay" && global.coop.state == "browsing")
{
    lobby_refresh_timer -= 1;
    if (lobby_refresh_timer <= 0)
    {
        lobby_refresh_timer = 120;
        coop_request_lobbies();
    }
}

// If the character-select modal is open, don't process clicks behind it.
if (instance_exists(obj_coop_charselect))
    exit;

var _cx = x;
var _cy = y;
var _py1 = _cy - 205;
var _mx = mouse_x;
var _my = mouse_y;
var _tap = (global.mouse_left || mouse_check_button_pressed(mb_left));
button_hover = -1;

// Close (X).
var _close_x1 = _cx + 230;
var _close_y1 = _py1 + 12;
if (point_in_rectangle(_mx, _my, _close_x1, _close_y1, _close_x1 + 36, _close_y1 + 36))
{
    button_hover = 100;
    if (_tap)
    {
        if (global.coop.state != "in_run")
            coop_disconnect();
        if (check_if_mobile())
            mouse_time_out();
        global.ui_busy = false;
        instance_destroy();
        exit;
    }
}

if (mode_view == "choose")
{
    // Hero button: One-tap Summon Cloud Bot!
    var _hero_w = 446; var _hero_h = 54; var _hero_y = _cy - 74;
    if (point_in_rectangle(_mx, _my, _cx - (_hero_w / 2), _hero_y - (_hero_h / 2), _cx + (_hero_w / 2), _hero_y + (_hero_h / 2)))
    {
        button_hover = 9;
        if (_tap)
        {
            coop_log("UI: ONE-TAP SUMMON CLOUD BOT clicked");
            audio_play_sound(snd_dice_select, 10, false);
            coop_cloud_connect("create_bot", "");
            mode_view = "create_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }

    // Row 2: Cloud rooms
    var _c_w = 214; var _c_h = 46; var _r2_y = _cy - 8;
    var _left_x = _cx - 116; var _right_x = _cx + 116;
    if (point_in_rectangle(_mx, _my, _left_x - (_c_w / 2), _r2_y - (_c_h / 2), _left_x + (_c_w / 2), _r2_y + (_c_h / 2)))
    {
        button_hover = 10;
        if (_tap)
        {
            coop_log("UI: CLOUD CREATE clicked");
            audio_play_sound(snd_dice_select, 10, false);
            coop_cloud_connect("create", "");
            mode_view = "create_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }
    else if (point_in_rectangle(_mx, _my, _right_x - (_c_w / 2), _r2_y - (_c_h / 2), _right_x + (_c_w / 2), _r2_y + (_c_h / 2)))
    {
        button_hover = 11;
        if (_tap)
        {
            coop_log("UI: CLOUD BROWSE / JOIN clicked");
            audio_play_sound(snd_dice_select, 10, false);
            lobby_refresh_timer = 15;
            coop_cloud_connect("list", "");
            mode_view = "create_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }

    // Row 3: Direct LAN / Hotspot
    var _l_w = 138; var _l_h = 42; var _r3_y = _cy + 56;
    var _lx1 = _cx - 154; var _lx2 = _cx; var _lx3 = _cx + 154;
    if (point_in_rectangle(_mx, _my, _lx1 - (_l_w / 2), _r3_y - (_l_h / 2), _lx1 + (_l_w / 2), _r3_y + (_l_h / 2)))
    {
        button_hover = 0;
        if (_tap)
        {
            coop_log("UI: CREATE LAN ROOM clicked");
            audio_play_sound(snd_dice_select, 10, false);
            if (coop_host_start())
                mode_view = "paired_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }
    else if (point_in_rectangle(_mx, _my, _lx2 - (_l_w / 2), _r3_y - (_l_h / 2), _lx2 + (_l_w / 2), _r3_y + (_l_h / 2)))
    {
        button_hover = 1;
        if (_tap)
        {
            coop_log("UI: JOIN LAN ROOM clicked");
            audio_play_sound(snd_dice_select, 10, false);
            coop_lan_browse_start();
            mode_view = "browse";
            if (check_if_mobile()) mouse_time_out();
        }
    }
    else if (point_in_rectangle(_mx, _my, _lx3 - (_l_w / 2), _r3_y - (_l_h / 2), _lx3 + (_l_w / 2), _r3_y + (_l_h / 2)))
    {
        button_hover = 5;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            ip_prompt_id = get_string_async("输入房主显示的 IP（可含 :7777）:", coop_relay_host());
            if (check_if_mobile()) mouse_time_out();
        }
    }

    // Cloud server address edit bar
    var _cs_y = _cy + 108;
    if (point_in_rectangle(_mx, _my, _cx - 220, _cs_y - 14, _cx + 220, _cs_y + 14))
    {
        button_hover = 15;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            cloud_prompt_id = get_string_async("输入云端服务器地址（格式 IP:7777）:", coop_cloud_host());
            if (check_if_mobile()) mouse_time_out();
        }
    }
}
else if (mode_view == "browse")
{
    var _is_cloud = (global.coop.net_mode == "relay");
    var _back_x = _cx - 110; var _back_w = 150; var _back_h = 40; var _back_y = _cy + 130;
    var _back_tap = false;
    if (point_in_rectangle(_mx, _my, _back_x - (_back_w / 2), _back_y - (_back_h / 2), _back_x + (_back_w / 2), _back_y + (_back_h / 2)))
    {
        button_hover = 3;
        if (_tap) _back_tap = true;
    }
    if (keyboard_check_pressed(vk_escape) || _back_tap)
    {
        coop_log("UI: browse cancelled");
        coop_disconnect();
        mode_view = "choose";
        if (check_if_mobile()) mouse_time_out();
    }

    var _man_x = _cx + 105; var _man_w = 195; var _man_h = 40; var _man_y = _cy + 130;
    if (point_in_rectangle(_mx, _my, _man_x - (_man_w / 2), _man_y - (_man_h / 2), _man_x + (_man_w / 2), _man_y + (_man_h / 2)))
    {
        button_hover = 6;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            if (_is_cloud)
                code_prompt_id = get_string_async("输入 6 位云端房间码:", "");
            else
                ip_prompt_id = get_string_async("输入房主显示的 IP（可含 :7777）:", coop_relay_host());
            if (check_if_mobile()) mouse_time_out();
        }
    }

    if (global.coop.state == "browsing")
    {
        var _row_y = _cy - 76;
        var _row_h = 34;
        var _row_w = 400;
        var _row_x = _cx - (_row_w / 2);
        lobby_row_hover = -1;
        if (_is_cloud)
        {
            var _codes = global.coop.lobby_list;
            for (var ci = 0; ci < array_length(_codes); ci++)
            {
                if (ci >= 5) break;
                var _cry = _row_y + ci * _row_h;
                if (point_in_rectangle(_mx, _my, _row_x, _cry, _row_x + _row_w, _cry + _row_h - 4))
                {
                    lobby_row_hover = ci;
                    if (_tap)
                    {
                        audio_play_sound(snd_dice_select, 10, false);
                        coop_join_from_browse(string(_codes[ci]));
                        mode_view = "create_wait";
                        if (check_if_mobile()) mouse_time_out();
                        break;
                    }
                }
            }
        }
        else
        {
            var _hosts = global.coop.lan_hosts;
            for (var i = 0; i < array_length(_hosts); i++)
            {
                if (i >= 5) break;
                var _ry = _row_y + i * _row_h;
                if (point_in_rectangle(_mx, _my, _row_x, _ry, _row_x + _row_w, _ry + _row_h - 4))
                {
                    lobby_row_hover = i;
                    if (_tap)
                    {
                        audio_play_sound(snd_dice_select, 10, false);
                        if (coop_connect_direct(_hosts[i].ip, _hosts[i].port))
                            mode_view = "create_wait";
                        if (check_if_mobile()) mouse_time_out();
                        break;
                    }
                }
            }
        }
    }
}
else if (mode_view == "create_wait" || mode_view == "paired_wait")
{
    if (global.coop.net_mode == "relay" && global.coop.role == "host" && global.coop.state == "paired_wait")
    {
        var _bot_w = 280; var _bot_h = 50; var _bot_y = _cy + 44;
        if (point_in_rectangle(_mx, _my, _cx - (_bot_w / 2), _bot_y - (_bot_h / 2), _cx + (_bot_w / 2), _bot_y + (_bot_h / 2)))
        {
            button_hover = 40;
            if (_tap)
            {
                audio_play_sound(snd_dice_select, 10, false);
                coop_summon_bot();
                if (check_if_mobile()) mouse_time_out();
            }
        }
    }

    var _cancel_w = 160; var _cancel_h = 40; var _cancel_y = _cy + 132;
    if (point_in_rectangle(_mx, _my, _cx - (_cancel_w / 2), _cancel_y - (_cancel_h / 2), _cx + (_cancel_w / 2), _cancel_y + (_cancel_h / 2)))
    {
        button_hover = 4;
        if (_tap)
        {
            coop_disconnect();
            mode_view = "choose";
            if (check_if_mobile()) mouse_time_out();
        }
    }
}
else if (mode_view == "paired")
{
    var _can_resume = coop_can_resume_save();

    if (_can_resume && global.coop.role == "host")
    {
        var _res_w = 350;
        var _res_h = 40;
        var _res_y = _cy - 22;
        if (point_in_rectangle(_mx, _my, _cx - (_res_w / 2), _res_y - (_res_h / 2), _cx + (_res_w / 2), _res_y + (_res_h / 2)))
        {
            button_hover = 30;
            if (_tap)
            {
                coop_log("UI: HOST clicked RESUME COOP SAVE");
                audio_play_sound(snd_dice_select, 10, false);
                coop_host_start_resume();
                if (check_if_mobile()) mouse_time_out();
                exit;
            }
        }
    }

    var _pick_w = 280;
    var _pick_h = _can_resume ? 42 : 52;
    var _pick_y = _can_resume ? (_cy + 30) : (_cy - 15);
    if (!global.coop.my_ready
        && point_in_rectangle(_mx, _my, _cx - (_pick_w / 2), _pick_y - (_pick_h / 2), _cx + (_pick_w / 2), _pick_y + (_pick_h / 2)))
    {
        button_hover = 20;
        if (_tap)
        {
            coop_log("UI: open charselect");
            audio_play_sound(snd_dice_select, 10, false);
            instance_create_layer(0, 0, "collection", obj_coop_charselect);
            if (check_if_mobile()) mouse_time_out();
        }
    }

    var _show_dismiss = (global.coop.peer_is_bot && global.coop.role == "host" && !global.coop.my_ready);
    var _ready_w = _show_dismiss ? 200 : 240;
    var _ready_x = _show_dismiss ? (_cx - 60) : _cx;
    var _ready_h = _can_resume ? 44 : 50;
    var _ready_y = _can_resume ? (_cy + 86) : (_cy + 80);
    if (point_in_rectangle(_mx, _my, _ready_x - (_ready_w / 2), _ready_y - (_ready_h / 2), _ready_x + (_ready_w / 2), _ready_y + (_ready_h / 2)))
    {
        button_hover = 12;
        if (_tap && global.coop.my_char_ide != "")
        {
            audio_play_sound(snd_dice_select, 10, false);
            coop_send_ready(!global.coop.my_ready);
            if (check_if_mobile()) mouse_time_out();
        }
    }

    if (_show_dismiss)
    {
        var _dis_x = _cx + 115; var _dis_w = 110;
        if (point_in_rectangle(_mx, _my, _dis_x - (_dis_w / 2), _ready_y - (_ready_h / 2), _dis_x + (_dis_w / 2), _ready_y + (_ready_h / 2)))
        {
            button_hover = 41;
            if (_tap)
            {
                audio_play_sound(snd_dice_select, 10, false);
                coop_dismiss_bot();
                if (check_if_mobile()) mouse_time_out();
            }
        }
    }

    // Host: both ready -> RUN_START after a short tick.
    if (global.coop.role == "host" && global.coop.my_ready && global.coop.peer_ready
        && global.coop.my_char_ide != "" && global.coop.peer_char_ide != "")
    {
        if (start_emit_timer == 0)
            start_emit_timer = 30;
        start_emit_timer -= 1;
        if (start_emit_timer <= 0)
        {
            randomize();
            var _seed = irandom_range(1, 1000000000);
            var _run_id = string(_seed) + "_" + string(current_time);
            var _dif = 0;
            if (variable_global_exists("coop_selected_difficulty"))
                _dif = global.coop_selected_difficulty;
            coop_send_run_start(_seed, global.coop.my_char_ide, global.coop.peer_char_ide, _dif, _run_id);
            var _hchar = coop_find_char_by_ide(global.coop.my_char_ide);
            coop_start_run(_hchar, _dif, _seed, _run_id, global.coop.my_char_ide, global.coop.peer_char_ide);
        }
    }
    else
    {
        start_emit_timer = 0;
    }
}
