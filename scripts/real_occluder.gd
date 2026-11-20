class_name RealOccluder
extends Node3D
## Real-world occlusion: whatever is really in front of a planet hides it – furniture, walls, other
## people, the user's own hand – and whatever is behind it doesn't.
##
## Two sources of "how far away is the real world at this pixel":
##  * Depth – ARCore's Depth API: a per-pixel depth map of the whole scene (depth from motion, plus a
##    ToF sensor where the phone has one). It needs the depth-enabled PocketAR build
##    (native/pocketar-depth.patch), which adds depth_texture / depth_image /
##    depth_display_transform to ARFramePacket, and a phone that supports ARCore Depth.
##  * People segmentation – PeopleSegmenter: an ML mask of the pixels that belong to a person. It is
##    sharper and reacts faster than the depth map, so it gives hands and bodies crisp, up-to-date
##    edges. Where the depth map has a reading, person pixels use it; without one (no depth support,
##    or the hand is too close for depth), a person is assumed to be close to the phone.
##
## real_occluder.gdshader draws one full-screen quad in the opaque pass that writes that distance into
## the depth buffer along with the camera image, so the GPU's depth test does the rest.
## Name labels ignore the depth buffer; they ask [method blocks].
##
## Add under ARView.scene_root (IN_SCENE composition) and assign [member ar_view] before adding to
## the tree. Hide this node to turn it off.

## Real surfaces count as this much (+ per metre) farther away, so objects resting on a table are not
## eaten by depth noise. Keep in sync with the shader defaults.
const DEPTH_BIAS_M: float = 0.03
const DEPTH_BIAS_PER_M: float = 0.02
const DEPTH_MAX_M: float = 20.0
## A person with no depth reading is assumed to be this close (a hand held in front of the phone).
const PERSON_NEAR_M: float = 0.3

## View supplying camera packets. Assign before ready.
var ar_view: ARView
var segmenter: PeopleSegmenter

var _material: ShaderMaterial
var _quad: MeshInstance3D
var _has_image: bool = false
var _depth_image: Image             # CPU copy of the depth map, for label queries
var _depth_transform := Transform2D.IDENTITY
var _depth_build: bool = false      # the PocketAR build exposes depth at all
var _test_depth: bool = false       # desktop demo supplied a depth map


func _ready() -> void:
	if ar_view == null:
		push_error("RealOccluder requires an ARView")
		return
	segmenter = PeopleSegmenter.new()
	segmenter.name = "PeopleSegmenter"
	segmenter.ar_view = ar_view
	add_child(segmenter)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/real_occluder.gdshader")
	_material.set_shader_parameter("depth_bias", DEPTH_BIAS_M)
	_material.set_shader_parameter("depth_bias_per_m", DEPTH_BIAS_PER_M)
	_material.set_shader_parameter("depth_max", DEPTH_MAX_M)
	_material.set_shader_parameter("person_near", PERSON_NEAR_M)
	_material.set_shader_parameter("depth_transform", _basis(Transform2D.IDENTITY))
	_material.set_shader_parameter("mask_transform", _basis(Transform2D.IDENTITY))
	_quad = MeshInstance3D.new()
	_quad.name = "RealOcclusionQuad"
	_quad.mesh = QuadMesh.new()
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.ignore_occlusion_culling = true
	# The shader stretches the quad over the whole screen; 1 m in front of the camera just keeps its
	# bounding box inside the view frustum so it is never culled.
	_quad.position = Vector3(0.0, 0.0, -1.0)
	_quad.visible = false
	ar_view.camera.add_child(_quad)
	ar_view.packet_applied.connect(_on_packet)
	visibility_changed.connect(_on_visibility_changed)
	_on_packet(ar_view.applied_packet)
	_on_visibility_changed()


func _exit_tree() -> void:
	if is_instance_valid(_quad):
		_quad.queue_free()


## True when a depth map is in use right now.
func has_depth() -> bool:
	return _depth_image != null


## One line for Settings: which sources are working on this phone.
func describe_sources() -> String:
	var depth: String
	if _test_depth or _depth_image != null:
		depth = "on"
	elif _depth_build:
		depth = "starting (move the phone a little) or not supported by this phone"
	else:
		depth = "not in this build"
	return "Depth map: %s · People: %s" % [depth, segmenter.status() if segmenter != null else "off"]


