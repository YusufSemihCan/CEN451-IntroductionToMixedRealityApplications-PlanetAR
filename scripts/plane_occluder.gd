class_name PlaneOccluder
extends Node3D
## Plane-based occlusion: every detected real surface hides the virtual content behind it.
##
## For each tracking plane we build a mesh from its polygon and draw it with occluder.gdshader:
## an opaque, depth-writing material that shows the camera image. Planets behind a wall, or under
## a table top when seen from below, are therefore covered by the real surface, as they would be
## in reality.
##
## Requires ARView.Composition.IN_SCENE (the camera is drawn inside the 3D scene).
## Add under ARView.scene_root and assign [member ar_view] before adding to the tree.
## Limitations: only surfaces ARCore/ARKit detected as planes occlude, with their (approximate)
## polygon outlines. People, hands and arbitrary objects do not – that would need a depth map,
## which PocketAR does not expose.

## Pushed this far behind each detected surface (metres) so content resting on a plane
## and the cyan plane visualizer never z-fight with the occluder.
const SURFACE_OFFSET: float = 0.01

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
	var refresh := func(_value: int) -> void: _on_packet(ar_view.applied_packet)
	ar_view.session_generation_changed.connect(refresh)
	ar_view.session_state_changed.connect(refresh)
	visibility_changed.connect(func() -> void: _on_packet(ar_view.applied_packet))
	_on_packet(ar_view.applied_packet)


func _on_packet(packet: ARFramePacket) -> void:
	if _material == null or not is_visible_in_tree():
		return
	if ar_view.session_state != PocketAR.TRACKING or packet == null or not packet.tracking_valid \
			or packet.session_generation != ar_view.session_generation:
		_clear()
		return
	_update_camera_textures(packet)
	_update_planes(packet)


## Feed the occluder the same camera image the background is showing this frame.
func _update_camera_textures(packet: ARFramePacket) -> void:
	_material.set_shader_parameter("y_texture", packet.y_texture)
	_material.set_shader_parameter("cbcr_texture", packet.cbcr_texture)
	_material.set_shader_parameter("rgb_texture", packet.rgb_texture)
	_material.set_shader_parameter("rgb_input", packet.rgb_texture != null)
	_material.set_shader_parameter("imported_chroma", packet.imported_chroma)
	var uv: Transform2D = packet.display_transform
	_material.set_shader_parameter("display_transform",
		Basis(Vector3(uv.x.x, uv.x.y, 0), Vector3(uv.y.x, uv.y.y, 0), Vector3(uv.origin.x, uv.origin.y, 1)))
	# Without a camera image the occluders would paint black patches – better to not occlude at all.
	_has_image = packet.rgb_texture != null or (packet.y_texture != null and packet.cbcr_texture != null)


func _update_planes(packet: ARFramePacket) -> void:
	var live: Dictionary[int, bool] = {}
	for plane: Dictionary in packet.planes:
		if plane.tracking_state != ARPlaneTracker.TRACKING or plane.subsumed_by != 0:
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
		if mi.get_meta("polygon", PackedVector2Array()) != polygon:
			mi.mesh = _plane_mesh(polygon)
			mi.set_meta("polygon", polygon)
		# Plane +Y is its normal; sink the occluder slightly into the real surface.
		var pose: Transform3D = plane.transform
		mi.global_transform = pose.translated_local(Vector3(0.0, -SURFACE_OFFSET, 0.0))
		mi.visible = _has_image
	for id: int in _meshes.keys():
		if not live.has(id):
			_meshes[id].free()
			_meshes.erase(id)


func _clear() -> void:
	for mi: MeshInstance3D in _meshes.values():
		mi.free()
	_meshes.clear()


func _plane_mesh(polygon: PackedVector2Array) -> ArrayMesh:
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
