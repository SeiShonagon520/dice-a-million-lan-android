// Hide lobby while character-select modal is open so nothing overlaps it.
if (instance_exists(obj_coop_charselect))
    exit;

// Panel background.
var _cx = x;
var _cy = y;
var _px1 = _cx - 275;
var _py1 = _cy - 180;
var _px2 = _cx + 275;
var _py2 = _cy + 180;
draw_set_alpha(0.93 * alpha);
draw_set_color(2434341);
draw_roundrect(_px1, _py1, _px2, _py2, false);
draw_set_alpha(alpha);
draw_set_color(merge_color(c_purple, c_white, 0.35));
draw_roundrect(_px1, _py1, _px2, _py2, true);

draw_set_halign(fa_center);
draw_set_valign(fa_middle);
coop_draw_cjk(_cx, _py1 + 30, "双人合作 (同热点直连)", c_white, 1.3);

// Close X.
var _close_x1 = _cx + 220;
var _close_y1 = _cy - 165;
coop_draw_cjk(_close_x1 + 18, _close_y1 + 18, "X", button_hover == 100 ? c_red : c_ltgray, 1.25);

// Status line.
var _status;
switch (global.coop.state)
{
    case "idle":         _status = "未连接 - 同热点或同 Wi-Fi 可直接配对"; break;
    case "connecting":   _status = "正在连接房主..."; break;
    case "connected":    _status = "正在握手..."; break;
    case "browsing":     _status = "正在查找同热点房间 (自动刷新)"; break;
    case "paired_wait":  _status = "房间已创建，等待队友加入..."; break;
    case "paired":       _status = "已配对！请选择角色并点击准备"; break;
    case "in_run":       _status = "正在进入游戏..."; break;
    default:             _status = global.coop.state;
}
var _status_col = c_ltgray;
if (global.coop.last_error != "")
{
    _status = "提示: " + global.coop.last_error;
    _status_col = c_yellow;
}
coop_draw_cjk(_cx, _py1 + 64, _status, _status_col, 0.95);

