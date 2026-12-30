shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// Stone, wood, metal, clay that never needs to open: no discard, so the depth test can throw hidden pixels away early.
#include "matter.gdshaderinc"
