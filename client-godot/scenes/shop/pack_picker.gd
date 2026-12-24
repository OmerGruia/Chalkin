extends CanvasLayer
class_name PackPicker
## Reusable "choose a free pack" sheet (welcome gift, launch-promo bonus picks).
##
## Two steps on one paper card:
##   list    - scrollable rows of packs (cover, title, painting count);
##   confirm - a preview strip of the chosen pack and "Unlock <pack> for free?".
## Dismissing (scrim tap, close button, ui_cancel) loses nothing. `pack_chosen`
## is emitted at most once, right after the picker closes itself.
##
## Usage:
##   var p := PackPicker.new()
##   p.setup({packs = GameState.get_unowned_store_packs(), heading = "...", ...})
##   p.pack_chosen.connect(func(pack_id: String) -> void: ...)
##   host.add_child(p)
##
## The host must not keep it in `_iap_modal_layer` (showing a celebration frees
## that layer); it lives on its own layer, outside the rebuilt shop tree.

const _Celebration := preload("res://scenes/shop/unlock_celebration.gd")

signal pack_chosen(pack_id: String)
## "chosen" or "dismiss". Emitted exactly once.
signal closed(action: String)

const LAYER_INDEX := 107
const TEXTURES_PER_FRAME := 3
const TAP_SLOP := 18.0

var eyebrow: String = "A gift for you"
var heading: String = "Choose your free pack"
var subheading: String = "Pick any pack you like. It's yours to keep."
## "%s" is replaced by the pack title.
var confirm_format: String = "Unlock %s for free?"
var confirm_button_text: String = "Unlock Free"
var packs: Array[Dictionary] = []
var texture_loader: Callable = Callable()
## Callable(pack_id: String) -> Array[Dictionary] of {title, thumb_path}.
var canvas_lister: Callable = Callable()

var _closed: bool = false
var _chosen: bool = false
var _step: String = "list"
var _selected: Dictionary = {}
var _is_phone: bool = true
var _tokens: Dictionary = {}

var _root: Control = null
var _scrim: ColorRect = null
var _card: PanelContainer = null
var _body: VBoxContainer = null
var _step_root: VBoxContainer = null
var _close_btn: Button = null
var _confirm_btn: Button = null
var _back_btn: Button = null
var _rows: Array[Control] = []
var _pending_tex: Array[Dictionary] = []
var _content_h: float = 400.0
var _card_w: float = 360.0
var _dismiss_press_pos: Vector2 = Vector2(-1, -1)


func setup(config: Dictionary) -> void:
	eyebrow = str(config.get("eyebrow", eyebrow))
	heading = str(config.get("heading", heading))
	subheading = str(config.get("subheading", subheading))
	confirm_format = str(config.get("confirm_format", confirm_format))
	confirm_button_text = str(config.get("confirm_button_text", confirm_button_text))
	packs.clear()
	var raw: Variant = config.get("packs", [])
	if raw is Array:
		for p in raw:
			if p is Dictionary and not str((p as Dictionary).get("id", "")).is_empty():
				packs.append((p as Dictionary).duplicate(true))
	var loader: Variant = config.get("texture_loader", Callable())
	if loader is Callable:
		texture_loader = loader
	var lister: Variant = config.get("canvas_lister", Callable())
	if lister is Callable:
		canvas_lister = lister


func _ready() -> void:
	layer = LAYER_INDEX
	if name.begins_with("@") or name.is_empty():
		name = "PackPicker"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().gui_release_focus()
	_build()
	_show_list()
	if not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		_root.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- public API

func get_step() -> String:
	return _step


func get_row_count() -> int:
	return _rows.size()


func get_selected_pack_id() -> String:
	return str(_selected.get("id", ""))


func get_confirm_button() -> Button:
	return _confirm_btn if is_instance_valid(_confirm_btn) else null


func get_card() -> Control:
	return _card


func is_closed() -> bool:
	return _closed


## Opens the confirm step for `pack_id`. Returns false for unknown packs.
func select_pack(pack_id: String) -> bool:
	if _closed:
		return false
	for p in packs:
		if str(p.get("id", "")) == pack_id:
			_selected = p
			_show_confirm()
			return true
	return false


