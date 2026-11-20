shader_type canvas_item;
// Renders the live camera image exactly as the AR view shows it (same crop and rotation) into a
// small SubViewport, which PeopleSegmenter reads back and hands to the segmentation model.
render_mode blend_disabled;

#include "res://addons/pocketar/camera_sample.gdshaderinc"

void fragment() {
	COLOR = vec4(camera_sample(UV), 1.0);
}
