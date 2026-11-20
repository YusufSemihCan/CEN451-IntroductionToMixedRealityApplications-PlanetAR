extends Control
## Planets AR – entry point.
##
## Flow:  start AR → ARCore/ARKit looks for surfaces → the user taps "Add" and picks a body (or the
##        whole Solar System) → a live preview follows the reticle in the middle of the screen →
##        "Place" (or a tap) creates an anchor → every frame ARCore refines the anchor pose and the
##        object stays "glued" to the room. Up to MAX_OBJECTS objects can be placed; each has its own
##        anchor, so each one can be selected, moved, resized, rotated or deleted on its own.
##
## Surfaces:  SurfaceLocator falls back from a detected plane → the extension of a partly detected plane
##            (shiny / plain tables) → mid-air, so placing never silently fails. Detected walls and
##            tables also hide planets behind them (PlaneOccluder), and so does the user's hand
##            (HandOccluder, found by skin colour in the camera image; calibrated in Settings).
## Collisions: objects are solid cylinders (Placement.would_overlap). Previews and dragged objects
##            slide around the others, resizing stops at a neighbour, and placing needs free room.
## Gestures:  tap object = select + facts · tap the same spot again = next object under the finger
##            (cycles through overlapping / touching objects) · drag object = move it · drag elsewhere =
##            rotate the selection · 2-finger pinch = resize · 2-finger twist = rotate ·
##            tap empty space = deselect.  The card's Copy places another of the selected object.
## Desktop:   replays a recorded table scene (ScriptedARInterface) so it can be tested without a phone.
##            Mouse = touch, wheel = resize.  Screenshot runs: --demo=<name> [--view=<body>] [--shot=<png>].

const FIXTURE: String = "res://fixtures/table.jsonl"          # PocketAR's recorded table
const DEMO_FIXTURE: String = "res://fixtures/demo_desk.jsonl"  # phone held above a desk (screenshots)
const SPEEDS: Array[float] = [0.25, 1.0, 4.0, 16.0]
const SPEED_NAMES: Array[String] = ["¼×", "1×", "4×", "16×"]
## Each object gets its own light layer, and the renderer allows 8 directional lights:
## one is the overhead shadow light, so at most 7 single bodies (each with its own "Sun").
const MAX_OBJECTS: int = 7
## Direction of the imaginary room light that casts the planets' shadows onto real surfaces:
## pitched 70° down (20° from vertical), like a ceiling lamp slightly off to one side.
const SHADOW_LIGHT_ROTATION_DEG := Vector3(-70.0, 35.0, 0.0)
const TAP_MAX_MS: int = 350
## A tap within this many dp of the previous one selects the next object under the finger.
const CYCLE_RADIUS_DP: float = 40.0
## Bodies whose edge is within this many dp of the finger join the cycle too (only when something
## is hit directly), so objects sitting right next to each other can be reached as well.
const NEAR_SLOP_DP: float = 24.0
const VIEW_ALL: int = -1
const SYSTEM_FACTS: Dictionary = {
	"Bodies": "Sun, 8 planets, the Moon",
	"Orbit periods": "real ratios (Earth year = 24 s at 1×)",
	"Sizes & distances": "compressed to fit a table",
}
const SYSTEM_BLURB: String = "Tap any planet for its facts. Speed time up in Settings to watch Mercury lap Neptune."
const SURFACE_TIPS: String = "Shiny, glass, dark and plain surfaces (glossy or dark tiles, black desks, white tables) are hard to detect. Turn on more light, hold the phone 0.5–1 m away and move it slowly from side to side, and aim at edges, grout lines or a rug. Once any patch of the floor is found, the rest of the floor works too (amber = estimated). A magazine or a patterned cloth helps on tables. If nothing is found you can still place objects in mid-air."
## UI size setting: multiplier on the automatic screen scale.
const UI_SCALES: Array[float] = [0.8, 1.0, 1.2, 1.4]
const UI_SCALE_NAMES: Array[String] = ["Small", "Normal", "Large", "Huge"]
const SETTINGS_PATH: String = "user://settings.cfg"
## One tap on a size − / + button changes the size by this factor.
const SIZE_STEP: float = 1.15
## Objects are solid: their collision cylinders (Placement.would_overlap) keep at least this much
## room between them (metres), so the selection rings never touch.
const COLLISION_GAP: float = 0.01
## Rounds of pushing an object out of its neighbours (pushing it out of one may push it into another).
const COLLISION_ROUNDS: int = 6
## Hand calibration: seconds the user has to hold their hand inside the circle.
const CALIBRATION_MS: int = 3000

## Shorter names for the card's fact tiles.
const FACT_KEYS: Dictionary = {
	"Distance from Sun": "From the Sun",
	"Day (rotation)": "Day",
	"Mean temperature": "Temperature",
	"Surface temperature": "Surface",
	"Sizes & distances": "Scale",
}

enum Sheet { NONE, CATALOG, SETTINGS }

var ar: ARView
var locator: SurfaceLocator
var overlay: SurfaceOverlay
var occluder: PlaneOccluder        # detected surfaces hide planets behind them
var hand: HandOccluder             # the user's hand in front of the camera hides planets too
var shadow_light: DirectionalLight3D   # casts the planets' shadows onto real surfaces
var reticle: Reticle

# --- objects
var placements: Array[Placement] = []
var selected: Placement            # object shown in the card
var focus_body: int = -1           # body whose facts the card shows
var pending: Placement             # object following the reticle (new, or being moved)
var pending_is_new: bool = false
var _pending_restore: Transform3D  # where a moved object goes back to on Cancel
var _pending_restore_kind: int = SurfaceLocator.Kind.SURFACE   # …and whether it was on a surface there
var _preview_kind: int = SurfaceLocator.Kind.NONE
var _preview_snap: bool = true
var _preview_blocked: Placement    # the preview has no room: it would sink into this object

# --- settings
var speed_index: int = 1
var paused: bool = false
var show_orbits: bool = true
var show_labels: bool = true
var always_show_surfaces: bool = false
var show_shadows: bool = true
var ui_scale_index: int = 1        # index into UI_SCALES, saved in SETTINGS_PATH
var _hand_skin: Vector2 = HandOccluder.DEFAULT_SKIN   # skin chroma (Cb, Cr), saved in SETTINGS_PATH
var _hand_calibrated: bool = false
var _calibrating: bool = false     # the user is holding their hand inside the calibration circle
var _calibrate_at: int = 0         # ticks (ms) when the hand colour is sampled

# --- touch
var _touches: Dictionary = {}      # finger index -> view-local position
var _tap_pos: Vector2
var _tap_time: int = 0
var _tap_valid: bool = false
var _drag_target: Placement
var _drag_plane: Plane
var _drag_offset: Vector3
var _dragging: bool = false
var _pinch_target: Placement
var _pinch_dist: float = 1.0
var _pinch_angle: float = 0.0
var _pinch_scale: float = 1.0
var _pinch_yaw: float = 0.0
var _touch_from_mouse: bool = false
var _cycle_armed: bool = false     # the selection came from a tap, so tapping there again cycles
var _cycle_point: Vector2          # where that tap cycle started (view-local)

# --- UI
var s: float = 1.0                 # UI scale (≈ px per dp)
var ui: Control
var sheet: int = Sheet.NONE
var facts_open: bool = false
var hint_panel: PanelContainer
var hint_label: Label
var hint_dot_style: StyleBoxFlat
var retry_button: Button
var bar_idle: Control
var bar_placing: Control
var pause_button: Button
var speed_chip: Button
var place_button: Button
var placing_thumb_box: Control
var catalog_panel: PanelContainer
var settings_panel: PanelContainer
var card_panel: PanelContainer
var card_thumb_box: Control
var card_title: Label
var card_subtitle: Label
var facts_box: Control
var facts_grid: GridContainer
var facts_blurb: Label
var facts_button: Button
var prev_button: Button
var next_button: Button
var tips_label: Label
var tips_button: Button
var orbits_toggle: CheckButton
var labels_toggle: CheckButton
var surfaces_toggle: CheckButton
var occlusion_toggle: CheckButton
var shadows_toggle: CheckButton
var hand_toggle: CheckButton
var calibrate_button: Button
var calibrate_reset: Button
var calibration_guide: Control     # circle the hand is held in while calibrating
var speed_buttons: Array[Button] = []
var ui_scale_buttons: Array[Button] = []
var size_slider: HSlider           # card: size of the selected object (log scale)
var size_value: Label
var size_pill: PanelContainer      # while placing: − size +
var placing_size_value: Label
var _size_syncing: bool = false    # updating the slider from code, not from the user
var _blocks: Array[Control] = []   # HUD areas that own touches
var _card_key: String = ""
var _hint_text: String = ""
var _toast_text: String = ""
var _toast_until: int = 0
var _rebuild_queued: bool = false
var _forced_scale: float = 0.0
var _facts_max_height: float = 300.0
var _landscape: bool = false       # wide screen: sheets dock to the right so the scene stays visible
var _pending_key: int = -2         # body shown in the placing bar's thumbnail

var _demo: String = ""
var _demo_view: int = 3
var _shot_path: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			_demo = arg.get_slice("=", 1)
		elif arg.begins_with("--view="):
			_demo_view = _index_of(arg.get_slice("=", 1))
		elif arg.begins_with("--shot="):
			_shot_path = arg.get_slice("=", 1)
		elif arg.begins_with("--ui-scale="):
			_forced_scale = arg.get_slice("=", 1).to_float()
	_touch_from_mouse = ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)
	_load_settings()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ui-size="):   # screenshots: Settings → UI size, not saved
			ui_scale_index = clampi(arg.get_slice("=", 1).to_int(), 0, UI_SCALES.size() - 1)
	_start_ar()
	get_viewport().size_changed.connect(_queue_rebuild)
	if _demo != "":
		_run_demo.call_deferred()


