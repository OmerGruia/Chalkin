extends Control

const PartyClientScript := preload("res://scenes/party/party_client.gd")
const MODIFIER_DEFS := [
	{"id": "limited_4_palette", "label": "4-Color Palette"},
	{"id": "speed_60s", "label": "Speed 60s"},
	{"id": "blind_theme", "label": "Blind Theme"},
	{"id": "no_undo", "label": "No Undo"},
]
const DURATION_OPTIONS := [60, 120, 180, 240]

@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _top_bar: HBoxContainer = $Margin/RootVBox/TopBar
@onready var _back_btn: Button = $Margin/RootVBox/TopBar/BackButton
@onready var _title_label: Label = $Margin/RootVBox/TopBar/TitleLabel
@onready var _phase_chip: Label = $Margin/RootVBox/TopBar/PhaseChip

@onready var _entry_panel: PanelContainer = $Margin/RootVBox/EntryPanel
@onready var _local_preview_check: CheckButton = $Margin/RootVBox/EntryPanel/EntryMargin/EntryVBox/LocalPreviewCheck
@onready var _create_room_btn: Button = $Margin/RootVBox/EntryPanel/EntryMargin/EntryVBox/CreateRoomButton
@onready var _join_code_edit: LineEdit = $Margin/RootVBox/EntryPanel/EntryMargin/EntryVBox/JoinRow/JoinCodeEdit
@onready var _join_room_btn: Button = $Margin/RootVBox/EntryPanel/EntryMargin/EntryVBox/JoinRow/JoinRoomButton
@onready var _entry_status_label: Label = $Margin/RootVBox/EntryPanel/EntryMargin/EntryVBox/EntryStatusLabel

@onready var _lobby_panel: PanelContainer = $Margin/RootVBox/LobbyPanel
@onready var _room_code_label: Label = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyHeader/RoomCodeLabel
@onready var _theme_prompt_label: Label = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyHeader/ThemePromptLabel
@onready var _roster_list: VBoxContainer = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyColumns/RosterBox/RosterList
@onready var _canvas_option: OptionButton = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyColumns/ConfigBox/CanvasRow/CanvasOption
@onready var _duration_option: OptionButton = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyColumns/ConfigBox/DurationRow/DurationOption
@onready var _modifiers_grid: GridContainer = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyColumns/ConfigBox/ModifiersGrid
@onready var _add_ghosts_check: CheckButton = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyColumns/ConfigBox/AddGhostsCheck
@onready var _start_round_btn: Button = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/StartRoundButton
@onready var _lobby_status_label: Label = $Margin/RootVBox/LobbyPanel/LobbyMargin/LobbyVBox/LobbyStatusLabel

@onready var _countdown_panel: PanelContainer = $Margin/RootVBox/CountdownPanel
@onready var _countdown_title: Label = $Margin/RootVBox/CountdownPanel/CountdownMargin/CountdownVBox/CountdownTitle
@onready var _countdown_sub: Label = $Margin/RootVBox/CountdownPanel/CountdownMargin/CountdownVBox/CountdownSub

@onready var _coloring_host: Control = $Margin/RootVBox/ColoringHost
@onready var _coloring_viewport: SubViewport = $Margin/RootVBox/ColoringHost/ColoringViewportContainer/ColoringViewport

@onready var _voting_panel: PanelContainer = $Margin/RootVBox/VotingPanel
@onready var _vote_header_label: Label = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/VotingHeader/VoteHeaderLabel
@onready var _vote_timer_label: Label = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/VotingHeader/VoteTimerLabel
@onready var _left_viewport: SubViewport = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/LeftCard/LeftFrame/LeftViewportContainer/LeftViewport
@onready var _left_sprite: Sprite2D = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/LeftCard/LeftFrame/LeftViewportContainer/LeftViewport/LeftSprite
@onready var _pick_left_btn: Button = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/LeftCard/PickLeftButton
@onready var _right_viewport: SubViewport = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/RightCard/RightFrame/RightViewportContainer/RightViewport
@onready var _right_sprite: Sprite2D = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/RightCard/RightFrame/RightViewportContainer/RightViewport/RightSprite
@onready var _pick_right_btn: Button = $Margin/RootVBox/VotingPanel/VotingMargin/VotingVBox/PairHBox/RightCard/PickRightButton

