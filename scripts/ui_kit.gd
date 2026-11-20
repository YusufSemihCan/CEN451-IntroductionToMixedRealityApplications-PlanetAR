class_name UiKit
extends RefCounted
## Shared look of the HUD: a cosmic palette, the Theme, and vector icons.
## Panels are CosmicBox styleboxes (deep-space gradient, nebula glow, stars, rim light).
## Icons are tiny SVGs rasterised at the current UI scale, so they stay sharp on every screen.

# --- palette
const ACCENT := Color(0.42, 0.86, 1.0)        # star cyan – matches the 3D reticle and selection ring
const VIOLET := Color(0.55, 0.4, 1.0)         # nebula violet
const PINK := Color(0.93, 0.45, 0.95)
const GOLD := Color(1.0, 0.83, 0.48)
const ON_ACCENT := Color(1.0, 1.0, 1.0)
const DANGER := Color(1.0, 0.48, 0.55)
const WARN := Color(1.0, 0.76, 0.3)
const GOOD := Color(0.42, 0.95, 0.7)
const TEXT := Color(0.96, 0.96, 1.0)
const MUTED := Color(0.68, 0.68, 0.86)
const SPACE_TOP := Color(0.085, 0.07, 0.2, 0.93)
const SPACE_BOTTOM := Color(0.025, 0.025, 0.08, 0.93)
## Primary gradient (left → right): violet → cyan.
const GRAD_A := Color(0.5, 0.36, 1.0)
const GRAD_B := Color(0.2, 0.72, 1.0)

const ICONS: Dictionary = {
	"plus": '<path d="M12 5v14M5 12h14"/>',
	"minus": '<path d="M5 12h14"/>',
	"resize": '<path d="M14 4h6v6M10 20H4v-6M20 4l-7 7M4 20l7-7"/>',
	"close": '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
	"check": '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
	"trash": '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
	"copy": '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V6a2 2 0 0 1 2-2h9"/>',
	"move": '<path d="M12 3v18M3 12h18M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/>',
	"info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.6v.1"/>',
	"sliders": '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
	"play": '<path d="M8 5.5l10.5 6.5L8 18.5z" fill="#ffffff"/>',
	"pause": '<path d="M8.5 5.5v13M15.5 5.5v13" stroke-width="3"/>',
	"refresh": '<path d="M20 12a8 8 0 1 1-2.4-5.7M20 4.5v5h-5"/>',
	"reset": '<path d="M4 12a8 8 0 1 0 2.4-5.7M4 4.5v5h5"/><circle cx="12" cy="12" r="1.6" fill="#ffffff"/>',
	"chevron_down": '<path d="M6 9.5l6 6 6-6"/>',
	"chevron_up": '<path d="M6 14.5l6-6 6 6"/>',
	"chevron_left": '<path d="M14.5 6l-6 6 6 6"/>',
	"chevron_right": '<path d="M9.5 6l6 6-6 6"/>',
	"orbit": '<ellipse cx="12" cy="12" rx="9.5" ry="4.2" transform="rotate(-20 12 12)"/><circle cx="12" cy="12" r="2.6" fill="#ffffff"/><circle cx="19.6" cy="8.6" r="1.4" fill="#ffffff"/>',
	"tag": '<path d="M3.5 12.2V4.5a1 1 0 0 1 1-1h7.7l8.3 8.3-8.7 8.7z"/><circle cx="8" cy="8" r="1.3" fill="#ffffff"/>',
	"layers": '<path d="M12 4l9 4.5-9 4.5-9-4.5zM3 13l9 4.5 9-4.5"/>',
	"shadow": '<circle cx="12" cy="9" r="5"/><ellipse cx="12" cy="19.5" rx="7" ry="1.8" fill="#ffffff" stroke="none" opacity="0.6"/>',
	"grid": '<circle cx="6" cy="6" r="1.3"/><circle cx="12" cy="6" r="1.3"/><circle cx="18" cy="6" r="1.3"/><circle cx="6" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="18" cy="12" r="1.3"/><circle cx="6" cy="18" r="1.3"/><circle cx="12" cy="18" r="1.3"/><circle cx="18" cy="18" r="1.3"/>',
	"sparkle": '<path d="M12 2.5c.6 4.8 2.7 6.9 7.5 7.5-4.8.6-6.9 2.7-7.5 7.5-.6-4.8-2.7-6.9-7.5-7.5 4.8-.6 6.9-2.7 7.5-7.5z" fill="#ffffff" stroke="none"/><circle cx="19" cy="19" r="1.4" fill="#ffffff" stroke="none"/>',
	"help": '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.6 2.6 0 1 1 3.6 2.4c-.7.3-1.1.9-1.1 1.6v.6M12 17v.1"/>',
	"gauge": '<path d="M4.5 17a8 8 0 1 1 15 0"/><path d="M12 13.5l4-4.5"/><circle cx="12" cy="14" r="1.5" fill="#ffffff"/>',
	"hand": '<path d="M8 12.5V5.5a1.5 1.5 0 0 1 3 0V11M11 10.5V4a1.5 1.5 0 0 1 3 0v6.5M14 10.5V5.5a1.5 1.5 0 0 1 3 0v6"/><path d="M17 11.5V9a1.5 1.5 0 0 1 3 0v4.5a7.5 7.5 0 0 1-7.5 7.5h-1c-2.2 0-3.6-.8-4.9-2.2L3.5 15.5a1.5 1.5 0 0 1 2.2-2.1L8 15.5"/>',
}

