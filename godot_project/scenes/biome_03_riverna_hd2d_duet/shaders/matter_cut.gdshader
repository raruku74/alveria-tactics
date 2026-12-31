shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// The same material for everything that opens a window (halls, houses, the crane, the lighthouse) or may stand close to the camera.
#define CUT
#include "matter.gdshaderinc"
