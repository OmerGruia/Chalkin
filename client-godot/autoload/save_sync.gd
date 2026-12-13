extends RefCounted
class_name SaveSync


static func merge_states(local_state: Dictionary, remote_state: Dictionary, mode: String) -> Dictionary:
	if local_state.is_empty():
		return remote_state.duplicate(true)
	if remote_state.is_empty():
		return local_state.duplicate(true)

	var raw_local: Dictionary = local_state.get("region_state", {})
	var raw_remote: Dictionary = remote_state.get("region_state", {})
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
				else:
					merged_regions[key] = local_entry.duplicate(true)
			else:
				# "free_expression": per region_id resolution strictly by highest UTC ts (including explicit hex: null erasures).
				if remote_ts > local_ts:
					merged_regions[key] = remote_entry.duplicate(true)
				else:
					merged_regions[key] = local_entry.duplicate(true)

	# Merge history deduplicated by (r, t, hex, tex), sorted ascending by t.
	var dedup: Dictionary = {}
	var merged_history: Array = []
	for src_hist in [local_state.get("history", []), remote_state.get("history", [])]:
		if typeof(src_hist) != TYPE_ARRAY:
			continue
		for item in src_hist:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var r_val := int(item.get("r", 0))
			var t_val := int(item.get("t", 0))
			var hex_val: Variant = item.get("hex", null)
			var tex_val := int(item.get("tex", 0))
			var sig := "%d|%d|%s|%d" % [r_val, t_val, "null" if hex_val == null else str(hex_val), tex_val]
			if not dedup.has(sig):
				dedup[sig] = true
				merged_history.append(item.duplicate(true))

	merged_history.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("t", 0)) < int(b.get("t", 0))
	)

	var updated_at := maxi(
		int(local_state.get("updated_at_ms", 0)),
		int(remote_state.get("updated_at_ms", 0))
	)

	var merged := {
		"canvas_id": str(local_state.get("canvas_id", remote_state.get("canvas_id", ""))),
		"mode": mode,
		"updated_at_ms": updated_at,
		"region_state": merged_regions,
		"history": merged_history,
	}

	if local_state.has("user_id") or remote_state.has("user_id"):
		merged["user_id"] = str(local_state.get("user_id", remote_state.get("user_id", "local")))

	return merged