@onready var _podium_panel: PanelContainer = $Margin/RootVBox/PodiumPanel
@onready var _podium_title_label: Label = $Margin/RootVBox/PodiumPanel/PodiumMargin/PodiumVBox/PodiumTitleLabel
@onready var _podium_list: VBoxContainer = $Margin/RootVBox/PodiumPanel/PodiumMargin/PodiumVBox/PodiumScroll/PodiumList
@onready var _play_again_btn: Button = $Margin/RootVBox/PodiumPanel/PodiumMargin/PodiumVBox/PodiumButtons/PlayAgainButton
@onready var _podium_atlas_btn: Button = $Margin/RootVBox/PodiumPanel/PodiumMargin/PodiumVBox/PodiumButtons/PodiumAtlasButton

var _client: Node
var _modifier_checks: Dictionary = {}
var _selected_modifiers: Array[String] = []
var _canvas_choices: Array[Dictionary] = []
var _syncing_ui: bool = false
var _last_phase: String = ""
var _last_matchup_id: String = ""
var _last_coloring_timer_sec: int = -1
var _active_canvas_ctrl: Control = null
var _warning_toast: PanelContainer = null
var _warning_label: Label = null
var _warning_tween: Tween = null

var _fill_shader: Shader
var _paper_grain_tex: Texture2D
var _loaded_canvas_id: String = ""
var _id_map_tex: ImageTexture
var _lineart_tex: ImageTexture
var _lut_meta_tex: ImageTexture
var _canvas_size: Vector2 = Vector2(512, 512)
var _pipeline_version: int = 1


func _ready() -> void:
	_client = PartyClientScript.new()
	add_child(_client)

	_fill_shader = load("res://shaders/canvas_fill.gdshader") as Shader
	_paper_grain_tex = GameState.get_paper_grain_texture()

	_setup_static_controls()
	_connect_signals()
	resized.connect(_on_viewport_resized)
	_on_viewport_resized()
	_apply_theme()
	_show_only_panel(_entry_panel)
	EdgeSwipeBack.attach(
		self,
		_on_back_to_atlas,
		func() -> bool: return _back_btn.visible and not Modal.any_open(self)
	)


func _on_viewport_resized() -> void:
	var insets := UITheme.get_safe_insets(self)
	UITheme.apply_safe_margin(_margin, insets, 24, 20, 24, 20)


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if _client != null:
		if _client.state_updated.is_connected(_on_room_state_updated):
			_client.state_updated.disconnect(_on_room_state_updated)
		if _client.error_received.is_connected(_on_error_received):
			_client.error_received.disconnect(_on_error_received)
		if _client.coloring_timeout_collect_requested.is_connected(_on_coloring_timeout_collect_requested):
			_client.coloring_timeout_collect_requested.disconnect(_on_coloring_timeout_collect_requested)
		_client.disconnect_ws()


func _process(_delta: float) -> void:
	if _client == null or _client.current_state.is_empty():
		return
	var ends_at: Variant = _client.current_state.get("phase_ends_at_ms", null)
	if ends_at == null:
		return
	var now_ms := Time.get_unix_time_from_system() * 1000.0
	var rem_s := maxf(0.0, (float(ends_at) - now_ms) / 1000.0)
	var phase := str(_client.current_state.get("phase", ""))
	if phase == "VOTING":
		_vote_timer_label.text = "%ds" % int(ceil(rem_s))
	elif phase == "COLORING":
		var sec := int(ceil(rem_s))
		if sec != _last_coloring_timer_sec:
			_last_coloring_timer_sec = sec
			var timer_str := "%ds" % sec
			_phase_chip.text = "COLORING · %s" % timer_str
			if _active_canvas_ctrl != null and is_instance_valid(_active_canvas_ctrl):
				var theme_str := str(_client.current_state.get("theme_prompt", ""))
				_active_canvas_ctrl.call("set_party_banner", theme_str, timer_str)
	elif phase == "COUNTDOWN":
		_countdown_sub.text = "Starting in %ds..." % maxi(1, int(ceil(rem_s)))


