extends Control

const PACK_CATALOG := [
	{
		"pack_id": "starter_conservatory",
		"title": "The Glass Conservatory",
		"price": "Free",
		"desc": "Botanical starter atlas with Smooth & Cold-Press inks.",
		"sku": "",
	},
	{
		"pack_id": "paid_brass_observatory",
		"title": "The Brass Observatory",
		"price": "$3.99",
		"desc": "Unlocks Metallic Sheen ink + Celestial Swatch Tray.",
		"sku": "paid_brass_observatory",
	},
	{
		"pack_id": "paid_lantern_archipelago",
		"title": "The Lantern Archipelago",
		"price": "$4.99",
		"desc": "Unlocks Stained Glass ink + Archipelago Swatch Tray.",
		"sku": "paid_lantern_archipelago",
	},
]

const INK_CATALOG := [
	{"idx": 0, "name": "Smooth Matte", "hint": "Starter Ink"},
	{"idx": 1, "name": "Cold-Press", "hint": "Starter Ink"},
	{"idx": 2, "name": "Metallic Sheen", "hint": "15 Stamps or Brass Observatory"},
	{"idx": 3, "name": "Stained Glass", "hint": "30 Stamps or Lantern Archipelago"},
]

@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _back_btn: Button = $Margin/RootVBox/TopBar/BackButton
@onready var _title_label: Label = $Margin/RootVBox/TopBar/TitleLabel
@onready var _badge_chip: Label = $Margin/RootVBox/TopBar/BadgeChip
@onready var _stamps_label: Label = $Margin/RootVBox/TopBar/StampsLabel
@onready var _restore_btn: Button = $Margin/RootVBox/TopBar/RestoreButton
@onready var _status_label: Label = $Margin/RootVBox/StatusLabel

@onready var _bundle_card: PanelContainer = $Margin/RootVBox/ContentScroll/ContentVBox/BundleCard
@onready var _bundle_badge: Label = $Margin/RootVBox/ContentScroll/ContentVBox/BundleCard/BundleMargin/BundleHBox/BundleTextVBox/BundleBadge
@onready var _bundle_title: Label = $Margin/RootVBox/ContentScroll/ContentVBox/BundleCard/BundleMargin/BundleHBox/BundleTextVBox/BundleTitle
@onready var _bundle_desc: Label = $Margin/RootVBox/ContentScroll/ContentVBox/BundleCard/BundleMargin/BundleHBox/BundleTextVBox/BundleDesc
@onready var _bundle_btn: Button = $Margin/RootVBox/ContentScroll/ContentVBox/BundleCard/BundleMargin/BundleHBox/BundlePurchaseButton

@onready var _packs_header: Label = $Margin/RootVBox/ContentScroll/ContentVBox/PacksHeader
@onready var _packs_grid: GridContainer = $Margin/RootVBox/ContentScroll/ContentVBox/PacksGrid
@onready var _trays_header: Label = $Margin/RootVBox/ContentScroll/ContentVBox/TraysHeader
@onready var _trays_vbox: VBoxContainer = $Margin/RootVBox/ContentScroll/ContentVBox/TraysVBox
@onready var _inks_header: Label = $Margin/RootVBox/ContentScroll/ContentVBox/InksHeader
@onready var _inks_bar: PanelContainer = $Margin/RootVBox/ContentScroll/ContentVBox/InksBar
@onready var _inks_hbox: HBoxContainer = $Margin/RootVBox/ContentScroll/ContentVBox/InksBar/InksMargin/InksHBox


func _ready() -> void:
	_back_btn.pressed.connect(_on_back_pressed)
	_restore_btn.pressed.connect(_on_restore_pressed)
	_bundle_btn.pressed.connect(_on_bundle_purchase_pressed)
	resized.connect(_on_viewport_resized)

	GameState.theme_changed.connect(_on_theme_changed)
	GameState.settings_changed.connect(_on_settings_changed)

	_on_viewport_resized()
	_refresh_all()


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)


func _on_viewport_resized() -> void:
	var insets := UITheme.get_safe_insets(self)
	UITheme.apply_safe_margin(_margin, insets, 32, 24, 32, 24)
	if size.x < 760.0:
		_packs_grid.columns = 1
	elif size.x < 1080.0:
		_packs_grid.columns = 2
	else:
		_packs_grid.columns = 3


