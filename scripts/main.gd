extends Control
## Planets AR – entry point.
##
## Flow:  start AR session → detect horizontal planes → user taps a plane → hit test →
##        create an anchor on that plane → attach the content to the anchor →
##        every frame ARCore refines the anchor pose and the planets stay "glued" to the table.
##
## Views:     "All" = whole Solar System (SolarSystem) · or one body on its own (PlanetView),
##            chosen with the View button. The choice is remembered between launches.
## Gestures:  tap plane = place (or move, after pressing Move) · tap planet = facts ·
##            1-finger drag = rotate · 2-finger pinch = resize / twist = rotate.
## Desktop:   runs a recorded table scene (ScriptedARInterface) so it can be tested without a phone.
##            Click = tap, mouse wheel = resize.

const FIXTURE: String = "res://fixtures/table.jsonl"          # PocketAR's recorded table
const DEMO_FIXTURE: String = "res://fixtures/demo_desk.jsonl"  # phone held above a desk (screenshots)
const SETTINGS_PATH: String = "user://settings.cfg"            # remembers the chosen view
const SPEEDS: Array[float] = [1.0, 4.0, 16.0, 0.25]
const DEFAULT_SCALE: float = 0.5   # whole system ≈ 0.9 m wide
const MIN_SCALE: float = 0.12
const MAX_SCALE: float = 3.0
const TAP_MAX_MS: int = 350
const ACCENT: Color = Color(0.3, 0.95, 1.0)
const VIEW_ALL: int = -1           # view_index value for the whole Solar System

var ar: ARView
var planes: ARPlaneVisualizer
var content: ARContent             # SolarSystem or PlanetView – whatever is being shown
var view_index: int = VIEW_ALL     # VIEW_ALL or an index into PlanetData.BODIES
var anchor: ARAnchorTracker        # tracked physical location (owned by ARCore)
var anchor_node: XRAnchor3D        # scene node that follows the anchor every frame
var fallback_root: Node3D          # used only if anchor creation is refused
var parking: Node3D                # hidden parent while the system is not placed

var user_scale: float = DEFAULT_SCALE
var user_yaw: float = 0.0
var speed_index: int = 0
var placing: bool = true           # next plane tap places the system
var ui_scale: float = 1.0
var _base_local: Transform3D = Transform3D.IDENTITY

# touch tracking
var _touches: Dictionary = {}      # finger index -> view-local position
var _tap_pos: Vector2
var _tap_time: int = 0
var _tap_valid: bool = false
var _pinch_dist: float = 0.0
var _pinch_angle: float = 0.0
var _pinch_scale: float = DEFAULT_SCALE
var _pinch_yaw: float = 0.0

# UI
var status_label: Label
var retry_button: Button
var move_button: Button
var pause_button: Button
var speed_button: Button
var orbits_button: Button
var labels_button: Button
var planes_button: Button
var info_panel: PanelContainer
var info_title: Label
var info_grid: GridContainer
var info_blurb: Label
var view_button: Button
var view_panel: PanelContainer
var _toast_until: int = 0
var _ui_blocks: Array[Control] = []   # HUD areas that swallow touches

var _demo: String = ""             # desktop screenshot mode: --demo=planes|place|info


func _ready() -> void:
	view_index = _load_view()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			_demo = arg.get_slice("=", 1)
		elif arg.begins_with("--view="):   # e.g. --view=Earth (desktop testing)
			view_index = _index_of(arg.get_slice("=", 1))
	_start_ar()
	if _demo != "":
		_run_demo.call_deferred()


# ================================================================ AR session

