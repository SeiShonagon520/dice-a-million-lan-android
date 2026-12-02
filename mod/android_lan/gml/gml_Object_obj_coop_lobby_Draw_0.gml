// Hide lobby while character-select modal is open so nothing overlaps it.
if (instance_exists(obj_coop_charselect))
    exit;

// Panel background.
var _cx = x;
var _cy = y;
var _px1 = _cx - 285;
var _py1 = _cy - 205;
var _px2 = _cx + 285;
var _py2 = _cy + 205;
draw_set_alpha(0.93 * alpha);
draw_set_color(2434341);
draw_roundrect(_px1, _py1, _px2, _py2, false);
draw_set_alpha(alpha);
draw_set_color(merge_color(c_purple, c_white, 0.35));
draw_roundrect(_px1, _py1, _px2, _py2, true);

draw_set_halign(fa_center);
draw_set_valign(fa_middle);
coop_draw_cjk(_cx, _py1 + 28, "双人合作", c_white, 1.3);

// Close X.
var _close_x1 = _cx + 230;
var _close_y1 = _py1 + 12;
coop_draw_cjk(_close_x1 + 18, _close_y1 + 18, "X", button_hover == 100 ? c_red : c_ltgray, 1.25);

// Status line.
var _status;
switch (global.coop.state)
{
    case "idle":         _status = "一键召唤云端机器人，或与好友云端/局域开黑"; break;
    case "connecting":   _status = (global.coop.net_mode == "relay") ? "正在连接云端服务器..." : "正在连接房主..."; break;
    case "connected":    _status = "正在握手..."; break;
    case "browsing":     _status = (global.coop.net_mode == "relay") ? "正在刷新云端房间..." : "正在查找局域房间 (自动刷新)"; break;
    case "paired_wait":  _status = (global.coop.net_mode == "relay") ? "云端房已就绪，发房间码给好友或召唤机器人" : "局域房已创建，等待队友加入..."; break;
    case "paired":       _status = global.coop.peer_is_bot ? "云端机器人已入座！选角后点准备即可开局" : "已配对！请选择角色并点击准备"; break;
    case "in_run":       _status = "正在进入游戏..."; break;
    default:             _status = global.coop.state;
}
var _status_col = c_ltgray;
if (global.coop.last_error != "")
{
    _status = "提示: " + global.coop.last_error;
    _status_col = c_yellow;
}
coop_draw_cjk(_cx, _py1 + 60, _status, _status_col, 0.9);

