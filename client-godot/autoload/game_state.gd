extends Node

signal theme_changed(is_night: bool)
signal settings_changed

const SAVES_DIR := "user://saves/"
const SETTINGS_PATH := "user://settings.json"

const LIGHT_TOKENS := {
	"bg": Color("#F5F0E6"),
	"surface": Color("#FAF7F2"),
	"surface_alt": Color("#EFE8DA"),
	"paper_rgb": Vector3(0.980, 0.969, 0.949),
	"text": Color("#241F1A"),
	"text_muted": Color("#6E655B"),
	"accent": Color("#3D5A80"),
	"border": Color("#D9CEBE"),
	"ink": Color("#2B2521"),
}

const NIGHT_TOKENS := {
	"bg": Color("#1E1B18"),
	"surface": Color("#2A2521"),
	"surface_alt": Color("#36302B"),
	"paper_rgb": Vector3(0.918, 0.894, 0.855),
	"text": Color("#F4EFE6"),
	"text_muted": Color("#B8AEA2"),
	"accent": Color("#6B9AC4"),
	"border": Color("#463E37"),
	"ink": Color("#2B2521"),
}

var night_mode: bool = false:
	set(v):
		if night_mode != v:
			night_mode = v
			theme_changed.emit(night_mode)
			settings_changed.emit()
			save_settings()

var reduced_motion: bool = false:
	set(v):
		if reduced_motion != v:
			reduced_motion = v
			settings_changed.emit()
			save_settings()

var colorblind_symbols: bool = false:
	set(v):
		if colorblind_symbols != v:
			colorblind_symbols = v
			settings_changed.emit()
			save_settings()

var palette_on_right: bool = true:
	set(v):
		if palette_on_right != v:
			palette_on_right = v
			settings_changed.emit()
			save_settings()

var muted: bool = false:
	set(v):
		if muted != v:
			muted = v
			settings_changed.emit()
			save_settings()

var selected_canvas_dir: String = "res://assets/mock_canvases/ftue_sunlit_fern"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	load_settings()


func get_tokens() -> Dictionary:
	return NIGHT_TOKENS if night_mode else LIGHT_TOKENS


func get_paper_base_rgb() -> Vector3:
	return get_tokens()["paper_rgb"]


func get_save_path(canvas_id: String) -> String:
	var safe_id := canvas_id.validate_filename()
	return "%s%s_submission_state.json" % [SAVES_DIR, safe_id]


func save_submission_state(canvas_id: String, state: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	var path := get_save_path(canvas_id)
	var json_str := JSON.stringify(state)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(json_str)
	file.close()
	return OK


func load_submission_state(canvas_id: String) -> Dictionary:
	var path := get_save_path(canvas_id)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func save_settings() -> void:
	var data := {
		"night_mode": night_mode,
		"reduced_motion": reduced_motion,
		"colorblind_symbols": colorblind_symbols,
		"palette_on_right": palette_on_right,
		"muted": muted,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
		file.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	night_mode = bool(parsed.get("night_mode", false))
	reduced_motion = bool(parsed.get("reduced_motion", false))
	colorblind_symbols = bool(parsed.get("colorblind_symbols", false))
	palette_on_right = bool(parsed.get("palette_on_right", true))
	muted = bool(parsed.get("muted", false))