func _start_ar() -> void:
	ar = preload("res://addons/pocketar/ar_view.tscn").instantiate() as ARView
	# Only horizontal surfaces (tables, floors) make sense for a solar system.
	ar.plane_finding_mode = PocketAR.PLANE_FINDING_HORIZONTAL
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

	# Lighting environment for virtual objects. A little ambient light keeps night sides visible.
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.75)
	env.ambient_light_energy = 0.3
	ar.environment = env
	ar.composition = ARView.Composition.IN_SCENE
	ar.handle_presses = false      # we do our own gesture handling below
	ar.session_state_changed.connect(_update_status)
	ar.tracking_reason_changed.connect(_update_status)
	ar.session_generation_changed.connect(_on_generation_changed)
	add_child(ar)
	ar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ar.camera.near = 0.02

	parking = Node3D.new()
	parking.name = "Parking"
	parking.visible = false
	ar.scene_root.add_child(parking)

	planes = ARPlaneVisualizer.new()
	planes.ar_view = ar
	ar.scene_root.add_child(planes)

	_build_ui()
	_set_view(view_index)
	_update_status()


func _is_placed() -> bool:
	return content != null and content.get_parent() != parking


# ================================================================ views

## Swap the displayed content (whole system or one body). If something is already placed,
## the new content takes its place on the same anchor.
func _set_view(index: int) -> void:
	view_index = index
	var parent: Node = parking
	var old_paused: bool = false
	if content != null:
		parent = content.get_parent()
		old_paused = content.paused
		content.queue_free()
	if index == VIEW_ALL:
		content = SolarSystem.new()
	else:
		content = PlanetView.new(index)
	content.name = "Content"
	content.time_scale = SPEEDS[speed_index]
	content.paused = old_paused
	parent.add_child(content)       # _ready() builds the meshes now
	content.body_selected.connect(_on_body_selected)
	# Less fill light for a single body so the day/night terminator (and Earth's city lights) read clearly.
	ar.environment.ambient_light_energy = 0.3 if index == VIEW_ALL else 0.08
	content.set_orbits_visible(orbits_button.button_pressed)
	content.set_labels_visible(labels_button.button_pressed)
	if _is_placed():
		_apply_user_transform()
	info_panel.hide()
	view_button.text = "View: " + _view_name(index)
	_save_view()
	_update_status()


func _view_name(index: int) -> String:
	return "All" if index == VIEW_ALL else String(PlanetData.BODIES[index].name)


func _index_of(view_name: String) -> int:
	for i in PlanetData.BODIES.size():
		if String(PlanetData.BODIES[i].name).to_lower() == view_name.to_lower():
			return i
	return VIEW_ALL


func _load_view() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return VIEW_ALL
	return _index_of(String(cfg.get_value("view", "body", "All")))


func _save_view() -> void:
	if _demo != "":
		return   # desktop screenshot runs must not change the saved choice
	var cfg := ConfigFile.new()
	cfg.set_value("view", "body", _view_name(view_index))
	cfg.save(SETTINGS_PATH)


## Place (or move) the solar system on the plane that was hit.
func _place(hit: ARRaycastHit) -> void:
	_release_anchor()
	# 1. Ask ARCore for an anchor attached to the detected plane.
	anchor = ar.create_anchor_from_hit(hit)
	if anchor != null:
		# 2. A stock XRAnchor3D node follows the anchor pose every frame.
		anchor_node = ar.add_anchor_node(anchor)
	var parent: Node3D
	if anchor_node != null:
		anchor_node.tracking_changed.connect(_on_anchor_tracking)
		parent = anchor_node
		# Content local transform = anchor⁻¹ · desired world pose (here: the hit pose).
		_base_local = anchor.transform.affine_inverse() * hit.pose
	else:
		# Anchor refused (e.g. tracking just dropped) – fall back to a static world pose.
		if anchor != null:
			ar.remove_anchor(anchor)
			anchor = null
		fallback_root = Node3D.new()
		ar.scene_root.add_child(fallback_root)
		fallback_root.global_transform = hit.pose
		parent = fallback_root
		_base_local = Transform3D.IDENTITY
	content.reparent(parent, false)
	_apply_user_transform()
	content.visible = true
	placing = false
	planes.visible = false
	planes_button.set_pressed_no_signal(false)
	_update_status()


