// Async Dialog callbacks for LAN IP (auto-connects right away), Cloud Host, and Cloud Room Code.
if (ds_map_exists(async_load, "id"))
{
    var _aid = async_load[? "id"];
    var _ok = (ds_map_exists(async_load, "status") && async_load[? "status"]);
    var _raw = ds_map_exists(async_load, "result") ? string_trim(string(async_load[? "result"])) : "";

    if (_aid == ip_prompt_id)
    {
        ip_prompt_id = -1;
        if (_ok && _raw != "")
        {
            coop_set_relay_host(_raw);
            if (coop_connect_direct(coop_relay_host(), coop_relay_port()))
                mode_view = "create_wait";
        }
    }
    else if (_aid == cloud_prompt_id)
    {
        cloud_prompt_id = -1;
        if (_ok && _raw != "")
            coop_set_cloud_host(_raw);
    }
    else if (_aid == code_prompt_id)
    {
        code_prompt_id = -1;
        if (_ok && _raw != "")
        {
            var _code = string_upper(string_replace_all(_raw, " ", ""));
            if (global.coop.net_mode == "relay" && global.coop.state == "browsing")
            {
                coop_join_from_browse(_code);
                mode_view = "create_wait";
            }
            else
            {
                coop_cloud_connect("join", _code);
                mode_view = "create_wait";
            }
        }
    }
}
