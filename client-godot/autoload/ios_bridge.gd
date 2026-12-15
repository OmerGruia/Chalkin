extends Node

var _plugin: Object = null


func _ready() -> void:
	if Engine.has_singleton("ChalkinIOS"):
		_plugin = Engine.get_singleton("ChalkinIOS")


func is_ios_plugin_available() -> bool:
	return _plugin != null


func trigger_haptic(kind: String) -> void:
	if not GameState.haptics_enabled:
		return
	if _plugin != null and _plugin.has_method("triggerHaptic"):
		_plugin.call("triggerHaptic", kind)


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
