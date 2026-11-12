// Thin blue atmosphere halo: brightest at the planet's edge (Fresnel effect) and on the day side.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.35, 0.6, 1.0, 1.0);
uniform vec3 sun_dir = vec3(-1.0, 0.3, 0.0);   // world-space direction towards the Sun
uniform float intensity = 1.2;

void fragment() {
	// Fresnel: 0 when the surface faces the camera, 1 at grazing angles (the rim).
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float day = smoothstep(-0.3, 0.4, dot(n_world, normalize(sun_dir)));
	ALBEDO = glow_color.rgb * rim * day * intensity;
	ALPHA = 1.0;
}
