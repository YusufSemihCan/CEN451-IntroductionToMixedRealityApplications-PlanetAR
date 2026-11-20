class_name Placement
extends RefCounted
## One object in the room (a SolarSystem or a PlanetView) together with its anchor and user transform.
##
##   XRAnchor3D            follows the ARCore/ARKit anchor (or ARView.scene_root while previewing,
##   │                     moving, or when the platform refused an anchor)
##   └─ Rig                base pose on the surface, +Y up.  Local transform = anchor⁻¹ · desired world pose
##      └─ Pivot           user yaw + uniform scale
##         ├─ Content      raised by get_lift() so nothing sinks into the table
##         ├─ Ring         footprint outline – shows the selection and the placement preview
##         └─ Shadow       shadow catcher: shows the overhead light's shadow of the bodies on the
##                         real surface (only while the object rests on a surface, not in mid-air)
##
## Every placement owns its own anchor, so each object can be moved or deleted on its own.

const DEFAULT_SCALE: float = 0.5
const MIN_SCALE: float = 0.08
const MAX_SCALE: float = 3.0

const COLOR_SELECTED := Color(0.36, 0.8, 1.0, 0.95)
const COLOR_SURFACE := Color(0.36, 0.8, 1.0, 0.95)
const COLOR_EXTENDED := Color(1.0, 0.76, 0.3, 0.95)
const COLOR_AIR := Color(1.0, 1.0, 1.0, 0.7)

var view_index: int          # -1 = whole Solar System, else index into PlanetData.BODIES
var layer: int               # render-layer bit (see ARContent.apply_render_layer)
var content: ARContent
var rig: Node3D
var pivot: Node3D
var ring: MeshInstance3D
var shadow: MeshInstance3D
var anchor: ARAnchorTracker
var anchor_node: XRAnchor3D
var scale: float = DEFAULT_SCALE
var yaw: float = 0.0

var _ring_material: StandardMaterial3D
var _selected: bool = false
var _preview_kind: int = SurfaceLocator.Kind.NONE
var _on_surface: bool = true      # false when placed in mid-air: nothing to cast a shadow on
var _shadows: bool = true

static var _catcher_material: ShaderMaterial


func _init(index: int, render_layer: int) -> void:
	view_index = index
	layer = render_layer
	content = SolarSystem.new() if index < 0 else PlanetView.new(index)
	content.name = "Content"
	rig = Node3D.new()
	rig.name = "Placement_%s" % display_name().replace(" ", "")
	pivot = Node3D.new()
	pivot.name = "Pivot"
	rig.add_child(pivot)
	pivot.add_child(content)


func display_name() -> String:
	return "Solar System" if view_index < 0 else String(PlanetData.BODIES[view_index].name)


## Add to the scene (content builds its meshes now) and create the ring and shadow.
func spawn(parent: Node3D) -> void:
	parent.add_child(rig)
	content.apply_render_layer(layer)

	var footprint: float = content.get_footprint()
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_material.render_priority = 1
	ring = MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = make_annulus(footprint, footprint + maxf(0.012, footprint * 0.03), 96)
	ring.material_override = _ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.002
	ring.visible = false
	pivot.add_child(ring)
	var tween := ring.create_tween().set_loops()
	tween.tween_property(ring, "scale", Vector3(1.03, 1.0, 1.03), 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(ring, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_SINE)

	# Shadow catcher: a little larger than the footprint so tilted shadows still land on it.
	shadow = MeshInstance3D.new()
	shadow.name = "Shadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * footprint * 2.6
	shadow.mesh = plane
	shadow.material_override = _shadow_material()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.layers = ARContent.SHADOW_RECEIVER_LAYER
	shadow.position.y = 0.001
	pivot.add_child(shadow)
	_update_shadow()
	apply_transform()


func apply_transform() -> void:
	scale = clampf(scale, MIN_SCALE, MAX_SCALE)
	pivot.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3.ZERO)
	content.position = Vector3(0.0, content.get_lift(), 0.0)


## Height of the content's origin above the base, in metres.
## Size shown to the user: 100 % is the size a new object starts at.
func size_percent() -> int:
	return roundi(scale / DEFAULT_SCALE * 100.0)


func lift_world() -> float:
	return content.get_lift() * scale


## Radius of the footprint in metres.
func footprint_world() -> float:
	return content.get_footprint() * scale


# ---------------------------------------------------------------- collision volume
# Every object is solid: an upright cylinder standing on its base, as wide as the footprint
# (the selection ring) and as tall as the content (lift above the base, the same again on top).
# main.gd keeps these cylinders apart, so objects never sink into each other.

## Collision radius in metres at user scale [param at_scale].
func collision_radius(at_scale: float = scale) -> float:
	return content.get_footprint() * at_scale


## Collision height in metres (base → top) at user scale [param at_scale].
func collision_height(at_scale: float = scale) -> float:
	return content.get_lift() * 2.0 * at_scale


