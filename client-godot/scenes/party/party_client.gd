extends Node
class_name PartyClient

signal state_updated(room_state: Dictionary)
signal error_received(code: String, action: String)
signal connected_changed(is_connected: bool)
signal coloring_timeout_collect_requested

const ROOM_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const DEFAULT_COLORS := ["#D64550", "#2B5B84", "#E9B44C", "#3A7D44"]
const BOTANICAL_PALETTES := [
	["#3E6B48", "#7DA87B", "#D9C382", "#C97B63"],
	["#2E5266", "#6E8898", "#9FB1BC", "#E2C044"],
	["#7A3E48", "#C86D51", "#E6B89C", "#4A6B5D"],
]

var party_ws_url: String = ""
var local_player_id: String = ""
var is_offline_preview: bool = false
var current_state: Dictionary = {}

var _ws: WebSocketPeer = null
var _ws_connected: bool = false
var _ws_connecting: bool = false
var _pending_messages: Array[Dictionary] = []

# Offline Local Bot Preview state
var _preview_phase_timer: float = 0.0
var _preview_theme_prompt: String = "Sunlit Conservatory"
var _preview_matchups: Array[Dictionary] = []
var _preview_matchup_idx: int = -1
var _preview_results: Array[Dictionary] = []
var _preview_entries: Array[Dictionary] = []


func _ready() -> void:
	if local_player_id.is_empty():
		local_player_id = "player_%d" % (abs(OS.get_unique_id().hash()) % 100000 + randi() % 9000)
	var env_url := OS.get_environment("CHALKIN_PARTY_WS_URL").strip_edges()
	if not env_url.is_empty():
		party_ws_url = env_url


func _process(delta: float) -> void:
	if is_offline_preview:
		_tick_offline_preview(delta)
		return
	if _ws == null:
		return

	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_ws_connecting = false
		if not _ws_connected:
			_ws_connected = true
			connected_changed.emit(true)
		while not _pending_messages.is_empty():
			var msg: Dictionary = _pending_messages.pop_front()
			_ws.send_text(JSON.stringify(msg))
		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				_handle_server_message(parsed)
	elif state == WebSocketPeer.STATE_CLOSED:
		if _ws_connected:
			_ws_connected = false
			_ws_connecting = false
			connected_changed.emit(false)
		elif _ws_connecting:
			_ws_connecting = false
			_pending_messages.clear()
			error_received.emit("Connection failed", "connect")
			connected_changed.emit(false)


func _exit_tree() -> void:
	disconnect_ws()


func disconnect_ws() -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	_ws_connected = false
	_ws_connecting = false
	_pending_messages.clear()


func create_room(display_name: String, entitled_packs: Array[String], force_local_preview: bool = false) -> void:
	if force_local_preview or party_ws_url.strip_edges().is_empty():
		_start_offline_preview_room(display_name)
		return
	is_offline_preview = false
	_ensure_ws_connected()
	_send_ws("room.create", {
		"player_id": local_player_id,
		"display_name": display_name,
		"entitled_packs": entitled_packs,
	})


func join_room(room_code: String, display_name: String, entitled_packs: Array[String]) -> void:
	if party_ws_url.strip_edges().is_empty():
		error_received.emit("offline_preview_only_create", "room.join")
		return
	is_offline_preview = false
	_ensure_ws_connected()
	_send_ws("room.join", {
		"room_code": room_code.strip_edges().to_upper(),
		"player_id": local_player_id,
		"display_name": display_name,
		"entitled_packs": entitled_packs,
	})


func configure_room(config: Dictionary) -> void:
	var mods: Array = config.get("modifiers", [])
	if mods.size() > 2:
		error_received.emit("max_2_modifiers_allowed", "room.configure")
		return
	if is_offline_preview:
		_apply_preview_configure(config)
		return
	_send_ws("room.configure", config)


func start_round() -> void:
	if is_offline_preview:
		_start_preview_round()
		return
	_send_ws("room.start", {})


func send_preload_ready() -> void:
	if is_offline_preview:
		_preview_enter_countdown()
		return
	_send_ws("preload.ready", {})


