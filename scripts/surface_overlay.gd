class_name SurfaceOverlay
extends Node3D
## Draws detected surfaces as a subtle dot grid that brightens around the placement cursor.
## (Replaces PocketAR's sample ARPlaneVisualizer, which fills planes with flat cyan.)

var locator: SurfaceLocator
## World point the grid brightens around (usually the reticle).
var focus: Vector3 = Vector3(0.0, -1000.0, 0.0):
	set(value):
		focus = value
		if _material != null:
			_material.set_shader_parameter("focus", value)

var _meshes: Dictionary = {}       # plane_id -> MeshInstance3D
var _material: ShaderMaterial
var _dirty: bool = true


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/surface_grid.gdshader")
	_material.set_shader_parameter("focus", focus)
	locator.planes_updated.connect(func() -> void:
		_dirty = true
		if is_visible_in_tree():
			_rebuild())
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree() and _dirty:
			_rebuild())
	_rebuild()


func _rebuild() -> void:
	_dirty = false
	var seen: Dictionary = {}
	for plane: Dictionary in locator.planes:
		var id: int = plane.plane_id
		var polygon: PackedVector2Array = plane.polygon
		seen[id] = true
		var mesh_instance: MeshInstance3D = _meshes.get(id)
		if mesh_instance == null:
			mesh_instance = MeshInstance3D.new()
			mesh_instance.material_override = _material
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh_instance)
			_meshes[id] = mesh_instance
		if mesh_instance.get_meta("polygon", PackedVector2Array()) != polygon:
			mesh_instance.mesh = _plane_mesh(polygon)
			mesh_instance.set_meta("polygon", polygon)
		mesh_instance.global_transform = plane.transform
	for id: int in _meshes.keys():
		if not seen.has(id):
			(_meshes[id] as Node).queue_free()
			_meshes.erase(id)


static func _plane_mesh(polygon: PackedVector2Array) -> ArrayMesh:
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for point: Vector2 in polygon:
		vertices.append(Vector3(point.x, 0.0, point.y))
		normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
