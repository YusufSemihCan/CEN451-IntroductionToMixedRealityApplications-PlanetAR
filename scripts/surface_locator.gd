class_name SurfaceLocator
extends RefCounted
## Decides WHERE something goes for a point on the screen. Three strategies, best first:
##
##   SURFACE   The ray hits a detected plane polygon (PocketAR raycast). The anchor is attached to
##             that plane, so ARCore keeps refining it.
##   EXTENDED  The ray misses every polygon but hits the infinite extension of a nearby detected
##             horizontal plane. Shiny, glass, dark and plain-coloured surfaces (glossy tiles, black
##             desks) have few visual features, so ARCore usually detects only a small patch of
##             them – this lets the user still place things on the rest of the same surface.
##             The floor (the lowest surface, well below the phone) is flat across the whole room,
##             so it is trusted much further than a table: one detected patch of a dark tiled floor
##             (a rug, a lighter tile, a bit of grout) makes the whole floor usable.
##   AIR       Nothing usable is detected: float the object at a comfortable distance in front of the
##             camera. A free anchor (ARView.create_anchor) still keeps it fixed in the room.
##
## It also keeps the latest list of tracked planes (for the overlay and the on-screen hints).

signal planes_updated

enum Kind { NONE, SURFACE, EXTENDED, AIR }

## How far beyond a detected polygon the plane extension is trusted (metres).
const MAX_EXTEND_M: float = 1.0
## …and for the floor.
const FLOOR_EXTEND_M: float = 5.0
## A surface at least this far below the phone may be the floor (metres).
const FLOOR_MIN_DROP_M: float = 0.7
## Two planes within this height of each other are the same floor/surface level (metres).
const SAME_LEVEL_M: float = 0.06
## Ignore surfaces further away than this (metres along the ray).
const MAX_RANGE_M: float = 6.0


class Result:
	var kind: int = Kind.NONE
	## World pose: origin on the surface (or in the air), +Y up, +Z facing the camera.
	var pose: Transform3D = Transform3D.IDENTITY
	## The plane hit, only for SURFACE – lets the anchor attach to the plane.
	var hit: ARRaycastHit = null


var ar: ARView
## Unsubsumed, upward-facing planes with a polygon, copied from the last applied camera packet.
## Includes planes whose tracking is only paused (out of view): the surface is still there.
var planes: Array[Dictionary] = []
var _generation: int = 0


func _init(view: ARView) -> void:
	ar = view
	ar.packet_applied.connect(_on_packet)
	ar.session_generation_changed.connect(func(_g: int) -> void: _clear())
	ar.session_state_changed.connect(func(state: int) -> void:
		if state != PocketAR.TRACKING:
			_clear())


func _clear() -> void:
	if planes.is_empty():
		return
	planes = []
	planes_updated.emit()


func _on_packet(packet: ARFramePacket) -> void:
	var list: Array[Dictionary] = []
	if packet.tracking_valid and packet.session_generation == ar.session_generation:
		for plane: Dictionary in packet.planes:
			if plane.tracking_state == ARPlaneTracker.STOPPED or plane.subsumed_by != 0:
				continue
			if (plane.polygon as PackedVector2Array).size() < 3:
				continue
			if (plane.transform as Transform3D).basis.y.normalized().dot(Vector3.UP) < 0.9:
				continue   # walls are only used for occlusion (PlaneOccluder), not for placing
			list.append(plane)
	_generation = packet.session_generation
	planes = list
	planes_updated.emit()


## Find a spot for [param point] (view-local pixels). [param air_distance] is used for mid-air placement.
func locate(point: Vector2, air_distance: float) -> Result:
	var result := Result.new()
	var ray: Dictionary = ar.screen_to_ray(point)
	if ray.is_empty():
		return result   # not tracking: NONE
	var origin: Vector3 = ray.origin
	var dir: Vector3 = ray.direction
	var camera_pos: Vector3 = ar.camera.global_position

	# 1. Detected surface.
	var hits: Array[ARRaycastHit] = ar.raycast(point, PocketAR.ALIGNMENT_MASK_HORIZONTAL_UPWARD)
	if not hits.is_empty() and hits[0].distance <= MAX_RANGE_M:
		result.kind = Kind.SURFACE
		result.hit = hits[0]
		result.pose = level_pose(hits[0].pose.origin, camera_pos)
		return result

	# 2. Extension of a partly detected horizontal surface.
	var extended: Variant = _extend(origin, dir)
	if extended != null:
		result.kind = Kind.EXTENDED
		result.pose = level_pose(extended as Vector3, camera_pos)
		return result

	# 3. Mid-air in front of the camera.
	result.kind = Kind.AIR
	result.pose = level_pose(origin + dir * air_distance, camera_pos)
	return result


## Intersect the ray with every tracked upward plane, extended to infinity. Returns the best
## Vector3 hit within MAX_EXTEND_M of a real polygon, or null.
func _extend(origin: Vector3, dir: Vector3) -> Variant:
	if _generation != ar.session_generation:
		return null
	var best: Variant = null
	var best_score: float = INF
	var floor_y: float = floor_height()
	for plane: Dictionary in planes:
		var xf: Transform3D = plane.transform
		var normal: Vector3 = xf.basis.y.normalized()
		if normal.dot(Vector3.UP) < 0.9:
			continue   # only (roughly) horizontal, upward-facing planes
		var denom: float = dir.dot(normal)
		if denom > -0.05:
			continue   # looking along or up from the plane
		var t: float = (xf.origin - origin).dot(normal) / denom
		if t <= 0.05 or t > MAX_RANGE_M:
			continue
		var p: Vector3 = origin + dir * t
		var local: Vector3 = xf.affine_inverse() * p
		var gap: float = _distance_to_polygon(Vector2(local.x, local.z), plane.polygon)
		var is_floor: bool = absf(xf.origin.y - floor_y) <= SAME_LEVEL_M
		if gap > (FLOOR_EXTEND_M if is_floor else MAX_EXTEND_M):
			continue
		if is_floor:
			gap = minf(gap, MAX_EXTEND_M)   # don't let a far floor patch lose to a nearby table extension
		var score: float = gap + t * 0.1   # prefer the plane we are closest to "inside"
		if score < best_score:
			best_score = score
			best = p
	return best


## Height (world Y) of the floor: the lowest upward surface well below the phone, or -INF if none.
func floor_height() -> float:
	var camera_y: float = ar.camera.global_position.y
	var lowest: float = INF
	for plane: Dictionary in planes:
		var y: float = (plane.transform as Transform3D).origin.y
		if y < lowest:
			lowest = y
	if lowest == INF or camera_y - lowest < FLOOR_MIN_DROP_M:
		return -INF
	return lowest


static func _distance_to_polygon(p: Vector2, polygon: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(p, polygon):
		return 0.0
	var best: float = INF
	for i in polygon.size():
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % polygon.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


## A level pose at [param position] whose +Z points (horizontally) at the camera.
static func level_pose(position: Vector3, camera_pos: Vector3) -> Transform3D:
	var to_camera: Vector3 = camera_pos - position
	to_camera.y = 0.0
	if to_camera.length_squared() < 1e-6:
		to_camera = Vector3.BACK
	var basis := Basis.looking_at(-to_camera.normalized(), Vector3.UP)
	return Transform3D(basis, position)