func _setup_static_controls() -> void:
	_local_preview_check.button_pressed = _client.party_ws_url.strip_edges().is_empty()

	_canvas_option.clear()
	_canvas_choices.clear()
	for pack_id in GameState.get_owned_pack_ids():
		var list := AssetCache.list_atlas_canvases(pack_id)
		for item in list:
			_canvas_choices.append({"pack_id": pack_id, "item": item})
			_canvas_option.add_item(str(item.get("title", item.get("id", "Canvas"))))

	_duration_option.clear()
	for d in DURATION_OPTIONS:
		_duration_option.add_item("%ds" % d)
	_duration_option.select(1) # 120s default

	for child in _modifiers_grid.get_children():
		child.queue_free()
	_modifier_checks.clear()
	for def in MODIFIER_DEFS:
		var chk := CheckButton.new()
		chk.text = str(def["label"])
		var mod_id := str(def["id"])
		chk.toggled.connect(func(pressed: bool): _on_modifier_toggled(mod_id, pressed))
		_modifiers_grid.add_child(chk)
		_modifier_checks[mod_id] = chk


func _connect_signals() -> void:
	GameState.theme_changed.connect(_on_theme_changed)
	_client.state_updated.connect(_on_room_state_updated)
	_client.error_received.connect(_on_error_received)
	_client.coloring_timeout_collect_requested.connect(_on_coloring_timeout_collect_requested)

	_back_btn.pressed.connect(_on_back_to_atlas)
	_podium_atlas_btn.pressed.connect(_on_back_to_atlas)
	_create_room_btn.pressed.connect(_on_create_room_pressed)
	_join_room_btn.pressed.connect(_on_join_room_pressed)

	_canvas_option.item_selected.connect(_on_config_changed)
	_duration_option.item_selected.connect(_on_config_changed)
	_add_ghosts_check.toggled.connect(func(_v: bool): _on_config_changed(0))
	_start_round_btn.pressed.connect(func(): _client.start_round())

	_pick_left_btn.pressed.connect(func(): _cast_vote("left"))
	_pick_right_btn.pressed.connect(func(): _cast_vote("right"))
	_play_again_btn.pressed.connect(func(): _client.rematch())

	_left_viewport.size_changed.connect(func(): _fit_sprite_to_viewport(_left_viewport, _left_sprite))
	_right_viewport.size_changed.connect(func(): _fit_sprite_to_viewport(_right_viewport, _right_sprite))


func create_local_preview_room() -> void:
	_local_preview_check.button_pressed = true
	_client.create_room(GameState.display_name, GameState.get_owned_pack_ids(), true)


func toggle_modifier(mod_id: String, enabled: bool) -> bool:
	if enabled:
		if _selected_modifiers.has(mod_id):
			return true
		if _selected_modifiers.size() >= 2:
			_lobby_status_label.text = "Max 2 House Rules allowed"
			_sync_modifier_checkboxes()
			return false
		_selected_modifiers.append(mod_id)
	else:
		_selected_modifiers.erase(mod_id)
	_sync_modifier_checkboxes()
	_push_lobby_config()
	return true


func get_selected_modifiers() -> Array[String]:
	return _selected_modifiers.duplicate()


func _on_create_room_pressed() -> void:
	_entry_status_label.text = "Creating room..."
	_client.create_room(
		GameState.display_name,
		GameState.get_owned_pack_ids(),
		_local_preview_check.button_pressed
	)


func _on_join_room_pressed() -> void:
	var code := _join_code_edit.text.strip_edges().to_upper()
	if code.length() != 4:
		_entry_status_label.text = "Enter a 4-letter room code"
		return
	_entry_status_label.text = "Joining %s..." % code
	_client.join_room(code, GameState.display_name, GameState.get_owned_pack_ids())