func go_back() -> void:
	if _closed or _step == "list":
		return
	_selected = {}
	_show_list()


## Confirms the selected pack: closes (closed("chosen")), then emits
## pack_chosen exactly once, so the host's follow-up sees the picker closed.
func confirm() -> void:
	if _closed or _chosen or _selected.is_empty():
		return
	_chosen = true
	var pid := str(_selected.get("id", ""))
	close("chosen")
	pack_chosen.emit(pid)


func close(action: String = "dismiss") -> void:
	if _closed:
		return
	_closed = true
	for b in [_close_btn, _confirm_btn, _back_btn]:
		if is_instance_valid(b):
			(b as Button).disabled = true
	closed.emit(action)
	if not is_inside_tree() or GameState.reduced_motion or DisplayServer.get_name() == "headless" or not is_instance_valid(_root):
		queue_free()
		return
	# The scrim keeps blocking input until the fade ends and the layer frees.
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


# ---------------------------------------------------------------- build

func _build() -> void:
	_tokens = GameState.get_tokens()
	_root = Control.new()
	_root.name = "PackPickerRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_scrim = ColorRect.new()
	_scrim.name = "PackPickerScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.08, 0.06, 0.05, 0.72)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(_on_scrim_gui_input)
	_root.add_child(_scrim)

	var vp := _root.get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(390, 844)
	_is_phone = vp.x < 600.0 and vp.y > vp.x
	var insets := UITheme.get_safe_insets(_root)
	var outer := 16.0 if _is_phone else 32.0
	var m_left := float(insets.get("left", 0.0)) + outer
	var m_right := float(insets.get("right", 0.0)) + outer
	var m_top := float(insets.get("top", 0.0)) + (20.0 if _is_phone else 28.0)
	var m_bottom := float(insets.get("bottom", 0.0)) + (20.0 if _is_phone else 28.0)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(m_left))
	margin.add_theme_constant_override("margin_right", int(m_right))
	margin.add_theme_constant_override("margin_top", int(m_top))
	margin.add_theme_constant_override("margin_bottom", int(m_bottom))
	_root.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var avail_w := maxf(280.0, vp.x - m_left - m_right)
	var avail_h := maxf(360.0, vp.y - m_top - m_bottom)
	_card_w = minf(avail_w, 540.0)
	var pad := 18.0 if _is_phone else 26.0
	var card_h := minf(avail_h, 700.0 if _is_phone else 640.0)

	_card = PanelContainer.new()
	_card.name = "PackPickerCard"
	_card.custom_minimum_size = Vector2(_card_w, card_h)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(_tokens, 22))
	center.add_child(_card)

	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, int(pad))
	_card.add_child(inner)

	_body = VBoxContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_constant_override("separation", 12)
	inner.add_child(_body)

	# Header: eyebrow + close button, then title and subtitle.
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(top_row)

	var eb := Label.new()
	eb.name = "PackPickerEyebrow"
	eb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eb.text = eyebrow.to_upper()
	eb.add_theme_font_override("font", UITheme.get_sans_semibold_font())
	eb.add_theme_font_size_override("font_size", 11 if _is_phone else 12)
	eb.add_theme_color_override("font_color", WelcomeGift.gift_accent(_tokens))
	top_row.add_child(eb)

	_close_btn = Button.new()
	_close_btn.name = "PackPickerClose"
	_close_btn.custom_minimum_size = Vector2(44, 44)
	_close_btn.tooltip_text = "Close"
	_close_btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(_close_btn, _tokens, false, 22)
	UITheme.set_button_icon(_close_btn, "close", _tokens, false, true)
	UITheme.mark_nav_silent(_close_btn)
	_close_btn.pressed.connect(func() -> void: close("dismiss"))
	top_row.add_child(_close_btn)

	var title := Label.new()
	title.name = "PackPickerHeading"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = heading
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(title, 23 if _is_phone else 27)
	title.add_theme_color_override("font_color", _tokens["text"])
	_body.add_child(title)

	var sub := Label.new()
	sub.name = "PackPickerSubheading"
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.text = subheading
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", _tokens["text_muted"])
	_body.add_child(sub)

	# Everything below the header swaps between the two steps.
	var header_h := 44.0 + 12.0 + (34.0 if _is_phone else 40.0) + 12.0 + (40.0 if _card_w < 420.0 else 22.0) + 12.0
	_content_h = maxf(200.0, card_h - pad * 2.0 - header_h)

	_step_root = VBoxContainer.new()
	_step_root.name = "PackPickerStep"
	_step_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_root.add_theme_constant_override("separation", 12)
	_body.add_child(_step_root)


