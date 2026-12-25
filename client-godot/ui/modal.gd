class_name Modal extends RefCounted
## Every window opens and closes the same way. The background fades, the card fades,
## grows a little and rises. Closing blocks taps from the first frame. When one window
## replaces another the background is handed over, so the screen never flashes.

const SCRIM_COLOR := Color(0.08, 0.06, 0.05, 0.62)
## A window on top of another only dims it a little more.
const SECOND_SCRIM_ALPHA := 0.32
const REDUCED_SEC := 0.12

static var _open: Array[WeakRef] = []
static var _closing: Array[WeakRef] = []


static func _still() -> bool:
	return DisplayServer.get_name() == "headless"


static func _reduced() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gs := tree.root.get_node_or_null("GameState") if tree != null else null
	return gs != null and bool(gs.get("reduced_motion"))


static func _hold_frames(sec: float = 0.4) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pacer := tree.root.get_node_or_null("FramePacer") if tree != null else null
	if pacer != null:
		pacer.call("hold", sec)


static func _live(list: Array[WeakRef]) -> Array[Node]:
	var out: Array[Node] = []
	for i in range(list.size() - 1, -1, -1):
		var n := list[i].get_ref() as Node
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
			list.remove_at(i)
		else:
			out.append(n)
	return out


## Lets a card move without its container pulling it back.
static func _ready_card(card: Control) -> void:
	card.offset_transform_enabled = true
	card.offset_transform_visual_only = true
	card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


## How dark the screen already is because of a window that is closing right now (0 to 1 of
## a full scrim). That window's own background is switched off: the caller takes over.
static func take_over_scrim() -> float:
	var dark := 0.0
	for root in _live(_closing):
		var scrim := root.get_meta("modal_scrim") as CanvasItem if root.has_meta("modal_scrim") else null
		if scrim != null and is_instance_valid(scrim) and not root.has_meta("modal_handed_over"):
			dark = maxf(dark, scrim.self_modulate.a)
			root.set_meta("modal_handed_over", true)
			scrim.self_modulate.a = 0.0
	return dark


## Plays the opening. `root` is what dismiss() frees (a CanvasLayer or a full-screen Control).
static func present(root: Node, scrim: ColorRect, card: Control, animate: bool = true) -> void:
	for other in _live(_open):
		if other != root:
			scrim.color.a = minf(scrim.color.a, SECOND_SCRIM_ALPHA)
			break
	root.set_meta("modal_scrim", scrim)
	root.set_meta("modal_card", card)
	_open.append(weakref(root))
	if _still() or not animate:
		return
	_hold_frames(0.4)
	var dark := take_over_scrim()
	scrim.self_modulate.a = dark
	card.modulate.a = 0.0
	var tw := root.create_tween().set_parallel(true)
	root.set_meta("modal_tween", tw)
	if _reduced():
		tw.tween_property(scrim, "self_modulate:a", 1.0, REDUCED_SEC)
		tw.tween_property(card, "modulate:a", 1.0, REDUCED_SEC)
		return
	_ready_card(card)
	card.offset_transform_scale = Vector2(0.96, 0.96)
	card.offset_transform_position = Vector2(0.0, 12.0)
	var wait := 0.06 if dark > 0.0 else 0.0
	tw.tween_property(scrim, "self_modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(wait).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_scale", Vector2.ONE, 0.24).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_position", Vector2.ZERO, 0.24).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Closes and frees `root`. Safe to call twice.