## True if this object, with its base at [param base] and user scale [param at_scale], would
## overlap [param other] where it stands now. [param gap] keeps the rings from touching.
func would_overlap(other: Placement, base: Vector3, at_scale: float = scale, gap: float = 0.0) -> bool:
	var o: Vector3 = other.world_pose().origin
	if base.y >= o.y + other.collision_height() or o.y >= base.y + collision_height(at_scale):
		return false   # one is completely above the other (e.g. table vs floor)
	var reach: float = collision_radius(at_scale) + other.collision_radius() + gap
	return Vector2(base.x - o.x, base.z - o.z).length_squared() < reach * reach


func world_pose() -> Transform3D:
	return rig.global_transform


## True if the object rests on a surface (casts a shadow), false if it floats in mid-air.
func is_on_surface() -> bool:
	return _on_surface


func set_selected(on: bool) -> void:
	_selected = on
	_update_ring()


## While following the placement cursor the ring shows how good the spot is. NONE = not previewing.
func set_preview_kind(kind: int) -> void:
	_preview_kind = kind
	if kind != SurfaceLocator.Kind.NONE:   # NONE = placed: keep what the last preview said
		_on_surface = kind != SurfaceLocator.Kind.AIR
	_update_ring()
	_update_shadow()


## Show or hide this object's shadow on the real surface.
func set_shadows(on: bool) -> void:
	_shadows = on
	_update_shadow()


func _update_shadow() -> void:
	if shadow != null:
		shadow.visible = _shadows and _on_surface


func _update_ring() -> void:
	if ring == null:
		return
	match _preview_kind:
		SurfaceLocator.Kind.SURFACE:
			_ring_material.albedo_color = COLOR_SURFACE
		SurfaceLocator.Kind.EXTENDED:
			_ring_material.albedo_color = COLOR_EXTENDED
		SurfaceLocator.Kind.AIR:
			_ring_material.albedo_color = COLOR_AIR
		_:
			_ring_material.albedo_color = COLOR_SELECTED
	ring.visible = _selected or _preview_kind != SurfaceLocator.Kind.NONE


# ---------------------------------------------------------------- anchoring

## Fix the object at [param pose] (world). Uses the plane hit when given (anchor follows the plane),
## otherwise a free anchor. If the platform refuses both, the object keeps a fixed world pose.
func anchor_to(ar: ARView, pose: Transform3D, hit: ARRaycastHit = null) -> bool:
	release_anchor(ar)
	var new_anchor: ARAnchorTracker = null
	if hit != null:
		new_anchor = ar.create_anchor_from_hit(hit)
	if new_anchor == null:
		new_anchor = ar.create_anchor(pose)
	var node: XRAnchor3D = ar.add_anchor_node(new_anchor) if new_anchor != null else null
	if node == null:
		if new_anchor != null:
			ar.remove_anchor(new_anchor)
		_move_rig_to(ar.scene_root, false)
		rig.global_transform = pose
		return false
	anchor = new_anchor
	anchor_node = node
	anchor_node.name = "Anchor_%s" % rig.name
	anchor_node.tracking_changed.connect(_on_anchor_tracking)
	_move_rig_to(anchor_node, false)
	# Rig local transform = anchor⁻¹ · desired world pose.
	rig.transform = new_anchor.transform.affine_inverse() * pose
	return true


## Detach from the anchor (keeping the current world pose) and give the anchor back to the session.
func release_anchor(ar: ARView) -> void:
	if anchor_node != null:
		if rig.get_parent() == anchor_node:
			_move_rig_to(ar.scene_root, true)
		anchor_node.queue_free()
		anchor_node = null
	if anchor != null:
		ar.remove_anchor(anchor)
		anchor = null
	rig.visible = true


func destroy(ar: ARView) -> void:
	release_anchor(ar)
	rig.queue_free()


func _move_rig_to(parent: Node, keep_global: bool) -> void:
	if rig.get_parent() == parent:
		return
	if rig.get_parent() == null:
		parent.add_child(rig)
	else:
		rig.reparent(parent, keep_global)


func _on_anchor_tracking(tracking: bool) -> void:
	# Hide while ARCore cannot vouch for the anchor pose.
	rig.visible = tracking


# ---------------------------------------------------------------- meshes

## Flat ring in the XZ plane (inner radius 0 gives a disc).
static func make_annulus(inner: float, outer: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for s in segments:
		var a0: float = TAU * s / segments
		var a1: float = TAU * (s + 1) / segments
		var p0i := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p0o := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p1i := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		var p1o := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		for v: Vector3 in [p0i, p0o, p1o, p0i, p1o, p1i]:
			st.add_vertex(v)
	return st.commit()


static func _shadow_material() -> ShaderMaterial:
	if _catcher_material == null:
		_catcher_material = ShaderMaterial.new()
		_catcher_material.shader = preload("res://shaders/shadow_catcher.gdshader")
		# Draw before the other transparent content so the multiply only darkens the camera image.
		_catcher_material.render_priority = -10
	return _catcher_material
