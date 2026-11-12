// Cloud layer: a slightly larger transparent sphere around Earth.
// The cloud texture is greyscale, so its brightness is used as opacity.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D clouds_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float opacity = 0.9;

void fragment() {
	float c = texture(clouds_tex, UV).r;
	ALBEDO = vec3(1.0);
	ALPHA = c * opacity;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
