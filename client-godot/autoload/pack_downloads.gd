extends Node
## Keeps the player's packs on the device, so they can be painted without internet. A pack
## the player got on its own downloads by itself; with the Studio Pass (every pack) only
## after a yes. One pack at a time, quietly, and tried again later when it did not work.
## On mobile data only a pack the player tapped comes down; the others wait for Wi-Fi.

## This pack started, moved on, finished or failed.
signal changed(pack_id: String)

const RETRY_SEC := 60.0
const START_SEC := 4.0 # after launch, so it never slows the first screen down
const SOON_SEC := 0.5
## Most of the time for a painting goes into connecting, so a few come side by side.
const SIDE_BY_SIDE := 4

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
## The player said yes to mobile data for everything; forgotten once there is Wi-Fi again.
var _mobile_ok: bool = false
## The painting the player is waiting for, as [pack, painting]. Others start after it.
var _opening: Array[String] = []


func _ready() -> void:
	PaintingFetch.progress.connect(_on_painting_progress)
	PaintingFetch.finished.connect(_on_painting_finished)
	IOSBridge.mobile_data_changed.connect(_on_network)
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
	return _current == pack_id or _progress.has(pack_id) or (not _failed.has(pack_id) and _may_use_network(pack_id) and _wanted().has(pack_id))


## It would download by itself, but only on Wi-Fi.
func is_waiting_for_wifi(pack_id: String) -> bool:
	return _current != pack_id and not _may_use_network(pack_id) and _wanted().has(pack_id)


func _may_use_network(pack_id: String) -> bool:
	return not IOSBridge.on_mobile_data or _mobile_ok or _tapped.has(pack_id)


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
	return left.all(func(pid: String) -> bool: return wanted.has(pid)) \
		and left.any(func(pid: String) -> bool: return pid == _current or _may_use_network(pid))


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
		for cid: String in PaintingFetch.list_of(pid):
			if not AssetCache.is_canvas_available(pid, cid) or available_override == 1:
				bytes += PaintingFetch.size_of(pid, cid)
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


## The painting the player tapped comes first, on any network; then the rest of its pack.
## PaintingFetch.finished says when it is there.
func open_painting(pack_id: String, canvas_id: String) -> void:
	_opening = [pack_id, canvas_id]
	PaintingFetch.fetch(pack_id, canvas_id)
	start(pack_id)
	if _current != pack_id:
		_progress.erase(_current)
		_current = pack_id


## Every pack the player has. Without the Studio Pass those come by themselves, so this
## only tries again now. Asked again while waiting for Wi-Fi, it uses mobile data.
func start_all() -> void:
	if missing().any(is_waiting_for_wifi):
		_mobile_ok = true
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
	fresh = fresh.filter(_may_use_network)
	if fresh.is_empty():
		return # _on_network looks again
	_current = fresh[0]
	_request(_current)
	changed.emit(_current)


func _request(pack_id: String) -> void:
	if available_override == 1:
		asked.append(pack_id)
	else:
		_next_paintings()


## The current pack's next missing paintings; the pack is done when there are none.
func _next_paintings() -> void:
	if _current.is_empty() or not _opening.is_empty():
		return
	if not _may_use_network(_current):
		var waiting := _current
		_current = ""
		_progress.erase(waiting)
		_next_in = SOON_SEC
		changed.emit(waiting)
		return
	var coming := 0
	for c: Dictionary in AssetCache.get_pack_manifest(_current).get("canvases", []):
		var cid := str(c.get("canvas_id", ""))
		if not AssetCache.is_canvas_available(_current, cid):
			PaintingFetch.fetch(_current, cid)
			coming += 1
			if coming == SIDE_BY_SIDE:
				return
	if coming == 0:
		_on_answer(_current, "ok", "")


func _on_painting_progress(pack_id: String, _canvas_id: String, _fraction: float) -> void:
	var total := 0.0
	var got := 0.0
	for cid: String in PaintingFetch.list_of(pack_id):
		var size := PaintingFetch.size_of(pack_id, cid)
		total += size
		got += size * (1.0 if AssetCache.is_canvas_available(pack_id, cid) else PaintingFetch.progress_of(pack_id, cid))
	_on_progress(pack_id, got / maxf(1.0, total))


func _on_painting_finished(pack_id: String, canvas_id: String, error: String) -> void:
	if _opening == [pack_id, canvas_id]:
		_opening = []
	if not error.is_empty():
		_on_answer(pack_id, "error", error)
	elif pack_id != _current:
		_progress.erase(pack_id)
		changed.emit(pack_id)
	_next_paintings()


func _on_network() -> void:
	if not IOSBridge.on_mobile_data:
		_mobile_ok = false
	_look_soon()
	changed.emit("")


func _on_progress(pack_id: String, fraction: float) -> void:
	_progress[pack_id] = fraction
	changed.emit(pack_id)


## The pack is complete, or it stopped with an error.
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
		_next_in = 0.0 if status == "ok" else RETRY_SEC
	changed.emit(pack_id)


## What went wrong, in words a player can act on.
static func friendly_error(err: String) -> String:
	var e := err.to_lower()
	if e.contains("space") or e.contains("storage"):
		return "There isn't enough free space on this device for these paintings."
	for hint in ["internet", "offline", "network", "connection", "timed out"]:
		if e.contains(hint):
			return "You seem to be offline. A pack needs one download, then it works anywhere."
	return "The paintings couldn't be downloaded this time."
