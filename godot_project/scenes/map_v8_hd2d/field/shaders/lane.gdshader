shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

#define LIFT 0.05
#define SHOWN 1.0
#include "lane.gdshaderinc"
