class_name PackStatus extends PanelContainer
## Is this pack on the device? On a pack's page this is a row above the paintings with a
## Download button; the Shop has the same row for all packs at once. In an odd pack it is also a card in the empty spot of the last row,
## which counts the finished paintings.

var _pack_id := "" # "" = every pack the player has
var _shown := false
var _title: Label
var _note: Label
var _bar: ProgressBar
var _button: Button


static func row(pack_id: String, tokens: Dictionary) -> PackStatus:
	var s := PackStatus.new()
	s.name = "PackOfflineRow"
	s._pack_id = pack_id
	s._build_row(tokens)
	s._refresh()
	return s


## For the Shop: hidden while there is nothing to download.
static func row_for_all(tokens: Dictionary) -> PackStatus:
	var s := row("", tokens)
	s.name = "AllPacksOfflineRow"
	return s


static func card(pack_id: String, done: int, total: int, tokens: Dictionary, is_phone: bool) -> PackStatus:
	var s := PackStatus.new()
	s.name = "PackProgressCard"
	s._pack_id = pack_id
	s._build_card(done, total, tokens, is_phone)
	s._refresh()
	return s


func _enter_tree() -> void:
	PackDownloads.changed.connect(_on_changed)


func _exit_tree() -> void:
	PackDownloads.changed.disconnect(_on_changed)


func _on_changed(pack_id: String) -> void:
	# A pack that failed or finished lets the next one start, so other rows may change too.
	if _pack_id.is_empty() or pack_id.is_empty() or pack_id == _pack_id or not PackDownloads.is_ready(_pack_id):
		_refresh()


func _build_row(tokens: Dictionary) -> void:
	add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	var pad := _pad(16, 10)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	pad.add_child(line)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 5)
	line.add_child(text)
	_note = _label(14, tokens["text"])
	_note.name = "PackOfflineNote"
	text.add_child(_note)
	_bar = _make_bar(tokens)
	text.add_child(_bar)
	_button = Button.new()
	_button.name = "PackDownloadButton"
	_button.custom_minimum_size = Vector2(0, 44)
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.focus_mode = Control.FOCUS_NONE
	_button.mouse_filter = Control.MOUSE_FILTER_PASS
	UITheme.apply_pill_button(_button, tokens, true, 22)
	UITheme.attach_button_feedback(_button)
	_button.pressed.connect(func() -> void:
		if _pack_id.is_empty():
			PackDownloads.start_all()
		else:
			PackDownloads.start(_pack_id)
	)
	line.add_child(_button)


func _build_card(done: int, total: int, tokens: Dictionary, is_phone: bool) -> void:
	# Flat, not a raised card: it is not a painting and cannot be opened.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tokens["surface"], 0.45)
	sb.border_color = Color(tokens["border"], 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := _pad(14, 14)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	pad.add_child(col)
	_title = _label(14, tokens["text"])
	_title.name = "PackFinishedCount"
	_title.text = "All %d finished" % total if done >= total else "%d of %d finished" % [done, total]
	UITheme.apply_serif_title(_title, 19 if is_phone else 24)
	_title.add_theme_color_override("font_color", tokens["text"])
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	var bar := _make_bar(tokens)
	bar.name = "PackFinishedBar"
	bar.value = 100.0 * done / maxf(1.0, total)
	bar.custom_minimum_size.x = 96.0 if is_phone else 160.0
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(bar)
	_note = _label(12 if is_phone else 13, tokens["text_muted"])
	_note.name = "PackOfflineNote"
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_note)


func _refresh_all() -> void:
	var left := PackDownloads.missing()
	# Once shown it stays for this visit, so the last pack ends with "ready", not a jump.
	_shown = _shown or not left.is_empty()
	visible = PackDownloads.is_available() and _shown
	var loading := PackDownloads.is_loading_all(left)
	var problem := PackDownloads.problem_with(left)
	var waiting := not loading and left.any(PackDownloads.is_waiting_for_wifi)
	_bar.visible = loading
	_bar.value = PackDownloads.current_progress() * 100.0
	_button.visible = not left.is_empty() and not loading
	_button.text = "Use Mobile Data" if waiting else ("Download All" if problem.is_empty() else "Try Again")
	if left.is_empty():
		_note.text = "All your packs are ready offline"
	elif loading:
		_note.text = "Downloading your packs... %d left" % left.size()
	elif waiting:
		_note.text = "Waiting for Wi-Fi · " + PackDownloads.size_text(left)
	elif not problem.is_empty():
		_note.text = problem
	else:
		var size := PackDownloads.size_text(left)
		_note.text = "All packs offline" + ("" if size.is_empty() else " · " + size)


