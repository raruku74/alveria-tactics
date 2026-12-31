shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// The same way where a house stands in front of it: thin and quiet.
#define LIFT 0.0
#define SHOWN 0.34
#include "lane.gdshaderinc"
