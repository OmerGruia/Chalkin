extends RefCounted
class_name UITheme

## Reusable Warm-Tactile Light & Studio Night StyleBoxFlat builders and helpers.

static var _sans_font: Font = null
static var _sans_semibold_font: Font = null
static var _serif_font: Font = null
static var _icon_cache: Dictionary = {}
static var _toggle_icon_cache: Dictionary = {}
static var _default_font_installed: bool = false

## Smallest comfortable touch target (Apple HIG), in logical points.
const MIN_TAP := 44.0
## Text and icon colours on the accent fill. on_accent() picks whichever
## reads better, so night mode's light blue gets dark ink.
const ON_ACCENT_LIGHT := Color("#FAF7F2")
const ON_ACCENT_DARK := Color("#1E1B18")


## Makes Plus Jakarta the engine default font. Controls under a CanvasLayer do
## not inherit the theme set by apply_global_theme, so without this the
## dialogs fall back to the built-in font.
static func install_default_font() -> void:
	if _default_font_installed:
		return
	var sans := get_sans_font()
	var default_theme := ThemeDB.get_default_theme()
	if sans == null or sans == ThemeDB.fallback_font or default_theme == null:
		return
	default_theme.default_font = sans
	_default_font_installed = true


static func contrast_ratio(a: Color, b: Color) -> float:
	var la := _rel_luminance(a)
	var lb := _rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_luminance(c: Color) -> float:
	var lin := c.srgb_to_linear()
	return 0.2126 * lin.r + 0.7152 * lin.g + 0.0722 * lin.b


## Text/icon colour for content drawn on the accent fill.
static func on_accent(tokens: Dictionary) -> Color:
	if tokens.has("on_accent"):
		return tokens["on_accent"]
	var accent: Color = tokens.get("accent", Color("#3D5A80"))
	if contrast_ratio(ON_ACCENT_DARK, accent) > contrast_ratio(ON_ACCENT_LIGHT, accent):
		return ON_ACCENT_DARK
	return ON_ACCENT_LIGHT


static func is_night_tokens(tokens: Dictionary) -> bool:
	var bg: Color = tokens.get("bg", Color("#F5F0E6"))
	return _rel_luminance(bg) < 0.2


## Largest serif size from `sizes` (largest first) whose single line fits in
## max_w. Returns the last size when none fits.
static func fit_serif_size(text: String, max_w: float, sizes: Array) -> int:
	var font := get_serif_font()
	for sz in sizes:
		if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x <= max_w:
			return int(sz)
	return int(sizes[sizes.size() - 1]) if not sizes.is_empty() else 16


static func _make_font_variation(path: String, wght: int) -> Font:
	if ResourceLoader.exists(path):
		var base := ResourceLoader.load(path) as Font
		if base != null:
			var fv := FontVariation.new()
			fv.base_font = base
			var ts := TextServerManager.get_primary_interface()
			var wght_tag: int = ts.name_to_tag("wght") if ts != null else 2003265652
			fv.variation_opentype = {wght_tag: wght}
			return fv
	return ThemeDB.fallback_font


static func get_sans_font() -> Font:
	if _sans_font == null:
		_sans_font = _make_font_variation("res://assets/fonts/PlusJakartaSans-Variable.ttf", 500)
	return _sans_font


static func get_sans_semibold_font() -> Font:
	if _sans_semibold_font == null:
		_sans_semibold_font = _make_font_variation("res://assets/fonts/PlusJakartaSans-Variable.ttf", 650)
	return _sans_semibold_font


static func get_serif_font() -> Font:
	if _serif_font == null:
		_serif_font = _make_font_variation("res://assets/fonts/Lora-Variable.ttf", 600)
	return _serif_font


static func apply_serif_title(label: Label, font_size: int = 28) -> void:
	if label == null:
		return
	var f := get_serif_font()
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", font_size)


static func load_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name] as Texture2D
	var path := "res://assets/icons/%s.svg" % icon_name
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	_icon_cache[icon_name] = tex
	return tex