# ================================================================ AR session

func _start_ar() -> void:
	ar = preload("res://addons/pocketar/ar_view.tscn").instantiate() as ARView
	# Horizontal surfaces (tables, floors) are where things are placed; vertical ones (walls)
	# are detected too so they can occlude. Placement only accepts upward-facing planes.
	ar.plane_finding_mode = PocketAR.PLANE_FINDING_HORIZONTAL_AND_VERTICAL
	match OS.get_name():
		"Android":
			ar.backend = ARView.Backend.ARCORE
		"iOS":
			ar.backend = ARView.Backend.ARKIT
		_:
			# Desktop: replay a recorded table scene so the app is testable without a phone.
			var scripted := ScriptedARInterface.new()
			if scripted.load_fixture(_fixture()) == OK:
				scripted.advance_to(800000)
				ar.backend = ARView.Backend.SCRIPTED
				ar.interface = scripted
			else:
				ar.backend = ARView.Backend.SYNTHETIC

	# A little ambient light keeps night sides visible. Each object brings its own key light.
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.75)
	env.ambient_light_energy = 0.15
	ar.environment = env
	ar.composition = ARView.Composition.IN_SCENE   # required by PlaneOccluder
	ar.handle_presses = false      # we do our own gesture handling below
	ar.session_state_changed.connect(func(_v: int) -> void: _update_hint())
	ar.tracking_reason_changed.connect(func(_v: int) -> void: _update_hint())
	ar.session_generation_changed.connect(_on_generation_changed)
	add_child(ar)
	ar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ar.camera.near = 0.02

	locator = SurfaceLocator.new(ar)
	overlay = SurfaceOverlay.new()
	overlay.name = "Surfaces"
	overlay.locator = locator
	ar.scene_root.add_child(overlay)
	# Real surfaces hide virtual content behind them (needs IN_SCENE composition, set above).
	occluder = PlaneOccluder.new()
	occluder.name = "Occlusion"
	occluder.ar_view = ar
	ar.scene_root.add_child(occluder)
	# The user's hand (found in the camera image by its skin colour) is drawn over the planets.
	hand = HandOccluder.new()
	hand.name = "HandOcclusion"
	hand.ar_view = ar
	ar.scene_root.add_child(hand)
	hand.set_skin(_hand_skin, _hand_calibrated)
	_add_shadow_light()
	reticle = Reticle.new()
	reticle.name = "Reticle"
	ar.scene_root.add_child(reticle)

	_build_ui()
	_refresh_ui()


## A shadow-only light fixed in the room. It illuminates nothing but the shadow catchers under
## placed objects (SHADOW_RECEIVER_LAYER), and only meshes on SHADOW_CASTER_LAYER (bodies, Moon,
## rings) cast into it – so the planets keep their own Sun lighting, but still drop a real shadow.
func _add_shadow_light() -> void:
	shadow_light = DirectionalLight3D.new()
	shadow_light.name = "ShadowLight"
	shadow_light.rotation_degrees = SHADOW_LIGHT_ROTATION_DEG
	shadow_light.light_cull_mask = ARContent.SHADOW_RECEIVER_LAYER
	shadow_light.shadow_caster_mask = ARContent.SHADOW_CASTER_LAYER
	shadow_light.shadow_enabled = true
	shadow_light.shadow_blur = 2.0
	shadow_light.shadow_bias = 0.02
	shadow_light.shadow_normal_bias = 0.5
	# Table-top scale: keep the shadow map close to the camera so it stays sharp.
	shadow_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	shadow_light.directional_shadow_max_distance = 4.0
	ar.scene_root.add_child(shadow_light)


func _set_shadows(on: bool) -> void:
	show_shadows = on
	shadow_light.visible = on
	for p: Placement in _all_objects():
		p.set_shadows(on)


func _on_generation_changed(_generation: int) -> void:
	# A session reset invalidates every anchor and plane: start over.
	var had_objects: bool = not placements.is_empty() or pending != null
	_clear_all()
	if had_objects:
		_toast("AR restarted, so your objects were cleared. Add them again.")


func _process(delta: float) -> void:
	if pending != null:
		_update_preview(delta)
	else:
		reticle.visible = false
	overlay.visible = pending != null or always_show_surfaces
	_update_label_occlusion()
	if _calibrating:
		calibration_guide.queue_redraw()   # the progress arc fills up
		if _calibrate_at > 0 and Time.get_ticks_msec() >= _calibrate_at:
			_calibrate_at = 0
			_finish_calibration()
	_update_hint()


## Name labels skip the depth test (a planet must not hide its own name), so real surfaces can't
## hide them either: hide each label whose position is behind a detected wall or table.
func _update_label_occlusion() -> void:
	var eye: Vector3 = ar.camera.global_position
	for p: Placement in _all_objects():
		for label: Label3D in p.content.get_labels():
			label.visible = show_labels and not occluder.blocks(eye, label.global_position)


# ================================================================ objects

## Start placing a new [param index] body (or the whole Solar System). With [param like], the new
## object starts with that object's size and rotation (the card's Copy button).
func _begin_add(index: int, like: Placement = null) -> void:
	if placements.size() >= MAX_OBJECTS:
		_toast("You can place up to %d objects. Delete one first." % MAX_OBJECTS)
		return
	var p := Placement.new(index, _free_layer())
	p.spawn(ar.scene_root)
	if like != null:
		p.scale = like.scale
		p.yaw = like.yaw
		p.apply_transform()
	p.content.time_scale = SPEEDS[speed_index]
	p.content.paused = paused
	p.content.set_orbits_visible(show_orbits)
	p.content.set_labels_visible(show_labels)
	p.set_shadows(show_shadows)
	p.rig.visible = false   # until the reticle finds a spot
	_select(null)
	sheet = Sheet.NONE
	pending = p
	pending_is_new = true
	_preview_snap = true
	_refresh_ui()


func _begin_move(p: Placement) -> void:
	if p == null:
		return
	_pending_restore = p.world_pose()
	_pending_restore_kind = SurfaceLocator.Kind.SURFACE if p.is_on_surface() else SurfaceLocator.Kind.AIR
	p.release_anchor(ar)
	_select(null)
	pending = p
	pending_is_new = false
	_preview_snap = false
	_refresh_ui()


func _cancel_place() -> void:
	if pending == null:
		return
	var p := pending
	pending = null
	_preview_blocked = null
	if pending_is_new:
		p.destroy(ar)
	else:
		p.set_preview_kind(_pending_restore_kind)   # the preview may have aimed elsewhere (e.g. mid-air)
		p.set_preview_kind(SurfaceLocator.Kind.NONE)
		p.anchor_to(ar, _pending_restore)
		_select(p, p.view_index)
	_refresh_ui()


## Aim with the centre of the screen: move the preview and reticle to the best spot found.
func _update_preview(delta: float) -> void:
	var result: SurfaceLocator.Result = locator.locate(ar.size * 0.5, _air_distance(pending))
	_preview_kind = result.kind
	reticle.show_at(result.kind, result.pose, ar.camera.global_position)
	overlay.focus = result.pose.origin if result.kind != SurfaceLocator.Kind.NONE else Vector3(0, -1000, 0)
	if result.kind == SurfaceLocator.Kind.NONE:
		_preview_blocked = null
		place_button.disabled = true
		pending.rig.visible = false
		return
	# Aiming at (or next to) another object: the preview slides out beside it instead of into it.
	var pose: Transform3D = _content_pose(pending, result)
	pose.origin = _push_clear(pending, pose.origin)
	_preview_blocked = _first_collision(pending, pose.origin, pending.scale)
	place_button.disabled = _preview_blocked != null
	if _preview_snap or not pending.rig.visible:
		pending.rig.global_transform = pose
		_preview_snap = false
	else:   # smooth out hand tremor and plane-estimate jitter
		pending.rig.global_transform = pending.rig.global_transform.interpolate_with(pose, minf(1.0, delta * 14.0))
	pending.rig.visible = true
	pending.set_preview_kind(result.kind)


## Place the pending object at [param point] (view-local pixels).
func _confirm_place(point: Vector2) -> void:
	if pending == null:
		return
	var result: SurfaceLocator.Result = locator.locate(point, _air_distance(pending))
	if result.kind == SurfaceLocator.Kind.NONE:
		_toast("Tracking is lost. Move the phone slowly and try again.")
		return
	var pose: Transform3D = _content_pose(pending, result)
	pose.origin = _push_clear(pending, pose.origin)
	var blocker: Placement = _first_collision(pending, pose.origin, pending.scale)
	if blocker != null:
		_toast("No room here: it would go inside %s. Aim at a free spot or make it smaller." % blocker.display_name())
		return
	var p := pending
	pending = null
	_preview_blocked = null
	p.set_preview_kind(result.kind)   # the tapped spot may differ from the centre preview (surface vs air)
	p.set_preview_kind(SurfaceLocator.Kind.NONE)
	p.anchor_to(ar, pose, result.hit)
	p.rig.visible = true
	if pending_is_new:
		placements.append(p)
	_learn_background(p)
	match result.kind:
		SurfaceLocator.Kind.EXTENDED:
			_toast("Placed on the estimated surface.")
		SurfaceLocator.Kind.AIR:
			_toast("Placed in mid-air. No surface was found there.")
	_select(p, p.view_index, false)
	_refresh_ui()


