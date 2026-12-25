extends Control

const ANTI_SPAM_LOCK_SEC := 0.85

@onready var _bg_rect: ColorRect = $Background
@onready var _margin: MarginContainer = $Margin
@onready var _back_btn: Button = $Margin/RootVBox/TopBar/BackButton
@onready var _title_label: Label = $Margin/RootVBox/TopBar/TitleLabel
@onready var _stamps_label: Label = $Margin/RootVBox/TopBar/StampsLabel

@onready var _theme_card: PanelContainer = $Margin/RootVBox/ThemeCard
@onready var _date_label: Label = $Margin/RootVBox/ThemeCard/ThemeMargin/ThemeHBox/ThemeVBox/DateLabel
@onready var _prompt_label: Label = $Margin/RootVBox/ThemeCard/ThemeMargin/ThemeHBox/ThemeVBox/PromptLabel
@onready var _status_label: Label = $Margin/RootVBox/ThemeCard/ThemeMargin/ThemeHBox/ThemeVBox/StatusLabel
@onready var _enter_btn: Button = $Margin/RootVBox/ThemeCard/ThemeMargin/ThemeHBox/EnterBattleButton

@onready var _vote_tab_btn: Button = $Margin/RootVBox/TabBar/VoteTabButton
@onready var _results_tab_btn: Button = $Margin/RootVBox/TabBar/ResultsTabButton
@onready var _streak_label: Label = $Margin/RootVBox/TabBar/StreakLabel

@onready var _vote_arena_panel: VBoxContainer = $Margin/RootVBox/VoteArenaPanel
@onready var _vote_progress_label: Label = $Margin/RootVBox/VoteArenaPanel/ProgressHBox/VoteProgressLabel
@onready var _vote_progress_bar: ProgressBar = $Margin/RootVBox/VoteArenaPanel/ProgressHBox/VoteProgressBar
@onready var _arena_status_label: Label = $Margin/RootVBox/VoteArenaPanel/ProgressHBox/ArenaStatusLabel

@onready var _left_frame: PanelContainer = $Margin/RootVBox/VoteArenaPanel/PairHBox/LeftCard/LeftFrame
@onready var _left_viewport: SubViewport = $Margin/RootVBox/VoteArenaPanel/PairHBox/LeftCard/LeftFrame/LeftViewportContainer/LeftViewport
@onready var _left_sprite: Sprite2D = $Margin/RootVBox/VoteArenaPanel/PairHBox/LeftCard/LeftFrame/LeftViewportContainer/LeftViewport/LeftSprite
@onready var _pick_left_btn: Button = $Margin/RootVBox/VoteArenaPanel/PairHBox/LeftCard/PickLeftButton

@onready var _right_frame: PanelContainer = $Margin/RootVBox/VoteArenaPanel/PairHBox/RightCard/RightFrame
@onready var _right_viewport: SubViewport = $Margin/RootVBox/VoteArenaPanel/PairHBox/RightCard/RightFrame/RightViewportContainer/RightViewport
@onready var _right_sprite: Sprite2D = $Margin/RootVBox/VoteArenaPanel/PairHBox/RightCard/RightFrame/RightViewportContainer/RightViewport/RightSprite
@onready var _pick_right_btn: Button = $Margin/RootVBox/VoteArenaPanel/PairHBox/RightCard/PickRightButton

@onready var _results_panel: VBoxContainer = $Margin/RootVBox/ResultsPanel
@onready var _results_list: VBoxContainer = $Margin/RootVBox/ResultsPanel/ResultsScroll/ResultsList

var _battle_date: String = ""
var _canvas_dir: String = "res://assets/mock_canvases/demo_conservatory_60"
var _canvas_id: String = "demo_conservatory_60"
var _theme_prompt: String = ""
var _current_ticket_id: String = ""
var _lock_remaining: float = 0.0
var _is_casting: bool = false
var _leaderboard_req_seq: int = 0
var _pending_feedback: String = ""

var _id_map_tex: ImageTexture
var _lineart_tex: ImageTexture
var _lut_meta_tex: ImageTexture
var _paper_grain_tex: Texture2D
var _canvas_size: Vector2 = Vector2(512, 512)
var _pipeline_version: int = 1
var _fill_shader: Shader


