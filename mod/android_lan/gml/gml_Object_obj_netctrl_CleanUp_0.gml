if (!variable_global_exists("coop") || global.coop == undefined || global.coop.owner != id)
    exit;
if (global.coop.socket >= 0)
{
    network_destroy(global.coop.socket);
    global.coop.socket = -1;
}
if (global.coop.server_socket >= 0)
{
    network_destroy(global.coop.server_socket);
    global.coop.server_socket = -1;
}
if (global.coop.udp_beacon_socket >= 0)
{
    network_destroy(global.coop.udp_beacon_socket);
    global.coop.udp_beacon_socket = -1;
}
if (global.coop.udp_listen_socket >= 0)
{
    network_destroy(global.coop.udp_listen_socket);
    global.coop.udp_listen_socket = -1;
}
if (buffer_exists(global.coop.rx_buf))
{
    buffer_delete(global.coop.rx_buf);
}
global.coop.state = "idle";
show_debug_message("[coop] netctrl destroyed");
