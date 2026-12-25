class_name ReminderCard extends RefCounted
## "Remind you to finish?": shown once, on Home, after a painting is left halfway.

const LAYER := 106


static func show_on(host: Control) -> CanvasLayer:
	GameState.reminders_asked = true
	GameState.save_settings()
	var tokens := GameState.get_tokens()
	var win := Modal.make(host, "ReminderCard", LAYER, 400.0, tokens)
	var layer: CanvasLayer = win["layer"]
	var body: Control = win["body"]
	var thumb := "user://thumbs/%s.png" % Reminders.just_left.validate_filename()
	var img := Image.load_from_file(ProjectSettings.globalize_path(thumb)) if FileAccess.file_exists(thumb) else null
	if img != null and not img.is_empty():
		var art := TextureRect.new()
		art.name = "ReminderArt"
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture = ImageTexture.create_from_image(img)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(0, 170)
		body.add_child(art)
	Modal.add_title(body, "Remind You to Finish?", tokens)
	Modal.add_text(body, "If a painting is left waiting, Chalkin can send a quiet reminder in the evening. Three at most, then it stops.", tokens)
	var yes := Button.new()
	yes.name = "RemindMeButton"
	yes.text = "Remind Me"
	var no := Button.new()
	no.name = "NotNowButton"
	no.text = "Not Now"
	for b: Button in [yes, no]:
		b.custom_minimum_size = Vector2(0, 48)
		b.focus_mode = Control.FOCUS_NONE
		UITheme.apply_pill_button(b, tokens, b == yes, 24)
		body.add_child(b)
	yes.pressed.connect(func() -> void:
		Modal.dismiss(layer)
		Reminders.turn_on()
	)
	no.pressed.connect(func() -> void: Modal.dismiss(layer))
	Modal.on_tap_outside(win["scrim"], win["card"], func() -> void: Modal.dismiss(layer))
	Modal.present(layer, win["scrim"], win["card"])
	return layer


## The switch in Settings, right after `after`. It follows what iOS allows, so it can only
## stay on when reminders really work.
static func settings_switch(after: Control) -> CheckButton:
	var box := after.get_parent()
	var check := box.get_node_or_null("RemindersCheck") as CheckButton
	if check == null:
		check = CheckButton.new()
		check.name = "RemindersCheck"
		check.text = "Painting Reminders"
		check.custom_minimum_size = Vector2(0, 44)
		check.toggled.connect(func(on: bool) -> void:
			if on == GameState.reminders_enabled:
				return
			if on:
				Reminders.turn_on(true)
			else:
				Reminders.turn_off()
		)
		box.add_child(check)
		box.move_child(check, after.get_index() + 1)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		check.add_theme_color_override(c, GameState.get_tokens()["text"])
	return check


## iOS asks only once, so after a "no" only its own Settings app can allow reminders.
static func show_blocked(host: Control) -> void:
	Modal.confirm(host, "RemindersBlocked", 111, "Notifications Are Off",
		"Allow notifications for Chalkin in your device's Settings to get painting reminders.", "Open Settings",
		Reminders.open_ios_settings)
