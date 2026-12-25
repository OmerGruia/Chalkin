extends Node
## Quiet reminders about an unfinished painting (plans/08-reminders.md): at most three after
## the player stops coming, at 19:30, without a sound or a badge. They are local
## notifications, planned each time the app goes to the background and replaced the next time.

## The switch or the permission changed.
signal changed
## iOS will not show its question again; only its Settings app can turn reminders on.
signal blocked
signal painting_tapped(canvas_dir: String)

const DAYS_AWAY := [2, 7, 21]
const HOUR := 19
const MINUTE := 30
const REQ_TMP := "user://exports/.notify_request.tmp"
const REQ_PATH := "user://exports/.notify_request"
const STATUS_PATH := "user://exports/.notify_status"
const TAP_PATH := "user://exports/.notify_tap"
const POLL_SEC := 0.4

## Tests set these; -1 = real.
var available_override: int = -1
var sent: Array[Dictionary] = []

## Id of the painting the player has just left, until Home has looked at it.
var just_left: String = ""
## A reminder tapped before Home was ready.
var pending_tap: String = ""

var _poll_in: float = 0.0
var _last_plan: String = ""
var _asked_from_settings := false
var _was_on := false
var _went_to_ios_settings := false


func _ready() -> void:
	_was_on = GameState.reminders_enabled
	GameState.settings_changed.connect(_follow_switch)


func is_available() -> bool:
	return available_override == 1 if available_override >= 0 else OS.get_name() == "iOS"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		plan()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _went_to_ios_settings:
		_went_to_ios_settings = false
		_asked_from_settings = false
		_send({"ask": true})


func _process(delta: float) -> void:
	_poll_in -= delta
	if _poll_in > 0.0 or not is_available():
		return
	_poll_in = POLL_SEC
	var status := _take(STATUS_PATH)
	if not status.is_empty():
		apply_status(status)
	var tapped := _take(TAP_PATH)
	if not tapped.is_empty():
		var scene := get_tree().current_scene
		# Already painting: stay there. Otherwise Home opens it, now or once it is ready.
		if scene == null or not scene.scene_file_path.ends_with("canvas_view.tscn"):
			pending_tap = tapped
			painting_tapped.emit(tapped)


func _take(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var text := FileAccess.get_file_as_string(path).strip_edges()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return text


func _send(request: Dictionary) -> void:
	if available_override >= 0:
		sent.append(request)
		return
	IOSBridge._write_ipc_request(REQ_TMP, REQ_PATH, JSON.stringify(request))


# ---------------------------------------------------------------- permission

## Turns reminders on. iOS asks the player the first time.
func turn_on(from_settings: bool = false) -> void:
	_asked_from_settings = from_settings
	_send({"ask": true})


func turn_off() -> void:
	GameState.reminders_enabled = false
	GameState.save_settings()
	_follow_switch()
	changed.emit()


func apply_status(status: String) -> void:
	var on := status == "granted"
	if GameState.reminders_enabled != on:
		GameState.reminders_enabled = on
		GameState.save_settings()
	if on:
		GameState.reminders_asked = true
		GameState.save_settings()
		_was_on = true
	elif status == "denied" and _asked_from_settings:
		blocked.emit()
	_asked_from_settings = false
	changed.emit()


func open_ios_settings() -> void:
	_went_to_ios_settings = true
	OS.shell_open("app-settings:")


## Chalkin asks once, after the player leaves a painting unfinished and already knows how
## finishing one feels. iOS asks only after a yes here.
func should_offer() -> bool:
	if not is_available() or GameState.reminders_enabled or GameState.reminders_asked or just_left.is_empty():
		return false
	var progress := GameState.get_canvas_completion(just_left)
	return progress > 0.005 and progress < 0.999 and GameState._count_completed_canvases() >= 1


# ---------------------------------------------------------------- planning

## The painting opened last if it is unfinished, otherwise the newest unfinished one.
## {"item", "progress"} or {}.
func find_unfinished() -> Dictionary:
	var candidates: Array[Dictionary] = []
	candidates.append_array(AssetCache.list_all_library_canvases())
	candidates.append_array(AssetCache.list_custom_canvases())
	var best_item: Dictionary = {}
	var best_progress := 0.0
	var best_mtime := -1
	var last_dir := GameState.last_canvas_dir
	for item in candidates:
		var cid := str(item.get("id", ""))
		if cid.is_empty():
			continue
		var prog := GameState.get_canvas_completion(cid)
		if prog <= 0.005 or prog >= 0.999:
			continue
		if not last_dir.is_empty() and str(item.get("dir", "")) == last_dir:
			return {"item": item, "progress": prog}
		var mtime := 0
		for save_mode in ["paint_by_number", "free_expression"]:
			var save_path := GameState.get_save_path(cid, save_mode)
			if FileAccess.file_exists(save_path):
				mtime = maxi(mtime, int(FileAccess.get_modified_time(save_path)))
		if best_item.is_empty() or mtime > best_mtime or (mtime == best_mtime and prog > best_progress):
			best_item = item
			best_progress = prog
			best_mtime = mtime
	if best_item.is_empty():
		return {}
	return {"item": best_item, "progress": best_progress}


## The reminders for a player who puts the app away on `today` (a unix day in local time).
func make_items(today: int) -> Array:
	var found := find_unfinished()
	if found.is_empty():
		return []
	var item: Dictionary = found["item"]
	var dir := str(item.get("dir", ""))
	# A lock screen is not private: a painting made from the player's own photo stays unnamed.
	var own_photo := dir.begins_with(AssetCache.CUSTOM_CANVASES_DIR)
	var title := "Your painting" if own_photo else str(item.get("title", "Your painting"))
	var image := "user://thumbs/%s.png" % str(item.get("id", "")).validate_filename()
	var out := []
	for days in DAYS_AWAY:
		out.append({
			"id": str(days),
			"title": "%s is %d%% painted" % [title, clampi(int(float(found["progress"]) * 100.0), 1, 99)],
			"body": "Pick up where you left off.",
			"date": Time.get_date_string_from_unix_time(today + int(days) * 86400),
			"hour": HOUR,
			"minute": MINUTE,
			"image": "" if own_photo or not FileAccess.file_exists(image) else ProjectSettings.globalize_path(image),
			"open": dir,
		})
	return out


## Installed by Xcode's Run, never from the App Store or TestFlight: the first reminder comes
## within two minutes, so it can be tried without waiting for days.
static func make_first_soon(items: Array, now: Dictionary) -> void:
	if items.is_empty():
		return
	var soon := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_dict(now)) + 120)
	items[0]["date"] = "%04d-%02d-%02d" % [soon["year"], soon["month"], soon["day"]]
	items[0]["hour"] = soon["hour"]
	items[0]["minute"] = soon["minute"]


func plan() -> void:
	if not is_available() or not GameState.reminders_enabled:
		return
	var items := make_items(int(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())))
	if OS.get_name() == "iOS" and AlbumCatalog.is_preview_install():
		make_first_soon(items, Time.get_datetime_dict_from_system())
	var text := JSON.stringify(items)
	if not items.is_empty() and not str(items[0]["image"]).is_empty():
		text += str(FileAccess.get_modified_time(items[0]["image"]))
	if text == _last_plan:
		return
	_last_plan = text
	_send({"items": items})


## Switched off (also by Reset Progress): nothing planned, even days ago, may be left behind.
func _follow_switch() -> void:
	if _was_on and not GameState.reminders_enabled and is_available():
		_last_plan = ""
		_send({"items": []})
	_was_on = GameState.reminders_enabled