func _refresh() -> void:
	if _pack_id.is_empty():
		_refresh_all()
		return
	var here := PackDownloads.is_ready(_pack_id)
	var loading := not here and PackDownloads.is_loading(_pack_id)
	var part := PackDownloads.progress(_pack_id)
	var waiting := not here and not loading and PackDownloads.is_waiting_for_wifi(_pack_id)
	if _button == null:
		_note.visible = PackDownloads.is_available()
		_note.text = "Ready offline" if here else ("Downloading..." if loading else ("Waiting for Wi-Fi" if waiting else "Not downloaded yet"))
		return
	_bar.visible = loading
	_bar.value = part * 100.0
	_button.visible = not here and not loading
	var problem := PackDownloads.problem(_pack_id)
	_button.text = "Try Again" if not problem.is_empty() else "Download"
	if here:
		_note.text = "Ready offline"
	elif loading:
		_note.text = "Downloading... %d%%" % roundi(part * 100.0) if part > 0.0 else "Waiting to download..."
	elif not problem.is_empty():
		_note.text = problem
	elif waiting:
		_note.text = "Waiting for Wi-Fi · " + PackDownloads.size_text([_pack_id] as Array[String])
	else:
		var size := PackDownloads.size_text([_pack_id] as Array[String])
		_note.text = "Paint offline" + ("" if size.is_empty() else " · " + size)


func _pad(side: int, end: int) -> MarginContainer:
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for m in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + m, side)
	for m in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + m, end)
	add_child(pad)
	return pad


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_bar(tokens: Dictionary) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, 6)
	for part: Array in [["background", tokens["border"]], ["fill", tokens["accent"]]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = part[1]
		sb.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part[0], sb)
	return bar


# ---------------------------------------------------------------- Studio Pass

## Asked once: the pass has every pack, which is a lot to download without a yes.
static func offer_all(host: Control) -> CanvasLayer:
	GameState.offline_all_asked = true
	GameState.save_settings()
	var tokens := GameState.get_tokens()
	var win := Modal.make(host, "OfflineAllCard", 106, 400.0, tokens)
	var layer: CanvasLayer = win["layer"]
	var body: Control = win["body"]
	var size := PackDownloads.size_text(PackDownloads.missing())
	Modal.add_title(body, "Download All Paintings?", tokens)
	Modal.add_text(body, "Then you can paint any of them without internet.%s You can also do this later in the Shop or in Settings." % ("" if size.is_empty() else " They take about %s." % size), tokens)
	var yes := Button.new()
	yes.name = "DownloadAllButton"
	yes.text = "Download All"
	var later := Button.new()
	later.name = "DownloadLaterButton"
	later.text = "Later"
	for b: Button in [yes, later]:
		b.custom_minimum_size = Vector2(0, 48)
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(b, tokens, b == yes, 24)
		body.add_child(b)
	yes.pressed.connect(func() -> void:
		Modal.dismiss(layer)
		PackDownloads.start_all()
	)
	later.pressed.connect(func() -> void: Modal.dismiss(layer))
	Modal.on_tap_outside(win["scrim"], win["card"], func() -> void: Modal.dismiss(layer))
	Modal.present(layer, win["scrim"], win["card"])
	return layer


## The same button in Settings, after `after`, for anyone who has packs.
static func sync_settings_button(after: Control) -> void:
	var box := after.get_parent()
	var btn := box.get_node_or_null("OfflineAllButton") as Button
	var wanted := PackDownloads.is_available() and GameState.get_store_painting_packs().any(func(p: Dictionary) -> bool: return GameState.has_store_pack(str(p["id"])))
	if btn == null:
		if not wanted:
			return
		btn = Button.new()
		btn.name = "OfflineAllButton"
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(PackDownloads.start_all)
		btn.pressed.connect(func() -> void: sync_settings_button(after))
		var on_change := func(_pack: String) -> void:
			if btn.is_visible_in_tree():
				sync_settings_button(after)
		PackDownloads.changed.connect(on_change)
		btn.tree_exiting.connect(func() -> void: PackDownloads.changed.disconnect(on_change), CONNECT_ONE_SHOT)
		box.add_child(btn)
		box.move_child(btn, after.get_index() + 1)
	btn.visible = wanted
	if not wanted:
		return
	var left := PackDownloads.missing()
	var loading := PackDownloads.is_loading_all(left)
	btn.disabled = left.is_empty() or loading
	if left.is_empty():
		btn.text = "All Your Packs Are Ready Offline"
	elif loading:
		btn.text = "Downloading Packs · %d Left" % left.size()
	elif left.any(PackDownloads.is_waiting_for_wifi):
		btn.text = "Waiting for Wi-Fi · Use Mobile Data"
	else:
		var size := PackDownloads.size_text(left)
		btn.text = "Download All Packs" + ("" if size.is_empty() else " · " + size)
	UITheme.apply_pill_button(btn, GameState.get_tokens(), false, 22)
