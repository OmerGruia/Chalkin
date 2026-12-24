extends CanvasLayer
## Full-screen unlock celebration overlay.
##
## Reveals a list of paintings (or pack covers) one at a time on a paper card,
## then shows the action buttons. It lives on its own CanvasLayer so shop
## rebuilds (settings_changed) never touch it.
##
## Usage:
##   var c := UnlockCelebration.new()
##   c.setup({heading, subheading, accent, entries: [{title, thumb_path}], primary_text, secondary_text})
##   add_child(c)
##   c.closed.connect(func(action: String) -> void: ...)
##
## `closed` is emitted exactly once with "primary", "secondary" or "dismiss".

signal closed(action: String)

const LAYER_INDEX := 110
const INTRO_DUR := 0.5
const TILE_DUR := 0.42
const MIN_SPAN := 2.0
const MAX_SPAN := 3.2
const PER_TILE_SPAN := 0.4
const BUTTON_FADE_DUR := 0.25
## Buttons ignore input for this long after they appear, so the tap that
## skipped the reveal can never land on a button.
const BUTTON_GUARD_SEC := 0.35
const REDUCED_MOTION_FADE := 0.25
const HAPTIC_MIN_INTERVAL_MS := 110
const TEXTURES_PER_FRAME := 2
const GLINT_COLOR := Color("#E8C77A")

var heading: String = ""
var subheading: String = ""
var eyebrow: String = ""
var accent: Color = Color("#5B8A78")
var entries: Array[Dictionary] = []
var primary_text: String = "Start Painting"
var secondary_text: String = ""
## The primary button only opens another screen (e.g. the bonus pack picker):
## mark it as silent navigation instead of a heavy confirm tap.
var primary_nav_silent: bool = false
## A present opens with rustling paper instead of the seal.
var is_gift: bool = false
## Optional Callable(path: String) -> Texture2D, so the host can share its cache.
var texture_loader: Callable = Callable()
## Wording for the finished counter, e.g. "paintings" or "packs".
var item_noun: String = "paintings"

var _elapsed: float = 0.0
var _stagger: float = 0.4
var _finished: bool = false
var _finished_at: float = -1.0
var _closed: bool = false
var _skipped: bool = false
var _reduced_motion: bool = false
var _buttons_enabled: bool = false
var _swallow_until_release: bool = false
var _last_haptic_ms: int = -100000
var _revealed_count: int = 0
var _haptic_count: int = 0
var _chime_played: bool = false
var _textures_pending: Array[int] = []
var _dismiss_press_pos: Vector2 = Vector2(-1, -1)

var _root: Control = null
var _scrim: ColorRect = null
var _scrim_from := 0.0 # background already up from the window before
var _card: PanelContainer = null
var _counter_lbl: Label = null
var _scroll: ScrollContainer = null
var _flow: HFlowContainer = null
var _footer: HBoxContainer = null
var _primary_btn: Button = null
var _secondary_btn: Button = null
var _confetti: Control = null
var _tiles: Array[Dictionary] = []
var _tile_size: Vector2 = Vector2(96, 96)
var _scroll_target: float = 0.0


func setup(config: Dictionary) -> void:
	heading = str(config.get("heading", heading))
	subheading = str(config.get("subheading", subheading))
	eyebrow = str(config.get("eyebrow", eyebrow))
	var acc: Variant = config.get("accent", accent)
	if acc is Color:
		accent = acc
	elif acc is String and Color.html_is_valid(str(acc)):
		accent = Color.html(str(acc))
	entries.clear()
	var raw: Variant = config.get("entries", [])
	if raw is Array:
		for e in raw:
			if e is Dictionary:
				entries.append((e as Dictionary).duplicate())
	primary_text = str(config.get("primary_text", primary_text))
	secondary_text = str(config.get("secondary_text", secondary_text))
	primary_nav_silent = bool(config.get("primary_nav_silent", primary_nav_silent))
	item_noun = str(config.get("item_noun", item_noun))
	is_gift = bool(config.get("gift", is_gift))
	var loader: Variant = config.get("texture_loader", Callable())
	if loader is Callable:
		texture_loader = loader


