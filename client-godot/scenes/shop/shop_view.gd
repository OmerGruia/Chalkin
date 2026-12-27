class_name ShopView extends VBoxContainer
## The Shop page: free picks, Studio Pass, hints, coloring sounds, then the packs two to a row with the
## owned ones last. The first packs are built at once and the rest a couple per frame, so
## opening the Shop never freezes.

const FIRST_CARDS := 6
const CARDS_PER_FRAME := 2

var host: Control = null # scenes/main.gd
var _tokens: Dictionary = {}
var _is_phone := false
var _packs_grid: GridContainer = null
var _hints_box: VBoxContainer = null
var _hint_cards: Array[Dictionary] = []
var _hints_left: Label = null
var _sound_rows: Array[Dictionary] = []
var _sounds_list: VBoxContainer = null
var _sounds_note: Label = null
var _sounds_chevron: _Chevron = null
## Static: buying a pack or switching day and night rebuilds the page, and an open list stays open.
static var _sounds_open := false
var _shown_hints := -1
var _roll: Tween = null
var _glow: Tween = null


## Everything that changes the page itself. Coins and hints are not in here: they are
## updated in place.
static func signature(for_host: Control) -> String:
	var owned := PackedStringArray()
	for pack in GameState.get_store_painting_packs():
		if GameState.has_store_pack(str(pack.get("id", ""))):
			owned.append(str(pack.get("id", "")))
	var gift: Node = for_host.get("_welcome_gift")
	var offer: Node = for_host.get("_launch_offer")
	return str([GameState.night_mode, for_host.size, owned, GameState.has_studio_pass(),
		gift != null and bool(gift.call("should_show_card")),
		offer != null and bool(offer.call("should_show_pick_card")),
		offer.call("offer_skus") if offer != null else [], GameState.get("larger_text"),
		GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD), bool(for_host.get("_iap_restore_pending"))])


func build(for_host: Control) -> void:
	host = for_host
	name = "ShopContainer"
	set_meta("signature", signature(host))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 22)
	_tokens = GameState.get_tokens()
	_is_phone = UITheme.is_phone_portrait(host)
	var gift: Node = host.get("_welcome_gift")
	var offer: Node = host.get("_launch_offer")
	if gift != null and gift.should_show_card():
		add_child(gift.make_card(_tokens, _is_phone))
	if offer != null and offer.should_show_pick_card():
		add_child(offer.make_pick_card(_tokens, _is_phone))
	add_child(_make_pass_card())
	add_child(PackStatus.row_for_all(_tokens))
	_build_hints()
	_build_sounds()
	_build_packs(offer)


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


