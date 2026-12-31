shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The same skin for the few chunks that stand in front of a hidden figure or close to the camera just now: stage/stage.gd swaps them.
#define PEEK
#include "foliage.gdshaderinc"
