extends Node

const SAMPLE_RATE := 44100.0
const STREAK_RESET_SEC := 1.8
const AMBIENT_PAD_AMP := 0.025
const BRUSH_DAB_DUR := 0.022
const PAGE_TURN_DUR := 0.14
const BUTTON_TAP_DUR := 0.014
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
# D-major pentatonic scale for sparse breathing felt-piano / harp phrases
const ZEN_D_PENTATONIC_HZ := [
	293.66, # D4
	329.63, # E4
	369.99, # F#4
	440.00, # A4
	493.88, # B4
	587.33, # D5
	659.25, # E5
]
const BIOME_TONES := {
	"starter_conservatory": {
		"freqs": Vector3(293.66, 440.00, 739.99), # D4, A4, F#5
		"lfo_hz": 0.11,
		"air": 0.22,
	},
	"paid_brass_observatory": {
		"freqs": Vector3(220.00, 329.63, 493.88), # A3, E4, B4
		"lfo_hz": 0.09,
		"air": 0.26,
	},
	"paid_lantern_archipelago": {
		"freqs": Vector3(196.00, 293.66, 493.88), # G3, D4, B4
		"lfo_hz": 0.075,
		"air": 0.16,
	},
}

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _voices: Array[Dictionary] = []
var _streak_idx: int = 0
var _last_note_time: float = -10.0
var _pad_phase_a: float = 0.0
var _pad_phase_b: float = 0.0
var _pad_phase_c: float = 0.0
var _pad_lfo_phase: float = 0.0
var _pad_gain: float = 0.0
var _pad_air_lp: float = 0.0
var _pad_freqs: Vector3 = Vector3(293.66, 440.00, 739.99)
var _target_pad_freqs: Vector3 = Vector3(293.66, 440.00, 739.99)
var _pad_lfo_hz: float = 0.11
var _target_pad_lfo_hz: float = 0.11
var _pad_air_amt: float = 0.22
var _target_pad_air_amt: float = 0.22
var _next_zen_phrase_in: float = 4.2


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


func _process(delta: float) -> void:
	if _playback == null:
		return

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_note_time > STREAK_RESET_SEC:
		_streak_idx = 0

	var frames_avail := _playback.get_frames_available()
	if frames_avail <= 0:
		return

	if GameState.muted:
		_voices.clear()
	elif not GameState.ambient_enabled:
		for vi in range(_voices.size() - 1, -1, -1):
			if str(_voices[vi].get("kind", "")) == "felt":
				_voices.remove_at(vi)

	var pad_target := 1.0 if (GameState.ambient_enabled and not GameState.muted) else 0.0
	if pad_target > 0.0:
		_next_zen_phrase_in -= delta
		if _next_zen_phrase_in <= 0.0:
			_trigger_zen_phrase()
			_next_zen_phrase_in = randf_range(5.5, 9.5)

	_pad_freqs = _pad_freqs.lerp(_target_pad_freqs, clampf(delta * 1.4, 0.0, 1.0))
	_pad_lfo_hz = lerpf(_pad_lfo_hz, _target_pad_lfo_hz, clampf(delta * 1.4, 0.0, 1.0))
	_pad_air_amt = lerpf(_pad_air_amt, _target_pad_air_amt, clampf(delta * 1.4, 0.0, 1.0))

	if _voices.is_empty() and pad_target <= 0.0 and _pad_gain < 0.0005:
		_pad_gain = 0.0
		var silent_buf := PackedVector2Array()
		silent_buf.resize(frames_avail)
		silent_buf.fill(Vector2.ZERO)
		_playback.push_buffer(silent_buf)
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
			elif kind == "page_turn":
				# 140ms soft band-limited filtered noise swish simulating heavy cotton folio paper
				var raw_noise := randf_range(-1.0, 1.0)
				var lp: float = lerpf(float(v.get("lp", 0.0)), raw_noise, 0.18)
				var hp: float = lp - float(v.get("prev_lp", 0.0)) * 0.64
				v["lp"] = lp
				v["prev_lp"] = lp
				var swish_env := sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 6.5)
				mix += hp * swish_env * amp
			elif kind == "button_tap":
				# 14ms warm wooden-tap / soft paper click
				var tap_env := clampf(t / 0.0015, 0.0, 1.0) * exp(-t * 230.0)
				var wood := sin(TAU * 380.0 * t) * 0.60 + sin(TAU * 760.0 * t) * 0.25
				var click_noise := randf_range(-1.0, 1.0)
				var lp: float = lerpf(float(v.get("lp", 0.0)), click_noise, 0.28)
				v["lp"] = lp
				mix += (wood + lp * 0.35) * tap_env * amp
			elif kind == "felt":
				var freq: float = v["freq"]
				var felt_attack := clampf(t / 0.018, 0.0, 1.0)
				var felt_decay := exp(-t * 2.4)
				var felt_env := felt_attack * felt_decay
				var warm_overtone := sin(TAU * freq * 2.0 * t) * 0.14 * exp(-t * 5.0)
				mix += (sin(TAU * freq * t) + warm_overtone) * felt_env * amp
			else:
				var freq: float = v["freq"]
				# Marimba-like envelope: crisp attack (4ms) + warm exponential decay
				var attack := clampf(t / 0.004, 0.0, 1.0)
				var decay := exp(-t * 9.5)
				var env := attack * decay
				# Fundamental + subtle 4th harmonic wood-bar overtone that decays faster
				var overtone := sin(TAU * freq * 4.0 * t) * 0.18 * exp(-t * 24.0)
				var sample := (sin(TAU * freq * t) + overtone) * env * amp
				mix += sample
			v["t"] = t + dt
			i -= 1

		# Subtle world-aware harmonic air pad (-28 dB / ~0.025 amp)
		_pad_gain = lerpf(_pad_gain, pad_target, 0.0015)
		if _pad_gain > 0.0005:
			_pad_phase_a = fmod(_pad_phase_a + _pad_freqs.x * dt, 1.0)
			_pad_phase_b = fmod(_pad_phase_b + _pad_freqs.y * dt, 1.0)
			_pad_phase_c = fmod(_pad_phase_c + _pad_freqs.z * dt, 1.0)
			_pad_lfo_phase = fmod(_pad_lfo_phase + _pad_lfo_hz * dt, 1.0)
			var breathe := 0.72 + 0.28 * sin(TAU * _pad_lfo_phase)
			_pad_air_lp = lerpf(_pad_air_lp, randf_range(-1.0, 1.0), 0.03)
			var harmonic := (
				sin(TAU * _pad_phase_a) * 0.50
				+ sin(TAU * _pad_phase_b) * 0.30
				+ sin(TAU * _pad_phase_c) * 0.14
				+ _pad_air_lp * _pad_air_amt
			)
			mix += harmonic * breathe * AMBIENT_PAD_AMP * _pad_gain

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

	var freq: float = PENTATONIC_HZ[_streak_idx % PENTATONIC_HZ.size()]
	_streak_idx = mini(_streak_idx + 1, PENTATONIC_HZ.size() - 1)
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
	_spawn_voice(196.0, 0.14, 0.18)