static func _pad(h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", v)
	m.add_theme_constant_override("margin_bottom", v)
	return m


## "✓ Owned": a tag, not a greyed-out button. Check and word sit together in the middle.
func _make_owned_tag(text: String) -> Control:
	var tag := PanelContainer.new()
	tag.name = "OwnedTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var acc: Color = _tokens["accent"]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(acc, 0.12)
	sb.set_corner_radius_all(22)
	tag.add_theme_stylebox_override("panel", sb)
	tag.custom_minimum_size = Vector2(0, 44)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	tag.add_child(row)
	var check := TextureRect.new()
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.texture = UITheme.load_icon("check")
	check.custom_minimum_size = Vector2(16, 16)
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.modulate = acc
	row.add_child(check)
	var l := _label(text, 14, acc)
	l.add_theme_font_override("font", UITheme.get_sans_semibold_font())
	row.add_child(l)
	return tag


# ---------------------------------------------------------------- Studio Pass

func _make_pass_card() -> Control:
	var night := GameState.night_mode
	var owned := GameState.has_studio_pass()
	var narrow := host.size.x < 640.0
	var card := PanelContainer.new()
	card.name = "StudioPassHeroCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_paper_card(_tokens, 20)
	sb.bg_color = Color(0.24, 0.20, 0.15) if night else Color(0.985, 0.955, 0.895)
	sb.border_color = Color("#D8AE5C") if night else Color("#C99E4C")
	sb.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", sb)
	var pad := _pad(16 if _is_phone else 24, 16 if _is_phone else 22)
	card.add_child(pad)
	var layout: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 14 if _is_phone else 20)
	pad.add_child(layout)

	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 6)
	layout.add_child(text)
	text.add_child(_label("LIFETIME MEMBER" if owned else "LIFETIME PASS · ONE-TIME PURCHASE", 11 if _is_phone else 12, Color("#E4BC6B") if night else Color("#8F6620")))
	var title_row := HFlowContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_theme_constant_override("h_separation", 10)
	title_row.add_theme_constant_override("v_separation", 6)
	text.add_child(title_row)
	var title := _label("Chalkin Studio Pass", 0, _tokens["text"])
	UITheme.apply_serif_title(title, 22 if _is_phone else 26)
	title_row.add_child(title)
	if not owned:
		var pill := PanelContainer.new()
		pill.name = "StudioPassValueBadge"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vp := StyleBoxFlat.new()
		vp.bg_color = Color(0.85, 0.68, 0.36, 0.22) if night else Color("#F3E2B8")
		vp.border_color = Color("#D8AE5C") if night else Color("#C99E4C")
		vp.set_border_width_all(1)
		vp.set_corner_radius_all(12)
		vp.content_margin_left = 10
		vp.content_margin_right = 10
		vp.content_margin_top = 4
		vp.content_margin_bottom = 4
		pill.add_theme_stylebox_override("panel", vp)
		title_row.add_child(pill)
		pill.add_child(_label(GameState.get_studio_pass_value_label(), 12, Color("#F0CD82") if night else Color("#7A5410")))

	var total := 0
	for p in GameState.get_store_painting_packs():
		total += int(p.get("expected_count", 0))
	var line := "All %d packs (%d paintings), unlimited Create from Photo, and 6 daily free hints."
	if not GameState.studio_pass_owned:
		line = "Unlock " + line.substr(0, 1).to_lower() + line.substr(1)
	var desc := _label(line % [GameState.get_store_painting_packs().size(), total], 13 if _is_phone else 14, _tokens["text_muted"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(desc)

	if owned:
		var tag := _make_owned_tag("Owned · everything unlocked")
		if not narrow:
			tag.custom_minimum_size = Vector2(250, 44)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		layout.add_child(tag)
		return card
	var btn := Button.new()
	btn.name = "StudioPassButton"
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.custom_minimum_size = Vector2(0 if narrow else 220, 48)
	if narrow:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "Unlock Forever · %s" % GameState.get_display_price(GameState.STUDIO_PASS_SKU, GameState.STUDIO_PASS_PRICE_USD)
	UITheme.attach_button_feedback(btn)
	UITheme.apply_pill_button(btn, _tokens, true, 20)
	btn.pressed.connect(func() -> void: host.call("_show_studio_pass_confirm"))
	layout.add_child(btn)
	return card


# ---------------------------------------------------------------- hints

func _build_hints() -> void:
	_hints_box = VBoxContainer.new()
	_hints_box.name = "ShopHints"
	_hints_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_box.add_theme_constant_override("separation", 10)
	add_child(_hints_box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_box.add_child(head)
	var title := _label("Hints", 0, _tokens["text"])
	UITheme.apply_serif_title(title, 20 if _is_phone else 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_hints_left = _label("", 13, _tokens["text_muted"])
	_hints_left.name = "ShopHintsLeft"
	_hints_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_hints_left)

	var grid := GridContainer.new()
	grid.name = "ShopHintsGrid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10 if _is_phone else 16)
	_hints_box.add_child(grid)
	for bundle in GameState.HINT_BUNDLES:
		grid.add_child(_make_hint_card(bundle))
	refresh_balance(false)


func _make_hint_card(bundle: Dictionary) -> Control:
	var bid := str(bundle.get("id", ""))
	var price := int(bundle.get("price", 0))
	var card := PanelContainer.new()
	card.name = "ShopHintCard_%s" % bid
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(_tokens, 16))
	var pad := _pad(10 if _is_phone else 18, 12 if _is_phone else 16)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	pad.add_child(col)
	var title := _label(str(bundle.get("title", "")), 0, _tokens["text"])
	UITheme.apply_serif_title(title, 17 if _is_phone else 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	# "Best value · Save 33%" is too long for a third of a phone.
	var tagline := str(bundle.get("tagline", ""))
	var tag := _label(tagline.get_slice("·", tagline.get_slice_count("·") - 1).strip_edges() if _is_phone else tagline, 12, _tokens["text_muted"])
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var buy := Button.new()
	buy.name = "BuyHintBtn_%s" % bid
	buy.mouse_filter = Control.MOUSE_FILTER_PASS
	buy.custom_minimum_size = Vector2(0, 44)
	buy.text = str(price)
	buy.tooltip_text = "%s for %d coins" % [str(bundle.get("title", "")), price]
	UITheme.apply_pill_button(buy, _tokens, true, 20)
	UITheme.attach_button_feedback(buy)
	UITheme.mark_nav_silent(buy) # the coins answer
	buy.icon = UITheme.coin_texture()
	buy.add_theme_constant_override("icon_max_width", 18)
	buy.add_theme_constant_override("h_separation", 6)
	buy.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		buy.add_theme_color_override(c, Color.WHITE)
	UITheme.hug_icon(buy, 6.0)
	buy.pressed.connect(func() -> void:
		if GameState.buy_hint_bundle(bid):
			AudioManager.play_coin_spend()
			IOSBridge.trigger_haptic("success")
			refresh_balance()
	)
	col.add_child(buy)
	# Not enough coins: the price stays readable and the missing amount is spelled out.
	var need := _label("", 12, _tokens["text_muted"])
	need.name = "NeedCoins"
	need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	need.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	need.custom_minimum_size = Vector2(0, 44)
	col.add_child(need)
	_hint_cards.append({"card": card, "buy": buy, "need": need, "price": price})
	return card


## Coins or hints changed: roll the count and switch the buttons, without a rebuild.
func refresh_balance(animate: bool = true) -> void:
	for h in _hint_cards:
		var missing: int = int(h["price"]) - GameState.coins
		(h["buy"] as Button).visible = missing <= 0
		(h["need"] as Label).visible = missing > 0
		(h["need"] as Label).text = "%d coins\nNeed %d more" % [h["price"], missing]
	_refresh_sounds()
	var now := GameState.get_total_hints_remaining()
	var free := GameState.get_free_hints_remaining()
	var write := func(v: float) -> void:
		if is_instance_valid(_hints_left):
			_hints_left.text = "%d left · %d free today" % [int(round(v)), free]
	if _roll != null and _roll.is_valid():
		_roll.kill()
	if animate and _shown_hints >= 0 and now > _shown_hints and is_inside_tree() and not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		_roll = create_tween()
		_roll.tween_method(write, float(_shown_hints), float(now), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		UITheme.pulse_scale(_hints_left, 1.08, 0.3)
	else:
		write.call(float(now))
	_shown_hints = now


## The coin pill leads here: hints are what coins buy.
func show_hints(scroll: ScrollContainer) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(2):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var y := _hints_box.global_position.y - scroll.global_position.y + scroll.get_v_scroll_bar().value - 10.0
	SmoothScroll.attach(scroll).scroll_to(y)
	if _glow != null and _glow.is_valid():
		return
	_glow = create_tween()
	var frames: Array[StyleBoxFlat] = []
	for h in _hint_cards:
		var card := h["card"] as PanelContainer
		var sb := (card.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		card.add_theme_stylebox_override("panel", sb)
		frames.append(sb)
	var plain := frames[0].border_color
	var gold := Color("#D8A63F")
	var paint := func(t: float) -> void:
		for sb in frames:
			sb.border_color = plain.lerp(gold, t)
			sb.set_border_width_all(1 + int(round(t)))
	_glow.tween_interval(0.12)
	_glow.tween_method(paint, 0.0, 1.0, 0.12)
	_glow.tween_interval(0.4)
	_glow.tween_method(paint, 1.0, 0.0, 0.4)


# ---------------------------------------------------------------- coloring sounds

func _build_sounds() -> void:
	var box := VBoxContainer.new()
	box.name = "ShopSounds"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var card := PanelContainer.new()
	card.name = "ShopSoundsCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(_tokens, 16))
	box.add_child(card)
	var pad := _pad(12 if _is_phone else 20, 6 if _is_phone else 8)
	card.add_child(pad)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 0)
	pad.add_child(stack)
	stack.add_child(_make_sounds_header())
	_sounds_list = VBoxContainer.new()
	_sounds_list.name = "ShopSoundsList"
	_sounds_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sounds_list.add_theme_constant_override("separation", 0)
	stack.add_child(_sounds_list)
	for sound in GameState.SOUND_SETS:
		var line := ColorRect.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.color = Color(_tokens["border"], 0.6)
		line.custom_minimum_size = Vector2(0, 1)
		_sounds_list.add_child(line)
		_sounds_list.add_child(_make_sound_row(sound))
	_refresh_sounds()
	_apply_sounds_open()


## Closed, the whole section is this one row, so the painting packs sit high on the page.
func _make_sounds_header() -> Button:
	var btn := Button.new()
	btn.name = "SoundsHeaderBtn"
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.custom_minimum_size = Vector2(0, 60 if _is_phone else 66)
	btn.tooltip_text = "Coloring Sounds"
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(row)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var title := _label("Coloring Sounds", 0, _tokens["text"])
	UITheme.apply_serif_title(title, 20 if _is_phone else 24)
	text.add_child(title)
	_sounds_note = _label("", 12 if _is_phone else 13, _tokens["text_muted"])
	_sounds_note.name = "SoundsHeaderNote"
	text.add_child(_sounds_note)
	_sounds_chevron = _Chevron.new()
	_sounds_chevron.color = _tokens["text_muted"]
	row.add_child(_sounds_chevron)
	btn.pressed.connect(func() -> void:
		_sounds_open = not _sounds_open
		_apply_sounds_open()
		if _sounds_open and not GameState.reduced_motion:
			_sounds_list.modulate.a = 0.0
			create_tween().tween_property(_sounds_list, "modulate:a", 1.0, 0.18)
	)
	return btn


func _apply_sounds_open() -> void:
	_sounds_list.visible = _sounds_open
	_sounds_list.modulate.a = 1.0
	_sounds_chevron.up = _sounds_open
	_sounds_chevron.queue_redraw()
	_refresh_sounds_note()


func _refresh_sounds_note() -> void:
	if _sounds_open:
		_sounds_note.text = "Tap play to listen"
		return
	for sound in GameState.SOUND_SETS:
		if sound["id"] == GameState.active_sound:
			_sounds_note.text = "%s in use" % sound["title"]


func _make_sound_row(sound: Dictionary) -> Control:
	var sid := str(sound["id"])
	var pad := _pad(0, 8)
	pad.name = "SoundRow_%s" % sid
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	pad.add_child(row)

	var play := Button.new()
	play.name = "PlaySoundBtn_%s" % sid
	play.mouse_filter = Control.MOUSE_FILTER_PASS
	play.custom_minimum_size = Vector2(44, 44)
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play.tooltip_text = "Listen to %s" % sound["title"]
	UITheme.apply_pill_button(play, _tokens, false, 22)
	UITheme.attach_button_feedback(play)
	UITheme.mark_nav_silent(play) # the notes answer
	var mark := _PlayMark.new()
	mark.color = _tokens["accent"]
	play.add_child(mark)
	play.pressed.connect(func() -> void:
		if not AudioManager.is_sound_on():
			host.call("_show_shop_toast", "Painting Sounds are off in Settings")
		else:
			AudioManager.preview_sound(sid)
	)
	row.add_child(play)

	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var title := _label(str(sound["title"]), 0, _tokens["text"])
	UITheme.apply_serif_title(title, 17 if _is_phone else 20)
	text.add_child(title)
	var sub := _label(str(sound["tagline"]), 12 if _is_phone else 13, _tokens["text_muted"])
	sub.name = "SoundNote"
	text.add_child(sub)

	var act := Button.new()
	act.name = "SoundBtn_%s" % sid
	act.mouse_filter = Control.MOUSE_FILTER_PASS
	act.custom_minimum_size = Vector2(96 if _is_phone else 130, 44)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.attach_button_feedback(act)
	UITheme.mark_nav_silent(act)
	act.pressed.connect(func() -> void:
		if GameState.has_sound(sid):
			if GameState.set_active_sound(sid):
				AudioManager.preview_sound(sid)
		elif GameState.buy_sound(sid):
			AudioManager.play_coin_spend()
			IOSBridge.trigger_haptic("success")
			AudioManager.preview_sound(sid, 0.35)
	)
	row.add_child(act)
	var tag := _make_owned_tag("In use")
	tag.name = "SoundInUse"
	tag.custom_minimum_size = act.custom_minimum_size
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	_sound_rows.append({"id": sid, "act": act, "tag": tag, "sub": sub, "tagline": str(sound["tagline"]), "state": ""})
	return pad


## "In use", "Use", or the price; too few coins spells out how many are missing.
func _refresh_sounds() -> void:
	if _sound_rows.is_empty(): # the hints section refreshes before this one exists
		return
	_refresh_sounds_note()
	for r in _sound_rows:
		var act := r["act"] as Button
		var owned := GameState.has_sound(r["id"])
		var missing := GameState.SOUND_SET_PRICE - GameState.coins
		var state := "use" if owned else ("buy" if missing <= 0 else "need")
		act.visible = GameState.active_sound != r["id"]
		(r["tag"] as Control).visible = not act.visible
		(r["sub"] as Label).text = "Need %d more coins" % missing if state == "need" else str(r["tagline"])
		if r["state"] == state:
			continue
		r["state"] = state
		act.disabled = state == "need"
		act.text = "Use" if owned else str(GameState.SOUND_SET_PRICE)
		if act.has_node("HugIcon"):
			act.get_node("HugIcon").free()
		act.icon = null if owned else UITheme.coin_texture()
		UITheme.apply_pill_button(act, _tokens, state == "buy", 20)
		if not owned:
			act.add_theme_constant_override("icon_max_width", 18)
			act.add_theme_constant_override("h_separation", 6)
			act.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				act.add_theme_color_override(c, Color.WHITE)
			act.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.6))
			UITheme.hug_icon(act, 6.0)


class _Chevron extends Control:
	var color := Color.BLACK
	var up := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(32, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := size * 0.5
		var d := -3.5 if up else 3.5
		draw_polyline(PackedVector2Array([c + Vector2(-7, -d), c + Vector2(0, d), c + Vector2(7, -d)]), color, 2.2, true)


class _PlayMark extends Control:
	var color := Color.BLACK

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := size * 0.5 + Vector2(1.5, 0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -8), c + Vector2(8, 0), c + Vector2(-6, 8)]), color)