func _ready() -> void:
	_back_btn.pressed.connect(_on_back_pressed)
	_enter_btn.pressed.connect(_on_enter_battle_pressed)
	_vote_tab_btn.pressed.connect(_show_vote_tab)
	_results_tab_btn.pressed.connect(_show_results_tab)
	_pick_left_btn.pressed.connect(_on_pick_left)
	_pick_right_btn.pressed.connect(_on_pick_right)
	_left_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_right_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_left_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_right_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_left_frame.gui_input.connect(func(ev: InputEvent): _on_frame_gui_input(ev, true))
	_right_frame.gui_input.connect(func(ev: InputEvent): _on_frame_gui_input(ev, false))

	GameState.theme_changed.connect(_on_theme_changed)
	NetworkClient.stamps_updated.connect(_on_stamps_updated)
	resized.connect(_on_viewport_resized)
	_left_viewport.size_changed.connect(_on_left_viewport_resized)
	_right_viewport.size_changed.connect(_on_right_viewport_resized)

	_fill_shader = load("res://shaders/canvas_fill.gdshader") as Shader
	_paper_grain_tex = GameState.get_paper_grain_texture()
	_on_viewport_resized()
	_apply_theme()
	_refresh_stamps()
	_load_daily_battle()
	EdgeSwipeBack.attach(
		self,
		_on_back_pressed,
		func() -> bool: return not Modal.any_open(self)
	)


func _exit_tree() -> void:
	if GameState.theme_changed.is_connected(_on_theme_changed):
		GameState.theme_changed.disconnect(_on_theme_changed)
	if NetworkClient.stamps_updated.is_connected(_on_stamps_updated):
		NetworkClient.stamps_updated.disconnect(_on_stamps_updated)


func _on_viewport_resized() -> void:
	var insets := UITheme.get_safe_insets(self)
	UITheme.apply_safe_margin(_margin, insets, 28, 22, 28, 22)


func _process(delta: float) -> void:
	if _lock_remaining > 0.0:
		_lock_remaining = maxf(0.0, _lock_remaining - delta)
		if _lock_remaining <= 0.0 and not _current_ticket_id.is_empty() and not _is_casting:
			_pick_left_btn.disabled = false
			_pick_right_btn.disabled = false
			if _pending_feedback.is_empty():
				_arena_status_label.text = "Ready to vote"
			else:
				_arena_status_label.text = _pending_feedback + " · Ready to vote"
				_pending_feedback = ""


func _load_daily_battle() -> void:
	_status_label.text = "Syncing Daily Battle..."
	var res: Dictionary = await NetworkClient.fetch_daily_battle()
	if not is_inside_tree():
		return
	if not res.get("ok", false):
		_prompt_label.text = "Unable to load Daily Battle"
		_status_label.text = str(res.get("error", "Unknown error"))
		return

	var battle: Dictionary = res.get("battle", {})
	_battle_date = str(battle.get("battle_date", ""))
	_canvas_id = str(battle.get("canvas_id", "demo_conservatory_60"))
	_theme_prompt = str(battle.get("theme_prompt", ""))
	_canvas_dir = str(res.get("canvas_dir", "res://assets/mock_canvases/demo_conservatory_60"))

	_date_label.text = "DAILY BATTLE · %s" % _battle_date
	_prompt_label.text = _theme_prompt
	var has_sub := bool(res.get("has_submitted", false))
	_enter_btn.text = "Edit Daily Entry" if has_sub else "Enter Daily Battle"
	_status_label.text = "Entry submitted ✓" if has_sub else "Paint >= 50% in Free Expression to enter"

	var votes_cast := int(res.get("votes_cast", 0))
	var target_votes := maxi(1, int(res.get("target_votes", 5)))
	_update_vote_progress(votes_cast, target_votes, bool(res.get("reward_claimed", false)))
	_streak_label.text = "Pressed Flower Streak: %d/3 days" % int(res.get("streak_days", 1))

	_prepare_canvas_textures(_canvas_dir)
	await _load_next_pair()


