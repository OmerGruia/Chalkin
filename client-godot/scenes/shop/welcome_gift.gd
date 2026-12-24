extends Node
class_name WelcomeGift
## Welcome gift flow: one free pack of choice per Apple ID.
##
##   - The first store visit shows a "Welcome to Chalkin" popup once.
##   - Until the gift is claimed the store shows a slim gift card.
##   - "Choose" opens the PackPicker; confirming re-checks eligibility, writes
##     the grant ledger (GameState.claim_welcome_gift) and celebrates.
##
## main.gd owns one instance as a child and calls `make_card` while building
## the shop and `on_shop_shown` afterwards. The popup and picker are separate
## CanvasLayers under the host, never inside the rebuilt shop tree and never
## in `_iap_modal_layer`.

const POPUP_LAYER := 107
const POPUP_DELAY_SEC := 0.45

var host: Control = null
## The popup is shown automatically only with a real display, so headless
## tests opt in explicitly.
var auto_popup_enabled: bool = DisplayServer.get_name() != "headless"

var _popup_layer: CanvasLayer = null
var _picker: PackPicker = null
var _popup_scheduled: bool = false


func _ready() -> void:
	name = "WelcomeGift"
	if not GameState.grants_changed.is_connected(_on_grants_changed):
		GameState.grants_changed.connect(_on_grants_changed)
	# Any loss of eligibility (Studio Pass bought, last pack owned, a late
	# iCloud update) withdraws an offer that is on screen.
	if not GameState.settings_changed.is_connected(_withdraw_if_ineligible):
		GameState.settings_changed.connect(_withdraw_if_ineligible)
	if not GameState.welcome_gift_replaced.is_connected(_on_gift_replaced):
		GameState.welcome_gift_replaced.connect(_on_gift_replaced)


static func gift_accent(tokens: Dictionary) -> Color:
	# Muted terracotta in day, warm gold at night: reads on both paper tones.
	return Color("#E0B266") if tokens.get("bg", Color.WHITE).get_luminance() < 0.3 else Color("#A0522D")


# ---------------------------------------------------------------- state

func is_popup_open() -> bool:
	return is_instance_valid(_popup_layer) and not _popup_layer.is_queued_for_deletion()


func is_picker_open() -> bool:
	return is_instance_valid(_picker) and not _picker.is_queued_for_deletion() and not _picker.is_closed()


func get_picker() -> PackPicker:
	return _picker if is_picker_open() else null


func get_popup_layer() -> CanvasLayer:
	return _popup_layer if is_popup_open() else null


func should_show_card() -> bool:
	return GameState.can_claim_welcome_gift()


func _host_busy() -> bool:
	if host == null or not is_instance_valid(host):
		return true
	if is_popup_open() or is_picker_open():
		return true
	if IOSBridge.is_purchase_in_flight():
		return true
	if host.has_method("is_celebration_open") and host.call("is_celebration_open"):
		return true
	var modal: Variant = host.get("_iap_modal_layer")
	if modal is Node and is_instance_valid(modal):
		return true
	var preview: Variant = host.get("_pack_preview_modal_layer")
	if preview is Node and is_instance_valid(preview):
		return true
	# Settings, or an info page such as the privacy policy, opened during the delay.
	var drawer: Variant = host.get("_profile_drawer")
	if drawer is CanvasItem and is_instance_valid(drawer) and (drawer as CanvasItem).visible:
		return true
	return host.get_node_or_null("SettingsInfoModal") != null


func _host_in_shop() -> bool:
	return host != null and is_instance_valid(host) and str(host.get("_view_mode")) == "shop"


# ---------------------------------------------------------------- hooks

## Called by main.gd after every shop build.
func on_shop_shown() -> void:
	if not auto_popup_enabled or _popup_scheduled or not GameState.should_auto_show_welcome_gift():
		return
	_popup_scheduled = true
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_popup_scheduled = false
		maybe_show_popup()
		return
	# Let the tab transition settle before the popup slides in.
	get_tree().create_timer(POPUP_DELAY_SEC).timeout.connect(func() -> void:
		_popup_scheduled = false
		maybe_show_popup()
	)