# ---------------------------------------------------------------- packs

func _build_packs(offer: Node) -> void:
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var title := _label("Painting Packs", 0, _tokens["text"])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_serif_title(title, 20 if _is_phone else 24)
	head.add_child(title)
	head.add_child(host.call("_make_restore_button", _tokens, _is_phone))

	var offer_skus: Array[String] = offer.offer_skus() if offer != null else ([] as Array[String])
	if not offer_skus.is_empty():
		var wrap := MarginContainer.new()
		wrap.name = "LaunchOfferBannerWrap"
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_theme_constant_override("margin_top", -10)
		wrap.add_theme_constant_override("margin_bottom", -8)
		wrap.add_child(offer.make_banner(_tokens, _is_phone))
		add_child(wrap)

	_packs_grid = GridContainer.new()
	_packs_grid.name = "ShopPacksGrid"
	_packs_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_packs_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_packs_grid.columns = 2 if host.size.x < 1000.0 else 3
	var gap := 12 if _is_phone else 18
	_packs_grid.add_theme_constant_override("h_separation", gap)
	_packs_grid.add_theme_constant_override("v_separation", gap)
	add_child(_packs_grid)

	var packs := packs_in_shop_order()
	var still := DisplayServer.get_name() == "headless"
	var first := packs.size() if still else mini(FIRST_CARDS, packs.size())
	for i in range(first):
		_packs_grid.add_child(_make_pack_card(packs[i], offer, offer_skus))
	if first < packs.size():
		_fill_packs(packs, first, offer, offer_skus)