## Seconds between consecutive tile reveals for `count` tiles.
static func compute_stagger(count: int) -> float:
	var n := maxi(1, count)
	var span := clampf(float(n) * PER_TILE_SPAN, MIN_SPAN, MAX_SPAN)
	return span / float(n)


## Total animated reveal length (intro + all tiles) for `count` tiles.
static func compute_total_duration(count: int) -> float:
	var n := maxi(1, count)
	return INTRO_DUR + float(n - 1) * compute_stagger(n) + TILE_DUR


func _ready() -> void:
	layer = LAYER_INDEX
	name = "UnlockCelebration" if name.begins_with("@") or name.is_empty() else name
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reduced_motion = bool(GameState.reduced_motion)
	# A hardware keyboard must not press whatever had focus behind the overlay.
	get_viewport().gui_release_focus()
	_stagger = compute_stagger(entries.size())
	_build()
	for i in range(_tiles.size()):
		_textures_pending.append(i)
	_scrim_from = Modal.take_over_scrim()
	set_meta("modal_scrim", _scrim)
	if is_gift:
		AudioManager.play_gift()
	else:
		AudioManager.play_wax_seal()
	if _reduced_motion:
		_reveal_all_instantly()
		_finish()
	_apply_frame()


# ---------------------------------------------------------------- public API

func is_finished() -> bool:
	return _finished


func is_closed() -> bool:
	return _closed


func are_buttons_enabled() -> bool:
	return _buttons_enabled


func get_revealed_count() -> int:
	return _revealed_count


func get_tile_count() -> int:
	return _tiles.size()


func get_haptic_count() -> int:
	return _haptic_count


func get_counter_text() -> String:
	return _counter_lbl.text if is_instance_valid(_counter_lbl) else ""


func get_primary_button() -> Button:
	return _primary_btn


func get_secondary_button() -> Button:
	return _secondary_btn


## Finishes the reveal immediately (first tap). No-op once finished.
func skip() -> void:
	if _finished or _closed:
		return
	_skipped = true
	_reveal_all_instantly()
	_finish()
	_apply_frame()


## Advances the timeline manually (used by tests and frame steps).
func advance(delta: float) -> void:
	_step(delta)


## Closes the overlay. Ignored after the first call. `closed` does not fire if the
## overlay is freed by scene teardown, so never keep unsaved state in its callback.
func close(action: String) -> void:
	if _closed:
		return
	_closed = true
	_buttons_enabled = false
	# The scrim keeps blocking input until the fade-out ends and this layer frees.
	_set_buttons_interactive(false)
	var fade := is_inside_tree() and DisplayServer.get_name() != "headless" and is_instance_valid(_root)
	if fade:
		# Before `closed`, so a window opened by it takes over the background.
		set_process(false)
		set_meta("modal_card", _card)
		Modal.dismiss(self)
	closed.emit(action)
	if not fade:
		queue_free()


# ---------------------------------------------------------------- build