func send_submission(submission_state: Dictionary) -> void:
	if is_offline_preview:
		_preview_receive_submission(submission_state)
		return
	_send_ws("submission.send", {"submission_state": submission_state})


func cast_vote(matchup_id: String, choice: String) -> void:
	if is_offline_preview:
		_preview_cast_vote(matchup_id, choice)
		return
	_send_ws("vote.cast", {"matchup_id": matchup_id, "choice": choice})


func rematch() -> void:
	if is_offline_preview:
		_preview_rematch()
		return
	_send_ws("room.rematch", {})


func _ensure_ws_connected() -> void:
	if _ws != null and _ws.get_ready_state() in [WebSocketPeer.STATE_CONNECTING, WebSocketPeer.STATE_OPEN]:
		return
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(party_ws_url)
	if err != OK:
		_ws = null
		_ws_connecting = false
		_ws_connected = false
		_pending_messages.clear()
		error_received.emit("Connection failed", "connect")
		connected_changed.emit(false)
		return
	_ws_connecting = true


func _send_ws(msg_type: String, payload: Dictionary) -> void:
	var envelope := {"type": msg_type, "payload": payload}
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(envelope))
	else:
		_pending_messages.append(envelope)


func _handle_server_message(msg: Dictionary) -> void:
	var msg_type := str(msg.get("type", ""))
	var payload: Dictionary = msg.get("payload", {}) if typeof(msg.get("payload")) == TYPE_DICTIONARY else {}
	if msg_type == "room.state":
		current_state = payload
		state_updated.emit(current_state)
	elif msg_type == "error":
		error_received.emit(str(payload.get("code", "unknown_error")), str(payload.get("action", "")))


# --- Offline Local Bot Preview ---

func _generate_room_code() -> String:
	var code := ""
	for i in range(4):
		code += ROOM_ALPHABET[randi() % ROOM_ALPHABET.length()]
	return code


func _start_offline_preview_room(display_name: String) -> void:
	disconnect_ws()
	is_offline_preview = true
	_preview_theme_prompt = "Sunlit Conservatory"
	var code := _generate_room_code()
	current_state = {
		"room_code": code,
		"host_player_id": local_player_id,
		"phase": "LOBBY",
		"phase_ends_at_ms": null,
		"pack_id": "starter_conservatory",
		"canvas_id": "demo_conservatory_60",
		"region_count": 86,
		"round_duration_s": 120,
		"theme_prompt": "Sunlit Conservatory",
		"modifiers": [],
		"modifier_state": {"effective_duration_s": 120},
		"add_ghosts": true,
		"players": [
			{
				"player_id": local_player_id,
				"display_name": display_name,
				"connected": true,
				"is_host": true,
				"preload_ready": false,
				"submitted": false,
				"is_spectator": false,
				"is_ghost": false,
			},
			{
				"player_id": "bot_fern",
				"display_name": "Fern Bot",
				"connected": true,
				"is_host": false,
				"preload_ready": true,
				"submitted": false,
				"is_spectator": false,
				"is_ghost": false,
			},
		],
		"active_matchup": null,
		"gallery_entries": [],
		"podium": [],
	}
	state_updated.emit(current_state)


func _apply_preview_configure(config: Dictionary) -> void:
	if str(current_state.get("phase", "")) != "LOBBY":
		error_received.emit("configure_only_allowed_in_lobby", "room.configure")
		return
	if config.has("modifiers"):
		var mods: Array = config["modifiers"]
		if mods.size() > 2:
			error_received.emit("max_2_modifiers_allowed", "room.configure")
			return
		current_state["modifiers"] = mods.duplicate()
	if config.has("round_duration_s"):
		current_state["round_duration_s"] = int(config["round_duration_s"])
	if config.has("pack_id"):
		current_state["pack_id"] = str(config["pack_id"])
	if config.has("canvas_id"):
		current_state["canvas_id"] = str(config["canvas_id"])
	if config.has("region_count"):
		current_state["region_count"] = int(config["region_count"])
	if config.has("add_ghosts"):
		current_state["add_ghosts"] = bool(config["add_ghosts"])

	var mods_list: Array = current_state.get("modifiers", [])
	var mod_state := {}
	mod_state["effective_duration_s"] = 60 if mods_list.has("speed_60s") else int(current_state.get("round_duration_s", 120))
	if mods_list.has("blind_theme"):
		mod_state["theme_redacted"] = true
		current_state["theme_prompt"] = null
	else:
		current_state["theme_prompt"] = _preview_theme_prompt
	if mods_list.has("no_undo"):
		mod_state["no_undo"] = true
	current_state["modifier_state"] = mod_state
	state_updated.emit(current_state)


