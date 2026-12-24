extends Node
## Saves battery and heat. Untouched for a few seconds, the app draws 30 frames a second;
## any touch brings back the full rate at once. After a few minutes the phone may sleep.

const SLOW_AFTER := 5.0
const SLEEP_AFTER := 180.0
const SLOW_FPS := 30

var _idle := 0.0
var _hold := 0.0
var _slow := false
var _awake := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(_event: InputEvent) -> void:
	wake()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		wake()


## Full speed from now on.
func wake() -> void:
	_idle = 0.0
	_apply()


## Something is moving, or working, with no finger on the screen (a replay, a download):
## full speed and no sleep for this long.
func hold(sec: float) -> void:
	_hold = maxf(_hold, sec)
	_apply()


func is_slow() -> bool:
	return _slow


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		_idle = 0.0
	elif not TapGuard.is_down():
		_idle += delta
	_apply()


func _apply() -> void:
	var slow := _idle >= SLOW_AFTER and _hold <= 0.0
	if slow != _slow:
		_slow = slow
		Engine.max_fps = SLOW_FPS if slow else 0
		var bridge := get_node_or_null("/root/IOSBridge")
		if bridge != null and bridge.has_method("set_fast_display"):
			bridge.call("set_fast_display", not slow)
	var awake := _idle < SLEEP_AFTER
	if awake != _awake:
		_awake = awake
		if DisplayServer.get_name() != "headless":
			DisplayServer.screen_set_keep_on(awake)