func maybe_show_popup() -> bool:
	if not _host_in_shop() or _host_busy() or not GameState.should_auto_show_welcome_gift():
		return false
	return show_popup()


func _on_grants_changed(_ownership_changed: bool = false) -> void:
	_withdraw_if_ineligible()


## Closes the popup / picker when the gift can no longer be claimed.
func _withdraw_if_ineligible() -> void:
	if GameState.can_claim_welcome_gift():
		return
	var had_offer := is_popup_open() or is_picker_open()
	if is_popup_open():
		_close_popup()
	if is_picker_open():
		_picker.close("dismiss")
	if had_offer:
		_toast(ineligible_message())


## Short reason the gift is not available right now.
func ineligible_message() -> String:
	if GameState.is_welcome_gift_claimed():
		return "Your free pack has already been claimed."
	if GameState.has_studio_pass() or GameState.get_unowned_store_packs().is_empty():
		return "You already have every pack, so there's nothing left to gift."
	return "Your free pack isn't ready yet. Please try again in a moment."


## Another device claimed the gift earlier, so the merge replaced ours.
func _on_gift_replaced(old_pack_id: String, new_pack_id: String, old_lost: bool) -> void:
	var new_title := str(GameState.get_store_pack_meta(new_pack_id).get("title", ""))
	if old_lost and host != null and is_instance_valid(host):
		# Never leave a celebration open for a pack that is locked again.
		if host.has_method("is_celebration_open") and host.call("is_celebration_open") and str(host.get("_celebration_key")) == old_pack_id:
			var cel: Variant = host.get("_celebration_layer")
			if cel is Object and is_instance_valid(cel):
				cel.close("dismiss")
	if not old_lost:
		return
	var old_title := str(GameState.get_store_pack_meta(old_pack_id).get("title", "your first pick"))
	if new_title.is_empty():
		_toast("Your free pack was already chosen on another device. %s is locked again; your progress is kept." % old_title)
	else:
		_toast("Your free pack was chosen on another device: %s. Your %s progress is kept." % [new_title, old_title])


# ---------------------------------------------------------------- popup

