shader_type spatial;
// Hand occlusion. A full-screen pass drawn after all virtual content (planets, labels, glows):
// wherever the live camera image shows the user's skin, it paints those camera pixels back on top,
// so a hand waved in front of the phone covers the planets behind it, as it would in reality.
//
// The hand is assumed to be in front of every virtual object – true for a hand held between the
// phone and the table. Everywhere else the mask is 0 and the pass is invisible: it only ever paints
// the same camera pixels the in-scene background shows.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform,
	depth_test_disabled, depth_draw_never, blend_mix;

#include "res://addons/pocketar/camera_sample.gdshaderinc"
#include "res://shaders/skin.gdshaderinc"

const int MAX_BACKGROUNDS = 8;

// Skin model: an ellipse in the CbCr plane (0..1 units), soft at the edge.
uniform vec2 skin_center = vec2(0.4, 0.6);
uniform vec2 skin_radius = vec2(0.106, 0.086);
// Too dark (noise, shadows) or blown-out pixels carry no reliable colour.
uniform float luma_min = 0.1;
uniform float luma_max = 0.97;
// Colours of the real scene behind the placed objects (e.g. a wooden table). Pixels close to one
// of them are never taken for skin, so an object on a skin-coloured table doesn't vanish.
uniform int background_count = 0;
uniform vec2 backgrounds[8];   // MAX_BACKGROUNDS
uniform vec2 background_radius = vec2(0.027, 0.024);
// Neighbourhood (view pixels) averaged into the mask: removes speckles, fills small gaps.
uniform float spread_px = 3.0;

void vertex() {
	// Full-screen quad (QuadMesh is 1×1). Depth is irrelevant: depth testing is off.
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

float skin_score(vec3 rgb) {
	vec3 ycc = rgb_to_ycbcr(rgb);
	vec2 d = (ycc.yz - skin_center) / skin_radius;
	float score = 1.0 - smoothstep(0.55, 1.0, dot(d, d));
	score *= smoothstep(luma_min, luma_min + 0.06, ycc.x) * (1.0 - smoothstep(luma_max - 0.04, luma_max, ycc.x));
	for (int i = 0; i < MAX_BACKGROUNDS; i++) {
		if (i >= background_count) {
			break;
		}
		vec2 b = (ycc.yz - backgrounds[i]) / background_radius;
		score *= smoothstep(0.35, 1.0, dot(b, b));
	}
	return score;
}

void fragment() {
	vec3 centre = camera_sample(SCREEN_UV);
	vec2 step_uv = spread_px / VIEWPORT_SIZE;
	float score = skin_score(centre) * 2.0;   // the pixel itself counts double
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			if (x != 0 || y != 0) {
				score += skin_score(camera_sample(SCREEN_UV + vec2(float(x), float(y)) * step_uv));
			}
		}
	}
	ALBEDO = srgb_to_linear(centre);
	ALPHA = smoothstep(0.35, 0.7, score / 10.0);
}
