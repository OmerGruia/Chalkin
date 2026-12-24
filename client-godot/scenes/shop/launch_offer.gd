extends Node
class_name LaunchOffer
## Launch promotion UI: "buy 1 pack, get 1 free" (plan 04).
##
##   - A slim banner above the pack grid and a small "+1 free" tag on packs
##     whose purchase would really earn a free pack (GameState decides; see
##     GameState.promo_sku_earns_bonus), plus one line in the confirm dialog.
##   - After a qualifying purchase the celebration's primary button reads
##     "Choose Your Free Pack" and opens the PackPicker for the bonus.
##   - While a pick is unused the store shows "You have 1 free pack to choose".
##
## main.gd owns one instance and calls the make_* helpers while building the
## shop. The picker lives on its own CanvasLayer under the host, never in the
## rebuilt shop tree or `_iap_modal_layer`.

const BANNER_TITLE := "Launch offer: buy 1 pack, get 1 free"
const TAG_TEXT := "+1 free"
const CONFIRM_LINE := "Launch offer: you'll also choose 1 pack free."
const CHOOSE_TEXT := "Choose Your Free Pack"

var host: Control = null

var _picker: PackPicker = null
var _picker_source_sku: String = ""


func _ready() -> void:
	name = "LaunchOffer"
	if not GameState.settings_changed.is_connected(_withdraw_if_unavailable):
		GameState.settings_changed.connect(_withdraw_if_unavailable)
	if not GameState.grants_changed.is_connected(_on_grants_changed):
		GameState.grants_changed.connect(_on_grants_changed)
	if not GameState.bonus_pick_replaced.is_connected(_on_bonus_replaced):
		GameState.bonus_pick_replaced.connect(_on_bonus_replaced)


## Muted terracotta in day, soft gold at night (same family as the gift).
static func accent(tokens: Dictionary) -> Color:
	return WelcomeGift.gift_accent(tokens)


# ---------------------------------------------------------------- state

func is_picker_open() -> bool:
	return is_instance_valid(_picker) and not _picker.is_queued_for_deletion() and not _picker.is_closed()


func get_picker() -> PackPicker:
	return _picker if is_picker_open() else null


func get_picker_source_sku() -> String:
	return _picker_source_sku if is_picker_open() else ""


func should_show_pick_card() -> bool:
	return GameState.can_choose_promo_pick()


## SKUs to tag in this shop build (empty: no banner, no tags).
func offer_skus() -> Array[String]:
	return GameState.get_promo_offer_skus()


## The confirm dialog line for `sku`, or "" when its purchase earns nothing.
func confirm_line(sku: String) -> String:
	return CONFIRM_LINE if GameState.promo_sku_earns_bonus(sku) else ""


## Celebration options after buying `sku`: offer the bonus pick when this
## purchase earned one and a pack is left to choose. `base` is kept, and its
## on_closed still runs.
func purchase_celebration_options(sku: String, base: Dictionary = {}) -> Dictionary:
	var opts := base.duplicate()
	if not GameState.has_promo_pick_for(sku) or GameState.get_unowned_store_packs().is_empty():
		return opts
	var user_cb: Callable = base.get("on_closed", Callable())
	opts["primary_text"] = CHOOSE_TEXT
	opts["secondary_text"] = "Later"
	opts["override_primary"] = true
	opts["primary_nav_silent"] = true
	opts["on_closed"] = func(action: String) -> void:
		if action == "primary":
			open_picker(sku)
		if user_cb.is_valid():
			user_cb.call(action)
	return opts


# ---------------------------------------------------------------- banner

func make_banner(tokens: Dictionary, is_phone: bool) -> Control:
	var acc := accent(tokens)
	var card := PanelContainer.new()
	card.name = "LaunchOfferBanner"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tokens["surface_alt"]).lerp(acc, 0.06)
	sb.border_color = acc.lerp(Color(tokens["border"]), 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12 if is_phone else 16
	sb.content_margin_right = 12 if is_phone else 16
	sb.content_margin_top = 8 if is_phone else 9
	sb.content_margin_bottom = 8 if is_phone else 9
	card.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var glyph := TagGlyph.new()
	glyph.accent = acc
	glyph.custom_minimum_size = Vector2(18, 18)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(glyph)

	var box: BoxContainer = VBoxContainer.new() if is_phone else HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 0 if is_phone else 12)
	hb.add_child(box)

	var t := Label.new()
	t.name = "LaunchOfferBannerTitle"
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.text = BANNER_TITLE
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 14 if is_phone else 15)
	t.add_theme_color_override("font_color", tokens["text"])
	box.add_child(t)

	var e := Label.new()
	e.name = "LaunchOfferBannerEnds"
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.text = GameState.get_promo_end_label()
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	e.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	e.add_theme_color_override("font_color", tokens["text_muted"])
	box.add_child(e)
	return card