func _content_pose(p: Placement, result: SurfaceLocator.Result) -> Transform3D:
	var pose: Transform3D = result.pose
	if result.kind == SurfaceLocator.Kind.AIR:
		pose.origin.y -= p.lift_world()   # centre the object on the aim point
	return pose


func _air_distance(p: Placement) -> float:
	return clampf(p.footprint_world() * 2.0 + 0.3, 0.5, 2.5)


func _delete(p: Placement) -> void:
	if p == null:
		return
	if selected == p:
		_select(null)
	placements.erase(p)
	hand.forget_background(p.get_instance_id())
	p.destroy(ar)
	_toast("Removed %s." % p.display_name())
	_refresh_ui()


func _clear_all() -> void:
	if pending != null:
		if not placements.has(pending):
			pending.destroy(ar)
		pending = null
	_preview_blocked = null
	_select(null)
	for p: Placement in placements:
		p.destroy(ar)
	placements.clear()
	hand.clear_backgrounds()
	_refresh_ui()


func _free_layer() -> int:
	var used: int = 0
	for p: Placement in _all_objects():
		used |= p.layer
	# Layer 1 (bit 0) holds the camera image, surfaces and the reticle; bits 18–19 are the
	# shadow caster / receiver layers (ARContent.SHADOW_*_LAYER).
	for bit in range(1, 18):
		if not used & (1 << bit):
			return 1 << bit
	return 1


# ================================================================ collisions
# Objects are solid (see Placement.would_overlap): a preview or a dragged object slides around the
# objects it runs into, an object can't be grown into its neighbours, and it can't be placed where
# there is no room. Objects at different heights (table vs floor) don't collide.

## The objects [param p] must keep clear of: every placed object except itself. The one being
## placed is still in flight (it is pushed clear itself), so it never blocks the others.
func _obstacles(p: Placement) -> Array[Placement]:
	var list: Array[Placement] = []
	for other: Placement in placements:
		if other != p and other != pending and is_instance_valid(other.rig) and other.rig.is_inside_tree():
			list.append(other)
	return list


## The first object [param p] would overlap with its base at [param base] and scale [param at_scale], or null.
func _first_collision(p: Placement, base: Vector3, at_scale: float) -> Placement:
	for other: Placement in _obstacles(p):
		if p.would_overlap(other, base, at_scale, COLLISION_GAP):
			return other
	return null


## [param base] moved sideways (keeping its height) until [param p] no longer overlaps anything,
## by pushing it out of each object it overlaps along the line between their centres.
## Can still overlap when the objects are packed too tightly; check with _first_collision.
func _push_clear(p: Placement, base: Vector3) -> Vector3:
	var others: Array[Placement] = _obstacles(p)
	for _round in COLLISION_ROUNDS:
		var moved: bool = false
		for other: Placement in others:
			if not p.would_overlap(other, base, p.scale, COLLISION_GAP):
				continue
			var o: Vector3 = other.world_pose().origin
			var away := Vector2(base.x - o.x, base.z - o.z)
			if away.length_squared() < 1e-8:   # dead centre: step out towards the viewer
				var eye: Vector3 = ar.camera.global_position
				away = Vector2(eye.x - o.x, eye.z - o.z)
				if away.length_squared() < 1e-8:
					away = Vector2.RIGHT
			var reach: float = p.collision_radius() + other.collision_radius() + COLLISION_GAP + 0.001
			var spot: Vector2 = Vector2(o.x, o.z) + away.normalized() * reach
			base.x = spot.x
			base.z = spot.y
			moved = true
		if not moved:
			break
	return base


## The largest size up to [param wanted] at which [param p] still fits between its neighbours.
## Shrinking always fits. The object being placed is pushed clear instead, so it may grow freely.
func _fit_scale(p: Placement, wanted: float) -> float:
	wanted = clampf(wanted, Placement.MIN_SCALE, Placement.MAX_SCALE)
	if p == pending or wanted <= p.scale:
		return wanted
	var base: Vector3 = p.world_pose().origin
	if _first_collision(p, base, wanted) == null:
		return wanted
	if _first_collision(p, base, p.scale) != null:
		return p.scale   # already touching (e.g. the anchors drifted): don't grow further into it
	var lo: float = p.scale   # fits
	var hi: float = wanted    # doesn't
	for _step in 12:
		var mid: float = (lo + hi) * 0.5
		if _first_collision(p, base, mid) == null:
			lo = mid
		else:
			hi = mid
	return lo


## Resize [param p] to [param wanted], stopping where it would touch another object.
func _set_scale(p: Placement, wanted: float) -> void:
	var fitted: float = _fit_scale(p, wanted)
	if fitted < clampf(wanted, Placement.MIN_SCALE, Placement.MAX_SCALE) - 1e-5:
		var blocker: Placement = _first_collision(p, p.world_pose().origin, wanted)
		if blocker != null:
			_toast("No room to grow: it would go inside %s. Move it away first." % blocker.display_name())
	p.scale = fitted
	p.apply_transform()


## Select [param p] (or nothing) and show [param body]'s facts in the card.
func _select(p: Placement, body: int = -1, show_facts: bool = false) -> void:
	_cycle_armed = false   # _on_tap re-arms it when the selection came from a tap
	if selected != null and selected != p:
		selected.set_selected(false)
		selected.content.select(-1)
	selected = p
	if p == null:
		focus_body = -1
		facts_open = false
	else:
		p.set_selected(true)
		focus_body = body if p.view_index == VIEW_ALL else p.view_index
		p.content.select(focus_body if p.view_index == VIEW_ALL else -1)
		facts_open = show_facts
		sheet = Sheet.NONE
	_refresh_ui()


## Every object body under the screen point, best first: [{"placement", "index", "distance"}].
## Bodies the touch ray hits come first, front to back ("distance" = metres along the ray). If anything
## is hit, bodies whose on-screen edge is within NEAR_SLOP_DP of the finger follow, closest first
## ("distance" = pixels from their edge). Empty when nothing is hit.
func _pick_all(point: Vector2) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var ray: Dictionary = ar.screen_to_ray(point)
	if ray.is_empty():
		return hits
	var near: Array[Dictionary] = []
	var right: Vector3 = ar.camera.global_basis.x
	for p: Placement in placements:
		if p == pending or not p.rig.is_visible_in_tree():
			continue
		for target: Dictionary in p.content.pick_targets():
			var centre: Vector3 = target.centre
			var radius: float = target.radius
			if occluder.blocks(ray.origin, centre):
				continue   # hidden behind a real wall or table: can't be tapped through it
			var t: float = ARContent.ray_sphere(ray.origin, ray.direction, centre, radius)
			if t >= 0.0:
				hits.append({"placement": p, "index": target.index, "distance": t})
				continue
			var screen: Vector2 = ar.world_to_screen(centre)
			var edge: Vector2 = ar.world_to_screen(centre + right * radius)
			if screen == Vector2.INF or edge == Vector2.INF:
				continue   # behind the camera
			var gap: float = point.distance_to(screen) - screen.distance_to(edge)
			if gap <= NEAR_SLOP_DP * s:
				near.append({"placement": p, "index": target.index, "distance": gap})
	if hits.is_empty():
		return hits   # tapping empty space still deselects
	var closer := func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance)
	hits.sort_custom(closer)
	near.sort_custom(closer)
	hits.append_array(near)
	return hits


## Position of the selection ([param p], showing [param body]) in [param hits], or -1.
func _hit_index(hits: Array[Dictionary], p: Placement, body: int) -> int:
	if p == null:
		return -1
	for i in hits.size():
		if hits[i].placement == p and (p.view_index != VIEW_ALL or int(hits[i].index) == body):
			return i
	return -1


# ================================================================ input

func _on_tap(point: Vector2) -> void:
	if pending != null:
		_confirm_place(point)
		return
	if sheet != Sheet.NONE:
		sheet = Sheet.NONE
		_refresh_ui()
		return
	var hits: Array[Dictionary] = _pick_all(point)
	if hits.is_empty():
		_select(null)
		return
	# Tapping the same spot again steps to the next object under the finger, so objects that
	# overlap or touch on screen can all be selected. A tap somewhere new starts at the front one.
	var next: int = 0
	var cycling: bool = _cycle_armed and point.distance_to(_cycle_point) <= CYCLE_RADIUS_DP * s
	if cycling:
		var current: int = _hit_index(hits, selected, focus_body)
		if current >= 0:
			next = (current + 1) % hits.size()
	var hit: Dictionary = hits[next]
	_select(hit.placement, hit.index, true)
	_cycle_armed = true
	if not cycling:
		_cycle_point = point
	if hits.size() > 1:
		_toast("%s (%d of %d here). Tap again to select the next one." % [
			_view_name(int(hit.index)), next + 1, hits.size()])


