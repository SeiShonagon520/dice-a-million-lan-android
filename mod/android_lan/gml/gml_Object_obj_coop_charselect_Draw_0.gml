// Full-viewport backdrop covering ultra-wide cameras edge-to-edge.
var _vx = camera_get_view_x(view_camera[0]);
var _vy = camera_get_view_y(view_camera[0]);
var _vw = camera_get_view_width(view_camera[0]);
var _vh = camera_get_view_height(view_camera[0]);
draw_set_alpha(0.9 * alpha);
draw_set_color(1052688);
draw_rectangle(_vx - 4, _vy - 4, _vx + _vw + 4, _vy + _vh + 4, false);

draw_set_alpha(alpha);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
coop_draw_cjk(1366 / 2, 56, "选择角色", c_white, 1.55);
coop_draw_cjk(1366 / 2, 96, "点击下方角色卡片即可选用 · 绿标为你的选择，青标为队友", c_ltgray, 0.92);

// Touch-friendly [关闭] button in top-right (well clear of corner/FPS).
var _cx1 = 1175; var _cy1 = 44; var _cx2 = 1295; var _cy2 = 96;
var _close_hov = point_in_rectangle(mouse_x, mouse_y, _cx1, _cy1, _cx2, _cy2);
draw_set_color(_close_hov ? merge_color(c_red, c_white, 0.25) : 3158064);
draw_roundrect(_cx1, _cy1, _cx2, _cy2, false);
draw_set_color(c_red);
draw_roundrect(_cx1, _cy1, _cx2, _cy2, true);
coop_draw_cjk((_cx1 + _cx2) * 0.5, (_cy1 + _cy2) * 0.5, "返回", c_white, 1.05);

var _n = min(array_length(global.charlist), grid_cols * grid_rows);
var _preview_idx = (hover_idx >= 0) ? hover_idx : 0;

for (var i = 0; i < _n; i++)
{
    var _col = i mod grid_cols;
    var _row = i div grid_cols;
    var _x = grid_x + (_col * cell_w);
    var _y = grid_y + (_row * cell_h);
    var _cx = _x + (cell_w / 2);
    var _ch = global.charlist[i];
    var _selected = (_ch.ide == global.coop.my_char_ide);
    var _peer = (_ch.ide == global.coop.peer_char_ide);
    var _hovered = (hover_idx == i);

    if (_selected && hover_idx < 0)
        _preview_idx = i;

    var _x1 = _x + 8; var _y1 = _y + 8;
    var _x2 = _x + cell_w - 8; var _y2 = _y + cell_h - 8;

    // Card background tinted with character color.
    var _base_tint = variable_struct_exists(_ch, "color") ? _ch.color : c_gray;
    var _bg_col = merge_color(2368548, _base_tint, _hovered ? 0.28 : (_selected ? 0.22 : 0.1));
    draw_set_alpha(0.96 * alpha);
    draw_set_color(_bg_col);
    draw_roundrect(_x1, _y1, _x2, _y2, false);

    // Header band inside card.
    draw_set_color(merge_color(1710618, _base_tint, 0.16));
    draw_roundrect(_x1 + 2, _y1 + 2, _x2 - 2, _y1 + 30, false);

    // Border highlight.
    var _border_col = merge_color(c_dkgray, _base_tint, 0.45);
    if (_selected) _border_col = c_lime;
    else if (_peer) _border_col = c_aqua;
    else if (_hovered) _border_col = c_white;
    draw_set_alpha(alpha);
    draw_set_color(_border_col);
    draw_roundrect(_x1, _y1, _x2, _y2, true);
    if (_selected || _hovered || _peer)
        draw_roundrect(_x1 + 1, _y1 + 1, _x2 - 1, _y2 - 1, true);

    // Character crisp icon sprite (47x97 centered) or scaled fallback.
    if (variable_struct_exists(_ch, "sprite") && sprite_exists(_ch.sprite))
    {
        draw_sprite_ext(_ch.sprite, 0, _cx + 2, _y + 92, 0.95, 0.95, 0, c_black, 0.45 * alpha);
        draw_sprite_ext(_ch.sprite, 0, _cx, _y + 90, 0.95, 0.95, 0, c_white, alpha);
    }
    else if (variable_struct_exists(_ch, "sprite_sel") && sprite_exists(_ch.sprite_sel))
    {
        draw_sprite_ext(_ch.sprite_sel, 0, _cx, _y + 42, 0.28, 0.28, 0, c_white, alpha);
    }

    // Localized Chinese character name at bottom of card.
    var _cname = coop_char_cn_name(_ch.ide);
    coop_draw_cjk(_cx, _y2 - 18, _cname, _selected ? c_lime : c_white, 1.0);

    // Top badges: P2 (left) and YOU (right).
    if (_peer)
        coop_draw_cjk(_x1 + 28, _y1 + 16, "队友", c_aqua, 0.85);
    if (_selected)
        coop_draw_cjk(_x2 - 28, _y1 + 16, "已选", c_lime, 0.85);
}

// Bottom Character Info Preview Bar.
if (_preview_idx >= 0 && _preview_idx < _n)
{
    var _pch = global.charlist[_preview_idx];
    var _bx1 = grid_x + 8;
    var _by1 = grid_y + (grid_rows * cell_h) + 12;
    var _bx2 = grid_x + (grid_cols * cell_w) - 8;
    var _by2 = 725;
    draw_set_alpha(0.92 * alpha);
    draw_set_color(1973790);
    draw_roundrect(_bx1, _by1, _bx2, _by2, false);
    draw_set_alpha(alpha);
    draw_set_color(merge_color(c_purple, c_white, 0.3));
    draw_roundrect(_bx1, _by1, _bx2, _by2, true);

    var _ptitle = coop_char_cn_name(_pch.ide);
    var _stats_txt = "掷骰: " + string(_pch.stats.rolls)
        + "  |  手牌上限: " + string(_pch.stats.handsize)
        + "  |  每回合骰子: " + string(_pch.stats.diceperturn)
        + "  |  魅力: " + string(_pch.stats.charm);
    var _pdesc = coop_strip_tags(get_translation("char_" + _pch.ide + "_desc"));

    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    coop_draw_cjk(_bx1 + 24, _by1 + 26, _ptitle, c_yellow, 1.2);
    coop_draw_cjk(_bx1 + 130, _by1 + 26, _stats_txt, c_aqua, 0.92);
    draw_set_valign(fa_top);
    draw_set_font(fnt_cjk);
    var _wrap_w = (_bx2 - _bx1 - 48) / 0.9;
    draw_set_color(c_black);
    draw_text_ext_transformed(_bx1 + 26, _by1 + 52, _pdesc, 26, _wrap_w, 0.9, 0.9, 0);
    draw_set_color(c_white);
    draw_text_ext_transformed(_bx1 + 24, _by1 + 50, _pdesc, 26, _wrap_w, 0.9, 0.9, 0);
}

draw_set_alpha(1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
