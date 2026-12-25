extends PanelContainer
class_name AtlasCard

signal open_requested(canvas_dir: String)
signal unlock_early_toggled
signal unlock_coins_requested(canvas_id: String, region_count: int)
signal unlock_ad_requested(canvas_id: String)

const DifficultyTier := preload("res://scenes/atlas/difficulty_tier.gd")
# On an iPad a wide picture is cut to a banner, so the row does not fill the screen.
const WIDE_ART_MAX := 400.0
const ORGANIC_TILTS := [-0.8, 0.5, -0.5]

var _canvas_dir: String = ""
var _canvas_id: String = ""
var _region_count: int = 0
var _is_locked: bool = false
var _unlocking: bool = false
var _unlock_row: HBoxContainer = null
var _shader_mat: ShaderMaterial
var _title_label: Label
var _badge_label: Label
var _progress_label: Label
var _rec_label: Label
var _unlock_btn: Button
var _thumb_rect: TextureRect = null
var _reduced_motion: bool = false
var _base_rotation_deg: float = 0.0
var _is_hero_card: bool = false
# A Grand Canvas: the card is a wide banner.
var _is_wide: bool = false


func _ready() -> void:
	CardPress.attach(self, _trigger_open)


func set_thumb_texture(tex: Texture2D) -> void:
	if is_instance_valid(_thumb_rect):
		_thumb_rect.texture = tex


