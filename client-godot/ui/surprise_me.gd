class_name SurpriseMe extends RefCounted
## Picks a random unstarted painting from the player's Library without repeating
## until every eligible painting has been shown. Keeps UI styling and icon drawing
## out of main.gd.

const ICON_SLOT := 18.0
const ICON_GAP := 7.0

var _seen: Dictionary = {}
var _last_id: String = ""
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Returns eligible paintings from `canvases` (caller passes Library paintings):
## 0% painted, not Grand Canvas, not a photo painting, and not locked.
static func build_pool(canvases: Array, completion_fn: Callable = Callable()) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var has_fn := completion_fn.is_valid()
	for raw in canvases:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var item := raw as Dictionary
		var cid := str(item.get("id", ""))
		var cdir := str(item.get("dir", ""))
		if cid.is_empty() or cdir.is_empty():
			continue
		if bool(item.get("is_boss", false)):
			continue
		if bool(item.get("is_custom_photo", false)):
			continue
		if bool(item.get("is_locked", false)):
			continue
		var prog := float(completion_fn.call(cid)) if has_fn else GameState.get_canvas_completion(cid)
		if prog > 0.0:
			continue
		pool.append(item)
	return pool


## Returns the pack's cover thumbnail path when a painting's own thumb is missing
## (for example, an owned pack that has not been downloaded yet).
static func fallback_thumb_path(item: Dictionary) -> String:
	var pack_id := str(item.get("pack_id", ""))
	if pack_id.is_empty():
		return ""
	var manifest := AssetCache.get_pack_manifest(pack_id)
	var cover := str(manifest.get("cover_thumb", ""))
	if cover.is_empty():
		return ""
	var user_path := "%s%s/%s" % [AssetCache.USER_PACKS_DIR, pack_id, cover]
	if FileAccess.file_exists(user_path):
		return user_path
	var res_path := "%s%s/%s" % [AssetCache.RES_PACKS_DIR, pack_id, cover]
	if ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path):
		return res_path
	return ""


func clear_history() -> void:
	_seen.clear()
	_last_id = ""


## Picks one painting from `pool`. Avoids repeats until the whole pool has been
## seen, then starts a fresh cycle without repeating the immediately previous pick.
func pick(pool: Array[Dictionary]) -> Dictionary:
	if pool.is_empty():
		return {}
	var candidates: Array[Dictionary] = []
	for item in pool:
		var cid := str(item.get("id", ""))
		if not _seen.has(cid):
			candidates.append(item)
	if candidates.is_empty():
		_seen.clear()
		for item in pool:
			var cid := str(item.get("id", ""))
			if pool.size() == 1 or cid != _last_id:
				candidates.append(item)
		if candidates.is_empty():
			candidates = pool.duplicate()
	var chosen: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var chosen_id := str(chosen.get("id", ""))
	_seen[chosen_id] = true
	_last_id = chosen_id
	return chosen


## Builds the centered slim row placed above the Paintings grid via ListColumn.set_row.
static func make_row(tokens: Dictionary, is_phone: bool, on_pressed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "SurpriseMeRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 44)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var btn := _SurpriseButton.new()
	btn.name = "SurpriseMeButton"
	btn.text = "Surprise Me"
	btn.accessibility_name = "Surprise Me"
	btn.custom_minimum_size = Vector2(156, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_pill_button(btn, tokens, false, 22)
	btn.add_theme_font_size_override("font_size", 14 if is_phone else 15)
	for sb_name in ["normal", "hover", "pressed", "disabled"]:
		var sb := btn.get_theme_stylebox(sb_name) as StyleBox
		if sb != null:
			var dup := sb.duplicate() as StyleBox
			dup.set_content_margin(SIDE_LEFT, dup.get_margin(SIDE_LEFT) + ICON_SLOT + ICON_GAP)
			btn.add_theme_stylebox_override(sb_name, dup)
	UITheme.mark_nav_silent(btn)
	btn.pressed.connect(func() -> void:
		if on_pressed.is_valid():
			on_pressed.call()
	)
	row.add_child(btn)
	return row


## Draws a tilted die showing five in the app's rounded-stroke icon style, centered
## beside the button label at any font size or theme.
class _SurpriseButton extends Button:
	func _draw() -> void:
		var sb := get_theme_stylebox("normal")
		var left := sb.get_margin(SIDE_LEFT) if sb != null else 16.0
		var right := sb.get_margin(SIDE_RIGHT) if sb != null else 16.0
		var room := size.x - left - right
		var font := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font != null else 80.0
		var text_x := left + maxf(0.0, (room - text_w) * 0.5)
		var center := Vector2(text_x - ICON_GAP - ICON_SLOT * 0.5, size.y * 0.5)
		var col := get_theme_color("font_disabled_color" if disabled else "font_color")
		_draw_die(center, col)

	func _draw_die(c: Vector2, col: Color) -> void:
		const HALF := 7.25
		const RADIUS := 2.6
		const PIP := 3.3
		const STEPS := 6
		var turn := deg_to_rad(-12.0)
		var pts := PackedVector2Array()
		for corner in 4:
			var mid := Vector2(HALF - RADIUS, HALF - RADIUS).rotated(corner * PI * 0.5)
			for step in STEPS + 1:
				var angle := (corner + float(step) / STEPS) * PI * 0.5
				pts.append(c + (mid + Vector2.from_angle(angle) * RADIUS).rotated(turn))
		pts.append(pts[0])
		draw_polyline(pts, col, 1.75, true)
		for pip: Vector2 in [Vector2.ZERO, Vector2(-PIP, -PIP), Vector2(PIP, -PIP), Vector2(-PIP, PIP), Vector2(PIP, PIP)]:
			draw_circle(c + pip.rotated(turn), 1.25, col, true, -1.0, true)