func _build() -> void:
	var tokens: Dictionary = GameState.get_tokens()

	_root = Control.new()
	_root.name = "CelebrationRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_scrim = ColorRect.new()
	_scrim.name = "CelebrationScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.08, 0.06, 0.05, 0.74)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(_on_scrim_gui_input)
	_root.add_child(_scrim)

	var vp := _root.get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(390, 844)
	var is_phone := vp.x < 600.0 and vp.y > vp.x
	var insets := UITheme.get_safe_insets(_root)
	var outer := 16.0 if is_phone else 32.0
	var m_left := float(insets.get("left", 0.0)) + outer
	var m_right := float(insets.get("right", 0.0)) + outer
	var m_top := float(insets.get("top", 0.0)) + (16.0 if is_phone else 28.0)
	var m_bottom := float(insets.get("bottom", 0.0)) + (16.0 if is_phone else 28.0)

	var margin := MarginContainer.new()
	margin.name = "CelebrationMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(m_left))
	margin.add_theme_constant_override("margin_right", int(m_right))
	margin.add_theme_constant_override("margin_top", int(m_top))
	margin.add_theme_constant_override("margin_bottom", int(m_bottom))
	_root.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var avail_w := maxf(260.0, vp.x - m_left - m_right)
	var avail_h := maxf(320.0, vp.y - m_top - m_bottom)
	var card_w := minf(avail_w, 620.0)
	var pad := 20.0 if is_phone else 30.0

	_card = PanelContainer.new()
	_card.name = "CelebrationCard"
	_card.custom_minimum_size = Vector2(card_w, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.gui_input.connect(_on_card_gui_input)
	_card.add_theme_stylebox_override("panel", UITheme.make_paper_card(tokens, 22))
	center.add_child(_card)

	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, int(pad))
	_card.add_child(inner)

	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 12 if is_phone else 14)
	inner.add_child(body)

	# Header
	var header := VBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 4)
	body.add_child(header)

	var header_h := 0.0
	if not eyebrow.is_empty():
		var eb := Label.new()
		eb.name = "CelebrationEyebrow"
		eb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eb.text = eyebrow.to_upper()
		eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eb.add_theme_font_override("font", UITheme.get_sans_semibold_font())
		eb.add_theme_font_size_override("font_size", 11 if is_phone else 12)
		eb.add_theme_constant_override("outline_size", 0)
		eb.add_theme_color_override("font_color", _readable_accent(tokens))
		header.add_child(eb)
		header_h += 18.0

	var title := Label.new()
	title.name = "CelebrationHeading"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_serif_title(title, 24 if is_phone else 30)
	title.add_theme_color_override("font_color", tokens["text"])
	header.add_child(title)
	header_h += 34.0 if is_phone else 42.0

	if not subheading.is_empty():
		var sub := Label.new()
		sub.name = "CelebrationSubheading"
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = subheading
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 14 if is_phone else 15)
		sub.add_theme_color_override("font_color", tokens["text_muted"])
		header.add_child(sub)
		header_h += 44.0

	# Grid
	var grid_w := card_w - pad * 2.0
	var gap := 8.0 if is_phone else 12.0
	var counter_h := 22.0
	var footer_h := 48.0
	var seps := (12.0 if is_phone else 14.0) * 3.0
	var grid_avail_h := maxf(120.0, avail_h - pad * 2.0 - header_h - counter_h - footer_h - seps - 8.0)
	var layout := _compute_grid_layout(entries.size(), grid_w, grid_avail_h, gap, is_phone)
	if float(layout["content_h"]) > grid_avail_h:
		# Scrolling: leave room for the scrollbar so it never covers tiles.
		layout = _compute_grid_layout(entries.size(), grid_w - 14.0, grid_avail_h, gap, is_phone)
	_tile_size = Vector2(float(layout["tile"]), float(layout["tile"]))
	var cols := int(layout["cols"])
	var content_h := float(layout["content_h"])

	_scroll = ScrollContainer.new()
	_scroll.name = "CelebrationScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if content_h > grid_avail_h else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(grid_w, minf(content_h, grid_avail_h))
	# Ignore input during the reveal so the first tap reaches the skip handler.
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_scroll)
	SmoothScroll.attach(_scroll)

	var scroll_center := CenterContainer.new()
	scroll_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(scroll_center)

	_flow = HFlowContainer.new()
	_flow.name = "CelebrationGrid"
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_flow.add_theme_constant_override("h_separation", int(gap))
	_flow.add_theme_constant_override("v_separation", int(gap))
	var flow_w := float(cols) * _tile_size.x + float(cols - 1) * gap + 1.0
	_flow.custom_minimum_size = Vector2(minf(flow_w, grid_w), 0)
	scroll_center.add_child(_flow)

	for i in range(entries.size()):
		_tiles.append(_make_tile(entries[i], tokens, is_phone))

	# Counter
	_counter_lbl = Label.new()
	_counter_lbl.name = "CelebrationCounter"
	_counter_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_counter_lbl.clip_text = true
	_counter_lbl.custom_minimum_size = Vector2(0, counter_h)
	_counter_lbl.add_theme_font_size_override("font_size", 13)
	_counter_lbl.add_theme_color_override("font_color", tokens["text_muted"])
	body.add_child(_counter_lbl)
	_update_counter()

	# Footer (space reserved from the start so nothing jumps)
	_footer = HBoxContainer.new()
	_footer.name = "CelebrationFooter"
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_footer.add_theme_constant_override("separation", 10 if is_phone else 12)
	_footer.custom_minimum_size = Vector2(0, footer_h)
	_footer.modulate.a = 0.0
	body.add_child(_footer)

	if not secondary_text.is_empty():
		_secondary_btn = Button.new()
		_secondary_btn.name = "CelebrationSecondaryButton"
		_secondary_btn.text = secondary_text
		_secondary_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(170, 46)
		if is_phone:
			_secondary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_pill_button(_secondary_btn, tokens, false, 20)
		UITheme.attach_button_feedback(_secondary_btn)
		_secondary_btn.pressed.connect(func() -> void:
			if _buttons_enabled:
				close("secondary")
		)
		_footer.add_child(_secondary_btn)

	_primary_btn = Button.new()
	_primary_btn.name = "CelebrationPrimaryButton"
	_primary_btn.text = primary_text
	_primary_btn.custom_minimum_size = Vector2(0, 46) if is_phone else Vector2(200, 46)
	if is_phone:
		_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_pill_button(_primary_btn, tokens, true, 20)
	if primary_nav_silent:
		UITheme.mark_nav_silent(_primary_btn)
	UITheme.attach_button_feedback(_primary_btn, not primary_nav_silent)
	_primary_btn.pressed.connect(func() -> void:
		if _buttons_enabled:
			close("primary")
	)
	_footer.add_child(_primary_btn)
	# Disabled only means "not yet": without this they fade in beige, then flip colour.
	for b in [_primary_btn, _secondary_btn]:
		if b != null:
			b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
			b.add_theme_color_override("font_disabled_color", b.get_theme_color("font_color"))
	_set_buttons_interactive(false)

	_confetti = _Confetti.new()
	_confetti.name = "CelebrationConfetti"
	_confetti.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_confetti)
	_root.move_child(_confetti, margin.get_index()) # behind the card

	if _reduced_motion:
		_root.modulate.a = 0.0


