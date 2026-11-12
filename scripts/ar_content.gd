class_name ARContent
extends Node3D
## Base class for anything main.gd can place on a real surface.
##
## Two subclasses exist:
##   SolarSystem – the Sun and all planets orbiting (view "All").
##   PlanetView  – one body on its own, large, with its own light (view "Earth", "Mars", …).
## main.gd only talks to this interface, so it never needs to know which view is active.

## Emitted with an index into PlanetData.BODIES, or -1 when nothing is selected.
signal body_selected(index: int)

## Animation speed multiplier (1×, 4×, 16×, ¼×).
var time_scale: float = 1.0
## Freeze all animation.
var paused: bool = false
## Currently selected body (index into PlanetData.BODIES) or -1.
var selected: int = -1


## Ray in world space (from ARView.screen_to_ray). Return the body index that was hit, or -1.
func pick(_origin: Vector3, _direction: Vector3) -> int:
	return -1


## Select (highlight) a body and tell listeners; -1 clears the selection.
func select(index: int) -> void:
	selected = index
	body_selected.emit(index)


func set_orbits_visible(_on: bool) -> void:
	pass


func set_labels_visible(_on: bool) -> void:
	pass


## How far above the surface (in content units, before user scaling) the content's origin sits,
## so nothing sinks into the table.
func get_lift() -> float:
	return 0.1


## Shared helper: ray–sphere intersection. Returns the distance t along the ray, or -1 for a miss.
## Solves |o + t·d − c|² = r²  →  t² + 2b·t + k = 0  with  b = (o−c)·d,  k = |o−c|² − r².
static func ray_sphere(origin: Vector3, direction: Vector3, centre: Vector3, radius: float) -> float:
	var oc: Vector3 = origin - centre
	var b: float = oc.dot(direction)
	var k: float = oc.dot(oc) - radius * radius
	var disc: float = b * b - k
	if disc < 0.0:
		return -1.0
	var t: float = -b - sqrt(disc)
	if t < 0.0:
		t = -b + sqrt(disc)
	return t if t >= 0.0 else -1.0
