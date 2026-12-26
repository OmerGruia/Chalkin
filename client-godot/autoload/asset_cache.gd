extends Node

const USER_PACKS_DIR := "user://packs/"
const RES_PACKS_DIR := "res://assets/packs/"
const MOCK_CANVASES_DIR := "res://assets/mock_canvases/"
const CUSTOM_CANVASES_DIR := "user://custom_canvases/"
const CUSTOM_INDEX_PATH := "user://custom_canvases/index.json"

var _atlas_cache: Dictionary = {}
var _custom_cache: Array[Dictionary] = []
var _custom_cache_loaded: bool = false

const FALLBACK_STARTER_CANVASES := [
	{
		"id": "ftue_sunlit_fern",
		"title": "Sunlit Fern Leaf",
		"subtitle": "Simple · Big shapes",
		"badge": "Easy",
		"tier": 1,
		"is_ftue": true,
		"order_index": 0,
	},
	{
		"id": "conservatory_teacup",
		"title": "Teacup & Camellia",
		"subtitle": "Simple · Big shapes",
		"badge": "Easy",
		"tier": 1,
		"is_ftue": false,
		"order_index": 1,
	},
	{
		"id": "conservatory_robin",
		"title": "Garden Robin",
		"subtitle": "Simple · Big shapes",
		"badge": "Easy",
		"tier": 1,
		"is_ftue": false,
		"order_index": 2,
	},
	{
		"id": "demo_conservatory_60",
		"title": "Potting Bench",
		"subtitle": "Relaxing",
		"badge": "Medium",
		"tier": 1,
		"is_ftue": false,
		"order_index": 3,
	},
	{
		"id": "demo_conservatory_tier2_mix",
		"title": "Sunlit Fern Arch",
		"subtitle": "Many details",
		"badge": "Detailed",
		"tier": 2,
		"is_ftue": false,
		"order_index": 4,
	},
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_PACKS_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_CANVASES_DIR))


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		_atlas_cache.clear()


func get_pack_manifest(pack_id: String) -> Dictionary:
	var user_manifest := "%s%s/pack_manifest.json" % [USER_PACKS_DIR, pack_id]
	var parsed := _read_json_dict(user_manifest)
	if not parsed.is_empty():
		return parsed

	var res_manifest := "%s%s/pack_manifest.json" % [RES_PACKS_DIR, pack_id]
	parsed = _read_json_dict(res_manifest)
	if not parsed.is_empty():
		return parsed

	return {}


func get_canvas_dir(pack_id: String, canvas_id: String) -> String:
	var candidates: Array[String] = [
		"%s%s/canvases/%s" % [USER_PACKS_DIR, pack_id, canvas_id],
		"%s%s/%s" % [USER_PACKS_DIR, pack_id, canvas_id],
		"%s%s/canvases/%s" % [RES_PACKS_DIR, pack_id, canvas_id],
		"%s%s/%s" % [RES_PACKS_DIR, pack_id, canvas_id],
		"%s%s" % [MOCK_CANVASES_DIR, canvas_id],
	]
	for dir_path in candidates:
		if _is_canvas_dir_complete(dir_path):
			return dir_path
	if not pack_id.is_empty():
		var res_pack_canvas := "%s%s/canvases/%s" % [RES_PACKS_DIR, pack_id, canvas_id]
		if ResourceLoader.exists(res_pack_canvas + "/thumb.webp") or FileAccess.file_exists(res_pack_canvas + "/thumb.webp"):
			return res_pack_canvas
	return "%s%s" % [MOCK_CANVASES_DIR, canvas_id]


## Paid pack art is marked importer="keep": Godot leaves the raw file alone, but
## ResourceLoader.exists() still says yes and loading it then fails. Ask here first.
static func is_imported(path: String) -> bool:
	return path.begins_with("res://") and ResourceLoader.exists(path) \
		and not FileAccess.get_file_as_string(path + ".import").contains("importer=\"keep\"")


