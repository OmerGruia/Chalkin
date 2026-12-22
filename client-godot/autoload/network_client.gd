extends Node

signal session_ready(user_id: String)
signal stamps_updated(total_stamps: int)

const SESSION_PATH := "user://supabase_session.json"
const MOCK_DAILY_PATH := "user://mock_daily_battle.json"
const MOCK_CANVAS_DIR := "res://assets/mock_canvases/demo_conservatory_60"

var supabase_url: String = ""
var supabase_anon_key: String = ""

var access_token: String = ""
var refresh_token: String = ""
var expires_at_unix: int = 0
var user_id: String = "local_botanist"
var is_anonymous: bool = true

var _mock_state: Dictionary = {}


func _ready() -> void:
	_load_session()
	_load_mock_state()


func reset_local_session() -> void:
	access_token = ""
	refresh_token = ""
	expires_at_unix = 0
	user_id = "local_botanist"
	is_anonymous = true
	_mock_state = {}


func is_offline_mock() -> bool:
	return supabase_url.strip_edges().is_empty()


func ensure_anonymous_session() -> Dictionary:
	if is_offline_mock():
		if user_id.is_empty():
			user_id = "local_botanist"
		session_ready.emit(user_id)
		return {"ok": true, "user_id": user_id, "offline_mock": true}

	var now_unix := int(Time.get_unix_time_from_system())
	if not access_token.is_empty():
		if expires_at_unix == 0 or now_unix < expires_at_unix - 60:
			session_ready.emit(user_id)
			return {"ok": true, "user_id": user_id}
		if not refresh_token.is_empty():
			var refreshed := await _refresh_session()
			if refreshed:
				session_ready.emit(user_id)
				return {"ok": true, "user_id": user_id}

	var res := await _http_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/signup",
		{},
		false
	)
	if res.get("ok", false):
		var data: Dictionary = res.get("data", {})
		access_token = str(data.get("access_token", ""))
		refresh_token = str(data.get("refresh_token", ""))
		expires_at_unix = int(data.get("expires_at", now_unix + int(data.get("expires_in", 3600))))
		var user_obj: Dictionary = data.get("user", {})
		user_id = str(user_obj.get("id", "anon"))
		is_anonymous = true
		_save_session()
		session_ready.emit(user_id)
		return {"ok": true, "user_id": user_id}
	return res


func _refresh_session() -> bool:
	if refresh_token.is_empty():
		return false
	var res := await _http_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/token?grant_type=refresh_token",
		{"refresh_token": refresh_token},
		false
	)
	if res.get("ok", false):
		var data: Dictionary = res.get("data", {})
		var new_access := str(data.get("access_token", ""))
		if not new_access.is_empty():
			access_token = new_access
			refresh_token = str(data.get("refresh_token", refresh_token))
			var now_unix := int(Time.get_unix_time_from_system())
			expires_at_unix = int(data.get("expires_at", now_unix + int(data.get("expires_in", 3600))))
			_save_session()
			return true
	access_token = ""
	expires_at_unix = 0
	return false


func link_apple_identity(id_token: String) -> Dictionary:
	if not GameState.apple_signin_enabled:
		return {"ok": false, "error": "Sign in with Apple is disabled (requires Apple Developer account)"}
	if is_offline_mock():
		return {"ok": false, "error": "Offline mock mode active"}
	if access_token.is_empty():
		var auth_res := await ensure_anonymous_session()
		if not auth_res.get("ok", false):
			return auth_res

	var res := await _http_json(
		HTTPClient.METHOD_POST,
		"/auth/v1/user/identities/authorize",
		{"provider": "apple", "id_token": id_token},
		true
	)
	if res.get("ok", false):
		is_anonymous = false
		_save_session()
	return res


func sync_single_player_save(canvas_id: String, mode: String, percent: float, state_json: Dictionary) -> Dictionary:
	if is_offline_mock():
		return {"ok": true, "offline_mock": true}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res

	var payload := {
		"user_id": user_id,
		"canvas_id": canvas_id,
		"mode": mode,
		"percent_complete": clampf(percent, 0.0, 1.0),
		"state_json": state_json,
		"updated_at": Time.get_datetime_string_from_system(true, true),
	}
	return await _http_json(
		HTTPClient.METHOD_POST,
		"/rest/v1/single_player_saves?on_conflict=user_id,canvas_id,mode",
		payload,
		true,
		{"Prefer": "resolution=merge-duplicates,return=minimal"}
	)