func setup(
	item: Dictionary,
	tex: Texture2D,
	paper_grain_tex: Texture2D,
	reveal_shader: Shader,
	progress: float,
	tier2_unlocked: bool,
	animate_from_zero: bool,
	tokens: Dictionary,
	reduced_motion: bool,
	order_index: int = 0,
	is_locked: bool = false,
	unlock_cost: int = 25
) -> void:
	_canvas_dir = str(item.get("dir", ""))
	_canvas_id = str(item.get("id", ""))
	_region_count = int(item.get("region_count", 0))
	_is_locked = is_locked
	_is_wide = bool(item.get("is_boss", false)) and not bool(item.get("in_grid", false))
	_reduced_motion = reduced_motion
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_PASS

	if bool(item.get("has_art_color", false)):
		_is_hero_card = true
		_setup_hero_card(item, tex, progress, tokens)
		if animate_from_zero and progress >= 0.999:
			_hide_frame_for_glint()
		return
	_is_hero_card = false

	var is_phone := UITheme.is_phone_portrait(self)
	custom_minimum_size = Vector2(0, 320) if is_phone else Vector2(300, 380)

	var card_style := UITheme.make_paper_card(tokens, 10)
	card_style.shadow_color = Color(0.23, 0.18, 0.14, 0.13)
	card_style.shadow_size = 12
	card_style.shadow_offset = Vector2(0, 5)
	add_theme_stylebox_override("panel", card_style)

	var idx := int(item.get("order_index", order_index))
	_base_rotation_deg = 0.0 if reduced_motion else float(ORGANIC_TILTS[posmod(idx, ORGANIC_TILTS.size())])
	rotation_degrees = _base_rotation_deg
	if not resized.is_connected(_on_card_resized):
		resized.connect(_on_card_resized)
	_on_card_resized()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := 14 if is_phone else 18
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", pad)
	margin.add_theme_constant_override("margin_bottom", pad)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	var tier := int(item.get("tier", 1))
	_badge_label = Label.new()
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label.text = str(item.get("badge", "Easy"))
	_badge_label.add_theme_font_size_override("font_size", 13)
	_badge_label.add_theme_color_override("font_color", tokens["accent"])
	_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_badge_label)

	var is_complete := progress >= 0.999
	if not is_complete:
		_progress_label = Label.new()
		_progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pct := int(round(clampf(progress, 0.0, 1.0) * 100.0))
		if pct > 0:
			_progress_label.text = "%d%% done" % pct
		elif progress > 0.001:
			_progress_label.text = "In progress"
		else:
			_progress_label.text = ""
		_progress_label.add_theme_font_size_override("font_size", 13)
		_progress_label.add_theme_color_override("font_color", tokens["text_muted"])
		top_row.add_child(_progress_label)

	# Botanical hairline mat frame around artwork thumbnail
	var mat_frame := PanelContainer.new()
	mat_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mat_frame.custom_minimum_size = Vector2(0, 190) if is_phone else Vector2(220, 215)
	var mat_style := StyleBoxFlat.new()
	var surface_alt: Color = tokens.get("surface_alt", Color("#EFE8DA"))
	var border_col: Color = tokens.get("border", Color("#D9CEBE"))
	mat_style.bg_color = Color(surface_alt.r, surface_alt.g, surface_alt.b, 0.35)
	mat_style.border_color = Color(border_col.r, border_col.g, border_col.b, 0.85)
	mat_style.set_border_width_all(1)
	mat_style.set_corner_radius_all(4)
	mat_style.content_margin_left = 8
	mat_style.content_margin_right = 8
	mat_style.content_margin_top = 8
	mat_style.content_margin_bottom = 8
	mat_frame.add_theme_stylebox_override("panel", mat_style)
	vbox.add_child(mat_frame)

	var thumb_layer := Control.new()
	thumb_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thumb_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mat_frame.add_child(thumb_layer)

	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if tex != null:
		thumb.texture = tex
	if is_locked:
		thumb.modulate.a = 0.72

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = reveal_shader
	_shader_mat.set_shader_parameter("paper_grain_tex", paper_grain_tex)
	_shader_mat.set_shader_parameter("bleached_paper_rgb", tokens["paper_rgb"])
	_shader_mat.set_shader_parameter("reduced_motion", reduced_motion)
	thumb.material = _shader_mat
	thumb_layer.add_child(thumb)
	_thumb_rect = thumb

	if is_complete:
		var wax_seal := _build_wax_seal()
		thumb_layer.add_child(wax_seal)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = str(item.get("title", "Canvas"))
	UITheme.apply_serif_title(_title_label, 20 if is_phone else 24)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(_title_label)

	var sub := Label.new()
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.text = str(item.get("subtitle", ""))
	sub.add_theme_font_size_override("font_size", 13 if is_phone else 15)
	sub.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(sub)

	if is_locked:
		_unlock_row = HBoxContainer.new()
		_unlock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_unlock_row.add_theme_constant_override("separation", 8)
		vbox.add_child(_unlock_row)

		var coins_btn := Button.new()
		coins_btn.name = "UnlockCoinsButton"
		coins_btn.text = "Unlock · %d" % unlock_cost
		coins_btn.icon = UITheme.coin_texture()
		coins_btn.add_theme_constant_override("icon_max_width", 18)
		coins_btn.custom_minimum_size = Vector2(0, 44 if is_phone else 40)
		coins_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coins_btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		coins_btn.add_theme_color_override("icon_hover_color", Color.WHITE)
		coins_btn.add_theme_color_override("icon_pressed_color", Color.WHITE)
		UITheme.apply_pill_button(coins_btn, tokens, true, 16)
		UITheme.attach_button_feedback(coins_btn)
		coins_btn.pressed.connect(func() -> void:
			unlock_coins_requested.emit(_canvas_id, _region_count)
		)
		_unlock_row.add_child(coins_btn)

		var ad_btn := Button.new()
		ad_btn.name = "UnlockAdButton"
		ad_btn.text = "Unlock · Pass" if GameState.has_studio_pass() else "Studio Pass"
		ad_btn.custom_minimum_size = Vector2(0, 44 if is_phone else 40)
		ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_pill_button(ad_btn, tokens, false, 16)
		UITheme.attach_button_feedback(ad_btn)
		ad_btn.pressed.connect(func() -> void:
			unlock_ad_requested.emit(_canvas_id)
		)
		_unlock_row.add_child(ad_btn)
	elif tier >= 2 and not tier2_unlocked and not GameState.all_worlds_unlocked_for_preview:
		var lock_row := HBoxContainer.new()
		lock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_row.add_theme_constant_override("separation", 8)
		vbox.add_child(lock_row)

		_rec_label = Label.new()
		_rec_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rec_label.text = "Recommended: 2 Tier 1 completions"
		_rec_label.add_theme_font_size_override("font_size", 11)
		_rec_label.add_theme_color_override("font_color", tokens["text_muted"])
		_rec_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock_row.add_child(_rec_label)

		_unlock_btn = Button.new()
		_unlock_btn.text = "Unlock Early"
		_unlock_btn.custom_minimum_size = Vector2(96, 28)
		_unlock_btn.pressed.connect(_on_unlock_early_pressed)
		UITheme.apply_pill_button(_unlock_btn, tokens, false, 14)
		lock_row.add_child(_unlock_btn)

	animate_reveal(progress, animate_from_zero, reduced_motion)


