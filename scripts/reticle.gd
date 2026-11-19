class_name Reticle
extends Node3D
## Placement cursor (aimed with the centre of the screen). Its colour tells the user how good the spot is:
##   cyan  = detected surface · amber = estimated surface (extension of a detected plane) · white = mid-air.

var _ring: MeshInstance3D
var _dot: MeshInstance3D
var _material: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = true
	_material.render_priority = 5
	_ring = MeshInstance3D.new()
	_ring.mesh = Placement.make_annulus(0.03, 0.038, 64)
	_ring.material_override = _material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_dot = MeshInstance3D.new()
	_dot.mesh = Placement.make_annulus(0.0, 0.0055, 24)
	_dot.material_override = _material
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)
	visible = false


func _process(delta: float) -> void:
	_time += delta
	var k: float = 1.0 + 0.1 * sin(_time * 4.0)
	_ring.scale = Vector3(k, 1.0, k)


func show_at(kind: int, pose: Transform3D, camera_pos: Vector3) -> void:
	visible = kind != SurfaceLocator.Kind.NONE
	if not visible:
		return
	match kind:
		SurfaceLocator.Kind.SURFACE:
			_material.albedo_color = Placement.COLOR_SURFACE
		SurfaceLocator.Kind.EXTENDED:
			_material.albedo_color = Placement.COLOR_EXTENDED
		_:
			_material.albedo_color = Placement.COLOR_AIR
	# Keep roughly the same size on screen.
	var size: float = clampf(camera_pos.distance_to(pose.origin) / 0.8, 0.6, 3.0)
	global_transform = Transform3D(pose.basis.scaled(Vector3.ONE * size), pose.origin + Vector3.UP * 0.003)
