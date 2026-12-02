if (!instance_exists(obj_main_menu))
{
    instance_destroy();
    exit;
}

// Only visible in the base menu state after intro settles.
if (obj_main_menu.state != "menu" || obj_main_menu.intro_menumod > 10)
    exit;

var _mx = mouse_x;
var _my = mouse_y;
var _tap = (global.mouse_left || mouse_check_button_pressed(mb_left));

// Simple hover scale.
if (point_in_rectangle(_mx, _my, x - 95, y - 28, x + 95, y + 28))
{
    scale = min(scale + 0.02, 0.15);
    if (!hovered)
    {
        hovered = true;
        audio_play_sound(snd_dice_hover, 10, false);
    }
    if (_tap && !global.ui_busy && !instance_exists(obj_coop_lobby))
    {
        audio_play_sound(snd_dice_select, 10, false);
        instance_create_layer(683, 384, "collection", obj_coop_lobby);
        if (check_if_mobile())
            mouse_time_out();
    }
}
else
{
    scale = max(scale - 0.02, 0);
    hovered = false;
}
