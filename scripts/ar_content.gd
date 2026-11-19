class_name ARContent
extends Node3D
## Base class for anything main.gd can place on a real surface.
##
## Two subclasses exist:
##   SolarSystem – the Sun and all planets orbiting.
##   PlanetView  – one body on its own, large, with its own light (Earth, Mars, …).
## main.gd and Placement only talk to this interface, so they never need to know which one is shown.

## Emitted with an index into PlanetData.BODIES, or -1 when nothing is selected.
signal body_selected(index: int)

## Extra layer bit carried by meshes that cast shadows onto real surfaces (bodies, Moon, rings).
## The shadow light's shadow_caster_mask is exactly this bit; no light illuminates it.
const SHADOW_CASTER_LAYER: int = 1 << 18
## Layer of the shadow catchers under placed objects – the only thing the shadow light lights.
const SHADOW_RECEIVER_LAYER: int = 1 << 19
## Group for meshes that should cast shadows; see [method mark_shadow_caster].
const SHADOW_CASTER_GROUP: StringName = &"shadow_casters"

## Animation speed multiplier.
var time_scale: float = 1.0
## Freeze all animation.
var paused: bool = false
## Currently selected body (index into PlanetData.BODIES) or -1.
var selected: int = -1
## Render-layer bit of this object. Its meshes live on this layer and its lights only light this
## layer, so several placed objects never light each other (each PlanetView has its own "Sun").
var render_layer: int = 1


## The tappable bodies, in world space: [{"index": body index, "centre": Vector3, "radius": metres}].
## Radii may be inflated so small bodies are still easy to hit with a finger. main.gd tests the
## touch against every target of every placed object, so overlapping objects can all be reached.
func pick_targets() -> Array[Dictionary]:
	return []


## Select (highlight) a body and tell listeners; -1 clears the selection.
func select(index: int) -> void:
	selected = index
	body_selected.emit(index)


func set_orbits_visible(_on: bool) -> void:
	pass


func set_labels_visible(_on: bool) -> void:
	pass


## The name labels. They are drawn without a depth test (so a planet never hides its own name),
## which also means real surfaces cannot hide them: main.gd hides the ones behind a real surface.
func get_labels() -> Array[Label3D]:
	return []


## How far above the surface (in content units, before user scaling) the content's origin sits,
## so nothing sinks into the table.
func get_lift() -> float:
	return 0.1


## Radius (content units) of the circle the content covers on the surface. Used for the
## selection ring and to keep a comfortable distance while previewing in mid-air.
func get_footprint() -> float:
	return 0.3


## Make [param mesh] cast a shadow onto the real surface (see Placement's shadow catcher).
## Call before [method apply_render_layer].
## Its own lights never cast shadows; only the scene's overhead shadow light does.
static func mark_shadow_caster(mesh: GeometryInstance3D) -> void:
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mesh.add_to_group(SHADOW_CASTER_GROUP)


## Put every mesh on [param mask] and make every light affect only [param mask].
## Shadow casters also keep [constant SHADOW_CASTER_LAYER].
## Call after the content is in the tree (its _ready builds the meshes).
func apply_render_layer(mask: int) -> void:
	render_layer = mask
	_apply_layer(self)


func _apply_layer(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Light3D:
			(child as Light3D).light_cull_mask = render_layer
		elif child is GeometryInstance3D:
			var caster: bool = child.is_in_group(SHADOW_CASTER_GROUP)
			(child as GeometryInstance3D).layers = render_layer | (SHADOW_CASTER_LAYER if caster else 0)
		_apply_layer(child)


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
