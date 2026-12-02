// Lobby UI. Supports both Direct LAN P2P and Cloud Relay + Smart Co-op Bot.
global.ui_busy = true;
alpha = 0;

mode_view = "choose";           // choose | create_wait | browse | paired_wait | paired
join_code_input = "";
button_hover = -1;
start_emit_timer = 0;
lobby_refresh_timer = 0;
lobby_row_hover = -1;
ip_prompt_id = -1;
cloud_prompt_id = -1;
code_prompt_id = -1;

if (!instance_exists(obj_netctrl))
    instance_create_layer(0, 0, "controllers", obj_netctrl);

coop_refresh_local_save_meta();
keyboard_string = "";