static var _cache: Dictionary = {}


## White icon [param px] pixels square (Buttons tint it with their icon colours).
static func icon(icon_name: String, px: float) -> Texture2D:
	var key := "%s@%d" % [icon_name, roundi(px)]
	if _cache.has(key):
		return _cache[key]
	var svg: String = ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
		+ 'fill="none" stroke="#ffffff" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">'
		+ String(ICONS[icon_name]) + '</svg>')
	var img := Image.new()
	img.load_svg_from_string(svg, roundi(px) / 24.0)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _svg_texture(svg: String, scale: float) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string(svg, scale)
	return ImageTexture.create_from_image(img)


static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)


static func _box(bg: Color, radius: float, pad_h: float, pad_v: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(int(radius))
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.anti_aliasing = true
	return box


static func _pad(box: StyleBox, pad_h: float, pad_v: float) -> StyleBox:
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	return box


## Deep-space panel: gradient, two nebulae, stars, rim light and a faint violet glow.
static func space_panel(s: float, radius: float, star_density: float = 1.6, seed: int = 7) -> CosmicBox:
	var box := CosmicBox.new()
	box.radius = radius
	box.color_a = SPACE_TOP
	box.color_b = SPACE_BOTTOM
	box.border_width = maxf(1.0, 1.2 * s)
	box.border_top = Color(0.74, 0.68, 1.0, 0.42)
	box.border_bottom = Color(0.35, 0.72, 1.0, 0.12)
	box.glow_color = Color(VIOLET, 0.2)
	box.glow_size = 12.0 * s
	box.glow_offset = Vector2(0, 2.0 * s)
	box.nebulae = [[Vector2(0.86, 0.08), Color(VIOLET, 0.3)], [Vector2(0.08, 0.95), Color(0.15, 0.55, 1.0, 0.18)]]
	box.star_density = star_density
	box.star_scale = s
	box.star_seed = seed
	return box


## Violet → cyan gradient pill for primary actions. [param shade] brightens (>0) or darkens (<0) it.
static func gradient_box(s: float, radius: float, shade: float = 0.0, glow: bool = true) -> CosmicBox:
	var box := CosmicBox.new()
	box.radius = radius
	var a: Color = GRAD_A.lightened(shade) if shade >= 0.0 else GRAD_A.darkened(-shade)
	var b: Color = GRAD_B.lightened(shade) if shade >= 0.0 else GRAD_B.darkened(-shade)
	box.color_a = a
	box.color_b = b
	box.border_width = maxf(1.0, 1.2 * s)
	box.border_top = Color(1, 1, 1, 0.5)
	box.border_bottom = Color(1, 1, 1, 0.05)
	if glow:
		box.glow_color = Color(GRAD_A.lerp(GRAD_B, 0.5), 0.38)
		box.glow_size = 10.0 * s
		box.glow_offset = Vector2(0, 2.0 * s)
	box.gradient_dir = Vector2(1.0, 0.0)
	box.nebulae = [[Vector2(0.3, 0.08), Color(1, 1, 1, 0.16)]]   # soft highlight along the top
	return box


## Translucent "glass" for secondary buttons on space panels.
static func glass_box(s: float, radius: float, fill: Color, border: Color) -> StyleBoxFlat:
	var box := _box(fill, radius, 16 * s, 11 * s)
	box.border_color = border
	box.set_border_width_all(maxi(1, int(s)))
	return box


static func _button_styles(theme: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, hover)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())