func _unhandled_input(event: InputEvent) -> void:
	if ar == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _over_ui(touch.position):
				return   # the HUD owns this finger
			var p: Vector2 = ar.view_point(touch.position)
			_touches[touch.index] = p
			if _touches.size() == 1:
				_tap_pos = p
				_tap_time = Time.get_ticks_msec()
				_tap_valid = true
				_start_drag(p)
			else:
				_tap_valid = false
				_end_drag()
				_begin_pinch()
		else:
			if not _touches.has(touch.index):
				return
			var p: Vector2 = ar.view_point(touch.position)
			_touches.erase(touch.index)
			if _touches.size() == 1:
				_pinch_target = null
			if _touches.is_empty():
				if _dragging:
					_end_drag()
				elif _tap_valid and Time.get_ticks_msec() - _tap_time < TAP_MAX_MS:
					_on_tap(p)
				_drag_target = null
				_pinch_target = null
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touches.has(drag.index):
			return
		var p: Vector2 = ar.view_point(drag.position)
		var previous: Vector2 = _touches[drag.index]
		_touches[drag.index] = p
		if _touches.size() >= 2:
			_update_pinch()
		elif _tap_valid and p.distance_to(_tap_pos) < 14.0 * s:
			pass   # still a tap
		else:
			_tap_valid = false
			if _drag_target != null:
				if not _dragging:
					_dragging = true
					if selected != _drag_target:
						_select(_drag_target, _drag_target.view_index)
				_drag_move(p)
			else:
				var target: Placement = pending if pending != null else selected
				if target != null:
					target.yaw += (p.x - previous.x) * 0.01
					target.apply_transform()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if not mb.pressed or _over_ui(mb.position):
			return
		var target: Placement = pending if pending != null else selected
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if _touch_from_mouse:
					return   # arrives again as a touch
				_on_tap(ar.view_point(mb.position))
			MOUSE_BUTTON_WHEEL_UP:
				_resize(target, 1.1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_resize(target, 1.0 / 1.1)
			_:
				return
		get_viewport().set_input_as_handled()


func _over_ui(viewport_point: Vector2) -> bool:
	for block: Control in _blocks:
		if is_instance_valid(block) and block.is_visible_in_tree() and block.get_global_rect().has_point(viewport_point):
			return true
	return false


## A finger went down: is it on an object we could drag?
func _start_drag(point: Vector2) -> void:
	_drag_target = null
	_dragging = false
	if pending != null:
		return
	var target: Placement = null
	var hits: Array[Dictionary] = _pick_all(point)
	if not hits.is_empty():
		target = hits[0].placement
		# Prefer the selection when it is under the finger too (e.g. after cycling to an object
		# behind another one), so dragging moves what the user picked.
		for hit: Dictionary in hits:
			if hit.placement == selected:
				target = selected
				break
	elif selected != null and _inside_footprint(selected, point):
		target = selected   # e.g. grab a Solar System anywhere inside its ring
	if target == null:
		return
	var ray: Dictionary = ar.screen_to_ray(point)
	if ray.is_empty():
		return
	var base: Vector3 = target.world_pose().origin
	# Looking down at the object: slide it across its own surface height (keeps it on the table).
	# Looking at it level (e.g. something placed in mid-air): move it on a camera-facing plane.
	_drag_plane = Plane(Vector3.UP, base.y)
	if (ray.direction as Vector3).y > -0.2:
		var facing: Vector3 = ar.camera.global_position - base
		facing.y = 0.0
		if facing.length_squared() > 1e-6:
			_drag_plane = Plane(facing.normalized(), base)
	var on_plane: Variant = _drag_plane.intersects_ray(ray.origin, ray.direction)
	if on_plane == null:
		return
	_drag_target = target
	_drag_offset = base - (on_plane as Vector3)


func _drag_move(point: Vector2) -> void:
	var ray: Dictionary = ar.screen_to_ray(point)
	if ray.is_empty():
		return
	var on_plane: Variant = _drag_plane.intersects_ray(ray.origin, ray.direction)
	if on_plane == null:
		return
	# Dragged into another object: it slides around it instead of going inside.
	var position: Vector3 = _push_clear(_drag_target, (on_plane as Vector3) + _drag_offset)
	if ar.camera.global_position.distance_to(position) < 8.0:   # don't fling it to the horizon
		_drag_target.rig.global_position = position


## Finger lifted after dragging: re-anchor where the object was dropped.
func _end_drag() -> void:
	if _dragging and _drag_target != null:
		var p := _drag_target
		var pose: Transform3D = p.world_pose()
		var hit: ARRaycastHit = null
		var screen: Vector2 = ar.world_to_screen(pose.origin)
		if screen != Vector2.INF:
			var result: SurfaceLocator.Result = locator.locate(screen, 1.0)
			if result.kind == SurfaceLocator.Kind.SURFACE and result.pose.origin.distance_to(pose.origin) < 0.03:
				hit = result.hit   # dropped on a detected surface: attach the anchor to it
		p.anchor_to(ar, pose, hit)
		_learn_background(p)
	_dragging = false
	_drag_target = null


func _inside_footprint(p: Placement, point: Vector2) -> bool:
	var base: Vector3 = p.world_pose().origin
	var on_plane: Variant = _ray_at_height(ar.screen_to_ray(point), base.y)
	return on_plane != null and (on_plane as Vector3).distance_to(base) <= p.footprint_world()


## Where the ray crosses the horizontal plane y = [param height], or null.
func _ray_at_height(ray: Dictionary, height: float) -> Variant:
	if ray.is_empty():
		return null
	var origin: Vector3 = ray.origin
	var dir: Vector3 = ray.direction
	if absf(dir.y) < 0.02:
		return null
	var t: float = (height - origin.y) / dir.y
	if t <= 0.0 or t > 8.0:
		return null
	return origin + dir * t


func _begin_pinch() -> void:
	var pts: Array = _touches.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	_pinch_target = pending if pending != null else selected
	if _pinch_target == null:
		var hits: Array[Dictionary] = _pick_all((a + b) * 0.5)
		if not hits.is_empty():
			_select(hits[0].placement, hits[0].index)
		elif placements.size() == 1:
			_select(placements[0], placements[0].view_index)
		_pinch_target = selected
	if _pinch_target == null:
		return
	_pinch_dist = maxf(1.0, a.distance_to(b))
	_pinch_angle = (b - a).angle()
	_pinch_scale = _pinch_target.scale
	_pinch_yaw = _pinch_target.yaw


func _update_pinch() -> void:
	if _pinch_target == null or not is_instance_valid(_pinch_target.rig):
		return
	var pts: Array = _touches.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	_pinch_target.yaw = _pinch_yaw - angle_difference(_pinch_angle, (b - a).angle())
	_set_scale(_pinch_target, _pinch_scale * a.distance_to(b) / _pinch_dist)
	_sync_size_ui()


## Grow ([param factor] > 1) or shrink [param p] (buttons, slider steps, mouse wheel).
func _resize(p: Placement, factor: float) -> void:
	if p == null:
		return
	_set_scale(p, p.scale * factor)
	_sync_size_ui()


## Show the current size in the card's slider and the placing pill.
func _sync_size_ui() -> void:
	if size_slider != null and selected != null:
		_size_syncing = true
		size_slider.value = log(selected.scale)
		_size_syncing = false
		size_value.text = "%d%%" % selected.size_percent()
	if placing_size_value != null and pending != null:
		placing_size_value.text = "Size %d%%" % pending.size_percent()


# ================================================================ settings

func _set_speed(index: int) -> void:
	speed_index = index
	for p: Placement in _all_objects():
		p.content.time_scale = SPEEDS[index]
	_refresh_ui()


func _set_paused(on: bool) -> void:
	paused = on
	for p: Placement in _all_objects():
		p.content.paused = on
	_refresh_ui()


func _set_orbits(on: bool) -> void:
	show_orbits = on
	for p: Placement in _all_objects():
		p.content.set_orbits_visible(on)


func _set_labels(on: bool) -> void:
	show_labels = on
	for p: Placement in _all_objects():
		p.content.set_labels_visible(on)


func _set_ui_scale(index: int) -> void:
	if index == ui_scale_index:
		return
	ui_scale_index = index
	_save_settings()
	_queue_rebuild()   # the open Settings sheet is rebuilt at the new size and stays open


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		ui_scale_index = clampi(int(config.get_value("ui", "scale_index", ui_scale_index)), 0, UI_SCALES.size() - 1)
		_hand_calibrated = bool(config.get_value("hand", "calibrated", false))
		var skin: Variant = config.get_value("hand", "skin", HandOccluder.DEFAULT_SKIN)
		_hand_skin = skin if skin is Vector2 else HandOccluder.DEFAULT_SKIN


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)   # keep any other keys
	config.set_value("ui", "scale_index", ui_scale_index)
	config.set_value("hand", "calibrated", _hand_calibrated)
	config.set_value("hand", "skin", _hand_skin)
	config.save(SETTINGS_PATH)


# ================================================================ hand occlusion

## Show the calibration circle; in CALIBRATION_MS the hand colour inside it is sampled.
func _begin_calibration() -> void:
	sheet = Sheet.NONE
	hand.visible = true
	_calibrating = true
	_calibrate_at = Time.get_ticks_msec() + CALIBRATION_MS
	_refresh_ui()


func _finish_calibration() -> void:
	var error: String = await hand.calibrate(ar.size * 0.5, _calibration_radius())
	_calibrating = false
	if error.is_empty():
		_hand_skin = hand.skin_center
		_hand_calibrated = true
		_save_settings()
		_toast("Calibrated. Wave your hand in front of a planet to try it.")
	else:
		_toast(error)
	_refresh_ui()


func _reset_calibration() -> void:
	_hand_skin = HandOccluder.DEFAULT_SKIN
	_hand_calibrated = false
	hand.set_skin(_hand_skin, false)
	_save_settings()
	_toast("Hand occlusion uses a typical skin colour again.")
	_refresh_ui()


## Radius (view pixels) of the circle the hand is held in while calibrating.
func _calibration_radius() -> float:
	return minf(ar.size.x, ar.size.y) * 0.13


