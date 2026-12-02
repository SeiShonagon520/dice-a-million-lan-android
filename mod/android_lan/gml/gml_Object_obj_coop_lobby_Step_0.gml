alpha = min(alpha + 0.08, 1);

// Keep the main-menu colliders suppressed the whole time this panel is open.
global.ui_busy = true;

// Net state -> high-level mode_view transitions.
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
if (global.coop.state == "idle" && (mode_view == "paired_wait" || mode_view == "paired" || mode_view == "create_wait"))
    mode_view = "choose";

// If the character-select modal is open, don't process clicks behind it.
if (instance_exists(obj_coop_charselect))
    exit;

var _cx = x;
var _cy = y;
var _mx = mouse_x;
var _my = mouse_y;
var _tap = (global.mouse_left || mouse_check_button_pressed(mb_left));
button_hover = -1;

// Close (X).
var _close_x1 = _cx + 220;
var _close_y1 = _cy - 165;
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
    var _b_w = 190; var _b_h = 54; var _b_y = _cy - 5;
    var _create_x = _cx - 110; var _join_x = _cx + 110;
    if (point_in_rectangle(_mx, _my, _create_x - (_b_w / 2), _b_y - (_b_h / 2), _create_x + (_b_w / 2), _b_y + (_b_h / 2)))
    {
        button_hover = 0;
        if (_tap)
        {
            coop_log("UI: CREATE ROOM (Direct LAN Host) clicked");
            audio_play_sound(snd_dice_select, 10, false);
            if (coop_host_start())
                mode_view = "paired_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }
    else if (point_in_rectangle(_mx, _my, _join_x - (_b_w / 2), _b_y - (_b_h / 2), _join_x + (_b_w / 2), _b_y + (_b_h / 2)))
    {
        button_hover = 1;
        if (_tap)
        {
            coop_log("UI: JOIN ROOM (Direct LAN Browse) clicked");
            audio_play_sound(snd_dice_select, 10, false);
            coop_lan_browse_start();
            mode_view = "browse";
            if (check_if_mobile()) mouse_time_out();
        }
    }

    // Manual Host IP edit + Direct Connect row.
    var _ip_x = _cx - 65; var _ip_w = 270; var _ip_h = 44; var _ip_y = _cy + 85;
    if (point_in_rectangle(_mx, _my, _ip_x - (_ip_w / 2), _ip_y - (_ip_h / 2), _ip_x + (_ip_w / 2), _ip_y + (_ip_h / 2)))
    {
        button_hover = 2;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            ip_prompt_id = get_string_async("输入房主显示的 IP（可含 :7777）:", coop_relay_host());
            if (check_if_mobile()) mouse_time_out();
        }
    }

    var _go_x = _cx + 145; var _go_w = 120; var _go_h = 44; var _go_y = _cy + 85;
    if (point_in_rectangle(_mx, _my, _go_x - (_go_w / 2), _go_y - (_go_h / 2), _go_x + (_go_w / 2), _go_y + (_go_h / 2)))
    {
        button_hover = 5;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            if (coop_connect_direct(coop_relay_host(), coop_relay_port()))
                mode_view = "create_wait";
            if (check_if_mobile()) mouse_time_out();
        }
    }
}
else if (mode_view == "browse")
{
    var _back_x = _cx - 105; var _back_w = 150; var _back_h = 40; var _back_y = _cy + 130;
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

    // Manual IP connect shortcut from browse page.
    var _man_x = _cx + 105; var _man_w = 180; var _man_h = 40; var _man_y = _cy + 130;
    if (point_in_rectangle(_mx, _my, _man_x - (_man_w / 2), _man_y - (_man_h / 2), _man_x + (_man_w / 2), _man_y + (_man_h / 2)))
    {
        button_hover = 6;
        if (_tap)
        {
            audio_play_sound(snd_dice_select, 10, false);
            if (coop_relay_host() == "")
            {
                ip_prompt_id = get_string_async("输入房主显示的 IP（可含 :7777）:", "");
            }
            else if (coop_connect_direct(coop_relay_host(), coop_relay_port()))
            {
                mode_view = "create_wait";
            }
            if (check_if_mobile()) mouse_time_out();
        }
    }

    if (global.coop.state == "browsing")
    {
        var _hosts = global.coop.lan_hosts;
        var _row_y = _cy - 68;
        var _row_h = 34;
        var _row_w = 380;
        var _row_x = _cx - (_row_w / 2);
        lobby_row_hover = -1;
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
else if (mode_view == "create_wait" || mode_view == "paired_wait")
{
    var _cancel_w = 160; var _cancel_h = 42; var _cancel_y = _cy + 125;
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

    // Resume unfinished coop save button (Host only, when both sides have matching run_id).
    if (_can_resume && global.coop.role == "host")
    {
        var _res_w = 340;
        var _res_h = 40;
        var _res_y = _cy - 20;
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

    // Pick character button.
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

    // READY button.
    var _ready_w = 240;
    var _ready_h = _can_resume ? 44 : 50;
    var _ready_y = _can_resume ? (_cy + 84) : (_cy + 80);
    if (point_in_rectangle(_mx, _my, _cx - (_ready_w / 2), _ready_y - (_ready_h / 2), _cx + (_ready_w / 2), _ready_y + (_ready_h / 2)))
    {
        button_hover = 12;
        if (_tap && global.coop.my_char_ide != "")
        {
            audio_play_sound(snd_dice_select, 10, false);
            coop_send_ready(!global.coop.my_ready);
            if (check_if_mobile()) mouse_time_out();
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
            var _host_ide = global.coop.my_char_ide;
            var _guest_ide = global.coop.peer_char_ide;
            coop_log("host: both ready; emitting RUN_START seed=" + string(_seed) + " run_id=" + _run_id + " host=" + _host_ide + " guest=" + _guest_ide);
            coop_send_run_start(_seed, _host_ide, _guest_ide, 0, _run_id);
            var _host_char = coop_find_char_by_ide(_host_ide);
            coop_start_run(_host_char, 0, _seed, _run_id, _host_ide, _guest_ide);
        }
    }
    else
    {
        start_emit_timer = 0;
    }
}
