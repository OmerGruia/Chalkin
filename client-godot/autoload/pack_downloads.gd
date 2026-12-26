extends Node
## Keeps the player's packs on the device, so they can be painted without internet. A pack
## the player got on its own downloads by itself; with the Studio Pass (every pack) only
## after a yes. One at a time, quietly, and tried again later when it did not work.

## This pack started, moved on, finished or failed.
signal changed(pack_id: String)

const SIZES := "res://assets/pack_sizes.json"
const RETRY_SEC := 60.0
const START_SEC := 4.0 # after launch, so it never slows the first screen down
const SOON_SEC := 0.5

## Tests set this; -1 = real. With 1, `here` says which packs are on the device and
## `asked` lists the downloads that were started.
var available_override: int = -1
var here: Dictionary = {}
var asked: Array[String] = []

var _tapped: Array[String] = []
var _on_device: Dictionary = {}
var _progress: Dictionary = {}
var _failed: Dictionary = {}
var _current: String = ""
var _next_in: float = START_SEC
var _sizes: Dictionary = {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SIZES))
	if parsed is Dictionary:
		_sizes = parsed
	IOSBridge.odr_pack_progress.connect(_on_progress)
	IOSBridge.odr_pack_ready.connect(_on_answer)
	GameState.settings_changed.connect(_look_soon)
	GameState.grants_changed.connect(func(_owned: bool) -> void: _look_soon())


## Everywhere else the paintings are already in the app.
func is_available() -> bool:
	return available_override == 1 if available_override >= 0 else OS.get_name() == "iOS"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _next_in > SOON_SEC:
		_failed.clear()
		_next_in = SOON_SEC


func _process(delta: float) -> void:
	if _current.is_empty() and is_available():
		_next_in -= delta
		if _next_in <= 0.0:
			_start_next()


# ---------------------------------------------------------------- state

func is_ready(pack_id: String) -> bool:
	if available_override == 1:
		return here.has(pack_id)
	if _on_device.has(pack_id):
		return true
	var canvases: Variant = AssetCache.get_pack_manifest(pack_id).get("canvases")
	if not canvases is Array or (canvases as Array).is_empty():
		return false
	for c: Dictionary in canvases:
		if not AssetCache.is_canvas_available(pack_id, str(c.get("canvas_id", ""))):
			return false
	_on_device[pack_id] = true
	return true


## Coming down now, or waiting for its turn.
func is_loading(pack_id: String) -> bool:
	return _current == pack_id or _progress.has(pack_id) or (not _failed.has(pack_id) and _wanted().has(pack_id))


## 0 to 1.
func progress(pack_id: String) -> float:
	return float(_progress.get(pack_id, 0.0))


## Why the last try did not work, or "".
func problem(pack_id: String) -> String:
	return str(_failed.get(pack_id, ""))


func missing() -> Array[String]:
	var out: Array[String] = []
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack["id"])
		if GameState.has_store_pack(pid) and not is_ready(pid):
			out.append(pid)
	return out


## Every pack in `left` is on its way, without the player doing anything more.
func is_loading_all(left: Array[String]) -> bool:
	if left.is_empty() or (_current.is_empty() and not problem_with(left).is_empty()):
		return false
	var wanted := _wanted()
	return left.all(func(pid: String) -> bool: return wanted.has(pid))


func problem_with(packs: Array[String]) -> String:
	for pid in packs:
		if _failed.has(pid):
			return str(_failed[pid])
	return ""


## How far the pack coming down now is, 0 to 1.
func current_progress() -> float:
	return progress(_current)


## "12 MB", or "" when it is not known.
func size_text(packs: Array[String]) -> String:
	var bytes := 0.0
	for pid in packs:
		bytes += float(_sizes.get(pid, 0.0))
	return "%d MB" % maxi(1, roundi(bytes / 1000000.0)) if bytes > 0.0 else ""


# ---------------------------------------------------------------- downloading

## The player asked for this pack: it goes first.
func start(pack_id: String) -> void:
	_tapped.erase(pack_id)
	_tapped.push_front(pack_id)
	_failed.erase(pack_id)
	if _current.is_empty():
		_start_next()
	changed.emit(pack_id)


func should_offer_all() -> bool:
	return is_available() and GameState.has_studio_pass() and not GameState.offline_all_asked \
		and not GameState.offline_all and not missing().is_empty()


## Every pack the player has. Without the Studio Pass those come by themselves, so this
## only tries again now.
func start_all() -> void:
	if GameState.has_studio_pass():
		GameState.offline_all = true
		GameState.offline_all_asked = true
		GameState.save_settings()
	_failed.clear()
	if _current.is_empty():
		_start_next()
	changed.emit(_current)


func _wanted() -> Array[String]:
	var out: Array[String] = _tapped.duplicate()
	for pid in missing():
		if not out.has(pid) and (GameState.offline_all or GameState.has_pack(pid)):
			out.append(pid)
	return out.filter(func(pid: String) -> bool: return not is_ready(pid))


func _look_soon() -> void:
	if _current.is_empty() and _next_in > SOON_SEC and is_available():
		if _wanted().any(func(pid: String) -> bool: return not _failed.has(pid)):
			_next_in = SOON_SEC


func _start_next() -> void:
	_next_in = RETRY_SEC
	if not is_available():
		return
	var list := _wanted()
	if list.is_empty():
		return
	var fresh := list.filter(func(pid: String) -> bool: return not _failed.has(pid))
	if fresh.is_empty():
		_failed.clear()
		fresh = list
	_current = fresh[0]
	_request(_current)
	changed.emit(_current)


func _request(pack_id: String) -> void:
	if available_override == 1:
		asked.append(pack_id)
	else:
		IOSBridge.request_odr_pack(pack_id)


func _on_progress(pack_id: String, fraction: float) -> void:
	_progress[pack_id] = fraction
	changed.emit(pack_id)


## Also hears about a pack the player opened a painting of.
func _on_answer(pack_id: String, status: String, error: String) -> void:
	_progress.erase(pack_id)
	_failed.erase(pack_id)
	if status == "ok":
		AssetCache.invalidate_pack_cache(pack_id)
		_tapped.erase(pack_id)
	else:
		_failed[pack_id] = friendly_error(error)
	if pack_id == _current:
		_current = ""
		# After a failure the next try waits: usually there is no internet at all.
		_next_in = SOON_SEC if status == "ok" else RETRY_SEC
	changed.emit(pack_id)


## What went wrong, in words a player can act on.
static func friendly_error(err: String) -> String:
	var e := err.to_lower()
	if e.contains("space") or e.contains("storage"):
		return "There isn't enough free space on this device for these paintings."
	for hint in ["internet", "offline", "network", "connection", "timed out", "nsurlerrordomain"]:
		if e.contains(hint):
			return "You seem to be offline. A pack needs one download, then it works anywhere."
	return "The paintings couldn't be downloaded this time."
