extends RefCounted
class_name SaveSync

const MAX_HISTORY_ENTRIES := 2500


static func _pick_tie(local_entry: Dictionary, remote_entry: Dictionary) -> Dictionary:
	var l_sig := "%s|%d" % [str(local_entry.get("hex", "")), int(local_entry.get("tex", 0))]
	var r_sig := "%s|%d" % [str(remote_entry.get("hex", "")), int(remote_entry.get("tex", 0))]
	return remote_entry.duplicate(true) if r_sig > l_sig else local_entry.duplicate(true)


static func compute_meta_sig(meta: Dictionary) -> String:
	if meta.is_empty():
		return ""
	var pal: Array = []
	var raw_pal: Variant = meta.get("palette", [])
	if typeof(raw_pal) == TYPE_ARRAY:
		for p in (raw_pal as Array):
			if typeof(p) == TYPE_DICTIONARY:
				var pd := p as Dictionary
				pal.append([int(pd.get("idx", 0)), str(pd.get("hex", "")).to_upper()])
	pal.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) < int(b[0])
	)

	var reg: Array = []
	var raw_reg: Variant = meta.get("regions", [])
	if typeof(raw_reg) == TYPE_ARRAY:
		for r in (raw_reg as Array):
			if typeof(r) == TYPE_DICTIONARY:
				var rd := r as Dictionary
				reg.append([int(rd.get("id", 0)), int(rd.get("target_palette_idx", 0))])
	reg.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) < int(b[0])
	)

	var canonical := {
		"pv": int(meta.get("pipeline_version", 1)),
		"rc": int(meta.get("region_count", reg.size())),
		"pal": pal,
		"reg": reg,
	}
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(JSON.stringify(canonical).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)


static func merge_states(local_state: Dictionary, remote_state: Dictionary, mode: String) -> Dictionary:
	if local_state.is_empty():
		return remote_state.duplicate(true)
	if remote_state.is_empty():
		return local_state.duplicate(true)

	var local_sig := str(local_state.get("meta_sig", ""))
	var remote_sig := str(remote_state.get("meta_sig", ""))
	var local_updated := int(local_state.get("updated_at_ms", 0))
	var remote_updated := int(remote_state.get("updated_at_ms", 0))

	if not local_sig.is_empty() and not remote_sig.is_empty() and local_sig != remote_sig:
		return remote_state.duplicate(true) if remote_updated > local_updated else local_state.duplicate(true)
	if local_sig.is_empty() != remote_sig.is_empty():
		var local_tagged := not local_sig.is_empty()
		if local_tagged:
			return local_state.duplicate(true) if local_updated >= remote_updated else remote_state.duplicate(true)
		return remote_state.duplicate(true) if remote_updated >= local_updated else local_state.duplicate(true)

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
	if local_state.has("pipeline_version") or remote_state.has("pipeline_version"):
		merged["pipeline_version"] = int(local_state.get("pipeline_version", remote_state.get("pipeline_version", 1)))
	if local_state.has("region_count") or remote_state.has("region_count"):
		merged["region_count"] = int(local_state.get("region_count", remote_state.get("region_count", 0)))
	if not local_sig.is_empty() or not remote_sig.is_empty():
		merged["meta_sig"] = local_sig if not local_sig.is_empty() else remote_sig

	return merged
