extends RefCounted
class_name SaveSync

const MAX_HISTORY_ENTRIES := 2500


static func _pick_tie(local_entry: Dictionary, remote_entry: Dictionary) -> Dictionary:
	var l_sig := "%s|%d" % [str(local_entry.get("hex", "")), int(local_entry.get("tex", 0))]
	var r_sig := "%s|%d" % [str(remote_entry.get("hex", "")), int(remote_entry.get("tex", 0))]
	return remote_entry.duplicate(true) if r_sig > l_sig else local_entry.duplicate(true)


static func merge_states(local_state: Dictionary, remote_state: Dictionary, mode: String) -> Dictionary:
	if local_state.is_empty():
		return remote_state.duplicate(true)
	if remote_state.is_empty():
		return local_state.duplicate(true)

	var raw_local_v: Variant = local_state.get("region_state", {})
	var raw_remote_v: Variant = remote_state.get("region_state", {})
	var raw_local: Dictionary = raw_local_v if typeof(raw_local_v) == TYPE_DICTIONARY else {}
	var raw_remote: Dictionary = raw_remote_v if typeof(raw_remote_v) == TYPE_DICTIONARY else {}
	var local_regions: Dictionary = {}
	var remote_regions: Dictionary = {}
	for k in raw_local.keys():
		if typeof(raw_local[k]) == TYPE_DICTIONARY:
			local_regions[str(k)] = raw_local[k]
	for k in raw_remote.keys():
		if typeof(raw_remote[k]) == TYPE_DICTIONARY:
			remote_regions[str(k)] = raw_remote[k]

	var merged_regions: Dictionary = {}
	var all_keys: Dictionary = {}
	for k in local_regions.keys():
		all_keys[k] = true
	for k in remote_regions.keys():
		all_keys[k] = true

	for key in all_keys.keys():
		var has_local := local_regions.has(key)
		var has_remote := remote_regions.has(key)

		if has_local and not has_remote:
			merged_regions[key] = (local_regions[key] as Dictionary).duplicate(true)
		elif has_remote and not has_local:
			merged_regions[key] = (remote_regions[key] as Dictionary).duplicate(true)
		else:
			var local_entry: Dictionary = local_regions[key]
			var remote_entry: Dictionary = remote_regions[key]
			var local_hex: Variant = local_entry.get("hex", null)
			var remote_hex: Variant = remote_entry.get("hex", null)
			var local_ts := int(local_entry.get("ts", 0))
			var remote_ts := int(remote_entry.get("ts", 0))

			if mode == "paint_by_number":
				# Union of filled regions: non-null hex wins over null; if both non-null, highest UTC ts wins.
				if local_hex == null and remote_hex != null:
					merged_regions[key] = remote_entry.duplicate(true)
				elif remote_hex == null and local_hex != null:
					merged_regions[key] = local_entry.duplicate(true)
				elif remote_ts > local_ts:
					merged_regions[key] = remote_entry.duplicate(true)
				elif local_ts > remote_ts:
					merged_regions[key] = local_entry.duplicate(true)
				else:
					merged_regions[key] = _pick_tie(local_entry, remote_entry)
			else:
				# "free_expression": per region_id resolution strictly by highest UTC ts (including explicit hex: null erasures).
				if remote_ts > local_ts:
					merged_regions[key] = remote_entry.duplicate(true)
				elif local_ts > remote_ts:
					merged_regions[key] = local_entry.duplicate(true)
				else:
					merged_regions[key] = _pick_tie(local_entry, remote_entry)

	# Merge history deduplicated by (r, t, hex, tex), sorted ascending by t.
	var dedup: Dictionary = {}
	var merged_history: Array = []
	for src_hist in [local_state.get("history", []), remote_state.get("history", [])]:
		if typeof(src_hist) != TYPE_ARRAY:
			continue
		for item in src_hist:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var r_v: Variant = item.get("r", 0)
			var t_v: Variant = item.get("t", 0)
			var tex_v: Variant = item.get("tex", 0)
			var r_val := 0 if r_v == null else int(r_v)
			var t_val := 0 if t_v == null else int(t_v)
			var hex_val: Variant = item.get("hex", null)
			var tex_val := 0 if tex_v == null else int(tex_v)
			var sig := "%d|%d|%s|%d" % [r_val, t_val, "null" if hex_val == null else str(hex_val), tex_val]
			if not dedup.has(sig):
				dedup[sig] = true
				merged_history.append(item.duplicate(true))

	merged_history.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("t", 0)) < int(b.get("t", 0))
	)
	if merged_history.size() > MAX_HISTORY_ENTRIES:
		merged_history = merged_history.slice(merged_history.size() - MAX_HISTORY_ENTRIES)

	var updated_at := maxi(
		int(local_state.get("updated_at_ms", 0)),
		int(remote_state.get("updated_at_ms", 0))
	)

	var merged := {
		"schema_version": 1,
		"canvas_id": str(local_state.get("canvas_id", remote_state.get("canvas_id", ""))),
		"mode": mode,
		"updated_at_ms": updated_at,
		"region_state": merged_regions,
		"history": merged_history,
	}

	if local_state.has("user_id") or remote_state.has("user_id"):
		merged["user_id"] = str(local_state.get("user_id", remote_state.get("user_id", "local")))

	return merged
