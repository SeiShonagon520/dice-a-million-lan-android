// GUI-layer overlay (Draw Event 64 = Draw GUI): Chinese co-op status banner.
if (!variable_global_exists("coop") || global.coop == undefined) exit;
if (!global.coop.is_coop_run) exit;

var _show = false;
var _txt  = "";

if (!global.coop.my_scoring && global.coop.peer_scoring)
{
    _show = true;
    _txt  = "等待队友完成结算";
}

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

if (_show)
{
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _tick = floor(current_time / 350) mod 3;
    var _dots = (_tick == 0) ? "." : ((_tick == 1) ? ".." : "...");
    var _scale_bump = sin(current_time / 200) * 0.08;
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _sc = max(1, _gh / 768);
    var _bar_h = round(52 * _sc);
    draw_set_color(c_black);
    draw_set_alpha(0.78);
    draw_rectangle(0, 0, _gw, _bar_h, false);
    draw_set_alpha(1.0);
    coop_draw_cjk(_gw * 0.5, _bar_h * 0.5, _txt + _dots, c_yellow, (1.3 + _scale_bump) * _sc);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);
}