## Small paper "+1 free" tag for a pack card.
## `on_art`: solid, so it reads on top of a picture.
func make_tag(tokens: Dictionary, on_art: bool = false) -> Control:
	var acc := accent(tokens)
	var pill := PanelContainer.new()
	pill.name = "LaunchOfferTag"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(acc.r, acc.g, acc.b, 0.10)
	sb.border_color = Color(acc.r, acc.g, acc.b, 0.45)
	sb.set_border_width_all(1)
	if on_art:
		sb.bg_color = Color(tokens["surface"])
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = TAG_TEXT
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", acc)
	pill.add_child(lbl)
	return pill


# ---------------------------------------------------------------- card

static func pick_card_title(count: int) -> String:
	return "You have 1 free pack to choose" if count <= 1 else "You have %d free packs to choose" % count


## The slim card shown at the top of the store while a pick is unused.
func make_pick_card(tokens: Dictionary, is_phone: bool) -> Control:
	var acc := accent(tokens)
	var count := mini(GameState.get_unused_promo_picks().size(), GameState.get_unowned_store_packs().size())
	var card := PanelContainer.new()
	card.name = "LaunchOfferPickCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UITheme.make_paper_card(tokens, 18)
	sb.border_color = acc.lerp(Color(tokens["border"]), 0.35)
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

	var glyph := WelcomeGift.GiftGlyph.new()
	glyph.accent = acc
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
	t.name = "LaunchOfferPickCardTitle"
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fit := _fit_pick_title(pick_card_title(count), is_phone)
	t.text = str(fit["text"])
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(t, int(fit["size"]))
	t.add_theme_color_override("font_color", tokens["text"])
	vb.add_child(t)

	var s := Label.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.text = "Launch offer bonus" if is_phone else "Launch offer bonus · any pack you like"
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.clip_text = true
	s.add_theme_font_size_override("font_size", 12 if is_phone else 13)
	s.add_theme_color_override("font_color", tokens["text_muted"])
	vb.add_child(s)

	var btn := Button.new()
	btn.name = "LaunchOfferPickCardChoose"
	btn.text = "Choose"
	btn.custom_minimum_size = Vector2(0 if is_phone else 120, 44)
	if is_phone:
		btn.add_theme_font_size_override("font_size", 15)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(btn, tokens, true, 22)
	UITheme.mark_nav_silent(btn)
	btn.pressed.connect(func() -> void: open_picker())
	hb.add_child(btn)
	CardPress.attach(card, func() -> void: open_picker(), [btn])
	return card


## Largest serif size (16 down to 14 on phones) that keeps the title on one
## line next to the glyph and the Choose button. When even 14 does not fit
## (narrow phones), break before "to choose" so the lines stay balanced.
func _fit_pick_title(text: String, is_phone: bool) -> Dictionary:
	if not is_phone:
		return {"text": text, "size": 19}
	var vp_w := 390.0
	if host != null and is_instance_valid(host) and host.is_inside_tree():
		vp_w = host.get_viewport_rect().size.x
	# shop side margins 16+16, card padding 10+10, glyph 34, gaps 10+10, button ~84
	var text_w := vp_w - 32.0 - 20.0 - 34.0 - 20.0 - 84.0
	var font := UITheme.get_serif_font()
	for sz in [16, 15, 14]:
		if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= text_w:
			return {"text": text, "size": sz}
	return {"text": text.replace(" to choose", "\nto choose"), "size": 15}


# ---------------------------------------------------------------- picker

