shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
// The same material for the shell of a locked room: uniform `lid` takes it away from above once the door is open.
#define CUT
#define LID
#include "matter.gdshaderinc"