if (mode_view == "choose")
{
    var _b_w = 190; var _b_h = 54; var _b_y = _cy - 5;
    var _create_x = _cx - 110; var _join_x = _cx + 110;

    draw_set_color(button_hover == 0 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_create_x - (_b_w / 2), _b_y - (_b_h / 2), _create_x + (_b_w / 2), _b_y + (_b_h / 2), false);
    coop_draw_cjk(_create_x, _b_y, "创建房间", c_white, 1.2);

    draw_set_color(button_hover == 1 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_join_x - (_b_w / 2), _b_y - (_b_h / 2), _join_x + (_b_w / 2), _b_y + (_b_h / 2), false);
    coop_draw_cjk(_join_x, _b_y, "加入房间", c_white, 1.2);

    // Manual IP row + Direct Connect button.
    var _ip_x = _cx - 65; var _ip_w = 270; var _ip_h = 44; var _ip_y = _cy + 85;
    draw_set_color(button_hover == 2 ? merge_color(c_purple, c_white, 0.4) : merge_color(c_dkgray, c_gray, 0.3));
    draw_roundrect(_ip_x - (_ip_w / 2), _ip_y - (_ip_h / 2), _ip_x + (_ip_w / 2), _ip_y + (_ip_h / 2), false);
    var _has_ip = (coop_relay_host() != "");
    coop_draw_cjk(_ip_x, _ip_y, _has_ip ? ("房主: " + coop_relay_display()) : "点击输入房主 IP:端口", _has_ip ? c_yellow : c_ltgray, 0.9);

    var _go_x = _cx + 145; var _go_w = 120; var _go_h = 44; var _go_y = _cy + 85;
    draw_set_color(button_hover == 5 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_dkgray, 0.35));
    draw_roundrect(_go_x - (_go_w / 2), _go_y - (_go_h / 2), _go_x + (_go_w / 2), _go_y + (_go_h / 2), false);
    coop_draw_cjk(_go_x, _go_y, "手动直连", c_white, 1.0);

    if (is_struct(global.coop.local_save_meta))
    {
        var _lm = global.coop.local_save_meta;
        coop_draw_cjk(_cx, _cy + 140, "有未完合作存档 (第" + string(_lm.flor) + "层 第" + string(_lm.level) + "关) 配对后可继续", c_lime, 0.82);
    }
    else
    {
        coop_draw_cjk(_cx, _cy + 140, "两台手机连同一热点: 一人点创建，另一人点加入即可", c_ltgray, 0.82);
    }
}
else if (mode_view == "browse")
{
    coop_draw_cjk(_cx, _cy - 92, "已发现的局域房间", c_white, 1.05);
    var _hosts = global.coop.lan_hosts;
    var _row_y = _cy - 68;
    var _row_h = 34;
    var _row_w = 380;
    var _row_x = _cx - (_row_w / 2);
    if (array_length(_hosts) == 0)
    {
        coop_draw_cjk(_cx, _cy - 10, "暂未发现房间，正在持续查找...", c_gray, 0.95);
        coop_draw_cjk(_cx, _cy + 25, "若未自动显示，可点右下角手动直连房主 IP", c_ltgray, 0.85);
    }
    else
    {
        var _shown = min(array_length(_hosts), 5);
        for (var i = 0; i < _shown; i++)
        {
            var _ry = _row_y + i * _row_h;
            var _is_rejoin = variable_struct_exists(_hosts[i], "in_run") && _hosts[i].in_run;
            var _col;
            if (lobby_row_hover == i)
                _col = _is_rejoin ? merge_color(c_lime, c_white, 0.3) : merge_color(c_purple, c_white, 0.4);
            else
                _col = _is_rejoin ? merge_color(c_green, c_dkgray, 0.35) : merge_color(c_gray, c_black, 0.3);
            draw_set_color(_col);
            draw_roundrect(_row_x, _ry, _row_x + _row_w, _ry + _row_h - 4, false);
            var _host_label = _hosts[i].ip + ":" + string(_hosts[i].port);
            var _row_txt = _is_rejoin
                ? ("房主 " + _host_label + " [对局中 第" + string(_hosts[i].flor) + "层 - 重连]")
                : ("房主 " + _host_label + " (点击加入)");
            coop_draw_cjk(_cx, _ry + 15, _row_txt, _is_rejoin ? c_yellow : c_white, 0.88);
        }
    }
    var _back_x = _cx - 105; var _back_w = 150; var _back_h = 40; var _back_y = _cy + 130;
    draw_set_color(button_hover == 3 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_back_x - (_back_w / 2), _back_y - (_back_h / 2), _back_x + (_back_w / 2), _back_y + (_back_h / 2), false);
    coop_draw_cjk(_back_x, _back_y, "返回", c_white, 1.05);

    var _man_x = _cx + 105; var _man_w = 180; var _man_h = 40; var _man_y = _cy + 130;
    draw_set_color(button_hover == 6 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_dkgray, 0.35));
    draw_roundrect(_man_x - (_man_w / 2), _man_y - (_man_h / 2), _man_x + (_man_w / 2), _man_y + (_man_h / 2), false);
    coop_draw_cjk(_man_x, _man_y, (coop_relay_host() != "") ? ("直连 " + coop_relay_host()) : "输入房主 IP 直连", c_white, 0.85);
}
else if (mode_view == "create_wait" || mode_view == "paired_wait")
{
    if (global.coop.role == "host")
    {
        var _local_ips = coop_get_local_ips();
        var _port_str = string(coop_relay_port());
        if (array_length(_local_ips) > 0)
        {
            var _primary = _local_ips[0].ip + ":" + _port_str;
            coop_draw_cjk(_cx, _cy - 52, "本机房主 IP 与端口 (发给好友输入即可直连)", c_ltgray, 0.88);
            // Highlighted address box for easy reading.
            draw_set_color(merge_color(c_dkgray, c_black, 0.35));
            draw_roundrect(_cx - 210, _cy - 34, _cx + 210, _cy + 8, false);
            draw_set_color(merge_color(c_yellow, c_white, 0.2));
            draw_roundrect(_cx - 210, _cy - 34, _cx + 210, _cy + 8, true);
            coop_draw_cjk(_cx, _cy - 13, _primary, c_yellow, 1.25);

            if (array_length(_local_ips) > 1)
            {
                var _alt = _local_ips[1].ip + ":" + _port_str;
                coop_draw_cjk(_cx, _cy + 26, "备用 IP: " + _alt, c_aqua, 0.9);
                coop_draw_cjk(_cx, _cy + 56, "好友连同一热点/Wi-Fi 后点「加入房间」或输入上方 IP", c_white, 0.84);
            }
            else
            {
                coop_draw_cjk(_cx, _cy + 30, "好友连同一热点/Wi-Fi 后点「加入房间」自动查找", c_white, 0.9);
                coop_draw_cjk(_cx, _cy + 60, "若未找到，直接让好友输入上方 IP:端口 手动直连", c_ltgray, 0.84);
            }
        }
        else
        {
            coop_draw_cjk(_cx, _cy - 28, "本机已开放端口 " + _port_str + "，暂未检测到热点/Wi-Fi IP", c_yellow, 0.95);
            coop_draw_cjk(_cx, _cy + 12, "请先开启本机手机热点或连接 Wi-Fi（会自动刷新显示）", c_white, 0.86);
            coop_draw_cjk(_cx, _cy + 46, "也可在手机热点设置中查看本机 IP 并输入端口 " + _port_str, c_ltgray, 0.84);
        }
    }
    else
    {
        coop_draw_cjk(_cx, _cy + 5, "正在连接 " + global.coop.code + " ...", c_white, 1.05);
    }
    var _cancel_w = 160; var _cancel_h = 42; var _cancel_y = _cy + 125;
    draw_set_color(button_hover == 4 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_cx - (_cancel_w / 2), _cancel_y - (_cancel_h / 2), _cx + (_cancel_w / 2), _cancel_y + (_cancel_h / 2), false);
    coop_draw_cjk(_cx, _cancel_y, "取消", c_white, 1.1);
}
else if (mode_view == "paired")
{
    var _can_resume = coop_can_resume_save();
    coop_draw_cjk(_cx - 115, _py1 + 95, "你", c_lime, 1.0);
    coop_draw_cjk(_cx - 115, _py1 + 120, coop_char_cn_name(global.coop.my_char_ide), global.coop.my_char_ide == "" ? c_gray : c_white, 1.0);

    coop_draw_cjk(_cx + 115, _py1 + 95, "队友", c_aqua, 1.0);
    coop_draw_cjk(_cx + 115, _py1 + 120, coop_char_cn_name(global.coop.peer_char_ide), global.coop.peer_char_ide == "" ? c_gray : c_white, 1.0);

    if (_can_resume)
    {
        var _sm = global.coop.local_save_meta;
        var _res_w = 340;
        var _res_h = 40;
        var _res_y = _cy - 20;
        if (global.coop.role == "host")
        {
            draw_set_color(button_hover == 30 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_dkgray, 0.3));
            draw_roundrect(_cx - (_res_w / 2), _res_y - (_res_h / 2), _cx + (_res_w / 2), _res_y + (_res_h / 2), false);
            coop_draw_cjk(_cx, _res_y, "继续上次合作 (第" + string(_sm.flor) + "层 第" + string(_sm.level) + "关)", c_yellow, 1.0);
        }
        else
        {
            draw_set_color(merge_color(c_green, c_black, 0.55));
            draw_roundrect(_cx - (_res_w / 2), _res_y - (_res_h / 2), _cx + (_res_w / 2), _res_y + (_res_h / 2), false);
            coop_draw_cjk(_cx, _res_y, "双方存档 (第" + string(_sm.flor) + "层 第" + string(_sm.level) + "关) 等待房主继续", c_lime, 0.88);
        }
    }

    // Pick character button.
    var _pick_w = 280;
    var _pick_h = _can_resume ? 42 : 52;
    var _pick_y = _can_resume ? (_cy + 30) : (_cy - 15);
    var _pick_label = global.coop.my_char_ide == "" ? (_can_resume ? "或选角色开新局" : "选择角色") : "更换角色";
    var _pick_col;
    if (global.coop.my_ready)
        _pick_col = c_dkgray;
    else if (button_hover == 20)
        _pick_col = merge_color(c_purple, c_white, 0.4);
    else
        _pick_col = c_gray;
    draw_set_color(_pick_col);
    draw_roundrect(_cx - (_pick_w / 2), _pick_y - (_pick_h / 2), _cx + (_pick_w / 2), _pick_y + (_pick_h / 2), false);
    coop_draw_cjk(_cx, _pick_y, _pick_label, c_white, _can_resume ? 1.05 : 1.15);

    // READY button.
    var _ready_w = 240;
    var _ready_h = _can_resume ? 44 : 50;
    var _ready_y = _can_resume ? (_cy + 84) : (_cy + 80);
    var _ready_col;
    if (global.coop.my_char_ide == "")
        _ready_col = c_dkgray;
    else if (global.coop.my_ready)
        _ready_col = c_lime;
    else if (button_hover == 12)
        _ready_col = merge_color(c_purple, c_white, 0.4);
    else
        _ready_col = c_gray;
    draw_set_color(_ready_col);
    draw_roundrect(_cx - (_ready_w / 2), _ready_y - (_ready_h / 2), _cx + (_ready_w / 2), _ready_y + (_ready_h / 2), false);
    coop_draw_cjk(_cx, _ready_y, global.coop.my_ready ? "已准备 (点击取消)" : "准备就绪", c_white, _can_resume ? 1.05 : 1.1);

    coop_draw_cjk(_cx, _ready_y + (_can_resume ? 38 : 42), global.coop.peer_ready ? "队友已准备" : "等待队友准备...", global.coop.peer_ready ? c_lime : c_ltgray, 0.92);
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_alpha(1);
draw_set_color(c_white);
