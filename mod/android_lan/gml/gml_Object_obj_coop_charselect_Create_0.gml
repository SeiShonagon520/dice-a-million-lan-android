// Modal for picking a character in a coop run.
// Opened by obj_coop_lobby; sits at very low depth so nothing draws over it.

depth = -10000;
global.ui_busy = true;
alpha = 0;
hover_idx = -1;                 // index into global.charlist, or -1

coop_log("charselect: opened (n=" + string(array_length(global.charlist)) + ")");

// Layout: 6 columns x 2 rows = 12 cards (shows all 12 characters!), centered in 1366x768.
grid_cols = 6;
grid_rows = 2;
cell_w = 196;
cell_h = 180;
grid_x = (1366 / 2) - ((grid_cols * cell_w) / 2);
grid_y = 140;
