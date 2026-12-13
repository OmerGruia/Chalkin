extends RefCounted
class_name UITheme

## Reusable Warm-Tactile Light & Studio Night StyleBoxFlat builders and helpers.


static func make_frosted_pill(tokens: Dictionary, radius: int = 28) -> StyleBoxFlat:
	var surface: Color = tokens.get("surface", Color("#FAF7F2"))
	var border: Color = tokens.get("border", Color("#D9CEBE"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(surface.r, surface.g, surface.b, 0.92)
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
	var primary_fg := Color("#FAF7F2")

	btn.add_theme_stylebox_override("normal", make_button_style(tokens, "normal", primary, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(tokens, "hover", primary, radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(tokens, "pressed", primary, radius))
	btn.add_theme_stylebox_override("disabled", make_button_style(tokens, "disabled", primary, radius))
	btn.add_theme_stylebox_override("focus", make_button_style(tokens, "hover", primary, radius))

	var fg := primary_fg if primary else text_col
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", muted_col)