## Remember the colour of the real scene behind [param p] (e.g. a wooden table), so HandOccluder
## never mistakes it for a hand and makes the object vanish. Sampled right after placing or
## dropping it, when the user's hand is on the screen rather than in front of the camera.
func _learn_background(p: Placement) -> void:
	var centre: Vector3 = p.world_pose().origin + Vector3.UP * p.lift_world()
	var screen: Vector2 = ar.world_to_screen(centre)
	if screen == Vector2.INF or not Rect2(Vector2.ZERO, ar.size).has_point(screen):
		return
	var radius: float = 30.0 * s
	var edge: Vector2 = ar.world_to_screen(centre + ar.camera.global_basis.x * p.collision_radius() * 0.5)
	if edge != Vector2.INF:
		radius = clampf(screen.distance_to(edge), 10.0 * s, 70.0 * s)
	hand.learn_background(p.get_instance_id(), screen, radius)


## The ring the hand is held in while calibrating, with an arc that fills up during the countdown.
func _draw_calibration_guide() -> void:
	var g: Control = calibration_guide
	var centre: Vector2 = g.size * 0.5
	var radius: float = _calibration_radius()
	var left: float = clampf(float(_calibrate_at - Time.get_ticks_msec()) / CALIBRATION_MS, 0.0, 1.0)
	g.draw_circle(centre, radius, Color(UiKit.ACCENT, 0.12))
	g.draw_arc(centre, radius, 0.0, TAU, 96, Color(1, 1, 1, 0.55), 2.0 * s, true)
	if _calibrate_at > 0:
		g.draw_arc(centre, radius + 6.0 * s, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - left), 96, UiKit.ACCENT, 4.0 * s, true)


func _all_objects() -> Array[Placement]:
	var list: Array[Placement] = placements.duplicate()
	if pending != null and not list.has(pending):
		list.append(pending)
	return list


func _rescan() -> void:
	sheet = Sheet.NONE
	if ar.backend == ARView.Backend.SCRIPTED:
		var scripted := ar.interface as ScriptedARInterface
		scripted.load_fixture(_fixture())
		scripted.advance_to(800000)
		_on_generation_changed(0)
	else:
		ar.reset()   # new session generation → _on_generation_changed clears everything
	_refresh_ui()


# ================================================================ hint / status

func _update_hint() -> void:
	if hint_label == null:
		return
	var text: String
	var dot: Color = UiKit.GOOD
	var state: int = ar.session_state
	if _calibrating:
		var seconds: int = ceili(maxf(0.0, _calibrate_at - Time.get_ticks_msec()) / 1000.0)
		text = "Hold your open hand in the circle so your skin fills it… %d" % seconds
		dot = UiKit.WARN
	elif Time.get_ticks_msec() < _toast_until:
		text = _toast_text
	else:
		match state:
			PocketAR.UNSUPPORTED:
				text = "This device does not support AR."
				dot = UiKit.DANGER
			PocketAR.CHECKING:
				text = "Checking AR support and camera permission…"
				dot = UiKit.WARN
			PocketAR.NEEDS_INSTALL:
				text = "Google Play Services for AR must be installed or updated."
				dot = UiKit.DANGER
			PocketAR.INSTALLING:
				text = "Finish installing Google Play Services for AR, then come back."
				dot = UiKit.WARN
			PocketAR.PERMISSION_DENIED:
				text = "Camera permission denied. Tap Retry or allow Camera in app settings."
				dot = UiKit.DANGER
			PocketAR.PAUSED:
				text = "AR paused. Return to the app to resume."
				dot = UiKit.WARN
			PocketAR.FAILED:
				text = "AR setup failed. Open Settings → Rescan room."
				dot = UiKit.DANGER
			PocketAR.TRACKING:
				text = _tracking_hint()
			_:
				text = "Starting the camera… move your phone slowly around a table or the floor."
				dot = UiKit.WARN
		match ar.tracking_reason:
			PocketAR.INSUFFICIENT_LIGHT:
				text += "\nToo dark: turn on a light."
				dot = UiKit.WARN
			PocketAR.EXCESSIVE_MOTION:
				text += "\nMoving too fast: slow down."
				dot = UiKit.WARN
			PocketAR.INSUFFICIENT_FEATURES:
				text += "\nPoint at a textured, non-shiny surface."
				dot = UiKit.WARN
	retry_button.visible = OS.get_name() == "Android" and state in [
		PocketAR.NEEDS_INSTALL, PocketAR.PERMISSION_DENIED, PocketAR.FAILED]
	hint_dot_style.bg_color = dot
	hint_dot_style.shadow_color = Color(dot, 0.7)
	if text == _hint_text:
		return
	_hint_text = text
	hint_label.text = text
	# Shrink the pill to the text, but wrap long text at the panel width.
	var font: Font = hint_label.get_theme_font("font")
	var font_size: int = hint_label.get_theme_font_size("font_size")
	var width: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	hint_label.custom_minimum_size.x = minf(ceilf(width) + 2.0, _hint_max_width())


func _tracking_hint() -> String:
	if pending != null:
		var what: String = pending.display_name()
		if _preview_blocked != null and _preview_kind != SurfaceLocator.Kind.NONE:
			return "No room here: it would go inside %s. Aim at a free spot or make it smaller." % _preview_blocked.display_name()
		match _preview_kind:
			SurfaceLocator.Kind.SURFACE:
				return "Surface found. Tap Place, or tap where you want %s." % what
			SurfaceLocator.Kind.EXTENDED:
				return "Estimated surface (amber). Tap Place, or scan a bit more for a precise fit."
			SurfaceLocator.Kind.AIR:
				if locator.planes.is_empty():
					return "Looking for a surface… move the phone slowly. You can also place %s in mid-air." % what
				return "Aim at a detected surface (dots), or place %s in mid-air." % what
		return "Move your phone slowly…"
	if selected != null:
		return "Drag to move · pinch to resize · twist or drag aside to rotate"
	if placements.is_empty():
		if locator.planes.is_empty():
			return "Scanning… point at a table or the floor. Tap Add when you're ready."
		return "Surface found. Tap Add to place a planet or the whole Solar System."
	return "Tap an object to select it, or Add another (%d/%d)." % [placements.size(), MAX_OBJECTS]


func _toast(text: String) -> void:
	_toast_text = text
	_toast_until = Time.get_ticks_msec() + 2600
	_update_hint()


# ================================================================ UI

func _compute_scale(view: Vector2) -> float:
	if _forced_scale > 0.0:
		return _forced_scale
	var scale: float
	if OS.has_feature("mobile"):
		scale = DisplayServer.screen_get_dpi() / 160.0   # Android "dp"
	else:
		scale = minf(view.x, view.y) / 720.0
	# Make sure the HUD still fits on the short side of the screen.
	scale = clampf(minf(scale, minf(view.x, view.y) / 340.0), 0.75, 4.0)
	# The user's UI size on top. Larger sizes may use more of the screen (down to ~280 dp wide).
	var short_side: float = minf(view.x, view.y)
	return clampf(scale * UI_SCALES[ui_scale_index], 0.6, maxf(scale, short_side / 280.0))


func _hint_max_width() -> float:
	var view: Vector2 = get_viewport_rect().size
	return minf(view.x - 64.0 * s, 560.0 * s)


func _panel_width(max_dp: float) -> float:
	var view: Vector2 = get_viewport_rect().size
	return minf(view.x - 24.0 * s, max_dp * s)


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild_ui.call_deferred()


func _rebuild_ui() -> void:
	_rebuild_queued = false
	if ui != null:
		ui.queue_free()
		ui = null
	_build_ui()
	_refresh_ui()


func _build_ui() -> void:
	var view: Vector2 = get_viewport_rect().size
	s = _compute_scale(view)
	_blocks.clear()
	speed_buttons.clear()
	ui_scale_buttons.clear()
	_hint_text = ""
	_card_key = ""
	_pending_key = -2
	_landscape = view.x >= 700.0 * s and view.x > view.y * 1.25

	ui = Control.new()
	ui.name = "UI"
	ui.theme = UiKit.make_theme(s)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ar.hud.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_vignette()
	calibration_guide = Control.new()
	calibration_guide.name = "CalibrationGuide"
	calibration_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calibration_guide.draw.connect(_draw_calibration_guide)
	ui.add_child(calibration_guide)
	calibration_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var mobile: bool = OS.has_feature("mobile")
	margin.add_theme_constant_override("margin_left", int(12 * s + (maxf(0.0, safe.position.x) if mobile else 0.0)))
	margin.add_theme_constant_override("margin_right", int(12 * s + (maxf(0.0, screen.x - safe.end.x) if mobile else 0.0)))
	margin.add_theme_constant_override("margin_top", int(12 * s + (maxf(0.0, safe.position.y) if mobile else 0.0)))
	margin.add_theme_constant_override("margin_bottom", int(14 * s + (maxf(0.0, screen.y - safe.end.y) if mobile else 0.0)))
	ui.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", int(10 * s))
	margin.add_child(column)

	column.add_child(_centered(_build_hint()))
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	catalog_panel = _build_catalog(view)
	column.add_child(_docked(catalog_panel))
	settings_panel = _build_settings(view)
	column.add_child(_docked(settings_panel))
	card_panel = _build_card(view)
	column.add_child(_docked(card_panel))
	bar_idle = _build_idle_bar()
	column.add_child(_centered(bar_idle))
	size_pill = _build_size_pill()
	column.add_child(_centered(size_pill))
	bar_placing = _build_placing_bar()
	column.add_child(_centered(bar_placing))