func _compute_grid_layout(count: int, grid_w: float, avail_h: float, gap: float, is_phone: bool) -> Dictionary:
	var n := maxi(1, count)
	var min_cols := 3 if is_phone else 4
	var max_cols := 5 if is_phone else 7
	var max_tile := 118.0 if is_phone else 150.0
	var best := {}
	for cols in range(min_cols, max_cols + 1):
		var c := mini(cols, n) if n >= min_cols else cols
		var tile := floorf(minf(max_tile, (grid_w - gap * float(c - 1)) / float(c)))
		var rows := int(ceil(float(n) / float(c)))
		var h := float(rows) * tile + float(rows - 1) * gap
		best = {"cols": c, "tile": tile, "rows": rows, "content_h": h}
		if h <= avail_h:
			return best
	# Nothing fits at the densest layout: keep max columns and scroll.
	return best


func _make_tile(entry: Dictionary, tokens: Dictionary, is_phone: bool) -> Dictionary:
	var tile_accent := accent
	var ea: Variant = entry.get("accent", null)
	if ea is Color:
		tile_accent = ea
	elif ea is String and Color.html_is_valid(str(ea)):
		tile_accent = Color.html(str(ea))

	var radius := 10 if is_phone else 12
	var tile := PanelContainer.new()
	tile.name = "CelebrationTile_%d" % _tiles.size()
	tile.custom_minimum_size = _tile_size
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.clip_contents = true # keeps the glint inside
	tile.tooltip_text = str(entry.get("title", ""))
	var bg := StyleBoxFlat.new()
	bg.bg_color = tile_accent.lerp(Color(tokens["surface"]), 0.12)
	bg.set_corner_radius_all(radius)
	tile.add_theme_stylebox_override("panel", bg)
	_flow.add_child(tile)

	# Art layer (scaled during the reveal)
	var art := Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(art)

	var fallback := _FallbackMark.new()
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.tint = Color(1, 1, 1, 0.22)
	art.add_child(fallback)

	var thumb := RoundedArt.new(RoundedArt.all(radius))
	thumb.name = "Thumb"
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.add_child(thumb)

	# Veil (paper, with a small accent seal)
	var veil := Panel.new()
	veil.name = "Veil"
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := StyleBoxFlat.new()
	vs.bg_color = Color(tokens["surface_alt"])
	vs.border_color = Color(tokens["border"])
	vs.set_border_width_all(1)
	vs.set_corner_radius_all(radius)
	veil.add_theme_stylebox_override("panel", vs)
	tile.add_child(veil)

	var seal := Panel.new()
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ss := StyleBoxFlat.new()
	ss.bg_color = Color(tile_accent.r, tile_accent.g, tile_accent.b, 0.55)
	ss.set_corner_radius_all(64)
	seal.add_theme_stylebox_override("panel", ss)
	var seal_d := clampf(_tile_size.x * 0.16, 10.0, 22.0)
	seal.custom_minimum_size = Vector2(seal_d, seal_d)
	seal.size = Vector2(seal_d, seal_d)
	seal.position = (_tile_size - Vector2(seal_d, seal_d)) * 0.5
	veil.add_child(seal)

	var sheen := _Sheen.new()
	sheen.name = "Glint"
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.color = GLINT_COLOR
	tile.add_child(sheen)

	return {
		"tile": tile,
		"art": art,
		"thumb": thumb,
		"veil": veil,
		"sheen": sheen,
		"thumb_path": str(entry.get("thumb_path", "")),
		"title": str(entry.get("title", "")),
		"loaded": false,
		"revealed": false,
	}


