class_name SideFade extends Control
## Softens the left and right ends of a sideways list, only where more of it is hidden.

const W := 18.0

var _list: ScrollContainer = null
var _color := Color.WHITE
var _color_given := false
var _last := Vector2(-1, -1)


static func attach(list: ScrollContainer) -> SideFade:
	var had := list.get_node_or_null("SideFade") as SideFade
	if had != null:
		return had
	var f := SideFade.new()
	f.name = "SideFade"
	f._list = list
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(f, false, Node.INTERNAL_MODE_BACK)
	list.sort_children.connect(f._place)
	return f


func set_color(c: Color) -> void:
	_color_given = true
	_color = c
	queue_redraw()


## Without a colour of its own the fade takes the panel's behind the list, by day and by night.
func _follow_panel() -> void:
	var p := _list.get_parent()
	while p != null and not p is PanelContainer:
		p = p.get_parent()
	if p == null:
		return
	var box := (p as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	if box != null and Color(box.bg_color, 1.0) != _color:
		_color = Color(box.bg_color, 1.0)
		queue_redraw()


# The list lays its children out along with its content; this one stays put.
func _place() -> void:
	position = Vector2.ZERO
	if size != _list.size:
		size = _list.size
		queue_redraw()


func _process(_delta: float) -> void:
	if not _list.is_visible_in_tree():
		return
	_place()
	if not _color_given:
		_follow_panel()
	var bar := _list.get_h_scroll_bar()
	var now := Vector2(clampf(bar.value / W, 0.0, 1.0), clampf((bar.max_value - bar.page - bar.value) / W, 0.0, 1.0))
	if now != _last:
		_last = now
		queue_redraw()


func _draw() -> void:
	var clear := Color(_color, 0.0)
	for side in 2:
		var a: float = _last[side]
		if a <= 0.0:
			continue
		var solid := Color(_color, a)
		var x0 := 0.0 if side == 0 else size.x
		var x1 := W if side == 0 else size.x - W
		draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([solid, clear, clear, solid]))
