class_name PlanetView
extends ARContent
## Single-body view: one planet (or the Sun) on its own, large enough to study up close.
##
##   PlanetView (this node – user scale / yaw, placed on the anchor by main.gd)
##   ├─ SunLight (DirectionalLight3D)   fixed direction → a clear day/night terminator
##   ├─ Label3D
##   ├─ Tilt                            axial tilt about Z
##   │  ├─ Body (sphere)                spins about its own +Y → day/night cycle
##   │  ├─ Clouds, Atmosphere (Earth)
##   │  ├─ Rings (Saturn)
##   │  └─ Axis (thin cylinder)         shows the tilt; toggled with "Orbits"
##   └─ MoonPivot → Moon (Earth)        Moon orbits; being a child of the pivot it always shows
##                                      Earth the same face (tidal locking)

## Display radius of the body in content units (metres at 1× zoom; the app starts at 0.5×).
const SIZE: float = 0.25
## Seconds for one Earth day at speed 1×. Other bodies keep their display-spin ratio to Earth.
const DAY_SECONDS: float = 10.0

var body_index: int

var _data: Dictionary
var _tilt: Node3D
var _body: MeshInstance3D
var _clouds: MeshInstance3D
var _axis: MeshInstance3D
var _label: Label3D
var _moon_pivot: Node3D
var _moon_orbit: MeshInstance3D
var _sun: DirectionalLight3D
var _sun_dir_materials: Array[ShaderMaterial] = []   # shaders that need the Sun direction


func _init(index: int = 3) -> void:
	body_index = index
	_data = PlanetData.BODIES[index]


func _ready() -> void:
	var r: float = SIZE
	var emissive: bool = _data.get("emissive", false)

	if not emissive:
		# Sunlight arrives from the left (−X) and slightly above.
		_sun = DirectionalLight3D.new()
		_sun.name = "SunLight"
		_sun.light_energy = 2.2
		_sun.light_color = Color(1.0, 0.97, 0.9)
		_sun.rotation = Vector3(deg_to_rad(-15.0), deg_to_rad(-110.0), 0.0)
		add_child(_sun)

	_tilt = Node3D.new()
	_tilt.name = "Tilt"
	_tilt.rotation.z = deg_to_rad(_data.tilt_deg)
	add_child(_tilt)

	_body = MeshInstance3D.new()
	_body.name = _data.name
	_body.mesh = SolarSystem.make_sphere(r, 96)
	mark_shadow_caster(_body)
	if _data.has("night_texture"):
		_body.material_override = _earth_material()
	else:
		_body.material_override = SolarSystem.make_body_material(_data)
	_tilt.add_child(_body)

	if _data.has("clouds_texture"):
		_add_clouds_and_atmosphere(r)
	if _data.has("rings"):
		SolarSystem.make_rings(_tilt, r, _data.rings)
	if emissive:
		add_child(SolarSystem.make_sun_glow(r))
	if _data.get("moon", false):
		_add_moon(r)
	_add_axis(r)

	_label = Label3D.new()
	_label.text = _data.name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.0012
	_label.font_size = 64
	_label.outline_size = 14
	_label.outline_modulate = Color(0, 0, 0, 0.8)
	_label.render_priority = 10
	_label.position = Vector3(0.0, r * (1.45 if _data.has("rings") else 1.3), 0.0)
	add_child(_label)


func _process(delta: float) -> void:
	# Shaders compare surface normals with the direction TOWARDS the Sun (light travels along −Z).
	if _sun != null:
		var to_sun: Vector3 = _sun.global_basis.z.normalized()
		for mat in _sun_dir_materials:
			mat.set_shader_parameter("sun_dir", to_sun)
	if paused:
		return
	var dt: float = delta * time_scale
	var day_s: float = DAY_SECONDS * float(_data.spin_s) / 4.0   # Earth's spin_s is 4.0
	_body.rotate_object_local(Vector3.UP, TAU / day_s * dt)
	if _clouds != null:
		_clouds.rotate_object_local(Vector3.UP, TAU / (day_s * 0.85) * dt)   # winds: a bit faster
	if _moon_pivot != null:
		_moon_pivot.rotate_y(TAU / (PlanetData.MOON.period_days * DAY_SECONDS) * dt)