func _readable_accent(tokens: Dictionary) -> Color:
	var c := accent
	var bg: Color = tokens["surface"]
	# Nudge the accent toward the text colour until it reads on the card.
	var t := 0.0
	while t < 0.7 and absf(c.get_luminance() - bg.get_luminance()) < 0.4:
		t += 0.1
		c = accent.lerp(Color(tokens["text"]), t)
	return c


# ---------------------------------------------------------------- timeline

func _process(delta: float) -> void:
	_step(delta)
	_load_some_textures(TEXTURES_PER_FRAME)


func _step(delta: float) -> void:
	if _closed:
		return
	_elapsed += maxf(0.0, delta)
	if not _finished:
		var n := _tiles.size()
		for i in range(n):
			if _tiles[i]["revealed"]:
				continue
			if _elapsed >= _tile_start(i):
				_begin_tile(i)
		if _elapsed >= compute_total_duration(n) or n == 0:
			_finish()
	_apply_frame()


func _tile_start(i: int) -> float:
	return INTRO_DUR + float(i) * _stagger


func _begin_tile(i: int) -> void:
	var t: Dictionary = _tiles[i]
	t["revealed"] = true
	_ensure_texture(i)
	_revealed_count = maxi(_revealed_count, i + 1)
	_update_counter(i)
	_haptic_tick()
	_scroll_to_tile(i)


func _reveal_all_instantly() -> void:
	for i in range(_tiles.size()):
		_tiles[i]["revealed"] = true
	_revealed_count = _tiles.size()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_finished_at = _elapsed
	_revealed_count = _tiles.size()
	_update_counter()
	if not _chime_played and not _reduced_motion:
		_chime_played = true
		IOSBridge.trigger_haptic("success")
		UITheme.trigger_haptic(24, 0.6)
		AudioManager.play_unlock_arpeggio()
	if not _reduced_motion and is_instance_valid(_confetti) and DisplayServer.get_name() != "headless":
		var from := Rect2(_confetti.size * Vector2(0.1, 0.2), _confetti.size * Vector2(0.8, 0.6))
		if is_instance_valid(_card) and _card.size.y > 0.0:
			from = _card.get_global_rect()
		AudioManager.play_confetti()
		(_confetti as _Confetti).burst(from, accent, 110)
	if is_instance_valid(_scroll) and _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_scroll.mouse_filter = Control.MOUSE_FILTER_PASS


