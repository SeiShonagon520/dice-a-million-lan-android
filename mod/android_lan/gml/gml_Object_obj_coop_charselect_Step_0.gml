// Close automatically if peer disconnected while modal was open.
if (!variable_global_exists("coop") || global.coop == undefined || global.coop.state != "paired")
{
    instance_destroy();
    exit;
}

alpha = min(alpha + 0.1, 1);

// Keep main-menu colliders and other background UI frozen while the modal is open.
global.ui_busy = true;

var _mx = device_mouse_x(0);
var _my = device_mouse_y(0);
var _tap = (global.mouse_left || mouse_check_button_pressed(mb_left));
if (_tap)
{
    coop_log("charselect tap: mouse=(" + string(mouse_x) + "," + string(mouse_y) + ") dev=(" + string(_mx) + "," + string(_my) + ") gui=(" + string(device_mouse_x_to_gui(0)) + "," + string(device_mouse_y_to_gui(0)) + ")");
}

hover_idx = -1;
var _n = min(array_length(global.charlist), grid_cols * grid_rows);
for (var i = 0; i < _n; i++)
{
    var _col = i mod grid_cols;
    var _row = i div grid_cols;
    var _x = grid_x + (_col * cell_w);
    var _y = grid_y + (_row * cell_h);
    if (point_in_rectangle(_mx, _my, _x + 8, _y + 8, _x + cell_w - 8, _y + cell_h - 8))
    {
        hover_idx = i;
        if (_tap)
        {
            var _ide = global.charlist[i].ide;
            coop_log("charselect: picked " + _ide);
            audio_play_sound(snd_dice_select, 10, false);
            coop_send_char_pick(_ide);
            if (check_if_mobile())
                mouse_time_out();
            instance_destroy();
            exit;
        }
    }
}

// Close on touch [关闭 X] button, right-click, or Escape.
var _cx1 = 1175;
var _cy1 = 44;
var _cx2 = 1295;
var _cy2 = 96;
var _close_tap = (point_in_rectangle(_mx, _my, _cx1, _cy1, _cx2, _cy2) && _tap);
if (_close_tap || keyboard_check_pressed(vk_escape) || (global.mouse_right && !check_if_mobile()))
{
    coop_log("charselect: cancelled");
    if (check_if_mobile())
        mouse_time_out();
    instance_destroy();
    exit;
}
