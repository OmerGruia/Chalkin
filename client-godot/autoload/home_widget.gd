extends Node
## Home Screen widget bridge (plans/10-feel-and-comfort.md section 12).
## Sends one small snapshot to the native plugin via user://exports/.widget_request
## and owns the single pending `.widget_tap` state machine.

const REQ_TMP := "user://exports/.widget_request.tmp"
const REQ_PATH := "user://exports/.widget_request"
const TAP_PATH := "user://exports/.widget_tap"
const WIDGET_IMG_PREFIX := "widget_img_"
const LEGACY_IMG_FILES := ["widget_thumb.png", "widget_fallback.png", "widget_fallback.webp"]
const KEEP_IMAGE_COUNT := 2
const IMAGE_WIDTH := 400
const POLL_SEC := 0.4
const TAP_EXPIRE_MS := 15000

## Tests set these; -1 = real.
var available_override: int = -1
var sent: Array[Dictionary] = []

## Single pending widget tap (latest wins). Survives scene changes while WAITing.
var pending_tap: String = ""
var pending_tap_id: String = ""
var pending_tap_title: String = ""

var _pending_tap_at_ms: int = 0
var _pending_tap_has_ts: bool = false
var _poll_in: float = 0.0
var _last_key: String = ""
var _last_written_sig: String = ""
var _last_written_path: String = ""
var _last_fallback_src: String = ""
var _last_fallback_path: String = ""
var _img_seq: int = 0
var _update_queued: bool = false
var _queued_update_waiting: bool = false


func _ready() -> void:
	# Clean leftovers from earlier runs (keep newest two in case native is still reading).
	if is_available():
		_cleanup_old_widget_images(KEEP_IMAGE_COUNT)
	GameState.grants_changed.connect(func(_ownership_changed: bool) -> void: queue_update())
	GameState.store_unlocked_late.connect(func(_skus: Array) -> void: queue_update())
	IOSBridge.iap_entitlements_updated.connect(func(_owned: Array, _revoked: Array) -> void: queue_update())
	IOSBridge.iap_restore_result.connect(func(_status: String, _owned: Array) -> void: queue_update())
	IOSBridge.iap_purchase_result.connect(func(status: String, _sku: String) -> void:
		if status == "ok":
			queue_update()
	)


func is_available() -> bool:
	return available_override == 1 if available_override >= 0 else OS.get_name() == "iOS"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		clear_pending_tap() # a tap must not open a painting after the phone was locked
		var scene := get_tree().current_scene
		# On canvas_view.tscn, the canvas saves and renders the widget picture
		# in its own _notification (which runs after autoloads), then calls update().
		# On party_view.tscn, canvas_controller skips updating so this runs once.
		if scene != null and scene.scene_file_path.ends_with("canvas_view.tscn"):
			return
		update()


func _process(delta: float) -> void:
	if not is_available():
		return
	if _queued_update_waiting and not TransitionManager.is_busy():
		_queued_update_waiting = false
		update()
	_poll_in -= delta
	if _poll_in <= 0.0:
		_poll_in = POLL_SEC
		var raw := _take(TAP_PATH)
		if not raw.is_empty():
			handle_tap_json(raw)
	if not pending_tap.is_empty():
		_try_pending_tap()


func _take(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var claimed := path + ".claimed"
	var src_abs := ProjectSettings.globalize_path(path)
	var claimed_abs := ProjectSettings.globalize_path(claimed)
	if DirAccess.rename_absolute(src_abs, claimed_abs) != OK:
		return ""
	var text := FileAccess.get_file_as_string(claimed).strip_edges()
	DirAccess.remove_absolute(claimed_abs)
	return text


func _send(request: Dictionary) -> void:
	if available_override >= 0:
		sent.append(request)
		return
	IOSBridge._write_ipc_request(REQ_TMP, REQ_PATH, JSON.stringify(request))


func _ensure_exports_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports"))


func _write_bytes_atomic(bytes: PackedByteArray, tmp_path: String, dst_path: String) -> bool:
	if bytes.is_empty():
		return false
	_ensure_exports_dir()
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(dst_path)
	)
	return err == OK


func _next_unique_image_path(ext: String) -> String:
	_img_seq += 1
	var ms := int(Time.get_unix_time_from_system() * 1000.0)
	return "user://exports/%s%013d_%04d.%s" % [WIDGET_IMG_PREFIX, ms, _img_seq, ext]


