class_name PurchaseDialog extends CanvasLayer
## "Unlock this?" for a pack or the Studio Pass. After the player confirms it stays up
## with a spinner until the App Store answers, so nothing ever seems to hang.

const LAYER := 105

signal buy_requested

var _host: Control
var _busy := false
var _ok: Button
var _cancel: Button
var _status: HBoxContainer
var _parts: Dictionary


## config: {title, lines: Array[String], note, price, covers: Array[Texture2D], accent}
static func open(host: Control, node_name: String, config: Dictionary) -> PurchaseDialog:
	var d := PurchaseDialog.new()
	d.name = node_name
	d.layer = LAYER
	d._host = host
	host.add_child(d)
	d._build(config)
	return d


func _build(config: Dictionary) -> void:
	var tokens := GameState.get_tokens()
	var is_phone := UITheme.is_phone_portrait(_host)
	# Modal.make builds on its own layer; this dialog is the layer, so take the contents.
	_parts = Modal.make(_host, "Tmp", LAYER, 420.0, tokens)
	var tmp: CanvasLayer = _parts["layer"]
	(_parts["scrim"] as Control).reparent(self, false)
	tmp.get_parent().remove_child(tmp)
	tmp.queue_free()
	var body: VBoxContainer = _parts["body"]
	body.add_theme_constant_override("separation", 10)

	var covers: Array = config.get("covers", [])
	if not covers.is_empty():
		var row := HBoxContainer.new()
		row.name = "PurchaseCover"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(0, 132 if is_phone else 150)
		row.add_theme_constant_override("separation", 2)
		body.add_child(row)
		for i in range(covers.size()):
			var art := RoundedArt.new(RoundedArt.in_row(i, covers.size(), 14.0), 0.035)
			art.texture = covers[i]
			row.add_child(art)

	Modal.add_title(body, str(config.get("title", "")), tokens, 22 if is_phone else 25)
	var lines: Array = config.get("lines", [])
	for i in range(lines.size()):
		var l := Modal.add_text(body, str(lines[i]), tokens, 16 if i == 0 and lines.size() > 1 else 14)
		if i == 0 and lines.size() > 1:
			l.add_theme_color_override("font_color", tokens["text"])
	if not str(config.get("note", "")).is_empty():
		var n := Modal.add_text(body, str(config["note"]), tokens, 13)
		n.name = "LaunchOfferConfirmLine"
		n.add_theme_color_override("font_color", LaunchOffer.accent(tokens))

	_status = HBoxContainer.new()
	_status.name = "PurchaseStatus"
	_status.visible = false
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.alignment = BoxContainer.ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(0, 48)
	_status.add_theme_constant_override("separation", 10)
	body.add_child(_status)
	var spin := Spinner.new(20.0)
	spin.color = tokens["accent"]
	_status.add_child(spin)
	var wait_lbl := Label.new()
	wait_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wait_lbl.text = "Contacting the App Store…"
	wait_lbl.add_theme_font_size_override("font_size", 14)
	wait_lbl.add_theme_color_override("font_color", tokens["text"])
	_status.add_child(wait_lbl)

	_ok = Button.new()
	_ok.name = "PurchaseConfirmButton"
	_ok.text = "Unlock · %s" % str(config.get("price", ""))
	_ok.custom_minimum_size = Vector2(0, 48)
	_ok.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(_ok, tokens, true, 22)
	_ok.pressed.connect(_on_ok)
	body.add_child(_ok)
	_cancel = Button.new()
	_cancel.name = "PurchaseCancelButton"
	_cancel.text = "Not Now"
	_cancel.custom_minimum_size = Vector2(0, 44)
	_cancel.focus_mode = Control.FOCUS_NONE
	UITheme.apply_pill_button(_cancel, tokens, false, 20)
	_cancel.pressed.connect(close)
	body.add_child(_cancel)
	Modal.on_tap_outside(_parts["scrim"], _parts["card"], func() -> void:
		if not _busy:
			close()
	)
	Modal.present(self, _parts["scrim"], _parts["card"])


func is_busy() -> bool:
	return _busy


func _on_ok() -> void:
	if _busy:
		return
	_busy = true
	_ok.visible = false
	_status.visible = true
	# The purchase goes on without the window; its result is announced either way.
	_cancel.text = "Hide"
	buy_requested.emit()


func close() -> void:
	Modal.dismiss(self)