func _clear_step() -> void:
	_rows.clear()
	_pending_tex.clear()
	_confirm_btn = null
	_back_btn = null
	for ch in _step_root.get_children():
		_step_root.remove_child(ch)
		ch.queue_free()


func _show_list() -> void:
	_step = "list"
	_clear_step()
	var scroll := ScrollContainer.new()
	scroll.name = "PackPickerScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TapGuard.watch(scroll)
	SmoothScroll.attach(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, _content_h)
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_style_slim_scrollbar(scroll.get_v_scroll_bar())
	_step_root.add_child(scroll)

	# Gap between the rows and the slim scrollbar.
	var list_margin := MarginContainer.new()
	list_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_margin.add_theme_constant_override("margin_right", 10)
	scroll.add_child(list_margin)

	var list := VBoxContainer.new()
	list.name = "PackPickerList"
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	list_margin.add_child(list)

	if packs.is_empty():
		var none := Label.new()
		none.mouse_filter = Control.MOUSE_FILTER_IGNORE
		none.text = "You already own every pack."
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.add_theme_color_override("font_color", _tokens["text_muted"])
		list.add_child(none)
		return
	for p in packs:
		var row := _make_row(p)
		list.add_child(row)
		_rows.append(row)


## A 4pt rounded grabber on a transparent track.
func _style_slim_scrollbar(bar: ScrollBar) -> void:
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0)
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	var muted: Color = _tokens["text_muted"]
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(muted.r, muted.g, muted.b, 0.35 if state == "grabber" else 0.55)
		g.set_corner_radius_all(2)
		g.content_margin_left = 2
		g.content_margin_right = 2
		bar.add_theme_stylebox_override(state, g)
	bar.custom_minimum_size.x = 4


func _make_row(pack: Dictionary) -> Control:
	var pid := str(pack.get("id", ""))
	var accent := Color.html(str(pack.get("accent_hex", "#5B8A78")))
	var canvases := _list_canvases(pid)
	var count := canvases.size() if canvases.size() > 0 else int(pack.get("expected_count", 0))
	var thumb_h := 60.0 if _is_phone else 68.0

	var row := PanelContainer.new()
	row.name = "PackRow_%s" % pid
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.custom_minimum_size = Vector2(0, thumb_h + 16.0)
	row.set_meta("pack_id", pid)
	var normal := _row_style(false)
	var pressed := _row_style(true)
	row.add_theme_stylebox_override("panel", normal)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)

	var thumb_clip := PanelContainer.new()
	thumb_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	thumb_clip.custom_minimum_size = Vector2(thumb_h, thumb_h)
	thumb_clip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = accent.lerp(_tokens["surface"], 0.2)
	tsb.set_corner_radius_all(10)
	thumb_clip.add_theme_stylebox_override("panel", tsb)
	hb.add_child(thumb_clip)

	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_clip.add_child(thumb)
	if not canvases.is_empty():
		_pending_tex.append({"rect": thumb, "path": str(canvases[0].get("thumb_path", ""))})

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var t := Label.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.text = str(pack.get("title", pid))
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	UITheme.apply_serif_title(t, 17 if _is_phone else 19)
	t.add_theme_color_override("font_color", _tokens["text"])
	vb.add_child(t)

	var meta := Label.new()
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style_tag := str(pack.get("category" if _is_phone else "style_tag", ""))
	meta.text = "%d paintings" % count + ("" if style_tag.is_empty() else " · " + style_tag)
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta.clip_text = true
	meta.add_theme_font_size_override("font_size", 12 if _is_phone else 13)
	meta.add_theme_color_override("font_color", _tokens["text_muted"])
	vb.add_child(meta)

	var chev := Label.new()
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chev.text = "›"
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chev.add_theme_font_size_override("font_size", 26)
	chev.add_theme_color_override("font_color", _tokens["text_muted"])
	hb.add_child(chev)

	var state := {"pos": Vector2(-1, -1)}
	row.gui_input.connect(func(ev: InputEvent) -> void:
		var is_press := false
		var is_release := false
		var pos := Vector2.ZERO
		if ev is InputEventScreenTouch:
			var te := ev as InputEventScreenTouch
			is_press = te.pressed
			is_release = not te.pressed
			pos = row.get_global_transform() * te.position
		elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
			var mb := ev as InputEventMouseButton
			if mb.button_index != MOUSE_BUTTON_LEFT:
				return
			is_press = mb.pressed
			is_release = not mb.pressed
			pos = row.get_global_transform() * mb.position
		else:
			return
		if is_press:
			state["pos"] = pos
			row.add_theme_stylebox_override("panel", pressed)
		elif is_release:
			row.add_theme_stylebox_override("panel", normal)
			var start: Vector2 = state["pos"]
			state["pos"] = Vector2(-1, -1)
			if TapGuard.is_tap() and start.x >= 0.0 and pos.distance_to(start) <= TAP_SLOP:
				# Opening the confirm step is navigation: haptic only, no tap sound.
				if not GameState.reduced_motion:
					UITheme.pulse_scale(row, 1.02, 0.14)
				UITheme.trigger_haptic(8, 0.25)
				select_pack(pid)
	)
	row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", normal))
	return row