static func dismiss(root: Node, animate: bool = true) -> void:
	if root == null or not is_instance_valid(root) or root.is_queued_for_deletion() or root.has_meta("modal_closing"):
		return
	root.set_meta("modal_closing", true)
	for i in range(_open.size() - 1, -1, -1):
		if _open[i].get_ref() == root:
			_open.remove_at(i)
	if _still() or not animate or not root.is_inside_tree() or not root.has_meta("modal_card"):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.queue_free()
		return
	# Look-ups by name must not find a window that is on its way out.
	_hold_frames(0.4)
	root.name = "Closing_%s" % root.name
	_closing.append(weakref(root))
	var guard := Control.new()
	guard.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(guard)
	guard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.get_viewport().gui_release_focus()
	var opening: Variant = root.get_meta("modal_tween") if root.has_meta("modal_tween") else null
	if opening is Tween and (opening as Tween).is_valid():
		(opening as Tween).kill()
	var scrim := root.get_meta("modal_scrim") as CanvasItem
	var card := root.get_meta("modal_card") as Control
	var tw := root.create_tween().set_parallel(true)
	var out := REDUCED_SEC if _reduced() else 0.15
	if is_instance_valid(card):
		tw.tween_property(card, "modulate:a", 0.0, out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if not _reduced():
			_ready_card(card)
			tw.tween_property(card, "offset_transform_scale", Vector2(0.98, 0.98), out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(scrim):
		tw.tween_method(func(v: float) -> void:
			if is_instance_valid(scrim) and not root.has_meta("modal_handed_over"):
				scrim.self_modulate.a = v
		, scrim.self_modulate.a, 0.0, out + 0.01).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(root.queue_free)


static func is_open(root: Variant) -> bool:
	return root is Node and is_instance_valid(root) and not (root as Node).is_queued_for_deletion() and not (root as Node).has_meta("modal_closing")


## Calls `cb` for a tap that starts and ends on the scrim, outside the card.
## True while any window with a dimmed page behind it is up under this host.
static func any_open(host: Node) -> bool:
	for layer in host.find_children("*", "CanvasLayer", true, false):
		if not (layer as CanvasLayer).visible or layer.is_queued_for_deletion():
			continue
		for c in layer.get_children():
			if c is ColorRect and (c as ColorRect).visible and (c as ColorRect).mouse_filter == Control.MOUSE_FILTER_STOP:
				return true
	return false


static func on_tap_outside(scrim: Control, card: Control, cb: Callable) -> void:
	var press := {"pos": Vector2.INF}
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		var down := false
		var pos := Vector2.ZERO
		if ev is InputEventScreenTouch:
			down = (ev as InputEventScreenTouch).pressed
			pos = (ev as InputEventScreenTouch).position
		elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			down = (ev as InputEventMouseButton).pressed
			pos = (ev as InputEventMouseButton).position
		else:
			return
		var inside := is_instance_valid(card) and card.get_global_rect().has_point(scrim.get_global_transform() * pos)
		if down:
			press["pos"] = Vector2.INF if inside else pos
		else:
			var ok: bool = not inside and (press["pos"] as Vector2).distance_to(pos) <= 18.0
			press["pos"] = Vector2.INF
			if ok:
				cb.call()
	)


## A centred paper card on its own layer. Returns {layer, scrim, card, body}; fill `body`,
## then call present(layer, scrim, card).
static func make(host: Control, node_name: String, layer_index: int, max_width: float, tokens: Dictionary, pad: int = 0) -> Dictionary:
	var vp_w := host.size.x if host.size.x > 0.0 else host.get_viewport_rect().size.x
	var is_phone := UITheme.is_phone_portrait(host)
	var layer := CanvasLayer.new()
	layer.name = node_name
	layer.layer = layer_index
	host.add_child(layer)
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = SCRIM_COLOR
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.add_child(center)
	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size = Vector2(minf(vp_w - 32.0, max_width), 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 20))
	center.add_child(card)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := pad if pad > 0 else (20 if is_phone else 26)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, p)
	card.add_child(margin)
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 14)
	margin.add_child(body)
	return {"layer": layer, "scrim": scrim, "card": card, "body": body}


static func add_title(body: Control, text: String, tokens: Dictionary, font_size: int = 22) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(l, font_size)
	l.add_theme_color_override("font_color", tokens["text"])
	body.add_child(l)
	return l


static func add_text(body: Control, text: String, tokens: Dictionary, font_size: int = 14) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", tokens["text_muted"])
	body.add_child(l)
	return l


## "Are you sure?": a title, a line, Cancel, and one action. Tapping outside cancels.
static func confirm(host: Control, node_name: String, layer_index: int, title: String, text: String, action: String, on_confirm: Callable, danger: bool = false) -> CanvasLayer:
	var tokens: Dictionary = host.get_node("/root/GameState").call("get_tokens")
	var m := make(host, node_name, layer_index, 400.0, tokens)
	var layer: CanvasLayer = m["layer"]
	add_title(m["body"], title, tokens)
	add_text(m["body"], text, tokens)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	(m["body"] as Control).add_child(row)
	var cancel := Button.new()
	cancel.name = "CancelButton"
	cancel.text = "Cancel"
	var ok := Button.new()
	ok.name = "ConfirmButton"
	ok.text = action
	for b: Button in [cancel, ok]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(b, tokens, b == ok, 18)
		row.add_child(b)
	if danger:
		UITheme.apply_danger_fill(ok, tokens, 18)
	cancel.pressed.connect(func() -> void: dismiss(layer))
	ok.pressed.connect(func() -> void:
		dismiss(layer)
		on_confirm.call()
	)
	on_tap_outside(m["scrim"], m["card"], func() -> void: dismiss(layer))
	present(layer, m["scrim"], m["card"])
	return layer


