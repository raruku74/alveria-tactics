shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 瑠璃タイル on walls that open.
#define CUT
#include "tile.gdshaderinc"
