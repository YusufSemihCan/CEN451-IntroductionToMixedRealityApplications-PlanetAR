class_name SolarSystem
extends ARContent
## View "All": procedurally builds and animates the Sun, eight planets, the Moon, orbit lines and labels.
##
## Scene graph built for every planet (all transforms are local, so the whole system can be
## moved, rotated and scaled by changing just this node):
##
##   SolarSystem (this node – user scale / yaw)
##   └─ OrbitPivot_<name>          rotates about +Y  → the planet's orbit (revolution)
##      ├─ (orbit line lives on the SolarSystem itself)
##      └─ Holder                  offset +X by the orbit radius
##         ├─ Label3D              billboard name tag
##         ├─ Selection ring
##         └─ Tilt                 rotated about Z by the axial tilt (axis stays fixed in space)
##            ├─ Body (sphere)     rotates about its local +Y → the planet's day (rotation)
##            └─ Rings (Saturn)
##
## Hierarchical transforms are the key idea: the planet's world matrix is
##   M_world = M_anchor · M_system · R_y(orbit angle) · T(orbit radius) · R_z(tilt) · R_y(spin)

## Seconds for one Earth year at speed 1×. Other periods keep their real ratio to it.
const EARTH_YEAR_SECONDS: float = 24.0
const ORBIT_SEGMENTS: int = 160

var _pivots: Array[Node3D] = []      # index-aligned with PlanetData.BODIES (Sun = null)
var _bodies: Array[MeshInstance3D] = []
var _holders: Array[Node3D] = []
var _labels: Array[Label3D] = []
var _orbit_lines: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _moon_pivot: Node3D
var _sun_light: OmniLight3D


func _ready() -> void:
	_build()


func _build() -> void:
	var bodies := PlanetData.BODIES
	for i in bodies.size():
		var data: Dictionary = bodies[i]
		var radius: float = data.radius_m
		var holder := Node3D.new()
		holder.name = "%s_Holder" % data.name
		var pivot: Node3D = null
		if data.orbit_m > 0.0:
			pivot = Node3D.new()
			pivot.name = "OrbitPivot_%s" % data.name
			add_child(pivot)
			# Spread start positions so planets do not line up.
			pivot.rotation.y = fmod(float(i) * 2.399963, TAU)  # golden angle
			pivot.add_child(holder)
			holder.position = Vector3(data.orbit_m, 0.0, 0.0)
			_orbit_lines.append(_make_orbit_line(data.orbit_m, data.color))
		else:
			add_child(holder)
		_pivots.append(pivot)
		_holders.append(holder)

		var tilt := Node3D.new()
		tilt.name = "Tilt"
		tilt.rotation.z = deg_to_rad(data.tilt_deg)
		holder.add_child(tilt)

		var body := MeshInstance3D.new()
		body.name = data.name
		body.mesh = make_sphere(radius, 48 if radius > 0.03 else 32)
		body.material_override = make_body_material(data)
		mark_shadow_caster(body)
		tilt.add_child(body)
		_bodies.append(body)

		if data.has("rings"):
			_rings.append(make_rings(tilt, radius, data.rings))
		if data.get("moon", false):
			_make_moon(holder)
		if data.get("emissive", false):
			_make_sun_light(holder)
			holder.add_child(make_sun_glow(radius))

		var label := Label3D.new()
		label.text = data.name
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = false
		label.pixel_size = 0.0005
		label.font_size = 48
		label.outline_size = 12
		label.modulate = Color.WHITE
		label.outline_modulate = Color(0, 0, 0, 0.8)
		label.render_priority = 10
		label.position = Vector3(0.0, radius + 0.014, 0.0)
		holder.add_child(label)
		_labels.append(label)


func _process(delta: float) -> void:
	if paused:
		return
	var dt: float = delta * time_scale
	var bodies := PlanetData.BODIES
	for i in bodies.size():
		var data: Dictionary = bodies[i]
		# Revolution: ω = 2π / T. Real period ratios, compressed to EARTH_YEAR_SECONDS.
		if _pivots[i] != null:
			var period_s: float = data.period_years * EARTH_YEAR_SECONDS
			_pivots[i].rotate_y(TAU / period_s * dt)
			# Counter-rotate the holder so the tilted axis keeps pointing the same way in space
			# (that is what makes seasons happen).
			_holders[i].rotate_y(-TAU / period_s * dt)
		# Rotation about the planet's own (tilted) axis. Display speed, not real speed.
		_bodies[i].rotate_object_local(Vector3.UP, TAU / float(data.spin_s) * dt)
	if _moon_pivot != null:
		_moon_pivot.rotate_y(TAU / (PlanetData.MOON.period_days / 365.25 * EARTH_YEAR_SECONDS) * dt)


# ---------------------------------------------------------------- picking

## Every body is a target. Pick radii are inflated so small planets are still easy to tap.
func pick_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var world_scale: float = global_transform.basis.get_scale().x
	for i in _bodies.size():
		var r: float = maxf(PlanetData.BODIES[i].radius_m * 1.6, 0.03) * world_scale
		targets.append({"index": i, "centre": _bodies[i].global_position, "radius": r})
	return targets


func get_footprint() -> float:
	var r: float = 0.0
	for data: Dictionary in PlanetData.BODIES:
		r = maxf(r, float(data.orbit_m) + float(data.radius_m))
	return r + 0.03


