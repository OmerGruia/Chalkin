extends Node

const PREVIEW_DURATION := 2.2

var _active_layer: CanvasLayer = null


func show_rewarded_ad(reason_label: String, on_rewarded: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		if on_rewarded.is_valid():
			on_rewarded.call()
		return
	if is_instance_valid(_active_layer):
		return

	var tokens := GameState.get_tokens()
	var layer := CanvasLayer.new()
	layer.name = "RewardedAdModal"
	layer.layer = 110
	_active_layer = layer
	get_tree().root.add_child(layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.08, 0.06, 0.05, 0.78)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.add_child(center)

	var card := PanelContainer.new()
	var vp_w := get_tree().root.get_visible_rect().size.x if get_tree() != null and get_tree().root != null else 440.0
	card.custom_minimum_size = Vector2(minf(440.0, maxf(260.0, vp_w - 32.0)), 250)
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "Optional Short Video"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(title_lbl, 24)
	title_lbl.add_theme_color_override("font_color", tokens["text"])
	vbox.add_child(title_lbl)

	var reason_lbl := Label.new()
	reason_lbl.text = reason_label if not reason_label.is_empty() else "Preparing your studio reward..."
	reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason_lbl.add_theme_font_size_override("font_size", 15)
	reason_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(reason_lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = tokens["surface_alt"]
	bg_sb.set_corner_radius_all(7)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = tokens["accent"]
	fill_sb.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fill_sb)
	vbox.add_child(bar)

	var status_lbl := Label.new()
	status_lbl.text = "Thank you — unlocking..."
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	vbox.add_child(status_lbl)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.apply_pill_button(cancel_btn, tokens, false, 20)
	UITheme.attach_button_feedback(cancel_btn)
	vbox.add_child(cancel_btn)

	var state := {"cancelled": false}
	var tween := layer.create_tween()
	tween.tween_property(bar, "value", 1.0, PREVIEW_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if state["cancelled"] or not is_instance_valid(layer) or layer.is_queued_for_deletion():
			return
		_active_layer = null
		AudioManager.play_wax_seal()
		if on_rewarded.is_valid():
			on_rewarded.call()
		layer.queue_free()
	)

	cancel_btn.pressed.connect(func() -> void:
		state["cancelled"] = true
		if tween != null and tween.is_valid():
			tween.kill()
		_active_layer = null
		if is_instance_valid(layer):
			layer.queue_free()
	)
