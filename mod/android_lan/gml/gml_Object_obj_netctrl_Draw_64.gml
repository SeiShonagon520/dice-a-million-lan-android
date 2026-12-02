// GUI-layer overlay (Draw Event 64 = Draw GUI): Chinese co-op status banner.
if (!variable_global_exists("coop") || global.coop == undefined) exit;
if (!global.coop.is_coop_run) exit;
if (room != Room1) exit;

var _show = false;
var _txt  = "";
var _col  = c_yellow;
var _use_dots = true;

if (global.coop.peer_exited_menu)
{
    _show = true;
    _txt  = "队友已返回主菜单，合作进度已保存（可回主菜单之后继续）";
    _col  = c_yellow;
    _use_dots = false;
}
else if (global.coop.peer_disconnected)
{
    _show = true;
    _col  = make_color_rgb(255, 140, 80);
    if (global.coop.role == "host")
        _txt = "队友已断线，等待重连（进度已保存，也可回主菜单）";
    else
        _txt = "与房主断开连接，正在自动重连（进度已保存）";
}
else if (global.coop.status_toast_timer > 0 && global.coop.status_toast != "")
{
    _show = true;
    _txt  = global.coop.status_toast;
    _col  = c_lime;
    _use_dots = false;
}
else
{
    if (!global.coop.my_scoring && global.coop.peer_scoring
        && instance_exists(obj_deckctrl) && obj_deckctrl.state == obj_deckctrl.state_rolled)
    {
        _show = true;
        _txt  = "等待队友完成结算";
    }

    if (instance_exists(obj_boardmap))
    {
        if (global.coop.my_board_pick != undefined && global.coop.peer_board_pick == undefined)
        {
            _show = true;
            _txt  = "等待队友选择路线";
        }
        else if (global.coop.my_board_pick == undefined && global.coop.peer_board_pick != undefined)
        {
            _show = true;
            _txt  = "队友已选好路线，请点击选择";
        }
    }

    if (instance_exists(obj_map) && obj_map.timed && !obj_map.nextwave)
    {
        if (global.coop.my_map_vote != "" && global.coop.peer_map_vote == "")
        {
            _show = true;
            var _my_label = (global.coop.my_map_vote == "roll") ? "投掷" : "跳过";
            _txt  = "你已投票「" + _my_label + "」，等待队友";
        }
        else if (global.coop.my_map_vote == "" && global.coop.peer_map_vote != "")
        {
            _show = true;
            var _peer_label = (global.coop.peer_map_vote == "roll") ? "投掷" : "跳过";
            _txt  = "队友已投票「" + _peer_label + "」，请你选择";
        }
    }
}

if (_show)
{
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _tick = floor(current_time / 350) mod 3;
    var _dots = _use_dots ? ((_tick == 0) ? "." : ((_tick == 1) ? ".." : "...")) : "";
    var _scale_bump = _use_dots ? (sin(current_time / 200) * 0.06) : 0;
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _sc = max(1, _gh / 768);
    var _bar_h = round(52 * _sc);
    draw_set_color(c_black);
    draw_set_alpha(0.8);
    draw_rectangle(0, 0, _gw, _bar_h, false);
    draw_set_alpha(1.0);
    var _font_sc = (string_length(_txt) > 18) ? 1.05 : 1.25;
    coop_draw_cjk(_gw * 0.5, _bar_h * 0.5, _txt + _dots, _col, (_font_sc + _scale_bump) * _sc);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);
}