func _bytes_sha256(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func _cleanup_old_widget_images(keep_count: int = KEEP_IMAGE_COUNT, protected_name: String = "") -> void:
	var exports_abs := ProjectSettings.globalize_path("user://exports")
	var dir := DirAccess.open(exports_abs)
	if dir == null:
		return
	var current_imgs: Array[String] = []
	for fname in dir.get_files():
		if LEGACY_IMG_FILES.has(fname):
			DirAccess.remove_absolute(exports_abs.path_join(fname))
		elif fname.begins_with(WIDGET_IMG_PREFIX):
			if fname.ends_with(".tmp"):
				DirAccess.remove_absolute(exports_abs.path_join(fname))
			else:
				current_imgs.append(fname)
	current_imgs.sort()
	var remove_count := current_imgs.size() - maxi(0, keep_count)
	var removed := 0
	for fname in current_imgs:
		if removed >= remove_count:
			break
		if not protected_name.is_empty() and fname == protected_name:
			continue
		var old_abs := exports_abs.path_join(fname)
		DirAccess.remove_absolute(old_abs)
		removed += 1
		if old_abs == _last_written_path:
			_last_written_path = ""
			_last_written_sig = ""
		if old_abs == _last_fallback_path:
			_last_fallback_path = ""
			_last_fallback_src = ""


## Atomically writes a rendered widget thumbnail PNG under a unique filename in
## user://exports/ so native never pairs one request's title with another painting's
## image. Reuses the previous unique file if bytes are identical. Keeps newest two
## and never deletes the file just written even if the clock moves backward.
func write_widget_image(img: Image) -> String:
	if img == null or img.is_empty():
		return ""
	var bytes := img.save_png_to_buffer()
	if bytes.is_empty():
		return ""
	var sig := _bytes_sha256(bytes)
	if sig == _last_written_sig and not _last_written_path.is_empty() and FileAccess.file_exists(_last_written_path):
		return _last_written_path
	var dst := _next_unique_image_path("png")
	var tmp := dst + ".tmp"
	if not _write_bytes_atomic(bytes, tmp, dst):
		return ""
	var abs_dst := ProjectSettings.globalize_path(dst)
	_last_written_sig = sig
	_last_written_path = abs_dst
	_cleanup_old_widget_images(KEEP_IMAGE_COUNT, dst.get_file())
	return abs_dst


func get_last_written_image_path() -> String:
	if not _last_written_path.is_empty() and FileAccess.file_exists(_last_written_path):
		return _last_written_path
	return ""


func reset_cache() -> void:
	_last_key = ""
	_last_written_sig = ""
	_last_written_path = ""
	_last_fallback_src = ""
	_last_fallback_path = ""
	_update_queued = false
	_queued_update_waiting = false
	clear_pending_tap()
	sent.clear()


func clear_pending_tap() -> void:
	pending_tap = ""
	pending_tap_id = ""
	pending_tap_title = ""
	_pending_tap_at_ms = 0
	_pending_tap_has_ts = false


## Coalesces multiple rapid triggers (ownership/grant changes, Back/Next, Reset)
## into a single deferred update, held until any transition finishes.
## A pause still calls update() directly and sends at once.
func queue_update() -> void:
	if not is_available():
		return
	if TransitionManager.is_busy():
		_queued_update_waiting = true
		return
	if _update_queued:
		return
	_update_queued = true
	call_deferred("_flush_queued_update")


func _flush_queued_update() -> void:
	_update_queued = false
	if TransitionManager.is_busy():
		_queued_update_waiting = true
		return
	update()


# ---------------------------------------------------------------- selection

## Returns true if a painting may be shown in or opened from the widget.
## Photo paintings and unowned/locked paintings are never allowed.
func is_allowed_item(item: Dictionary) -> bool:
	var cid := str(item.get("id", ""))
	var pack_id := str(item.get("pack_id", ""))
	var dir := str(item.get("dir", ""))
	if cid.is_empty() or pack_id.is_empty() or dir.is_empty():
		return false
	if bool(item.get("is_custom_photo", false)) or pack_id == "custom_photos" or dir.begins_with(AssetCache.CUSTOM_CANVASES_DIR):
		return false
	if pack_id != "hero_studio" and not GameState.has_store_pack(pack_id):
		return false
	return true


func _save_mtime(cid: String) -> int:
	var mtime := 0
	for save_mode in ["paint_by_number", "free_expression"]:
		var save_path := GameState.get_save_path(cid, save_mode)
		if FileAccess.file_exists(save_path):
			mtime = maxi(mtime, int(FileAccess.get_modified_time(save_path)))
	if mtime == 0:
		var thumb := "user://thumbs/%s.png" % cid.validate_filename()
		if FileAccess.file_exists(thumb):
			mtime = int(FileAccess.get_modified_time(thumb))
	return mtime


func _find_finished() -> Dictionary:
	var best_item: Dictionary = {}
	var best_mtime := -1
	var best_is_last := false
	var last_dir := GameState.last_canvas_dir
	for item in AssetCache.list_all_library_canvases():
		if not is_allowed_item(item):
			continue
		var cid := str(item.get("id", ""))
		if GameState.get_canvas_completion(cid) < 0.999:
			continue
		var mtime := _save_mtime(cid)
		var is_last := not last_dir.is_empty() and str(item.get("dir", "")) == last_dir
		if best_item.is_empty() or mtime > best_mtime or (mtime == best_mtime and is_last and not best_is_last):
			best_item = item
			best_mtime = mtime
			best_is_last = is_last
	return best_item


## Picks what the widget should display right now.
## Returns {"kind": "progress"|"finished"|"empty", "item": Dictionary, "percent": int}.
func choose_request_item() -> Dictionary:
	var found := Reminders.find_unfinished(false)
	if not found.is_empty():
		var item: Dictionary = found["item"]
		if is_allowed_item(item):
			var pct := clampi(int(float(found["progress"]) * 100.0), 1, 99)
			return {"kind": "progress", "item": item, "percent": pct}
	var done := _find_finished()
	if not done.is_empty():
		return {"kind": "finished", "item": done, "percent": 100}
	return {"kind": "empty", "item": {}, "percent": 0}


func _resolve_home_image(item: Dictionary) -> String:
	var cid := str(item.get("id", ""))
	if cid.is_empty():
		return ""
	var user_thumb := "user://thumbs/%s.png" % cid.validate_filename()
	if FileAccess.file_exists(user_thumb):
		return ProjectSettings.globalize_path(user_thumb)
	var src := str(item.get("thumb_path", ""))
	if src.is_empty():
		src = str(item.get("dir", "")) + "/thumb.webp"
	if src.is_empty():
		return ""
	if not src.begins_with("res://"):
		return ProjectSettings.globalize_path(src) if FileAccess.file_exists(src) else ""
	# A res:// path inside the .pck cannot be read by native code; copy it out to a unique real file.
	if _last_fallback_src == src and not _last_fallback_path.is_empty() and FileAccess.file_exists(_last_fallback_path):
		return _last_fallback_path
	if ResourceLoader.exists(src):
		var res := ResourceLoader.load(src)
		if res is Texture2D:
			var img := (res as Texture2D).get_image()
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				var png_bytes := img.save_png_to_buffer()
				var dst := _next_unique_image_path("png")
				if _write_bytes_atomic(png_bytes, dst + ".tmp", dst):
					_last_fallback_src = src
					_last_fallback_path = ProjectSettings.globalize_path(dst)
					_cleanup_old_widget_images(KEEP_IMAGE_COUNT, dst.get_file())
					return _last_fallback_path
	if FileAccess.file_exists(src):
		var raw_bytes := FileAccess.get_file_as_bytes(src)
		var dst_webp := _next_unique_image_path("webp")
		if _write_bytes_atomic(raw_bytes, dst_webp + ".tmp", dst_webp):
			_last_fallback_src = src
			_last_fallback_path = ProjectSettings.globalize_path(dst_webp)
			_cleanup_old_widget_images(KEEP_IMAGE_COUNT, dst_webp.get_file())
			return _last_fallback_path
	return ""


## Builds the .widget_request payload. `override_id` / `override_image` let the
## open canvas hand over its freshly CPU-rendered image on pause without leaking
## a photo painting or a stale file for another painting.
func build_request(override_id: String = "", override_image: String = "", precomputed_choice: Dictionary = {}) -> Dictionary:
	var choice := precomputed_choice if not precomputed_choice.is_empty() else choose_request_item()
	var kind := str(choice.get("kind", "empty"))
	if kind == "empty":
		return {"kind": "empty", "title": "", "percent": 0, "pack": "", "id": "", "image": ""}
	var item: Dictionary = choice["item"]
	var cid := str(item.get("id", ""))
	var pack_id := str(item.get("pack_id", ""))
	var title := str(item.get("title", "Your painting"))
	var image_path := ""
	if not override_id.is_empty() and cid == override_id and not override_image.is_empty() and FileAccess.file_exists(override_image):
		image_path = ProjectSettings.globalize_path(override_image)
	else:
		image_path = _resolve_home_image(item)
	return {
		"kind": kind,
		"title": title,
		"percent": int(choice.get("percent", 0)),
		"pack": pack_id,
		"id": cid,
		"image": image_path,
	}


## Dedupe key compares painting metadata + image CONTENT (SHA-256), never filename.
func _dedupe_key(req: Dictionary) -> String:
	var img_path := str(req.get("image", ""))
	var img_sig := ""
	if not img_path.is_empty() and FileAccess.file_exists(img_path):
		img_sig = FileAccess.get_sha256(img_path)
	return JSON.stringify({
		"kind": str(req.get("kind", "")),
		"title": str(req.get("title", "")),
		"percent": int(req.get("percent", 0)),
		"pack": str(req.get("pack", "")),
		"id": str(req.get("id", "")),
		"img_sig": img_sig,
	})


## Sends a new widget request if the payload or its image content changed.
func update(override_id: String = "", override_image: String = "", precomputed_choice: Dictionary = {}) -> bool:
	if not is_available():
		return false
	var req := build_request(override_id, override_image, precomputed_choice)
	var key := _dedupe_key(req)
	if key == _last_key:
		return false
	_last_key = key
	_send(req)
	return true


# ---------------------------------------------------------------- taps

func _is_safe_id(s: String) -> bool:
	if s.is_empty() or s.length() > 80:
		return false
	for i in range(s.length()):
		var c := s.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 45
		if not ok:
			return false
	return true


## Looks up a painting strictly among known, allowed library canvases.
## Never constructs a filesystem path from the incoming values.
func find_painting(pack_id: String, canvas_id: String) -> Dictionary:
	if not _is_safe_id(pack_id) or not _is_safe_id(canvas_id):
		return {}
	if pack_id == "custom_photos":
		return {}
	for item in AssetCache.list_all_library_canvases():
		if str(item.get("pack_id", "")) == pack_id and str(item.get("id", "")) == canvas_id:
			return item if is_allowed_item(item) else {}
	return {}


func _is_download_blocking() -> bool:
	if bool(TransitionManager.get("_download_active")) or bool(TransitionManager.get("_busy_active")):
		return true
	var retry_btn: Variant = TransitionManager.get("_download_retry_btn")
	if retry_btn is CanvasItem and (retry_btn as CanvasItem).visible:
		return true
	var cancel_btn: Variant = TransitionManager.get("_download_cancel_btn")
	if cancel_btn is CanvasItem and (cancel_btn as CanvasItem).visible:
		return true
	return false


func _is_tap_expired() -> bool:
	return _pending_tap_has_ts and (Time.get_ticks_msec() - _pending_tap_at_ms) >= TAP_EXPIRE_MS


## Evaluates the single pending tap against the current scene.
## Returns "WAIT", "FORGET", "OPEN", or "" (no pending tap).
func _try_pending_tap() -> String:
	if pending_tap.is_empty():
		return ""
	if _is_tap_expired():
		clear_pending_tap()
		return "FORGET"
	if _is_download_blocking():
		clear_pending_tap()
		return "FORGET"
	if GameState.active_daily_mode:
		clear_pending_tap()
		return "FORGET"
	var scene := get_tree().current_scene
	if scene == null or not scene.is_inside_tree():
		return "WAIT"
	var sp := scene.scene_file_path
	if sp.ends_with("daily_battle.tscn") or sp.ends_with("party_view.tscn"):
		clear_pending_tap()
		return "FORGET"
	if not scene.has_method("widget_tap_state"):
		return "WAIT"
	var decision := str(scene.call("widget_tap_state", pending_tap_id))
	if decision == "FORGET":
		clear_pending_tap()
		return "FORGET"
	if decision == "WAIT":
		return "WAIT"
	if decision == "OPEN":
		var t_dir := pending_tap
		var t_title := pending_tap_title
		var t_id := pending_tap_id
		clear_pending_tap()
		if scene.has_method("open_from_widget"):
			scene.call("open_from_widget", t_dir, t_title, t_id)
		return "OPEN"
	return "WAIT"


## Parses and records a `.widget_tap` JSON string (latest wins), then tries it once.
## Returns true when the tap was accepted (WAIT or OPEN), false if rejected/FORGET.
func handle_tap_json(raw: String) -> bool:
	if raw.is_empty():
		return false
	var parser := JSON.new()
	if parser.parse(raw) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parser.data
	var pack_v: Variant = data.get("pack", null)
	var id_v: Variant = data.get("id", null)
	if typeof(pack_v) != TYPE_STRING or typeof(id_v) != TYPE_STRING:
		return false
	var pack_id := (pack_v as String).strip_edges()
	var canvas_id := (id_v as String).strip_edges()
	var item := find_painting(pack_id, canvas_id)
	if item.is_empty():
		return false
	pending_tap = str(item.get("dir", ""))
	pending_tap_id = canvas_id
	pending_tap_title = str(item.get("title", ""))
	_pending_tap_at_ms = Time.get_ticks_msec()
	_pending_tap_has_ts = true
	var result := _try_pending_tap()
	return result == "WAIT" or result == "OPEN"