## Inner frame lines of a finished painting. Breeze: a plain line. Relaxing:
## small corner brackets. Masterpiece: double line, ornate corners, slow shimmer.
class _GildedFrameOverlay extends Control:
	const SHIMMER := "shader_type canvas_item;
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	float d = fract((pos.x + pos.y * 0.6) / 1100.0 - TIME / 6.0);
	float band = smoothstep(0.42, 0.5, d) * smoothstep(0.58, 0.5, d);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.90), band * 0.9);
	COLOR.a = min(1.0, COLOR.a + band * 0.3 * COLOR.a);
}"
	static var _shimmer_mat: ShaderMaterial = null
	var _tier := 1

	func _init(tier: int, shimmer: bool) -> void:
		_tier = tier
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if shimmer and tier == 2:
			if _shimmer_mat == null:
				_shimmer_mat = ShaderMaterial.new()
				_shimmer_mat.shader = Shader.new()
				_shimmer_mat.shader.code = SHIMMER
			material = _shimmer_mat

	func _diamond(c: Vector2, d: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -d), c + Vector2(d, 0.0), c + Vector2(0.0, d), c + Vector2(-d, 0.0),
		]), col)

	func _draw() -> void:
		if size.x < 40.0 or size.y < 40.0:
			return
		var look: Dictionary = DifficultyTier.FRAMES[_tier]
		var light: Color = look["light"]
		var rich: Color = look["rich"]
		var r := Rect2(Vector2.ZERO, size).grow(-7.0)
		draw_rect(r, light, false, 1.4, true)
		if _tier == 0:
			return
		if _tier == 2:
			draw_rect(r.grow(-4.0), rich, false, 1.2, true)
		var arm := 24.0 if _tier == 2 else 12.0
		for c in [
			[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)],
			[Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)],
		]:
			var p: Vector2 = c[0]
			var dir: Vector2 = c[1]
			var w := 3.4 if _tier == 2 else 2.4
			draw_line(p, p + Vector2(dir.x * arm, 0), rich, w, true)
			draw_line(p, p + Vector2(0, dir.y * arm), rich, w, true)
			if _tier == 2:
				_diamond(p + dir * 9.0, 4.4, rich)
				_diamond(p + dir * 9.0, 2.2, light)
				_diamond(p + Vector2(dir.x * (arm + 4.0), 0), 2.6, light)
				_diamond(p + Vector2(0, dir.y * (arm + 4.0)), 2.6, light)


class _ProgressLine extends Control:
	var share := 0.0
	var track := Color.WHITE
	var fill := Color.BLACK

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), track)
		var h := size.y - 2.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(fill, 0.18)
		draw_style_box(sb, Rect2(0, 2, size.x, h))
		sb.bg_color = fill
		sb.corner_radius_top_right = int(h * 0.5)
		sb.corner_radius_bottom_right = int(h * 0.5)
		draw_style_box(sb, Rect2(0, 2, maxf(h, size.x * share), h))


const GLINT := "shader_type canvas_item;
uniform float at = -0.4;
void fragment() {
	float d = UV.x * 0.8 + UV.y * 0.45 - at;
	float band = smoothstep(0.16, 0.0, abs(d));
	COLOR = vec4(1.0, 0.95, 0.78, band * 0.55);
}"