func _release_anchor() -> void:
	if content.get_parent() != parking:
		content.reparent(parking, false)
	if anchor != null:
		ar.remove_anchor(anchor)
		anchor = null
	if anchor_node != null:
		anchor_node.queue_free()
		anchor_node = null
	if fallback_root != null:
		fallback_root.queue_free()
		fallback_root = null


func _apply_user_transform() -> void:
	# anchor space → raise above the surface → yaw → uniform scale
	var basis := Basis(Vector3.UP, user_yaw).scaled(Vector3.ONE * user_scale)
	content.transform = _base_local * Transform3D(basis, Vector3(0.0, content.get_lift() * user_scale, 0.0))


func _on_anchor_tracking(tracking: bool) -> void:
	# Hide content while ARCore cannot vouch for the anchor pose.
	content.visible = tracking or anchor_node == null


func _on_generation_changed(_generation: int) -> void:
	# A session reset invalidates all anchors and planes – start over.
	if content == null:
		return
	_release_anchor()
	content.select(-1)
	placing = true
	planes.visible = true
	if planes_button != null:
		planes_button.set_pressed_no_signal(true)
	_update_status()


# ================================================================ input

func _on_tap(point: Vector2) -> void:
	if _is_placed():
		# Tapping a planet? Cast a ray from the camera through the touch point.
		var ray: Dictionary = ar.screen_to_ray(point)
		if not ray.is_empty():
			var index: int = content.pick(ray.origin, ray.direction)
			if index >= 0:
				content.select(index)
				return
	if not placing:
		content.select(-1)
		return
	# Hit test against detected horizontal planes (upward-facing only).
	var hits: Array[ARRaycastHit] = ar.raycast(point, PocketAR.ALIGNMENT_MASK_HORIZONTAL_UPWARD)
	if hits.is_empty():
		_toast("No surface there yet. Move the phone slowly over a table or the floor.")
		return
	_place(hits[0])


func _unhandled_input(event: InputEvent) -> void:
	if ar == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var p: Vector2 = ar.view_point(touch.position)
		if touch.pressed and _over_ui(touch.position):
			return   # the HUD owns this finger
		if not touch.pressed and not _touches.has(touch.index):
			return
		if touch.pressed:
			_touches[touch.index] = p
			if _touches.size() == 1:
				_tap_pos = p
				_tap_time = Time.get_ticks_msec()
				_tap_valid = true
			else:
				_tap_valid = false
				_begin_pinch()
		else:
			_touches.erase(touch.index)
			if _touches.size() == 1:
				_tap_valid = false
			if _touches.is_empty() and _tap_valid and Time.get_ticks_msec() - _tap_time < TAP_MAX_MS:
				_on_tap(p)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touches.has(drag.index):
			return
		var p: Vector2 = ar.view_point(drag.position)
		_touches[drag.index] = p
		if _touches.size() >= 2:
			_update_pinch()
		elif p.distance_to(_tap_pos) > 24.0 * ui_scale:
			_tap_valid = false
			if _is_placed():
				user_yaw += drag.relative.x * 0.008
				_apply_user_transform()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if not mb.pressed or _over_ui(mb.position):
			return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_on_tap(ar.view_point(mb.position))
			MOUSE_BUTTON_WHEEL_UP:
				_set_scale(user_scale * 1.1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_set_scale(user_scale / 1.1)
		get_viewport().set_input_as_handled()


func _over_ui(viewport_point: Vector2) -> bool:
	for block: Control in _ui_blocks:
		if block.is_visible_in_tree() and block.get_global_rect().has_point(viewport_point):
			return true
	return false


func _begin_pinch() -> void:
	var pts: Array = _touches.values()
	_pinch_dist = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1]))
	_pinch_angle = ((pts[1] as Vector2) - (pts[0] as Vector2)).angle()
	_pinch_scale = user_scale
	_pinch_yaw = user_yaw


