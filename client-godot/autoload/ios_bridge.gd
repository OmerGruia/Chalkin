extends Node

signal photo_picked(status: String, path_or_error: String)
signal photo_built(status: String, out_dir_or_error: String)

const PHOTO_PICK_REQ_TMP := "user://exports/.photo_pick_request.tmp"
const PHOTO_PICK_REQ_PATH := "user://exports/.photo_pick_request"
const PHOTO_PICK_READY_PATH := "user://exports/.photo_pick_ready"
const PHOTO_BUILD_REQ_TMP := "user://exports/.photo_build_request.tmp"
const PHOTO_BUILD_REQ_PATH := "user://exports/.photo_build_request"
const PHOTO_BUILD_READY_PATH := "user://exports/.photo_build_ready"
const HAPTIC_REQ_TMP := "user://exports/.haptic_request.tmp"
const HAPTIC_REQ_PATH := "user://exports/.haptic_request"
const EDGE_DEFER_REQ_TMP := "user://exports/.edge_defer_request.tmp"
const EDGE_DEFER_REQ_PATH := "user://exports/.edge_defer_request"
const REVIEW_REQ_TMP := "user://exports/.review_request.tmp"
const REVIEW_REQ_PATH := "user://exports/.review_request"

var _plugin: Object = null
var _waiting_for_photo_pick: bool = false
var _waiting_for_photo_build: bool = false
var _exports_dir_ready: bool = false
var mock_photo_preview_path: String = ""


func _ready() -> void:
	if Engine.has_singleton("ChalkinIOS"):
		_plugin = Engine.get_singleton("ChalkinIOS")


func _process(_delta: float) -> void:
	if _waiting_for_photo_pick and FileAccess.file_exists(PHOTO_PICK_READY_PATH):
		var text: String = FileAccess.get_file_as_string(PHOTO_PICK_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_PICK_READY_PATH))
		_waiting_for_photo_pick = false
		var lines := text.split("\n")
		var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
		var payload := lines[1].strip_edges() if lines.size() > 1 else ""
		if code == "OK" and not payload.is_empty():
			photo_picked.emit("ok", payload)
		elif code == "CANCEL":
			photo_picked.emit("cancel", "")
		else:
			photo_picked.emit("error", payload if not payload.is_empty() else "Could not load photo.")

	if _waiting_for_photo_build and FileAccess.file_exists(PHOTO_BUILD_READY_PATH):
		var text: String = FileAccess.get_file_as_string(PHOTO_BUILD_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_BUILD_READY_PATH))
		_waiting_for_photo_build = false
		var lines := text.split("\n")
		var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
		var payload := lines[1].strip_edges() if lines.size() > 1 else ""
		if code == "OK" and not payload.is_empty():
			photo_built.emit("ok", payload)
		else:
			photo_built.emit("error", payload if not payload.is_empty() else "Could not create custom painting.")


func is_ios_plugin_available() -> bool:
	return _plugin != null


func _write_ipc_request(tmp_path: String, dst_path: String, payload: String) -> bool:
	if not _exports_dir_ready:
		var exports_dir := ProjectSettings.globalize_path("user://exports")
		DirAccess.make_dir_recursive_absolute(exports_dir)
		_exports_dir_ready = true
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	req.store_string(payload)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(dst_path)
	)
	return err == OK


func trigger_haptic(kind: String) -> void:
	if not GameState.haptics_enabled:
		return
	if _plugin != null and _plugin.has_method("triggerHaptic"):
		_plugin.call("triggerHaptic", kind)
		return
	if OS.get_name() != "iOS":
		return
	_write_ipc_request(HAPTIC_REQ_TMP, HAPTIC_REQ_PATH, kind)


func set_edge_defer(enabled: bool) -> void:
	if OS.get_name() != "iOS":
		return
	_write_ipc_request(EDGE_DEFER_REQ_TMP, EDGE_DEFER_REQ_PATH, "1" if enabled else "0")