func is_canvas_available(pack_id: String, canvas_id: String) -> bool:
	if _is_canvas_dir_complete("%s%s/canvases/%s" % [USER_PACKS_DIR, pack_id, canvas_id]):
		return true
	var res_meta := "%s%s/canvases/%s/meta.json" % [RES_PACKS_DIR, pack_id, canvas_id]
	return FileAccess.file_exists(res_meta)


## A downloaded (user://) canvas counts only with its line art and id map next to
## meta.json: an extraction cut short (disk full, app killed) must not look
## installed, or it would open empty and never be downloaded again. Bundled
## res:// canvases keep the meta.json check (their PNGs are imported, so the raw
## files are not in an exported build).
func _is_canvas_dir_complete(dir_path: String) -> bool:
	if not FileAccess.file_exists(dir_path + "/meta.json"):
		return false
	if not dir_path.begins_with("user://"):
		return true
	return FileAccess.file_exists(art_file(dir_path, "lineart")) and FileAccess.file_exists(art_file(dir_path, "id_map"))


## Line art and id maps are .webp in a downloaded painting, .png everywhere else.
static func art_file(dir_path: String, base: String) -> String:
	var webp := "%s/%s.webp" % [dir_path, base]
	return webp if FileAccess.file_exists(webp) else "%s/%s.png" % [dir_path, base]


## The picture as RGBA8, or null.
static func load_rgba(path: String) -> Image:
	var img: Image = null
	if is_imported(path):
		var tex := ResourceLoader.load(path) as Texture2D
		img = tex.get_image() if tex != null else null
		if img != null and img.is_compressed():
			img.decompress()
	if img == null or img.is_empty():
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			return null
		img = Image.new()
		var err := OK
		match path.get_extension().to_lower():
			"webp": err = img.load_webp_from_buffer(bytes)
			"jpg", "jpeg": err = img.load_jpg_from_buffer(bytes)
			_: err = img.load_png_from_buffer(bytes)
		if err != OK or img.is_empty():
			return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func is_pack_downloaded(pack_id: String) -> bool:
	if pack_id.is_empty():
		return false
	var manifest := get_pack_manifest(pack_id)
	if manifest.is_empty() or typeof(manifest.get("canvases")) != TYPE_ARRAY:
		return false
	var canvases: Array = manifest.get("canvases", [])
	if canvases.is_empty():
		return false
	var first_entry: Variant = canvases[0]
	if typeof(first_entry) != TYPE_DICTIONARY:
		return false
	var cid := str((first_entry as Dictionary).get("canvas_id", ""))
	if cid.is_empty():
		return false
	return is_canvas_available(pack_id, cid)


func clear_downloaded_packs() -> int:
	var base_abs := ProjectSettings.globalize_path(USER_PACKS_DIR).simplify_path()
	var da := DirAccess.open(base_abs)
	if da == null:
		return 0
	var removed := 0
	da.list_dir_begin()
	var entry := da.get_next()
	while not entry.is_empty():
		if entry != "." and entry != ".." and da.current_is_dir():
			_remove_dir_recursive(base_abs.path_join(entry))
			removed += 1
		entry = da.get_next()
	da.list_dir_end()
	invalidate_pack_cache()
	return removed


func invalidate_pack_cache(pack_id: String = "") -> void:
	if pack_id.is_empty():
		_atlas_cache.clear()
	else:
		_atlas_cache.erase(pack_id)


func invalidate_custom_cache() -> void:
	_custom_cache_loaded = false
	_custom_cache.clear()