## Flat button styles derived from [param normal] with different fills (and optional borders).
static func _flat_styles(theme: Theme, type: String, normal: StyleBoxFlat, hover_bg: Color, pressed_bg: Color, disabled_bg: Color,
		hover_border: Color = Color(0, 0, 0, 0), pressed_border: Color = Color(0, 0, 0, 0)) -> void:
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg
	if hover_border.a > 0.0:
		hover.border_color = hover_border
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed_bg
	if pressed_border.a > 0.0:
		pressed.border_color = pressed_border
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = disabled_bg
	disabled.border_color = Color(normal.border_color, normal.border_color.a * 0.4)
	_button_styles(theme, type, normal, hover, pressed, disabled)


## Fully round (pill / circle) button styles. [param fills] and [param borders] are
## [normal, hover, pressed, disabled].
static func _round_styles(theme: Theme, type: String, s: float, pad_h: float, pad_v: float, fills: Array, borders: Array) -> void:
	var boxes: Array[StyleBox] = []
	for i in 4:
		var box := CosmicBox.new()
		box.radius = 999.0   # clamped to half the button's height
		box.color_a = fills[i]
		box.color_b = fills[i]
		box.border_top = borders[i]
		box.border_bottom = Color(borders[i], (borders[i] as Color).a * 0.6)
		box.border_width = maxf(1.0, s) if (borders[i] as Color).a > 0.0 else 0.0
		boxes.append(_pad(box, pad_h, pad_v))
	_button_styles(theme, type, boxes[0], boxes[1], boxes[2], boxes[3])


static func _button_colors(theme: Theme, type: String, color: Color) -> void:
	for item: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		theme.set_color(item, type, color)
	theme.set_color("font_disabled_color", type, Color(color, 0.35))
	theme.set_color("icon_disabled_color", type, Color(color, 0.35))


## Font with extra letter spacing (and optional weight), for titles and small-caps headings.
static func _spaced_font(spacing: float, embolden: float = 0.0) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.spacing_glyph = int(roundf(spacing))
	font.variation_embolden = embolden
	return font


