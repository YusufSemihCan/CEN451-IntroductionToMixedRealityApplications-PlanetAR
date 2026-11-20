shader_type canvas_item;
// Copies a round region of the live camera image into a tiny SubViewport as Y'CbCr, so the CPU can
// read the colour of what the camera sees there (HandOccluder: calibrating to the user's hand, and
// learning the colour of the scene behind placed objects). Pixels outside the circle get alpha 0.
render_mode unshaded, blend_disabled;

#include "res://addons/pocketar/camera_sample.gdshaderinc"
#include "res://shaders/skin.gdshaderinc"

uniform vec2 region_center = vec2(0.5);   // view UV
uniform vec2 region_radius = vec2(0.1);   // view UV

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	vec3 ycc = rgb_to_ycbcr(camera_sample(region_center + offset * region_radius));
	COLOR = vec4(ycc, length(offset) <= 1.0 ? 1.0 : 0.0);
}
