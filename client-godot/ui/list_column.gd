class_name ListColumn extends Container
## The inside of the scrolling page: an optional card on top, then the grid, with a
## margin all around. Wide pictures get rows of their own before or after the grid.
## The margins are the usual margin_* theme constants.

## Shown above the grid and scrolls away with it. May be hidden.
var top_card: Control = null:
	set(v):
		top_card = v
		queue_sort()
		update_minimum_size()

## A slim row under `top_card`, only for the page being shown.
var _row: Control = null
## Takes the empty spots after the last card, when there are any.
var _filler: Control = null
var _wide: GridContainer = null
var _wide_first := false


## Adds a picture that spans the page, `columns` in a row, before or after the grid.
func add_wide(card: Control, columns: int = 1, first: bool = false) -> void:
	if _wide == null:
		_wide = GridContainer.new()
		_wide.name = "WideRows"
		_wide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_wide)
	_wide.columns = maxi(1, columns)
	for side in ["h_separation", "v_separation"]:
		_wide.add_theme_constant_override(side, int(_gap()))
	_wide_first = first
	_wide.visible = true
	_wide.add_child(card)
	queue_sort()


func set_row(row: Control) -> void:
	_row = row
	add_child(row)


func set_filler(filler: Control) -> void:
	_filler = filler
	filler.visible = false
	add_child(filler)
	var grid := _grid()
	if grid != null and not grid.sort_children.is_connected(_place_filler):
		grid.sort_children.connect(_place_filler)
	queue_sort()


func _grid() -> GridContainer:
	for child in get_children():
		if child is GridContainer and child != _wide:
			return child
	return null


func _is_page(c: Control) -> bool:
	return c != null and not c in [top_card, _row, _filler, _wide] and not c.top_level


## From the last card to the end of its row.
func _place_filler() -> void:
	var grid := _grid()
	if _filler == null or grid == null:
		return
	var cards := grid.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).visible)
	_filler.visible = not cards.is_empty() and cards.size() % grid.columns != 0
	if _filler.visible:
		var last: Control = cards[-1]
		var x := last.position.x + last.size.x + grid.get_theme_constant("h_separation")
		_filler.position = grid.position + Vector2(x, last.position.y)
		_filler.size = Vector2(grid.size.x - x, last.size.y)


## Takes away everything that belongs to one page only.
func clear_wide() -> void:
	for extra: Control in [_row, _filler]:
		if extra != null:
			remove_child(extra)
			extra.queue_free()
	_row = null
	_filler = null
	if _wide == null:
		return
	for child in _wide.get_children():
		_wide.remove_child(child)
		child.queue_free()
	_wide.visible = false


func wide_cards() -> Array[Node]:
	return _wide.get_children() if _wide != null else ([] as Array[Node])


func _wide_height() -> float:
	if _wide == null or not _wide.visible:
		return 0.0
	return _wide.get_combined_minimum_size().y + _gap()


func _m(side: String) -> float:
	return float(get_theme_constant(side)) if has_theme_constant_override(side) else 0.0


## How far down the grid starts, top margin included.
func grid_top() -> float:
	return _m("margin_top") + _top_height() + (_wide_height() if _wide_first else 0.0)


func _top_height() -> float:
	var h := 0.0
	for c: Control in [top_card, _row]:
		if c != null and c.visible:
			h += c.get_combined_minimum_size().y + _gap()
	return h


func _gap() -> float:
	for child in get_children():
		if child is GridContainer:
			return float((child as GridContainer).get_theme_constant("v_separation"))
	return 12.0


func _grid_height() -> float:
	var h := 0.0
	for child in get_children():
		var c := child as Control
		if _is_page(c) and c.visible:
			h = maxf(h, c.get_combined_minimum_size().y)
	return h


func _get_minimum_size() -> Vector2:
	var need := Vector2(0.0, _grid_height())
	for child in get_children():
		var c := child as Control
		if c == null or c.top_level or not c.visible:
			continue
		var m := c.get_combined_minimum_size()
		if c != _filler:
			need.x = maxf(need.x, m.x)
	# The list reaches the screen edges, so the page's own margins already hold the sides.
	return need + Vector2(0.0, _m("margin_top") + _m("margin_bottom") + _top_height() + _wide_height())


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		update_minimum_size()
		queue_sort()
	elif what == NOTIFICATION_SORT_CHILDREN:
		var x := _m("margin_left")
		var w := size.x - x - _m("margin_right")
		if top_card != null and top_card.visible:
			fit_child_in_rect(top_card, Rect2(x, _m("margin_top"), w, top_card.get_combined_minimum_size().y))
		if _row != null and _row.visible:
			var row_h := _row.get_combined_minimum_size().y
			fit_child_in_rect(_row, Rect2(x, _m("margin_top") + _top_height() - row_h - _gap(), w, row_h))
		var y := grid_top()
		# On a short page the wide rows follow the grid instead of sinking to the bottom.
		var grid_h := size.y - y - _m("margin_bottom") - (0.0 if _wide_first else _wide_height())
		if _wide_height() > 0.0 and not _wide_first:
			grid_h = minf(grid_h, _grid_height())
		for child in get_children():
			var c := child as Control
			if _is_page(c):
				fit_child_in_rect(c, Rect2(x, y, w, grid_h))
		if _wide != null and _wide.visible:
			var tall := _wide_height()
			var at := _m("margin_top") + _top_height() if _wide_first else y + grid_h + _gap()
			fit_child_in_rect(_wide, Rect2(x, at, w, tall - _gap()))
		_place_filler()
