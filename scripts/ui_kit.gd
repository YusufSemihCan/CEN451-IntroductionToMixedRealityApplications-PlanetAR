class_name UiKit
extends RefCounted
## Shared look of the HUD: colours, the Theme, and vector icons.
## Icons are tiny SVGs rasterised at the current UI scale, so they stay sharp on every screen.

const ACCENT := Color(0.36, 0.8, 1.0)
const ON_ACCENT := Color(0.02, 0.08, 0.12)
const DANGER := Color(1.0, 0.47, 0.47)
const WARN := Color(1.0, 0.76, 0.3)
const GOOD := Color(0.42, 0.9, 0.58)
const TEXT := Color(0.95, 0.97, 1.0)
const MUTED := Color(0.64, 0.7, 0.8)
const PANEL := Color(0.05, 0.07, 0.11, 0.9)

const ICONS: Dictionary = {
	"plus": '<path d="M12 5v14M5 12h14"/>',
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
	"chevron_down": '<path d="M6 9.5l6 6 6-6"/>',
	"chevron_up": '<path d="M6 14.5l6-6 6 6"/>',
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


static func _button_styles(theme: Theme, type: String, normal: StyleBoxFlat, hover_bg: Color, pressed_bg: Color, disabled_bg: Color) -> void:
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed_bg
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = disabled_bg
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, hover)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())


static func _button_colors(theme: Theme, type: String, color: Color) -> void:
	for item: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		theme.set_color(item, type, color)
	theme.set_color("font_disabled_color", type, Color(color, 0.35))
	theme.set_color("icon_disabled_color", type, Color(color, 0.35))