## The whole HUD theme for UI scale [param s] (1.0 ≈ 1 dp = 1 px).
static func make_theme(s: float) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = int(16 * s)

	# Panels / sheets / cards
	theme.set_stylebox("panel", "PanelContainer", _pad(space_panel(s, 26 * s), 16 * s, 14 * s))

	theme.set_type_variation("HintPanel", "PanelContainer")
	var hint := space_panel(s, 22 * s, 0.9, 3)
	hint.glow_color = Color(VIOLET, 0.16)
	hint.glow_size = 8.0 * s
	hint.nebulae = [[Vector2(0.0, 0.5), Color(VIOLET, 0.22)]]
	theme.set_stylebox("panel", "HintPanel", _pad(hint, 14 * s, 9 * s))

	theme.set_type_variation("BarPanel", "PanelContainer")
	var bar := space_panel(s, 40 * s, 1.4, 11)
	bar.nebulae = [[Vector2(0.5, 1.0), Color(VIOLET, 0.32)]]
	theme.set_stylebox("panel", "BarPanel", _pad(bar, 8 * s, 8 * s))

	# Fact tile inside the card
	theme.set_type_variation("FactPanel", "PanelContainer")
	var fact := glass_box(s, 14 * s, Color(0.55, 0.5, 1.0, 0.07), Color(0.7, 0.66, 1.0, 0.12))
	theme.set_stylebox("panel", "FactPanel", _pad(fact, 10 * s, 7 * s))

	# Default (secondary) button: lavender glass on dark panels
	var normal := glass_box(s, 16 * s, Color(0.62, 0.58, 1.0, 0.1), Color(0.75, 0.72, 1.0, 0.14))
	_flat_styles(theme, "Button", normal, Color(0.62, 0.58, 1.0, 0.18), Color(0.62, 0.58, 1.0, 0.28), Color(0.62, 0.58, 1.0, 0.04),
		Color(0.75, 0.72, 1.0, 0.3), Color(ACCENT, 0.5))
	_button_colors(theme, "Button", TEXT)
	theme.set_constant("h_separation", "Button", int(8 * s))
	theme.set_constant("icon_max_width", "Button", int(22 * s))

	# Primary: violet → cyan gradient with a glow, white text
	theme.set_type_variation("PrimaryButton", "Button")
	var disabled_primary := CosmicBox.new()
	disabled_primary.radius = 40 * s
	disabled_primary.color_a = Color(0.3, 0.28, 0.5, 0.55)
	disabled_primary.color_b = Color(0.2, 0.3, 0.45, 0.55)
	disabled_primary.border_width = maxf(1.0, s)
	disabled_primary.border_top = Color(1, 1, 1, 0.14)
	disabled_primary.border_bottom = Color(1, 1, 1, 0.02)
	_button_styles(theme, "PrimaryButton",
		_pad(gradient_box(s, 40 * s), 22 * s, 12 * s),
		_pad(gradient_box(s, 40 * s, 0.12), 22 * s, 12 * s),
		_pad(gradient_box(s, 40 * s, -0.18, false), 22 * s, 12 * s),
		_pad(disabled_primary, 22 * s, 12 * s))
	_button_colors(theme, "PrimaryButton", ON_ACCENT)
	theme.set_color("font_disabled_color", "PrimaryButton", Color(TEXT, 0.45))
	theme.set_color("icon_disabled_color", "PrimaryButton", Color(TEXT, 0.45))
	theme.set_color("font_outline_color", "PrimaryButton", Color(0.1, 0.05, 0.3, 0.35))
	theme.set_constant("outline_size", "PrimaryButton", int(2 * s))
	theme.set_font("font", "PrimaryButton", _spaced_font(0.6 * s, 0.35))

	# Danger: tinted red glass
	theme.set_type_variation("DangerButton", "Button")
	var danger := glass_box(s, 16 * s, Color(DANGER, 0.14), Color(DANGER, 0.28))
	_flat_styles(theme, "DangerButton", danger, Color(DANGER, 0.24), Color(DANGER, 0.34), Color(DANGER, 0.05))
	_button_colors(theme, "DangerButton", DANGER)

	# Round icon button (bar)
	theme.set_type_variation("IconButton", "Button")
	# Drawn with CosmicBox: StyleBoxFlat leaves a seam on fully round shapes that have a border.
	var lav := Color(0.62, 0.58, 1.0)
	var lav_rim := Color(0.75, 0.72, 1.0)
	_round_styles(theme, "IconButton", s, 13 * s, 13 * s,
		[Color(lav, 0.1), Color(lav, 0.2), Color(lav, 0.3), Color(lav, 0.04)],
		[Color(lav_rim, 0.18), Color(lav_rim, 0.36), Color(ACCENT, 0.6), Color(lav_rim, 0.07)])
	_button_colors(theme, "IconButton", TEXT)

	# Speed chip in the bar: like an icon button, but the text is the speed
	theme.set_type_variation("ChipButton", "IconButton")
	_round_styles(theme, "ChipButton", s, 10 * s, 11 * s,
		[Color(ACCENT, 0.1), Color(ACCENT, 0.18), Color(ACCENT, 0.28), Color(ACCENT, 0.04)],
		[Color(ACCENT, 0.34), Color(ACCENT, 0.5), Color(ACCENT, 0.7), Color(ACCENT, 0.12)])
	_button_colors(theme, "ChipButton", ACCENT)
	theme.set_font_size("font_size", "ChipButton", int(15 * s))
	theme.set_font("font", "ChipButton", _spaced_font(0.4 * s, 0.4))

	# Ghost: no background (close / arrows)
	theme.set_type_variation("GhostButton", "Button")
	_round_styles(theme, "GhostButton", s, 8 * s, 8 * s,
		[Color(1, 1, 1, 0.0), Color(0.7, 0.66, 1.0, 0.12), Color(0.7, 0.66, 1.0, 0.22), Color(1, 1, 1, 0.0)],
		[Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)])
	_button_colors(theme, "GhostButton", MUTED)
	theme.set_color("font_hover_color", "GhostButton", TEXT)
	theme.set_color("icon_hover_color", "GhostButton", TEXT)

	# Tool buttons: icon above a small caption (card actions) – never truncated
	theme.set_type_variation("ToolButton", "Button")
	var tool := glass_box(s, 16 * s, Color(0.62, 0.58, 1.0, 0.08), Color(0.75, 0.72, 1.0, 0.12))
	_pad(tool, 4 * s, 8 * s)
	_flat_styles(theme, "ToolButton", tool, Color(0.62, 0.58, 1.0, 0.16), Color(ACCENT, 0.2), Color(0.62, 0.58, 1.0, 0.03),
		Color(0.75, 0.72, 1.0, 0.28), Color(ACCENT, 0.55))
	_button_colors(theme, "ToolButton", TEXT)
	theme.set_font_size("font_size", "ToolButton", int(13 * s))
	theme.set_constant("h_separation", "ToolButton", int(4 * s))
	theme.set_type_variation("ToolDangerButton", "ToolButton")
	var tool_danger := glass_box(s, 16 * s, Color(DANGER, 0.1), Color(DANGER, 0.22))
	_pad(tool_danger, 4 * s, 8 * s)
	_flat_styles(theme, "ToolDangerButton", tool_danger, Color(DANGER, 0.2), Color(DANGER, 0.32), Color(DANGER, 0.04))
	_button_colors(theme, "ToolDangerButton", DANGER)
	# "Facts" is a toggle: highlight it while the facts are open
	theme.set_type_variation("ToolToggleButton", "ToolButton")
	var tool_on := tool.duplicate() as StyleBoxFlat
	tool_on.bg_color = Color(ACCENT, 0.16)
	tool_on.border_color = Color(ACCENT, 0.5)
	_button_styles(theme, "ToolToggleButton", tool, theme.get_stylebox("hover", "ToolButton"), tool_on, theme.get_stylebox("disabled", "ToolButton"))
	theme.set_stylebox("hover_pressed", "ToolToggleButton", tool_on)
	_button_colors(theme, "ToolToggleButton", TEXT)
	for item: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		theme.set_color(item, "ToolToggleButton", ACCENT)

	# Catalog tile (main.gd tints each one with its planet's colour via tile_styles())
	theme.set_type_variation("TileButton", "Button")
	_button_colors(theme, "TileButton", TEXT)

	# Collapsible row ("Trouble finding surfaces?")
	theme.set_type_variation("RowButton", "Button")
	var row := _box(Color(1, 1, 1, 0.0), 12 * s, 4 * s, 8 * s)
	_flat_styles(theme, "RowButton", row, Color(0.7, 0.66, 1.0, 0.07), Color(0.7, 0.66, 1.0, 0.12), row.bg_color)
	_button_colors(theme, "RowButton", TEXT)
	theme.set_constant("h_separation", "RowButton", int(12 * s))

	# Segmented control (speed): selected segment gets the gradient
	theme.set_type_variation("SegmentButton", "Button")
	var seg := glass_box(s, 14 * s, Color(0.62, 0.58, 1.0, 0.07), Color(0.75, 0.72, 1.0, 0.1))
	_pad(seg, 10 * s, 9 * s)
	var seg_hover := seg.duplicate() as StyleBoxFlat
	seg_hover.bg_color = Color(0.62, 0.58, 1.0, 0.15)
	_button_styles(theme, "SegmentButton", seg, seg_hover, _pad(gradient_box(s, 14 * s, 0.0, false), 10 * s, 9 * s), seg)
	theme.set_stylebox("hover_pressed", "SegmentButton", _pad(gradient_box(s, 14 * s, 0.1, false), 10 * s, 9 * s))
	_button_colors(theme, "SegmentButton", MUTED)
	theme.set_color("font_hover_color", "SegmentButton", TEXT)
	theme.set_color("font_pressed_color", "SegmentButton", ON_ACCENT)
	theme.set_color("font_hover_pressed_color", "SegmentButton", ON_ACCENT)
	theme.set_font("font", "SegmentButton", _spaced_font(0.4 * s, 0.3))

	# Toggle switches: gradient track when on
	var flat := _box(Color(1, 1, 1, 0.0), 12 * s, 6 * s, 8 * s)
	# "pressed" means switched on here – keep the row background flat, the switch shows the state.
	_flat_styles(theme, "CheckButton", flat, Color(0.7, 0.66, 1.0, 0.07), flat.bg_color, flat.bg_color)
	_button_colors(theme, "CheckButton", TEXT)
	theme.set_color("icon_normal_color", "CheckButton", MUTED)
	theme.set_color("icon_hover_color", "CheckButton", TEXT)
	theme.set_color("icon_pressed_color", "CheckButton", ACCENT)
	theme.set_color("icon_hover_pressed_color", "CheckButton", ACCENT)
	theme.set_constant("icon_max_width", "CheckButton", 0)   # don't inherit Button's icon size cap
	var on := _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="46" height="28"><defs>'
		+ '<linearGradient id="g" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_hex(GRAD_A), _hex(GRAD_B)]
		+ '<radialGradient id="k" cx="0.4" cy="0.35" r="0.7"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#dfe6ff"/></radialGradient></defs>'
		+ '<rect x="2" y="2" width="42" height="24" rx="12" fill="url(#g)"/>'
		+ '<rect x="2.5" y="2.5" width="41" height="23" rx="11.5" fill="none" stroke="#ffffff" stroke-opacity="0.35"/>'
		+ '<circle cx="32" cy="14" r="9" fill="url(#k)"/><circle cx="12" cy="10" r="1" fill="#ffffff" fill-opacity="0.8"/><circle cx="18" cy="17" r="0.7" fill="#ffffff" fill-opacity="0.6"/></svg>', s)
	var off := _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="46" height="28">'
		+ '<rect x="2" y="2" width="42" height="24" rx="12" fill="#1d1a3a"/>'
		+ '<rect x="2.5" y="2.5" width="41" height="23" rx="11.5" fill="none" stroke="#8c86d8" stroke-opacity="0.45"/>'
		+ '<circle cx="14" cy="14" r="8.5" fill="#a9a4d4"/></svg>', s)
	for item: String in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		theme.set_icon(item, "CheckButton", on)
	for item: String in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		theme.set_icon(item, "CheckButton", off)
	theme.set_constant("h_separation", "CheckButton", int(12 * s))

	# Labels
	theme.set_color("font_color", "Label", TEXT)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", int(22 * s))
	theme.set_font("font", "TitleLabel", _spaced_font(0.8 * s, 0.45))
	theme.set_color("font_shadow_color", "TitleLabel", Color(VIOLET, 0.55))
	theme.set_constant("shadow_offset_x", "TitleLabel", 0)
	theme.set_constant("shadow_offset_y", "TitleLabel", int(maxf(1.0, s)))
	theme.set_constant("shadow_outline_size", "TitleLabel", int(6 * s))
	theme.set_type_variation("HeadingLabel", "Label")
	theme.set_font_size("font_size", "HeadingLabel", int(12 * s))
	theme.set_font("font", "HeadingLabel", _spaced_font(2.2 * s, 0.5))
	theme.set_color("font_color", "HeadingLabel", Color(0.72, 0.7, 1.0))
	theme.set_type_variation("MutedLabel", "Label")
	theme.set_font_size("font_size", "MutedLabel", int(14 * s))
	theme.set_color("font_color", "MutedLabel", MUTED)
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", int(13 * s))
	theme.set_color("font_color", "SmallLabel", TEXT)
	theme.set_type_variation("TinyLabel", "Label")
	theme.set_font_size("font_size", "TinyLabel", int(11 * s))
	theme.set_color("font_color", "TinyLabel", MUTED)
	theme.set_type_variation("FactKeyLabel", "Label")
	theme.set_font_size("font_size", "FactKeyLabel", int(10 * s))
	theme.set_font("font", "FactKeyLabel", _spaced_font(1.4 * s, 0.4))
	theme.set_color("font_color", "FactKeyLabel", Color(0.66, 0.64, 0.95))
	theme.set_type_variation("FactValueLabel", "Label")
	theme.set_font_size("font_size", "FactValueLabel", int(15 * s))
	theme.set_color("font_color", "FactValueLabel", TEXT)

	# Separators and scroll bars
	var line := StyleBoxLine.new()
	line.color = Color(0.7, 0.66, 1.0, 0.12)
	line.thickness = maxi(1, int(s))
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", int(12 * s))
	var track := _box(Color(1, 1, 1, 0.0), 4 * s, 2 * s, 2 * s)
	var grabber := _box(Color(0.7, 0.66, 1.0, 0.3), 4 * s, 2 * s, 2 * s)
	theme.set_stylebox("scroll", "VScrollBar", track)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber)

	# Slider (object size): thin lavender track, gradient fill, round white knob
	var slider_track := _box(Color(0.62, 0.58, 1.0, 0.16), 4 * s, 0.0, 3 * s)
	var slider_fill := _box(GRAD_B, 4 * s, 0.0, 3 * s)
	theme.set_stylebox("slider", "HSlider", slider_track)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	var knob_svg: String = ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">'
		+ '<circle cx="12" cy="12" r="10" fill="#ffffff"/><circle cx="12" cy="12" r="10.5" fill="none" stroke="%s" stroke-opacity="0.6"/></svg>' % _hex(GRAD_A))
	var knob: Texture2D = _svg_texture(knob_svg, s)
	for item: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(item, "HSlider", knob)
	return theme


