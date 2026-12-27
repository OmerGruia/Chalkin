class_name SideFade extends Control
## Softens the leading and trailing ends of a horizontal or vertical list, only where more is hidden.

const W := 18.0

var _list: ScrollContainer = null
var _color := Color.WHITE
var _color_given := false
var _last := Vector2(-1, -1)
var _last_vert := false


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
	var vert := _list.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
	var bar: ScrollBar = _list.get_v_scroll_bar() if vert else _list.get_h_scroll_bar()
	var now := Vector2(clampf(bar.value / W, 0.0, 1.0), clampf((bar.max_value - bar.page - bar.value) / W, 0.0, 1.0))
	if now != _last or vert != _last_vert:
		_last = now
		_last_vert = vert
		queue_redraw()


func _draw() -> void:
	var clear := Color(_color, 0.0)
	for side in 2:
		var a: float = _last[side]
		if a <= 0.0:
			continue
		var solid := Color(_color, a)
		if _last_vert:
			var y0 := 0.0 if side == 0 else size.y
			var y1 := W if side == 0 else size.y - W
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([solid, solid, clear, clear]))
		else:
			var x0 := 0.0 if side == 0 else size.x
			var x1 := W if side == 0 else size.x - W
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([solid, clear, clear, solid]))