func _update_pinch() -> void:
	if not _is_placed():
		return
	var pts: Array = _touches.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	user_yaw = _pinch_yaw - angle_difference(_pinch_angle, (b - a).angle())
	_set_scale(_pinch_scale * a.distance_to(b) / _pinch_dist)


func _set_scale(value: float) -> void:
	user_scale = clampf(value, MIN_SCALE, MAX_SCALE)
	if _is_placed():
		_apply_user_transform()


# ================================================================ status

func _update_status(_value: int = 0) -> void:
	if status_label == null:
		return
	if Time.get_ticks_msec() < _toast_until:
		return
	var message: String
	match ar.session_state:
		PocketAR.UNSUPPORTED: message = "This device does not support ARCore."
		PocketAR.CHECKING: message = "Checking AR support and camera permission..."
		PocketAR.NEEDS_INSTALL: message = "Google Play Services for AR must be installed or updated. Tap Retry."
		PocketAR.INSTALLING: message = "Finish installing Google Play Services for AR, then come back."
		PocketAR.PERMISSION_DENIED: message = "Camera permission denied. Tap Retry or allow Camera in app settings."
		PocketAR.PAUSED: message = "AR paused. Return to the app to resume."
		PocketAR.FAILED: message = "AR setup failed. Tap Reset."
		PocketAR.TRACKING:
			var thing: String = "the Solar System" if view_index == VIEW_ALL else _view_name(view_index)
			if placing and _is_placed():
				message = "Tap a surface to move %s there." % thing
			elif placing:
				message = "Surface found? Tap it to place %s." % thing
			elif view_index == VIEW_ALL:
				message = "Tap a planet for facts. Drag to rotate, pinch to resize."
			else:
				message = "Tap %s for facts. Drag to rotate, pinch to resize." % thing
		_:
			message = "Move your phone slowly to scan a table or the floor..."
	match ar.tracking_reason:
		PocketAR.INSUFFICIENT_LIGHT: message += "\nToo dark: turn on a light."
		PocketAR.EXCESSIVE_MOTION: message += "\nMoving too fast: slow down."
		PocketAR.INSUFFICIENT_FEATURES: message += "\nPoint at a textured surface."
	if ar.backend == ARView.Backend.SCRIPTED and ar.session_state == PocketAR.TRACKING:
		message = "Desktop simulation (recorded table). " + message
	status_label.text = message
	retry_button.visible = OS.get_name() == "Android" and ar.session_state in [
		PocketAR.NEEDS_INSTALL, PocketAR.PERMISSION_DENIED, PocketAR.FAILED]


func _toast(text: String) -> void:
	status_label.text = text
	_toast_until = Time.get_ticks_msec() + 2500
	get_tree().create_timer(2.6).timeout.connect(_update_status)


# ================================================================ UI

