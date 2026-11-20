// Shared by hand_occluder.gdshader and camera_probe.gdshader.

// Full-range BT.601 Y'CbCr, all in 0..1 with chroma centred on 0.5 – the exact inverse of
// PocketAR's camera_sample(), so values match what the phone camera delivered.
// Skin of every tone sits in a small, compact cluster of the CbCr plane, nearly independent of
// brightness – which is why the hand is found by its chroma, not its RGB colour.
vec3 rgb_to_ycbcr(vec3 c) {
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	return vec3(y, 0.5 + (c.b - y) * 0.564334, 0.5 + (c.r - y) * 0.713267);
}

vec3 srgb_to_linear(vec3 rgb) {
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}