func fetch_daily_battle(battle_date: String = "") -> Dictionary:
	var target_date := _resolve_utc_date(battle_date)
	if is_offline_mock():
		_ensure_mock_battle(target_date)
		var b: Dictionary = _mock_state["battle"]
		var my_sub_id := ""
		var my_sub: Dictionary = {}
		for s in _mock_state.get("submissions", []):
			if str(s.get("user_id", "")) == user_id:
				my_sub_id = str(s.get("id", ""))
				my_sub = s
				break
		var votes_cast := int(_mock_state.get("votes_cast", 0))
		var target_votes := _mock_target_votes()
		return {
			"ok": true,
			"offline_mock": true,
			"battle": b,
			"canvas_dir": MOCK_CANVAS_DIR,
			"has_submitted": not my_sub_id.is_empty(),
			"my_submission": my_sub,
			"votes_cast": votes_cast,
			"target_votes": target_votes,
			"reward_claimed": bool(_mock_state.get("reward_claimed", false)),
			"streak_days": int(_mock_state.get("streak_days", 1)),
		}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res

	var q := "/rest/v1/daily_battles?battle_date=eq.%s&select=*" % target_date
	var res := await _http_json(HTTPClient.METHOD_GET, q, null, true)
	if not res.get("ok", false):
		return res
	var rows: Variant = res.get("data", [])
	if typeof(rows) != TYPE_ARRAY or (rows as Array).is_empty():
		return {"ok": false, "error": "No daily battle found for " + target_date}
	var battle: Dictionary = (rows as Array)[0]

	var status_res := await _http_json(
		HTTPClient.METHOD_POST,
		"/rest/v1/rpc/get_my_daily_status",
		{"p_battle_date": target_date},
		true
	)
	var status_data: Dictionary = status_res.get("data", {}) if status_res.get("ok", false) else {}
	return {
		"ok": true,
		"battle": battle,
		"canvas_dir": "res://assets/mock_canvases/" + str(battle.get("canvas_id", "demo_conservatory_60")),
		"has_submitted": bool(status_data.get("has_submitted", false)),
		"my_submission": status_data,
		"votes_cast": int(status_data.get("votes_cast", 0)),
		"target_votes": 5,
		"reward_claimed": bool(status_data.get("reward_claimed", false)),
		"streak_days": 1,
	}


func submit_daily_battle(battle_date: String, state_json: Dictionary) -> Dictionary:
	var target_date := _resolve_utc_date(battle_date)
	if is_offline_mock():
		_ensure_mock_battle(target_date)
		var subs: Array = _mock_state.get("submissions", [])
		var region_state: Dictionary = state_json.get("region_state", {})
		var filled := 0
		for k in region_state.keys():
			var entry: Variant = region_state[k]
			if typeof(entry) == TYPE_DICTIONARY and entry.get("hex", null) != null:
				filled += 1
		var region_count := int(_mock_state["battle"].get("region_count", _read_mock_region_count()))
		if filled < ceili(float(region_count) * 0.5):
			return {"ok": false, "error": "Fill at least 50% of regions before submitting."}

		var found_idx := -1
		for i in range(subs.size()):
			if str(subs[i].get("user_id", "")) == user_id:
				found_idx = i
				break
		var stamps_awarded := 0
		if found_idx >= 0:
			if int(subs[found_idx].get("matches_played", 0)) > 0:
				return {"ok": false, "error": "Cannot edit submission after matches have been played."}
			subs[found_idx]["state_json"] = state_json.duplicate(true)
		else:
			subs.append({
				"id": "sub_local_user",
				"user_id": user_id,
				"display_name": GameState.display_name,
				"is_seed": false,
				"elo_rating": 1200.0,
				"matches_played": 0,
				"wins": 0,
				"state_json": state_json.duplicate(true),
			})
			stamps_awarded = 1
			GameState.add_palette_stamps(1)
			stamps_updated.emit(GameState.palette_stamps)
		_mock_state["submissions"] = subs
		_save_mock_state()
		return {"ok": true, "submission_id": "sub_local_user", "stamps_awarded": stamps_awarded}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res
	var live_res := await _http_json(
		HTTPClient.METHOD_POST,
		"/functions/v1/daily-submit",
		{"battle_date": target_date, "state_json": state_json},
		true
	)
	if not live_res.get("ok", false):
		return live_res
	var data: Dictionary = live_res.get("data", {}) if typeof(live_res.get("data", null)) == TYPE_DICTIONARY else {}
	var awarded := int(data.get("stamps_awarded", 0))
	if awarded > 0:
		GameState.add_palette_stamps(awarded)
		stamps_updated.emit(GameState.palette_stamps)
	var out := data.duplicate(true)
	out["ok"] = true
	return out