func _prepare_canvas_textures(canvas_dir: String) -> void:
	var meta_file := FileAccess.open(canvas_dir + "/meta.json", FileAccess.READ)
	var regions: Array = []
	if meta_file != null:
		var parsed: Variant = JSON.parse_string(meta_file.get_as_text())
		meta_file.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			_canvas_size = Vector2(float(parsed.get("width", 512)), float(parsed.get("height", 512)))
			_pipeline_version = int(parsed.get("pipeline_version", 1))
			regions = parsed.get("regions", [])

	var lineart_img := _load_png_image(canvas_dir + "/lineart.png")
	if lineart_img != null:
		lineart_img.generate_mipmaps()
		_lineart_tex = ImageTexture.create_from_image(lineart_img)

	var id_img := _load_png_image(canvas_dir + "/id_map.png")
	if id_img != null:
		_id_map_tex = ImageTexture.create_from_image(id_img)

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


func _load_next_pair() -> void:
	_current_ticket_id = ""
	_pick_left_btn.disabled = true
	_pick_right_btn.disabled = true
	if _pending_feedback.is_empty():
		_arena_status_label.text = "Loading pair..."

	var pair_res: Dictionary = await NetworkClient.fetch_vote_pair(_battle_date)
	if not is_inside_tree():
		return
	if not pair_res.get("ok", false):
		_arena_status_label.text = str(pair_res.get("error", "No pairs available"))
		return

	_current_ticket_id = str(pair_res.get("ticket_id", ""))
	_render_submission_to_sprite(_left_viewport, _left_sprite, pair_res.get("left_state", {}))
	_render_submission_to_sprite(_right_viewport, _right_sprite, pair_res.get("right_state", {}))

	_lock_remaining = ANTI_SPAM_LOCK_SEC
	if _pending_feedback.is_empty():
		_arena_status_label.text = "Inspecting artworks..."
	else:
		_arena_status_label.text = _pending_feedback


func _on_left_viewport_resized() -> void:
	_fit_sprite_to_viewport(_left_viewport, _left_sprite)


func _on_right_viewport_resized() -> void:
	_fit_sprite_to_viewport(_right_viewport, _right_sprite)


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


func _on_pick_left() -> void:
	await _submit_vote("left")


func _on_pick_right() -> void:
	await _submit_vote("right")


func _submit_vote(choice: String) -> void:
	if _is_casting or _current_ticket_id.is_empty() or _lock_remaining > 0.0:
		return
	_is_casting = true
	_pick_left_btn.disabled = true
	_pick_right_btn.disabled = true
	_arena_status_label.text = "Recording vote..."

	var res: Dictionary = await NetworkClient.cast_vote(_current_ticket_id, choice)
	if not is_inside_tree():
		return
	_is_casting = false

	if not res.get("accepted", false):
		_pending_feedback = "Vote skipped: " + str(res.get("reason", "error"))
	else:
		var votes_cast := int(res.get("votes_cast", 0))
		var target_votes := maxi(1, int(res.get("target_votes", 5)))
		_update_vote_progress(votes_cast, target_votes, bool(res.get("reward_claimed", false)))
		var awarded := int(res.get("stamps_awarded", 0))
		if awarded > 0:
			_pending_feedback = "+%d Palette Stamp earned!" % awarded
		else:
			_pending_feedback = "Vote recorded!"
	_arena_status_label.text = _pending_feedback
	_refresh_stamps()
	await _load_next_pair()


func _update_vote_progress(votes_cast: int, target_votes: int, reward_claimed: bool) -> void:
	_vote_progress_bar.max_value = float(target_votes)
	_vote_progress_bar.value = float(mini(votes_cast, target_votes))
	var suffix := " · +1 Stamp Claimed ✓" if reward_claimed else ""
	_vote_progress_label.text = "Daily Votes: %d / %d%s" % [votes_cast, target_votes, suffix]


func _on_frame_gui_input(event: InputEvent, is_left: bool) -> void:
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		tapped = st.pressed
	if not tapped:
		return
	if is_left and not _pick_left_btn.disabled:
		_on_pick_left()
	elif not is_left and not _pick_right_btn.disabled:
		_on_pick_right()


func _show_vote_tab() -> void:
	_vote_arena_panel.visible = true
	_results_panel.visible = false
	_apply_theme()


func _show_results_tab() -> void:
	_vote_arena_panel.visible = false
	_results_panel.visible = true
	_apply_theme()
	await _load_leaderboard()


