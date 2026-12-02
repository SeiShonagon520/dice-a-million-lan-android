if (!instance_exists(obj_main_menu) || obj_main_menu.state != "menu" || obj_main_menu.intro_menumod > 10)
    exit;

// Rounded pill button: dark background, purple outline, Chinese label.
var _w = 180 + (scale * 100);
var _h = 42 + (scale * 18);
draw_set_alpha(0.88);
draw_set_color(4210752);
draw_roundrect(x - (_w / 2), y - (_h / 2), x + (_w / 2), y + (_h / 2), false);
draw_set_alpha(1);
draw_set_color(merge_color(c_purple, c_white, 0.35));
draw_roundrect(x - (_w / 2), y - (_h / 2), x + (_w / 2), y + (_h / 2), true);

draw_set_halign(fa_center);
draw_set_valign(fa_middle);
coop_draw_cjk(x, y, "双人合作", c_white, 1.25);
coop_draw_cjk(x, y + (_h / 2) + 16, "作者: 诺子小姐", merge_color(c_white, c_yellow, 0.3), 0.78);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