static func covers_per_pack(is_phone: bool) -> int:
	return 1 if is_phone else 3


## New packs first; the ones already owned go last.
static func packs_in_shop_order() -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	var owned: Array[Dictionary] = []
	for pack in GameState.get_store_painting_packs():
		(owned if GameState.has_store_pack(str(pack.get("id", ""))) else fresh).append(pack)
	fresh.append_array(owned)
	return fresh


func _fill_packs(packs: Array[Dictionary], from: int, offer: Node, offer_skus: Array[String]) -> void:
	# Empty cards hold the place, so the page has its full length from the start.
	var slots: Array[Panel] = []
	var style := UITheme.make_paper_card(_tokens, 16)
	var h := (_packs_grid.get_child(0) as Control).get_combined_minimum_size().y
	for i in range(from, packs.size()):
		var slot := Panel.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, h)
		slot.add_theme_stylebox_override("panel", style)
		_packs_grid.add_child(slot)
		slots.append(slot)
	var i := 0
	while i < slots.size():
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion():
			return
		for k in range(CARDS_PER_FRAME):
			if i >= slots.size():
				break
			var slot := slots[i]
			var at := slot.get_index()
			var card := _make_pack_card(packs[from + i], offer, offer_skus)
			_packs_grid.remove_child(slot)
			slot.queue_free()
			_packs_grid.add_child(card)
			_packs_grid.move_child(card, at)
			i += 1