func _start_preview_round() -> void:
	if current_state.is_empty():
		return
	var mods_list: Array = current_state.get("modifiers", [])
	var mod_state: Dictionary = current_state.get("modifier_state", {}).duplicate()
	if mods_list.has("limited_4_palette"):
		mod_state["allowed_palette"] = DEFAULT_COLORS.duplicate()
	current_state["modifier_state"] = mod_state
	if mods_list.has("blind_theme"):
		current_state["theme_prompt"] = null
	else:
		current_state["theme_prompt"] = _preview_theme_prompt
	current_state["phase"] = "PRELOADING"
	current_state["phase_ends_at_ms"] = Time.get_unix_time_from_system() * 1000.0 + 3000.0
	_preview_phase_timer = 0.0
	state_updated.emit(current_state)


func _preview_enter_countdown() -> void:
	if str(current_state.get("phase", "")) != "PRELOADING":
		return
	current_state["phase"] = "COUNTDOWN"
	current_state["theme_prompt"] = _preview_theme_prompt
	var mod_state: Dictionary = current_state.get("modifier_state", {})
	if mod_state.has("theme_redacted"):
		mod_state["theme_redacted"] = false
	_preview_phase_timer = 1.5
	current_state["phase_ends_at_ms"] = Time.get_unix_time_from_system() * 1000.0 + 1500.0
	state_updated.emit(current_state)


func _preview_enter_coloring() -> void:
	current_state["phase"] = "COLORING"
	var eff := int(current_state.get("modifier_state", {}).get("effective_duration_s", 120))
	_preview_phase_timer = float(eff)
	current_state["phase_ends_at_ms"] = Time.get_unix_time_from_system() * 1000.0 + float(eff) * 1000.0
	state_updated.emit(current_state)


func _preview_receive_submission(submission_state: Dictionary) -> void:
	var region_count := _resolve_preview_region_count()
	current_state["region_count"] = region_count
	var rs: Dictionary = submission_state.get("region_state", {})
	var filled := 0
	for v in rs.values():
		if typeof(v) == TYPE_DICTIONARY and v.get("hex", null) != null:
			filled += 1

	var entries: Array[Dictionary] = []
	if filled * 10 >= region_count:
		entries.append({
			"player_id": local_player_id,
			"display_name": str(current_state["players"][0]["display_name"]),
			"is_ghost": false,
			"submission_state": submission_state,
		})

	entries.append({
		"player_id": "bot_fern",
		"display_name": "Fern Bot",
		"is_ghost": false,
		"submission_state": _make_preview_bot_state(0),
	})

	if bool(current_state.get("add_ghosts", true)) and entries.size() == 2:
		entries.append({
			"player_id": "ghost_1",
			"display_name": "Botanist Ghost I",
			"is_ghost": true,
			"submission_state": _make_preview_bot_state(1),
		})
		entries.append({
			"player_id": "ghost_2",
			"display_name": "Botanist Ghost II",
			"is_ghost": true,
			"submission_state": _make_preview_bot_state(2),
		})

	_preview_entries = entries
	current_state["gallery_entries"] = entries

	if entries.size() < 3:
		current_state["phase"] = "GALLERY_REVEAL"
		current_state["phase_ends_at_ms"] = null
		current_state["active_matchup"] = null
		var gallery_podium: Array[Dictionary] = []
		for idx in range(entries.size()):
			var e: Dictionary = entries[idx]
			gallery_podium.append({
				"rank": idx + 1,
				"player_id": e["player_id"],
				"display_name": e["display_name"],
				"is_ghost": e["is_ghost"],
				"wins": 0.0,
				"vote_margin": 0,
				"votes_for": 0,
				"votes_against": 0,
			})
		current_state["podium"] = gallery_podium
		_preview_phase_timer = 4.0
		state_updated.emit(current_state)
		return

	_preview_matchups.clear()
	_preview_results.clear()
	var seq := 1
	for i in range(entries.size()):
		for j in range(i + 1, entries.size()):
			var pid_i := str(entries[i]["player_id"])
			var pid_j := str(entries[j]["player_id"])
			if pid_i == local_player_id or pid_j == local_player_id:
				var left_filled := int((entries[i]["submission_state"].get("region_state", {}) as Dictionary).size())
				var right_filled := int((entries[j]["submission_state"].get("region_state", {}) as Dictionary).size())
				var bot_votes_left := 2 if left_filled > right_filled else (1 if left_filled == right_filled else 0)
				var bot_votes_right := 2 - bot_votes_left
				var left_pts := 1.0 if bot_votes_left > bot_votes_right else (0.5 if bot_votes_left == bot_votes_right else 0.0)
				var right_pts := 1.0 - left_pts
				_preview_results.append({
					"matchup_id": "m_auto_%d" % seq,
					"left_player_id": pid_i,
					"right_player_id": pid_j,
					"left_votes": bot_votes_left,
					"right_votes": bot_votes_right,
					"left_points": left_pts,
					"right_points": right_pts,
				})
				seq += 1
				continue
			_preview_matchups.append({
				"matchup_id": "m_%d" % seq,
				"left_player_id": pid_i,
				"right_player_id": pid_j,
				"left_state": entries[i]["submission_state"],
				"right_state": entries[j]["submission_state"],
			})
			seq += 1
	_preview_matchup_idx = 0
	_preview_enter_voting_matchup()