if (mode_view == "choose")
{
    // Primary action: One-tap Summon Cloud Bot (most common, zero friction)
    var _hero_w = 446; var _hero_h = 54; var _hero_y = _cy - 74;
    draw_set_color(button_hover == 9 ? merge_color(c_lime, c_white, 0.25) : merge_color(c_green, c_teal, 0.35));
    draw_roundrect(_cx - (_hero_w / 2), _hero_y - (_hero_h / 2), _cx + (_hero_w / 2), _hero_y + (_hero_h / 2), false);
    coop_draw_cjk(_cx, _hero_y, "一键召唤云端机器人", c_yellow, 1.18);

    // Row 2: Cloud rooms (friends over internet)
    var _c_w = 214; var _c_h = 46; var _r2_y = _cy - 8;
    var _left_x = _cx - 116; var _right_x = _cx + 116;
    draw_set_color(button_hover == 10 ? merge_color(c_aqua, c_white, 0.3) : merge_color(c_teal, c_purple, 0.35));
    draw_roundrect(_left_x - (_c_w / 2), _r2_y - (_c_h / 2), _left_x + (_c_w / 2), _r2_y + (_c_h / 2), false);
    coop_draw_cjk(_left_x, _r2_y, "创建云端房", c_white, 1.05);

    draw_set_color(button_hover == 11 ? merge_color(c_aqua, c_white, 0.3) : merge_color(c_teal, c_dkgray, 0.35));
    draw_roundrect(_right_x - (_c_w / 2), _r2_y - (_c_h / 2), _right_x + (_c_w / 2), _r2_y + (_c_h / 2), false);
    coop_draw_cjk(_right_x, _r2_y, "加入云端房", c_white, 1.05);

    // Row 3: Direct LAN / Hotspot (3 compact buttons, hides unused IP box until needed)
    var _l_w = 138; var _l_h = 42; var _r3_y = _cy + 56;
    var _lx1 = _cx - 154; var _lx2 = _cx; var _lx3 = _cx + 154;
    draw_set_color(button_hover == 0 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_lx1 - (_l_w / 2), _r3_y - (_l_h / 2), _lx1 + (_l_w / 2), _r3_y + (_l_h / 2), false);
    coop_draw_cjk(_lx1, _r3_y, "局域开房", c_white, 0.98);

    draw_set_color(button_hover == 1 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_lx2 - (_l_w / 2), _r3_y - (_l_h / 2), _lx2 + (_l_w / 2), _r3_y + (_l_h / 2), false);
    coop_draw_cjk(_lx2, _r3_y, "局域加入", c_white, 0.98);

    draw_set_color(button_hover == 5 ? merge_color(c_purple, c_white, 0.4) : merge_color(c_dkgray, c_gray, 0.35));
    draw_roundrect(_lx3 - (_l_w / 2), _r3_y - (_l_h / 2), _lx3 + (_l_w / 2), _r3_y + (_l_h / 2), false);
    coop_draw_cjk(_lx3, _r3_y, "输IP直连", c_ltgray, 0.94);

    // Cloud server address bar (clickable to customize)
    var _cs_y = _cy + 108;
    coop_draw_cjk(_cx, _cs_y, "云端: " + coop_cloud_host() + " (点此修改)", button_hover == 15 ? c_yellow : c_aqua, 0.84);

    if (is_struct(global.coop.local_save_meta))
    {
        var _lm = global.coop.local_save_meta;
        coop_draw_cjk(_cx, _cy + 142, "有未完合作存档 (第" + string(_lm.flor) + "层 第" + string(_lm.level) + "关) 配对后可继续", c_lime, 0.82);
    }
    else
    {
        coop_draw_cjk(_cx, _cy + 142, "机器人支持自动补位选角、让经济、跟随投票与存档续玩", c_ltgray, 0.8);
    }
}
else if (mode_view == "browse")
{
    var _is_cloud = (global.coop.net_mode == "relay");
    coop_draw_cjk(_cx, _cy - 102, _is_cloud ? "云端开放房间" : "已发现的局域房间", c_white, 1.05);
    var _row_y = _cy - 76;
    var _row_h = 34;
    var _row_w = 400;
    var _row_x = _cx - (_row_w / 2);

    if (_is_cloud)
    {
        var _codes = global.coop.lobby_list;
        if (array_length(_codes) == 0)
        {
            coop_draw_cjk(_cx, _cy - 12, "暂无等待中的云端房间，正在自动刷新...", c_gray, 0.92);
            coop_draw_cjk(_cx, _cy + 24, "可点右下角输入 6 位房间码直接加入", c_ltgray, 0.84);
        }
        else
        {
            var _shown_c = min(array_length(_codes), 5);
            for (var ci = 0; ci < _shown_c; ci++)
            {
                var _cry = _row_y + ci * _row_h;
                draw_set_color(lobby_row_hover == ci ? merge_color(c_aqua, c_white, 0.3) : merge_color(c_teal, c_black, 0.35));
                draw_roundrect(_row_x, _cry, _row_x + _row_w, _cry + _row_h - 4, false);
                coop_draw_cjk(_cx, _cry + 15, "云端房间 " + string(_codes[ci]) + " (点击加入)", c_white, 0.92);
            }
        }
    }
    else
    {
        var _hosts = global.coop.lan_hosts;
        if (array_length(_hosts) == 0)
        {
            coop_draw_cjk(_cx, _cy - 12, "暂未发现房间，正在持续查找...", c_gray, 0.95);
            coop_draw_cjk(_cx, _cy + 24, "若未自动显示，可点右下角输入房主 IP 直连", c_ltgray, 0.85);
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
    }

    var _back_x = _cx - 110; var _back_w = 150; var _back_h = 40; var _back_y = _cy + 130;
    draw_set_color(button_hover == 3 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_back_x - (_back_w / 2), _back_y - (_back_h / 2), _back_x + (_back_w / 2), _back_y + (_back_h / 2), false);
    coop_draw_cjk(_back_x, _back_y, "返回", c_white, 1.05);

    var _man_x = _cx + 105; var _man_w = 195; var _man_h = 40; var _man_y = _cy + 130;
    draw_set_color(button_hover == 6 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_dkgray, 0.35));
    draw_roundrect(_man_x - (_man_w / 2), _man_y - (_man_h / 2), _man_x + (_man_w / 2), _man_y + (_man_h / 2), false);
    var _man_lbl = _is_cloud ? "输入房间码加入" : "输入房主 IP 直连";
    coop_draw_cjk(_man_x, _man_y, _man_lbl, c_white, 0.88);
}
else if (mode_view == "create_wait" || mode_view == "paired_wait")
{
    if (global.coop.net_mode == "relay" && global.coop.role == "host" && global.coop.state == "paired_wait")
    {
        coop_draw_cjk(_cx, _cy - 76, "云端房间码 (发给异地好友加入)", c_ltgray, 0.9);
        draw_set_color(merge_color(c_dkgray, c_black, 0.35));
        draw_roundrect(_cx - 170, _cy - 54, _cx + 170, _cy - 4, false);
        draw_set_color(merge_color(c_yellow, c_white, 0.2));
        draw_roundrect(_cx - 170, _cy - 54, _cx + 170, _cy - 4, true);
        coop_draw_cjk(_cx, _cy - 29, global.coop.code, c_yellow, 1.6);

        var _bot_w = 280; var _bot_h = 50; var _bot_y = _cy + 44;
        draw_set_color(button_hover == 40 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_teal, 0.35));
        draw_roundrect(_cx - (_bot_w / 2), _bot_y - (_bot_h / 2), _cx + (_bot_w / 2), _bot_y + (_bot_h / 2), false);
        coop_draw_cjk(_cx, _bot_y, "召唤云端机器人", c_yellow, 1.15);

        coop_draw_cjk(_cx, _cy + 86, "好友没空时，点上方按钮立刻拉机器人入座", c_ltgray, 0.82);
    }
    else if (global.coop.net_mode == "direct" && global.coop.role == "host")
    {
        var _local_ips = coop_get_local_ips();
        var _port_str = string(coop_relay_port());
        if (array_length(_local_ips) > 0)
        {
            var _primary = _local_ips[0].ip + ":" + _port_str;
            coop_draw_cjk(_cx, _cy - 60, "本机房主 IP 与端口 (发给好友输入即可直连)", c_ltgray, 0.88);
            draw_set_color(merge_color(c_dkgray, c_black, 0.35));
            draw_roundrect(_cx - 210, _cy - 42, _cx + 210, _cy, false);
            draw_set_color(merge_color(c_yellow, c_white, 0.2));
            draw_roundrect(_cx - 210, _cy - 42, _cx + 210, _cy, true);
            coop_draw_cjk(_cx, _cy - 21, _primary, c_yellow, 1.25);

            if (array_length(_local_ips) > 1)
            {
                var _alt = _local_ips[1].ip + ":" + _port_str;
                coop_draw_cjk(_cx, _cy + 20, "备用 IP: " + _alt, c_aqua, 0.9);
                coop_draw_cjk(_cx, _cy + 52, "好友连同一热点/Wi-Fi 后点「局域加入」即可", c_white, 0.84);
            }
            else
            {
                coop_draw_cjk(_cx, _cy + 24, "好友连同一热点/Wi-Fi 后点「局域加入」自动查找", c_white, 0.9);
                coop_draw_cjk(_cx, _cy + 56, "若未找到，点「输IP直连」输入上方地址", c_ltgray, 0.84);
            }
        }
        else
        {
            coop_draw_cjk(_cx, _cy - 32, "本机已开放端口 " + _port_str + "，暂未检测到热点/Wi-Fi IP", c_yellow, 0.95);
            coop_draw_cjk(_cx, _cy + 10, "请先开启本机手机热点或连接 Wi-Fi（会自动刷新显示）", c_white, 0.86);
            coop_draw_cjk(_cx, _cy + 46, "也可在手机热点设置中查看本机 IP 并输入端口 " + _port_str, c_ltgray, 0.84);
        }
    }
    else
    {
        var _conn_lbl = (global.coop.net_mode == "relay")
            ? ("正在连接云端 " + coop_cloud_host() + " ...")
            : ("正在连接 " + global.coop.code + " ...");
        coop_draw_cjk(_cx, _cy, _conn_lbl, c_white, 1.0);
    }

    var _cancel_w = 160; var _cancel_h = 40; var _cancel_y = _cy + 132;
    draw_set_color(button_hover == 4 ? merge_color(c_purple, c_white, 0.4) : c_gray);
    draw_roundrect(_cx - (_cancel_w / 2), _cancel_y - (_cancel_h / 2), _cx + (_cancel_w / 2), _cancel_y + (_cancel_h / 2), false);
    coop_draw_cjk(_cx, _cancel_y, "取消", c_white, 1.05);
}
else if (mode_view == "paired")
{
    var _can_resume = coop_can_resume_save();
    coop_draw_cjk(_cx - 120, _py1 + 98, "你", c_lime, 1.0);
    coop_draw_cjk(_cx - 120, _py1 + 124, coop_char_cn_name(global.coop.my_char_ide), global.coop.my_char_ide == "" ? c_gray : c_white, 1.0);

    var _peer_title = global.coop.peer_is_bot ? "云端机器人" : "队友";
    coop_draw_cjk(_cx + 120, _py1 + 98, _peer_title, global.coop.peer_is_bot ? c_yellow : c_aqua, 1.0);
    coop_draw_cjk(_cx + 120, _py1 + 124, coop_char_cn_name(global.coop.peer_char_ide), global.coop.peer_char_ide == "" ? c_gray : c_white, 1.0);

    if (_can_resume)
    {
        var _sm = global.coop.local_save_meta;
        var _res_w = 350;
        var _res_h = 40;
        var _res_y = _cy - 22;
        if (global.coop.role == "host")
        {
            draw_set_color(button_hover == 30 ? merge_color(c_lime, c_white, 0.3) : merge_color(c_green, c_dkgray, 0.3));
            draw_roundrect(_cx - (_res_w / 2), _res_y - (_res_h / 2), _cx + (_res_w / 2), _res_y + (_res_h / 2), false);
            coop_draw_cjk(_cx, _res_y, "继续上次合作 (第" + string(_sm.flor) + "层 第" + string(_sm.level) + "关)", c_yellow, 0.98);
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

    // READY button (if bot is paired & not ready, show a subtle "换真人" dismiss button on the right)
    var _show_dismiss = (global.coop.peer_is_bot && global.coop.role == "host" && !global.coop.my_ready);
    var _ready_w = _show_dismiss ? 200 : 240;
    var _ready_x = _show_dismiss ? (_cx - 60) : _cx;
    var _ready_h = _can_resume ? 44 : 50;
    var _ready_y = _can_resume ? (_cy + 86) : (_cy + 80);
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
    draw_roundrect(_ready_x - (_ready_w / 2), _ready_y - (_ready_h / 2), _ready_x + (_ready_w / 2), _ready_y + (_ready_h / 2), false);
    coop_draw_cjk(_ready_x, _ready_y, global.coop.my_ready ? "已准备 (点击取消)" : "准备就绪", c_white, _can_resume ? 1.02 : 1.08);

    if (_show_dismiss)
    {
        var _dis_x = _cx + 115; var _dis_w = 110;
        draw_set_color(button_hover == 41 ? merge_color(c_orange, c_white, 0.3) : merge_color(c_dkgray, c_gray, 0.35));
        draw_roundrect(_dis_x - (_dis_w / 2), _ready_y - (_ready_h / 2), _dis_x + (_dis_w / 2), _ready_y + (_ready_h / 2), false);
        coop_draw_cjk(_dis_x, _ready_y, "换真人", c_ltgray, 0.95);
    }

    coop_draw_cjk(_cx, _ready_y + (_can_resume ? 38 : 42), global.coop.peer_ready ? (_peer_title + "已准备") : ("等待" + _peer_title + "准备..."), global.coop.peer_ready ? c_lime : c_ltgray, 0.92);
}

// Author credit at bottom of lobby panel.
coop_draw_cjk(_cx, _py2 - 16, "作者: 诺子小姐", merge_color(c_ltgray, c_purple, 0.25), 0.78);

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_alpha(1);
draw_set_color(c_white);