func _clone_entries(src: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in src:
		out.append(item.duplicate())
	return out


func list_atlas_canvases(pack_id: String = "hero_studio") -> Array[Dictionary]:
	if _atlas_cache.has(pack_id):
		return _clone_entries(_atlas_cache[pack_id])

	var manifest := get_pack_manifest(pack_id)
	var out: Array[Dictionary] = []

	if not manifest.is_empty() and typeof(manifest.get("canvases")) == TYPE_ARRAY:
		var raw_list: Array = manifest.get("canvases", [])
		var entries: Array[Dictionary] = []
		for item in raw_list:
			if typeof(item) == TYPE_DICTIONARY:
				entries.append(item)

		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("order_index", 0)) < int(b.get("order_index", 0))
		)

		for entry in entries:
			var cid := str(entry.get("canvas_id", ""))
			if cid.is_empty():
				continue
			var canvas_dir := get_canvas_dir(pack_id, cid)
			var tier := int(entry.get("difficulty_tier", 1))
			var is_ftue := bool(entry.get("is_ftue", false))
			var thumb_rel := str(entry.get("thumb_path", "thumb.webp"))
			var thumb_abs := _resolve_thumb_path(pack_id, canvas_dir, thumb_rel)
			var region_count := int(entry.get("region_count", 0))
			if region_count <= 0:
				region_count = _read_region_count(canvas_dir)

			var badge := "Easy"
			var subtitle := "Simple · Big shapes"
			if region_count > 95:
				badge = "Detailed"
				subtitle = "Many details"
			elif region_count > 45:
				badge = "Medium"
				subtitle = "Relaxing"

			out.append({
				"id": cid,
				"pack_id": pack_id,
				"dir": canvas_dir,
				"title": str(entry.get("title", cid)),
				"subtitle": str(entry.get("subtitle", subtitle)),
				"badge": str(entry.get("difficulty", badge)),
				"category": str(entry.get("category", "Botanical")),
				"difficulty": str(entry.get("difficulty", badge)),
				"has_art_color": bool(entry.get("has_art_color", false)),
				"is_boss": bool(entry.get("is_boss", false)),
				"tier": tier,
				"is_ftue": is_ftue,
				"thumb_path": thumb_abs,
				"sha256": str(entry.get("sha256", "")),
				"region_count": region_count,
			})
		if not out.is_empty():
			_atlas_cache[pack_id] = out
			return _clone_entries(out)

	if pack_id == "starter_conservatory":
		for fb in FALLBACK_STARTER_CANVASES:
			var cid := str(fb["id"])
			var canvas_dir := get_canvas_dir(pack_id, cid)
			out.append({
				"id": cid,
				"pack_id": pack_id,
				"dir": canvas_dir,
				"title": str(fb["title"]),
				"subtitle": str(fb["subtitle"]),
				"badge": str(fb["badge"]),
				"category": "Botanical",
				"difficulty": str(fb["badge"]),
				"has_art_color": false,
				"tier": int(fb["tier"]),
				"is_ftue": bool(fb["is_ftue"]),
				"thumb_path": canvas_dir + "/thumb.webp",
				"sha256": "",
				"region_count": _read_region_count(canvas_dir),
			})
		_atlas_cache[pack_id] = out
		return _clone_entries(out)

	return out


func list_hero_canvases() -> Array[Dictionary]:
	return list_atlas_canvases("hero_studio")


func list_store_pack_canvases(pack_id: String) -> Array[Dictionary]:
	return list_atlas_canvases(pack_id)


func list_unlocked_store_canvases() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pack in GameState.get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		if not pid.is_empty() and GameState.has_store_pack(pid):
			out.append_array(list_store_pack_canvases(pid))
	return out


func list_all_library_canvases() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(list_hero_canvases())
	out.append_array(list_unlocked_store_canvases())
	return out


