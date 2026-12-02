// Android LAN + Multidice co-op patch script for Dice A Million (PC 1.1.0.8 -> Android VM).
// 1. Removes Windows Steamworks extension and replaces all 13 steam_* calls with GML stubs.
// 2. Imports all Android-adapted multidice GML scripts & objects.
// 3. Applies all multidice hooks into gameplay scripts.

using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using UndertaleModLib;
using UndertaleModLib.Compiler;
using UndertaleModLib.Models;
using UndertaleModLib.Util;

EnsureDataLoaded();

string scriptDir = Environment.GetEnvironmentVariable("DICE_MOD_GML_DIR");
if (string.IsNullOrEmpty(scriptDir) || !Directory.Exists(scriptDir))
{
    string cwdCandidate = Path.Combine(Directory.GetCurrentDirectory(), "mod", "android_lan", "gml");
    if (Directory.Exists(cwdCandidate))
        scriptDir = cwdCandidate;
    else
        scriptDir = @"D:\game\DiceAMillion-LAN\mod\android_lan\gml";
}
if (!Directory.Exists(scriptDir))
    throw new Exception("gml folder not found: " + scriptDir);

// Step 1: Collect Steamworks extension function names & remove EXTN.
var steamExtFuncs = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
foreach (var ext in Data.Extensions)
{
    Console.WriteLine($"[android_lan] Removing extension: {ext.Name?.Content} v{ext.Version?.Content}");
    foreach (var f in ext.Files)
    {
        foreach (var fn in f.Functions)
        {
            if (!string.IsNullOrEmpty(fn.Name?.Content))
                steamExtFuncs.Add(fn.Name.Content);
        }
    }
}
Data.Extensions.Clear();
// Also clear Steamworks_x64.dll from Data.Strings if desired, or keep harmless strings.
// Remove extension UndertaleFunction entries that are NOT referenced anywhere after replacement,
// wait — first replace calls in code, then clean unreferenced extension functions!

Console.WriteLine("[android_lan] Importing GML files from " + scriptDir);
string repoRoot = Directory.GetParent(Directory.GetParent(Directory.GetParent(scriptDir).FullName).FullName).FullName;
string localCloudFile = Path.Combine(repoRoot, "cloud_server.local.txt");
string localCloudAddr = File.Exists(localCloudFile) ? File.ReadAllText(localCloudFile).Trim() : "";
string[] files = Directory.GetFiles(scriptDir, "*.gml");
var group = new CodeImportGroup(Data) { AutoCreateAssets = true };
foreach (string file in files)
{
    string code = File.ReadAllText(file);
    string name = Path.GetFileNameWithoutExtension(file);
    if (name == "gml_GlobalScript_scr_coop_net" && !string.IsNullOrEmpty(localCloudAddr))
    {
        code = code.Replace("function coop_cloud_default_host() { return \"127.0.0.1:7777\"; }",
                            $"function coop_cloud_default_host() {{ return \"{localCloudAddr}\"; }}");
        Console.WriteLine("[android_lan] Applied local cloud server override from cloud_server.local.txt (gitignored).");
    }
    group.QueueReplace(name, code);
    Console.WriteLine($"[android_lan] queue {name}");
}
group.Import();

string[] ourObjects = new[] { "obj_netctrl", "obj_coopbutton", "obj_coop_lobby", "obj_coop_charselect", "obj_peer_dice", "obj_ws_bg" };
foreach (string objName in ourObjects)
{
    var obj = Data.GameObjects.ByName(objName);
    if (obj == null)
    {
        Console.WriteLine($"[android_lan] WARN: object {objName} not found");
        continue;
    }
    obj.Visible = true;
    obj.Persistent = (objName == "obj_netctrl" || objName == "obj_ws_bg");
    obj.Awake = true;
}

// Step 2: Replace Steamworks calls + apply multidice hooks.
var hookGroup = new CodeImportGroup(Data);

string[] steamCodeEntries = new[] {
    "gml_GlobalScript_scr_achievement_functions",
    "gml_Object_obj_deckctrl_Step_0",
    "gml_Object_obj_leaderboard_Create_0",
    "gml_Object_obj_leaderboard_Step_0",
    "gml_Object_obj_leaderboard_Draw_0",
    "gml_Object_obj_main_menu_Draw_0",
    "gml_Object_obj_savetransfer_Create_0",
    "gml_Object_obj_settings_Create_0",
    "gml_Object_obj_settings_Step_0",
    "gml_Object_obj_settings_Other_3"
};