## Opens the bonus picker for `source_sku` (default: the oldest unused pick).
func open_picker(source_sku: String = "") -> bool:
	if host == null or not is_instance_valid(host) or is_picker_open():
		return false
	var picks := GameState.get_unused_promo_picks()
	if source_sku.is_empty() and not picks.is_empty():
		source_sku = picks[0]
	if not picks.has(source_sku) or GameState.get_unowned_store_packs().is_empty():
		_toast(unavailable_message())
		return false
	var bought_title := str(GameState.get_store_pack_meta(GameState._pack_id_for_sku(source_sku)).get("title", ""))
	var picker := PackPicker.new()
	picker.name = "LaunchOfferPicker"
	picker.setup({
		"eyebrow": "Launch offer",
		"heading": "Choose your free pack",
		"subheading": ("Your bonus for buying %s. It's yours to keep." % bought_title) if not bought_title.is_empty() else "Your launch offer bonus. It's yours to keep.",
		"confirm_format": "Unlock %s for free?",
		"confirm_button_text": "Unlock Free",
		"packs": GameState.get_unowned_store_packs(),
		"texture_loader": Callable(host, "_load_texture") if host.has_method("_load_texture") else Callable(),
	})
	var sku_copy := source_sku
	picker.pack_chosen.connect(func(pack_id: String) -> void: _on_pack_chosen(sku_copy, pack_id))
	picker.closed.connect(func(_action: String) -> void:
		if _picker == picker:
			_picker = null
			_picker_source_sku = ""
	, CONNECT_ONE_SHOT)
	_picker = picker
	_picker_source_sku = source_sku
	host.add_child(picker)
	return true


func _on_pack_chosen(source_sku: String, pack_id: String) -> void:
	if not GameState.claim_promo_bonus(source_sku, pack_id):
		_toast(unavailable_message())
		return
	var shown := false
	if host != null and is_instance_valid(host) and host.has_method("_celebrate_pack_unlock"):
		shown = bool(host.call("_celebrate_pack_unlock", pack_id, "bonus"))
	if not shown:
		AudioManager.play_unlock()
		_toast("Your free pack is unlocked!")


func unavailable_message() -> String:
	if GameState.get_unowned_store_packs().is_empty():
		return "You already have every pack, so there's nothing left to choose."
	return "This free pack was already chosen, maybe on another device."


func _on_grants_changed(_ownership_changed: bool = false) -> void:
	_withdraw_if_unavailable()


## Closes the picker when its pick was used elsewhere (a ledger merge) or no
## pack is left to choose.
func _withdraw_if_unavailable() -> void:
	if not is_picker_open():
		return
	if GameState.has_promo_pick_for(_picker_source_sku) and not GameState.get_unowned_store_packs().is_empty():
		return
	_picker.close("dismiss")
	_toast(unavailable_message())


## Another device chose a different pack for the same purchase earlier.
func _on_bonus_replaced(_source_sku: String, old_pack_id: String, new_pack_id: String, old_lost: bool) -> void:
	if not old_lost:
		return
	if host != null and is_instance_valid(host):
		if host.has_method("is_celebration_open") and host.call("is_celebration_open") and str(host.get("_celebration_key")) == old_pack_id:
			var cel: Variant = host.get("_celebration_layer")
			if cel is Object and is_instance_valid(cel):
				cel.close("dismiss")
	var old_title := str(GameState.get_store_pack_meta(old_pack_id).get("title", "your first pick"))
	var new_title := str(GameState.get_store_pack_meta(new_pack_id).get("title", ""))
	if new_title.is_empty():
		_toast("Your free pack was already chosen on another device. %s is locked again; your progress is kept." % old_title)
	else:
		_toast("Your free pack was chosen on another device: %s. Your %s progress is kept." % [new_title, old_title])


func _toast(msg: String) -> void:
	if host != null and is_instance_valid(host) and host.has_method("_show_shop_toast"):
		host.call("_show_shop_toast", msg)


# ---------------------------------------------------------------- glyph

## A tiny price tag drawn in code (no extra asset).
class TagGlyph extends Control:
	var accent: Color = Color("#A0522D")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) * 0.5
		var pts := PackedVector2Array([
			o + Vector2(s * 0.10, s * 0.50),
			o + Vector2(s * 0.38, s * 0.18),
			o + Vector2(s * 0.90, s * 0.18),
			o + Vector2(s * 0.90, s * 0.82),
			o + Vector2(s * 0.38, s * 0.82),
		])
		draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.16))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, accent, maxf(1.0, s * 0.08), true)
		draw_circle(o + Vector2(s * 0.40, s * 0.50), s * 0.08, accent)
