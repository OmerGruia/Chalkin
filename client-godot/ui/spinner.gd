class_name Spinner extends Control
## A small turning arc. With Gentle Motion it stays still.

var color := Color("#3D5A80")


func _init(diameter: float = 20.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(diameter, diameter)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _process(_delta: float) -> void:
	if is_visible_in_tree() and not GameState.reduced_motion:
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5 - 1.5
	var a := 0.0 if GameState.reduced_motion else fmod(Time.get_ticks_msec() / 1000.0 * TAU * 0.9, TAU)
	draw_arc(size * 0.5, r, 0.0, TAU, 40, Color(color, 0.18), 2.4, true)
	draw_arc(size * 0.5, r, a, a + TAU * 0.28, 16, color, 2.4, true)