func _apply_frame() -> void:
	if not is_instance_valid(_root):
		return
	if _reduced_motion:
		var a := clampf(_elapsed / REDUCED_MOTION_FADE, 0.0, 1.0)
		_root.modulate.a = a
		_scrim.modulate.a = 1.0
		_card.modulate.a = 1.0
		_card.scale = Vector2.ONE
		for t in _tiles:
			_set_tile_progress(t, 1.0)
		_footer.modulate.a = 1.0
		if a >= 1.0:
			if not _chime_played:
				_chime_played = true
				IOSBridge.trigger_haptic("success")
				AudioManager.play_unlock_arpeggio()
			_maybe_enable_buttons(REDUCED_MOTION_FADE)
		return

	# Intro: scrim fade + card settle
	var intro_t := 1.0 if _skipped else clampf(_elapsed / INTRO_DUR, 0.0, 1.0)
	_scrim.modulate.a = clampf(maxf(_scrim_from, intro_t * 1.8), 0.0, 1.0)
	var settle := _ease_out_cubic(intro_t)
	_card.modulate.a = clampf(intro_t * 1.6, 0.0, 1.0)
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * lerpf(0.96, 1.0, settle)

	for i in range(_tiles.size()):
		var t: Dictionary = _tiles[i]
		var p := 0.0
		if _skipped:
			p = 1.0
		elif t["revealed"]:
			p = clampf((_elapsed - _tile_start(i)) / TILE_DUR, 0.0, 1.0)
		_set_tile_progress(t, p)

	if _finished:
		var since := _elapsed - _finished_at
		_footer.modulate.a = clampf(since / BUTTON_FADE_DUR, 0.0, 1.0)
		_maybe_enable_buttons(_finished_at + BUTTON_GUARD_SEC)

	if is_instance_valid(_scroll) and _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and not _finished:
		var cur := float(_scroll.scroll_vertical)
		_scroll.scroll_vertical = int(round(lerpf(cur, _scroll_target, 0.18)))


func _maybe_enable_buttons(at_time: float) -> void:
	if _buttons_enabled or _closed:
		return
	if _elapsed < at_time:
		return
	if _swallow_until_release:
		return
	_buttons_enabled = true
	_set_buttons_interactive(true)
	if is_instance_valid(_primary_btn) and _primary_btn.is_inside_tree() and _primary_btn.focus_mode != Control.FOCUS_NONE:
		_primary_btn.grab_focus(true)


func _set_tile_progress(t: Dictionary, p: float) -> void:
	var tile: PanelContainer = t["tile"]
	if not is_instance_valid(tile):
		return
	var art: Control = t["art"]
	var veil: Control = t["veil"]
	var sheen: _Sheen = t["sheen"]
	var sz := tile.size if tile.size.x > 0.0 else _tile_size
	art.pivot_offset = sz * 0.5
	var grow := _ease_out_back(clampf(p / 0.75, 0.0, 1.0))
	art.scale = Vector2.ONE * lerpf(0.84, 1.0, grow)
	art.modulate.a = clampf(p / 0.55, 0.0, 1.0)
	veil.modulate.a = 1.0 - clampf(p / 0.5, 0.0, 1.0)
	veil.visible = veil.modulate.a > 0.001
	var glint_p := clampf((p - 0.2) / 0.8, 0.0, 1.0)
	sheen.visible = glint_p > 0.0 and glint_p < 1.0 and not _skipped
	sheen.set_progress(glint_p)


func _update_counter(current: int = -1) -> void:
	if not is_instance_valid(_counter_lbl):
		return
	var n := _tiles.size()
	if _finished or n == 0:
		if n == 1:
			_counter_lbl.text = "1 %s unlocked" % item_noun.trim_suffix("s")
		else:
			_counter_lbl.text = "All %d %s unlocked" % [n, item_noun]
		return
	var shown := maxi(0, _revealed_count)
	var label := "%d of %d" % [shown, n]
	if current >= 0 and current < n:
		var t_title := str(_tiles[current]["title"])
		if not t_title.is_empty():
			label += "  ·  " + t_title
	_counter_lbl.text = label


func _scroll_to_tile(i: int) -> void:
	if not is_instance_valid(_scroll) or _scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		return
	var tile: Control = _tiles[i]["tile"]
	if not is_instance_valid(tile):
		return
	var view_h := _scroll.size.y if _scroll.size.y > 0.0 else _scroll.custom_minimum_size.y
	var bottom := tile.position.y + tile.size.y + 4.0
	if bottom > float(_scroll.scroll_vertical) + view_h or tile.position.y < float(_scroll.scroll_vertical):
		_scroll_target = maxf(0.0, bottom - view_h)


func _haptic_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_haptic_ms < HAPTIC_MIN_INTERVAL_MS:
		return
	_last_haptic_ms = now
	_haptic_count += 1
	IOSBridge.trigger_haptic("selection")
	UITheme.trigger_haptic(6, 0.2)