## A faint deep-space tint at the top and bottom edges: frames the camera image and keeps the
## hint and the bar readable over bright rooms, without darkening the middle of the view.
func _add_vignette() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.8, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.03, 0.02, 0.1, 0.42), Color(0.03, 0.02, 0.1, 0.0),
		Color(0.04, 0.02, 0.12, 0.0), Color(0.04, 0.02, 0.12, 0.5)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 256
	var rect := TextureRect.new()
	rect.name = "Vignette"
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _centered(child: Control) -> CenterContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(child)
	# Hide the wrapper together with its child so it takes no space in the column.
	child.visibility_changed.connect(func() -> void: center.visible = child.visible)
	return center


## Sheets sit centred above the bar in portrait, and dock to the right edge in landscape so the
## object in the middle of the screen stays visible.
func _docked(child: Control) -> Control:
	if not _landscape:
		return _centered(child)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(child)
	child.visibility_changed.connect(func() -> void: row.visible = child.visible)
	return row


## Grow [param scroll] with [param content], but scroll once it would exceed [param max_height].
func _cap_height(scroll: ScrollContainer, content: Control, max_height: float) -> void:
	var fit := func() -> void:
		scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, max_height)
	content.minimum_size_changed.connect(fit)
	fit.call_deferred()


func _section(title: String) -> Label:
	var label := _label(title, "HeadingLabel")
	label.add_theme_constant_override("line_spacing", 0)
	return label


func _block(control: Control) -> Control:
	_blocks.append(control)
	return control


