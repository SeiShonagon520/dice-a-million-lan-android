// Async Dialog callback for LAN Relay IP input.
if (ds_map_exists(async_load, "id") && async_load[? "id"] == ip_prompt_id)
{
    ip_prompt_id = -1;
    if (ds_map_exists(async_load, "status") && async_load[? "status"])
    {
        var _raw = "";
        if (ds_map_exists(async_load, "result"))
            _raw = string(async_load[? "result"]);
        coop_set_relay_host(_raw);
        if (mode_view == "browse" && coop_relay_host() != "")
        {
            if (coop_connect_direct(coop_relay_host(), coop_relay_port()))
                mode_view = "create_wait";
        }
    }
}