func _build_ui() -> void:
	var view: Vector2 = get_viewport_rect().size
	ui_scale = clampf(minf(view.x, view.y) / 720.0, 0.8, 3.0)
	var s: float = ui_scale

	var root := MarginContainer.new()
	root.name = "UI"
	root.theme = _make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var top_inset: float = maxf(0.0, safe.position.y) if OS.has_feature("mobile") else 0.0
	var bottom_inset: float = maxf(0.0, screen.y - safe.end.y) if OS.has_feature("mobile") else 0.0
	root.add_theme_constant_override("margin_left", int(14 * s))
	root.add_theme_constant_override("margin_right", int(14 * s))
	root.add_theme_constant_override("margin_top", int(14 * s + top_inset))
	root.add_theme_constant_override("margin_bottom", int(14 * s + bottom_inset))
	ar.hud.add_child(root)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(column)

	# --- top status bar
	var top := PanelContainer.new()
	column.add_child(top)
	var top_box := HBoxContainer.new()
	top_box.add_theme_constant_override("separation", int(12 * s))
	top.add_child(top_box)
	var title := Label.new()
	title.text = "Planets AR"
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", int(24 * s))
	top_box.add_child(title)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	top_box.add_child(status_label)
	retry_button = _button("Retry", false)
	retry_button.visible = false
	retry_button.pressed.connect(func() -> void:
		if Engine.has_singleton("PocketARPlugin"):
			Engine.get_singleton("PocketARPlugin").requestSession())
	top_box.add_child(retry_button)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	# --- info panel (shown when a planet is tapped)
	info_panel = PanelContainer.new()
	info_panel.visible = false
	info_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	info_panel.custom_minimum_size.x = minf(560.0 * s, view.x - 28.0 * s)
	column.add_child(info_panel)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", int(8 * s))
	info_panel.add_child(info_box)
	var head := HBoxContainer.new()
	info_box.add_child(head)
	info_title = Label.new()
	info_title.add_theme_font_size_override("font_size", int(32 * s))
	info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info_title)
	var close := _button("Close", false)
	close.pressed.connect(func() -> void: content.select(-1))
	head.add_child(close)
	info_grid = GridContainer.new()
	info_grid.columns = 2
	info_grid.add_theme_constant_override("h_separation", int(16 * s))
	info_grid.add_theme_constant_override("v_separation", int(4 * s))
	info_box.add_child(info_grid)
	info_blurb = Label.new()
	info_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_blurb.custom_minimum_size.x = info_panel.custom_minimum_size.x - 28.0 * s
	info_blurb.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	info_blurb.add_theme_font_size_override("font_size", int(19 * s))
	info_box.add_child(info_blurb)

	# --- view picker (shown by the View button)
	view_panel = PanelContainer.new()
	view_panel.visible = false
	view_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(view_panel)
	var picker_box := VBoxContainer.new()
	picker_box.add_theme_constant_override("separation", int(10 * s))
	view_panel.add_child(picker_box)
	var picker_title := Label.new()
	picker_title.text = "What do you want to see?"
	picker_title.add_theme_color_override("font_color", ACCENT)
	picker_box.add_child(picker_title)
	var grid := GridContainer.new()
	grid.columns = 5 if view.x > view.y else 3
	grid.add_theme_constant_override("h_separation", int(10 * s))
	grid.add_theme_constant_override("v_separation", int(10 * s))
	picker_box.add_child(grid)
	var choices: Array[int] = [VIEW_ALL]
	for i in PlanetData.BODIES.size():
		choices.append(i)
	for choice: int in choices:
		var b := _button("All planets" if choice == VIEW_ALL else _view_name(choice), false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			view_panel.hide()
			_set_view(choice))
		grid.add_child(b)

	# --- bottom toolbar
	var bar := HFlowContainer.new()
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("h_separation", int(10 * s))
	bar.add_theme_constant_override("v_separation", int(10 * s))
	column.add_child(bar)

	view_button = _button("View: All", false)
	view_button.pressed.connect(func() -> void:
		view_panel.visible = not view_panel.visible
		if view_panel.visible:
			info_panel.hide())
	bar.add_child(view_button)

	move_button = _button("Move", false)
	move_button.pressed.connect(func() -> void:
		placing = true
		planes.visible = true
		planes_button.set_pressed_no_signal(true)
		_update_status())
	bar.add_child(move_button)

	pause_button = _button("Pause", false)
	pause_button.pressed.connect(func() -> void:
		content.paused = not content.paused
		pause_button.text = "Play" if content.paused else "Pause")
	bar.add_child(pause_button)

	speed_button = _button("Speed 1x", false)
	speed_button.pressed.connect(func() -> void:
		speed_index = (speed_index + 1) % SPEEDS.size()
		content.time_scale = SPEEDS[speed_index]
		speed_button.text = "Speed %sx" % str(SPEEDS[speed_index]))
	bar.add_child(speed_button)

	# Lambdas (not content.set_… directly) because `content` is replaced when the view changes.
	orbits_button = _button("Orbits", true)
	orbits_button.toggled.connect(func(on: bool) -> void: content.set_orbits_visible(on))
	bar.add_child(orbits_button)

	labels_button = _button("Labels", true)
	labels_button.toggled.connect(func(on: bool) -> void: content.set_labels_visible(on))
	bar.add_child(labels_button)

	planes_button = _button("Planes", true)
	planes_button.toggled.connect(func(on: bool) -> void: planes.visible = on)
	bar.add_child(planes_button)

	var reset := _button("Reset", false)
	reset.pressed.connect(_on_reset)
	bar.add_child(reset)

	_ui_blocks = [top, info_panel, view_panel]
	for b: Node in bar.get_children():
		_ui_blocks.append(b as Control)


