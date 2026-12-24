extends RefCounted
class_name GrantLedger
## Pure helpers for the grant ledger: the record of free packs (welcome gift,
## launch-promo bonus picks) that belong to this Apple ID.
##
## Format (version 1):
##   {"v": 1,
##    "gift":  {"pack_id": "pack_x", "claimed_at": 1766000000},          # optional
##    "bonus": {"<source_sku>": {"pack_id": "pack_y", "claimed_at": ...}}}
##
## `claimed_at` is whole Unix seconds (UTC). The same ledger is kept in
## user://, the iOS Keychain and iCloud key-value storage; copies are combined
## with `merge`, which is commutative, associative and idempotent, so every
## device ends with the same result whatever order the copies arrive in:
##   - bonus entries are the union of both sides' keys;
##   - when both sides hold an entry for the same slot (the gift, or one bonus
##     source SKU) the earliest `claimed_at` wins, then the smaller `pack_id`.
## Unknown pack ids, unknown source SKUs and malformed entries are dropped.

const VERSION := 1


static func empty() -> Dictionary:
	return {"v": VERSION, "bonus": {}}


## Valid pack ids / SKUs default to the store catalogue.
static func default_pack_ids() -> Dictionary:
	var out := {}
	for pack in GameState.STORE_PAINTING_PACKS:
		var pid := str(pack.get("id", ""))
		if not pid.is_empty():
			out[pid] = true
	return out


static func default_source_skus() -> Dictionary:
	var out := {}
	for pack in GameState.STORE_PAINTING_PACKS:
		var sku := str(pack.get("iap_sku", ""))
		if not sku.is_empty():
			out[sku] = true
	return out


static func _norm_entry(raw: Variant, valid_ids: Dictionary) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d := raw as Dictionary
	var pid_v: Variant = d.get("pack_id", null)
	if typeof(pid_v) != TYPE_STRING:
		return {}
	var pid := str(pid_v).strip_edges()
	if pid.is_empty() or not valid_ids.has(pid):
		return {}
	var at_v: Variant = d.get("claimed_at", null)
	var at := -1
	if typeof(at_v) == TYPE_INT:
		at = int(at_v)
	elif typeof(at_v) == TYPE_FLOAT:
		var f := float(at_v)
		if is_finite(f) and f >= 0.0 and f < 1.0e12:
			at = int(floor(f))
	if at < 0:
		return {}
	return {"pack_id": pid, "claimed_at": at}


## Returns a clean ledger. Anything that is not a valid ledger becomes empty.
static func normalize(raw: Variant, valid_ids: Dictionary = {}, valid_skus: Dictionary = {}) -> Dictionary:
	if valid_ids.is_empty():
		valid_ids = default_pack_ids()
	if valid_skus.is_empty():
		valid_skus = default_source_skus()
	var out := empty()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d := raw as Dictionary
	var gift := _norm_entry(d.get("gift", null), valid_ids)
	if not gift.is_empty():
		out["gift"] = gift
	var bonus_v: Variant = d.get("bonus", null)
	if typeof(bonus_v) == TYPE_DICTIONARY:
		var bonus_out: Dictionary = out["bonus"]
		for k in (bonus_v as Dictionary).keys():
			if typeof(k) != TYPE_STRING:
				continue
			var sku := str(k).strip_edges()
			if not valid_skus.has(sku):
				continue
			var e := _norm_entry((bonus_v as Dictionary)[k], valid_ids)
			if not e.is_empty():
				bonus_out[sku] = e
	return out


## True if entry `a` beats entry `b` (earliest claimed_at, then smaller pack_id).
static func _wins(a: Dictionary, b: Dictionary) -> bool:
	var at_a := int(a.get("claimed_at", 0))
	var at_b := int(b.get("claimed_at", 0))
	if at_a != at_b:
		return at_a < at_b
	return str(a.get("pack_id", "")) <= str(b.get("pack_id", ""))


static func _pick(a: Dictionary, b: Dictionary) -> Dictionary:
	if a.is_empty():
		return b.duplicate()
	if b.is_empty():
		return a.duplicate()
	return a.duplicate() if _wins(a, b) else b.duplicate()


static func merge(a: Variant, b: Variant, valid_ids: Dictionary = {}, valid_skus: Dictionary = {}) -> Dictionary:
	var na := normalize(a, valid_ids, valid_skus)
	var nb := normalize(b, valid_ids, valid_skus)
	var out := empty()
	var gift := _pick(na.get("gift", {}), nb.get("gift", {}))
	if not gift.is_empty():
		out["gift"] = gift
	var ba: Dictionary = na["bonus"]
	var bb: Dictionary = nb["bonus"]
	var keys: Array = ba.keys()
	for k in bb.keys():
		if not ba.has(k):
			keys.append(k)
	keys.sort()
	var bonus_out: Dictionary = out["bonus"]
	for k in keys:
		bonus_out[k] = _pick(ba.get(k, {}), bb.get(k, {}))
	return out


## Stable JSON (sorted keys) so equal ledgers compare and store identically.
static func to_json(ledger: Dictionary) -> String:
	return JSON.stringify(normalize(ledger), "", true)


static func parse(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return empty()
	var parsed: Variant = JSON.parse_string(text)
	return normalize(parsed)


static func equals(a: Dictionary, b: Dictionary) -> bool:
	return to_json(a) == to_json(b)


static func has_gift(ledger: Dictionary) -> bool:
	return typeof(ledger.get("gift", null)) == TYPE_DICTIONARY and not (ledger["gift"] as Dictionary).is_empty()


static func gift_pack_id(ledger: Dictionary) -> String:
	if not has_gift(ledger):
		return ""
	return str((ledger["gift"] as Dictionary).get("pack_id", ""))


## Every pack id the ledger grants (gift + bonus), sorted, without duplicates.
static func granted_pack_ids(ledger: Dictionary) -> Array[String]:
	var seen := {}
	var gp := gift_pack_id(ledger)
	if not gp.is_empty():
		seen[gp] = true
	var bonus_v: Variant = ledger.get("bonus", {})
	if typeof(bonus_v) == TYPE_DICTIONARY:
		for k in (bonus_v as Dictionary).keys():
			var e: Variant = (bonus_v as Dictionary)[k]
			if typeof(e) == TYPE_DICTIONARY:
				var pid := str((e as Dictionary).get("pack_id", ""))
				if not pid.is_empty():
					seen[pid] = true
	var out: Array[String] = []
	for k in seen.keys():
		out.append(str(k))
	out.sort()
	return out


static func with_gift(ledger: Dictionary, pack_id: String, claimed_at: int) -> Dictionary:
	var out := normalize(ledger)
	out["gift"] = {"pack_id": pack_id, "claimed_at": maxi(0, claimed_at)}
	return normalize(out)


## For the launch promotion (plan 04): one bonus pick per source SKU.
static func with_bonus(ledger: Dictionary, source_sku: String, pack_id: String, claimed_at: int) -> Dictionary:
	var out := normalize(ledger)
	var bonus: Dictionary = out["bonus"]
	if not bonus.has(source_sku):
		bonus[source_sku] = {"pack_id": pack_id, "claimed_at": maxi(0, claimed_at)}
	return normalize(out)