## A painting just finished: back in the list its frame is not there yet.
func _hide_frame_for_glint() -> void:
	if _reduced_motion or DisplayServer.get_name() == "headless":
		return
	set_meta("frame_pending", true)
	for n in ["GildedFrameOverlay", "WaxSeal"]:
		var c := find_child(n, true, false) as Control
		if c != null:
			c.modulate.a = 0.0
	var sb := get_theme_stylebox("panel") as StyleBoxFlat
	set_meta("frame_color", sb.border_color)
	sb.border_color = sb.bg_color


## The frame fades in and one gold glint crosses the picture.
func play_framed_moment() -> void:
	if not has_meta("frame_pending"):
		return
	remove_meta("frame_pending")
	var tw := create_tween().set_parallel(true)
	var sb := get_theme_stylebox("panel") as StyleBoxFlat
	tw.tween_property(sb, "border_color", get_meta("frame_color"), 0.4).set_trans(Tween.TRANS_SINE)
	var filigree := find_child("GildedFrameOverlay", true, false) as Control
	if filigree != null:
		tw.tween_property(filigree, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	var seal := find_child("WaxSeal", true, false) as Control
	if seal != null:
		seal.pivot_offset = seal.size * 0.5
		seal.scale = Vector2(1.5, 1.5)
		tw.tween_property(seal, "modulate:a", 1.0, 0.12).set_delay(0.3)
		tw.tween_property(seal, "scale", Vector2.ONE, 0.22).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glint := ColorRect.new()
	glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GLINT
	glint.material = mat
	find_child("ArtArea", true, false).add_child(glint)
	glint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("at", v), -0.2, 1.45, 0.75).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(glint.queue_free)


