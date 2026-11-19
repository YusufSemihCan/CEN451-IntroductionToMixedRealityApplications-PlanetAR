class_name PlanetThumb
extends Control
## Small animated picture of a body for the HUD: the real texture wrapped onto a lit sphere by
## shaders/planet_thumb.gdshader. Index -1 draws a tiny Solar System instead.
## With [param with_halo] the body is drawn a little smaller inside a soft glow of its own colour.

const SHADER: Shader = preload("res://shaders/planet_thumb.gdshader")
const HALO_STEPS: int = 12

var index: int
var halo: bool
var _time: float = 0.0


func _init(body_index: int = -1, px: float = 56.0, with_halo: bool = false) -> void:
	index = body_index
	halo = with_halo
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if index < 0:
		return   # drawn in _draw()
	var data: Dictionary = PlanetData.BODIES[index]
	var rings: bool = data.has("rings")
	var emissive: bool = data.get("emissive", false)
	if rings:
		add_child(_Ring.new(false))
	var sphere := ColorRect.new()
	sphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tex", load(data.texture))
	mat.set_shader_parameter("emissive", emissive)
	mat.set_shader_parameter("tilt", deg_to_rad(float(data.tilt_deg)))
	sphere.material = mat
	var k: float = 0.6 if rings else (0.78 if emissive else 0.9)
	if halo and not rings:
		k *= 0.8
	sphere.anchor_left = (1.0 - k) * 0.5
	sphere.anchor_top = (1.0 - k) * 0.5
	sphere.anchor_right = 1.0 - (1.0 - k) * 0.5
	sphere.anchor_bottom = 1.0 - (1.0 - k) * 0.5
	add_child(sphere)
	if rings:
		add_child(_Ring.new(true))
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	if halo:
		var tint: Color = PlanetData.BODIES[index].color if index >= 0 else Color(0.62, 0.5, 1.0)
		for i in HALO_STEPS:
			var t: float = float(i) / HALO_STEPS
			draw_circle(c, r * lerpf(1.0, 0.45, t), Color(tint, 0.018 + 0.012 * t), true, -1.0, true)
	if index >= 0:
		if PlanetData.BODIES[index].get("emissive", false):   # Sun glow behind the sphere
			for i in 4:
				draw_circle(c, r * (0.98 - i * 0.06), Color(1.0, 0.62, 0.2, 0.07 + i * 0.03))
		return
	# Tiny Solar System: tilted orbits, the Sun and three planets.
	var squash: float = 0.42
	var rot: float = deg_to_rad(-12.0)
	for k: float in [0.42, 0.68, 0.95]:
		var pts := PackedVector2Array()
		for i in 49:
			var a: float = TAU * i / 48.0
			pts.append(c + Vector2(cos(a) * r * k, sin(a) * r * k * squash).rotated(rot))
		draw_polyline(pts, Color(0.7, 0.82, 1.0, 0.35), maxf(1.0, r * 0.035), true)
	for i in 4:
		draw_circle(c, r * (0.36 - i * 0.05), Color(1.0, 0.6, 0.2, 0.1 + i * 0.05))
	draw_circle(c, r * 0.19, Color(1.0, 0.78, 0.35))
	var planets: Array = [[0.42, 1.6, Color(0.35, 0.6, 1.0), 0.07], [0.68, 0.9, Color(0.95, 0.5, 0.3), 0.06], [0.95, 0.5, Color(0.9, 0.78, 0.6), 0.1]]
	for planet: Array in planets:
		var a: float = _time * float(planet[1]) + float(planet[3]) * 40.0
		var pos: Vector2 = c + Vector2(cos(a) * r * planet[0], sin(a) * r * planet[0] * squash).rotated(rot)
		draw_circle(pos, r * float(planet[3]), planet[2])


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		set_process(index < 0 and is_visible_in_tree())


## Saturn's rings: back half drawn behind the sphere, front half in front of it.
class _Ring extends Control:
	var front: bool

	func _init(is_front: bool) -> void:
		front = is_front
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var rx: float = minf(size.x, size.y) * 0.49
		var rot: float = deg_to_rad(-16.0)
		for band: Array in [[1.0, Color(0.88, 0.8, 0.62, 0.85)], [0.8, Color(0.74, 0.66, 0.52, 0.7)]]:
			var pts := PackedVector2Array()
			for i in 33:
				var a: float = (0.0 if front else PI) + PI * i / 32.0
				pts.append(c + Vector2(cos(a) * rx * band[0], sin(a) * rx * 0.3 * band[0]).rotated(rot))
			draw_polyline(pts, band[1], maxf(1.5, rx * 0.09), true)
