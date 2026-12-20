extends Node

const SAMPLE_RATE := 44100.0
const STREAK_RESET_SEC := 1.8
const BRUSH_DAB_DUR := 0.022
const AMBIENCE_TARGET_DB := -14.0
const SILENT_DB := -60.0

# C-major pentatonic scale from C5 to E6
const PENTATONIC_HZ := [
	523.25, # C5
	587.33, # D5
	659.25, # E5
	783.99, # G5
	880.00, # A5
	1046.50, # C6
	1174.66, # D6
	1318.51, # E6
]

const BIOME_AMBIENCE_PATHS := {
	"starter_conservatory": "res://assets/audio/ambience_conservatory.wav",
	"paid_brass_observatory": "res://assets/audio/ambience_observatory.wav",
	"paid_lantern_archipelago": "res://assets/audio/ambience_archipelago.wav",
	"pack_pets": "res://assets/audio/ambience_conservatory.wav",
	"pack_marine": "res://assets/audio/ambience_archipelago.wav",
	"pack_fantasy": "res://assets/audio/ambience_observatory.wav",
	"pack_clockwork": "res://assets/audio/ambience_observatory.wav",
	"pack_desert_modern": "res://assets/audio/ambience_conservatory.wav",
	"pack_winter_wonder": "res://assets/audio/ambience_conservatory.wav",
}

const ZEN_PHRASE_PATHS := [
	"res://assets/audio/zen_phrase_1.wav",
	"res://assets/audio/zen_phrase_2.wav",
	"res://assets/audio/zen_phrase_3.wav",
]

const FOLEY_PAGE_TURN_PATH := "res://assets/audio/foley_page_turn.wav"
const FOLEY_BUTTON_TAP_PATH := "res://assets/audio/foley_button_tap.wav"
const FOLEY_WAX_SEAL_PATH := "res://assets/audio/foley_wax_seal.wav"
const STINGER_COMPLETE_PATH := "res://assets/audio/stinger_complete.wav"

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _voices: Array[Dictionary] = []
var _streak_idx: int = 0
var _last_note_time: float = -10.0

var _ambience_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _foley_players: Array[AudioStreamPlayer] = []
var _foley_rr_idx: int = 0
var _stinger_player: AudioStreamPlayer

