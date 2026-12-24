extends Node2D
## Two rings that open around a shape on the canvas: "here it is".

var radius := 40.0
var color := Color.WHITE
var width := 2.6
var _t := 0.0


static func show_at(parent: Node, pos: Vector2, shape_r: float, px: float, col: Color) -> void:
	var r := (load("res://scenes/canvas/shape_rings.gd") as GDScript).new() as Node2D
	r.position = pos
	r.set("radius", shape_r)
	r.set("width", 3.4 * px)
	r.set("color", col)
	r.z_index = 3
	parent.add_child(r)
	var tw := r.create_tween()
	tw.tween_method(func(v: float) -> void:
		r.set("_t", v)
		r.queue_redraw()
	, 0.0, 1.0, 1.05)
	tw.tween_callback(r.queue_free)


func _draw() -> void:
	for i in 2:
		var t := clampf((_t - 0.28 * float(i)) / 0.72, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var e := 1.0 - pow(1.0 - t, 3.0)
		var rr := radius * lerpf(0.75, 1.75, e)
		var a := sin(t * PI) if t < 0.5 else 1.0 - (t - 0.5) * 2.0
		draw_arc(Vector2.ZERO, rr, 0, TAU, 64, Color(1, 1, 1, 0.75 * a), width * 2.1, true)
		draw_arc(Vector2.ZERO, rr, 0, TAU, 64, Color(color, a), width, true)