func _refresh_all() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	_bg_rect.color = tokens["bg"]
	UITheme.apply_serif_title(_title_label, 28)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_stamps_label.text = "Palette Stamps: %d" % GameState.palette_stamps
	_stamps_label.add_theme_color_override("font_color", tokens["accent"])
	_badge_chip.text = "★ Gilded Explorer" if GameState.gilded_explorer else ""
	_badge_chip.add_theme_color_override("font_color", tokens["accent"])
	_status_label.add_theme_color_override("font_color", tokens["accent"])

	UITheme.apply_pill_button(_back_btn, tokens, false, 18)
	UITheme.set_button_icon(_back_btn, "back", tokens, false, false)
	UITheme.apply_pill_button(_restore_btn, tokens, false, 18)

	_packs_header.add_theme_color_override("font_color", tokens["text"])
	_trays_header.add_theme_color_override("font_color", tokens["text"])
	_inks_header.add_theme_color_override("font_color", tokens["text"])

	_refresh_bundle(tokens)
	_rebuild_pack_cards(tokens)
	_rebuild_tray_rows(tokens)
	_rebuild_ink_summary(tokens)


func _refresh_bundle(tokens: Dictionary) -> void:
	_bundle_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	_bundle_badge.add_theme_color_override("font_color", tokens["accent"])
	UITheme.apply_serif_title(_bundle_title, 22)
	_bundle_title.add_theme_color_override("font_color", tokens["text"])
	_bundle_desc.add_theme_color_override("font_color", tokens["text_muted"])

	var bundle_owned := (
		GameState.has_pack("paid_brass_observatory")
		and GameState.has_pack("paid_lantern_archipelago")
		and GameState.gilded_explorer
	)
	_bundle_btn.disabled = bundle_owned
	_bundle_btn.text = "Owned" if bundle_owned else "Purchase $6.99"
	UITheme.apply_pill_button(_bundle_btn, tokens, not bundle_owned, 20)


func _rebuild_pack_cards(tokens: Dictionary) -> void:
	for child in _packs_grid.get_children():
		child.queue_free()

	for pack in PACK_CATALOG:
		var pack_id := str(pack["pack_id"])
		var owned := GameState.has_pack(pack_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
		_packs_grid.add_child(card)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 18)
		margin.add_theme_constant_override("margin_right", 18)
		margin.add_theme_constant_override("margin_top", 16)
		margin.add_theme_constant_override("margin_bottom", 16)
		card.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		margin.add_child(vbox)

		var top_row := HBoxContainer.new()
		vbox.add_child(top_row)

		var price_lbl := Label.new()
		price_lbl.text = "Owned" if owned else str(pack["price"])
		price_lbl.add_theme_font_size_override("font_size", 13)
		price_lbl.add_theme_color_override("font_color", tokens["accent"] if owned else tokens["text_muted"])
		price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(price_lbl)

		var title_lbl := Label.new()
		title_lbl.text = str(pack["title"])
		title_lbl.add_theme_font_size_override("font_size", 18)
		title_lbl.add_theme_color_override("font_color", tokens["text"])
		vbox.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(pack["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", tokens["text_muted"])
		vbox.add_child(desc_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		if owned:
			btn.text = "Owned"
			btn.disabled = true
			UITheme.apply_pill_button(btn, tokens, false, 18)
		else:
			var sku := str(pack["sku"])
			btn.text = "Purchase %s" % str(pack["price"])
			btn.pressed.connect(_on_pack_purchase_pressed.bind(sku, str(pack["title"])))
			UITheme.apply_pill_button(btn, tokens, true, 18)
		vbox.add_child(btn)


func _rebuild_tray_rows(tokens: Dictionary) -> void:
	for child in _trays_vbox.get_children():
		child.queue_free()

	for tray in GameState.get_available_swatch_trays():
		var tray_id := str(tray["id"])
		var unlocked := bool(tray["unlocked"])
		var is_active := (GameState.active_swatch_tray == tray_id)

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 14))
		_trays_vbox.add_child(row_card)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 16)
		margin.add_theme_constant_override("margin_right", 16)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		row_card.add_child(margin)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		margin.add_child(hbox)

		var swatches_hbox := HBoxContainer.new()
		swatches_hbox.add_theme_constant_override("separation", 6)
		hbox.add_child(swatches_hbox)
		for hex_str in tray.get("swatches", []):
			var pill := Panel.new()
			pill.custom_minimum_size = Vector2(24, 24)
			var pill_style := StyleBoxFlat.new()
			pill_style.bg_color = Color.html(str(hex_str))
			pill_style.set_corner_radius_all(12)
			pill_style.set_border_width_all(1)
			pill_style.border_color = tokens["border"]
			pill.add_theme_stylebox_override("panel", pill_style)
			swatches_hbox.add_child(pill)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(info_vbox)

		var name_lbl := Label.new()
		name_lbl.text = str(tray["name"])
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", tokens["text"])
		info_vbox.add_child(name_lbl)

		var hint_lbl := Label.new()
		hint_lbl.text = str(tray["unlock_hint"])
		hint_lbl.add_theme_font_size_override("font_size", 12)
		hint_lbl.add_theme_color_override("font_color", tokens["accent"] if unlocked else tokens["text_muted"])
		info_vbox.add_child(hint_lbl)

		var select_btn := Button.new()
		select_btn.custom_minimum_size = Vector2(108, 36)
		if is_active:
			select_btn.text = "Active"
			select_btn.disabled = true
			UITheme.apply_pill_button(select_btn, tokens, true, 16)
		elif unlocked:
			select_btn.text = "Select"
			select_btn.pressed.connect(_on_select_tray_pressed.bind(tray_id, str(tray["name"])))
			UITheme.apply_pill_button(select_btn, tokens, false, 16)
		else:
			select_btn.text = "Locked"
			select_btn.disabled = true
			UITheme.apply_pill_button(select_btn, tokens, false, 16)
		hbox.add_child(select_btn)


