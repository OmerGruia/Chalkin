class_name ListColumn extends Container
## The inside of the scrolling page: an optional card on top, then the grid, with a
## margin all around. The margins are the usual margin_* theme constants.

## Shown above the grid and scrolls away with it. May be hidden.
var top_card: Control = null:
	set(v):
		top_card = v
		queue_sort()
		update_minimum_size()


func _m(side: String) -> float:
	return float(get_theme_constant(side)) if has_theme_constant_override(side) else 0.0


## How far down the grid starts, top margin included.
func grid_top() -> float:
	return _m("margin_top") + _top_height()


func _top_height() -> float:
	if top_card == null or not top_card.visible:
		return 0.0
	return top_card.get_combined_minimum_size().y + _gap()


func _gap() -> float:
	for child in get_children():
		if child is GridContainer:
			return float((child as GridContainer).get_theme_constant("v_separation"))
	return 12.0


func _get_minimum_size() -> Vector2:
	var need := Vector2.ZERO
	for child in get_children():
		var c := child as Control
		if c == null or c.top_level or not c.visible:
			continue
		var m := c.get_combined_minimum_size()
		need.x = maxf(need.x, m.x)
		if c != top_card:
			need.y = maxf(need.y, m.y)
	# The list reaches the screen edges, so the page's own margins already hold the sides.
	return need + Vector2(0.0, _m("margin_top") + _m("margin_bottom") + _top_height())


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		update_minimum_size()
		queue_sort()
	elif what == NOTIFICATION_SORT_CHILDREN:
		var x := _m("margin_left")
		var w := size.x - x - _m("margin_right")
		if top_card != null and top_card.visible:
			fit_child_in_rect(top_card, Rect2(x, _m("margin_top"), w, top_card.get_combined_minimum_size().y))
		var y := grid_top()
		for child in get_children():
			var c := child as Control
			if c != null and c != top_card and not c.top_level:
				fit_child_in_rect(c, Rect2(x, y, w, size.y - y - _m("margin_bottom")))
