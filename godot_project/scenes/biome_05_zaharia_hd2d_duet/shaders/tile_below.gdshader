shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back, shadows_disabled;
// 瑠璃タイル as the pool mirrors it.
#define BELOW
#include "tile.gdshaderinc"