func request_review() -> void:
	if OS.get_name() != "iOS":
		return
	_write_ipc_request(REVIEW_REQ_TMP, REVIEW_REQ_PATH, "1")


func is_pencil_active() -> bool:
	if _plugin != null and _plugin.has_method("isPencilActive"):
		return bool(_plugin.call("isPencilActive"))
	return false


func export_timelapse_mp4(frames_dir: String, out_path: String, fps: int = 30) -> bool:
	if _plugin != null and _plugin.has_method("exportTimelapseMP4"):
		return bool(_plugin.call("exportTimelapseMP4", frames_dir, out_path, fps))
	return false


func share_timelapse_video(frames_user_dir: String, out_mp4_user_path: String, fps: int = 12) -> bool:
	if frames_user_dir.is_empty() or out_mp4_user_path.is_empty():
		return false
	if OS.get_name() != "iOS":
		return true
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	var abs_frames := ProjectSettings.globalize_path(frames_user_dir)
	var abs_out := ProjectSettings.globalize_path(out_mp4_user_path)
	var tmp_path := "user://exports/.video_request.tmp"
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	req.store_string("%s\n%s\n%d\n" % [abs_frames, abs_out, clampi(fps, 6, 30)])
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path("user://exports/.video_request")
	)
	return err == OK


func share_image(user_path: String) -> bool:
	if user_path.is_empty() or not FileAccess.file_exists(user_path):
		return false
	if OS.get_name() != "iOS":
		return true
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	var abs_path := ProjectSettings.globalize_path(user_path)
	var tmp_path := "user://exports/.share_request.tmp"
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	req.store_string(abs_path)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path("user://exports/.share_request")
	)
	return err == OK


func request_photo_pick(source: String) -> bool:
	var mode := "camera" if source == "camera" else "library"
	if OS.get_name() != "iOS":
		if not mock_photo_preview_path.is_empty():
			call_deferred("emit_signal", "photo_picked", "ok", mock_photo_preview_path)
			return true
		call_deferred("emit_signal", "photo_picked", "error", "Photo import is only available on iPad/iOS.")
		return false

	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	if FileAccess.file_exists(PHOTO_PICK_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_PICK_READY_PATH))
	_waiting_for_photo_pick = true
	var req := FileAccess.open(PHOTO_PICK_REQ_TMP, FileAccess.WRITE)
	if req == null:
		_waiting_for_photo_pick = false
		call_deferred("emit_signal", "photo_picked", "error", "Failed to write photo request.")
		return false
	req.store_string(mode)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(PHOTO_PICK_REQ_TMP),
		ProjectSettings.globalize_path(PHOTO_PICK_REQ_PATH)
	)
	if err != OK:
		_waiting_for_photo_pick = false
		call_deferred("emit_signal", "photo_picked", "error", "Failed to dispatch photo request.")
		return false
	return true


func request_photo_build(params: Dictionary) -> bool:
	if OS.get_name() != "iOS":
		if DisplayServer.get_name() == "headless":
			call_deferred("emit_signal", "photo_built", "ok", str(params.get("out_dir", "")))
		else:
			call_deferred("emit_signal", "photo_built", "error", "Custom photo segmentation is only available on iPad/iOS.")
		return true

	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	if FileAccess.file_exists(PHOTO_BUILD_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_BUILD_READY_PATH))
	_waiting_for_photo_build = true
	var req := FileAccess.open(PHOTO_BUILD_REQ_TMP, FileAccess.WRITE)
	if req == null:
		_waiting_for_photo_build = false
		call_deferred("emit_signal", "photo_built", "error", "Failed to write photo build request.")
		return false
	req.store_string(JSON.stringify(params))
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(PHOTO_BUILD_REQ_TMP),
		ProjectSettings.globalize_path(PHOTO_BUILD_REQ_PATH)
	)
	if err != OK:
		_waiting_for_photo_build = false
		call_deferred("emit_signal", "photo_built", "error", "Failed to dispatch photo build request.")
		return false
	return true
