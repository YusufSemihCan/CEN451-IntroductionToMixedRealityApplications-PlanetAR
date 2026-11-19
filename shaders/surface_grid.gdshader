// Detected surfaces: a faint fill plus a world-space dot grid that brightens near the placement cursor.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.55, 0.88, 1.0, 1.0);
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);   // world point to highlight (the reticle)
uniform float spacing = 0.05;                   // metres between dots
uniform float dot_radius = 0.09;                // in grid cells

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = world_pos.xz / spacing;
	float d = length(fract(g) - 0.5);
	float aa = max(fwidth(d), 1e-4);
	float dots = 1.0 - smoothstep(dot_radius - aa, dot_radius + aa, d);
	// Far away the dots become smaller than a pixel: fade them out instead of shimmering.
	dots *= 1.0 - smoothstep(0.25, 0.6, fwidth(g.x));
	float near = 1.0 - smoothstep(0.08, 0.5, distance(world_pos, focus));
	ALBEDO = color.rgb;
	ALPHA = dots * mix(0.35, 0.95, near) + 0.05 + 0.08 * near;
}