## The one coin picture used everywhere.
static func coin_texture() -> Texture2D:
	return load_icon("coin")


static func set_button_icon(btn: Button, icon_name: String, tokens: Dictionary, primary: bool = false, icon_only: bool = false) -> void:
	if btn == null:
		return
	btn.icon = load_icon(icon_name)
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", 18)
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	var muted_col: Color = tokens.get("text_muted", Color("#6E655B"))
	var fg := on_accent(tokens) if primary else text_col
	btn.add_theme_color_override("icon_normal_color", fg)
	btn.add_theme_color_override("icon_hover_color", fg)
	btn.add_theme_color_override("icon_pressed_color", fg)
	btn.add_theme_color_override("icon_focus_color", fg)
	btn.add_theme_color_override("icon_disabled_color", muted_col)
	if icon_only:
		btn.text = ""
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_constant_override("h_separation", 6)


## Centres the icon and the text together. (A Button puts its icon at the far left.)
## Call it last, after the button's look is set.
static func hug_icon(btn: Button, gap: float = 7.0) -> void:
	if btn == null or btn.icon == null:
		return
	var again := btn.has_node("HugIcon")
	if again:
		btn.get_node("HugIcon").free()
	var side := float(btn.get_theme_constant("icon_max_width")) if btn.has_theme_constant_override("icon_max_width") else 18.0
	var pic := TextureRect.new()
	pic.name = "HugIcon"
	pic.texture = btn.icon
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size = Vector2(side, side)
	btn.icon = null
	btn.add_child(pic)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := btn.get_theme_stylebox(st).duplicate() as StyleBox
		sb.set_content_margin(SIDE_LEFT, sb.get_margin(SIDE_LEFT) + side + gap)
		btn.add_theme_stylebox_override(st, sb)
	if again:
		return
	btn.draw.connect(func() -> void:
		var pic_now := btn.get_node_or_null("HugIcon") as TextureRect
		if pic_now == null:
			return
		var sb := btn.get_theme_stylebox("normal")
		var left := sb.get_margin(SIDE_LEFT)
		var room := btn.size.x - left - sb.get_margin(SIDE_RIGHT)
		var text_w := btn.get_theme_font("font").get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, btn.get_theme_font_size("font_size")).x
		pic_now.position = Vector2(left + maxf(0.0, (room - text_w) * 0.5) - side - gap, (btn.size.y - side) * 0.5).round()
		pic_now.modulate = btn.get_theme_color("icon_disabled_color" if btn.disabled else "icon_normal_color")
	)


## A list inside a window: a 4 pt rounded grabber on a clear track. Give the list a 10 pt
## right margin so it has its own gutter.
static func slim_scrollbar(bar: ScrollBar, tokens: Dictionary) -> void:
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0)
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	var muted: Color = tokens["text_muted"]
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(muted.r, muted.g, muted.b, 0.35 if state == "grabber" else 0.55)
		g.set_corner_radius_all(2)
		g.content_margin_left = 2
		g.content_margin_right = 2
		bar.add_theme_stylebox_override(state, g)
	bar.custom_minimum_size.x = 4


static func _get_game_state() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null("GameState")
	return null


static func pulse_scale(ctrl: Control, peak: float = 1.08, duration: float = 0.18) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	var gs := _get_game_state()
	if gs != null and bool(gs.get("reduced_motion")):
		return
	if ctrl.has_meta("_pulse_tween"):
		var prev: Variant = ctrl.get_meta("_pulse_tween")
		if prev is Tween and (prev as Tween).is_valid():
			(prev as Tween).kill()
	ctrl.scale = Vector2.ONE
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween()
	ctrl.set_meta("_pulse_tween", tw)
	var half := maxf(0.02, duration * 0.45)
	tw.tween_property(ctrl, "scale", Vector2(peak, peak), half).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, maxf(0.02, duration - half)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## silent: keep haptics and pulse but play no tap sound (used for navigation).
