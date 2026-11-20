class_name HandOccluder
extends Node3D
## Hand occlusion: the user's hand in front of the phone hides the planets behind it.
##
## True occlusion of arbitrary real objects needs a per-pixel depth map (ARCore Depth API, ARKit
## people occlusion), which PocketAR does not expose. A hand, though, can be found in the camera
## image itself: skin of every tone forms a compact cluster in the image's chroma (CbCr) plane.
## hand_occluder.gdshader is a full-screen pass drawn after all virtual content; where the live
## camera image looks like skin it paints the camera pixels back on top, so the hand appears in front
## of the planets (a hand held up to the phone is always nearer than the objects on the table).
##
## Two things keep it reliable:
##  * [method calibrate] learns the user's own skin colour under the room's current light, so the
##    skin model can be much tighter than the built-in "typical skin" one.
##  * [method learn_background] remembers the colour of the real scene behind each placed object.
##    Those colours are never taken for skin – otherwise a planet on a wooden table (wood is close
##    to skin in colour) would vanish into the table.
##
## The camera colour samples are read back through a tiny SubViewport (camera_probe.gdshader), so
## they work for every camera path (YCbCr or RGB, CPU or GPU textures).
##
## Limitations: other skin-coloured things in view (a face, a sleeve, beige furniture not behind an
## object) also cover planets; a hand that is actually behind a planet still covers it.
## Add under ARView.scene_root and assign [member ar_view] before adding to the tree.
## Hide this node to turn hand occlusion off.

## Typical skin chroma (Cb, Cr) and the half-axes of the ellipse accepted as skin
## (Chai & Ngan's skin cluster: Cb 77–127, Cr 133–173, in 0–255 units).
const DEFAULT_SKIN := Vector2(102.0, 153.0) / 255.0
const DEFAULT_RADIUS := Vector2(27.0, 22.0) / 255.0
## After calibrating, only colours this close to the user's own skin count.
const CALIBRATED_RADIUS := Vector2(16.0, 13.0) / 255.0
## Must match MAX_BACKGROUNDS in hand_occluder.gdshader.
const MAX_BACKGROUNDS: int = 8
## A calibration sample is accepted only if it is plausibly skin under ordinary light.
const CALIBRATION_CB := Vector2(70.0, 135.0) / 255.0
const CALIBRATION_CR := Vector2(128.0, 185.0) / 255.0
const CALIBRATION_MIN_LUMA: float = 0.15
## The probe renders the sampled circle at this many pixels square.
const PROBE_SIZE: int = 24
const MIN_PROBE_PIXELS: int = 32

## View supplying camera packets. Assign before ready.
var ar_view: ARView
## Current skin chroma (Cb, Cr in 0..1).
var skin_center: Vector2 = DEFAULT_SKIN
## True once [method calibrate] succeeded (or a saved calibration was restored with [method set_skin]).
var calibrated: bool = false

var _material: ShaderMaterial
var _quad: MeshInstance3D
var _probe: SubViewport
var _probe_material: ShaderMaterial
var _probe_busy: bool = false
var _has_image: bool = false
var _backgrounds: Dictionary[int, Vector2] = {}   # caller's key -> chroma, oldest first


func _ready() -> void:
	if ar_view == null:
		push_error("HandOccluder requires an ARView")
		return
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/hand_occluder.gdshader")
	# Transparent pass, sorted after everything else there (labels, glows, rings, shadow catchers).
	# (ARView's camera background also uses 127, but it is opaque, so it is drawn in another pass.)
	_material.render_priority = Material.RENDER_PRIORITY_MAX
	_quad = MeshInstance3D.new()
	_quad.name = "HandOcclusionQuad"
	_quad.mesh = QuadMesh.new()
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.ignore_occlusion_culling = true
	# The shader stretches the quad over the whole screen; sitting 1 m in front of the camera just
	# keeps its bounding box inside the view frustum, so it is never culled.
	_quad.position = Vector3(0.0, 0.0, -1.0)
	_quad.visible = false
	ar_view.camera.add_child(_quad)
	_build_probe()
	set_skin(skin_center, calibrated)
	_upload_backgrounds()
	ar_view.packet_applied.connect(_on_packet)
	visibility_changed.connect(_update_quad)
	_on_packet(ar_view.applied_packet)


func _exit_tree() -> void:
	if is_instance_valid(_quad):
		_quad.queue_free()


## Use [param chroma] (Cb, Cr in 0..1) as the skin colour. [param is_calibrated] selects the tight
## (user's own skin) or the loose (typical skin) model.
func set_skin(chroma: Vector2, is_calibrated: bool) -> void:
	skin_center = chroma
	calibrated = is_calibrated
	if _material != null:
		_material.set_shader_parameter("skin_center", chroma)
		_material.set_shader_parameter("skin_radius", CALIBRATED_RADIUS if is_calibrated else DEFAULT_RADIUS)