func _row_style(pressed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var alt: Color = _tokens["surface_alt"]
	sb.bg_color = alt.darkened(0.06) if pressed else alt
	sb.border_color = Color(_tokens["border"])
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 8
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _show_confirm() -> void:
	_step = "confirm"
	_clear_step()
	var pid := str(_selected.get("id", ""))
	var p_title := str(_selected.get("title", pid))
	var accent := Color.html(str(_selected.get("accent_hex", "#5B8A78")))
	var canvases := _list_canvases(pid)
	var count := canvases.size() if canvases.size() > 0 else int(_selected.get("expected_count", 0))

	_back_btn = Button.new()
	_back_btn.name = "PackPickerBack"
	_back_btn.text = "All packs"
	_back_btn.custom_minimum_size = Vector2(0, 44)
	_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.apply_pill_button(_back_btn, _tokens, false, 22)
	UITheme.set_button_icon(_back_btn, "back", _tokens, false, false)
	UITheme.mark_nav_silent(_back_btn)
	_back_btn.pressed.connect(go_back)
	_step_root.add_child(_back_btn)

	# Preview: up to six paintings, three per row, as many rows as fit.
	var strip_gap := 6.0
	var strip_w := _card_w - (18.0 if _is_phone else 26.0) * 2.0
	var cols := clampi(canvases.size(), 1, 3)
	var tile := floorf((strip_w - strip_gap * float(cols - 1)) / float(cols))
	var buttons_h := 46.0 * (2.0 if _is_phone else 1.0) + (10.0 if _is_phone else 0.0)
	var text_h := 30.0 + 40.0 + 24.0
	var preview_h := maxf(80.0, _content_h - 44.0 - text_h - buttons_h - 12.0 * 6.0)
	var two_row_tile := floorf((preview_h - strip_gap) * 0.5)
	var rows := 2 if canvases.size() > 3 and two_row_tile >= tile * 0.8 else 1
	tile = minf(tile, two_row_tile if rows == 2 else preview_h)
	var n := maxi(1, mini(canvases.size(), cols * rows))

	var strip_center := CenterContainer.new()
	strip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_root.add_child(strip_center)
	var strip := GridContainer.new()
	strip.name = "PackPickerPreview"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.columns = cols
	strip.add_theme_constant_override("h_separation", int(strip_gap))
	strip.add_theme_constant_override("v_separation", int(strip_gap))
	strip_center.add_child(strip)
	for i in range(n):
		var clip := PanelContainer.new()
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		clip.custom_minimum_size = Vector2(tile, tile)
		var sb := StyleBoxFlat.new()
		sb.bg_color = accent.lerp(_tokens["surface"], 0.2)
		sb.set_corner_radius_all(12)
		clip.add_theme_stylebox_override("panel", sb)
		strip.add_child(clip)
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		clip.add_child(tr)
		if i < canvases.size():
			_pending_tex.append({"rect": tr, "path": str(canvases[i].get("thumb_path", ""))})

	var t := Label.new()
	t.name = "PackPickerPackTitle"
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.text = p_title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(t, 21 if _is_phone else 24)
	t.add_theme_color_override("font_color", _tokens["text"])
	_step_root.add_child(t)

	var d := Label.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Pack subtitles already start with the painting count.
	var sub := str(_selected.get("subtitle", ""))
	d.text = sub if not sub.is_empty() else "%d paintings" % count
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 13 if _is_phone else 14)
	d.add_theme_color_override("font_color", _tokens["text_muted"])
	_step_root.add_child(d)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_root.add_child(spacer)

	var q := Label.new()
	q.name = "PackPickerQuestion"
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.text = confirm_format % p_title if confirm_format.contains("%s") else confirm_format
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.add_theme_font_override("font", UITheme.get_sans_semibold_font())
	q.add_theme_font_size_override("font_size", 16 if _is_phone else 17)
	q.add_theme_color_override("font_color", _tokens["text"])
	_step_root.add_child(q)

	var btns: BoxContainer = VBoxContainer.new() if _is_phone else HBoxContainer.new()
	btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 10 if _is_phone else 12)
	_step_root.add_child(btns)

	_confirm_btn = Button.new()
	_confirm_btn.name = "PackPickerConfirm"
	_confirm_btn.text = confirm_button_text
	_confirm_btn.custom_minimum_size = Vector2(0, 46) if _is_phone else Vector2(200, 46)
	UITheme.apply_pill_button(_confirm_btn, _tokens, true, 22)
	UITheme.attach_button_feedback(_confirm_btn, true)
	_confirm_btn.pressed.connect(confirm)

	var keep := Button.new()
	keep.name = "PackPickerKeepLooking"
	keep.text = "Keep Looking"
	keep.custom_minimum_size = Vector2(0, 46) if _is_phone else Vector2(170, 46)
	UITheme.apply_pill_button(keep, _tokens, false, 22)
	UITheme.mark_nav_silent(keep)
	keep.pressed.connect(go_back)

	if _is_phone:
		btns.add_child(_confirm_btn)
		btns.add_child(keep)
	else:
		btns.add_child(keep)
		btns.add_child(_confirm_btn)


