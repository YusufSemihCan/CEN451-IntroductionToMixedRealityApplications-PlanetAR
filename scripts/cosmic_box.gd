class_name CosmicBox
extends StyleBox
## Rounded "deep space" background for the HUD: a diagonal gradient, soft nebula glows, a sprinkle
## of stars, a rim-lit border and an outer glow. Everything is drawn with plain canvas primitives,
## so it stays sharp at every UI scale. Properties are exported so Resource.duplicate() keeps them.

@export var radius: float = 16.0
@export var color_a: Color = Color(0.07, 0.06, 0.17, 0.92)        # top-left of the gradient
@export var color_b: Color = Color(0.03, 0.03, 0.09, 0.92)        # bottom-right
## Gradient weights along x and y (fractions of the box); (1, 0) = left → right.
@export var gradient_dir: Vector2 = Vector2(0.35, 0.65)
@export var border_top: Color = Color(0.72, 0.66, 1.0, 0.38)      # rim light from above…
@export var border_bottom: Color = Color(0.4, 0.75, 1.0, 0.1)     # …fading towards the bottom
@export var border_width: float = 1.0
@export var glow_color: Color = Color(0, 0, 0, 0)
@export var glow_size: float = 0.0
@export var glow_offset: Vector2 = Vector2.ZERO
## Nebula glows: [position as a fraction of the box, Color] pairs. Each one fades out towards the edges.
@export var nebulae: Array = []
## Stars per 10 000 px² (at the given [member star_scale]); 0 = none.
@export var star_density: float = 0.0
@export var star_scale: float = 1.0
@export var star_seed: int = 7


func _draw(item: RID, rect: Rect2) -> void:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var detail: int = clampi(int(r / 2.0), 3, 12)
	var w: float = border_width

	# Outer glow: a ring from the box edge out to glow_size, fading to transparent.
	if glow_size > 0.0 and glow_color.a > 0.0:
		var inner: PackedVector2Array = _outline(Rect2(rect.position + glow_offset, rect.size), r, detail)
		var outer: PackedVector2Array = _outline(Rect2(rect.position + glow_offset, rect.size).grow(glow_size), r + glow_size, detail)
		_ring(item, inner, outer, glow_color, Color(glow_color, 0.0))

	# Body: a convex rounded rectangle whose vertex colours follow a linear gradient. A linear colour
	# interpolates exactly across the triangles, so this is a true gradient with no banding.
	var body_rect: Rect2 = rect.grow(-w * 0.5)
	var pts: PackedVector2Array = _outline(body_rect, maxf(0.0, r - w * 0.5), detail)
	# The shape is convex, so a fan from the centre fills it (and copes with the duplicate points of
	# a pill, where ear-clipping triangulation would fail).
	var colors := PackedColorArray()
	for p: Vector2 in pts:
		colors.append(color_a.lerp(color_b, _gradient_t(p, rect)))
	var middle: Vector2 = body_rect.get_center()
	_fan(item, middle, pts, color_a.lerp(color_b, _gradient_t(middle, rect)), colors)

	# Nebulae: a triangle fan from a bright centre to transparent edges.
	for neb: Array in nebulae:
		var centre: Vector2 = body_rect.position + body_rect.size * (neb[0] as Vector2)
		var tint: Color = neb[1]
		var edge_colors := PackedColorArray()
		edge_colors.resize(pts.size())
		edge_colors.fill(Color(tint, 0.0))
		_fan(item, centre, pts, tint, edge_colors)

	# Stars, scattered deterministically (same box size → same sky, so nothing flickers on redraw).
	if star_density > 0.0:
		_draw_stars(item, body_rect.grow(-r * 0.35))

	# Rim-lit border.
	if w > 0.0:
		var line: PackedVector2Array = pts.duplicate()
		line.append(pts[0])
		var line_colors := PackedColorArray()
		for p: Vector2 in line:
			line_colors.append(border_top.lerp(border_bottom, clampf((p.y - rect.position.y) / maxf(1.0, rect.size.y), 0.0, 1.0)))
		RenderingServer.canvas_item_add_polyline(item, line, line_colors, w, true)


func _gradient_t(p: Vector2, rect: Rect2) -> float:
	var rel: Vector2 = (p - rect.position) / rect.size.max(Vector2.ONE)
	return clampf(rel.x * gradient_dir.x + rel.y * gradient_dir.y, 0.0, 1.0)


func _draw_stars(item: RID, area: Rect2) -> void:
	if area.size.x <= 2.0 or area.size.y <= 2.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([star_seed, int(area.size.x), int(area.size.y)])
	var unit: float = 100.0 * star_scale
	var count: int = mini(140, int(area.size.x * area.size.y / (unit * unit) * star_density))
	for i in count:
		var pos := Vector2(area.position.x + rng.randf() * area.size.x, area.position.y + rng.randf() * area.size.y)
		var size: float = lerpf(0.5, 1.25, pow(rng.randf(), 3.0)) * star_scale
		var warm: bool = rng.randf() < 0.25
		var tint := Color(1.0, 0.9, 0.75) if warm else Color(0.82, 0.88, 1.0)
		var alpha: float = lerpf(0.12, 0.5, rng.randf())
		RenderingServer.canvas_item_add_circle(item, pos, size, Color(tint, alpha), true)
		# One star in ~18 gets a four-point twinkle.
		if rng.randf() < 0.055:
			var arm: float = size * 4.5
			var flare := Color(tint, alpha * 0.55)
			var thin: float = maxf(0.6, star_scale * 0.6)
			RenderingServer.canvas_item_add_line(item, pos - Vector2(arm, 0), pos + Vector2(arm, 0), flare, thin, true)
			RenderingServer.canvas_item_add_line(item, pos - Vector2(0, arm), pos + Vector2(0, arm), flare, thin, true)


## Rounded-rect outline, clockwise from the top-left corner.
static func _outline(rect: Rect2, r: float, detail: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	r = clampf(r, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var centres: Array[Vector2] = [
		rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r),
		rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	var starts: Array[float] = [PI, PI * 1.5, 0.0, PI * 0.5]
	for c in 4:
		for i in detail + 1:
			var a: float = starts[c] + PI * 0.5 * i / detail
			pts.append(centres[c] + Vector2(cos(a), sin(a)) * r)
	return pts


## Triangle strip between two outlines with the same vertex count.
static func _ring(item: RID, inner: PackedVector2Array, outer: PackedVector2Array, c_in: Color, c_out: Color) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var n: int = inner.size()
	for i in n:
		points.append(inner[i])
		points.append(outer[i])
		colors.append(c_in)
		colors.append(c_out)
	for i in n:
		var a: int = i * 2
		var b: int = ((i + 1) % n) * 2
		indices.append_array([a, a + 1, b, b, a + 1, b + 1])
	RenderingServer.canvas_item_add_triangle_array(item, indices, points, colors)


## Triangle fan from [param centre] to every point of [param edge] (one colour per edge point).
static func _fan(item: RID, centre: Vector2, edge: PackedVector2Array, c_mid: Color, c_edge: PackedColorArray) -> void:
	var points := PackedVector2Array([centre])
	var colors := PackedColorArray([c_mid])
	var indices := PackedInt32Array()
	var n: int = edge.size()
	for i in n:
		points.append(edge[i])
		colors.append(c_edge[i])
		indices.append_array([0, 1 + i, 1 + (i + 1) % n])
	RenderingServer.canvas_item_add_triangle_array(item, indices, points, colors)