func _vbox(separation: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", int(separation * s))
	return box


func _hbox(separation: float) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", int(separation * s))
	return box


func _label(text: String, variation: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


func _sheet_header(title: String, on_close: Callable, icon_name: String = "") -> HBoxContainer:
	var head := _hbox(10)
	if icon_name != "":
		var badge := TextureRect.new()
		badge.texture = UiKit.icon(icon_name, 22 * s)
		badge.modulate = UiKit.ACCENT
		badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(badge)
	var label := _label(title, "TitleLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(label)
	var close := UiKit.button("", "close", "GhostButton", s)
	close.pressed.connect(on_close)
	head.add_child(close)
	return head


# --- hint pill (top)
func _build_hint() -> PanelContainer:
	hint_panel = PanelContainer.new()
	hint_panel.theme_type_variation = "HintPanel"
	_block(hint_panel)
	var row := _hbox(10)
	hint_panel.add_child(row)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(8, 8) * s
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_dot_style = StyleBoxFlat.new()
	hint_dot_style.set_corner_radius_all(int(4 * s) + 1)
	hint_dot_style.bg_color = UiKit.GOOD
	hint_dot_style.shadow_color = Color(UiKit.GOOD, 0.7)   # a little glowing star
	hint_dot_style.shadow_size = int(5 * s)
	hint_dot_style.anti_aliasing = true
	dot.add_theme_stylebox_override("panel", hint_dot_style)
	row.add_child(dot)
	hint_label = _label("", "")
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size", int(15 * s))
	hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint_label)
	retry_button = UiKit.button("Retry", "refresh", "PrimaryButton", s)
	retry_button.custom_minimum_size.y = 40 * s
	retry_button.visible = false
	retry_button.pressed.connect(func() -> void:
		if Engine.has_singleton("PocketARPlugin"):
			Engine.get_singleton("PocketARPlugin").requestSession())
	row.add_child(retry_button)
	return hint_panel


# --- bottom bars
func _build_idle_bar() -> PanelContainer:
	var bar := PanelContainer.new()
	bar.theme_type_variation = "BarPanel"
	_block(bar)
	var row := _hbox(8)
	bar.add_child(row)
	var settings := UiKit.button("", "sliders", "IconButton", s)
	settings.tooltip_text = "Settings"
	settings.pressed.connect(func() -> void:
		sheet = Sheet.SETTINGS
		_refresh_ui())
	row.add_child(settings)
	var add := UiKit.button("Add", "plus", "PrimaryButton", s)
	add.custom_minimum_size.x = 140 * s
	add.pressed.connect(func() -> void:
		sheet = Sheet.CATALOG
		_refresh_ui())
	row.add_child(add)
	# Time controls right on the bar: tap the chip to step through the speeds, or pause.
	speed_chip = UiKit.button(SPEED_NAMES[speed_index], "", "ChipButton", s)
	speed_chip.custom_minimum_size.x = 56 * s
	speed_chip.tooltip_text = "Time speed (tap to change)"
	speed_chip.pressed.connect(func() -> void:
		_set_speed((speed_index + 1) % SPEEDS.size())
		if paused:
			_set_paused(false)
		_toast("Time speed %s" % SPEED_NAMES[speed_index]))
	row.add_child(speed_chip)
	pause_button = UiKit.button("", "pause", "IconButton", s)
	pause_button.tooltip_text = "Pause / play"
	pause_button.pressed.connect(func() -> void: _set_paused(not paused))
	row.add_child(pause_button)
	return bar


func _build_placing_bar() -> PanelContainer:
	var bar := PanelContainer.new()
	bar.theme_type_variation = "BarPanel"
	_block(bar)
	var row := _hbox(8)
	bar.add_child(row)
	var cancel := UiKit.button("", "close", "IconButton", s)
	cancel.tooltip_text = "Cancel"
	cancel.pressed.connect(_cancel_place)
	row.add_child(cancel)
	# What is being placed, so it is clear what the tap will drop.
	placing_thumb_box = CenterContainer.new()
	placing_thumb_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placing_thumb_box.custom_minimum_size = Vector2(44, 48) * s
	row.add_child(placing_thumb_box)
	place_button = UiKit.button("Place here", "check", "PrimaryButton", s)
	place_button.custom_minimum_size.x = 180 * s
	place_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place_button.pressed.connect(func() -> void: _confirm_place(ar.size * 0.5))
	row.add_child(place_button)
	return bar


## While placing: shrink / grow the preview before dropping it.
func _build_size_pill() -> PanelContainer:
	var pill := PanelContainer.new()
	pill.theme_type_variation = "BarPanel"
	_block(pill)
	var row := _hbox(4)
	pill.add_child(row)
	var smaller := UiKit.button("", "minus", "GhostButton", s)
	smaller.tooltip_text = "Smaller"
	smaller.pressed.connect(func() -> void: _resize(pending, 1.0 / SIZE_STEP))
	row.add_child(smaller)
	placing_size_value = _label("Size 100%", "SmallLabel")
	placing_size_value.custom_minimum_size.x = 84 * s
	placing_size_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placing_size_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(placing_size_value)
	var bigger := UiKit.button("", "plus", "GhostButton", s)
	bigger.tooltip_text = "Bigger"
	bigger.pressed.connect(func() -> void: _resize(pending, SIZE_STEP))
	row.add_child(bigger)
	return pill


## Card row: − [slider] + 100 %. The slider works on log(scale), so every step feels the same.
func _build_size_row() -> HBoxContainer:
	var row := _hbox(4)
	var icon := TextureRect.new()
	icon.texture = UiKit.icon("resize", 20 * s)
	icon.modulate = UiKit.MUTED
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.tooltip_text = "Size"
	row.add_child(icon)
	var smaller := UiKit.button("", "minus", "GhostButton", s)
	smaller.tooltip_text = "Smaller"
	smaller.custom_minimum_size = Vector2(40, 40) * s
	smaller.pressed.connect(func() -> void: _resize(selected, 1.0 / SIZE_STEP))
	row.add_child(smaller)
	size_slider = HSlider.new()
	size_slider.min_value = log(Placement.MIN_SCALE)
	size_slider.max_value = log(Placement.MAX_SCALE)
	size_slider.step = 0.0
	size_slider.focus_mode = Control.FOCUS_NONE
	size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_slider.custom_minimum_size.y = 36 * s
	size_slider.value_changed.connect(func(value: float) -> void:
		if _size_syncing or selected == null:
			return
		_set_scale(selected, exp(value))
		_sync_size_ui())   # snaps the slider back if it would have grown into a neighbour
	row.add_child(size_slider)
	var bigger := UiKit.button("", "plus", "GhostButton", s)
	bigger.tooltip_text = "Bigger"
	bigger.custom_minimum_size = Vector2(40, 40) * s
	bigger.pressed.connect(func() -> void: _resize(selected, SIZE_STEP))
	row.add_child(bigger)
	size_value = _label("100%", "SmallLabel")
	size_value.custom_minimum_size.x = 48 * s
	size_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	size_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(size_value)
	return row


# --- catalog sheet
func _build_catalog(view: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var width: float = _panel_width(560 if _landscape else 640)
	panel.custom_minimum_size.x = width
	_block(panel)
	var box := _vbox(10)
	panel.add_child(box)
	box.add_child(_sheet_header("Add to your space", func() -> void:
		sheet = Sheet.NONE
		_refresh_ui(), "sparkle"))
	var sub := _label("Pick one, then aim at a table or the floor.", "MutedLabel")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)

	var inner: float = width - 32.0 * s
	var columns: int = clampi(int(inner / (98.0 * s)), 3, 6)
	var tile_h: float = 112.0 * s
	var gap: float = 8.0 * s
	var choices: Array[int] = [VIEW_ALL]
	for i in PlanetData.BODIES.size():
		choices.append(i)
	var rows: int = ceili(float(choices.size()) / columns)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cap: float = view.y - 230.0 * s
	if not _landscape:
		cap = minf(cap, view.y * 0.6)
	scroll.custom_minimum_size.y = minf(rows * tile_h + (rows - 1) * gap + 2.0, maxf(tile_h, cap))
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	scroll.add_child(grid)
	for choice: int in choices:
		var tile := Button.new()
		tile.theme_type_variation = "TileButton"
		tile.focus_mode = Control.FOCUS_NONE
		tile.custom_minimum_size = Vector2(0, tile_h)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.clip_contents = true
		var tint: Color = Color(0.6, 0.48, 1.0) if choice == VIEW_ALL else PlanetData.BODIES[choice].color
		UiKit.tile_styles(tile, tint, s, 31 + choice * 17)
		var content := _vbox(2)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		tile.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var thumb_center := CenterContainer.new()
		thumb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_center.add_child(PlanetThumb.new(choice, 62 * s, true))
		content.add_child(thumb_center)
		var name_label := _label(_view_name(choice), "SmallLabel")
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		content.add_child(name_label)
		var tag := _label(_catalog_tag(choice), "TinyLabel")
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		content.add_child(tag)
		tile.pressed.connect(func() -> void: _begin_add(choice))
		grid.add_child(tile)
	return panel


## One-line subtitle under a catalog tile: what it is, or how far from the Sun.
func _catalog_tag(choice: int) -> String:
	if choice == VIEW_ALL:
		return "Sun + 8 planets"
	var data: Dictionary = PlanetData.BODIES[choice]
	if data.get("emissive", false):
		return "Our star"
	var distance: String = String(data.facts.get("Distance from Sun", ""))
	var open: int = distance.find("(")
	return distance.substr(open + 1, distance.find(")") - open - 1) if open >= 0 else "Planet"


# --- settings sheet
func _build_settings(view: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var width: float = _panel_width(440)
	panel.custom_minimum_size.x = width
	_block(panel)
	var outer := _vbox(8)
	panel.add_child(outer)
	outer.add_child(_sheet_header("Settings", func() -> void:
		sheet = Sheet.NONE
		_refresh_ui(), "sliders"))
	# The body scrolls when the screen is short (e.g. a phone held sideways).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box := _vbox(4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	# Room left after the margins, hint, sheet header and the Rescan / Remove row.
	_cap_height(scroll, box, maxf(100.0 * s, view.y - 240.0 * s))

	orbits_toggle = _toggle("Orbits & axes", "orbit", _set_orbits)
	labels_toggle = _toggle("Name labels", "tag", _set_labels)
	surfaces_toggle = _toggle("Always show detected surfaces", "grid", func(on: bool) -> void: always_show_surfaces = on)
	occlusion_toggle = _toggle("Real surfaces hide planets", "layers", func(on: bool) -> void: occluder.visible = on)
	shadows_toggle = _toggle("Shadows on real surfaces", "shadow", _set_shadows)
	hand_toggle = _toggle("Your hand hides planets", "hand", func(on: bool) -> void: hand.visible = on)
	box.add_child(_section("VIEW"))
	for toggle: CheckButton in [orbits_toggle, labels_toggle, surfaces_toggle]:
		box.add_child(toggle)
	box.add_child(HSeparator.new())
	box.add_child(_section("REALISM"))
	for toggle: CheckButton in [occlusion_toggle, shadows_toggle, hand_toggle]:
		box.add_child(toggle)
	# Hand occlusion finds the hand by its colour: calibrating to the user's skin and light makes it
	# much more reliable. ↺ goes back to the built-in typical skin colour.
	var calibrate_row := _hbox(6)
	calibrate_button = UiKit.button("Calibrate to my hand", "hand", "RowButton", s)
	calibrate_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	calibrate_button.custom_minimum_size.y = 44 * s
	calibrate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	calibrate_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	calibrate_button.pressed.connect(_begin_calibration)
	calibrate_row.add_child(calibrate_button)
	calibrate_reset = UiKit.button("", "reset", "GhostButton", s)
	calibrate_reset.tooltip_text = "Use a typical skin colour"
	calibrate_reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	calibrate_reset.pressed.connect(_reset_calibration)
	calibrate_row.add_child(calibrate_reset)
	box.add_child(calibrate_row)

	box.add_child(HSeparator.new())
	box.add_child(_section("TIME SPEED"))
	var speeds := _hbox(6)
	var group := ButtonGroup.new()
	for i in SPEEDS.size():
		var b := Button.new()
		b.text = SPEED_NAMES[i]
		b.theme_type_variation = "SegmentButton"
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42 * s
		b.pressed.connect(func() -> void: _set_speed(i))
		speeds.add_child(b)
		speed_buttons.append(b)
	box.add_child(speeds)

	box.add_child(HSeparator.new())
	box.add_child(_section("UI SIZE"))
	var sizes := _hbox(6)
	var size_group := ButtonGroup.new()
	for i in UI_SCALES.size():
		var b := Button.new()
		b.text = UI_SCALE_NAMES[i]
		b.theme_type_variation = "SegmentButton"
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_group = size_group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42 * s
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(func() -> void: _set_ui_scale(i))
		sizes.add_child(b)
		ui_scale_buttons.append(b)
	box.add_child(sizes)

	box.add_child(HSeparator.new())
	# Surface tips: folded away until needed.
	tips_button = UiKit.button("Trouble finding surfaces?", "help", "RowButton", s)
	tips_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tips_button.custom_minimum_size.y = 44 * s
	tips_button.toggle_mode = true
	box.add_child(tips_button)
	tips_label = _label(SURFACE_TIPS, "MutedLabel")
	tips_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tips_label.custom_minimum_size.x = width - 48.0 * s
	tips_label.visible = false
	box.add_child(tips_label)
	tips_button.toggled.connect(func(on: bool) -> void:
		tips_label.visible = on
		tips_button.icon = UiKit.icon("chevron_up" if on else "help", 22 * s))

	var actions := _hbox(8)
	var rescan := UiKit.button("Rescan room", "refresh", "", s)
	rescan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rescan.pressed.connect(_rescan)
	actions.add_child(rescan)
	var clear := UiKit.button("Remove all", "trash", "DangerButton", s)
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.pressed.connect(func() -> void:
		var count: int = placements.size()
		_clear_all()
		sheet = Sheet.NONE
		_refresh_ui()
		if count > 0:
			_toast("Removed all objects."))
	actions.add_child(clear)
	var actions_margin := MarginContainer.new()
	actions_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions_margin.add_theme_constant_override("margin_top", int(6 * s))
	actions_margin.add_child(actions)
	outer.add_child(actions_margin)   # always visible, below the scrolling part
	return panel


func _toggle(text: String, icon_name: String, on_toggled: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.icon = UiKit.icon(icon_name, 20 * s)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.custom_minimum_size.y = 44 * s
	toggle.toggled.connect(on_toggled)
	return toggle


# --- selection card
func _build_card(view: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	var width: float = _panel_width(480)
	panel.custom_minimum_size.x = width
	_block(panel)
	var box := _vbox(10)
	panel.add_child(box)

	var head := _hbox(10)
	box.add_child(head)
	card_thumb_box = CenterContainer.new()
	card_thumb_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_thumb_box.custom_minimum_size = Vector2(56, 56) * s
	head.add_child(card_thumb_box)
	var titles := _vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(titles)
	card_title = _label("", "TitleLabel")
	card_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(card_title)
	card_subtitle = _label("", "MutedLabel")
	card_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(card_subtitle)
	# Inside a Solar System: step to the previous / next body without hunting for it on screen.
	prev_button = UiKit.button("", "chevron_left", "GhostButton", s)
	prev_button.tooltip_text = "Previous body"
	prev_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_button.pressed.connect(func() -> void: _step_body(-1))
	head.add_child(prev_button)
	next_button = UiKit.button("", "chevron_right", "GhostButton", s)
	next_button.tooltip_text = "Next body"
	next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_button.pressed.connect(func() -> void: _step_body(1))
	head.add_child(next_button)
	var close := UiKit.button("", "close", "GhostButton", s)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: _select(null))
	head.add_child(close)

	# Facts (collapsible; scrolls if the screen is short)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_facts_max_height = maxf(90.0 * s, minf(view.y * (0.62 if _landscape else 0.42), view.y - 280.0 * s))
	facts_box = scroll
	box.add_child(scroll)
	var facts := _vbox(10)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(facts)
	_cap_height(scroll, facts, _facts_max_height)
	facts_grid = GridContainer.new()
	var inner: float = width - 32.0 * s
	facts_grid.columns = 3 if inner >= 400.0 * s else 2
	facts_grid.add_theme_constant_override("h_separation", int(6 * s))
	facts_grid.add_theme_constant_override("v_separation", int(6 * s))
	facts.add_child(facts_grid)
	facts_blurb = _label("", "")
	facts_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts_blurb.add_theme_color_override("font_color", Color(0.86, 0.86, 0.98))
	facts_blurb.add_theme_font_size_override("font_size", int(15 * s))
	facts_blurb.custom_minimum_size.x = width - 48.0 * s
	facts.add_child(facts_blurb)

	box.add_child(_build_size_row())

	# Actions: icon above a short caption, so nothing gets cut off on narrow phones.
	var actions := _hbox(6)
	box.add_child(actions)
	facts_button = UiKit.tool_button("Facts", "info", "ToolToggleButton", s)
	facts_button.toggle_mode = true
	facts_button.toggled.connect(func(on: bool) -> void:
		facts_open = on
		_refresh_ui())
	actions.add_child(facts_button)
	var move := UiKit.tool_button("Move", "move", "ToolButton", s)
	move.pressed.connect(func() -> void: _begin_move(selected))
	actions.add_child(move)
	var copy := UiKit.tool_button("Copy", "copy", "ToolButton", s)
	copy.tooltip_text = "Place another one"
	copy.pressed.connect(func() -> void:
		if selected != null:
			_begin_add(selected.view_index, selected))
	actions.add_child(copy)
	var reset := UiKit.tool_button("Reset", "reset", "ToolButton", s)
	reset.tooltip_text = "Back to the original size and rotation"
	reset.pressed.connect(func() -> void:
		if selected != null:
			selected.yaw = 0.0
			_set_scale(selected, Placement.DEFAULT_SCALE)
			_sync_size_ui()
			if selected.scale == Placement.DEFAULT_SCALE:
				_toast("Size and rotation reset."))
	actions.add_child(reset)
	var delete := UiKit.tool_button("Delete", "trash", "ToolDangerButton", s)
	delete.pressed.connect(func() -> void: _delete(selected))
	actions.add_child(delete)
	return panel


## Show the previous / next body of the selected Solar System in the card. The cycle includes the
## system overview (body -1) between Neptune and the Sun.
func _step_body(step: int) -> void:
	if selected == null or selected.view_index != VIEW_ALL:
		return
	var count: int = PlanetData.BODIES.size() + 1
	_select(selected, posmod(focus_body + 1 + step, count) - 1, facts_open)


func _refresh_ui() -> void:
	if ui == null:
		return
	var placing: bool = pending != null
	catalog_panel.visible = not placing and sheet == Sheet.CATALOG
	settings_panel.visible = not placing and sheet == Sheet.SETTINGS
	card_panel.visible = not placing and sheet == Sheet.NONE and selected != null
	bar_idle.visible = not placing and sheet == Sheet.NONE and selected == null
	bar_placing.visible = placing
	size_pill.visible = placing
	for i in ui_scale_buttons.size():
		ui_scale_buttons[i].set_pressed_no_signal(i == ui_scale_index)
	_sync_size_ui()
	pause_button.icon = UiKit.icon("play" if paused else "pause", 22 * s)
	speed_chip.text = SPEED_NAMES[speed_index]
	speed_chip.modulate.a = 0.45 if paused else 1.0
	if placing:
		place_button.text = "Place %s" % pending.display_name()
		if _pending_key != pending.view_index:
			_pending_key = pending.view_index
			for child: Node in placing_thumb_box.get_children():
				child.queue_free()
			placing_thumb_box.add_child(PlanetThumb.new(pending.view_index, 44 * s, true))
	orbits_toggle.set_pressed_no_signal(show_orbits)
	labels_toggle.set_pressed_no_signal(show_labels)
	occlusion_toggle.set_pressed_no_signal(occluder.visible)
	hand_toggle.set_pressed_no_signal(hand.visible)
	calibrate_button.text = "Recalibrate my hand" if _hand_calibrated else "Calibrate to my hand"
	calibrate_reset.visible = _hand_calibrated
	calibration_guide.visible = _calibrating
	shadows_toggle.set_pressed_no_signal(show_shadows)
	surfaces_toggle.set_pressed_no_signal(always_show_surfaces)
	for i in speed_buttons.size():
		speed_buttons[i].set_pressed_no_signal(i == speed_index)
	if card_panel.visible:
		_fill_card()
	_update_hint()


func _fill_card() -> void:
	var p: Placement = selected
	var body: int = focus_body
	var key: String = "%d/%d" % [p.get_instance_id(), body]
	if key != _card_key:
		_card_key = key
		for child: Node in card_thumb_box.get_children():
			child.queue_free()
		card_thumb_box.add_child(PlanetThumb.new(body, 56 * s, true))
		var facts: Dictionary
		if body < 0:
			card_title.text = "Solar System"
			card_subtitle.text = "The Sun and 8 planets"
			facts = SYSTEM_FACTS
			facts_blurb.text = SYSTEM_BLURB
		else:
			var data: Dictionary = PlanetData.BODIES[body]
			card_title.text = data.name
			var kind: String = "Star" if data.get("emissive", false) else "Planet"
			if p.view_index == VIEW_ALL:
				card_subtitle.text = "%s · in the Solar System" % kind
			else:
				card_subtitle.text = kind + (" · with the Moon" if data.get("moon", false) else "")
			facts = data.facts
			facts_blurb.text = data.blurb
		for child: Node in facts_grid.get_children():
			child.queue_free()
		# Each fact is a small tile: an uppercase key over its value.
		var columns: int = facts_grid.columns
		var tile_w: float = (card_panel.custom_minimum_size.x - 32.0 * s - (columns - 1) * 6.0 * s) / columns - 22.0 * s
		for k: String in facts:
			var tile := PanelContainer.new()
			tile.theme_type_variation = "FactPanel"
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cell := _vbox(1)
			tile.add_child(cell)
			var key_label := _label(String(FACT_KEYS.get(k, k)).to_upper(), "FactKeyLabel")
			key_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			key_label.custom_minimum_size.x = tile_w
			cell.add_child(key_label)
			var value_label := _label(String(facts[k]), "FactValueLabel")
			value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			value_label.custom_minimum_size.x = tile_w
			cell.add_child(value_label)
			facts_grid.add_child(tile)
	var in_system: bool = p.view_index == VIEW_ALL
	prev_button.visible = in_system
	next_button.visible = in_system
	facts_box.visible = facts_open
	facts_button.set_pressed_no_signal(facts_open)
	facts_button.icon = UiKit.icon("chevron_down" if facts_open else "info", 22 * s)


func _view_name(index: int) -> String:
	return "Solar System" if index == VIEW_ALL else String(PlanetData.BODIES[index].name)


func _index_of(view_name: String) -> int:
	for i in PlanetData.BODIES.size():
		if String(PlanetData.BODIES[i].name).to_lower() == view_name.to_lower():
			return i
	return VIEW_ALL


# ================================================================ desktop demo (screenshots)

func _fixture() -> String:
	return DEMO_FIXTURE if _demo != "" else FIXTURE


func _desk_point(world: Vector3) -> Vector2:
	var point: Vector2 = ar.world_to_screen(world)
	return ar.size * 0.5 if point == Vector2.INF else point


## --demo=catalog|settings|placing|place|info|multi|collide|calibrate|hand|hand_off  (+ --view=Earth, --shot=path.png to save and quit)
func _run_demo() -> void:
	await get_tree().create_timer(0.6).timeout
	match _demo:
		"catalog":
			sheet = Sheet.CATALOG
			_refresh_ui()
		"settings":
			sheet = Sheet.SETTINGS
			_refresh_ui()
		"placing":
			_begin_add(_demo_view)
		"air":
			_begin_add(_demo_view)
			await get_tree().create_timer(0.3).timeout
			_confirm_place(Vector2(ar.size.x * 0.5, ar.size.y * 0.12))   # above the desk: mid-air
		"place":
			_begin_add(_demo_view)
			await get_tree().create_timer(0.3).timeout
			_confirm_place(_desk_point(Vector3.ZERO))
		"under", "under_off":   # occlusion check: an object pushed below the desk must be hidden by it (label too)
			occluder.visible = _demo == "under"   # "under_off" shows what it would look like without
			_begin_add(_demo_view)
			await get_tree().create_timer(0.3).timeout
			_confirm_place(_desk_point(Vector3.ZERO))
			_select(null)
			placements[0].rig.global_position.y -= 0.35
		"info":
			_begin_add(VIEW_ALL)
			await get_tree().create_timer(0.3).timeout
			_confirm_place(_desk_point(Vector3.ZERO))
			await get_tree().create_timer(0.3).timeout
			_select(placements[0], 5, true)   # Jupiter
		"multi":
			var spots: Array = [[3, Vector3(-0.32, 0, 0.05)], [6, Vector3(0.05, 0, -0.1)], [4, Vector3(0.36, 0, 0.1)]]
			for spot: Array in spots:
				_begin_add(spot[0])
				await get_tree().create_timer(0.25).timeout
				pending.scale = 0.32
				pending.apply_transform()
				_confirm_place(_desk_point(spot[1]))
			_select(placements[1], 6, false)
		"calibrate":   # the hand calibration circle, mid-countdown
			_begin_calibration()
		"collide":   # two objects dropped on the same spot: the second must end up beside the first
			for body: int in [3, 4]:
				_begin_add(body)
				await get_tree().create_timer(0.3).timeout
				_confirm_place(_desk_point(Vector3.ZERO))
			_select(placements[1], 4, false)
		"hand", "hand_off":   # hand occlusion pipeline check: one colour of the desk image acts as "skin"
			_begin_add(_demo_view)
			await get_tree().create_timer(0.3).timeout
			_confirm_place(_desk_point(Vector3.ZERO))
			_select(null)
			await get_tree().create_timer(0.3).timeout
			hand.visible = _demo == "hand"
			# Below and left of the object, inside one colour bar of the recorded desk image: with
			# "hand" the object is cut away wherever it lies over that colour (pretend it's a hand).
			var desk: Dictionary = await hand.sample_region(ar.size * Vector2(0.44, 0.85), 20.0 * s)
			hand.clear_backgrounds()   # placing learned the desk as background; forget it for this test
			if not desk.is_empty():
				hand.set_skin(desk.chroma, true)
				print("hand demo: desk luma %.3f chroma %s" % [desk.luma, desk.chroma * 255.0])
			else:
				print("hand demo: no camera sample")
	if _shot_path != "":
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot_path)
		get_tree().quit()
