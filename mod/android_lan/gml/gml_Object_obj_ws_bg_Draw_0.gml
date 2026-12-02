var _cam = view_camera[0];
if (_cam == -1) exit;
var _vx = camera_get_view_x(_cam);
var _vy = camera_get_view_y(_cam);
var _vw = camera_get_view_width(_cam);
var _vh = camera_get_view_height(_cam);

var _left_w = max(0, -_vx);
var _right_w = max(0, (_vx + _vw) - 1366);
var _top_h = max(0, -_vy);
var _bot_h = max(0, (_vy + _vh) - 768);
if (_left_w <= 0 && _right_w <= 0 && _top_h <= 0 && _bot_h <= 0) exit;

// Resolve exact current room background color.
var _bg_col = 6972850; // room_main_menu exact RGB(178, 101, 106)
if (room == Room1)
{
    try
    {
        var _lid = layer_get_id("Background");
        if (_lid != -1)
        {
            var _bid = layer_background_get_id(_lid);
            _bg_col = layer_background_get_blend(_bid);
        }
    }
    catch (_e)
    {
        if (instance_exists(obj_bg_color_ctrl))
            _bg_col = obj_bg_color_ctrl.bg_color;
    }
}

var _old_col = draw_get_color();
var _old_alpha = draw_get_alpha();
draw_set_alpha(1);
draw_set_color(_bg_col);

if (_left_w > 0)
    draw_rectangle(_vx - 4, _vy - 4, 0, _vy + _vh + 4, false);
if (_right_w > 0)
    draw_rectangle(1366, _vy - 4, _vx + _vw + 4, _vy + _vh + 4, false);
if (_top_h > 0)
    draw_rectangle(0, _vy - 4, 1366, 0, false);
if (_bot_h > 0)
    draw_rectangle(0, 768, 1366, _vy + _vh + 4, false);

// Seamlessly continue obj_bg's animated pattern into the left and right wings.
if (instance_exists(obj_bg) && surface_exists(obj_bg.surf))
{
    var _sw = surface_get_width(obj_bg.surf);
    var _sh = surface_get_height(obj_bg.surf);
    var _ba = obj_bg.alpha;
    if (_left_w > 0 && _sw >= _left_w)
    {
        var _lx = max(0, _sw - ceil(_left_w) - 2);
        var _lw = _sw - _lx;
        draw_surface_part_ext(obj_bg.surf, _lx, 0, _lw, min(_sh, 768), -_lw, 0, 1, 1, c_white, _ba);
    }
    if (_right_w > 0 && _sw > 0)
    {
        var _rw = min(_sw, ceil(_right_w) + 2);
        draw_surface_part_ext(obj_bg.surf, 0, 0, _rw, min(_sh, 768), 1366, 0, 1, 1, c_white, _ba);
    }
}

draw_set_color(_old_col);
draw_set_alpha(_old_alpha);
