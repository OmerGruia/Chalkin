class_name CreateDemo extends Control
## Shows what Create does: a photo, the same picture as numbers, and the finished
## painting washing in from the bottom. It loops. With Gentle Motion the three pictures
## stand side by side instead.

const DIR := "res://assets/create_demo/"
const STEPS := ["Your photo", "By numbers", "Painted by you"]
const HOLD := [1.5, 1.6, 2.4]
const FADE := 0.55
const WASH := 1.5

var _tokens: Dictionary
var _pics: Array[RoundedArt] = []
var _wash: Control = null
var _labels: Array[Label] = []
var _dots: Array[Panel] = []
var _loop: Tween = null
var _still := false


func _init(tokens: Dictionary, height: float, still: bool) -> void:
	name = "CreateDemo"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tokens = tokens
	_still = still
	custom_minimum_size = Vector2(height * 0.75, height + 30.0)
	for i in range(3):
		var art := RoundedArt.new(RoundedArt.all(12.0))
		art.texture = load(DIR + ["photo", "numbers", "painted"][i] + ".webp")
		_pics.append(art)
		if i == 2 and not still:
			_wash = Control.new()
			_wash.clip_contents = true
			_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_wash)
			_wash.add_child(art)
		else:
			add_child(art)
		var l := Label.new()
		l.text = STEPS[i]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", tokens["text_muted"])
		add_child(l)
		_labels.append(l)
	resized.connect(_place)
	if not still:
		_show_step(0)


func _place() -> void:
	var h := size.y - 30.0
	if _still:
		var gap := 8.0
		var w := minf((size.x - gap * 2.0) / 3.0, h * 0.75)
		var x := (size.x - w * 3.0 - gap * 2.0) * 0.5
		for i in range(3):
			_pics[i].position = Vector2(x + i * (w + gap), (h - w / 0.75) * 0.5)
			_pics[i].size = Vector2(w, w / 0.75)
			_labels[i].position = Vector2(_pics[i].position.x, _pics[i].position.y + _pics[i].size.y + 6.0)
			_labels[i].size = Vector2(w, 20)
			_labels[i].add_theme_font_size_override("font_size", 11 if w < 110.0 else 13)
			_labels[i].clip_text = false
		return
	var w := h * 0.75
	var at := Vector2((size.x - w) * 0.5, 0.0)
	for i in range(2):
		_pics[i].position = at
		_pics[i].size = Vector2(w, h)
	_place_wash(float(_wash.get_meta("t")) if _wash.has_meta("t") else 0.0)
	for l in _labels:
		l.position = Vector2(0.0, h + 8.0)
		l.size = Vector2(size.x, 20.0)


## 0: nothing painted. 1: the whole picture.
func _place_wash(t: float) -> void:
	_wash.set_meta("t", t)
	var h := size.y - 30.0
	var w := h * 0.75
	var top := h * (1.0 - t)
	_wash.position = Vector2((size.x - w) * 0.5, top)
	_wash.size = Vector2(w, h - top)
	_pics[2].position = Vector2(0.0, -top)
	_pics[2].size = Vector2(w, h)


func _show_step(step: int) -> void:
	for i in range(3):
		_labels[i].modulate.a = 1.0 if i == step else 0.0


func _swap_label(from: int, to: int, tw: Tween) -> void:
	tw.parallel().tween_property(_labels[from], "modulate:a", 0.0, 0.2)
	tw.parallel().tween_property(_labels[to], "modulate:a", 1.0, 0.25).set_delay(0.2)


func _ready() -> void:
	if _still or DisplayServer.get_name() == "headless":
		return
	_pics[1].modulate.a = 0.0
	_place_wash(0.0)
	_loop = create_tween().set_loops()
	_loop.tween_interval(HOLD[0])
	_loop.tween_property(_pics[1], "modulate:a", 1.0, FADE).set_trans(Tween.TRANS_SINE)
	_swap_label(0, 1, _loop)
	_loop.tween_interval(HOLD[1])
	_loop.tween_method(_place_wash, 0.0, 1.0, WASH).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swap_label(1, 2, _loop)
	_loop.tween_interval(HOLD[2])
	# Back to the photo: hidden under the painting, then the painting fades.
	_loop.tween_callback(func() -> void: _pics[1].modulate.a = 0.0)
	_loop.tween_property(_wash, "modulate:a", 0.0, FADE)
	_swap_label(2, 0, _loop)
	_loop.tween_callback(func() -> void:
		_place_wash(0.0)
		_wash.modulate.a = 1.0
	)