func fetch_vote_pair(battle_date: String = "") -> Dictionary:
	var target_date := _resolve_utc_date(battle_date)
	if is_offline_mock():
		_ensure_mock_battle(target_date)
		var subs: Array = _mock_state.get("submissions", [])
		var eligible: Array = []
		for s in subs:
			if str(s.get("user_id", "")) != user_id:
				eligible.append(s)
		if eligible.size() < 2:
			return {"ok": false, "error": "Not enough submissions"}

		eligible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("matches_played", 0)) < int(b.get("matches_played", 0))
		)

		var voted_pairs: Array = _mock_state.get("voted_pairs", [])
		var pick_a: Dictionary = {}
		var pick_b: Dictionary = {}
		for i in range(eligible.size()):
			for j in range(i + 1, eligible.size()):
				var id_a := str(eligible[i]["id"])
				var id_b := str(eligible[j]["id"])
				var key := (id_a + "|" + id_b) if id_a < id_b else (id_b + "|" + id_a)
				if not voted_pairs.has(key):
					pick_a = eligible[i]
					pick_b = eligible[j]
					break
			if not pick_a.is_empty():
				break

		if pick_a.is_empty():
			# Reset mock pairs after all combinations voted so local playtest can continue
			_mock_state["voted_pairs"] = []
			pick_a = eligible[0]
			pick_b = eligible[1]

		var left_is_a := (randi() % 2) == 0
		var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
		var ticket_id := "mock_ticket_%d" % now_ms
		_mock_state["active_ticket"] = {
			"ticket_id": ticket_id,
			"sub_a_id": str(pick_a["id"]),
			"sub_b_id": str(pick_b["id"]),
			"left_is_a": left_is_a,
			"issued_ms": now_ms,
			"used": false,
		}
		_save_mock_state()
		return {
			"ok": true,
			"ticket_id": ticket_id,
			"battle_date": target_date,
			"canvas_id": str(_mock_state["battle"]["canvas_id"]),
			"theme_prompt": str(_mock_state["battle"]["theme_prompt"]),
			"left_state": pick_a["state_json"] if left_is_a else pick_b["state_json"],
			"right_state": pick_b["state_json"] if left_is_a else pick_a["state_json"],
		}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res
	var live_res := await _http_json(
		HTTPClient.METHOD_POST,
		"/functions/v1/daily-vote-pair",
		{"battle_date": target_date},
		true
	)
	if not live_res.get("ok", false):
		return live_res
	var data: Dictionary = live_res.get("data", {}) if typeof(live_res.get("data", null)) == TYPE_DICTIONARY else {}
	var out := data.duplicate(true)
	out["ok"] = true
	return out