## Navigation buttons keep haptics and pulse but play no tap. Stored as meta so it
## survives restyling (apply_pill_button re-runs attach_button_feedback).
static func mark_nav_silent(btn: Button) -> void:
	if btn != null:
		btn.set_meta("_nav_silent", true)


static func attach_button_feedback(btn: Button, heavy: bool = false, silent: bool = false) -> void:
	if btn == null or btn.has_meta("_feedback_wired"):
		return
	btn.set_meta("_feedback_wired", true)
	if silent:
		mark_nav_silent(btn)

	btn.button_down.connect(func() -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree() or btn.disabled:
			return
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			var am := tree.root.get_node_or_null("AudioManager")
			if not btn.has_meta("_nav_silent") and am != null and am.has_method("play_button_tap"):
				am.call("play_button_tap")
			var bridge := tree.root.get_node_or_null("IOSBridge")
			if bridge != null and bridge.has_method("trigger_haptic"):
				bridge.call("trigger_haptic", "medium" if heavy else "light")
		trigger_haptic(12 if heavy else 8, 0.35 if heavy else 0.25)
		var gs := _get_game_state()
		if gs != null and bool(gs.get("reduced_motion")):
			return
		if btn.has_meta("_pulse_tween"):
			var prev: Variant = btn.get_meta("_pulse_tween")
			if prev is Tween and (prev as Tween).is_valid():
				(prev as Tween).kill()
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		btn.set_meta("_pulse_tween", tw)
		tw.tween_property(btn, "scale", Vector2(0.95, 0.95), 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)

	var restore_scale := func(animated: bool) -> void:
		if not is_instance_valid(btn):
			return
		if btn.has_meta("_pulse_tween"):
			var prev: Variant = btn.get_meta("_pulse_tween")
			if prev is Tween and (prev as Tween).is_valid():
				(prev as Tween).kill()
		var gs := _get_game_state()
		if not animated or not btn.is_inside_tree() or (gs != null and bool(gs.get("reduced_motion"))):
			btn.scale = Vector2.ONE
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		btn.set_meta("_pulse_tween", tw)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	btn.button_up.connect(func() -> void:
		restore_scale.call(true)
	)
	btn.mouse_exited.connect(func() -> void:
		if not btn.keep_pressed_outside and btn.scale != Vector2.ONE:
			restore_scale.call(true)
	)
	btn.hidden.connect(func() -> void:
		restore_scale.call(false)
	)


static func trigger_haptic(duration_ms: int = 12, amplitude: float = 0.35) -> void:
	var gs := _get_game_state()
	if gs == null or not bool(gs.get("haptics_enabled")):
		return
	var os_name := OS.get_name()
	# On iOS, CoreHaptics is handled exclusively via IOSBridge (chalkin_share) to avoid double-buzz.
	if os_name == "iOS":
		return
	if os_name == "Android":
		Input.vibrate_handheld(duration_ms, amplitude)


static func make_frosted_pill(tokens: Dictionary, radius: int = 28) -> StyleBoxFlat:
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(surface.r, surface.g, surface.b, 0.98)
	style.border_color = Color(border.r, border.g, border.b, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_size = 8
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.08)
	style.shadow_offset = Vector2(0, 3)
	return style


static func make_paper_card(tokens: Dictionary, radius: int = 16) -> StyleBoxFlat:
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var style := StyleBoxFlat.new()
	style.bg_color = surface
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_size = 8
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.08)
	style.shadow_offset = Vector2(0, 3)
	return style


