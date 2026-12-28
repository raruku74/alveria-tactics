shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back, shadows_disabled;
// The version the mirror picture of the pool uses: no relief, no shadow map.
#define BELOW
#include "matter.gdshaderinc"