var steamReplaces = new (string from, string to)[] {
    ("steam_initialised(", "mob_steam_false("),
    ("steam_init(", "mob_steam_false("),
    ("steam_shutdown(", "mob_steam_noop("),
    ("steam_update(", "mob_steam_noop("),
    ("steam_stats_ready(", "mob_steam_false("),
    ("steam_get_achievement(", "mob_steam_false_1("),
    ("steam_set_achievement(", "mob_steam_false_1("),
    ("steam_reset_all_stats_achievements(", "mob_steam_noop("),
    ("steam_download_friends_scores(", "mob_steam_neg1_1("),
    ("steam_upload_score_ext(", "mob_steam_neg1_3("),
    ("steam_get_persona_name(", "mob_steam_name("),
    ("steam_is_screenshot_requested(", "mob_steam_false("),
    ("steam_send_screenshot(", "mob_steam_noop_3("),
};

foreach (var entry in steamCodeEntries)
{
    if (Data.Code.ByName(entry) == null) continue;
    foreach (var (from, to) in steamReplaces)
    {
        try { hookGroup.QueueFindReplace(entry, from, to); } catch {}
    }
}

// Enable native Android mobile UI/touch mode (PC data.win hardcodes check_if_mobile=false, check_if_pc=true).
TryReplace("gml_GlobalScript_scr_platform_functions",
    "function check_if_mobile()\n{\n    return false;\n}",
    "function check_if_mobile()\n{\n    return (os_type == os_android || os_type == os_ios);\n}");
TryReplace("gml_GlobalScript_scr_platform_functions",
    "function check_if_pc()\n{\n    return true;\n}",
    "function check_if_pc()\n{\n    return !(os_type == os_android || os_type == os_ios);\n}");

// Keep Android fullscreen widescreen with zero black bars and zero stretching.
hookGroup.QueueAppend(
    "gml_Object_obj_settings_Create_0",
    "\nif (!instance_exists(obj_ws_bg)) instance_create_depth(0, 0, 3350, obj_ws_bg);\n");
hookGroup.QueueAppend(
    "gml_Object_obj_settings_Step_0",
    "\ncoop_update_widescreen_view();\n");
TryReplace("gml_Object_obj_display_Draw_64",
    "draw_surface(application_surface, 0, 0);",
    "coop_draw_widescreen_display();");

// Fix widescreen off-center bug when overlapping screen shakes (e.g., roll + achievement popup) reset camera X to 0!
TryReplace("gml_GlobalScript_scr_screen_shake",
    "camera_set_view_pos(view_camera[0], 0, 0);",
    "camera_set_view_pos(view_camera[0], variable_global_exists(\"_ws_cam_x\") ? global._ws_cam_x : 0, variable_global_exists(\"_ws_cam_y\") ? global._ws_cam_y : 0);");
TryReplace("gml_Object_obj_screenshake_Create_0",
    "cam_x = camera_get_view_x(view_camera[0]);\ncam_y = camera_get_view_y(view_camera[0]);",
    "cam_x = variable_global_exists(\"_ws_cam_x\") ? global._ws_cam_x : camera_get_view_x(view_camera[0]);\ncam_y = variable_global_exists(\"_ws_cam_y\") ? global._ws_cam_y : camera_get_view_y(view_camera[0]);");
TryReplace("gml_Object_obj_screenwave_Create_0",
    "cam_x = camera_get_view_x(view_camera[0]);\ncam_y = camera_get_view_y(view_camera[0]);",
    "cam_x = variable_global_exists(\"_ws_cam_x\") ? global._ws_cam_x : camera_get_view_x(view_camera[0]);\ncam_y = variable_global_exists(\"_ws_cam_y\") ? global._ws_cam_y : camera_get_view_y(view_camera[0]);");

