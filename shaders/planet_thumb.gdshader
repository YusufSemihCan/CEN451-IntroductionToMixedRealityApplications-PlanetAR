// HUD thumbnail: wraps an equirectangular planet texture onto a lit, slowly spinning sphere.
shader_type canvas_item;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool emissive = false;     // the Sun: no day/night shading
uniform float tilt = 0.0;          // axial tilt, radians
uniform float spin_speed = 0.025;  // turns per second

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r) * 1.5, 1e-4);
	float mask = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec3 n = vec3(p.x, -p.y, z);                       // view-space sphere normal
	float c = cos(tilt);
	float s = sin(tilt);
	vec3 m = vec3(c * n.x + s * n.y, -s * n.x + c * n.y, n.z);   // undo the tilt → planet space
	float lon = atan(m.x, m.z);
	float lat = asin(clamp(m.y, -1.0, 1.0));
	vec2 uv = vec2(fract(lon / TAU + 0.5 + TIME * spin_speed), 0.5 - lat / PI);
	vec3 col = textureLod(tex, uv, 2.5).rgb;           // fixed LOD: no seam where longitude wraps
	if (emissive) {
		col *= 1.1 + 0.25 * z;
	} else {
		float light = clamp(dot(n, normalize(vec3(-0.55, 0.45, 0.7))), 0.0, 1.0);
		col *= 0.1 + 1.05 * light;
		col += vec3(0.25, 0.4, 0.6) * pow(1.0 - z, 3.0) * 0.35;   // faint rim
	}
	COLOR = vec4(col, mask);
}
