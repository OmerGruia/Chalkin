extends Node

const SAMPLE_RATE := 44100.0
const STREAK_RESET_SEC := 1.8
const FILL_NOTE_COOLDOWN_SEC := 0.042
const BRUSH_DAB_DUR := 0.022
const AMBIENCE_TARGET_DB := -10.0
const AMBIENCE_DUCK_DB := -18.0
const SILENT_DB := -60.0
const MAX_VOICES := 10
const NOTE_RELEASE_SEC := 0.01
const BUTTON_TAP_DEBOUNCE_SEC := 0.12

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
	"starter_conservatory": "res://assets/audio/ambience_conservatory.ogg",
	"paid_brass_observatory": "res://assets/audio/ambience_observatory.ogg",
	"paid_lantern_archipelago": "res://assets/audio/ambience_archipelago.ogg",
	"pack_pets": "res://assets/audio/ambience_conservatory.ogg",
	"pack_marine": "res://assets/audio/ambience_archipelago.ogg",
	"pack_fantasy": "res://assets/audio/ambience_observatory.ogg",
	"pack_clockwork": "res://assets/audio/ambience_observatory.ogg",
	"pack_desert_modern": "res://assets/audio/ambience_conservatory.ogg",
	"pack_winter_wonder": "res://assets/audio/ambience_conservatory.ogg",
}

const THEME_AMBIENCE_PATHS := {
	"conservatory": "res://assets/audio/ambience_conservatory.ogg",
	"observatory": "res://assets/audio/ambience_observatory.ogg",
	"archipelago": "res://assets/audio/ambience_archipelago.ogg",
}

const ZEN_PHRASE_PATHS := [
	"res://assets/audio/zen_phrase_1.ogg",
	"res://assets/audio/zen_phrase_2.ogg",
	"res://assets/audio/zen_phrase_3.ogg",
]

const FOLEY_BUTTON_TAP_PATH := "res://assets/audio/foley_button_tap.wav"
const FOLEY_WAX_SEAL_PATH := "res://assets/audio/foley_wax_seal.wav"
const STINGER_COMPLETE_PATH := "res://assets/audio/stinger_complete.ogg"

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _voice_count: int = 0
var _v_kind: PackedInt32Array = PackedInt32Array() # 0=marimba, 1=dab
var _v_freq: PackedFloat32Array = PackedFloat32Array()
var _v_dur: PackedFloat32Array = PackedFloat32Array()
var _v_amp: PackedFloat32Array = PackedFloat32Array()
var _v_t: PackedFloat32Array = PackedFloat32Array()
var _v_delay: PackedFloat32Array = PackedFloat32Array()
var _v_lp: PackedFloat32Array = PackedFloat32Array()
var _v_prev_lp: PackedFloat32Array = PackedFloat32Array()
var _out_buf: PackedVector2Array = PackedVector2Array()
var _streak_idx: int = 0
var _last_note_time: float = -10.0
var _last_fill_note_time: float = -10.0
var _duck_timer: float = 0.0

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
var _app_paused: bool = false
var _last_button_tap_time: float = -10.0
var _biome_theme_cache: Dictionary = {}


func _ensure_audio_buses() -> void:
	for bus_name in ["SFX", "Foley", "Ambience", "Music"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)