func pick_targets() -> Array[Dictionary]:
	var world_scale: float = global_transform.basis.get_scale().x
	var reach: float = SIZE * (2.0 if _data.has("rings") else 1.15)   # Saturn: the rings count too
	var targets: Array[Dictionary] = [
		{"index": body_index, "centre": _body.global_position, "radius": reach * world_scale}]
	return targets


func get_footprint() -> float:
	if _data.get("moon", false):
		return SIZE * (3.2 + 0.273) + 0.02
	if _data.has("rings"):
		return SIZE * 2.3 + 0.02
	return SIZE * 1.15


func set_orbits_visible(on: bool) -> void:
	_axis.visible = on
	if _moon_orbit != null:
		_moon_orbit.visible = on


func set_labels_visible(on: bool) -> void:
	_label.visible = on


func get_labels() -> Array[Label3D]:
	return [_label]


func get_lift() -> float:
	return SIZE * 1.1 + 0.04


# ---------------------------------------------------------------- builders

func _earth_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/earth.gdshader")
	mat.set_shader_parameter("day_tex", load(_data.texture))
	mat.set_shader_parameter("night_tex", load(_data.night_texture))
	_sun_dir_materials.append(mat)
	return mat


func _add_clouds_and_atmosphere(r: float) -> void:
	_clouds = MeshInstance3D.new()
	_clouds.name = "Clouds"
	_clouds.mesh = SolarSystem.make_sphere(r * 1.012, 96)
	var cloud_mat := ShaderMaterial.new()
	cloud_mat.shader = preload("res://shaders/clouds.gdshader")
	cloud_mat.set_shader_parameter("clouds_tex", load(_data.clouds_texture))
	_clouds.material_override = cloud_mat
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tilt.add_child(_clouds)

	var atmosphere := MeshInstance3D.new()
	atmosphere.name = "Atmosphere"
	atmosphere.mesh = SolarSystem.make_sphere(r * 1.04, 64)
	var atmo_mat := ShaderMaterial.new()
	atmo_mat.shader = preload("res://shaders/atmosphere.gdshader")
	atmosphere.material_override = atmo_mat
	atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tilt.add_child(atmosphere)
	_sun_dir_materials.append(atmo_mat)


func _add_axis(r: float) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.012
	cyl.bottom_radius = r * 0.012
	cyl.height = r * 2.8
	cyl.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.75)
	_axis = MeshInstance3D.new()
	_axis.name = "Axis"
	_axis.mesh = cyl
	_axis.material_override = mat
	_axis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tilt.add_child(_axis)


func _add_moon(r: float) -> void:
	# Real size ratio (Moon = 0.273 × Earth); distance compressed (real ≈ 60 Earth radii).
	var orbit_r: float = r * 3.2
	_moon_pivot = Node3D.new()
	_moon_pivot.name = "MoonPivot"
	add_child(_moon_pivot)
	var moon := MeshInstance3D.new()
	moon.name = "Moon"
	moon.mesh = SolarSystem.make_sphere(r * 0.273, 48)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(PlanetData.MOON.texture) as Texture2D
	mat.roughness = 1.0
	moon.material_override = mat
	moon.position = Vector3(orbit_r, 0.0, 0.0)
	mark_shadow_caster(moon)
	_moon_pivot.add_child(moon)

	var points := PackedVector3Array()
	for s in 129:
		var a: float = TAU * s / 128.0
		points.append(Vector3(cos(a) * orbit_r, 0.0, sin(a) * orbit_r))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, arrays)
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_mat.albedo_color = Color(0.8, 0.85, 1.0, 0.5)
	_moon_orbit = MeshInstance3D.new()
	_moon_orbit.name = "MoonOrbit"
	_moon_orbit.mesh = mesh
	_moon_orbit.material_override = line_mat
	add_child(_moon_orbit)
