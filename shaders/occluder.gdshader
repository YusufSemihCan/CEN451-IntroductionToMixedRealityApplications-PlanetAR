shader_type spatial;
// Occluder for detected real surfaces (tables, floors, walls).
// Drawn in the opaque pass, so it writes depth: virtual objects behind it fail the depth test.
// Instead of being invisible, it paints the live camera pixels at the same screen position,
// which is exactly what the in-scene camera background would show there – so the surface itself
// stays invisible while hiding whatever virtual content lies behind it.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_opaque;

#include "res://addons/pocketar/camera_sample.gdshaderinc"

void fragment() {
	vec3 rgb = camera_sample(SCREEN_UV);
	// Same sRGB → linear conversion as PocketAR's camera_3d.gdshader, so colours match exactly.
	ALBEDO = mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}
