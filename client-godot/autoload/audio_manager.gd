extends Node
## Music, ambience and every sound effect.
## "Music" (ambience and phrases) and "Painting Sounds" have separate 0..100 levels:
## GameState.music_volume (kept in sync with ambient_enabled) and GameState.sound_volume
## with quick mute GameState.muted. Effects come from scripts/build_sounds.py
## and share one scale with the music, D major pentatonic.

const STREAK_RESET_SEC := 1.8
const FILL_NOTE_COOLDOWN_SEC := 0.042
const AMBIENCE_TARGET_DB := -7.0
const AMBIENCE_DUCK_DB := -16.0
const SILENT_DB := -60.0
const BUTTON_TAP_DEBOUNCE_SEC := 0.12
const NOTE_VOICES := 12
const NOTE_DB := -5.0
const NOTE_RING_SEC := 0.45
## A tiny detune keeps repeated notes alive; 4 cents is below what clashes.
const MAX_DETUNE_CENTS := 4.0
## Notes climb to the top, then wander inside the highest five.
const WANDER_FROM := 3
const PHRASE_GAP_SEC := Vector2(20.0, 45.0)
const PHRASE_MEMORY := 3

const NOTE_PATHS := [
	"res://assets/audio/note_0.wav", # D5
	"res://assets/audio/note_1.wav", # E5
	"res://assets/audio/note_2.wav", # F#5
	"res://assets/audio/note_3.wav", # A5
	"res://assets/audio/note_4.wav", # B5
	"res://assets/audio/note_5.wav", # D6
	"res://assets/audio/note_6.wav", # E6
	"res://assets/audio/note_7.wav", # F#6
]
const NOTE_DAB_PATH := "res://assets/audio/note_dab.wav"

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
	"res://assets/audio/zen_phrase_4.ogg",
	"res://assets/audio/zen_phrase_5.ogg",
	"res://assets/audio/zen_phrase_6.ogg",
	"res://assets/audio/zen_phrase_7.ogg",
	"res://assets/audio/zen_phrase_8.ogg",
	"res://assets/audio/zen_phrase_9.ogg",
]

const SFX_DIR := "res://assets/audio/"
const FOLEY_BUTTON_TAP_PATH := "res://assets/audio/foley_button_tap.wav"
const FOLEY_WAX_SEAL_PATH := "res://assets/audio/foley_wax_seal.wav"
const STINGER_COMPLETE_PATH := "res://assets/audio/stinger_complete.ogg"