func _on_modifier_toggled(mod_id: String, pressed: bool) -> void:
	if _syncing_ui:
		return
	toggle_modifier(mod_id, pressed)


func _sync_modifier_checkboxes() -> void:
	var prev_sync := _syncing_ui
	_syncing_ui = true
	var at_cap := _selected_modifiers.size() >= 2
	for mod_id in _modifier_checks.keys():
		var chk: CheckButton = _modifier_checks[mod_id]
		var is_on := _selected_modifiers.has(mod_id)
		chk.button_pressed = is_on
		chk.disabled = (at_cap and not is_on)
	_syncing_ui = prev_sync


func _on_config_changed(_idx: int) -> void:
	if _syncing_ui:
		return
	_push_lobby_config()


func _push_lobby_config() -> void:
	if _client.current_state.is_empty():
		return
	var cfg := {
		"modifiers": _selected_modifiers.duplicate(),
		"round_duration_s": DURATION_OPTIONS[clampi(_duration_option.selected, 0, DURATION_OPTIONS.size() - 1)],
		"add_ghosts": _add_ghosts_check.button_pressed,
	}
	if _canvas_option.selected >= 0 and _canvas_option.selected < _canvas_choices.size():
		var choice: Dictionary = _canvas_choices[_canvas_option.selected]
		var item: Dictionary = choice["item"]
		cfg["pack_id"] = str(choice["pack_id"])
		cfg["canvas_id"] = str(item.get("id", "demo_conservatory_60"))
		var rc := int(item.get("region_count", 60))
		if rc > 0:
			cfg["region_count"] = rc
	_client.configure_room(cfg)


func _on_error_received(code: String, _action: String) -> void:
	_entry_status_label.text = "Error: " + code
	_lobby_status_label.text = "Error: " + code


func _on_coloring_timeout_collect_requested() -> void:
	if _active_canvas_ctrl != null and is_instance_valid(_active_canvas_ctrl):
		var payload: Dictionary = _active_canvas_ctrl.call("get_party_submission_payload")
		_client.send_submission(payload)
	else:
		_client.send_submission({"region_state": {}})


func _on_room_state_updated(state: Dictionary) -> void:
	var prev_phase := _last_phase
	var phase := str(state.get("phase", "LOBBY"))
	_last_phase = phase
	_phase_chip.text = phase
	_top_bar.visible = (phase != "COLORING")

	match phase:
		"LOBBY":
			_teardown_coloring_canvas()
			_show_only_panel(_lobby_panel)
			_render_lobby(state)
		"PRELOADING":
			_show_only_panel(_countdown_panel)
			_countdown_title.text = "Preloading Canvas..."
			var tp: Variant = state.get("theme_prompt", null)
			_countdown_sub.text = "Theme: Hidden until Countdown" if tp == null else "Theme: " + str(tp)
			if prev_phase != "PRELOADING":
				_client.send_preload_ready()
		"COUNTDOWN":
			_show_only_panel(_countdown_panel)
			var theme_str := str(state.get("theme_prompt", ""))
			_countdown_title.text = "Theme: " + theme_str if not theme_str.is_empty() else "Get Ready!"
			_countdown_sub.text = "Starting..."
		"COLORING":
			_show_only_panel(_coloring_host)
			if prev_phase != "COLORING":
				_last_coloring_timer_sec = -1
				_mount_coloring_canvas(state)
		"SUBMITTING":
			_show_only_panel(_countdown_panel)
			_countdown_title.text = "Submitting Artworks..."
			_countdown_sub.text = "Preparing gallery..."
			if prev_phase == "COLORING" and _active_canvas_ctrl != null:
				var payload: Dictionary = _active_canvas_ctrl.call("get_party_submission_payload")
				_client.send_submission(payload)
		"VOTING":
			_teardown_coloring_canvas()
			_show_only_panel(_voting_panel)
			_render_voting(state)
		"GALLERY_REVEAL":
			_teardown_coloring_canvas()
			_show_only_panel(_podium_panel)
			_render_gallery_or_podium(state, true)
		"PODIUM":
			_teardown_coloring_canvas()
			_show_only_panel(_podium_panel)
			_render_gallery_or_podium(state, false)