func play_canvas_complete() -> void:
	if GameState.muted:
		return
	# Warm ascending C-major 9th arpeggio: C5, E5, G5, D6
	var notes := [523.25, 659.25, 783.99, 1174.66]
	for idx in range(notes.size()):
		_spawn_voice(notes[idx], 0.65, 0.24, float(idx) * 0.09)


func set_world_biome(biome_id: String) -> void:
	var tone: Dictionary = BIOME_TONES.get(biome_id, BIOME_TONES["starter_conservatory"])
	_target_pad_freqs = tone["freqs"]
	_target_pad_lfo_hz = float(tone["lfo_hz"])
	_target_pad_air_amt = float(tone["air"])


func _evict_voices_for(is_ambient: bool) -> void:
	if is_ambient:
		var felt_count := 0
		var oldest_felt := -1
		for idx in range(_voices.size()):
			if str(_voices[idx].get("kind", "")) == "felt":
				if oldest_felt == -1:
					oldest_felt = idx
				felt_count += 1
		if felt_count >= 6 and oldest_felt != -1:
			_voices.remove_at(oldest_felt)
		return
	var sfx_count := 0
	var oldest_sfx := -1
	for idx in range(_voices.size()):
		if str(_voices[idx].get("kind", "")) != "felt":
			if oldest_sfx == -1:
				oldest_sfx = idx
			sfx_count += 1
	if sfx_count >= 10 and oldest_sfx != -1:
		_voices.remove_at(oldest_sfx)


func play_page_turn() -> void:
	if GameState.muted:
		return
	_evict_voices_for(false)
	_voices.append({
		"kind": "page_turn",
		"dur": PAGE_TURN_DUR,
		"amp": 0.11,
		"t": 0.0,
		"lp": 0.0,
		"prev_lp": 0.0,
	})


func play_button_tap() -> void:
	if GameState.muted:
		return
	_evict_voices_for(false)
	_voices.append({
		"kind": "button_tap",
		"dur": BUTTON_TAP_DUR,
		"amp": 0.14,
		"t": 0.0,
		"lp": 0.0,
	})


func _trigger_zen_phrase() -> void:
	if GameState.muted or not GameState.ambient_enabled:
		return
	var note_count := randi_range(3, 5)
	var delay := 0.0
	var idx := randi_range(0, ZEN_D_PENTATONIC_HZ.size() - 1)
	for n in range(note_count):
		var freq: float = ZEN_D_PENTATONIC_HZ[idx]
		_evict_voices_for(true)
		_voices.append({
			"kind": "felt",
			"freq": freq,
			"dur": 1.45,
			"amp": 0.065,
			"t": 0.0,
			"delay": delay,
		})
		delay += randf_range(0.38, 0.65)
		idx = clampi(idx + randi_range(-2, 2), 0, ZEN_D_PENTATONIC_HZ.size() - 1)


func _spawn_voice(freq: float, dur: float, amp: float, delay: float = 0.0) -> void:
	_evict_voices_for(false)
	_voices.append({
		"kind": "marimba",
		"freq": freq,
		"dur": dur,
		"amp": amp,
		"t": 0.0,
		"delay": delay,
	})


func _spawn_brush_dab(amp: float) -> void:
	_evict_voices_for(false)
	_voices.append({
		"kind": "dab",
		"dur": BRUSH_DAB_DUR,
		"amp": amp,
		"t": 0.0,
		"lp": 0.0,
		"prev_lp": 0.0,
	})