## True if something real is in front of the world point [param world] (for name labels, which skip
## the depth test).
func blocks(world: Vector3) -> bool:
	if not is_visible_in_tree() or not _has_image:
		return false
	var local: Vector3 = ar_view.camera.global_transform.affine_inverse() * world
	var distance: float = -local.z
	if distance <= 0.0:
		return false
	var screen: Vector2 = ar_view.world_to_screen(world)
	if screen == Vector2.INF or ar_view.size.x <= 0.0 or ar_view.size.y <= 0.0:
		return false
	var uv: Vector2 = screen / ar_view.size
	if uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		return false
	var person: bool = segmenter.person_at(uv) > 0.5
	var real: float = INF
	if _depth_image != null:
		var p: Vector2 = _depth_transform * uv
		var w: int = _depth_image.get_width()
		var h: int = _depth_image.get_height()
		var cx: int = clampi(int(p.x * w), 0, w - 1)
		var cy: int = clampi(int(p.y * h), 0, h - 1)
		if person:
			for y in range(maxi(0, cy - 2), mini(h, cy + 3)):
				for x in range(maxi(0, cx - 2), mini(w, cx + 3)):
					var d: float = _depth_image.get_pixel(x, y).r
					if d > 0.0 and d < DEPTH_MAX_M:
						real = minf(real, d)
		else:
			var d: float = _depth_image.get_pixel(cx, cy).r
			if d > 0.0 and d < DEPTH_MAX_M:
				real = d + DEPTH_BIAS_M + DEPTH_BIAS_PER_M * d
	if person and real == INF:
		real = PERSON_NEAR_M
	return real < distance


## Desktop demos: use [param depth] (FORMAT_RF, metres, covering the view) as the depth map.
func set_test_depth(depth: Image) -> void:
	_test_depth = true
	_set_depth(ImageTexture.create_from_image(depth), depth, Transform2D.IDENTITY)


func _process(_delta: float) -> void:
	# The mask arrives on its own schedule (a frame or two after the camera image it belongs to).
	var masked: bool = segmenter.has_mask()
	_material.set_shader_parameter("use_mask", masked)
	if masked:
		_material.set_shader_parameter("mask_texture", segmenter.mask_texture)
		_material.set_shader_parameter("mask_transform", _basis(segmenter.mask_transform))
		var webcam: bool = segmenter.source_texture != null
		_material.set_shader_parameter("use_source", webcam)
		if webcam:
			_material.set_shader_parameter("source_texture", segmenter.source_texture)
	_update_quad()


func _on_packet(packet: ARFramePacket) -> void:
	if _material == null:
		return
	if packet == null or packet.session_generation != ar_view.session_generation:
		_has_image = false
		if not _test_depth:
			_set_depth(null, null, Transform2D.IDENTITY)
	else:
		_has_image = PlaneOccluder.apply_camera_image(_material, packet)
		if not _test_depth:
			# Present only in the depth-enabled PocketAR build; get() yields null otherwise.
			var texture: Variant = packet.get("depth_texture")
			_depth_build = _depth_build or "depth_texture" in packet
			if texture is Texture2D:
				_set_depth(texture, packet.get("depth_image"), packet.get("depth_display_transform"))
			else:
				_set_depth(null, null, Transform2D.IDENTITY)
	_update_quad()


func _set_depth(texture: Texture2D, image: Image, uv_transform: Transform2D) -> void:
	_depth_image = image if texture != null else null
	_depth_transform = uv_transform
	_material.set_shader_parameter("use_depth", texture != null)
	_material.set_shader_parameter("depth_texture", texture)
	_material.set_shader_parameter("depth_transform", _basis(uv_transform))


func _on_visibility_changed() -> void:
	# Segmentation costs battery: only run it while real occlusion is on.
	if segmenter != null:
		segmenter.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
	_update_quad()


func _update_quad() -> void:
	if _quad == null:
		return
	# Without a camera image the pass would paint black; without any source it has nothing to do.
	var any: bool = _depth_image != null or segmenter.has_mask()
	_quad.visible = _has_image and any and is_visible_in_tree()


static func _basis(t: Transform2D) -> Basis:
	return Basis(Vector3(t.x.x, t.x.y, 0.0), Vector3(t.y.x, t.y.y, 0.0), Vector3(t.origin.x, t.origin.y, 1.0))