func _list_canvases(pack_id: String) -> Array:
	if canvas_lister.is_valid():
		var r: Variant = canvas_lister.call(pack_id)
		if r is Array:
			return r
	return AssetCache.list_store_pack_canvases(pack_id)


# ---------------------------------------------------------------- textures

func _process(_delta: float) -> void:
	var budget := TEXTURES_PER_FRAME
	while budget > 0 and not _pending_tex.is_empty():
		var job: Dictionary = _pending_tex.pop_front()
		var rect: TextureRect = job["rect"]
		if not is_instance_valid(rect):
			continue
		var path := str(job["path"])
		if path.is_empty():
			continue
		var tex: Texture2D = null
		if texture_loader.is_valid():
			var r: Variant = texture_loader.call(path)
			if r is Texture2D:
				tex = r
		else:
			tex = _Celebration._default_load_texture(path)
		rect.texture = tex
		budget -= 1


## Loads every queued thumbnail now (tests and screenshots).
func flush_textures() -> void:
	while not _pending_tex.is_empty():
		_process(0.0)


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _step == "confirm":
			go_back()
		else:
			close("dismiss")


func _on_scrim_gui_input(event: InputEvent) -> void:
	if _closed:
		return
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch:
		pos = (event as InputEventScreenTouch).position
		pressed = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = (event as InputEventMouseButton).position
		pressed = (event as InputEventMouseButton).pressed
	else:
		return
	if pressed:
		_dismiss_press_pos = pos
	elif _dismiss_press_pos.x >= 0.0 and pos.distance_to(_dismiss_press_pos) <= TAP_SLOP:
		_dismiss_press_pos = Vector2(-1, -1)
		close("dismiss")
	else:
		_dismiss_press_pos = Vector2(-1, -1)
