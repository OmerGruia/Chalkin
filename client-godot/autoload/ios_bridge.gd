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
