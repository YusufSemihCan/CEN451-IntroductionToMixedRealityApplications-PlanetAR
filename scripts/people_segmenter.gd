class_name PeopleSegmenter
extends Node
## People segmentation: a per-pixel "this is a person" mask (hands, arms, bodies) from an ML model
## (MediaPipe ImageSegmenter, selfie_segmenter.tflite), used by RealOccluder so real people in
## front of a planet hide it with crisp edges.
##
## Backends:
##  * Android – the PlanetsARSegmenter plugin (android_plugins/people_segmenter). Each frame a small
##    copy of the camera image as shown on screen is rendered (camera_probe.gdshader), read back
##    without stalling the GPU, and segmented on a background thread; the mask comes back a frame
##    or two later.
##  * Desktop – tools/webcam_segmenter.py runs the same model on the computer's webcam and streams
##    the mask and the webcam image here over UDP (run the app with --webcam). That image is then
##    shown instead of the AR camera wherever a person is, so the effect can be tested at a desk.
##
## The mask is in "source" UV space; [member mask_transform] maps the view's UV (0..1, top-left
## origin) into it. On Android the source is the view itself, so it is the identity.

## Mask long side in pixels (the model's input is 256×256).
const PROBE_LONG_SIDE: int = 256
## A mask older than this (ms) is dropped: the person may have moved away meanwhile.
const MAX_MASK_AGE_MS: int = 400
const UDP_PORT: int = 47431
const PLUGIN_NAME: String = "PlanetsARSegmenter"

## View supplying camera packets. Assign before adding to the tree.
var ar_view: ARView
## Person mask (R8, 1 = person), or null.
var mask_texture: ImageTexture
## The mask on the CPU, for point queries ([method person_at]).
var mask_image: Image
## View UV → mask UV.
var mask_transform := Transform2D.IDENTITY
## Desktop webcam test: the image the mask belongs to (shown where a person is), else null.
var source_texture: ImageTexture

var _plugin: Object
var _udp: PacketPeerUDP
var _probe: SubViewport
var _probe_material: ShaderMaterial
var _in_flight: bool = false
var _mask_time: int = -1000000
var _status: String = "starting"


func _ready() -> void:
	if Engine.has_singleton(PLUGIN_NAME):
		_plugin = Engine.get_singleton(PLUGIN_NAME)
		var error: String = _plugin.start()
		if error.is_empty():
			_build_probe()
			_status = "on"
		else:
			_plugin = null
			_status = error
	elif "--webcam" in OS.get_cmdline_user_args():
		_udp = PacketPeerUDP.new()
		if _udp.bind(UDP_PORT, "127.0.0.1") == OK:
			_status = "waiting for tools/webcam_segmenter.py"
		else:
			_udp = null
			_status = "UDP port %d is busy" % UDP_PORT
	else:
		_status = "not available on this platform"


func _exit_tree() -> void:
	if _udp != null:
		_udp.close()
	if _plugin != null:
		_plugin.stop()


## True while a recent mask is available.
func has_mask() -> bool:
	return mask_texture != null and Time.get_ticks_msec() - _mask_time <= MAX_MASK_AGE_MS


## Short human-readable state, e.g. for Settings.
func status() -> String:
	return _status


## Person confidence (0..1) at view UV [param uv].
func person_at(uv: Vector2) -> float:
	if not has_mask() or mask_image == null:
		return 0.0
	var p: Vector2 = mask_transform * uv
	if p.x < 0.0 or p.y < 0.0 or p.x >= 1.0 or p.y >= 1.0:
		return 0.0
	return mask_image.get_pixel(int(p.x * mask_image.get_width()), int(p.y * mask_image.get_height())).r


## Test hook (desktop demos): use [param mask] (FORMAT_L8/R8, view space) as if the model produced it.
func set_test_mask(mask: Image) -> void:
	mask_transform = Transform2D.IDENTITY
	_set_mask(mask)
	_mask_time = 1 << 60   # never stale


func _process(_delta: float) -> void:
	if _plugin != null:
		_poll_plugin()
		if not _in_flight:
			_capture()
	elif _udp != null:
		_poll_udp()


# ---------------------------------------------------------------- Android

