extends Node

const SAMPLE_RATE := 44100.0
const STREAK_RESET_SEC := 1.8
const AMBIENT_PAD_AMP := 0.025
const BRUSH_DAB_DUR := 0.022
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

	var pad_target := 1.0 if (GameState.ambient_enabled and not GameState.muted) else 0.0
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
			if v.get("kind", "marimba") == "dab":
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
				# Fundamental + subtle 4th harmonic wood-bar overtone that decays faster
				var overtone := sin(TAU * freq * 4.0 * t) * 0.18 * exp(-t * 24.0)
				var sample := (sin(TAU * freq * t) + overtone) * env * amp
				mix += sample
			v["t"] = t + dt
			i -= 1

		# Subtle conservatory warm harmonic air pad (-28 dB / ~0.025 amp)
		_pad_gain = lerpf(_pad_gain, pad_target, 0.0015)
		if _pad_gain > 0.0005:
			_pad_phase_a = fmod(_pad_phase_a + 261.63 * dt, 1.0) # C4
			_pad_phase_b = fmod(_pad_phase_b + 392.00 * dt, 1.0) # G4
			_pad_phase_c = fmod(_pad_phase_c + 659.25 * dt, 1.0) # E5
			_pad_lfo_phase = fmod(_pad_lfo_phase + 0.11 * dt, 1.0)
			var breathe := 0.72 + 0.28 * sin(TAU * _pad_lfo_phase)
			_pad_air_lp = lerpf(_pad_air_lp, randf_range(-1.0, 1.0), 0.03)
			var harmonic := (
				sin(TAU * _pad_phase_a) * 0.50
				+ sin(TAU * _pad_phase_b) * 0.30
				+ sin(TAU * _pad_phase_c) * 0.14
				+ _pad_air_lp * 0.18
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


func _spawn_voice(freq: float, dur: float, amp: float, delay: float = 0.0) -> void:
	if _voices.size() >= 12:
		_voices.pop_front()
	_voices.append({
		"kind": "marimba",
		"freq": freq,
		"dur": dur,
		"amp": amp,
		"t": 0.0,
		"delay": delay,
	})


func _spawn_brush_dab(amp: float) -> void:
	if _voices.size() >= 12:
		_voices.pop_front()
	_voices.append({
		"kind": "dab",
		"dur": BRUSH_DAB_DUR,
		"amp": amp,
		"t": 0.0,
		"lp": 0.0,
		"prev_lp": 0.0,
	})