func show_popup() -> bool:
	if host == null or not is_instance_valid(host) or is_popup_open():
		return false
	GameState.mark_welcome_gift_popup_shown()
	var tokens := GameState.get_tokens()
	var layer := CanvasLayer.new()
	layer.name = "WelcomeGiftPopup"
	layer.layer = POPUP_LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_popup_layer = layer
	host.add_child(layer)
	host.get_viewport().gui_release_focus()

	var root := Control.new()
	root.name = "WelcomeGiftRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)

	var scrim := ColorRect.new()
	scrim.name = "WelcomeGiftScrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.08, 0.06, 0.05, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(scrim)

	var vp := root.get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(390, 844)
	var is_phone := vp.x < 600.0 and vp.y > vp.x
	var insets := UITheme.get_safe_insets(root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_safe_margin(margin, insets, 16, 16, 16, 16)
	root.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var avail_w := vp.x - float(insets.get("left", 0.0)) - float(insets.get("right", 0.0)) - 32.0
	var card := PanelContainer.new()
	card.name = "WelcomeGiftCard"
	card.custom_minimum_size = Vector2(minf(maxf(260.0, avail_w), 420.0), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 22))
	center.add_child(card)

	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := 22 if is_phone else 30
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, pad)
	card.add_child(inner)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 14)
	inner.add_child(vb)

	var glyph_center := CenterContainer.new()
	glyph_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(glyph_center)
	var glyph := GiftGlyph.new()
	glyph.accent = gift_accent(tokens)
	glyph.paper = tokens["surface_alt"]
	glyph.custom_minimum_size = Vector2(76, 76) if is_phone else Vector2(88, 88)
	glyph_center.add_child(glyph)

	var title := Label.new()
	title.name = "WelcomeGiftTitle"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = "Welcome to Chalkin"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(title, 25 if is_phone else 28)
	title.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(title)

	var body := Label.new()
	body.name = "WelcomeGiftBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Break after the colon so the line never ends on a lone "free."
	body.text = "A gift for you:\nchoose any painting pack, free."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15 if is_phone else 16)
	body.add_theme_color_override("font_color", tokens["text_muted"])
	vb.add_child(body)

	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(0, 2)
	vb.add_child(gap)

	var choose := Button.new()
	choose.name = "WelcomeGiftChoose"
	choose.text = "Choose My Free Pack"
	choose.custom_minimum_size = Vector2(0, 48)
	UITheme.apply_pill_button(choose, tokens, true, 24)
	# Only opens the picker: navigation stays silent.
	UITheme.mark_nav_silent(choose)
	choose.pressed.connect(func() -> void:
		_close_popup()
		open_picker()
	)
	vb.add_child(choose)

	var later := Button.new()
	later.name = "WelcomeGiftLater"
	later.text = "Later"
	later.custom_minimum_size = Vector2(0, 46)
	UITheme.apply_pill_button(later, tokens, false, 23)
	UITheme.mark_nav_silent(later)
	later.pressed.connect(_close_popup)
	vb.add_child(later)

	var press := {"pos": Vector2(-1, -1)}
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		var pos := Vector2.ZERO
		var pressed := false
		if ev is InputEventScreenTouch:
			pos = (ev as InputEventScreenTouch).position
			pressed = (ev as InputEventScreenTouch).pressed
		elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			pos = (ev as InputEventMouseButton).position
			pressed = (ev as InputEventMouseButton).pressed
		else:
			return
		if pressed:
			press["pos"] = pos
		elif press["pos"].x >= 0.0 and pos.distance_to(press["pos"]) <= 18.0:
			_close_popup()
		else:
			press["pos"] = Vector2(-1, -1)
	)

	if not GameState.reduced_motion and DisplayServer.get_name() != "headless":
		root.modulate.a = 0.0
		card.pivot_offset = card.custom_minimum_size * 0.5
		card.scale = Vector2(0.96, 0.96)
		var tw := layer.create_tween().set_parallel(true)
		tw.tween_property(root, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


func _close_popup() -> void:
	if not is_instance_valid(_popup_layer):
		_popup_layer = null
		return
	var layer := _popup_layer
	_popup_layer = null
	if layer.get_parent() != null:
		layer.get_parent().remove_child(layer)
	layer.queue_free()


# ---------------------------------------------------------------- card

## The slim card shown at the top of the store until the gift is claimed.
func make_card(tokens: Dictionary, is_phone: bool) -> Control:
	var accent := gift_accent(tokens)
	var card := PanelContainer.new()
	card.name = "WelcomeGiftStoreCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_paper_card(tokens, 18)
	sb.border_color = accent.lerp(Color(tokens["border"]), 0.35)
	sb.set_border_width_all(1)
	sb.content_margin_left = 10 if is_phone else 16
	sb.content_margin_right = 10 if is_phone else 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10 if is_phone else 14)
	card.add_child(hb)

	var glyph := GiftGlyph.new()
	glyph.accent = accent
	glyph.paper = tokens["surface_alt"]
	glyph.custom_minimum_size = Vector2(34, 34) if is_phone else Vector2(42, 42)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(glyph)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var t := Label.new()
	t.name = "WelcomeGiftCardTitle"
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.text = "Your free pack is waiting"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(t, _fit_title_size(t.text, is_phone))
	t.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(t)

	var s := Label.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.text = "Welcome gift · any pack" if is_phone else "Welcome gift · any pack you like"
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.clip_text = true
	s.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	s.add_theme_color_override("font_color", tokens["text_muted"])
	vb.add_child(s)

	var btn := Button.new()
	btn.name = "WelcomeGiftCardChoose"
	btn.text = "Choose"
	btn.custom_minimum_size = Vector2(0 if is_phone else 120, 44)
	if is_phone:
		btn.add_theme_font_size_override("font_size", 15)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(btn, tokens, true, 22)
	UITheme.mark_nav_silent(btn)
	btn.pressed.connect(open_picker)
	hb.add_child(btn)
	return card


