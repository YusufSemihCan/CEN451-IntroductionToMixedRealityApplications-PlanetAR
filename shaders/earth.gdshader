// Earth surface: daytime colour map, plus city lights that glow only on the night side.
shader_type spatial;

uniform sampler2D day_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D night_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-1.0, 0.3, 0.0);   // world-space direction TOWARDS the Sun (set from GDScript)
uniform float night_strength = 2.0;

void fragment() {
	ALBEDO = texture(day_tex, UV).rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	// NORMAL is in view space; convert to world space to compare with the Sun direction.
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float sun_facing = dot(n_world, normalize(sun_dir));        // 1 = noon, 0 = terminator, −1 = midnight
	float night = smoothstep(0.05, -0.25, sun_facing);          // 0 on the day side → 1 on the night side
	EMISSION = texture(night_tex, UV).rgb * night * night_strength;
}