func _load_leaderboard() -> void:
	_leaderboard_req_seq += 1
	var req_id := _leaderboard_req_seq
	for child in _results_list.get_children():
		child.queue_free()

	var res: Dictionary = await NetworkClient.fetch_daily_leaderboard(_battle_date)
	if not is_inside_tree() or req_id != _leaderboard_req_seq:
		return
	for child in _results_list.get_children():
		child.queue_free()
	if not res.get("ok", false):
		var err_lbl := Label.new()
		err_lbl.text = str(res.get("error", "Leaderboard unavailable"))
		_results_list.add_child(err_lbl)
		return

	var entries: Array = res.get("entries", [])
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Results unlock when today's battle closes at 00:00 UTC."
		_results_list.add_child(empty_lbl)
		return

	var tokens := GameState.get_tokens()
	for row in entries:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(48, 28)
		rank_lbl.text = "#%d" % int(row.get("rank", 0))
		rank_lbl.add_theme_color_override("font_color", tokens["accent"])

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = str(row.get("display_name", "Botanist"))
		name_lbl.add_theme_color_override("font_color", tokens["text"])

		var stats_lbl := Label.new()
		stats_lbl.text = "Elo %.0f · %dW / %dM" % [
			float(row.get("elo_rating", 1200.0)),
			int(row.get("wins", 0)),
			int(row.get("matches_played", 0)),
		]
		stats_lbl.add_theme_color_override("font_color", tokens["text_muted"])

		hbox.add_child(rank_lbl)
		hbox.add_child(name_lbl)
		hbox.add_child(stats_lbl)
		_results_list.add_child(hbox)


func _on_enter_battle_pressed() -> void:
	GameState.active_daily_mode = true
	GameState.active_daily_date = _battle_date
	GameState.active_daily_theme = _theme_prompt
	GameState.active_daily_canvas_id = _canvas_id
	GameState.selected_canvas_dir = _canvas_dir
	TransitionManager.transition_to_scene("res://scenes/canvas/canvas_view.tscn")


func _on_back_pressed() -> void:
	GameState.active_daily_mode = false
	TransitionManager.transition_to_scene("res://scenes/main.tscn")


func _on_theme_changed(_is_night: bool) -> void:
	_apply_theme()


func _on_stamps_updated(_total: int) -> void:
	_refresh_stamps()


func _refresh_stamps() -> void:
	_stamps_label.text = "Palette Stamps: %d" % GameState.palette_stamps


func _apply_theme() -> void:
	var tokens := GameState.get_tokens()
	UITheme.apply_global_theme(self, tokens)
	_bg_rect.color = tokens["bg"]
	UITheme.apply_serif_title(_title_label, 28)
	_title_label.add_theme_color_override("font_color", tokens["text"])
	_stamps_label.add_theme_color_override("font_color", tokens["accent"])
	_date_label.add_theme_color_override("font_color", tokens["accent"])
	UITheme.apply_serif_title(_prompt_label, 22)
	_prompt_label.add_theme_color_override("font_color", tokens["text"])
	_status_label.add_theme_color_override("font_color", tokens["text_muted"])
	_streak_label.add_theme_color_override("font_color", tokens["text_muted"])
	_vote_progress_label.add_theme_color_override("font_color", tokens["text"])
	_arena_status_label.add_theme_color_override("font_color", tokens["text_muted"])

	_theme_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	_left_frame.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))
	_right_frame.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 16))

	UITheme.apply_pill_button(_back_btn, tokens, false, 18)
	UITheme.set_button_icon(_back_btn, "back", tokens, false, false)
	UITheme.apply_pill_button(_enter_btn, tokens, true, 20)
	UITheme.apply_pill_button(_vote_tab_btn, tokens, _vote_arena_panel.visible, 18)
	UITheme.apply_pill_button(_results_tab_btn, tokens, _results_panel.visible, 18)
	UITheme.apply_pill_button(_pick_left_btn, tokens, true, 22)
	UITheme.apply_pill_button(_pick_right_btn, tokens, true, 22)


func _load_png_image(res_path: String) -> Image:
	if res_path.begins_with("res://") and ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			var tex_img := (res as Texture2D).get_image()
			if tex_img != null and not tex_img.is_empty():
				if tex_img.is_compressed():
					tex_img.decompress()
				if tex_img.get_format() != Image.FORMAT_RGBA8:
					tex_img.convert(Image.FORMAT_RGBA8)
				return tex_img
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK or img.is_empty():
		return null
	return img