func cast_vote(ticket_id: String, choice: String) -> Dictionary:
	if is_offline_mock():
		var ticket: Dictionary = _mock_state.get("active_ticket", {})
		if ticket.is_empty() or str(ticket.get("ticket_id", "")) != ticket_id or bool(ticket.get("used", true)):
			return {"ok": true, "accepted": false, "reason": "invalid_or_expired_ticket"}

		ticket["used"] = true
		_mock_state["active_ticket"] = ticket

		var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
		var elapsed_ms := now_ms - int(ticket.get("issued_ms", 0))
		if elapsed_ms < 800:
			_save_mock_state()
			return {"ok": true, "accepted": false, "reason": "too_fast", "decision_ms": elapsed_ms}

		var sub_a_id := str(ticket["sub_a_id"])
		var sub_b_id := str(ticket["sub_b_id"])
		var left_is_a := bool(ticket["left_is_a"])
		var winner_id := sub_a_id if ((choice == "left") == left_is_a) else sub_b_id

		var subs: Array = _mock_state.get("submissions", [])
		var idx_a := -1
		var idx_b := -1
		for i in range(subs.size()):
			if str(subs[i]["id"]) == sub_a_id:
				idx_a = i
			elif str(subs[i]["id"]) == sub_b_id:
				idx_b = i

		if idx_a >= 0 and idx_b >= 0:
			var elo_a := float(subs[idx_a].get("elo_rating", 1200.0))
			var elo_b := float(subs[idx_b].get("elo_rating", 1200.0))
			var mp_a := int(subs[idx_a].get("matches_played", 0))
			var mp_b := int(subs[idx_b].get("matches_played", 0))
			var exp_a := 1.0 / (1.0 + pow(10.0, (elo_b - elo_a) / 400.0))
			var exp_b := 1.0 - exp_a
			var score_a := 1.0 if winner_id == sub_a_id else 0.0
			var score_b := 1.0 - score_a
			var k_a := 32.0 if mp_a < 15 else 16.0
			var k_b := 32.0 if mp_b < 15 else 16.0
			subs[idx_a]["elo_rating"] = elo_a + k_a * (score_a - exp_a)
			subs[idx_a]["matches_played"] = mp_a + 1
			if winner_id == sub_a_id:
				subs[idx_a]["wins"] = int(subs[idx_a].get("wins", 0)) + 1
			subs[idx_b]["elo_rating"] = elo_b + k_b * (score_b - exp_b)
			subs[idx_b]["matches_played"] = mp_b + 1
			if winner_id == sub_b_id:
				subs[idx_b]["wins"] = int(subs[idx_b].get("wins", 0)) + 1

		var pair_key := (sub_a_id + "|" + sub_b_id) if sub_a_id < sub_b_id else (sub_b_id + "|" + sub_a_id)
		var voted_pairs: Array = _mock_state.get("voted_pairs", [])
		if not voted_pairs.has(pair_key):
			voted_pairs.append(pair_key)
		_mock_state["voted_pairs"] = voted_pairs

		var votes_cast := int(_mock_state.get("votes_cast", 0)) + 1
		_mock_state["votes_cast"] = votes_cast
		var target_votes := _mock_target_votes()
		var stamps_awarded := 0
		if not bool(_mock_state.get("reward_claimed", false)) and votes_cast >= target_votes:
			_mock_state["reward_claimed"] = true
			stamps_awarded = 1
			GameState.add_palette_stamps(1)
			stamps_updated.emit(GameState.palette_stamps)

		_save_mock_state()
		return {
			"ok": true,
			"accepted": true,
			"decision_ms": elapsed_ms,
			"votes_cast": votes_cast,
			"target_votes": target_votes,
			"reward_claimed": bool(_mock_state.get("reward_claimed", false)),
			"stamps_awarded": stamps_awarded,
		}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res
	var live_res := await _http_json(
		HTTPClient.METHOD_POST,
		"/functions/v1/daily-cast-vote",
		{"ticket_id": ticket_id, "choice": choice},
		true
	)
	if not live_res.get("ok", false):
		return live_res
	var data: Dictionary = live_res.get("data", {}) if typeof(live_res.get("data", null)) == TYPE_DICTIONARY else {}
	var awarded := int(data.get("stamps_awarded", 0))
	if awarded > 0:
		GameState.add_palette_stamps(awarded)
		stamps_updated.emit(GameState.palette_stamps)
	var out := data.duplicate(true)
	out["ok"] = true
	return out


func fetch_daily_leaderboard(battle_date: String = "") -> Dictionary:
	var target_date := _resolve_utc_date(battle_date)
	if is_offline_mock():
		_ensure_mock_battle(target_date)
		var subs: Array = _mock_state.get("submissions", []).duplicate(true)
		subs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.get("elo_rating", 1200.0)) > float(b.get("elo_rating", 1200.0))
		)
		var entries: Array = []
		for i in range(subs.size()):
			var s: Dictionary = subs[i]
			entries.append({
				"rank": i + 1,
				"submission_id": str(s.get("id", "")),
				"display_name": str(s.get("display_name", "Seed Artist")),
				"elo_rating": float(s.get("elo_rating", 1200.0)),
				"wins": int(s.get("wins", 0)),
				"matches_played": int(s.get("matches_played", 0)),
				"is_seed": bool(s.get("is_seed", false)),
			})
		return {"ok": true, "offline_mock": true, "entries": entries}

	var auth_res := await ensure_anonymous_session()
	if not auth_res.get("ok", false):
		return auth_res
	var res := await _http_json(
		HTTPClient.METHOD_POST,
		"/rest/v1/rpc/get_daily_leaderboard",
		{"p_battle_date": target_date, "p_limit": 50},
		true
	)
	if not res.get("ok", false):
		return res
	return {"ok": true, "entries": res.get("data", [])}


func _resolve_utc_date(battle_date: String) -> String:
	if not battle_date.is_empty():
		return battle_date
	var dt := Time.get_datetime_dict_from_system(true)
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]