func list_custom_canvases() -> Array[Dictionary]:
	if _custom_cache_loaded:
		return _clone_entries(_custom_cache)
	var raw_entries := _read_custom_index()
	var out: Array[Dictionary] = []
	for item in raw_entries:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var entry := item as Dictionary
		var cid := str(entry.get("id", entry.get("canvas_id", "")))
		if cid.is_empty():
			continue
		var cdir := str(entry.get("dir", CUSTOM_CANVASES_DIR + cid))
		if not FileAccess.file_exists(cdir + "/meta.json"):
			continue
		var difficulty := str(entry.get("difficulty", "Relaxing"))
		var region_count := int(entry.get("region_count", 0))
		if region_count <= 0:
			region_count = _read_region_count(cdir)
		var thumb_path := str(entry.get("thumb_path", ""))
		if thumb_path.is_empty() or not FileAccess.file_exists(thumb_path):
			if FileAccess.file_exists(cdir + "/thumb.jpg"):
				thumb_path = cdir + "/thumb.jpg"
			elif FileAccess.file_exists(cdir + "/thumb.webp"):
				thumb_path = cdir + "/thumb.webp"
			else:
				thumb_path = cdir + "/art_color.jpg"
		out.append({
			"id": cid,
			"dir": cdir,
			"title": str(entry.get("title", "My Photo")),
			"subtitle": str(entry.get("subtitle", difficulty)),
			"badge": str(entry.get("badge", difficulty)),
			"category": "My Photos",
			"difficulty": difficulty,
			"has_art_color": true,
			"is_custom_photo": true,
			"tier": 1,
			"thumb_path": thumb_path,
			"region_count": region_count,
		})
	_custom_cache = out
	_custom_cache_loaded = true
	return _clone_entries(out)


func register_custom_canvas(entry: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_CANVASES_DIR))
	var cid := str(entry.get("id", entry.get("canvas_id", "")))
	if cid.is_empty():
		return
	var cdir := str(entry.get("dir", CUSTOM_CANVASES_DIR + cid))
	var difficulty := str(entry.get("difficulty", "Relaxing"))
	var region_count := int(entry.get("region_count", 0))
	if region_count <= 0 and FileAccess.file_exists(cdir + "/meta.json"):
		region_count = _read_region_count(cdir)
	var thumb_path := str(entry.get("thumb_path", cdir + "/thumb.jpg"))
	var normalized := {
		"id": cid,
		"dir": cdir,
		"title": str(entry.get("title", "My Photo")),
		"subtitle": str(entry.get("subtitle", difficulty)),
		"badge": str(entry.get("badge", difficulty)),
		"category": "My Photos",
		"difficulty": difficulty,
		"has_art_color": true,
		"is_custom_photo": true,
		"tier": 1,
		"thumb_path": thumb_path,
		"region_count": region_count,
	}
	var existing := _read_custom_index()
	var updated: Array = [normalized]
	for item in existing:
		if typeof(item) == TYPE_DICTIONARY:
			var d := item as Dictionary
			if str(d.get("id", d.get("canvas_id", ""))) != cid:
				updated.append(d)
	_write_custom_index(updated)
	invalidate_custom_cache()