func _setup_hero_card(item: Dictionary, tex: Texture2D, progress: float, tokens: Dictionary) -> void:
	var is_phone := UITheme.is_phone_portrait(self)
	custom_minimum_size = Vector2(140, 236) if is_phone else Vector2(210, 300)
	_base_rotation_deg = 0.0
	rotation_degrees = 0.0
	if not resized.is_connected(_on_card_resized):
		resized.connect(_on_card_resized)
	_on_card_resized()

	var is_complete := progress >= 0.999
	var tier := DifficultyTier.tier_of(item)
	var frame: Dictionary = DifficultyTier.FRAMES[tier]
	var card_style := StyleBoxFlat.new()
	# Paper, not the dark mat: this shows through the art whenever the card fades.
	card_style.bg_color = tokens.get("surface", Color("#FAF7F2"))
	if is_complete:
		# Finished paintings get a frame by difficulty: oak, silver or gold.
		card_style.border_color = frame["border"]
		card_style.set_border_width_all(int(frame["width"]))
		card_style.set_content_margin_all(3)
		card_style.set_corner_radius_all(18)
		card_style.shadow_color = frame["glow"]
		card_style.shadow_size = 18
		card_style.shadow_offset = Vector2(0, 4)
	else:
		var border_col: Color = tokens.get("border", Color("#D9CEBE"))
		card_style.border_color = Color(border_col.r, border_col.g, border_col.b, 0.55)
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(16)
		card_style.shadow_color = Color(0.14, 0.11, 0.09, 0.14)
		card_style.shadow_size = 12
		card_style.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", card_style)

	var root_ctrl := Control.new()
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_ctrl)

	# The picture and the caption round their own corners to sit inside the card's.
	var corner := 13.0 if is_complete else 15.0
	var thumb := RoundedArt.new(Vector4(corner, corner, 0.0, 0.0))
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if tex != null:
		thumb.texture = tex
	var art_area := Control.new()
	art_area.name = "ArtArea"
	art_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(art_area)
	art_area.add_child(thumb)
	_thumb_rect = thumb

	# Name and difficulty sit on a paper strip under the picture, never on it.
	var paper: Color = tokens.get("surface", Color("#FAF7F2"))
	var night := paper.get_luminance() < 0.4
	var ink: Color = tokens.get("text", Color("#2B2520"))
	var cap_h := 50.0 if is_phone else 58.0
	art_area.offset_bottom = -cap_h
	var caption := PanelContainer.new()
	caption.name = "CardCaption"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -cap_h
	var cap_style := StyleBoxFlat.new()
	cap_style.bg_color = paper
	cap_style.corner_radius_bottom_left = int(corner)
	cap_style.corner_radius_bottom_right = int(corner)
	if is_complete:
		cap_style.border_width_top = 2
		cap_style.border_color = frame["border"]
	cap_style.content_margin_left = 10 if is_phone else 13
	cap_style.content_margin_right = 10 if is_phone else 13
	cap_style.content_margin_top = 4
	cap_style.content_margin_bottom = 6
	caption.add_theme_stylebox_override("panel", cap_style)
	root_ctrl.add_child(caption)

	var bvbox := VBoxContainer.new()
	bvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bvbox.add_theme_constant_override("separation", 1)
	caption.add_child(bvbox)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = str(item.get("title", "Canvas"))
	# One line keeps every card the same height; long titles shrink to fit.
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.clip_text = true
	UITheme.apply_serif_title(_title_label, 15 if is_phone else 17)
	_title_label.add_theme_color_override("font_color", ink)
	_title_label.resized.connect(_fit_title.bind(15 if is_phone else 17))
	bvbox.add_child(_title_label)

	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override("separation", 6)
	bvbox.add_child(meta_row)

	meta_row.add_child(DifficultyTier.new(tier, night))
	_badge_label = Label.new()
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label.text = str(item.get("difficulty", item.get("badge", "Relaxing")))
	if bool(item.get("is_boss", false)):
		_badge_label.text = "Grand Canvas · %d shapes" % _region_count if _is_wide else "Grand Canvas"
	_badge_label.add_theme_font_size_override("font_size", 11 if is_phone else 12)
	_badge_label.add_theme_color_override("font_color", (DifficultyTier.ON_DARK if night else DifficultyTier.ON_LIGHT)[tier])
	_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(_badge_label)

	if is_complete:
		var framed_lbl := Label.new()
		framed_lbl.name = "FramedBadge"
		framed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		framed_lbl.text = "★" if is_phone else "★ Framed"
		framed_lbl.add_theme_font_size_override("font_size", 11 if is_phone else 12)
		framed_lbl.add_theme_color_override("font_color", frame["text"] if night else (frame["border"] as Color).darkened(0.42))
		meta_row.add_child(framed_lbl)

		var filigree := _GildedFrameOverlay.new(tier, not _reduced_motion)
		filigree.name = "GildedFrameOverlay"
		filigree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_area.add_child(filigree)

		var wax_seal := _build_wax_seal()
		if is_phone:
			wax_seal.custom_minimum_size = Vector2(26, 26)
			wax_seal.offset_left = -36.0
			wax_seal.offset_top = 10.0
			wax_seal.offset_right = -10.0
			wax_seal.offset_bottom = 36.0
		else:
			wax_seal.offset_left = -46.0
			wax_seal.offset_top = 14.0
			wax_seal.offset_right = -14.0
			wax_seal.offset_bottom = 46.0
		art_area.add_child(wax_seal)
	elif progress > 0.001:
		_progress_label = Label.new()
		_progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pct := int(round(clampf(progress, 0.0, 1.0) * 100.0))
		_progress_label.text = "%d%%" % pct if pct > 0 else "<1%"
		_progress_label.add_theme_font_size_override("font_size", 11 if is_phone else 12)
		_progress_label.add_theme_color_override("font_color", Color("#F2CC8F") if night else Color("#9A5238"))
		meta_row.add_child(_progress_label)
		# How far along it is, on the seam between picture and caption.
		var bar := _ProgressLine.new()
		bar.name = "ProgressLine"
		bar.share = clampf(progress, 0.03, 1.0)
		bar.track = paper
		bar.fill = tokens["accent"]
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_area.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = -6.0