## Learn the user's skin colour from the camera image inside the circle at [param center] with
## radius [param radius_px] (ARView pixels), where they hold their hand. Coroutine: returns ""
## on success, otherwise a message saying why it failed (the previous skin colour is kept).
func calibrate(center: Vector2, radius_px: float) -> String:
	var sample: Dictionary = await sample_region(center, radius_px)
	if sample.is_empty():
		return "The camera image isn't ready yet. Try again in a moment."
	if float(sample.luma) < CALIBRATION_MIN_LUMA:
		return "Too dark to see your hand. Turn on a light and try again."
	var c: Vector2 = sample.chroma
	if c.x < CALIBRATION_CB.x or c.x > CALIBRATION_CB.y or c.y < CALIBRATION_CR.x or c.y > CALIBRATION_CR.y:
		return "That didn't look like a hand. Fill the circle with your open palm and try again."
	set_skin(c, true)
	return ""


## Remember the colour of the camera image inside the circle at [param center] / [param radius_px]
## (ARView pixels) – the real scene behind a placed object – under [param key]. Colours close to it
## are never taken for skin. Coroutine; call it while no hand is in front of the camera.
func learn_background(key: int, center: Vector2, radius_px: float) -> void:
	var sample: Dictionary = await sample_region(center, radius_px)
	if sample.is_empty():
		return
	_backgrounds.erase(key)   # re-added below as the newest
	_backgrounds[key] = sample.chroma
	while _backgrounds.size() > MAX_BACKGROUNDS:
		_backgrounds.erase(_backgrounds.keys()[0])
	_upload_backgrounds()


func forget_background(key: int) -> void:
	if _backgrounds.erase(key):
		_upload_backgrounds()


func clear_backgrounds() -> void:
	_backgrounds.clear()
	_upload_backgrounds()


## Median colour of the camera image inside the circle at [param center] with radius
## [param radius_px] (ARView pixels): {"luma": float, "chroma": Vector2 (Cb, Cr)}, all 0..1,
## or {} without a camera image. Coroutine: the result is read back after the next frame is drawn.
func sample_region(center: Vector2, radius_px: float) -> Dictionary:
	while _probe_busy:
		await RenderingServer.frame_post_draw
	var view: Vector2 = ar_view.size
	if _probe == null or not _has_image or view.x <= 0.0 or view.y <= 0.0:
		return {}
	_probe_busy = true
	_probe_material.set_shader_parameter("region_center", center / view)
	_probe_material.set_shader_parameter("region_radius", Vector2(radius_px, radius_px) / view)
	_probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image: Image = _probe.get_texture().get_image()
	_probe_busy = false
	if image == null:
		return {}
	var lumas := PackedFloat32Array()
	var cbs := PackedFloat32Array()
	var crs := PackedFloat32Array()
	for y in image.get_height():
		for x in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a < 0.5:
				continue   # outside the circle
			lumas.append(c.r)
			cbs.append(c.g)
			crs.append(c.b)
	if cbs.size() < MIN_PROBE_PIXELS:
		return {}
	# Median, not mean: a few pixels of something else in the circle don't shift the result.
	return {"luma": _median(lumas), "chroma": Vector2(_median(cbs), _median(crs))}


func _on_packet(packet: ARFramePacket) -> void:
	if _material == null:
		return
	if packet == null or packet.session_generation != ar_view.session_generation:
		_has_image = false
	else:
		_has_image = PlaneOccluder.apply_camera_image(_material, packet)
		PlaneOccluder.apply_camera_image(_probe_material, packet)
	_update_quad()


func _update_quad() -> void:
	if _quad != null:
		# Without a camera image the pass would paint black wherever it guessed "skin".
		_quad.visible = _has_image and is_visible_in_tree()


func _upload_backgrounds() -> void:
	if _material == null:
		return
	var list := PackedVector2Array()
	list.resize(MAX_BACKGROUNDS)
	var i: int = 0
	for chroma: Vector2 in _backgrounds.values():
		list[i] = chroma
		i += 1
	_material.set_shader_parameter("backgrounds", list)
	_material.set_shader_parameter("background_count", _backgrounds.size())


func _build_probe() -> void:
	_probe = SubViewport.new()
	_probe.name = "CameraProbe"
	_probe.size = Vector2i(PROBE_SIZE, PROBE_SIZE)
	_probe.disable_3d = true
	_probe.transparent_bg = true   # keeps the probe's "outside the circle" alpha
	_probe.render_target_update_mode = SubViewport.UPDATE_DISABLED   # rendered only when sampling
	_probe_material = ShaderMaterial.new()
	_probe_material.shader = preload("res://shaders/camera_probe.gdshader")
	var rect := ColorRect.new()
	rect.material = _probe_material
	rect.size = Vector2(PROBE_SIZE, PROBE_SIZE)
	_probe.add_child(rect)
	add_child(_probe)


static func _median(values: PackedFloat32Array) -> float:
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1]
