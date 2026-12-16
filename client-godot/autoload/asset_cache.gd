extends Node

const USER_PACKS_DIR := "user://packs/"
const RES_PACKS_DIR := "res://assets/packs/"
const MOCK_CANVASES_DIR := "res://assets/mock_canvases/"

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
		if FileAccess.file_exists(dir_path + "/meta.json"):
			return dir_path
	return "%s%s" % [MOCK_CANVASES_DIR, canvas_id]


func list_atlas_canvases(pack_id: String = "starter_conservatory") -> Array[Dictionary]:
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
			var region_count := _read_region_count(canvas_dir)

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
				"dir": canvas_dir,
				"title": str(entry.get("title", cid)),
				"subtitle": str(entry.get("subtitle", subtitle)),
				"badge": str(entry.get("difficulty", badge)),
				"category": str(entry.get("category", "Botanical")),
				"difficulty": str(entry.get("difficulty", badge)),
				"has_art_color": bool(entry.get("has_art_color", false)),
				"tier": tier,
				"is_ftue": is_ftue,
				"thumb_path": thumb_abs,
				"sha256": str(entry.get("sha256", "")),
				"region_count": region_count,
			})
		if not out.is_empty():
			return out

	if pack_id == "starter_conservatory":
		for fb in FALLBACK_STARTER_CANVASES:
			var cid := str(fb["id"])
			var canvas_dir := get_canvas_dir(pack_id, cid)
			out.append({
				"id": cid,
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

	return out


func list_hero_canvases() -> Array[Dictionary]:
	return list_atlas_canvases("hero_studio")


func list_store_pack_canvases(pack_id: String) -> Array[Dictionary]:
	var entries := list_atlas_canvases(pack_id)
	for entry in entries:
		entry["pack_id"] = pack_id
	return entries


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


func verify_file_sha256(file_path: String, expected_hex: String) -> bool:
	var clean_expected := expected_hex.strip_edges().to_lower()
	if clean_expected.length() != 64:
		return false
	if not FileAccess.file_exists(file_path):
		return false
	var bytes := FileAccess.get_file_as_bytes(file_path)
	if bytes.is_empty():
		return false

	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		return false
	ctx.update(bytes)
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