## Give a catalog tile its own little patch of sky, tinted by [param tint] (the planet's colour).
static func tile_styles(tile: Button, tint: Color, s: float, seed: int) -> void:
	var states: Dictionary = {"normal": 0.0, "hover": 1.0, "pressed": 2.0, "hover_pressed": 2.0}
	for state: String in states:
		var k: float = states[state]
		var box := CosmicBox.new()
		box.radius = 18 * s
		box.color_a = Color(0.1, 0.09, 0.22, 0.55 + k * 0.1)
		box.color_b = Color(0.03, 0.03, 0.09, 0.55 + k * 0.1)
		box.border_width = maxf(1.0, 1.1 * s)
		box.border_top = Color(tint.lerp(Color.WHITE, 0.35), 0.22 + k * 0.2) if k < 2.0 else Color(UiKit.ACCENT, 0.85)
		box.border_bottom = Color(tint, 0.06 + k * 0.08) if k < 2.0 else Color(UiKit.ACCENT, 0.35)
		box.nebulae = [[Vector2(0.5, 0.36), Color(tint, 0.2 + k * 0.08)]]
		box.star_density = 2.2
		box.star_scale = s
		box.star_seed = seed
		if k >= 2.0:
			box.glow_color = Color(UiKit.ACCENT, 0.3)
			box.glow_size = 8 * s
		tile.add_theme_stylebox_override(state, _pad(box, 6 * s, 8 * s))
	tile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Button with optional icon. [param variation]: "", "PrimaryButton", "DangerButton", "IconButton", "GhostButton", …
static func button(text: String, icon_name: String, variation: String, s: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = variation
	if icon_name != "":
		b.icon = icon(icon_name, 22 * s)
	if text == "":
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(48 * s if text == "" else 0.0, 48 * s)
	return b


## Icon above a small caption (card actions).
static func tool_button(text: String, icon_name: String, variation: String, s: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = variation
	b.icon = icon(icon_name, 22 * s)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = false
	b.custom_minimum_size = Vector2(0.0, 58 * s)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	return b