# ---------------------------------------------------------------- textures

func _load_some_textures(budget: int) -> void:
	var done := 0
	while done < budget and not _textures_pending.is_empty():
		var i: int = _textures_pending.pop_front()
		if _ensure_texture(i):
			done += 1


## Loads the tile's texture if needed. Returns true if a load was attempted.
func _ensure_texture(i: int) -> bool:
	if i < 0 or i >= _tiles.size():
		return false
	var t: Dictionary = _tiles[i]
	if t["loaded"]:
		return false
	t["loaded"] = true
	_textures_pending.erase(i)
	var path := str(t["thumb_path"])
	if path.is_empty():
		return false
	var tex: Texture2D = null
	if texture_loader.is_valid():
		var r: Variant = texture_loader.call(path)
		if r is Texture2D:
			tex = r
	else:
		tex = _default_load_texture(path)
	var thumb: TextureRect = t["thumb"]
	if tex != null and is_instance_valid(thumb):
		thumb.texture = tex
	return true


static func _default_load_texture(path: String) -> Texture2D:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			return res
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var lower := path.to_lower()
	var err := OK
	if lower.ends_with(".webp"):
		err = img.load_webp_from_buffer(bytes)
	elif lower.ends_with(".jpg") or lower.ends_with(".jpeg"):
		err = img.load_jpg_from_buffer(bytes)
	else:
		err = img.load_png_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func has_texture_at(i: int) -> bool:
	if i < 0 or i >= _tiles.size():
		return false
	var thumb: TextureRect = _tiles[i]["thumb"]
	return is_instance_valid(thumb) and thumb.texture != null


# ---------------------------------------------------------------- input

func _set_buttons_interactive(on: bool) -> void:
	for b in [_primary_btn, _secondary_btn]:
		if b == null or not is_instance_valid(b):
			continue
		var btn := b as Button
		btn.disabled = not on
		btn.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
		btn.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE


func _is_press(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION
	return false


func _is_release(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return not (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION
	return false


func _input(event: InputEvent) -> void:
	if _closed:
		return
	# The tap that skips is consumed entirely (press and its release), so it
	# can never also activate a button.
	if _swallow_until_release:
		if _is_release(event):
			_swallow_until_release = false
		if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if not _finished:
		if _is_press(event) or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			_swallow_until_release = _is_press(event)
			skip()
			get_viewport().set_input_as_handled()
		return
	if not _buttons_enabled:
		if _is_press(event):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close("dismiss")


func _on_card_gui_input(_event: InputEvent) -> void:
	pass


func _on_scrim_gui_input(event: InputEvent) -> void:
	if not _finished or not _buttons_enabled or _closed:
		return
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		pos = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton:
		pos = (event as InputEventMouseButton).position
	else:
		return
	var global_pos := _scrim.get_global_transform() * pos
	if is_instance_valid(_card) and _card.get_global_rect().has_point(global_pos):
		_dismiss_press_pos = Vector2(-1, -1)
		return
	if _is_press(event):
		_dismiss_press_pos = pos
	elif _is_release(event):
		if _dismiss_press_pos.x >= 0.0 and pos.distance_to(_dismiss_press_pos) <= 18.0:
			_dismiss_press_pos = Vector2(-1, -1)
			close("dismiss")
		else:
			_dismiss_press_pos = Vector2(-1, -1)


# ---------------------------------------------------------------- easing

static func _ease_out_cubic(x: float) -> float:
	var t := 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - t * t * t


static func _ease_out_back(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	var c1 := 1.15
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)


# ---------------------------------------------------------------- helpers

## A soft diagonal gold band that sweeps across a tile once.
class _Sheen extends Control:
	var color: Color = Color("#E8C77A")
	var progress: float = 0.0

	func set_progress(p: float) -> void:
		if not is_equal_approx(p, progress):
			progress = p
			queue_redraw()

	func _draw() -> void:
		if progress <= 0.0 or progress >= 1.0:
			return
		var w := size.x
		var h := size.y
		var band := w * 0.34
		var x := lerpf(-band - h * 0.5, w + h * 0.5, progress)
		var fade := sin(progress * PI)
		var core := Color(color.r, color.g, color.b, 0.42 * fade)
		var edge := Color(color.r, color.g, color.b, 0.0)
		var skew := h * 0.5
		var pts := PackedVector2Array([
			Vector2(x - band * 0.5 + skew, 0), Vector2(x + skew, 0), Vector2(x + band * 0.5 + skew, 0),
			Vector2(x + band * 0.5 - skew, h), Vector2(x - skew, h), Vector2(x - band * 0.5 - skew, h),
		])
		# Two quads: soft edge -> core -> soft edge
		draw_polygon(PackedVector2Array([pts[0], pts[1], pts[4], pts[5]]), PackedColorArray([edge, core, core, edge]))
		draw_polygon(PackedVector2Array([pts[1], pts[2], pts[3], pts[4]]), PackedColorArray([core, edge, edge, core]))


## Simple painted-diamond mark on an accent tile when art is missing.
class _FallbackMark extends Control:
	var tint: Color = Color(1, 1, 1, 0.2)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.16
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
		]), tint)


