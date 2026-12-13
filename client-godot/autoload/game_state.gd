extends Node

signal theme_changed(is_night: bool)
signal settings_changed

const SAVES_DIR := "user://saves/"
const SETTINGS_PATH := "user://settings.json"
const TIER1_CANVAS_IDS := ["ftue_sunlit_fern", "demo_conservatory_60"]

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

var ambient_enabled: bool = true:
	set(v):
		if ambient_enabled != v:
			ambient_enabled = v
			settings_changed.emit()
			save_settings()

var ftue_completed: bool = false:
	set(v):
		if ftue_completed != v:
			ftue_completed = v
			settings_changed.emit()
			save_settings()

var unlock_early: bool = false:
	set(v):
		if unlock_early != v:
			unlock_early = v
			settings_changed.emit()
			save_settings()

var completed_canvases: Dictionary = {}
var unlocked_mixes_by_canvas: Dictionary = {}
var newly_completed_canvas_id: String = ""
var selected_canvas_dir: String = "res://assets/mock_canvases/ftue_sunlit_fern"
var apple_signin_enabled: bool = false
var display_name: String = "Botanist"
var palette_stamps: int = 0
var active_daily_mode: bool = false
var active_daily_date: String = ""
var active_daily_theme: String = ""
var active_daily_canvas_id: String = ""
var _is_loading_settings: bool = false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	load_settings()


func get_tokens() -> Dictionary:
	return NIGHT_TOKENS if night_mode else LIGHT_TOKENS


func get_paper_base_rgb() -> Vector3:
	return get_tokens()["paper_rgb"]


func get_save_path(canvas_id: String, mode: String = "paint_by_number") -> String:
	var safe_id := canvas_id.validate_filename()
	var safe_mode := mode.validate_filename()
	return "%s%s__%s.json" % [SAVES_DIR, safe_id, safe_mode]


func save_submission_state(canvas_id: String, state: Dictionary, mode: String = "") -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	var resolved_mode := mode if not mode.is_empty() else str(state.get("mode", "paint_by_number"))
	var path := get_save_path(canvas_id, resolved_mode)
	var json_str := JSON.stringify(state)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(json_str)
	file.close()
	return OK


func load_submission_state(canvas_id: String, mode: String = "paint_by_number") -> Dictionary:
	var path := get_save_path(canvas_id, mode)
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


func merge_remote_state(canvas_id: String, mode: String, remote_state: Dictionary) -> Dictionary:
	var local_state := load_submission_state(canvas_id, mode)
	var merged := SaveSync.merge_states(local_state, remote_state, mode)
	save_submission_state(canvas_id, merged, mode)
	return merged


func set_canvas_completion(canvas_id: String, percent: float) -> void:
	var clamped := clampf(percent, 0.0, 1.0)
	var prev := float(completed_canvases.get(canvas_id, 0.0))
	if absf(clamped - prev) > 0.0005 or not completed_canvases.has(canvas_id):
		completed_canvases[canvas_id] = clamped
		settings_changed.emit()
		save_settings()


func get_canvas_completion(canvas_id: String) -> float:
	return clampf(float(completed_canvases.get(canvas_id, 0.0)), 0.0, 1.0)


func get_tier1_completion_count() -> int:
	var count := 0
	for cid in TIER1_CANVAS_IDS:
		if get_canvas_completion(cid) >= 0.999:
			count += 1
	return count


func is_tier2_recommended_unlocked() -> bool:
	return unlock_early or get_tier1_completion_count() >= 2


func unlock_canvas_mix(canvas_id: String, palette_idx: int) -> void:
	var arr: Array = unlocked_mixes_by_canvas.get(canvas_id, [])
	if not arr.has(palette_idx):
		arr.append(palette_idx)
		unlocked_mixes_by_canvas[canvas_id] = arr
		save_settings()


func is_canvas_mix_unlocked(canvas_id: String, palette_idx: int) -> bool:
	var arr: Array = unlocked_mixes_by_canvas.get(canvas_id, [])
	return arr.has(palette_idx)


func add_palette_stamps(delta: int) -> void:
	if delta == 0:
		return
	palette_stamps = maxi(0, palette_stamps + delta)
	settings_changed.emit()
	save_settings()


func set_display_name(new_name: String) -> void:
	var cleaned := new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Botanist"
	if display_name != cleaned:
		display_name = cleaned
		settings_changed.emit()
		save_settings()


func save_settings() -> void:
	if _is_loading_settings:
		return
	var data := {
		"night_mode": night_mode,
		"reduced_motion": reduced_motion,
		"colorblind_symbols": colorblind_symbols,
		"palette_on_right": palette_on_right,
		"muted": muted,
		"ambient_enabled": ambient_enabled,
		"ftue_completed": ftue_completed,
		"unlock_early": unlock_early,
		"display_name": display_name,
		"palette_stamps": palette_stamps,
		"completed_canvases": completed_canvases,
		"unlocked_mixes_by_canvas": unlocked_mixes_by_canvas,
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
	_is_loading_settings = true
	night_mode = bool(parsed.get("night_mode", false))
	reduced_motion = bool(parsed.get("reduced_motion", false))
	colorblind_symbols = bool(parsed.get("colorblind_symbols", false))
	palette_on_right = bool(parsed.get("palette_on_right", true))
	muted = bool(parsed.get("muted", false))
	ambient_enabled = bool(parsed.get("ambient_enabled", true))
	ftue_completed = bool(parsed.get("ftue_completed", false))
	unlock_early = bool(parsed.get("unlock_early", false))
	display_name = str(parsed.get("display_name", "Botanist"))
	palette_stamps = int(parsed.get("palette_stamps", 0))
	var cc: Variant = parsed.get("completed_canvases", {})
	if typeof(cc) == TYPE_DICTIONARY:
		completed_canvases = cc
	var um: Variant = parsed.get("unlocked_mixes_by_canvas", {})
	if typeof(um) == TYPE_DICTIONARY:
		unlocked_mixes_by_canvas = um
	_is_loading_settings = false
