extends RefCounted
## Fades the top-row HUD pills after a quick streak of fills so the picture gets more room.
## Animates each pill's self_modulate:a and its content HBox's modulate:a in one tween,
## leaving each pill's own modulate untouched for entrance and finish dimming.

const FILLS_TO_FADE := 3
const FILL_GAP_SEC := 1.5
const FADE_ALPHA := 0.25
const FADE_OUT_SEC := 0.4
const FADE_IN_SEC := 0.15

var _host: Node = null
var _pills: Array[Control] = []
var _contents: Array[Control] = []
var _tween: Tween = null
var _fill_count: int = 0
var _time_since_fill: float = 0.0
var _faded: bool = false
var _target_alpha: float = 1.0


func setup(host: Node, pills: Array[Control], contents: Array[Control]) -> void:
	cleanup()
	_host = host
	_pills = []
	for p in pills:
		if p != null:
			_pills.append(p)
	_contents = []
	for c in contents:
		if c != null:
			_contents.append(c)
	_apply_alpha(1.0)


func is_faded() -> bool:
	return _faded


func is_dimmed_or_fading() -> bool:
	if _faded:
		return true
	if _tween != null and _tween.is_valid() and _target_alpha < 0.999:
		return true
	for p in _pills:
		if is_instance_valid(p) and p.self_modulate.a < 0.999:
			return true
	for c in _contents:
		if is_instance_valid(c) and c.modulate.a < 0.999:
			return true
	return false


func record_fill(allowed: bool, reduced_motion: bool) -> void:
	if not allowed:
		reset()
		return
	if _fill_count > 0 and _time_since_fill > FILL_GAP_SEC:
		_fill_count = 0
	_time_since_fill = 0.0
	_fill_count += 1
	if _fill_count >= FILLS_TO_FADE and not _faded:
		_faded = true
		_animate_to(FADE_ALPHA, FADE_OUT_SEC, reduced_motion)


func tick(delta: float, allowed: bool, reduced_motion: bool) -> void:
	if not allowed:
		if _fill_count > 0 or _time_since_fill > 0.0 or is_dimmed_or_fading():
			reset()
		return
	if _fill_count <= 0 and not _faded:
		return
	_time_since_fill += maxf(0.0, delta)
	if _time_since_fill >= FILL_GAP_SEC:
		_fill_count = 0
		_time_since_fill = 0.0
		if _faded:
			_faded = false
			_animate_to(1.0, FADE_IN_SEC, reduced_motion)


## Brings faded buttons back smoothly (0.15 s, or instantly with Gentle Motion)
## and clears the fill streak.
func wake(reduced_motion: bool) -> void:
	_fill_count = 0
	_time_since_fill = 0.0
	if not is_dimmed_or_fading():
		_faded = false
		return
	_faded = false
	# Already on the way back: one tap can arrive as a touch and a mouse press.
	if not reduced_motion and _tween != null and _tween.is_valid() and _target_alpha >= 0.999:
		return
	_animate_to(1.0, FADE_IN_SEC, reduced_motion)


## Immediately kills any fade tween, resets streak state, and restores opacity to 1.0.
func reset() -> void:
	_kill_tween()
	_fill_count = 0
	_time_since_fill = 0.0
	_faded = false
	_target_alpha = 1.0
	_apply_alpha(1.0)


func cleanup() -> void:
	reset()
	_host = null
	_pills.clear()
	_contents.clear()


func has_point(screen_pos: Vector2) -> bool:
	for p in _pills:
		if is_instance_valid(p) and p.is_visible_in_tree() and p.get_global_rect().has_point(screen_pos):
			return true
	return false


func _animate_to(alpha: float, duration: float, reduced_motion: bool) -> void:
	_kill_tween()
	_target_alpha = alpha
	if reduced_motion or duration <= 0.0 or _host == null or not is_instance_valid(_host) or not _host.is_inside_tree():
		_apply_alpha(alpha)
		return
	_tween = _host.create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for p in _pills:
		if is_instance_valid(p):
			_tween.tween_property(p, "self_modulate:a", alpha, duration)
	for c in _contents:
		if is_instance_valid(c):
			_tween.tween_property(c, "modulate:a", alpha, duration)


func _apply_alpha(alpha: float) -> void:
	for p in _pills:
		if is_instance_valid(p):
			p.self_modulate.a = alpha
	for c in _contents:
		if is_instance_valid(c):
			c.modulate.a = alpha


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