## For windows that stay in the scene and are only shown and hidden (Settings, Start Fresh).
static func show_panel(scrim: CanvasItem, card: Control, rise: float = 12.0, from_scale: float = 0.96, sec: float = 0.24) -> void:
	_stop_panel(card)
	if scrim != null:
		scrim.visible = true
	var fresh := not card.visible
	card.visible = true
	if _still():
		return
	_hold_frames(0.4)
	_ready_card(card)
	var tw := card.create_tween().set_parallel(true)
	card.set_meta("panel_tween", tw)
	var reduced := _reduced()
	if fresh:
		card.modulate.a = 0.0
		if scrim != null:
			scrim.self_modulate.a = 0.0
		card.offset_transform_scale = Vector2.ONE if reduced else Vector2.ONE * from_scale
		card.offset_transform_position = Vector2.ZERO if reduced else Vector2(0.0, rise)
	var fade := REDUCED_SEC if reduced else minf(0.18, sec)
	if scrim != null:
		tw.tween_property(scrim, "self_modulate:a", 1.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_scale", Vector2.ONE, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_position", Vector2.ZERO, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Settings: slides up from below the screen, solid all the way.
static func slide_up_panel(scrim: CanvasItem, card: Control) -> void:
	if _reduced() or _still() or card.visible:
		show_panel(scrim, card)
		return
	_stop_panel(card)
	_hold_frames(0.4)
	scrim.visible = true
	scrim.self_modulate.a = 0.0
	card.visible = true
	card.modulate.a = 1.0
	_ready_card(card)
	card.offset_transform_scale = Vector2.ONE
	card.offset_transform_position = Vector2(0.0, card.get_viewport_rect().size.y - card.get_global_rect().position.y)
	var tw := card.create_tween().set_parallel(true)
	card.set_meta("panel_tween", tw)
	tw.tween_property(scrim, "self_modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "offset_transform_position", Vector2.ZERO, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func hide_panel(scrim: CanvasItem, card: Control, sink: float = 0.0, to_scale: float = 0.98) -> void:
	_stop_panel(card)
	if _still() or not card.is_inside_tree() or not card.visible:
		card.visible = false
		if scrim != null:
			scrim.visible = false
		return
	# Nothing on a window that is closing can be tapped.
	_hold_frames(0.4)
	var guard := Control.new()
	guard.mouse_filter = Control.MOUSE_FILTER_STOP
	guard.top_level = true
	card.add_child(guard, false, Node.INTERNAL_MODE_BACK)
	guard.size = card.get_viewport_rect().size
	card.set_meta("panel_guard", guard)
	_ready_card(card)
	var out := REDUCED_SEC if _reduced() else 0.15
	var tw := card.create_tween().set_parallel(true)
	card.set_meta("panel_tween", tw)
	tw.tween_property(card, "modulate:a", 0.0, out).set_trans(Tween.TRANS_SINE)
	if scrim != null:
		tw.tween_property(scrim, "self_modulate:a", 0.0, out + 0.01).set_trans(Tween.TRANS_SINE)
	if not _reduced():
		tw.tween_property(card, "offset_transform_scale", Vector2.ONE * to_scale, out).set_trans(Tween.TRANS_SINE)
		tw.tween_property(card, "offset_transform_position", Vector2(0.0, sink), out).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func() -> void:
		_stop_panel(card)
		card.visible = false
		if scrim != null:
			scrim.visible = false
	)


static func _stop_panel(card: Control) -> void:
	var tw: Variant = card.get_meta("panel_tween") if card.has_meta("panel_tween") else null
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	var guard: Variant = card.get_meta("panel_guard") if card.has_meta("panel_guard") else null
	if guard is Node and is_instance_valid(guard):
		(guard as Node).queue_free()
	if card.has_meta("panel_guard"):
		card.remove_meta("panel_guard")
