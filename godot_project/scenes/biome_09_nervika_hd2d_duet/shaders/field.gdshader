shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// 雪原: snow without end, on any height-field mesh.
#define GROUND
#include "snow.gdshaderinc"
