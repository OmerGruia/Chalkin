extends Node
## Gets paid paintings from the web, one file each (made by scripts/build_downloads.py), and
## puts them in user://packs. Which painting to get and when is up to PackDownloads.

## fraction is 0 to 1.
signal progress(pack_id: String, canvas_id: String, fraction: float)
## error is "" when the painting is on the device.
signal finished(pack_id: String, canvas_id: String, error: String)

const BASE_URL := "https://chalkin-packs.downloads-host.workers.dev"
const STALL_SEC := 25.0
const TRIES := 2
const FILES: Array[String] = ["lineart.webp", "id_map.webp", "art_color.webp", "meta.json"]

## Tests point this at a small local server.
var base_url: String = BASE_URL

var _lists: Dictionary = {}
## "pack/painting" -> {http, pack, canvas, sha, bytes, got, quiet, tries}
var _running: Dictionary = {}


## painting id -> [sha256, bytes], in the order of the file.
func list_of(pack_id: String) -> Dictionary:
	if not _lists.has(pack_id):
		var path := "%s%s/downloads.json" % [AssetCache.RES_PACKS_DIR, pack_id]
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_lists[pack_id] = parsed if parsed is Dictionary else {}
	return _lists[pack_id]


func size_of(pack_id: String, canvas_id: String) -> float:
	var entry: Variant = list_of(pack_id).get(canvas_id)
	return float(entry[1]) if entry is Array else 0.0


func is_running(pack_id: String, canvas_id: String) -> bool:
	return _running.has(pack_id + "/" + canvas_id)


## 0 to 1.
func progress_of(pack_id: String, canvas_id: String) -> float:
	var job: Dictionary = _running.get(pack_id + "/" + canvas_id, {})
	return clampf(float(job["got"]) / maxf(1.0, float(job["bytes"])), 0.0, 1.0) if not job.is_empty() else 0.0


## Asking twice for one painting just keeps waiting. `finished` always follows.
func fetch(pack_id: String, canvas_id: String) -> void:
	if is_running(pack_id, canvas_id):
		return
	var entry: Variant = list_of(pack_id).get(canvas_id)
	if not entry is Array:
		finished.emit.call_deferred(pack_id, canvas_id, "This painting is not in the download list.")
		return
	var http := HTTPRequest.new()
	# Not in a thread: there Godot waits for data, and cancelling a silent download freezes the game.
	http.download_chunk_size = 262144 # read at most once a frame
	http.accept_gzip = false
	http.body_size_limit = int(entry[1])
	add_child(http)
	var key := pack_id + "/" + canvas_id
	_running[key] = {"http": http, "pack": pack_id, "canvas": canvas_id, "sha": str(entry[0]), "bytes": int(entry[1]), "got": 0, "quiet": 0.0, "tries": 0}
	http.request_completed.connect(_on_completed.bind(key))
	_send(key)


func _send(key: String) -> void:
	var job: Dictionary = _running[key]
	job["tries"] += 1
	job["got"] = 0
	job["quiet"] = 0.0
	var err := (job["http"] as HTTPRequest).request("%s/%s.bin" % [base_url, str(job["sha"]).left(32)])
	if err != OK:
		_finish.call_deferred(key, "No internet connection (%d)." % err)


func _process(delta: float) -> void:
	for key: String in _running.keys():
		if not _running.has(key):
			continue
		var job: Dictionary = _running[key]
		var got := (job["http"] as HTTPRequest).get_downloaded_bytes()
		if got > int(job["got"]):
			job["got"] = got
			job["quiet"] = 0.0
			progress.emit(job["pack"], job["canvas"], progress_of(job["pack"], job["canvas"]))
			continue
		# Not a limit on the whole download: a slow one that keeps moving is fine. A long frame
		# (the app was in the background) counts as one second.
		job["quiet"] += minf(delta, 1.0)
		if job["quiet"] > STALL_SEC:
			(job["http"] as HTTPRequest).cancel_request()
			_failed(key, "The connection timed out.")


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, key: String) -> void:
	if not _running.has(key):
		return
	var job: Dictionary = _running[key]
	if result != HTTPRequest.RESULT_SUCCESS:
		_failed(key, "No internet connection (%d)." % result)
	elif code != 200:
		_failed(key, "The server answered %d." % code)
	elif _sha256(body) != job["sha"]:
		_failed(key, "The download was damaged.")
	else:
		_finish(key, install(job["pack"], job["canvas"], body))


## Once more by itself: coming back to the app or changing networks cuts a download off.
func _failed(key: String, error: String) -> void:
	_running[key]["quiet"] = 0.0
	if int(_running[key]["tries"]) < TRIES:
		_send.call_deferred(key)
	else:
		_finish(key, error)


func _finish(key: String, error: String) -> void:
	if not _running.has(key):
		return
	var job: Dictionary = _running[key]
	_running.erase(key)
	(job["http"] as HTTPRequest).queue_free()
	if error.is_empty():
		AssetCache.invalidate_pack_cache(job["pack"])
	finished.emit(job["pack"], job["canvas"], error)


static func _sha256(data: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()


## Unpacks into a folder next to the real one and renames it at the end, so a painting is
## either completely there or not at all. Returns what went wrong, or "".
static func install(pack_id: String, canvas_id: String, data: PackedByteArray) -> String:
	var pack_dir := ProjectSettings.globalize_path("%s%s/canvases" % [AssetCache.USER_PACKS_DIR, pack_id])
	var part := "%s/.%s.part" % [pack_dir, canvas_id]
	var full := "Could not be saved: not enough storage space."
	if data.size() < 4:
		return "The download was damaged."
	var at := 4 + data.decode_u32(0)
	var header: Variant = JSON.parse_string(data.slice(4, at).get_string_from_utf8())
	if not header is Array or DirAccess.make_dir_recursive_absolute(part) != OK:
		return full if header is Array else "The download was damaged."
	for entry: Array in header:
		var fname := str(entry[0])
		if at + int(entry[1]) > data.size():
			_remove(part)
			return "The download was damaged."
		var bytes := data.slice(at, at + int(entry[1]))
		at += int(entry[1])
		if int(entry[2]) > 0:
			bytes = bytes.decompress(int(entry[2]), FileAccess.COMPRESSION_DEFLATE)
		if not FILES.has(fname) or bytes.is_empty():
			_remove(part)
			return "The download was damaged."
		var f := FileAccess.open(part.path_join(fname), FileAccess.WRITE)
		var ok := f != null and f.store_buffer(bytes)
		if ok:
			f.flush()
			ok = f.get_error() == OK
		f = null
		if not ok:
			_remove(part)
			return full
	var dest := pack_dir.path_join(canvas_id)
	_remove(dest) # left half-finished by an older version of the app
	if DirAccess.rename_absolute(part, dest) != OK:
		_remove(part)
		return full
	return ""


static func _remove(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