func _ready() -> void:
	_ensure_audio_buses()
	_v_kind.resize(MAX_VOICES)
	_v_freq.resize(MAX_VOICES)
	_v_dur.resize(MAX_VOICES)
	_v_amp.resize(MAX_VOICES)
	_v_t.resize(MAX_VOICES)
	_v_delay.resize(MAX_VOICES)
	_v_lp.resize(MAX_VOICES)
	_v_prev_lp.resize(MAX_VOICES)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.05

	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.bus = "SFX"
	_player.volume_db = -6.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	_ambience_player.volume_db = SILENT_DB
	add_child(_ambience_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.volume_db = -10.0
	add_child(_music_player)

	for _i in range(3):
		var fp := AudioStreamPlayer.new()
		fp.bus = "Foley"
		fp.volume_db = -5.0
		add_child(fp)
		_foley_players.append(fp)

	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.bus = "SFX"
	_stinger_player.volume_db = -4.0
	add_child(_stinger_player)

	if GameState != null and GameState.has_signal("settings_changed"):
		GameState.settings_changed.connect(_sync_ambience_state)

	set_world_biome(_current_biome_id)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_app_paused = true
			_voice_count = 0
			if _ambience_tween != null and _ambience_tween.is_valid():
				_ambience_tween.kill()
				_ambience_tween = null
			# clear_buffer() errors while the generator is active; stopping drops the buffer and resume restarts it.
			if _player != null and is_instance_valid(_player) and _player.playing:
				_player.stop()
			# A killed crossfade tween never runs its callback: finish the swap now so the flag cannot stick.
			if _ambience_crossfading:
				_ambience_crossfading = false
				if _ambience_player != null and is_instance_valid(_ambience_player):
					_ambience_player.stream = _target_biome_stream
			if _ambience_player != null and is_instance_valid(_ambience_player) and _ambience_player.playing:
				_ambience_player.stream_paused = true
			if _music_player != null and is_instance_valid(_music_player) and _music_player.playing:
				_music_player.stream_paused = true
			if _stinger_player != null and is_instance_valid(_stinger_player) and _stinger_player.playing:
				_stinger_player.stream_paused = true
			for fp in _foley_players:
				if fp != null and is_instance_valid(fp) and fp.playing:
					fp.stop()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_app_paused = false
			if _player != null and is_instance_valid(_player):
				_player.stream_paused = false
				if not _player.playing:
					_player.play()
					_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
			if _ambience_player != null and is_instance_valid(_ambience_player):
				_ambience_player.stream_paused = false
			if _music_player != null and is_instance_valid(_music_player):
				_music_player.stream_paused = false
			if _stinger_player != null and is_instance_valid(_stinger_player):
				_stinger_player.stream_paused = false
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
	if _app_paused:
		return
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

	if _duck_timer > 0.0:
		_duck_timer -= delta
		if _duck_timer <= 0.0 and allow_ambient and not _ambience_crossfading and _ambience_player != null and _ambience_player.playing:
			if DisplayServer.get_name() == "headless":
				_ambience_player.volume_db = AMBIENCE_TARGET_DB
			else:
				_fade_ambience_to(AMBIENCE_TARGET_DB, 0.6)

	if GameState.muted:
		_voice_count = 0
		if _stinger_player != null and _stinger_player.playing:
			_stinger_player.stop()
		for fp in _foley_players:
			if fp.playing:
				fp.stop()

	if _playback == null or _voice_count <= 0:
		return

	var frames_avail := _playback.get_frames_available()
	if frames_avail <= 0:
		return

	var dt := 1.0 / SAMPLE_RATE
	if _out_buf.size() != frames_avail:
		_out_buf.resize(frames_avail)
	for f in range(frames_avail):
		var mix := 0.0
		var i := _voice_count - 1
		while i >= 0:
			var delay := _v_delay[i]
			if delay > 0.0:
				_v_delay[i] = delay - dt
				i -= 1
				continue
			var t := _v_t[i]
			var dur := _v_dur[i]
			if t >= dur:
				_remove_voice_at(i)
				i -= 1
				continue

			var amp := _v_amp[i]
			if _v_kind[i] == 1:
				# 22ms band-limited soft noise burst simulating dry pastel/watercolor dab on cotton paper
				var raw_noise := randf_range(-1.0, 1.0)
				var prev_lp := _v_lp[i]
				var lp := lerpf(prev_lp, raw_noise, 0.24)
				var hp := lp - _v_prev_lp[i] * 0.72
				_v_lp[i] = lp
				_v_prev_lp[i] = lp
				var dab_attack := clampf(t / 0.002, 0.0, 1.0)
				var dab_decay := exp(-t * 140.0) * clampf(1.0 - t / dur, 0.0, 1.0)
				mix += hp * dab_attack * dab_decay * amp
			else:
				var freq := _v_freq[i]
				# Marimba-like envelope: crisp attack (4ms) + warm exponential decay
				var attack := clampf(t / 0.004, 0.0, 1.0)
				var decay := exp(-t * 9.5)
				var release := clampf((dur - t) / NOTE_RELEASE_SEC, 0.0, 1.0)
				var env := attack * decay * release
				var overtone := sin(TAU * freq * 4.0 * t) * 0.18 * exp(-t * 24.0)
				mix += (sin(TAU * freq * t) + overtone) * env * amp
			_v_t[i] = t + dt
			i -= 1

		mix = clampf(mix, -0.85, 0.85)
		_out_buf[f] = Vector2(mix, mix)
	_playback.push_buffer(_out_buf)


func play_fill_note() -> void:
	if GameState.muted:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_fill_note_time < FILL_NOTE_COOLDOWN_SEC:
		return
	_last_fill_note_time = now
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
		# Briefly duck ambient bed so completion stinger reads clearly
		_duck_timer = maxf(2.4, stinger.get_length())
		if _ambience_player != null and _ambience_player.playing and GameState.ambient_enabled:
			if DisplayServer.get_name() == "headless":
				_ambience_player.volume_db = AMBIENCE_DUCK_DB
			else:
				_fade_ambience_to(AMBIENCE_DUCK_DB, 0.18)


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


func play_coin_tick(_step: int) -> void:
	pass


func play_ready_chime() -> void:
	pass


func play_milestone(_quarter: int) -> void:
	pass


func play_swatch_pick() -> void:
	pass


func play_clear() -> void:
	pass


func play_wax_seal() -> void:
	_play_foley(FOLEY_WAX_SEAL_PATH, randf_range(0.97, 1.03))


func play_button_tap() -> void:
	# UITheme feedback plays on button_down and many pressed handlers call this again: one tap, one sound.
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_button_tap_time < BUTTON_TAP_DEBOUNCE_SEC:
		return
	_last_button_tap_time = now
	_play_foley(FOLEY_BUTTON_TAP_PATH, randf_range(0.96, 1.04))


func set_world_biome(biome_id: String) -> void:
	_current_biome_id = biome_id
	var path := str(BIOME_AMBIENCE_PATHS.get(biome_id, THEME_AMBIENCE_PATHS.get(_pack_biome_theme(biome_id), BIOME_AMBIENCE_PATHS["starter_conservatory"])))
	var next_stream := _load_audio_stream(path)
	if next_stream is AudioStreamOggVorbis:
		(next_stream as AudioStreamOggVorbis).loop = true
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


func _pack_biome_theme(pack_id: String) -> String:
	if _biome_theme_cache.has(pack_id):
		return str(_biome_theme_cache[pack_id])
	var theme := ""
	var manifest_path := "res://assets/packs/%s/pack_manifest.json" % pack_id
	if pack_id.is_valid_filename() and FileAccess.file_exists(manifest_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
		if parsed is Dictionary:
			theme = str((parsed as Dictionary).get("biome_theme", ""))
	_biome_theme_cache[pack_id] = theme
	return theme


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
	var target_db := AMBIENCE_DUCK_DB if _duck_timer > 0.0 else AMBIENCE_TARGET_DB
	if DisplayServer.get_name() == "headless":
		_ambience_player.volume_db = target_db
	else:
		_fade_ambience_to(target_db, 0.65)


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


func _remove_voice_at(idx: int) -> void:
	var last := _voice_count - 1
	if idx < last:
		_v_kind[idx] = _v_kind[last]
		_v_freq[idx] = _v_freq[last]
		_v_dur[idx] = _v_dur[last]
		_v_amp[idx] = _v_amp[last]
		_v_t[idx] = _v_t[last]
		_v_delay[idx] = _v_delay[last]
		_v_lp[idx] = _v_lp[last]
		_v_prev_lp[idx] = _v_prev_lp[last]
	_voice_count = maxi(0, last)


func _evict_sfx_voices() -> void:
	if _voice_count >= MAX_VOICES:
		_remove_voice_at(0)


func _spawn_voice(freq: float, dur: float, amp: float, delay: float = 0.0) -> void:
	_evict_sfx_voices()
	var idx := _voice_count
	_v_kind[idx] = 0
	_v_freq[idx] = freq
	_v_dur[idx] = dur
	_v_amp[idx] = amp
	_v_t[idx] = 0.0
	_v_delay[idx] = delay
	_v_lp[idx] = 0.0
	_v_prev_lp[idx] = 0.0
	_voice_count += 1


func _spawn_brush_dab(amp: float, delay: float = 0.0) -> void:
	_evict_sfx_voices()
	var idx := _voice_count
	_v_kind[idx] = 1
	_v_freq[idx] = 0.0
	_v_dur[idx] = BRUSH_DAB_DUR
	_v_amp[idx] = amp
	_v_t[idx] = 0.0
	_v_delay[idx] = delay
	_v_lp[idx] = 0.0
	_v_prev_lp[idx] = 0.0
	_voice_count += 1
