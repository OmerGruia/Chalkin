extends Node

const SAMPLE_RATE := 44100.0
const STREAK_RESET_SEC := 1.8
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

	if _voices.is_empty():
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
			var t: float = v["t"]
			var dur: float = v["dur"]
			if t >= dur:
				_voices.remove_at(i)
				i -= 1
				continue

			var freq: float = v["freq"]
			var amp: float = v["amp"]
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


func _spawn_voice(freq: float, dur: float, amp: float) -> void:
	if _voices.size() >= 12:
		_voices.pop_front()
	_voices.append({
		"freq": freq,
		"dur": dur,
		"amp": amp,
		"t": 0.0,
	})