func _ensure_mock_battle(target_date: String) -> void:
	if _mock_state.has("battle") and str(_mock_state["battle"].get("battle_date", "")) == target_date:
		return
	var seeds: Array = []
	var f := FileAccess.open(MOCK_CANVAS_DIR + "/seeds.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_ARRAY:
			seeds = parsed

	var seed_names := ["Iris", "Rowan", "Saffron", "Linden", "Ciel"]
	var subs: Array = []
	for i in range(seeds.size()):
		subs.append({
			"id": "seed_%d" % i,
			"user_id": "",
			"display_name": seed_names[i % seed_names.size()] + " (Studio)",
			"is_seed": true,
			"elo_rating": 1200.0,
			"matches_played": 0,
			"wins": 0,
			"state_json": seeds[i],
		})

	var prev_streak := int(_mock_state.get("streak_days", 1))
	var prev_had_activity := int(_mock_state.get("votes_cast", 0)) > 0
	if _mock_state.has("battle") and prev_had_activity:
		prev_streak = mini(30, prev_streak + 1)

	_mock_state = {
		"battle": {
			"battle_date": target_date,
			"canvas_id": "demo_conservatory_60",
			"pack_id": "starter_conservatory",
			"region_count": _read_mock_region_count(),
			"theme_prompt": "Sun-Drenched Greenhouse at Noon",
			"status": "open",
		},
		"submissions": subs,
		"voted_pairs": [],
		"votes_cast": 0,
		"reward_claimed": false,
		"streak_days": prev_streak,
		"active_ticket": {},
	}
	_save_mock_state()


func _read_mock_region_count() -> int:
	var mf := FileAccess.open(MOCK_CANVAS_DIR + "/meta.json", FileAccess.READ)
	if mf != null:
		var parsed: Variant = JSON.parse_string(mf.get_as_text())
		mf.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			var rc := int(parsed.get("region_count", 0))
			if rc > 0:
				return rc
	return 86


func _mock_target_votes() -> int:
	var subs: Array = _mock_state.get("submissions", [])
	var eligible_count := 0
	for s in subs:
		if str(s.get("user_id", "")) != user_id:
			eligible_count += 1
	var avail := maxi(1, (eligible_count * maxi(0, eligible_count - 1)) / 2)
	return mini(5, avail)


func _http_json(
	method: int,
	path: String,
	body: Variant,
	use_auth: bool,
	extra_headers: Dictionary = {}
) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: " + supabase_anon_key,
	])
	if use_auth and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	for hk in extra_headers.keys():
		headers.append("%s: %s" % [str(hk), str(extra_headers[hk])])

	var url := supabase_url.rstrip("/") + path
	var body_str := "" if body == null else JSON.stringify(body)
	var err := req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "HTTPRequest error: %d" % err}

	var result: Array = await req.request_completed
	req.queue_free()

	var resp_code := int(result[1])
	var resp_bytes: PackedByteArray = result[3]
	var resp_text := resp_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(resp_text) if not resp_text.is_empty() else {}
	if resp_code >= 200 and resp_code < 300:
		return {"ok": true, "status": resp_code, "data": parsed}
	return {"ok": false, "status": resp_code, "error": resp_text, "data": parsed}


func _write_json_atomic(path: String, data: Variant) -> void:
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.flush()
	var err := f.get_error()
	f.close()
	if err == OK:
		DirAccess.rename_absolute(
			ProjectSettings.globalize_path(tmp_path),
			ProjectSettings.globalize_path(path)
		)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _save_session() -> void:
	_write_json_atomic(SESSION_PATH, {
		"access_token": access_token,
		"refresh_token": refresh_token,
		"expires_at_unix": expires_at_unix,
		"user_id": user_id,
		"is_anonymous": is_anonymous,
	})


func _load_session() -> void:
	if not FileAccess.file_exists(SESSION_PATH):
		return
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		access_token = str(parsed.get("access_token", ""))
		refresh_token = str(parsed.get("refresh_token", ""))
		expires_at_unix = int(parsed.get("expires_at_unix", 0))
		user_id = str(parsed.get("user_id", "local_botanist"))
		is_anonymous = bool(parsed.get("is_anonymous", true))


func _save_mock_state() -> void:
	_write_json_atomic(MOCK_DAILY_PATH, _mock_state)


func _load_mock_state() -> void:
	if not FileAccess.file_exists(MOCK_DAILY_PATH):
		return
	var f := FileAccess.open(MOCK_DAILY_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_mock_state = parsed