func _make_pack_card(pack: Dictionary, offer: Node, offer_skus: Array[String]) -> Control:
	var pid := str(pack.get("id", ""))
	var accent := Color.html(str(pack.get("accent_hex", "#5B8A78")))
	var canvases := AssetCache.list_store_pack_canvases(pid)
	var count := canvases.size() if not canvases.is_empty() else int(pack.get("expected_count", 5))
	var owned := GameState.has_store_pack(pid)
	var card := PanelContainer.new()
	card.name = "ShopPackCard_" + pid
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(_tokens, 16))
	var side := 10 if _is_phone else 16
	var pad := _pad(side, side)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8 if _is_phone else 10)
	pad.add_child(col)

	var cover := PanelContainer.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.custom_minimum_size = Vector2(0, 128 if _is_phone else 150)
	var cover_sb := StyleBoxFlat.new()
	cover_sb.bg_color = accent.lerp(_tokens["surface"], 0.25)
	cover_sb.set_corner_radius_all(12)
	cover.add_theme_stylebox_override("panel", cover_sb)
	col.add_child(cover)
	var arts := HBoxContainer.new()
	arts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arts.add_theme_constant_override("separation", 2)
	cover.add_child(arts)
	var shown := mini(covers_per_pack(_is_phone), canvases.size())
	for i in range(shown):
		var entry: Dictionary = canvases[i]
		var art := RoundedArt.new(RoundedArt.in_row(i, shown, 12.0), 0.035)
		art.texture = host.call("_load_pack_cover", str(entry.get("thumb_path", "")), str(entry.get("dir", "")))
		arts.add_child(art)
	if offer_skus.has(str(pack.get("iap_sku", ""))):
		var corner := _pad(8, 8)
		cover.add_child(corner)
		var tag: Control = offer.make_tag(_tokens, true)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		corner.add_child(tag)
	var news := "" if owned else AlbumCatalog.badge(pack)
	if not news.is_empty():
		var top := _pad(8, 8)
		cover.add_child(top)
		top.add_child(AlbumCatalog.make_badge(news))

	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	col.add_child(words)
	var title := _label(str(pack.get("title", pid)), 0, _tokens["text"])
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var room := (host.size.x - 28.0 - 12.0) * 0.5 - 2.0 * side - 2.0
	UITheme.apply_serif_title(title, UITheme.fit_serif_size(title.text, room, [16, 15, 14, 13, 12]) if _is_phone else 20)
	title.custom_minimum_size.y = 22 if _is_phone else 28
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_child(title)
	# The count is said once: a phone card has room for just the number.
	var sub := str(pack.get("subtitle", ""))
	if _is_phone or sub.is_empty():
		sub = "%d paintings" % count
	var sub_l := _label(sub, 12 if _is_phone else 14, _tokens["text_muted"])
	sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(sub_l)

	var buttons: Array[Control] = []
	if owned:
		col.add_child(_make_owned_tag("Owned"))
	else:
		var btn := Button.new()
		btn.name = "PackBuyButton"
		btn.custom_minimum_size = Vector2(0, 44)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host.call("_configure_pack_action_button", btn, pack, canvases, _tokens, false)
		# A narrow phone or a long local price: the price alone, never a wider page.
		if _is_phone:
			btn.ready.connect(func() -> void:
				if btn.text.contains(" · ") and btn.get_combined_minimum_size().x > room:
					btn.text = btn.text.get_slice(" · ", 1)
					btn.clip_text = true)
		col.add_child(btn)
		buttons.append(btn)
	CardPress.attach(card, func() -> void: host.call("_show_store_pack_preview", pack.duplicate(true), true), buttons)
	return card
