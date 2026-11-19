shader_type spatial;
// Shadow catcher: an invisible disc on the real surface under a placed object.
// It is a black, alpha-blended layer whose opacity is the shadow term of the overhead
// shadow light, so it only darkens the camera image where the planets' shadow falls.
// Only the shadow light reaches it (render layers). With no light at all ALPHA stays 0,
// so it can never paint a dark patch by mistake.
// (Not blend_mul: the Mobile renderer stores colour at half scale, so a multiply by "1.0"
// would halve the camera image under the whole disc.)
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	ALBEDO = vec3(0.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	ALPHA = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Fade towards the disc's rim so its edge never shows. UV (0.5, 0.5) is the centre.
		float r = length(UV - vec2(0.5)) * 2.0;
		float fade = 1.0 - smoothstep(0.7, 1.0, r);
		ALPHA = max(ALPHA, strength * fade * (1.0 - ATTENUATION));
	}
}