func _render_lobby(state: Dictionary) -> void:
	var is_host: bool = str(state.get("host_player_id", "")) == str(_client.local_player_id)
	_room_code_label.text = "ROOM CODE: %s" % str(state.get("room_code", "----"))
	var tp: Variant = state.get("theme_prompt", null)
	_theme_prompt_label.text = "Theme: [Blind Theme]" if tp == null else "Theme: %s" % str(tp)

	_syncing_ui = true
	_selected_modifiers.clear()
	for m in state.get("modifiers", []):
		_selected_modifiers.append(str(m))
	_sync_modifier_checkboxes()
	_add_ghosts_check.button_pressed = bool(state.get("add_ghosts", false))
	var target_canvas_id := str(state.get("canvas_id", ""))
	if not target_canvas_id.is_empty():
		for i in range(_canvas_choices.size()):
			var item: Dictionary = _canvas_choices[i]["item"]
			if str(item.get("id", "")) == target_canvas_id:
				_canvas_option.select(i)
				break

	var dur := int(state.get("round_duration_s", 120))
	var dur_idx := DURATION_OPTIONS.find(dur)
	if dur_idx >= 0:
		_duration_option.select(dur_idx)

	_canvas_option.disabled = not is_host
	_duration_option.disabled = not is_host
	_add_ghosts_check.disabled = not is_host
	_start_round_btn.disabled = not is_host
	if not is_host:
		for chk in _modifier_checks.values():
			(chk as CheckButton).disabled = true
	_syncing_ui = false

	for child in _roster_list.get_children():
		child.queue_free()
	var tokens := GameState.get_tokens()
	for p in state.get("players", []):
		var lbl := Label.new()
		var tag := " (Host)" if bool(p.get("is_host", false)) else ""
		var conn := "" if bool(p.get("connected", true)) else " [Offline]"
		lbl.text = "• %s%s%s" % [str(p.get("display_name", "Botanist")), tag, conn]
		lbl.add_theme_color_override("font_color", tokens["text"])
		_roster_list.add_child(lbl)


func _mount_coloring_canvas(state: Dictionary) -> void:
	_teardown_coloring_canvas()
	var pack_id := str(state.get("pack_id", "starter_conservatory"))
	var canvas_id := str(state.get("canvas_id", "demo_conservatory_60"))
	GameState.selected_canvas_dir = AssetCache.get_canvas_dir(pack_id, canvas_id)

	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	if canvas_scene == null:
		return
	var inst := canvas_scene.instantiate() as Control
	inst.set("party_mode", true)
	var mods: Array[String] = []
	for m in state.get("modifiers", []):
		mods.append(str(m))
	inst.set("party_modifiers", mods)
	inst.set("party_modifier_state", state.get("modifier_state", {}))
	inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	inst.connect("party_back_requested", _on_back_to_atlas)
	inst.connect("party_submit_requested", _on_canvas_submit_requested)
	_coloring_viewport.add_child(inst)
	_active_canvas_ctrl = inst
	var theme_str := str(state.get("theme_prompt", ""))
	inst.call("set_party_banner", theme_str, "")


func _on_canvas_submit_requested(payload: Dictionary) -> void:
	var region_count := maxi(1, int(_client.current_state.get("region_count", 86)))
	var rs: Dictionary = payload.get("region_state", {})
	var filled := 0
	for v in rs.values():
		if typeof(v) == TYPE_DICTIONARY and v.get("hex", null) != null:
			filled += 1
	var min_req := maxi(1, ceili(float(region_count) * 0.1))
	if filled < min_req:
		_show_party_warning("Paint at least 10%% of regions before submitting (%d / %d)" % [filled, min_req])
		return
	_client.send_submission(payload)


