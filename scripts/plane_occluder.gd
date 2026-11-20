class_name PlaneOccluder
extends Node3D
## Plane-based occlusion: every detected real surface hides the virtual content behind it.
##
## For each detected plane we build a mesh from its polygon and draw it with occluder.gdshader:
## an opaque, depth-writing material that shows the camera image. Planets behind a wall, or under
## a table top when seen from below, are therefore covered by the real surface, as they would be
## in reality.
##
## Walls: ARCore/ARKit usually detect only a small patch of a wall (plain paint has few visual
## features), so a wall's occluder is grown well beyond the detected patch – a real wall is much
## larger than what was detected. Planes whose tracking is merely paused (e.g. out of view while the
## user walks into another room) keep occluding at their last known pose.
##
## Things that ignore the depth buffer (name labels) and touch picking ask [method blocks] instead.
##
## Requires ARView.Composition.IN_SCENE (the camera is drawn inside the 3D scene).
## Add under ARView.scene_root and assign [member ar_view] before adding to the tree.
## Limitations: only surfaces ARCore/ARKit detected as planes occlude. Furniture, people and
## undetected walls do not – that needs a depth map, which PocketAR does not expose. The user's own
## hand is handled separately, from the camera image (HandOccluder).

## Pushed this far behind each detected surface (metres) so content resting on a plane
## and the plane visualizer never z-fight with the occluder.
const SURFACE_OFFSET: float = 0.01
## A detected wall patch is grown by this much on every side (metres).
const WALL_GROW_M: float = 1.5
## Planes whose normal is within this of horizontal count as walls (|normal.y| below it).
const WALL_MAX_NORMAL_Y: float = 0.35

## View supplying plane snapshots and camera textures. Assign before ready.
var ar_view: ARView

var _material: ShaderMaterial
var _meshes: Dictionary[int, MeshInstance3D] = {}
var _has_image: bool = false


func _ready() -> void:
	if ar_view == null:
		push_error("PlaneOccluder requires an ARView")
		return
	if ar_view.composition != ARView.Composition.IN_SCENE:
		push_warning("PlaneOccluder needs IN_SCENE composition; occlusion disabled.")
		return
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/occluder.gdshader")
	ar_view.packet_applied.connect(_on_packet)
	ar_view.session_generation_changed.connect(func(_value: int) -> void:
		_clear()
		_on_packet(ar_view.applied_packet))
	ar_view.session_state_changed.connect(func(_value: int) -> void: _on_packet(ar_view.applied_packet))
	visibility_changed.connect(func() -> void: _on_packet(ar_view.applied_packet))
	_on_packet(ar_view.applied_packet)


## True if a detected real surface lies between [param from] and [param to] (world, metres),
## i.e. something at [param to] is hidden from a viewer at [param from].
func blocks(from: Vector3, to: Vector3) -> bool:
	if not is_visible_in_tree():
		return false
	for mi: MeshInstance3D in _meshes.values():
		if not mi.visible:
			continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var a: Vector3 = inv * from
		var b: Vector3 = inv * to
		if (a.y > 0.0) == (b.y > 0.0) or is_equal_approx(a.y, b.y):
			continue   # both on the same side of the surface
		var t: float = a.y / (a.y - b.y)
		var p: Vector3 = a.lerp(b, t)
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), mi.get_meta("outline", PackedVector2Array())):
			return true
	return false


func _on_packet(packet: ARFramePacket) -> void:
	if _material == null or not is_visible_in_tree():
		return
	if packet == null or packet.session_generation != ar_view.session_generation:
		_clear()
		return
	if ar_view.session_state != PocketAR.TRACKING or not packet.tracking_valid:
		return   # keep the last occluders; the camera pose is not being updated either
	_update_camera_textures(packet)
	_update_planes(packet)


## Feed the occluder the same camera image the background is showing this frame.
func _update_camera_textures(packet: ARFramePacket) -> void:
	# Without a camera image the occluders would paint black patches – better to not occlude at all.
	_has_image = apply_camera_image(_material, packet)


## Give [param material] (a shader that includes camera_sample.gdshaderinc) the camera image of
## [param packet]. Returns false when the packet carries no image. Shared with HandOccluder.
static func apply_camera_image(material: ShaderMaterial, packet: ARFramePacket) -> bool:
	material.set_shader_parameter("y_texture", packet.y_texture)
	material.set_shader_parameter("cbcr_texture", packet.cbcr_texture)
	material.set_shader_parameter("rgb_texture", packet.rgb_texture)
	material.set_shader_parameter("rgb_input", packet.rgb_texture != null)
	material.set_shader_parameter("imported_chroma", packet.imported_chroma)
	var uv: Transform2D = packet.display_transform
	material.set_shader_parameter("display_transform",
		Basis(Vector3(uv.x.x, uv.x.y, 0), Vector3(uv.y.x, uv.y.y, 0), Vector3(uv.origin.x, uv.origin.y, 1)))
	return packet.rgb_texture != null or (packet.y_texture != null and packet.cbcr_texture != null)


func _update_planes(packet: ARFramePacket) -> void:
	var live: Dictionary[int, bool] = {}
	for plane: Dictionary in packet.planes:
		# PAUSED planes still exist in the room; only STOPPED / subsumed ones are gone.
		if plane.tracking_state == ARPlaneTracker.STOPPED or plane.subsumed_by != 0:
			continue
		var polygon: PackedVector2Array = plane.polygon
		if polygon.size() < 3:
			continue
		var id: int = plane.plane_id
		live[id] = true
		var mi: MeshInstance3D = _meshes.get(id)
		if mi == null:
			mi = MeshInstance3D.new()
			mi.material_override = _material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_meshes[id] = mi
		var pose: Transform3D = plane.transform
		var wall: bool = absf(pose.basis.y.normalized().y) < WALL_MAX_NORMAL_Y
		if mi.get_meta("polygon", PackedVector2Array()) != polygon or mi.get_meta("wall", false) != wall:
			var outline: PackedVector2Array = _grown_rect(polygon, WALL_GROW_M) if wall else polygon
			mi.mesh = _plane_mesh(outline)
			mi.set_meta("polygon", polygon)
			mi.set_meta("outline", outline)
			mi.set_meta("wall", wall)
		# Plane +Y is its normal; sink the occluder slightly into the real surface.
		mi.global_transform = pose.translated_local(Vector3(0.0, -SURFACE_OFFSET, 0.0))
		mi.visible = _has_image and mi.mesh != null
	for id: int in _meshes.keys():
		if not live.has(id):
			_meshes[id].free()
			_meshes.erase(id)


func _clear() -> void:
	for mi: MeshInstance3D in _meshes.values():
		mi.free()
	_meshes.clear()


## Bounding rectangle of [param polygon] grown by [param margin] on every side.
static func _grown_rect(polygon: PackedVector2Array, margin: float) -> PackedVector2Array:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p: Vector2 in polygon:
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2.ONE * margin
	hi += Vector2.ONE * margin
	return PackedVector2Array([lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)])


static func _plane_mesh(polygon: PackedVector2Array) -> ArrayMesh:
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return null
	var vertices := PackedVector3Array()
	for p: Vector2 in polygon:
		vertices.append(Vector3(p.x, 0.0, p.y))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