// Hide main-menu's offscreen backbutton on widescreen displays when not in char-select.
if (Data.Code.ByName("gml_Object_obj_backbutton_Draw_73") != null)
    hookGroup.QueuePrepend("gml_Object_obj_backbutton_Draw_73",
        "\nif (mainmenu && instance_exists(obj_main_menu) && obj_main_menu.state != \"char\" && x > 1360) exit;\n");
if (Data.Code.ByName("gml_Object_obj_backbutton_Step_0") != null)
    hookGroup.QueuePrepend("gml_Object_obj_backbutton_Step_0",
        "\nif (mainmenu && instance_exists(obj_main_menu) && obj_main_menu.state != \"char\" && x > 1360) { x = 1486 - obj_main_menu.char_mod; exit; }\n");

// Hide offscreen-parked backbutton on ultra-wide screens (playfield is 0..1366).
if (Data.Code.ByName("gml_Object_obj_backbutton_Draw_0") != null)
    hookGroup.QueuePrepend("gml_Object_obj_backbutton_Draw_0", "\nif (x > 1360 || x < -100) exit;\n");

// Spawn CO-OP button cleanly below Settings on mobile & PC main menu.
hookGroup.QueueAppend(
    "gml_Object_obj_main_menu_Create_0",
    "\ninstance_create_layer(683, 730, \"controllers\", obj_coopbutton);\n");

hookGroup.QueueAppend(
    "gml_Object_obj_diceroll_dice_Create_0",
    "\ncoop_send_roll_die(die, image_index, num, position_x, position_y);\n");

hookGroup.QueueAppend(
    "gml_Object_obj_dice_Create_0",
    "\ncoop_peer = false;\ncoop_peer_owner = \"\";\n");

hookGroup.QueuePrepend(
    "gml_Object_obj_dice_Step_0",
    "\nif (coop_peer && setup && !discarded)\n{\n    selected = true;\n    hovered = false;\n}\n");