func _show_party_warning(msg: String) -> void:
	var tokens := GameState.get_tokens()
	if _warning_toast == null:
		_warning_toast = PanelContainer.new()
		_warning_toast.anchor_left = 0.5
		_warning_toast.anchor_right = 0.5
		_warning_toast.anchor_top = 0.0
		_warning_toast.anchor_bottom = 0.0
		_warning_toast.offset_left = -220.0
		_warning_toast.offset_right = 220.0
		_warning_toast.offset_top = 82.0
		_warning_toast.offset_bottom = 122.0
		_warning_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 16)
		m.add_theme_constant_override("margin_right", 16)
		m.add_theme_constant_override("margin_top", 8)
		m.add_theme_constant_override("margin_bottom", 8)
		_warning_toast.add_child(m)
		_warning_label = Label.new()
		_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_warning_label.add_theme_font_size_override("font_size", 14)
		m.add_child(_warning_label)
		_coloring_host.add_child(_warning_toast)
	_warning_toast.add_theme_stylebox_override("panel", UITheme.make_frosted_pill(tokens, 20))
	_warning_label.add_theme_color_override("font_color", tokens["accent"])
	_warning_label.text = msg
	_warning_toast.visible = true
	_warning_toast.modulate.a = 1.0
	if _warning_tween != null and _warning_tween.is_valid():
		_warning_tween.kill()
	_warning_tween = create_tween()
	_warning_tween.tween_interval(2.0)
	_warning_tween.tween_property(_warning_toast, "modulate:a", 0.0, 0.35)
	_warning_tween.tween_callback(func():
		if is_instance_valid(_warning_toast):
			_warning_toast.visible = false
	)


func _teardown_coloring_canvas() -> void:
	if _warning_tween != null and _warning_tween.is_valid():
		_warning_tween.kill()
	if _warning_toast != null and is_instance_valid(_warning_toast):
		_warning_toast.visible = false
	if _active_canvas_ctrl != null and is_instance_valid(_active_canvas_ctrl):
		_active_canvas_ctrl.queue_free()
		_active_canvas_ctrl = null


func _render_voting(state: Dictionary) -> void:
	var matchup: Variant = state.get("active_matchup", null)
	if typeof(matchup) != TYPE_DICTIONARY:
		return
	var m: Dictionary = matchup
	var mid := str(m.get("matchup_id", ""))
	var idx := int(m.get("index", 0)) + 1
	var total := int(m.get("total", 1))
	_vote_header_label.text = "Pairwise Voting · Matchup %d / %d" % [idx, total]

	_ensure_canvas_textures_loaded(str(state.get("pack_id", "starter_conservatory")), str(state.get("canvas_id", "demo_conservatory_60")))
	if mid != _last_matchup_id:
		_last_matchup_id = mid
		_pick_left_btn.disabled = false
		_pick_right_btn.disabled = false
		_render_submission_to_sprite(_left_viewport, _left_sprite, m.get("left_state", {}))
		_render_submission_to_sprite(_right_viewport, _right_sprite, m.get("right_state", {}))


func _cast_vote(choice: String) -> void:
	if _last_matchup_id.is_empty():
		return
	_pick_left_btn.disabled = true
	_pick_right_btn.disabled = true
	_client.cast_vote(_last_matchup_id, choice)