func _capture() -> void:
	var packet: ARFramePacket = ar_view.applied_packet
	if packet == null or not PlaneOccluder.apply_camera_image(_probe_material, packet):
		return
	var view: Vector2 = ar_view.size
	if view.x < 2.0 or view.y < 2.0:
		return
	var scale: float = PROBE_LONG_SIDE / maxf(view.x, view.y)
	var size := Vector2i(maxi(16, roundi(view.x * scale)), maxi(16, roundi(view.y * scale)))
	if _probe.size != size:
		_probe.size = size
		(_probe.get_child(0) as Control).size = Vector2(size)
	_in_flight = true
	_probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	var texture_rid: RID = RenderingServer.texture_get_rd_texture(_probe.get_texture().get_rid())
	if rd != null and texture_rid.is_valid():
		# Asynchronous readback: the GPU is never stalled waiting for this tiny image.
		var error: int = rd.texture_get_data_async(texture_rid, 0, func(data: PackedByteArray) -> void:
			_submit(data, size))
		if error == OK:
			return
	var image: Image = _probe.get_texture().get_image()
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
		_submit(image.get_data(), size)
	else:
		_in_flight = false


func _submit(rgba: PackedByteArray, size: Vector2i) -> void:
	_in_flight = false
	if rgba.size() != size.x * size.y * 4:
		_status = "unexpected probe format (%d bytes)" % rgba.size()
		return
	_plugin.submit(rgba, size.x, size.y)


func _poll_plugin() -> void:
	var data: PackedByteArray = _plugin.take_mask()
	if data.is_empty():
		var error: String = _plugin.last_error()
		if not error.is_empty():
			_status = error
		return
	var w: int = _plugin.mask_width()
	var h: int = _plugin.mask_height()
	if data.size() != w * h:
		return
	mask_transform = Transform2D.IDENTITY
	_set_mask(Image.create_from_data(w, h, false, Image.FORMAT_R8, data))
	_status = "on"


func _build_probe() -> void:
	_probe = SubViewport.new()
	_probe.name = "SegmentationProbe"
	_probe.size = Vector2i(PROBE_LONG_SIDE, PROBE_LONG_SIDE)
	_probe.disable_3d = true
	_probe.render_target_update_mode = SubViewport.UPDATE_DISABLED   # rendered only when capturing
	_probe_material = ShaderMaterial.new()
	_probe_material.shader = preload("res://shaders/camera_probe.gdshader")
	var rect := ColorRect.new()
	rect.material = _probe_material
	rect.size = Vector2(_probe.size)
	_probe.add_child(rect)
	add_child(_probe)


# ---------------------------------------------------------------- desktop webcam

func _poll_udp() -> void:
	var latest := PackedByteArray()
	while _udp.get_available_packet_count() > 0:
		latest = _udp.get_packet()   # only the newest one matters
	if latest.size() < 12 or latest.slice(0, 4).get_string_from_ascii() != "PSEG":
		return
	var w: int = latest.decode_u16(4)
	var h: int = latest.decode_u16(6)
	var jpeg_size: int = latest.decode_u32(8)
	if latest.size() != 12 + w * h + jpeg_size:
		return
	var frame := Image.new()
	if frame.load_jpg_from_buffer(latest.slice(12 + w * h)) != OK:
		return
	if source_texture == null or source_texture.get_size() != Vector2(frame.get_size()):
		source_texture = ImageTexture.create_from_image(frame)
	else:
		source_texture.update(frame)
	mask_transform = _cover_transform(ar_view.size, Vector2(frame.get_size()))
	_set_mask(Image.create_from_data(w, h, false, Image.FORMAT_R8, latest.slice(12, 12 + w * h)))
	_status = "on (webcam)"


## View UV → UV of a source image of [param source] pixels scaled to cover the view (centre crop).
static func _cover_transform(view: Vector2, source: Vector2) -> Transform2D:
	if view.x <= 0.0 or view.y <= 0.0 or source.x <= 0.0 or source.y <= 0.0:
		return Transform2D.IDENTITY
	var scale: float = maxf(view.x / source.x, view.y / source.y)
	var visible: Vector2 = view / (source * scale)   # fraction of the source that is on screen
	return Transform2D(Vector2(visible.x, 0.0), Vector2(0.0, visible.y), (Vector2.ONE - visible) * 0.5)


func _set_mask(image: Image) -> void:
	mask_image = image
	if mask_texture == null or mask_texture.get_size() != Vector2(image.get_size()) or mask_texture.get_format() != image.get_format():
		mask_texture = ImageTexture.create_from_image(image)
	else:
		mask_texture.update(image)
	_mask_time = Time.get_ticks_msec()