## Largest serif size (16 down to 14 on phones) that keeps the card title on
## one line next to the glyph and the Choose button.
func _fit_title_size(text: String, is_phone: bool) -> int:
	if not is_phone:
		return 19
	var vp_w := 390.0
	if host != null and is_instance_valid(host) and host.is_inside_tree():
		vp_w = host.get_viewport_rect().size.x
	# shop side margins 16+16, card padding 10+10, glyph 34, gaps 10+10, button ~84
	var text_w := vp_w - 32.0 - 20.0 - 34.0 - 20.0 - 84.0
	return UITheme.fit_serif_size(text, text_w, [16, 15, 14])


# ---------------------------------------------------------------- picker

func open_picker() -> bool:
	if host == null or not is_instance_valid(host) or is_picker_open():
		return false
	if not GameState.can_claim_welcome_gift():
		_toast(ineligible_message())
		return false
	var picker := PackPicker.new()
	picker.name = "WelcomeGiftPicker"
	picker.setup({
		"eyebrow": "Welcome gift",
		"heading": "Choose your free pack",
		"subheading": "Pick any pack you like. It's yours to keep.",
		"confirm_format": "Unlock %s for free?",
		"confirm_button_text": "Unlock Free",
		"packs": GameState.get_unowned_store_packs(),
		"texture_loader": Callable(host, "_load_texture") if host.has_method("_load_texture") else Callable(),
	})
	picker.pack_chosen.connect(_on_pack_chosen)
	picker.closed.connect(func(_action: String) -> void:
		if _picker == picker:
			_picker = null
	, CONNECT_ONE_SHOT)
	_picker = picker
	host.add_child(picker)
	return true


func _on_pack_chosen(pack_id: String) -> void:
	if not GameState.claim_welcome_gift(pack_id):
		_toast(ineligible_message())
		return
	var shown := false
	if host != null and is_instance_valid(host) and host.has_method("_celebrate_pack_unlock"):
		shown = bool(host.call("_celebrate_pack_unlock", pack_id, "gift"))
	if not shown:
		AudioManager.play_wax_seal()
		_toast("Your free pack is unlocked!")


func _toast(msg: String) -> void:
	if host != null and is_instance_valid(host) and host.has_method("_show_shop_toast"):
		host.call("_show_shop_toast", msg)


# ---------------------------------------------------------------- glyph

## A small paper gift box drawn in code (no extra asset).
class GiftGlyph extends Control:
	var accent: Color = Color("#A0522D")
	var paper: Color = Color("#EFE8DA")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) * 0.5
		draw_circle(o + Vector2(s, s) * 0.5, s * 0.5, Color(accent.r, accent.g, accent.b, 0.14))
		var box := Rect2(o + Vector2(s * 0.24, s * 0.44), Vector2(s * 0.52, s * 0.34))
		var lid := Rect2(o + Vector2(s * 0.2, s * 0.34), Vector2(s * 0.6, s * 0.12))
		var body_col := paper.lerp(accent, 0.18)
		draw_rect(box, body_col)
		draw_rect(lid, body_col.lightened(0.06))
		var line_w := maxf(1.0, s * 0.03)
		var edge := accent.darkened(0.1)
		draw_rect(box, edge, false, line_w)
		draw_rect(lid, edge, false, line_w)
		var rib_w := s * 0.08
		draw_rect(Rect2(Vector2(o.x + s * 0.5 - rib_w * 0.5, lid.position.y), Vector2(rib_w, box.end.y - lid.position.y)), accent)
		var knot := Vector2(o.x + s * 0.5, lid.position.y)
		draw_circle(knot + Vector2(-s * 0.08, -s * 0.05), s * 0.075, accent)
		draw_circle(knot + Vector2(s * 0.08, -s * 0.05), s * 0.075, accent)
		draw_circle(knot, s * 0.045, accent.darkened(0.15))