func _render_gallery_or_podium(state: Dictionary, is_gallery: bool) -> void:
	var is_host: bool = str(state.get("host_player_id", "")) == str(_client.local_player_id)
	_play_again_btn.disabled = not is_host
	_podium_title_label.text = "Gallery Showcase (Fewer than 3 Entries)" if is_gallery else "Party Podium"

	for child in _podium_list.get_children():
		child.queue_free()

	var tokens := GameState.get_tokens()
	var rows: Array = state.get("podium", [])
	for row in rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(44, 28)
		rank_lbl.text = "#%d" % int(row.get("rank", 1))
		rank_lbl.add_theme_color_override("font_color", tokens["accent"])

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ghost_tag := " (Ghost)" if bool(row.get("is_ghost", false)) else ""
		name_lbl.text = str(row.get("display_name", "Botanist")) + ghost_tag
		name_lbl.add_theme_color_override("font_color", tokens["text"])

		var score_lbl := Label.new()
		if is_gallery:
			score_lbl.text = "Showcased"
		else:
			score_lbl.text = "%.1f wins · margin %+d" % [float(row.get("wins", 0.0)), int(row.get("vote_margin", 0))]
		score_lbl.add_theme_color_override("font_color", tokens["text_muted"])

		hbox.add_child(rank_lbl)
		hbox.add_child(name_lbl)
		hbox.add_child(score_lbl)
		_podium_list.add_child(hbox)


func _ensure_canvas_textures_loaded(pack_id: String, canvas_id: String) -> void:
	if _loaded_canvas_id == canvas_id and _id_map_tex != null:
		return
	var canvas_dir := AssetCache.get_canvas_dir(pack_id, canvas_id)
	var meta_f := FileAccess.open(canvas_dir + "/meta.json", FileAccess.READ)
	var regions: Array = []
	if meta_f != null:
		var parsed: Variant = JSON.parse_string(meta_f.get_as_text())
		meta_f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			_canvas_size = Vector2(float(parsed.get("width", 512)), float(parsed.get("height", 512)))
			_pipeline_version = int(parsed.get("pipeline_version", 1))
			regions = parsed.get("regions", [])

	var id_img := _load_png(canvas_dir + "/id_map.png")
	var line_img := _load_png(canvas_dir + "/lineart.png")
	if id_img == null or line_img == null:
		return
	line_img.generate_mipmaps()
	_id_map_tex = ImageTexture.create_from_image(id_img)
	_lineart_tex = ImageTexture.create_from_image(line_img)

	var lut_meta_img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	lut_meta_img.fill(Color(0, 0, 0, 1))
	for r in regions:
		var rid := int(r.get("id", 0))
		if rid < 0 or rid >= 65536:
			continue
		var target_idx := int(r.get("target_palette_idx", 1))
		var luma_byte := int(round(clampf(float(r.get("canonical_luma", 0.5)), 0.0, 1.0) * 255.0))
		lut_meta_img.set_pixel(rid & 0xFF, rid >> 8, Color.from_rgba8(target_idx, luma_byte, 0, 255))
	_lut_meta_tex = ImageTexture.create_from_image(lut_meta_img)
	_loaded_canvas_id = canvas_id


func _load_png(path: String) -> Image:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			var tex_img := (res as Texture2D).get_image()
			if tex_img != null and not tex_img.is_empty():
				if tex_img.is_compressed():
					tex_img.decompress()
				if tex_img.get_format() != Image.FORMAT_RGBA8:
					tex_img.convert(Image.FORMAT_RGBA8)
				return tex_img
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK or img.is_empty():
		return null
	return img


