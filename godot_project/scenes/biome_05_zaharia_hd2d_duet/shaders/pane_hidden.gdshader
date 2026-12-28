shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;
// The same marks where something tall covers them: faint, so that no tile is ever lost behind walls, awnings and palms.
#define HIDDEN
#include "pane.gdshaderinc"