static func make_button_style(tokens: Dictionary, state: String, primary: bool = false, radius: int = 20) -> StyleBoxFlat:
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var surface_alt: Color = tokens.get("surface_alt", Color("#EFE8DA"))
	var accent: Color = tokens.get("accent", Color("#3D5A80"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))

	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 7

	if primary:
		match state:
			"hover":
				style.bg_color = accent.lightened(0.08)
				style.border_color = accent.lightened(0.14)
			"pressed":
				style.bg_color = accent.darkened(0.14)
				style.border_color = accent.darkened(0.18)
			"disabled":
				style.bg_color = Color(surface_alt.r, surface_alt.g, surface_alt.b, 0.65)
				style.border_color = Color(border.r, border.g, border.b, 0.55)
			_:
				style.bg_color = accent
				style.border_color = accent.darkened(0.08)
	else:
		match state:
			"hover":
				style.bg_color = surface_alt.lightened(0.04)
				style.border_color = accent.lerp(border, 0.45)
			"pressed":
				style.bg_color = surface_alt.darkened(0.08)
				style.border_color = accent
			"disabled":
				style.bg_color = Color(surface.r, surface.g, surface.b, 0.45)
				style.border_color = Color(border.r, border.g, border.b, 0.45)
			_:
				style.bg_color = surface_alt
				style.border_color = border
				# Night cards are nearly surface_alt themselves; lift the fill
				# and rim so secondary buttons do not read as loose text.
				if is_night_tokens(tokens):
					style.bg_color = surface_alt.lightened(0.07)
					style.border_color = border.lightened(0.18)

	if state == "normal":
		style.shadow_size = 3
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.06)
		style.shadow_offset = Vector2(0, 1)

	return style