func select(index: int) -> void:
	if selected >= 0:
		_set_highlight(selected, false)
	if index >= 0:
		_set_highlight(index, true)
	super.select(index)   # stores the index and emits body_selected


func set_orbits_visible(on: bool) -> void:
	for line in _orbit_lines:
		line.visible = on


func set_labels_visible(on: bool) -> void:
	for label in _labels:
		label.visible = on


func get_labels() -> Array[Label3D]:
	return _labels


func _set_highlight(index: int, on: bool) -> void:
	var holder: Node3D = _holders[index]
	var ring: Node = holder.get_node_or_null("Selection")
	if on and ring == null:
		var r: float = PlanetData.BODIES[index].radius_m
		if PlanetData.BODIES[index].has("rings"):
			r *= 2.4
		var torus := TorusMesh.new()
		torus.inner_radius = r * 1.35
		torus.outer_radius = r * 1.35 + maxf(0.0015, r * 0.08)
		torus.rings = 48
		torus.ring_segments = 8
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.3, 0.95, 1.0)
		var mesh := MeshInstance3D.new()
		mesh.name = "Selection"
		mesh.mesh = torus
		mesh.material_override = mat
		mesh.layers = render_layer
		holder.add_child(mesh)
		var tween := mesh.create_tween().set_loops()
		tween.tween_property(mesh, "scale", Vector3.ONE * 1.12, 0.6).set_trans(Tween.TRANS_SINE)
		tween.tween_property(mesh, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	elif not on and ring != null:
		ring.queue_free()
	_labels[index].modulate = Color(0.3, 0.95, 1.0) if on else Color.WHITE


# ---------------------------------------------------------------- builders
# The static builders are shared with PlanetView (they use no instance state).

static func make_sphere(radius: float, segments: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = int(segments / 2.0)
	return mesh


static func make_body_material(data: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex: Texture2D = load(data.texture) as Texture2D
	if tex != null:
		mat.albedo_texture = tex
	else:
		mat.albedo_color = data.color
	if data.get("emissive", false):
		# The Sun emits light: render it unshaded so it is always fully bright.
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.25, 1.1, 0.95)
	else:
		mat.roughness = 0.9
		mat.metallic_specular = 0.2
	return mat


func _make_sun_light(holder: Node3D) -> void:
	# Light source: every planet's day/night terminator comes from this light.
	_sun_light = OmniLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.light_color = Color(1.0, 0.96, 0.88)
	_sun_light.light_energy = 2.6
	_sun_light.omni_range = 20.0
	_sun_light.omni_attenuation = 0.0   # no fall-off: outer planets stay visible
	_sun_light.shadow_enabled = false
	holder.add_child(_sun_light)


## Soft additive glow billboard around the Sun.
static func make_sun_glow(radius: float) -> MeshInstance3D:
	var glow := MeshInstance3D.new()
	glow.name = "SunGlow"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 5.0
	glow.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sun_glow.gdshader")
	glow.material_override = mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glow


func _make_moon(holder: Node3D) -> void:
	_moon_pivot = Node3D.new()
	_moon_pivot.name = "MoonPivot"
	holder.add_child(_moon_pivot)
	var moon := MeshInstance3D.new()
	moon.name = "Moon"
	moon.mesh = make_sphere(PlanetData.MOON.radius_m, 24)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(PlanetData.MOON.texture) as Texture2D
	mat.roughness = 1.0
	moon.material_override = mat
	moon.position = Vector3(PlanetData.MOON.orbit_m, 0.0, 0.0)
	mark_shadow_caster(moon)
	_moon_pivot.add_child(moon)


static func make_rings(parent: Node3D, planet_radius: float, texture_path: String) -> MeshInstance3D:
	# Flat annulus in the planet's equatorial (XZ) plane. UV.x runs from inner to outer edge,
	# matching the radial strip layout of the ring texture.
	var inner: float = planet_radius * 1.25
	var outer: float = planet_radius * 2.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = 96
	for s in segments:
		var a0: float = TAU * s / segments
		var a1: float = TAU * (s + 1) / segments
		var p0i := Vector3(cos(a0) * inner, 0, sin(a0) * inner)
		var p0o := Vector3(cos(a0) * outer, 0, sin(a0) * outer)
		var p1i := Vector3(cos(a1) * inner, 0, sin(a1) * inner)
		var p1o := Vector3(cos(a1) * outer, 0, sin(a1) * outer)
		for v: Array in [[p0i, 0.0], [p0o, 1.0], [p1o, 1.0], [p0i, 0.0], [p1o, 1.0], [p1i, 0.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v[1], 0.5))
			st.add_vertex(v[0])
	var mesh := MeshInstance3D.new()
	mesh.name = "Rings"
	mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(texture_path) as Texture2D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.9, 0.8, 0.95)
	mesh.material_override = mat
	ARContent.mark_shadow_caster(mesh)
	parent.add_child(mesh)
	return mesh


func _make_orbit_line(radius: float, color: Color) -> MeshInstance3D:
	var points := PackedVector3Array()
	for s in ORBIT_SEGMENTS + 1:
		var a: float = TAU * s / ORBIT_SEGMENTS
		points.append(Vector3(cos(a) * radius, 0.0, sin(a) * radius))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55).lightened(0.25)
	var line := MeshInstance3D.new()
	line.name = "Orbit"
	line.mesh = mesh
	line.material_override = mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	return line