func _build_wax_seal() -> PanelContainer:
	var seal := PanelContainer.new()
	seal.name = "WaxSeal"
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.custom_minimum_size = Vector2(32, 32)
	seal.anchor_left = 1.0
	seal.anchor_right = 1.0
	seal.anchor_top = 0.0
	seal.anchor_bottom = 0.0
	seal.offset_left = -36.0
	seal.offset_top = 4.0
	seal.offset_right = -4.0
	seal.offset_bottom = 36.0

	var seal_style := StyleBoxFlat.new()
	seal_style.bg_color = Color("#C46B50")
	seal_style.border_color = Color(0.98, 0.94, 0.90, 0.55)
	seal_style.set_border_width_all(1)
	seal_style.set_corner_radius_all(16)
	seal_style.shadow_size = 4
	seal_style.shadow_color = Color(0.18, 0.10, 0.06, 0.22)
	seal_style.shadow_offset = Vector2(0, 2)
	seal.add_theme_stylebox_override("panel", seal_style)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_child(center)

	var icon_rect := TextureRect.new()
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.custom_minimum_size = Vector2(16, 16)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.modulate = Color("#FAF7F2")
	var check_tex := UITheme.load_icon("check")
	if check_tex != null:
		icon_rect.texture = check_tex
	center.add_child(icon_rect)

	return seal


func _fit_title(max_size: int) -> void:
	var font := _title_label.get_theme_font("font")
	var fs := max_size
	while fs > 10 and font.get_string_size(_title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _title_label.size.x:
		fs -= 1
	if _title_label.get_theme_font_size("font_size") != fs:
		_title_label.add_theme_font_size_override("font_size", fs)


## The minimum size of a painting card this wide.
static func hero_card_size(width: float, is_phone: bool, wide: bool = false) -> Vector2:
	if wide:
		return Vector2(140.0 if is_phone else 210.0, minf(round(width * 9.0 / 16.0), WIDE_ART_MAX) + (50.0 if is_phone else 58.0))
	# Paintings are 3:4, so this shows almost the whole picture plus the caption.
	var h := clampf(round(width * 1.27) + (50.0 if is_phone else 58.0), 220.0 if is_phone else 300.0, 480.0)
	return Vector2(140.0 if is_phone else 210.0, h)


func _on_card_resized() -> void:
	pivot_offset = size * 0.5
	if _is_hero_card and size.x > 40.0:
		var is_phone := UITheme.is_phone_portrait(self)
		var min_w := 140.0 if is_phone else custom_minimum_size.x
		var target_h := hero_card_size(size.x, is_phone, _is_wide).y
		if absf(custom_minimum_size.y - target_h) > 8.0 or absf(custom_minimum_size.x - min_w) > 1.0:
			set_deferred("custom_minimum_size", Vector2(min_w, target_h))


func animate_reveal(target_progress: float, animate_from_zero: bool, reduced_motion: bool) -> void:
	if _shader_mat == null:
		return
	var clamped := clampf(target_progress, 0.0, 1.0)
	if animate_from_zero and not reduced_motion and clamped > 0.0:
		_shader_mat.set_shader_parameter("reveal_progress", 0.0)
		var tween := create_tween()
		tween.tween_method(_set_reveal_progress, 0.0, clamped, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_shader_mat.set_shader_parameter("reveal_progress", clamped)


func _set_reveal_progress(val: float) -> void:
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("reveal_progress", val)


func _trigger_open() -> void:
	if _unlocking or _canvas_dir.is_empty():
		return
	if _is_locked:
		if _unlock_row != null:
			UITheme.pulse_scale(_unlock_row, 1.05, 0.16)
		AudioManager.play_button_tap()
		return
	UITheme.trigger_haptic(10, 0.3)
	IOSBridge.trigger_haptic("light")
	open_requested.emit(_canvas_dir)


func _on_unlock_early_pressed() -> void:
	unlock_early_toggled.emit()


func play_unlock_ceremony(on_done: Callable) -> void:
	if _unlocking:
		return
	_unlocking = true
	if _reduced_motion or DisplayServer.get_name() == "headless":
		if on_done.is_valid():
			on_done.call()
		return
	if _unlock_row != null:
		for ch in _unlock_row.get_children():
			if ch is Button:
				(ch as Button).disabled = true
	var tw := create_tween()
	tw.set_parallel(true)
	if _unlock_row != null:
		tw.tween_property(_unlock_row, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if _thumb_rect != null:
		tw.tween_property(_thumb_rect, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		if on_done.is_valid():
			on_done.call()
	)
