shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back, shadows_disabled;
// The version for the picture that the river mirrors: no relief, no shadow map.
#define BELOW
#include "matter.gdshaderinc"