func _button(text: String, toggle: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 56 * ui_scale)
	if toggle:
		b.toggle_mode = true
		b.button_pressed = true
	return b


func _on_reset() -> void:
	user_scale = DEFAULT_SCALE
	user_yaw = 0.0
	if ar.backend == ARView.Backend.SCRIPTED:
		var scripted := ar.interface as ScriptedARInterface
		scripted.load_fixture(_fixture())
		scripted.advance_to(800000)
		_on_generation_changed(0)
	else:
		ar.reset()   # new session generation → _on_generation_changed clears placement


func _on_body_selected(index: int) -> void:
	if index < 0:
		info_panel.hide()
		return
	view_panel.hide()
	var data: Dictionary = PlanetData.BODIES[index]
	info_title.text = data.name
	info_title.add_theme_color_override("font_color", (data.color as Color).lightened(0.35))
	for child in info_grid.get_children():
		child.queue_free()
	var facts: Dictionary = data.facts
	for key: String in facts:
		var k := Label.new()
		k.text = key
		k.add_theme_color_override("font_color", Color(0.6, 0.68, 0.8))
		info_grid.add_child(k)
		var v := Label.new()
		v.text = facts[key]
		info_grid.add_child(v)
	info_blurb.text = data.blurb
	info_panel.show()


func _make_theme() -> Theme:
	var s: float = ui_scale
	var theme := Theme.new()
	theme.default_font_size = int(21 * s)

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.03, 0.05, 0.09, 0.78)
	panel.set_corner_radius_all(int(16 * s))
	panel.set_content_margin_all(14 * s)
	panel.border_color = Color(1, 1, 1, 0.10)
	panel.set_border_width_all(maxi(1, int(s)))
	theme.set_stylebox("panel", "PanelContainer", panel)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.10, 0.14, 0.22, 0.86)
	normal.set_corner_radius_all(int(14 * s))
	normal.content_margin_left = 18 * s
	normal.content_margin_right = 18 * s
	normal.content_margin_top = 8 * s
	normal.content_margin_bottom = 8 * s
	normal.border_color = Color(1, 1, 1, 0.08)
	normal.set_border_width_all(maxi(1, int(s)))
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.21, 0.31, 0.92)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.06, 0.42, 0.52, 0.95)
	pressed.border_color = Color(ACCENT, 0.6)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("hover_pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", normal)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(0.9, 0.94, 1.0))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_color", "Label", Color(0.95, 0.97, 1.0))
	return theme


# ================================================================ desktop demo (screenshots)

func _fixture() -> String:
	return DEMO_FIXTURE if _demo != "" else FIXTURE


func _run_demo() -> void:
	await get_tree().create_timer(0.6).timeout
	if _demo == "planes":
		return
	if _demo == "picker":
		view_panel.show()
		return
	# Tap the centre of the recorded desk, exactly as a user would.
	var point: Vector2 = ar.world_to_screen(Vector3.ZERO)
	if point == Vector2.INF:
		point = ar.size * 0.5
	_on_tap(point)
	if _demo == "info":
		await get_tree().create_timer(0.3).timeout
		content.select(5 if view_index == VIEW_ALL else view_index)  # Jupiter, or the single body