func _rebuild_ink_summary(tokens: Dictionary) -> void:
	_inks_bar.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 14))
	for child in _inks_hbox.get_children():
		child.queue_free()

	var unlocked_inks := GameState.get_effective_ink_textures()
	for ink in INK_CATALOG:
		var idx := int(ink["idx"])
		var is_unlocked := unlocked_inks.has(idx)

		var item_vbox := VBoxContainer.new()
		item_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_vbox.add_theme_constant_override("separation", 2)
		_inks_hbox.add_child(item_vbox)

		var title_lbl := Label.new()
		title_lbl.text = "%s %s" % ["✓" if is_unlocked else "○", str(ink["name"])]
		title_lbl.add_theme_font_size_override("font_size", 14)
		title_lbl.add_theme_color_override("font_color", tokens["text"] if is_unlocked else tokens["text_muted"])
		item_vbox.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "Unlocked" if is_unlocked else str(ink["hint"])
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", tokens["accent"] if is_unlocked else tokens["text_muted"])
		item_vbox.add_child(sub_lbl)


func _on_bundle_purchase_pressed() -> void:
	_simulate_purchase("bundle_launch_01", "Atlas Explorer Bundle")


func _on_pack_purchase_pressed(sku: String, label: String) -> void:
	_simulate_purchase(sku, label)


func _simulate_purchase(sku: String, label: String) -> void:
	if GameState.grant_local_dev_sku(sku):
		AudioManager.play_swatch_complete()
		_set_status("Unlocked %s!" % label)
		_refresh_all()


func _on_select_tray_pressed(tray_id: String, tray_name: String) -> void:
	if GameState.set_active_swatch_tray(tray_id):
		AudioManager.play_fill_note()
		_set_status("Active Swatch Tray: %s" % tray_name)
		_refresh_all()


func _on_restore_pressed() -> void:
	_refresh_all()
	_set_status("Purchases restored.")


func _set_status(msg: String) -> void:
	_status_label.text = msg
	_status_label.visible = not msg.is_empty()


func _on_back_pressed() -> void:
	TransitionManager.transition_to_scene("res://scenes/main.tscn")


func _on_theme_changed(_is_night: bool) -> void:
	_refresh_all()


func _on_settings_changed() -> void:
	_refresh_all()