static func apply_pill_button(btn: Button, tokens: Dictionary, primary: bool = false, radius: int = 20) -> void:
	if btn == null:
		return
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	var muted_col: Color = tokens.get("text_muted", Color("#6E655B"))
	var primary_fg := on_accent(tokens)
	install_default_font()

	btn.add_theme_stylebox_override("normal", make_button_style(tokens, "normal", primary, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(tokens, "hover", primary, radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(tokens, "pressed", primary, radius))
	btn.add_theme_stylebox_override("disabled", make_button_style(tokens, "disabled", primary, radius))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var fg := primary_fg if primary else text_col
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", muted_col)
	attach_button_feedback(btn)


## Terracotta for destructive actions; both shades read at 4.5:1 or better
## on their theme's secondary button fill.
static func danger_color(tokens: Dictionary) -> Color:
	return Color("#E8967F") if is_night_tokens(tokens) else Color("#A9432F")


## Secondary pill with terracotta text and icon (Reset All Progress, Clear Canvas).
static func apply_danger_button(btn: Button, tokens: Dictionary, radius: int = 16, icon_name: String = "clear") -> void:
	if btn == null:
		return
	apply_pill_button(btn, tokens, false, radius)
	if not icon_name.is_empty():
		set_button_icon(btn, icon_name, tokens, false, false)
	var col := danger_color(tokens)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		btn.add_theme_color_override(key, col)


## Filled terracotta button: the one that really deletes something.
static func apply_danger_fill(btn: Button, tokens: Dictionary, radius: int = 18) -> void:
	apply_pill_button(btn, tokens, true, radius)
	var fill := Color("#A9432F")
	for st in ["normal", "hover", "pressed"]:
		var sb := btn.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		sb.bg_color = fill if st == "normal" else (fill.lightened(0.06) if st == "hover" else fill.darkened(0.12))
		sb.border_color = sb.bg_color.darkened(0.08)
		btn.add_theme_stylebox_override(st, sb)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, ON_ACCENT_LIGHT)


static func apply_global_theme(root: Control, tokens: Dictionary) -> void:
	install_default_font()
	if root == null:
		return
	var text_col: Color = tokens.get("text", Color("#241F1A"))
	var muted_col: Color = tokens.get("text_muted", Color("#6E655B"))
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var surface_alt: Color = tokens.get("surface_alt", Color("#EFE8DA"))
	var accent: Color = tokens.get("accent", Color("#3D5A80"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))

	var theme := Theme.new()
	var sans := get_sans_font()
	if sans != null:
		theme.default_font = sans

	# Label
	theme.set_color("font_color", "Label", text_col)

	# LineEdit
	var le_normal := StyleBoxFlat.new()
	le_normal.bg_color = surface_alt
	le_normal.border_color = border
	le_normal.set_border_width_all(1)
	le_normal.set_corner_radius_all(12)
	le_normal.content_margin_left = 12
	le_normal.content_margin_right = 12
	le_normal.content_margin_top = 6
	le_normal.content_margin_bottom = 6

	var le_focus := le_normal.duplicate() as StyleBoxFlat
	le_focus.border_color = accent
	le_focus.set_border_width_all(2)

	var le_readonly := le_normal.duplicate() as StyleBoxFlat
	le_readonly.bg_color = Color(surface.r, surface.g, surface.b, 0.65)

	theme.set_stylebox("normal", "LineEdit", le_normal)
	theme.set_stylebox("focus", "LineEdit", le_focus)
	theme.set_stylebox("read_only", "LineEdit", le_readonly)
	theme.set_color("font_color", "LineEdit", text_col)
	theme.set_color("font_placeholder_color", "LineEdit", muted_col)
	theme.set_color("font_uneditable_color", "LineEdit", muted_col)
	theme.set_color("caret_color", "LineEdit", accent)
	theme.set_color("selection_color", "LineEdit", Color(accent.r, accent.g, accent.b, 0.25))

	# Button & OptionButton
	for ctrl_type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", ctrl_type, make_button_style(tokens, "normal", false, 16))
		theme.set_stylebox("hover", ctrl_type, make_button_style(tokens, "hover", false, 16))
		theme.set_stylebox("pressed", ctrl_type, make_button_style(tokens, "pressed", false, 16))
		theme.set_stylebox("disabled", ctrl_type, make_button_style(tokens, "disabled", false, 16))
		theme.set_stylebox("focus", ctrl_type, StyleBoxEmpty.new())
		theme.set_color("font_color", ctrl_type, text_col)
		theme.set_color("font_hover_color", ctrl_type, text_col)
		theme.set_color("font_pressed_color", ctrl_type, text_col)
		theme.set_color("font_focus_color", ctrl_type, text_col)
		theme.set_color("font_disabled_color", ctrl_type, muted_col)
		theme.set_color("icon_normal_color", ctrl_type, text_col)
		theme.set_color("icon_hover_color", ctrl_type, text_col)
		theme.set_color("icon_pressed_color", ctrl_type, text_col)
		theme.set_color("icon_focus_color", ctrl_type, text_col)
		theme.set_color("icon_disabled_color", ctrl_type, muted_col)

	# CheckButton (no dark gray box or blue focus ring)
	var empty_sb := StyleBoxEmpty.new()
	for st_name in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		theme.set_stylebox(st_name, "CheckButton", empty_sb)
	var tog_on := _make_toggle_icon(true, false, tokens)
	var tog_off := _make_toggle_icon(false, false, tokens)
	var tog_on_dis := _make_toggle_icon(true, true, tokens)
	var tog_off_dis := _make_toggle_icon(false, true, tokens)
	theme.set_icon("checked", "CheckButton", tog_on)
	theme.set_icon("unchecked", "CheckButton", tog_off)
	theme.set_icon("checked_disabled", "CheckButton", tog_on_dis)
	theme.set_icon("unchecked_disabled", "CheckButton", tog_off_dis)
	theme.set_icon("checked_mirrored", "CheckButton", tog_on)
	theme.set_icon("unchecked_mirrored", "CheckButton", tog_off)
	theme.set_icon("checked_disabled_mirrored", "CheckButton", tog_on_dis)
	theme.set_icon("unchecked_disabled_mirrored", "CheckButton", tog_off_dis)
	for ic_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_disabled_color"]:
		theme.set_color(ic_name, "CheckButton", Color.WHITE)
	theme.set_color("font_color", "CheckButton", text_col)
	theme.set_color("font_hover_color", "CheckButton", text_col)
	theme.set_color("font_pressed_color", "CheckButton", text_col)
	theme.set_color("font_focus_color", "CheckButton", text_col)
	theme.set_color("font_hover_pressed_color", "CheckButton", text_col)
	theme.set_color("font_disabled_color", "CheckButton", muted_col)

	# ProgressBar
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = surface_alt
	pb_bg.border_color = border
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(8)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = accent
	pb_fill.set_corner_radius_all(8)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)
	theme.set_color("font_color", "ProgressBar", text_col)

	# PopupMenu
	var pm_hover := StyleBoxFlat.new()
	pm_hover.bg_color = surface_alt
	pm_hover.set_corner_radius_all(8)
	theme.set_stylebox("panel", "PopupMenu", make_paper_card(tokens, 12))
	theme.set_stylebox("hover", "PopupMenu", pm_hover)
	theme.set_color("font_color", "PopupMenu", text_col)
	theme.set_color("font_hover_color", "PopupMenu", text_col)
	theme.set_color("font_disabled_color", "PopupMenu", muted_col)

	# ScrollBars
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(surface_alt.r, surface_alt.g, surface_alt.b, 0.45)
	sb_track.set_corner_radius_all(4)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(border.r, border.g, border.b, 0.9)
	sb_grab.set_corner_radius_all(4)
	var sb_grab_hi := StyleBoxFlat.new()
	sb_grab_hi.bg_color = accent
	sb_grab_hi.set_corner_radius_all(4)
	# A scroll bar is only as thick as its styles' margins; without them it is 0 wide.
	for sb in [sb_track, sb_grab, sb_grab_hi]:
		sb.content_margin_left = 2.0
		sb.content_margin_right = 2.0
	theme.set_constant("scrollbar_h_separation", "ScrollContainer", 8)
	for sb_type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", sb_type, sb_track)
		theme.set_stylebox("scroll_focus", sb_type, sb_track)
		theme.set_stylebox("grabber", sb_type, sb_grab)
		theme.set_stylebox("grabber_highlight", sb_type, sb_grab_hi)
		theme.set_stylebox("grabber_pressed", sb_type, sb_grab_hi)

	root.theme = theme