## Petals that fly out from behind the card and drift down, drawn in one Control.
class _Confetti extends Control:
	var _flecks: Array[Dictionary] = []
	const LIFE := 2.4
	const GRAVITY := 430.0

	func burst(card: Rect2, acc: Color, count: int) -> void:
		var palette: Array[Color] = [
			acc,
			acc.lightened(0.28),
			acc.darkened(0.15),
			Color("#E8C77A"),
			Color("#F6EFE2"),
		]
		for i in range(count):
			# Half leave over the top edge, the rest over the two sides.
			var where := i % 4
			var at := Vector2(randf_range(card.position.x + 10.0, card.end.x - 10.0), card.position.y + 24.0)
			var ang := -PI * 0.5 + (at.x - card.get_center().x) / card.size.x * 1.3 + randf_range(-0.3, 0.3)
			if where >= 2:
				var left := where == 2
				at = Vector2(card.position.x + 16.0 if left else card.end.x - 16.0, card.position.y + card.size.y * randf_range(0.05, 0.6))
				ang = randf_range(-PI * 0.5, -PI * 0.12)
				if left:
					ang = -PI - ang
			_flecks.append({
				"p": at,
				"v": Vector2(cos(ang), sin(ang)) * randf_range(220.0, 620.0),
				"r": randf() * TAU,
				"rv": randf_range(-7.0, 7.0),
				"s": Vector2(randf_range(11.0, 18.0), randf_range(6.0, 9.0)),
				"c": palette[i % palette.size()],
				"t": 0.0,
				"wob": randf() * TAU,
			})
		set_process(true)

	func _ready() -> void:
		set_process(false)

	func _process(delta: float) -> void:
		var alive: Array[Dictionary] = []
		for f in _flecks:
			f["t"] = float(f["t"]) + delta
			if float(f["t"]) >= LIFE:
				continue
			var v: Vector2 = f["v"]
			v.y += GRAVITY * delta
			v.x *= 0.985
			v *= 0.992
			f["v"] = v
			f["wob"] = float(f["wob"]) + delta * 6.0
			f["p"] = (f["p"] as Vector2) + v * delta + Vector2(sin(float(f["wob"])) * 0.6, 0)
			f["r"] = float(f["r"]) + float(f["rv"]) * delta
			alive.append(f)
		_flecks = alive
		queue_redraw()
		if _flecks.is_empty():
			set_process(false)

	func _draw() -> void:
		for f in _flecks:
			var life_t := float(f["t"]) / LIFE
			var a := 1.0 - clampf((life_t - 0.55) / 0.45, 0.0, 1.0)
			var col: Color = f["c"]
			col.a = a
			var s: Vector2 = f["s"]
			# Flip the fleck's apparent width to fake a paper tumble.
			var flip := absf(cos(float(f["wob"]) * 0.7))
			draw_set_transform(f["p"], float(f["r"]), Vector2(1.0, maxf(0.25, flip)))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-s.x * 0.5, 0), Vector2(-s.x * 0.15, -s.y * 0.45), Vector2(s.x * 0.25, -s.y * 0.42),
				Vector2(s.x * 0.5, 0), Vector2(s.x * 0.25, s.y * 0.42), Vector2(-s.x * 0.15, s.y * 0.45),
			]), col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