func delete_custom_canvas(canvas_id: String) -> bool:
	var safe_id := canvas_id.validate_filename()
	if safe_id.is_empty():
		return false
	var existing := _read_custom_index()
	var kept: Array = []
	var found_in_index := false
	var base_abs := ProjectSettings.globalize_path(CUSTOM_CANVASES_DIR).simplify_path()
	if not base_abs.ends_with("/"):
		base_abs += "/"
	var target_dir := CUSTOM_CANVASES_DIR + safe_id
	for item in existing:
		if typeof(item) == TYPE_DICTIONARY:
			var d := item as Dictionary
			var did := str(d.get("id", d.get("canvas_id", "")))
			if did == canvas_id or did == safe_id:
				found_in_index = true
				var d_dir := str(d.get("dir", ""))
				if not d_dir.is_empty():
					var cand_abs := ProjectSettings.globalize_path(d_dir).simplify_path()
					if cand_abs.begins_with(base_abs):
						target_dir = d_dir
				continue
			kept.append(d)
	if found_in_index:
		_write_custom_index(kept)

	var abs_dir := ProjectSettings.globalize_path(target_dir).simplify_path()
	var dir_existed := abs_dir.begins_with(base_abs) and DirAccess.dir_exists_absolute(abs_dir)
	if dir_existed:
		_remove_dir_recursive(abs_dir)

	var saves_abs := ProjectSettings.globalize_path(GameState.SAVES_DIR)
	var saves_da := DirAccess.open(saves_abs)
	if saves_da != null:
		saves_da.list_dir_begin()
		var fname := saves_da.get_next()
		while not fname.is_empty():
			if not saves_da.current_is_dir() and (fname.begins_with(safe_id + "__") or fname == safe_id + ".json") and fname.ends_with(".json"):
				DirAccess.remove_absolute(saves_abs.path_join(fname))
			fname = saves_da.get_next()
		saves_da.list_dir_end()

	var thumb_user := "user://thumbs/%s.png" % safe_id
	if FileAccess.file_exists(thumb_user):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(thumb_user))

	invalidate_custom_cache()
	return found_in_index or dir_existed


func _read_custom_index() -> Array:
	if not FileAccess.file_exists(CUSTOM_INDEX_PATH):
		return []
	var file := FileAccess.open(CUSTOM_INDEX_PATH, FileAccess.READ)
	if file == null:
		return []
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_ARRAY:
		return parsed as Array
	if typeof(parsed) == TYPE_DICTIONARY:
		var arr: Variant = (parsed as Dictionary).get("canvases", [])
		if typeof(arr) == TYPE_ARRAY:
			return arr as Array
	return []


func _write_custom_index(entries: Array) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_CANVASES_DIR))
	var tmp_path := CUSTOM_INDEX_PATH + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(entries))
		file.flush()
		var err := file.get_error()
		file.close()
		if err == OK:
			DirAccess.rename_absolute(
				ProjectSettings.globalize_path(tmp_path),
				ProjectSettings.globalize_path(CUSTOM_INDEX_PATH)
			)
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _remove_dir_recursive(abs_dir: String) -> void:
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var child_abs := abs_dir.path_join(item)
			if da.current_is_dir():
				_remove_dir_recursive(child_abs)
			else:
				DirAccess.remove_absolute(child_abs)
		item = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(abs_dir)


func verify_file_sha256(file_path: String, expected_hex: String) -> bool:
	var clean_expected := expected_hex.strip_edges().to_lower()
	if clean_expected.length() != 64:
		return false
	if not FileAccess.file_exists(file_path):
		return false
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return false
	if file.get_length() <= 0:
		file.close()
		return false

	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		file.close()
		return false
	const CHUNK_SIZE := 65536
	while file.get_position() < file.get_length():
		var chunk := file.get_buffer(CHUNK_SIZE)
		if chunk.is_empty():
			break
		ctx.update(chunk)
	file.close()
	var digest := ctx.finish()
	return digest.hex_encode().to_lower() == clean_expected


func _resolve_thumb_path(pack_id: String, canvas_dir: String, thumb_rel: String) -> String:
	var direct := canvas_dir + "/thumb.webp"
	if (direct.begins_with("res://") and ResourceLoader.exists(direct)) or FileAccess.file_exists(direct):
		return direct
	var user_rel := "%s%s/%s" % [USER_PACKS_DIR, pack_id, thumb_rel]
	if FileAccess.file_exists(user_rel):
		return user_rel
	var res_rel := "%s%s/%s" % [RES_PACKS_DIR, pack_id, thumb_rel]
	if ResourceLoader.exists(res_rel) or FileAccess.file_exists(res_rel):
		return res_rel
	return direct


func _read_region_count(canvas_dir: String) -> int:
	var meta := _read_json_dict(canvas_dir + "/meta.json")
	return int(meta.get("region_count", 0))


func _read_json_dict(path: String) -> Dictionary:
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