## Fill notes: a polyphonic player starts each one at once, however many still ring.
var _note_player: AudioStreamPlayer
var _notes: Array[AudioStream] = []
var _note_dab: AudioStream = null
var _sound_id: String = ""
var _preview_serial: int = 0
var _note_ends: Array[float] = []
var _streak_idx: int = 0
var _wandering: bool = false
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
var _next_zen_phrase_in: float = 6.0
var _recent_phrases: Array[int] = []
var _music_hold: float = 0.0
var _music_tween: Tween
## The player is listening to something else: keep the effects, leave out the music.
var _other_audio: bool = false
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
	_use_sound(GameState.active_sound if GameState != null else "classic")
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = NOTE_VOICES * 4 # shop sounds ring up to 1.8 s
	_note_player = AudioStreamPlayer.new()
	_note_player.stream = poly
	_note_player.bus = "SFX"
	add_child(_note_player)
	sync_bus_volumes()
	if is_sound_on():
		_note_player.play()

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	_ambience_player.volume_db = SILENT_DB
	add_child(_ambience_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.volume_db = -10.0
	add_child(_music_player)

	for _i in range(6):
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
		GameState.settings_changed.connect(_sync_sound)

	set_world_biome(_current_biome_id)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_app_paused = true
			if _ambience_tween != null and _ambience_tween.is_valid():
				_ambience_tween.kill()
				_ambience_tween = null
			if _note_player != null and is_instance_valid(_note_player):
				_note_player.stop()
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
			if _note_player != null and is_instance_valid(_note_player) and is_sound_on() and not _note_player.playing:
				_note_player.play()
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
	if GameState != null and GameState.settings_changed.is_connected(_sync_sound):
		GameState.settings_changed.disconnect(_sync_sound)
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = null
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null
	_notes.clear()
	_note_dab = null
	_target_biome_stream = null
	for p in [_note_player, _ambience_player, _music_player, _stinger_player]:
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


static func volume_to_db(vol: int) -> float:
	var clamped := clampi(vol, 0, 100)
	return SILENT_DB if clamped <= 0 else linear_to_db(float(clamped) / 100.0)


## Buses follow the levels. Another app playing does not mute them: the players fade out.
func _apply_bus_volume(bus_name: String, vol: int, muted: bool = false) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampi(vol, 0, 100)
	AudioServer.set_bus_mute(idx, muted or clamped <= 0)
	AudioServer.set_bus_volume_db(idx, volume_to_db(clamped))


func sync_bus_volumes() -> void:
	_ensure_audio_buses()
	var m_vol := 0 if not GameState.ambient_enabled else GameState.music_volume
	_apply_bus_volume("Music", m_vol)
	_apply_bus_volume("Ambience", m_vol)
	var s_vol := GameState.sound_volume
	var s_muted := not is_sound_on()
	_apply_bus_volume("SFX", s_vol, s_muted)
	_apply_bus_volume("Foley", s_vol, s_muted)


## Live preview during slider drag: changes only the Music and Ambience buses.
func set_music_bus_volume(vol: int) -> void:
	_ensure_audio_buses()
	_apply_bus_volume("Music", vol)
	_apply_bus_volume("Ambience", vol)


## Live preview during slider drag: changes only the SFX and Foley buses.
func set_sound_bus_volume(vol: int) -> void:
	_ensure_audio_buses()
	_apply_bus_volume("SFX", vol)
	_apply_bus_volume("Foley", vol)


func is_music_on() -> bool:
	return GameState.ambient_enabled and GameState.music_volume > 0 and not _other_audio


func is_sound_on() -> bool:
	return not GameState.muted and GameState.sound_volume > 0


## Plays a single note at the current sound level (none when muted or at 0).
func play_volume_note() -> void:
	if not is_sound_on():
		return
	if _note_player != null and not _note_player.playing and not _app_paused:
		_note_player.play()
	_play_note(3, 0.0)


## iOS says whether another app is playing (its "secondary audio should be silenced" hint).
func set_other_audio(playing: bool) -> void:
	if _other_audio == playing:
		return
	_other_audio = playing
	_sync_ambience_state()


func _process(delta: float) -> void:
	if _app_paused:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_note_time > STREAK_RESET_SEC:
		_streak_idx = 0
		_wandering = false

	if _music_hold > 0.0:
		_music_hold -= delta
	elif is_music_on():
		_next_zen_phrase_in -= delta
		if _next_zen_phrase_in <= 0.0:
			var length := _trigger_zen_phrase()
			_next_zen_phrase_in = length + randf_range(PHRASE_GAP_SEC.x, PHRASE_GAP_SEC.y)

	if _duck_timer > 0.0:
		_duck_timer -= delta
		if _duck_timer <= 0.0 and is_music_on() and not _ambience_crossfading and _ambience_player != null and _ambience_player.playing:
			if DisplayServer.get_name() == "headless":
				_ambience_player.volume_db = AMBIENCE_TARGET_DB
			else:
				_fade_ambience_to(AMBIENCE_TARGET_DB, 1.2)


# ---------------------------------------------------------------- painting

## The files of a coloring sound: eight notes, then the soft dab under each fill.
static func sound_paths(sound_id: String) -> Array[String]:
	var out: Array[String] = []
	if sound_id == "classic":
		out.assign(NOTE_PATHS)
		out.append(NOTE_DAB_PATH)
	else:
		for i in range(NOTE_PATHS.size()):
			out.append("%sfill_%s/note_%d.wav" % [SFX_DIR, sound_id, i])
		out.append("%sfill_%s/dab.wav" % [SFX_DIR, sound_id])
	return out


func _use_sound(sound_id: String) -> void:
	_sound_id = sound_id
	_notes.clear()
	for path in sound_paths(sound_id):
		_notes.append(_load_audio_stream(path))
	_note_dab = _notes.pop_back()


func _sync_sound() -> void:
	if _sound_id != GameState.active_sound:
		_use_sound(GameState.active_sound)


## Five rising notes of a sound the player may not own. A new preview ends the last one.
func preview_sound(sound_id: String, wait_sec: float = 0.0) -> void:
	_preview_serial += 1
	var serial := _preview_serial
	if wait_sec > 0.0:
		await get_tree().create_timer(wait_sec).timeout
	var paths := sound_paths(sound_id)
	for i in range(5):
		if not is_sound_on() or serial != _preview_serial or not is_inside_tree() or _note_player == null:
			return
		if not _note_player.playing and not _app_paused:
			_note_player.play()
		if _note_player.playing:
			var playback := _note_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
			var stream := _load_audio_stream(paths[i])
			if playback != null and stream != null:
				playback.play_stream(stream, 0.0, NOTE_DB)
		await get_tree().create_timer(0.17).timeout


## Overlapping notes share the room: each one still ringing takes 1.2 dB off the next.
func _play_note(idx: int, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _note_player == null or not _note_player.playing or idx >= _notes.size() or _notes[idx] == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_note_ends = _note_ends.filter(func(t: float) -> bool: return t > now)
	if _note_ends.size() >= NOTE_VOICES:
		return
	var playback := _note_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	playback.play_stream(_notes[idx], 0.0, NOTE_DB + volume_db - 1.2 * minf(6.0, _note_ends.size()), pitch)
	_note_ends.append(now + NOTE_RING_SEC)


func play_fill_note() -> void:
	if not is_sound_on():
		return
	if _note_player != null and not _note_player.playing and not _app_paused:
		_note_player.play()
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_fill_note_time < FILL_NOTE_COOLDOWN_SEC:
		return
	_last_fill_note_time = now
	if now - _last_note_time > STREAK_RESET_SEC:
		_streak_idx = 0
		_wandering = false
	_last_note_time = now
	_play_note(_streak_idx, 0.0, pow(2.0, randf_range(-MAX_DETUNE_CENTS, MAX_DETUNE_CENTS) / 1200.0))
	_streak_idx = next_note_index(_streak_idx)
	if _note_dab != null and _note_player != null and _note_player.playing:
		var playback := _note_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
		if playback != null:
			playback.play_stream(_note_dab, 0.0, NOTE_DB, randf_range(0.92, 1.08))


## One step up until the top five notes, then small steps inside them; never the same twice.
func next_note_index(idx: int) -> int:
	var top := NOTE_PATHS.size() - 1
	if idx < WANDER_FROM:
		return idx + 1
	if idx >= top:
		_wandering = true
	if _wandering:
		var options: Array[int] = []
		for step: int in [-2, -1, 1, 2]:
			if idx + step >= WANDER_FROM and idx + step <= top:
				options.append(idx + step)
		return options.pick_random()
	return idx + 1


func play_swatch_complete() -> void:
	if not is_sound_on():
		return
	if _note_player != null and not _note_player.playing and not _app_paused:
		_note_player.play()
	_last_note_time = Time.get_ticks_msec() / 1000.0
	var root := mini(_streak_idx, _notes.size() - 1)
	_play_note(root, -1.0)
	_play_note(root, -2.5, 1.4983)


func play_swatch_pick() -> void:
	_play_sfx("ui_pick", -9.0)


func play_error_tap() -> void:
	_play_sfx("ui_tock", -5.0, randf_range(0.97, 1.03))


func play_undo() -> void:
	_play_sfx("ui_undo", -7.0)


func play_redo() -> void:
	_play_sfx("ui_redo", -7.0)


func play_clear() -> void:
	_play_sfx("ui_clear", -5.0)


func play_hint() -> void:
	_play_sfx("hint_shimmer", -6.0)


func play_out_of_hints() -> void:
	_play_sfx("hint_empty", -5.0)


func play_milestone(quarter: int) -> void:
	_play_sfx("milestone_%d" % clampi(quarter, 1, 3), -5.0)


# ---------------------------------------------------------------- the finish

## Keeps phrases quiet for `sec`, fading out one that is playing.
func hold_music(sec: float) -> void:
	_music_hold = maxf(_music_hold, sec)
	_next_zen_phrase_in = maxf(_next_zen_phrase_in, PHRASE_GAP_SEC.x)
	if _music_player == null or not _music_player.playing:
		return
	if DisplayServer.get_name() == "headless":
		_music_player.stop()
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", SILENT_DB, 0.9)
	_music_tween.tween_callback(_music_player.stop)


func play_art_reveal() -> void:
	_play_sfx("art_reveal", -5.0)


func play_canvas_complete() -> void:
	hold_music(12.0)
	if not is_sound_on():
		return
	var stinger := _load_audio_stream(STINGER_COMPLETE_PATH)
	if stinger != null and _stinger_player != null:
		_stinger_player.stream = stinger
		_stinger_player.pitch_scale = 1.0
		_stinger_player.play()
		# Briefly duck ambient bed so completion stinger reads clearly
		_duck_timer = maxf(2.4, stinger.get_length())
		if _ambience_player != null and _ambience_player.playing and is_music_on():
			if DisplayServer.get_name() == "headless":
				_ambience_player.volume_db = AMBIENCE_DUCK_DB
			else:
				_fade_ambience_to(AMBIENCE_DUCK_DB, 0.18)


func play_confetti() -> void:
	_play_sfx("confetti_puff", -6.0)


func play_ready_chime() -> void:
	_play_sfx("ready_chime", -5.0)


func play_wax_seal() -> void:
	_play_foley(FOLEY_WAX_SEAL_PATH, randf_range(0.97, 1.03))


func play_wax_pour() -> void:
	_play_sfx("wax_pour", -6.0)


func play_wax_stamp() -> void:
	_play_sfx("wax_stamp", -2.0, randf_range(0.98, 1.02))


func play_wax_reveal() -> void:
	_play_sfx("wax_reveal", -5.0)


# ---------------------------------------------------------------- shop and settings

## One plink per step while a coin counter runs; the pitch rises gently.
func play_coin_tick(step: int) -> void:
	_play_sfx("coin_plink", -10.0, 1.0 + 0.012 * float(mini(step, 12)))


func play_coin_gain() -> void:
	_play_sfx("coin_gain", -6.0)


func play_coin_spend() -> void:
	_play_sfx("coin_spend", -6.0)


func play_switch(on: bool) -> void:
	_play_sfx("switch_on" if on else "switch_off", -5.0)


func play_gift() -> void:
	_play_sfx("gift_rustle", -5.0)


func play_unlock_arpeggio() -> void:
	_play_sfx("unlock_arpeggio", -5.0)


## Something was unlocked without its own window: seal, then the arpeggio.
func play_unlock() -> void:
	play_wax_seal()
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	get_tree().create_timer(0.22).timeout.connect(play_unlock_arpeggio)


func play_button_tap() -> void:
	# UITheme feedback plays on button_down and many pressed handlers call this again: one tap, one sound.
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_button_tap_time < BUTTON_TAP_DEBOUNCE_SEC:
		return
	_last_button_tap_time = now
	_play_foley(FOLEY_BUTTON_TAP_PATH, randf_range(0.96, 1.04))


func _play_sfx(sound: String, volume_db: float, pitch: float = 1.0) -> void:
	_play_foley(SFX_DIR + sound + ".wav", pitch, volume_db)


func _play_foley(res_path: String, pitch: float = 1.0, volume_db: float = -5.0) -> void:
	if not is_sound_on() or _foley_players.is_empty():
		return
	var sfx := _load_audio_stream(res_path)
	if sfx == null:
		return
	# A free player first, so a long chime is not cut by the next tap.
	var fp: AudioStreamPlayer = null
	for i in range(_foley_players.size()):
		var other := _foley_players[(_foley_rr_idx + i) % _foley_players.size()]
		if not other.playing:
			fp = other
			_foley_rr_idx = (_foley_rr_idx + i + 1) % _foley_players.size()
			break
	if fp == null:
		fp = _foley_players[_foley_rr_idx]
		_foley_rr_idx = (_foley_rr_idx + 1) % _foley_players.size()
	fp.stream = sfx
	fp.pitch_scale = pitch
	fp.volume_db = volume_db
	fp.play()


func _stop_effects() -> void:
	if _stinger_player != null and _stinger_player.playing:
		_stinger_player.stop()
	for fp in _foley_players:
		if fp.playing:
			fp.stop()
	if _note_player != null and _note_player.playing:
		_note_player.stop()
	_note_ends.clear()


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
	sync_bus_volumes()
	if _ambience_player == null:
		return
	if not is_sound_on():
		_stop_effects()
	elif _note_player != null and not _note_player.playing and not _app_paused:
		_note_player.play()
	if not is_music_on():
		_ambience_crossfading = false
		if _music_tween != null and _music_tween.is_valid():
			_music_tween.kill()
		_music_tween = null
		if _music_player != null and _music_player.playing:
			_music_player.stop()
		if DisplayServer.get_name() == "headless" or GameState.music_volume <= 0 or not GameState.ambient_enabled:
			if _ambience_tween != null and _ambience_tween.is_valid():
				_ambience_tween.kill()
			_ambience_tween = null
			_ambience_player.volume_db = SILENT_DB
			_ambience_player.stop()
		elif _ambience_player.playing:
			_fade_ambience_to(SILENT_DB, 0.4, func() -> void:
				if is_instance_valid(_ambience_player) and not is_music_on():
					_ambience_player.stop()
			)
		return

	if _app_paused:
		return # coming back starts it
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


## Starts a phrase that was not one of the last three. Returns its length.
func _trigger_zen_phrase() -> float:
	if not is_music_on() or _music_player == null or _music_player.playing:
		return 0.0
	var idx := pick_phrase()
	var stream := _load_audio_stream(ZEN_PHRASE_PATHS[idx])
	if stream == null:
		return 0.0
	_music_player.stream = stream
	_music_player.volume_db = -8.0
	_music_player.play()
	return stream.get_length()


func pick_phrase() -> int:
	var options: Array[int] = []
	for i in range(ZEN_PHRASE_PATHS.size()):
		if not _recent_phrases.has(i):
			options.append(i)
	var idx: int = options.pick_random()
	_recent_phrases.append(idx)
	if _recent_phrases.size() > PHRASE_MEMORY:
		_recent_phrases.pop_front()
	return idx