## The whole HUD theme for UI scale [param s] (1.0 ≈ 1 dp = 1 px).
static func make_theme(s: float) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = int(16 * s)

	# Panels / cards
	var panel := _box(PANEL, 24 * s, 16 * s, 14 * s)
	panel.border_color = Color(1, 1, 1, 0.07)
	panel.set_border_width_all(maxi(1, int(s)))
	panel.shadow_color = Color(0, 0, 0, 0.25)
	panel.shadow_size = int(10 * s)
	theme.set_stylebox("panel", "PanelContainer", panel)

	theme.set_type_variation("HintPanel", "PanelContainer")
	var hint := _box(Color(0.03, 0.05, 0.08, 0.8), 20 * s, 14 * s, 9 * s)
	theme.set_stylebox("panel", "HintPanel", hint)

	theme.set_type_variation("BarPanel", "PanelContainer")
	var bar := panel.duplicate() as StyleBoxFlat
	bar.set_corner_radius_all(int(40 * s))
	bar.set_content_margin_all(8 * s)
	theme.set_stylebox("panel", "BarPanel", bar)

	# Default (secondary) button: soft light fill on dark panels
	var normal := _box(Color(1, 1, 1, 0.09), 16 * s, 16 * s, 11 * s)
	_button_styles(theme, "Button", normal, Color(1, 1, 1, 0.15), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.04))
	_button_colors(theme, "Button", TEXT)
	theme.set_constant("h_separation", "Button", int(8 * s))
	theme.set_constant("icon_max_width", "Button", int(22 * s))

	# Primary: accent fill, dark text
	theme.set_type_variation("PrimaryButton", "Button")
	var primary := _box(ACCENT, 40 * s, 22 * s, 12 * s)
	_button_styles(theme, "PrimaryButton", primary, ACCENT.lightened(0.15), ACCENT.darkened(0.15), Color(ACCENT, 0.25))
	_button_colors(theme, "PrimaryButton", ON_ACCENT)
	theme.set_color("font_disabled_color", "PrimaryButton", Color(TEXT, 0.45))
	theme.set_color("icon_disabled_color", "PrimaryButton", Color(TEXT, 0.45))

	# Danger: tinted red
	theme.set_type_variation("DangerButton", "Button")
	var danger := _box(Color(DANGER, 0.16), 16 * s, 16 * s, 11 * s)
	_button_styles(theme, "DangerButton", danger, Color(DANGER, 0.26), Color(DANGER, 0.36), Color(DANGER, 0.06))
	_button_colors(theme, "DangerButton", DANGER)

	# Round icon button
	theme.set_type_variation("IconButton", "Button")
	var round_box := _box(Color(1, 1, 1, 0.09), 40 * s, 13 * s, 13 * s)
	_button_styles(theme, "IconButton", round_box, Color(1, 1, 1, 0.15), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.04))
	_button_colors(theme, "IconButton", TEXT)

	# Ghost: no background (close buttons)
	theme.set_type_variation("GhostButton", "Button")
	var ghost := _box(Color(1, 1, 1, 0.0), 40 * s, 8 * s, 8 * s)
	_button_styles(theme, "GhostButton", ghost, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0))
	_button_colors(theme, "GhostButton", MUTED)

	# Catalog tile
	theme.set_type_variation("TileButton", "Button")
	var tile := _box(Color(1, 1, 1, 0.05), 18 * s, 6 * s, 8 * s)
	tile.border_color = Color(1, 1, 1, 0.06)
	tile.set_border_width_all(maxi(1, int(s)))
	var tile_pressed := tile.duplicate() as StyleBoxFlat
	tile_pressed.bg_color = Color(ACCENT, 0.22)
	tile_pressed.border_color = Color(ACCENT, 0.7)
	_button_styles(theme, "TileButton", tile, Color(1, 1, 1, 0.1), Color(ACCENT, 0.22), tile.bg_color)
	theme.set_stylebox("pressed", "TileButton", tile_pressed)
	_button_colors(theme, "TileButton", TEXT)

	# Segmented control (speed)
	theme.set_type_variation("SegmentButton", "Button")
	var seg := _box(Color(1, 1, 1, 0.06), 12 * s, 10 * s, 9 * s)
	_button_styles(theme, "SegmentButton", seg, Color(1, 1, 1, 0.12), ACCENT, seg.bg_color)
	theme.set_stylebox("hover_pressed", "SegmentButton", _box(ACCENT.lightened(0.1), 12 * s, 10 * s, 9 * s))
	_button_colors(theme, "SegmentButton", TEXT)
	theme.set_color("font_pressed_color", "SegmentButton", ON_ACCENT)
	theme.set_color("font_hover_pressed_color", "SegmentButton", ON_ACCENT)

	# Toggle switches
	var flat := _box(Color(1, 1, 1, 0.0), 12 * s, 4 * s, 8 * s)
	# "pressed" means switched on here – keep the row background flat, the switch shows the state.
	_button_styles(theme, "CheckButton", flat, Color(1, 1, 1, 0.05), flat.bg_color, flat.bg_color)
	_button_colors(theme, "CheckButton", TEXT)
	theme.set_constant("icon_max_width", "CheckButton", 0)   # don't inherit Button's icon size cap
	var on := _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="44" height="26"><rect x="1" y="1" width="42" height="24" rx="12" fill="#5cccff"/><circle cx="31" cy="13" r="9" fill="#061219"/></svg>', s)
	var off := _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="44" height="26"><rect x="1" y="1" width="42" height="24" rx="12" fill="#39424f"/><circle cx="13" cy="13" r="9" fill="#cfd6e2"/></svg>', s)
	for item: String in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		theme.set_icon(item, "CheckButton", on)
	for item: String in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		theme.set_icon(item, "CheckButton", off)
	theme.set_constant("h_separation", "CheckButton", int(12 * s))

	# Labels
	theme.set_color("font_color", "Label", TEXT)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", int(21 * s))
	theme.set_type_variation("HeadingLabel", "Label")
	theme.set_font_size("font_size", "HeadingLabel", int(13 * s))
	theme.set_color("font_color", "HeadingLabel", ACCENT)
	theme.set_type_variation("MutedLabel", "Label")
	theme.set_font_size("font_size", "MutedLabel", int(14 * s))
	theme.set_color("font_color", "MutedLabel", MUTED)
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", int(13 * s))
	theme.set_color("font_color", "SmallLabel", TEXT)

	# Separators and scroll bars
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.08)
	line.thickness = maxi(1, int(s))
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", int(12 * s))
	var track := _box(Color(1, 1, 1, 0.0), 4 * s, 2 * s, 2 * s)
	var grabber := _box(Color(1, 1, 1, 0.22), 4 * s, 2 * s, 2 * s)
	theme.set_stylebox("scroll", "VScrollBar", track)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	return theme


## Button with optional icon. [param variation]: "", "PrimaryButton", "DangerButton", "IconButton", "GhostButton".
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
