shader_type spatial;
// Real-world occlusion. A full-screen pass in the opaque pass that writes, for every pixel where the
// real world's distance is known, the camera image plus that distance into the depth buffer. The
// normal depth test then decides per pixel whether a planet (or its label, glow, orbit…) is in front
// of the real thing or behind it – exactly like a real object would be.
//
// Where the distance comes from:
//  * ARCore's depth map (Depth API): every real surface – furniture, walls, people, hands.
//  * People segmentation mask: pixels that are part of a person. The depth map is low-resolution and
//    lags behind fast movement, so a person pixel takes the nearest depth reading around it; with no
//    reading at all, the person is assumed to be close to the phone (a hand held in front of it).
// Pixels with neither are discarded: nothing is drawn and nothing is occluded there.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform, depth_draw_always;

#include "res://addons/pocketar/camera_sample.gdshaderinc"

// Depth map (metres along the camera axis, FORMAT_RF). Unknown pixels hold a huge value.
uniform bool use_depth = false;
uniform sampler2D depth_texture : filter_linear, repeat_disable;
uniform mat3 depth_transform;            // view UV -> depth-map UV
uniform float depth_max = 20.0;          // readings beyond this are ignored
// Real surfaces are pushed back by bias + bias_per_m × distance, so objects resting on a table are
// not eaten by depth noise (which grows with distance).
uniform float depth_bias = 0.03;
uniform float depth_bias_per_m = 0.02;

// People segmentation (1 = person).
uniform bool use_mask = false;
uniform sampler2D mask_texture : filter_linear, repeat_disable;
uniform mat3 mask_transform;             // view UV -> mask UV
uniform float person_near = 0.3;         // metres: a person with no depth reading is assumed this close
uniform int person_search = 2;           // texels searched around a person pixel for its depth

// Desktop webcam test only: person pixels show this image (the webcam) instead of the AR camera.
uniform bool use_source = false;
uniform sampler2D source_texture : filter_linear, repeat_disable;

const float UNKNOWN = 1e6;

void vertex() {
	// Full-screen quad (QuadMesh is 1×1); the real depth is written per pixel in fragment().
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

bool inside(vec2 uv) {
	return all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
}

// Nearest valid depth reading in a small window of depth-map texels around uv.
float nearest_depth(vec2 uv) {
	ivec2 size = textureSize(depth_texture, 0);
	ivec2 centre = ivec2(uv * vec2(size));
	float best = UNKNOWN;
	for (int y = -person_search; y <= person_search; y++) {
		for (int x = -person_search; x <= person_search; x++) {
			float d = texelFetch(depth_texture, clamp(centre + ivec2(x, y), ivec2(0), size - 1), 0).r;
			if (d > 0.0 && d < depth_max) {
				best = min(best, d);
			}
		}
	}
	return best;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 mask_uv = (mask_transform * vec3(uv, 1.0)).xy;
	bool person = use_mask && inside(mask_uv) && texture(mask_texture, mask_uv).r > 0.5;

	float real = UNKNOWN;
	if (use_depth) {
		vec2 depth_uv = (depth_transform * vec3(uv, 1.0)).xy;
		if (person) {
			real = nearest_depth(depth_uv);
		} else if (inside(depth_uv)) {
			float d = texture(depth_texture, depth_uv).r;
			if (d > 0.0 && d < depth_max) {
				real = d + depth_bias + depth_bias_per_m * d;
			}
		}
	}
	if (person && real >= UNKNOWN) {
		real = person_near;
	}
	if (real >= UNKNOWN) {
		discard;
	}

	vec3 rgb = (use_source && person) ? texture(source_texture, mask_uv).rgb : camera_sample(uv);
	ALBEDO = mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
	vec4 clip = PROJECTION_MATRIX * vec4(0.0, 0.0, -real, 1.0);
	DEPTH = clip.z / clip.w;
}