var _stream_cache: Dictionary = {}
var _current_biome_id: String = "starter_conservatory"
var _target_biome_stream: AudioStream = null
var _ambience_crossfading: bool = false
var _next_zen_phrase_in: float = 5.0
var _ambience_tween: Tween


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.05

	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -6.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.volume_db = SILENT_DB
	add_child(_ambience_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -10.0
	add_child(_music_player)

	for _i in range(3):
		var fp := AudioStreamPlayer.new()
		fp.volume_db = -5.0
		add_child(fp)
		_foley_players.append(fp)

	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.volume_db = -4.0
	add_child(_stinger_player)

	if GameState != null and GameState.has_signal("settings_changed"):
		GameState.settings_changed.connect(_sync_ambience_state)

	set_world_biome(_current_biome_id)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_voices.clear()
			if _player != null and is_instance_valid(_player) and _player.playing:
				_player.stream_paused = true
			if _ambience_player != null and is_instance_valid(_ambience_player):
				_ambience_player.stream_paused = true
			if _music_player != null and is_instance_valid(_music_player):
				_music_player.stream_paused = true
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _player != null and is_instance_valid(_player):
				_player.stream_paused = false
				if not _player.playing:
					_player.play()
					_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
			if _ambience_player != null and is_instance_valid(_ambience_player):
				_ambience_player.stream_paused = false
			if _music_player != null and is_instance_valid(_music_player):
				_music_player.stream_paused = false
			_sync_ambience_state()
		NOTIFICATION_OS_MEMORY_WARNING:
			_stream_cache.clear()


func _exit_tree() -> void:
	if GameState != null and GameState.has_signal("settings_changed") and GameState.settings_changed.is_connected(_sync_ambience_state):
		GameState.settings_changed.disconnect(_sync_ambience_state)
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = null
	_playback = null
	_target_biome_stream = null
	for p in [_player, _ambience_player, _music_player, _stinger_player]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.stream = null
	for fp in _foley_players:
		if fp != null and is_instance_valid(fp):
			fp.stop()
			fp.stream = null
	_stream_cache.clear()


func _load_audio_stream(res_path: String) -> AudioStream:
	if _stream_cache.has(res_path):
		return _stream_cache[res_path] as AudioStream
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded as AudioStream
	_stream_cache[res_path] = stream
	return stream


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_note_time > STREAK_RESET_SEC:
		_streak_idx = 0

	var allow_ambient := GameState.ambient_enabled and not GameState.muted
	if not allow_ambient:
		if _music_player != null and _music_player.playing:
			_music_player.stop()
	else:
		_next_zen_phrase_in -= delta
		if _next_zen_phrase_in <= 0.0:
			_trigger_zen_phrase()
			_next_zen_phrase_in = randf_range(7.0, 13.0)

	if GameState.muted:
		_voices.clear()
		if _playback != null:
			_playback.clear_buffer()
		if _stinger_player != null and _stinger_player.playing:
			_stinger_player.stop()
		for fp in _foley_players:
			if fp.playing:
				fp.stop()

	if _playback == null or _voices.is_empty():
		return

	var frames_avail := _playback.get_frames_available()
	if frames_avail <= 0:
		return

	var dt := 1.0 / SAMPLE_RATE
	var out_buf := PackedVector2Array()
	out_buf.resize(frames_avail)
	for f in range(frames_avail):
		var mix := 0.0
		var i := _voices.size() - 1
		while i >= 0:
			var v := _voices[i]
			var delay: float = float(v.get("delay", 0.0))
			if delay > 0.0:
				v["delay"] = delay - dt
				i -= 1
				continue
			var t: float = v["t"]
			var dur: float = v["dur"]
			if t >= dur:
				_voices.remove_at(i)
				i -= 1
				continue

			var amp: float = v["amp"]
			var kind: String = str(v.get("kind", "marimba"))
			if kind == "dab":
				# 22ms band-limited soft noise burst simulating dry pastel/watercolor dab on cotton paper
				var raw_noise := randf_range(-1.0, 1.0)
				var lp: float = lerpf(float(v.get("lp", 0.0)), raw_noise, 0.24)
				var hp: float = lp - float(v.get("prev_lp", 0.0)) * 0.72
				v["lp"] = lp
				v["prev_lp"] = lp
				var dab_attack := clampf(t / 0.002, 0.0, 1.0)
				var dab_decay := exp(-t * 140.0) * clampf(1.0 - t / dur, 0.0, 1.0)
				mix += hp * dab_attack * dab_decay * amp
			else:
				var freq: float = v["freq"]
				# Marimba-like envelope: crisp attack (4ms) + warm exponential decay
				var attack := clampf(t / 0.004, 0.0, 1.0)
				var decay := exp(-t * 9.5)
				var env := attack * decay
				var overtone := sin(TAU * freq * 4.0 * t) * 0.18 * exp(-t * 24.0)
				mix += (sin(TAU * freq * t) + overtone) * env * amp
			v["t"] = t + dt
			i -= 1

		mix = clampf(mix, -0.85, 0.85)
		out_buf[f] = Vector2(mix, mix)
	_playback.push_buffer(out_buf)


func play_fill_note() -> void:
	if GameState.muted:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_note_time > STREAK_RESET_SEC:
		_streak_idx = 0
	_last_note_time = now

	var freq: float = PENTATONIC_HZ[_streak_idx % PENTATONIC_HZ.size()] * randf_range(0.992, 1.008)
	_streak_idx = mini(_streak_idx + 1, PENTATONIC_HZ.size() - 1)
	# Smooth Watercolor: velvety marimba + soft wet brush dab
	_spawn_voice(freq, 0.34, 0.28)
	_spawn_brush_dab(0.14)


func play_swatch_complete() -> void:
	if GameState.muted:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_last_note_time = now
	var root: float = PENTATONIC_HZ[mini(_streak_idx, PENTATONIC_HZ.size() - 1)]
	var fifth: float = root * 1.4983
	_spawn_voice(root, 0.45, 0.24)
	_spawn_voice(fifth, 0.52, 0.20)


func play_error_tap() -> void:
	if GameState.muted:
		return
	_spawn_voice(165.0 * randf_range(0.97, 1.03), 0.10, 0.14)


func play_canvas_complete() -> void:
	if GameState.muted:
		return
	var stinger := _load_audio_stream(STINGER_COMPLETE_PATH)
	if stinger != null and _stinger_player != null:
		_stinger_player.stream = stinger
		_stinger_player.pitch_scale = 1.0
		_stinger_player.play()


func _play_foley(res_path: String, pitch: float = 1.0) -> void:
	if GameState.muted or _foley_players.is_empty():
		return
	var sfx := _load_audio_stream(res_path)
	if sfx == null:
		return
	var fp := _foley_players[_foley_rr_idx % _foley_players.size()]
	_foley_rr_idx = (_foley_rr_idx + 1) % _foley_players.size()
	fp.stream = sfx
	fp.pitch_scale = pitch
	fp.play()


func play_wax_seal() -> void:
	_play_foley(FOLEY_WAX_SEAL_PATH, randf_range(0.97, 1.03))


func play_page_turn() -> void:
	_play_foley(FOLEY_PAGE_TURN_PATH, randf_range(0.95, 1.05))


func play_button_tap() -> void:
	_play_foley(FOLEY_BUTTON_TAP_PATH, randf_range(0.96, 1.04))


func set_world_biome(biome_id: String) -> void:
	_current_biome_id = biome_id
	var path := str(BIOME_AMBIENCE_PATHS.get(biome_id, BIOME_AMBIENCE_PATHS["starter_conservatory"]))
	var next_stream := _load_audio_stream(path)
	_target_biome_stream = next_stream
	if _ambience_player == null:
		return
	if next_stream == null:
		_ambience_crossfading = false
		_ambience_player.stop()
		return
	if _ambience_player.stream != next_stream:
		if _ambience_player.playing and DisplayServer.get_name() != "headless":
			_ambience_crossfading = true
			_fade_ambience_to(SILENT_DB, 0.35, func() -> void:
				_ambience_crossfading = false
				if not is_instance_valid(_ambience_player):
					return
				_ambience_player.stream = _target_biome_stream
				_sync_ambience_state()
			)
			return
		_ambience_player.stream = next_stream
	_sync_ambience_state()


func _sync_ambience_state() -> void:
	if _ambience_player == null:
		return
	var allow_ambient := GameState.ambient_enabled and not GameState.muted
	if not allow_ambient:
		_ambience_crossfading = false
		if _music_player != null and _music_player.playing:
			_music_player.stop()
		if GameState.muted:
			if _stinger_player != null and _stinger_player.playing:
				_stinger_player.stop()
			for fp in _foley_players:
				if fp.playing:
					fp.stop()
		if DisplayServer.get_name() == "headless":
			_ambience_player.volume_db = SILENT_DB
			_ambience_player.stop()
		elif _ambience_player.playing:
			_fade_ambience_to(SILENT_DB, 0.4, func() -> void:
				if is_instance_valid(_ambience_player) and (GameState.muted or not GameState.ambient_enabled):
					_ambience_player.stop()
			)
		return

	if _ambience_crossfading:
		return
	if _target_biome_stream != null and _ambience_player.stream != _target_biome_stream:
		_ambience_player.stream = _target_biome_stream
	if _ambience_player.stream == null:
		return
	if _ambience_player.playing and is_equal_approx(_ambience_player.volume_db, AMBIENCE_TARGET_DB) and (_ambience_tween == null or not _ambience_tween.is_valid()):
		return
	if not _ambience_player.playing:
		_ambience_player.volume_db = SILENT_DB
		_ambience_player.play()
	if DisplayServer.get_name() == "headless":
		_ambience_player.volume_db = AMBIENCE_TARGET_DB
	else:
		_fade_ambience_to(AMBIENCE_TARGET_DB, 0.65)


func _fade_ambience_to(target_db: float, duration: float, on_done: Callable = Callable()) -> void:
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience_player, "volume_db", target_db, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if on_done.is_valid():
		_ambience_tween.finished.connect(on_done)


func _trigger_zen_phrase() -> void:
	if GameState.muted or not GameState.ambient_enabled or _music_player == null:
		return
	if _music_player.playing:
		return
	var path: String = ZEN_PHRASE_PATHS[randi() % ZEN_PHRASE_PATHS.size()]
	var stream := _load_audio_stream(path)
	if stream != null:
		_music_player.stream = stream
		_music_player.pitch_scale = 1.0
		_music_player.play()


func _evict_sfx_voices() -> void:
	if _voices.size() >= 10:
		_voices.remove_at(0)


func _spawn_voice(freq: float, dur: float, amp: float, delay: float = 0.0) -> void:
	_evict_sfx_voices()
	_voices.append({
		"kind": "marimba",
		"freq": freq,
		"dur": dur,
		"amp": amp,
		"t": 0.0,
		"delay": delay,
	})


func _spawn_brush_dab(amp: float, delay: float = 0.0) -> void:
	_evict_sfx_voices()
	_voices.append({
		"kind": "dab",
		"dur": BRUSH_DAB_DUR,
		"amp": amp,
		"t": 0.0,
		"delay": delay,
		"lp": 0.0,
		"prev_lp": 0.0,
	})
