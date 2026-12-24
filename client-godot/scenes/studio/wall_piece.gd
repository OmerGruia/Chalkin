class_name WallPiece extends Control
## One finished painting on the My Studio wall: its frame and its name underneath.
## The whole piece is a button; it grows large when tapped.

const SIDE := 5.0 # room for the frame's shadow
const TITLE_GAP := 9.0
const TITLE_H := 26.0

var frame: FramedArt
var _title: Label


func _init(p_tier: int, title: String, tex: Texture2D, tokens: Dictionary, width: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame = FramedArt.new(p_tier)
	frame.set_art(tex)
	add_child(frame)
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.text = title
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_serif_title(_title, 15 if width < 200.0 else 17)
	_title.add_theme_color_override("font_color", tokens["text"])
	add_child(_title)
	custom_minimum_size.y = _height_at(width)
	resized.connect(_place)


func _height_at(width: float) -> float:
	return FramedArt.height_for(maxf(40.0, width - SIDE * 2.0), frame.art_aspect) + SIDE + TITLE_GAP + TITLE_H + 6.0


func _place() -> void:
	var w := size.x - SIDE * 2.0
	frame.position = Vector2(SIDE, SIDE)
	frame.size = Vector2(w, FramedArt.height_for(w, frame.art_aspect))
	_title.position = Vector2(0.0, frame.position.y + frame.size.y + TITLE_GAP)
	_title.size = Vector2(size.x, TITLE_H)
	var want := _height_at(size.x)
	if absf(custom_minimum_size.y - want) > 1.0:
		set_deferred("custom_minimum_size", Vector2(0.0, want))