static func _make_toggle_icon(is_on: bool, is_disabled: bool, tokens: Dictionary) -> ImageTexture:
	var bg_col: Color = tokens.get("bg", Color("#F5F0E6"))
	var is_dark := bg_col.get_luminance() < 0.5
	var accent: Color = tokens.get("accent", Color("#6F9FC9") if is_dark else Color("#2C4E75"))
	var track_col: Color
	var border_col: Color
	if is_on:
		track_col = Color(accent.r, accent.g, accent.b, 1.0)
		border_col = track_col.darkened(0.18)
	elif is_dark:
		track_col = Color("#4A423B")
		border_col = Color("#62584E")
	else:
		track_col = Color("#CFC5B7")
		border_col = Color("#B5A897")

	var cache_key := "%d|%d|%s|%s" % [1 if is_on else 0, 1 if is_disabled else 0, track_col.to_html(false), border_col.to_html(false)]
	if _toggle_icon_cache.has(cache_key):
		return _toggle_icon_cache[cache_key] as ImageTexture

	var w := 104
	var h := 56
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var cy := float(h) * 0.5
	var pill_r := 25.0
	var border_w := 2.0
	var left_cx := 28.0
	var right_cx := float(w) - 28.0
	var knob_cx := right_cx if is_on else left_cx
	var knob_cy := cy
	var knob_r := 19.5
	var knob_col := Color("#FAF7F2")
	var shadow_col := Color(0.0, 0.0, 0.0, 0.20 if is_dark else 0.14)
	var rim_col := Color(0.0, 0.0, 0.0, 0.10)
	var opacity := 0.5 if is_disabled else 1.0

	for y in range(h):
		var py := float(y) + 0.5
		for x in range(w):
			var px := float(x) + 0.5
			# Capsule SDF for track
			var clamped_x := clampf(px, left_cx, right_cx)
			var track_dist := Vector2(px - clamped_x, py - cy).length() - pill_r
			var track_alpha := clampf(0.5 - track_dist, 0.0, 1.0)
			if track_alpha <= 0.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			# Subtle 1px (2px at 2x) border inside the capsule edge
			var inner_border := clampf(0.5 - (track_dist + border_w), 0.0, 1.0)
			var col := border_col.lerp(track_col, inner_border)
			col.a = track_alpha

			# Soft drop shadow under knob
			var sh_dist := Vector2(px - knob_cx, py - (knob_cy + 1.8)).length() - (knob_r + 1.0)
			var sh_a := clampf(0.5 - sh_dist, 0.0, 1.0) * shadow_col.a
			if sh_a > 0.0:
				col = Color(
					col.r * (1.0 - sh_a) + shadow_col.r * sh_a,
					col.g * (1.0 - sh_a) + shadow_col.g * sh_a,
					col.b * (1.0 - sh_a) + shadow_col.b * sh_a,
					col.a
				)

			# Knob with crisp hairline rim
			var k_dist := Vector2(px - knob_cx, py - knob_cy).length() - knob_r
			var k_outer_a := clampf(0.5 - (k_dist - 0.8), 0.0, 1.0)
			if k_outer_a > 0.0:
				var k_inner_a := clampf(0.5 - k_dist, 0.0, 1.0)
				var rim_a := (k_outer_a - k_inner_a) * rim_col.a
				if rim_a > 0.0:
					col = Color(
						col.r * (1.0 - rim_a) + rim_col.r * rim_a,
						col.g * (1.0 - rim_a) + rim_col.g * rim_a,
						col.b * (1.0 - rim_a) + rim_col.b * rim_a,
						maxf(col.a, rim_a)
					)
				if k_inner_a > 0.0:
					col = Color(
						col.r * (1.0 - k_inner_a) + knob_col.r * k_inner_a,
						col.g * (1.0 - k_inner_a) + knob_col.g * k_inner_a,
						col.b * (1.0 - k_inner_a) + knob_col.b * k_inner_a,
						maxf(col.a, k_inner_a)
					)

			col.a *= opacity
			img.set_pixel(x, y, col)

	img.resize(52, 28, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_toggle_icon_cache[cache_key] = tex
	return tex


static func is_phone_portrait(control: Control = null) -> bool:
	var vp := Vector2.ZERO
	if control != null and control.is_inside_tree():
		vp = control.get_viewport_rect().size
	else:
		vp = Vector2(DisplayServer.window_get_size())
	return vp.x > 0.0 and vp.y > vp.x and vp.x < 600.0


static func is_compact(control: Control = null) -> bool:
	var vp := Vector2.ZERO
	if control != null and control.is_inside_tree():
		vp = control.get_viewport_rect().size
	else:
		vp = Vector2(DisplayServer.window_get_size())
	return vp.x > 0.0 and vp.x < 720.0


static func configure_device_viewport(tree: SceneTree) -> void:
	if OS.get_name() != "iOS" or tree == null or tree.root == null:
		return
	var screen_px := Vector2(DisplayServer.screen_get_size())
	var dpi_scale := maxf(1.0, DisplayServer.screen_get_scale())
	var short_pt := minf(screen_px.x, screen_px.y) / dpi_scale
	var long_pt := maxf(screen_px.x, screen_px.y) / dpi_scale
	if short_pt < 600.0:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
		var target_w := maxi(375, int(round(short_pt)))
		var target_h := maxi(667, int(round(long_pt)))
		tree.root.content_scale_size = Vector2i(target_w, target_h)
		tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		tree.root.content_scale_factor = 1.0
	else:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		var fit := func() -> void:
			var base := tablet_base_size(Vector2(DisplayServer.window_get_size()) / dpi_scale)
			if tree.root.content_scale_size != base:
				tree.root.content_scale_size = base
		fit.call()
		tree.root.size_changed.connect(fit)


## A whole iPad screen shows the 1180x820 layout, a little larger on a big iPad. Newer
## iPadOS may put the app in a narrow or upright window: there the pages are laid out for
## the room they have, at normal size, instead of shrinking the wide layout into it.
static func tablet_base_size(window_pt: Vector2) -> Vector2i:
	if window_pt.x >= 1000.0 and window_pt.y >= 700.0 and window_pt.x > window_pt.y:
		return Vector2i(1180, 820)
	return Vector2i(maxi(375, int(round(window_pt.x))), maxi(560, int(round(window_pt.y))))


const LARGER_TEXT_PHONE := 1.12
const LARGER_TEXT_PAD := 1.16


static func apply_text_size(tree: SceneTree, larger: bool) -> void:
	if tree == null or tree.root == null:
		return
	var short_side := minf(tree.root.size.x, tree.root.size.y) / (maxf(1.0, DisplayServer.screen_get_scale()) if OS.get_name() == "iOS" else 1.0)
	# The pages need 350 pt across, so the narrowest phones grow a little less.
	var factor := LARGER_TEXT_PAD if short_side >= 600.0 else clampf(short_side / 350.0, 1.0, LARGER_TEXT_PHONE)
	tree.root.content_scale_factor = factor if larger else 1.0


static func get_safe_insets(control: Control) -> Dictionary:
	var left := 0.0
	var top := 0.0
	var right := 0.0
	var bottom := 0.0

	if control != null and control.is_inside_tree():
		var vp_size := control.get_viewport_rect().size
		var win_size := Vector2(DisplayServer.window_get_size())
		var win_pos := Vector2(DisplayServer.window_get_position())
		var safe_rect := DisplayServer.get_display_safe_area()
		if vp_size.x > 0.0 and vp_size.y > 0.0 and win_size.x > 0.0 and win_size.y > 0.0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var win_rect := Rect2(win_pos, win_size)
			var inter := win_rect.intersection(Rect2(Vector2(safe_rect.position), Vector2(safe_rect.size)))
			if inter.size.x > 0.0 and inter.size.y > 0.0:
				var scale_x := vp_size.x / win_size.x
				var scale_y := vp_size.y / win_size.y
				left = maxf(0.0, (inter.position.x - win_rect.position.x) * scale_x)
				top = maxf(0.0, (inter.position.y - win_rect.position.y) * scale_y)
				right = maxf(0.0, (win_rect.end.x - inter.end.x) * scale_x)
				bottom = maxf(0.0, (win_rect.end.y - inter.end.y) * scale_y)

	if OS.get_name() == "iOS":
		var screen_px := Vector2(DisplayServer.screen_get_size())
		var dpi_scale := maxf(1.0, DisplayServer.screen_get_scale())
		var short_pt := minf(screen_px.x, screen_px.y) / dpi_scale
		if short_pt < 600.0 and is_phone_portrait(control):
			# Tall screens have a notch or an island; the others only a status bar.
			var notched := maxf(screen_px.x, screen_px.y) >= 2.0 * minf(screen_px.x, screen_px.y)
			top = maxf(top, 59.0 if notched else 20.0)
			bottom = maxf(bottom, 34.0 if notched else 12.0)
		elif short_pt < 600.0:
			left = maxf(left, 44.0)
			right = maxf(right, 44.0)
			bottom = maxf(bottom, 21.0)
		else:
			top = maxf(top, 18.0)
			bottom = maxf(bottom, 16.0)

	return {
		"left": left,
		"top": top,
		"right": right,
		"bottom": bottom,
	}


static func apply_safe_margin(margin: MarginContainer, insets: Dictionary, base_left: int = 0, base_top: int = 0, base_right: int = 0, base_bottom: int = 0) -> void:
	if margin == null:
		return
	margin.add_theme_constant_override("margin_left", base_left + int(round(float(insets.get("left", 0.0)))))
	margin.add_theme_constant_override("margin_top", base_top + int(round(float(insets.get("top", 0.0)))))
	margin.add_theme_constant_override("margin_right", base_right + int(round(float(insets.get("right", 0.0)))))
	margin.add_theme_constant_override("margin_bottom", base_bottom + int(round(float(insets.get("bottom", 0.0)))))