hookGroup.QueuePrepend(
    "gml_Object_obj_dice_Draw_0",
    @"
if (coop_peer && setup && !discarded)
{
    var _coop_outline_color = make_color_rgb(70, 170, 255);
    var _o = 4;
    draw_sprite_ext(sprite_index, image_index, x - _o, y,      1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x + _o, y,      1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x,      y - _o, 1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x,      y + _o, 1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x - _o, y - _o, 1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x + _o, y - _o, 1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x - _o, y + _o, 1, 1, shaker, _coop_outline_color, 1.0);
    draw_sprite_ext(sprite_index, image_index, x + _o, y + _o, 1, 1, shaker, _coop_outline_color, 1.0);
}
");

void TryReplace(string codeName, string find, string repl)
{
    try { hookGroup.QueueFindReplace(codeName, find, repl); }
    catch (Exception ex) { Console.WriteLine($"[android_lan] WARN FindReplace {codeName}: {ex.Message}"); }
}

TryReplace("gml_GlobalScript_scr_save_functions",
    "obj_runctrl.total_score = BigZero();",
    "obj_runctrl.total_score = BigZero(); coop_on_back_to_menu();");

// Isolate co-op autosaves into coop_run_<profile>.sav so solo run_<profile>.sav is never overwritten.
TryReplace("gml_GlobalScript_scr_save_functions",
    "function save_master(arg0, arg1, arg2)\n{",
    "function save_master(arg0, arg1, arg2)\n{\n    if (arg2 && variable_global_exists(\"coop\") && global.coop != undefined && global.coop.is_coop_run) { coop_save_current_run(); arg2 = false; if (!arg0 && !arg1) exit; }");

TryReplace("gml_GlobalScript_scr_save_functions",
    "if (!arg0)\n    {\n        save_data();\n    }",
    "if (!arg0 && variable_global_exists(\"coop\") && global.coop != undefined && global.coop.is_coop_run) { save_data(); coop_save_current_run(); exit; }\n    if (!arg0)\n    {\n        save_data();\n    }");

// obj_roundend_Create_0 already includes coop_rebase() in gml_Object_obj_roundend_Create_0.gml.

TryReplace("gml_Object_obj_dice_Step_0",
    "                    dice_roll_stat(die);",
    "                    if (!coop_peer) dice_roll_stat(die);");

TryReplace("gml_Object_obj_dice_Step_0",
    "                    obj_deckctrl.generated_dice--;",
    "                    if (!coop_peer) obj_deckctrl.generated_dice--;");

TryReplace("gml_Object_obj_dice_Step_0",
    "if (exhaust && !check_for_enchant(die, \"eternal\"))",
    "if (exhaust && !check_for_enchant(die, \"eternal\") && !coop_peer)");

TryReplace("gml_Object_obj_deckctrl_Create_0",
    "                round_end();",
    "                coop_mark_scoring_done(); if (coop_round_end_allowed()) round_end();");

TryReplace("gml_GlobalScript_scr_save_functions",
    "var _check = true;\n            if (_this.info_mode)",
    "var _check = !(variable_instance_exists(_this, \"coop_peer\") && _this.coop_peer);\n            if (_this.info_mode)");

TryReplace("gml_Object_obj_deckctrl_Create_0",
    "array_push(thrown_dice, selected_dice[i].die.num);",
    "if (!(variable_instance_exists(selected_dice[i], \"coop_peer\") && selected_dice[i].coop_peer)) array_push(thrown_dice, selected_dice[i].die.num);");

TryReplace("gml_Object_obj_dice_Create_0",
    "if (!audio_is_playing(snd_glassbreak))",
    "if (coop_peer) { instance_destroy(); exit; } if (!audio_is_playing(snd_glassbreak))");

TryReplace("gml_Object_obj_dice_Step_0",
    "if (_this.deck_num > deck_num)",
    "if (variable_instance_exists(_this, \"deck_num\") && !(variable_instance_exists(_this, \"coop_peer\") && _this.coop_peer) && _this.deck_num > deck_num)");

TryReplace("gml_Object_obj_dice_Step_0",
    "array_push(obj_deckctrl.discards, die);",
    "if (!coop_peer) array_push(obj_deckctrl.discards, die);");

TryReplace("gml_GlobalScript_scr_card_functions",
    "array_push(obj_deckctrl.discards, die);",
    "if (!coop_peer) array_push(obj_deckctrl.discards, die);");

TryReplace("gml_Object_obj_boardmap_Draw_0",
    "obj_runctrl.board_pos += movedice[o].die.faces[movedice[o].image_index].value;",
    "if (!coop_board_pick_or_queue(movedice[o].die.faces[movedice[o].image_index].value, b)) break; obj_runctrl.board_pos += movedice[o].die.faces[movedice[o].image_index].value;");

// Boss-clear special currency (cubes) converter:
// Keep cubes per-player independent, while rebasing the symmetric leftover-pips drain
// so neither player drains the other's pips before converting their own cubes.
TryReplace("gml_Object_obj_cubesconverter_Step_0",
    "        subtract_score(global.score);",
    "        if (is_real(finalscore) && finalscore < 0) finalscore = 0;\n        subtract_score(global.score);\n        coop_rebase();");

// Shared extra-branch road triggers:
// 1) Special card "reward" used on map -> broadcast to peer so both players get branch choice.
// 2) Normal map dice-roll branch condition win -> broadcast to peer so both players share the trigger.
TryReplace("gml_GlobalScript_scr_card_functions",
    "                    var _dic = instance_create_layer(0, 0, \"hud\", obj_diceroll);\n                    _dic.dice_done = true;",
    "                    var _dic = instance_create_layer(0, 0, \"hud\", obj_diceroll);\n                    _dic.dice_done = true;\n                    coop_broadcast_branch_card();");

TryReplace("gml_GlobalScript_scr_map_functions",
    "    if (arg0.cond.state == \"won\")\n    {\n        audio_play_sound(snd_score, 10, false);\n    }",
    "    if (arg0.cond.state == \"won\")\n    {\n        audio_play_sound(snd_score, 10, false);\n        coop_broadcast_branch_win(arg0);\n    }");

// Mutual achievement & collection unlock sync during co-op runs.
TryReplace("gml_GlobalScript_scr_achievement_functions",
    "    if (!arg2)\n    {\n        save_master(false, true, false);\n    }",
    "    if (!arg2)\n    {\n        save_master(false, true, false);\n        coop_broadcast_unlock(arg1, _elem_ide);\n    }");

TryReplace("gml_GlobalScript_scr_dice_functions",
    "ring_take_stat(arg0);",
    "ring_take_stat(arg0); coop_broadcast_collect(\"ring\", arg0.ide);");

TryReplace("gml_GlobalScript_scr_dice_functions",
    "dice_take_stat(arg0);",
    "dice_take_stat(arg0); coop_broadcast_collect(\"dice\", arg0.ide);");

TryReplace("gml_GlobalScript_scr_dice_functions",
    "global.enchantlist[i].status = \"new\";",
    "global.enchantlist[i].status = \"new\"; coop_broadcast_collect(\"enchant\", global.enchantlist[i].ide);");

TryReplace("gml_GlobalScript_scr_dice_functions",
    "global.curselist[i].status = \"new\";",
    "global.curselist[i].status = \"new\"; coop_broadcast_collect(\"curse\", global.curselist[i].ide);");

TryReplace("gml_GlobalScript_scr_card_functions",
    "        arg1();\n        for (var i = 0; i < array_length(global.cardlist); i++)",
    "        arg1();\n        coop_broadcast_collect(\"card\", arg0.ide);\n        for (var i = 0; i < array_length(global.cardlist); i++)");

hookGroup.QueueAppend("gml_Object_obj_gameover_Create_0", "\ncoop_gameover_broadcasted_local = false;\n");
hookGroup.QueuePrepend("gml_Object_obj_gameover_Step_0", @"
if (variable_global_exists(""coop"") && global.coop != undefined && global.coop.is_coop_run
    && !global.coop.gameover_broadcasted && !coop_gameover_broadcasted_local)
{
    coop_gameover_broadcasted_local = true;
    global.coop.gameover_broadcasted = true;
    coop_delete_saved_run();
    coop_send({ type: ""GAME_OVER"", winmode: (variable_instance_exists(self, ""winmode"") && winmode) });
}
");

hookGroup.QueueAppend("gml_Object_obj_shop_nextround_Draw_0", @"
if (setup && variable_global_exists(""coop"")
    && global.coop != undefined
    && global.coop.is_coop_run
    && global.coop.my_shop_queued
    && instance_exists(obj_shop) && obj_shop.state == obj_shop.state_shop)
{
    var _tick = floor(current_time / 350) mod 3;
    var _dots = (_tick == 0) ? ""."" : ((_tick == 1) ? "".."" : ""..."");
    var _scale_bump = sin(current_time / 200) * 0.1;
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    coop_draw_cjk(x, y - 62, ""等待队友"" + _dots, c_yellow, 1.3 + _scale_bump);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
");

hookGroup.QueueAppend("gml_Object_obj_map_Draw_73", @"
if (timed && !nextwave && variable_global_exists(""coop"") && global.coop != undefined && global.coop.is_coop_run)
{
    var _roll_btn_x = b_x + button_offset;
    var _skip_btn_x = b_x + (button_offset * 2);
    var _tag_y = b_y - 80;
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _mine = global.coop.my_map_vote;
    var _peer = global.coop.peer_map_vote;
    if (_mine == ""roll"" && _peer == ""roll"")
        coop_draw_cjk(_roll_btn_x, _tag_y, ""双方已选"", c_lime, 1.15);
    else if (_mine == ""roll"")
        coop_draw_cjk(_roll_btn_x, _tag_y, ""你已选"", c_lime, 1.15);
    else if (_peer == ""roll"")
        coop_draw_cjk(_roll_btn_x, _tag_y, ""队友已选"", c_aqua, 1.15);
    if (canskip)
    {
        if (_mine == ""skip"" && _peer == ""skip"")
            coop_draw_cjk(_skip_btn_x, _tag_y, ""双方已选"", c_lime, 1.15);
        else if (_mine == ""skip"")
            coop_draw_cjk(_skip_btn_x, _tag_y, ""你已选"", c_lime, 1.15);
        else if (_peer == ""skip"")
            coop_draw_cjk(_skip_btn_x, _tag_y, ""队友已选"", c_aqua, 1.15);
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
");

hookGroup.Import();
Console.WriteLine("[android_lan] Hooks imported.");

// Step 3: Remove any leftover Steamworks extension UndertaleFunction entries.
int removedFuncs = 0;
for (int i = Data.Functions.Count - 1; i >= 0; i--)
{
    var fnName = Data.Functions[i].Name?.Content;
    if (fnName != null && steamExtFuncs.Contains(fnName))
    {
        Data.Functions.RemoveAt(i);
        removedFuncs++;
    }
}
Console.WriteLine($"[android_lan] Removed {removedFuncs} Steamworks extension function entries.");

// Step 4: Inject extra CJK glyphs (e.g. 诺姐网服召唤址联陪刻络) into fnt_cjk's empty bottom atlas band (Y=900),
// then verify every CJK character used in mod\android_lan\gml\ exists in fnt_cjk.
var cjkFont = Data.Fonts.ByName("fnt_cjk");
if (cjkFont != null)
{
    string modDir = Directory.GetParent(scriptDir).FullName;
    string extraPng = Path.Combine(modDir, "extra_glyphs.png");
    string extraJson = Path.Combine(modDir, "extra_glyphs.json");
    if (!File.Exists(extraPng) || !File.Exists(extraJson))
        throw new Exception($"[android_lan] Missing extra glyph resources: {extraPng} / {extraJson}");
    {
        var existingSet = new HashSet<ushort>(cjkFont.Glyphs.Select(g => g.Character));
        var texItem = cjkFont.Texture;
        var texData = texItem.TexturePage.TextureData;
        using var baseMagick = texData.Image.GetMagickImage();
        using var stripMagick = GMImage.FromPng(File.ReadAllBytes(extraPng)).GetMagickImage();
        int dstOriginX = texItem.SourceX + 4;
        int dstOriginY = texItem.SourceY + 900;
        baseMagick.Composite(stripMagick, dstOriginX, dstOriginY, ImageMagick.CompositeOperator.Over);
        texData.Image = GMImage.FromMagickImage(baseMagick).ConvertToPng();

        using var doc = JsonDocument.Parse(File.ReadAllText(extraJson));
        int added = 0;
        foreach (var el in doc.RootElement.EnumerateArray())
        {
            ushort code = (ushort)el.GetProperty("code").GetInt32();
            if (existingSet.Contains(code)) continue;
            int gx = 4 + el.GetProperty("x").GetInt32();
            int gy = 900 + el.GetProperty("y").GetInt32();
            ushort gw = (ushort)el.GetProperty("w").GetInt32();
            ushort gh = (ushort)el.GetProperty("h").GetInt32();
            short gshift = (short)el.GetProperty("shift").GetInt32();
            short goff = (short)el.GetProperty("offset").GetInt32();
            cjkFont.Glyphs.Add(new UndertaleFont.Glyph
            {
                Character = code,
                SourceX = (ushort)gx,
                SourceY = (ushort)gy,
                SourceWidth = gw,
                SourceHeight = gh,
                Shift = gshift,
                Offset = goff
            });
            existingSet.Add(code);
            added++;
        }
        // Keep Glyphs sorted by Character ascending (GameMaker binary-searches glyphs).
        var sorted = cjkFont.Glyphs.OrderBy(g => g.Character).ToList();
        cjkFont.Glyphs.Clear();
        foreach (var g in sorted) cjkFont.Glyphs.Add(g);
        Console.WriteLine($"[android_lan] Injected {added} extra CJK glyphs into fnt_cjk (total={cjkFont.Glyphs.Count}).");
    }

    var glyphSet = new HashSet<ushort>();
    foreach (var g in cjkFont.Glyphs) glyphSet.Add(g.Character);
    var missing = new HashSet<char>();
    foreach (string file in files)
    {
        string text = File.ReadAllText(file);
        bool inStr = false;
        for (int i = 0; i < text.Length; i++)
        {
            char c = text[i];
            if (c == '"' && (i == 0 || text[i - 1] != '\\')) { inStr = !inStr; continue; }
            if (inStr && c >= 0x2E80 && !glyphSet.Contains((ushort)c))
                missing.Add(c);
        }
    }
    if (missing.Count > 0)
        throw new Exception($"[android_lan] fnt_cjk missing {missing.Count} glyphs: {new string(missing.ToArray())}");
    Console.WriteLine("[android_lan] fnt_cjk glyph coverage: 100% OK!");
}
else
{
    throw new Exception("[android_lan] fnt_cjk font not found in game.droid!");
}
Console.WriteLine("[android_lan] Patch complete!");