func _make_preview_bot_state(offset: int) -> Dictionary:
	var mod_state: Dictionary = current_state.get("modifier_state", {})
	var palette: Array = mod_state.get("allowed_palette", BOTANICAL_PALETTES[offset % BOTANICAL_PALETTES.size()])
	var tex := 0
	var region_count := _resolve_preview_region_count()
	var rs := {}
	for r in range(1, maxi(10, int(ceil(region_count * 0.75))) + 1):
		rs[str(r)] = {
			"hex": palette[(r + offset) % palette.size()],
			"tex": tex,
			"ts": r,
		}
	return {
		"canvas_id": str(current_state.get("canvas_id", "demo_conservatory_60")),
		"mode": "free_expression",
		"region_state": rs,
	}


func _resolve_preview_region_count() -> int:
	var pack_id := str(current_state.get("pack_id", "starter_conservatory"))
	var canvas_id := str(current_state.get("canvas_id", "demo_conservatory_60"))
	var cdir := AssetCache.get_canvas_dir(pack_id, canvas_id)
	var mf := FileAccess.open(cdir + "/meta.json", FileAccess.READ)
	if mf != null:
		var parsed: Variant = JSON.parse_string(mf.get_as_text())
		mf.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			var rc := int(parsed.get("region_count", 0))
			if rc > 0:
				return rc
	return maxi(1, int(current_state.get("region_count", 86)))


func _preview_enter_voting_matchup() -> void:
	if _preview_matchup_idx >= _preview_matchups.size():
		_preview_enter_podium()
		return
	var m := _preview_matchups[_preview_matchup_idx]
	current_state["phase"] = "VOTING"
	_preview_phase_timer = 10.0
	current_state["phase_ends_at_ms"] = Time.get_unix_time_from_system() * 1000.0 + 10000.0
	current_state["active_matchup"] = {
		"matchup_id": m["matchup_id"],
		"index": _preview_matchup_idx,
		"total": _preview_matchups.size(),
		"left_state": m["left_state"],
		"right_state": m["right_state"],
		"votes_cast": 0,
		"eligible_voters": 2,
	}
	state_updated.emit(current_state)