func _fit_sprite_to_viewport(viewport: SubViewport, sprite: Sprite2D) -> void:
	if sprite == null or _canvas_size.x <= 0.0 or _canvas_size.y <= 0.0:
		return
	var vp_size := Vector2(viewport.size)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var s := minf(vp_size.x / _canvas_size.x, vp_size.y / _canvas_size.y)
	sprite.scale = Vector2(s, s)
	sprite.position = (vp_size - _canvas_size * s) * 0.5
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _render_submission_to_sprite(viewport: SubViewport, sprite: Sprite2D, state_json: Dictionary) -> void:
	if _id_map_tex == null or _lineart_tex == null or _lut_meta_tex == null or _fill_shader == null:
		return
	var lut_color_img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	lut_color_img.fill(Color(0, 0, 0, 0))
	var region_state: Dictionary = state_json.get("region_state", {})
	for k in region_state.keys():
		var rid := int(k)
		if rid < 1 or rid > 65535:
			continue
		var entry: Variant = region_state[k]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var hex_val: Variant = entry.get("hex", null)
		if hex_val == null:
			continue
		var col := Color.from_string(str(hex_val), Color.WHITE)
		var tex_id := clampi(int(entry.get("tex", 0)), 0, 3)
		lut_color_img.set_pixel(rid & 0xFF, rid >> 8, Color(col.r, col.g, col.b, float(tex_id + 1) / 255.0))

	var lut_color_tex := ImageTexture.create_from_image(lut_color_img)
	var mat := ShaderMaterial.new()
	mat.shader = _fill_shader
	mat.set_shader_parameter("id_map_tex", _id_map_tex)
	mat.set_shader_parameter("lineart_tex", _lineart_tex)
	mat.set_shader_parameter("lut_color_tex", lut_color_tex)
	mat.set_shader_parameter("lut_meta_tex", _lut_meta_tex)
	mat.set_shader_parameter("paper_grain_tex", _paper_grain_tex)
	mat.set_shader_parameter("is_base_layer", true)
	mat.set_shader_parameter("soft_lineart", _pipeline_version >= 2)
	mat.set_shader_parameter("paper_base_rgb", GameState.get_paper_base_rgb())
	mat.set_shader_parameter("reduced_motion", true)
	mat.set_shader_parameter("highlighted_palette_idx", -1)
	mat.set_shader_parameter("hovered_region_id", 0)

	sprite.texture = _id_map_tex
	sprite.centered = false
	sprite.material = mat
	_fit_sprite_to_viewport(viewport, sprite)



func _show_only_panel(target: Control) -> void:
	for p in [_entry_panel, _lobby_panel, _countdown_panel, _coloring_host, _voting_panel, _podium_panel]:
		p.visible = (p == target)


func _on_back_to_atlas() -> void:
	_teardown_coloring_canvas()
	_client.disconnect_ws()
	TransitionManager.transition_to_scene("res://scenes/main.tscn")


func _on_theme_changed(_is_night: bool) -> void:
	_apply_theme()


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	_bg_rect.color = tokens["bg"]
	UITheme.apply_serif_title(_title_label, 28)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_phase_chip.add_theme_color_override("font_color", tokens["accent"])
	_entry_status_label.add_theme_color_override("font_color", tokens["text_muted"])
	_room_code_label.add_theme_color_override("font_color", tokens["accent"])
	_theme_prompt_label.add_theme_color_override("font_color", tokens["text"])
	_lobby_status_label.add_theme_color_override("font_color", tokens["text_muted"])
	_countdown_title.add_theme_color_override("font_color", tokens["text"])
	_countdown_sub.add_theme_color_override("font_color", tokens["text_muted"])
	_vote_header_label.add_theme_color_override("font_color", tokens["text"])
	_vote_timer_label.add_theme_color_override("font_color", tokens["accent"])
	UITheme.apply_serif_title(_podium_title_label, 24)
	_podium_title_label.add_theme_color_override("font_color", tokens["text"])

	for panel in [_entry_panel, _lobby_panel, _countdown_panel, _voting_panel, _podium_panel]:
		panel.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))

	_back_btn.text = "Atlas"
	UITheme.apply_pill_button(_back_btn, tokens, false, 18)
	UITheme.set_button_icon(_back_btn, "back", tokens, false, false)
	UITheme.apply_pill_button(_create_room_btn, tokens, true, 18)
	UITheme.apply_pill_button(_join_room_btn, tokens, false, 18)
	UITheme.apply_pill_button(_start_round_btn, tokens, true, 18)
	UITheme.apply_pill_button(_pick_left_btn, tokens, true, 18)
	UITheme.apply_pill_button(_pick_right_btn, tokens, true, 18)
	UITheme.apply_pill_button(_play_again_btn, tokens, true, 18)
	UITheme.apply_pill_button(_podium_atlas_btn, tokens, false, 18)

	for chk in [_local_preview_check, _add_ghosts_check]:
		chk.add_theme_color_override("font_color", tokens["text"])
	for chk in _modifier_checks.values():
		(chk as CheckButton).add_theme_color_override("font_color", tokens["text"])