func _preview_cast_vote(matchup_id: String, choice: String) -> void:
	if str(current_state.get("phase", "")) != "VOTING":
		return
	if _preview_matchup_idx < 0 or _preview_matchup_idx >= _preview_matchups.size():
		return
	var m := _preview_matchups[_preview_matchup_idx]
	if str(m["matchup_id"]) != matchup_id:
		return
	var left_votes := 1 if choice == "left" else 0
	var right_votes := 1 if choice == "right" else 0
	# Fern Bot casts an independent vote
	if randi() % 2 == 0:
		left_votes += 1
	else:
		right_votes += 1

	var left_pts := 0.5
	var right_pts := 0.5
	if left_votes > right_votes:
		left_pts = 1.0
		right_pts = 0.0
	elif right_votes > left_votes:
		left_pts = 0.0
		right_pts = 1.0

	_preview_results.append({
		"left_player_id": m["left_player_id"],
		"right_player_id": m["right_player_id"],
		"left_votes": left_votes,
		"right_votes": right_votes,
		"left_points": left_pts,
		"right_points": right_pts,
	})
	_preview_matchup_idx += 1
	_preview_enter_voting_matchup()


func _preview_enter_podium() -> void:
	current_state["phase"] = "PODIUM"
	current_state["phase_ends_at_ms"] = null
	current_state["active_matchup"] = null
	var stats := {}
	for e in _preview_entries:
		stats[e["player_id"]] = {
			"player_id": e["player_id"],
			"display_name": e["display_name"],
			"is_ghost": e["is_ghost"],
			"wins": 0.0,
			"votes_for": 0,
			"votes_against": 0,
			"vote_margin": 0,
		}
	for r in _preview_results:
		var lp := str(r.get("left_player_id", ""))
		var rp := str(r.get("right_player_id", ""))
		if not stats.has(lp) or not stats.has(rp):
			continue
		var l: Dictionary = stats[lp]
		var rt: Dictionary = stats[rp]
		l["wins"] += float(r["left_points"])
		l["votes_for"] += int(r["left_votes"])
		l["votes_against"] += int(r["right_votes"])
		rt["wins"] += float(r["right_points"])
		rt["votes_for"] += int(r["right_votes"])
		rt["votes_against"] += int(r["left_votes"])

	var arr: Array[Dictionary] = []
	for v in stats.values():
		v["vote_margin"] = int(v["votes_for"]) - int(v["votes_against"])
		arr.append(v)
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["wins"]), float(b["wins"])):
			return float(a["wins"]) > float(b["wins"])
		return int(a["vote_margin"]) > int(b["vote_margin"])
	)
	var podium: Array[Dictionary] = []
	for i in range(arr.size()):
		var row := arr[i]
		row["rank"] = i + 1
		podium.append(row)
	current_state["podium"] = podium
	state_updated.emit(current_state)


func _preview_rematch() -> void:
	current_state["phase"] = "LOBBY"
	current_state["phase_ends_at_ms"] = null
	current_state["active_matchup"] = null
	current_state["gallery_entries"] = []
	current_state["podium"] = []
	var mods_list: Array = current_state.get("modifiers", [])
	current_state["theme_prompt"] = null if mods_list.has("blind_theme") else _preview_theme_prompt
	_preview_phase_timer = 0.0
	state_updated.emit(current_state)


func _tick_offline_preview(delta: float) -> void:
	var phase := str(current_state.get("phase", ""))
	if _preview_phase_timer <= 0.0:
		return
	_preview_phase_timer = maxf(0.0, _preview_phase_timer - delta)
	if _preview_phase_timer > 0.0:
		return
	match phase:
		"COUNTDOWN":
			_preview_enter_coloring()
		"COLORING":
			coloring_timeout_collect_requested.emit()
		"VOTING":
			if _preview_matchup_idx < _preview_matchups.size():
				var m := _preview_matchups[_preview_matchup_idx]
				_preview_results.append({
					"left_player_id": m["left_player_id"],
					"right_player_id": m["right_player_id"],
					"left_votes": 0,
					"right_votes": 0,
					"left_points": 0.5,
					"right_points": 0.5,
				})
				_preview_matchup_idx += 1
				_preview_enter_voting_matchup()
		"GALLERY_REVEAL":
			_preview_enter_podium()
