extends RefCounted
## Layout rules and overlay placement for the two-column iPad side palette.

const MIN_SIDE_WIDTH_PT := 1000.0
const COLUMNS := 2
const SWATCH_SIZE := 62.0
const COL_GAP := 8.0
const ROW_GAP := 10.0
const ROW_GAP_MIN := 6.0
const MARGIN_H := 12.0
const MARGIN_V := 10.0
const RAIL_GAP := 10.0
const RAIL_WIDTH := 160.0
const SIDE_PAD := 12.0


## True when the window is wider than tall and at least 1,000 pt wide on an iPad
## (or non-iOS desktop/headless viewport), and the painting is not a Grand Canvas.
static func should_use_side(control: Control, is_boss: bool) -> bool:
	if is_boss:
		return false
	var pt := Vector2.ZERO
	if OS.get_name() == "iOS":
		if not IOSBridge.is_ipad():
			return false
		var dpi_scale := maxf(1.0, DisplayServer.screen_get_scale())
		pt = Vector2(DisplayServer.window_get_size()) / dpi_scale
		if pt.x <= 0.0 or pt.y <= 0.0:
			if control != null and control.is_inside_tree():
				pt = control.get_viewport_rect().size
	else:
		if control != null and control.is_inside_tree():
			pt = control.get_viewport_rect().size
		else:
			pt = Vector2(DisplayServer.window_get_size())
	return pt.x >= MIN_SIDE_WIDTH_PT and pt.x > pt.y


## The space between rows. When the paints do not all fit, the last row in view is cut in
## half, so the player sees that there are more.
static func row_gap(view_h: float, paints: int) -> float:
	var rows := ceili(float(paints) / float(COLUMNS))
	if view_h <= 0.0 or float(rows) * (SWATCH_SIZE + ROW_GAP) - ROW_GAP <= view_h:
		return ROW_GAP
	var whole := floorf(view_h / (SWATCH_SIZE + ROW_GAP_MIN) - 0.5)
	return ROW_GAP if whole < 1.0 else view_h / (whole + 0.5) - SWATCH_SIZE


static func rail_width() -> float:
	return RAIL_WIDTH


## Screen-space left/right/top/bottom offsets for ZoomPill beside the side palette.
static func zoom_pill_offsets(pill_size: Vector2, free_rect: Rect2, on_right: bool) -> Dictionary:
	var cy := free_rect.get_center().y
	var x := (free_rect.end.x - 14.0 - pill_size.x) if on_right else (free_rect.position.x + 14.0)
	x = clampf(x, free_rect.position.x + 8.0, maxf(free_rect.position.x + 8.0, free_rect.end.x - pill_size.x - 8.0))
	var y := clampf(cy - pill_size.y * 0.5, free_rect.position.y + 8.0, maxf(free_rect.position.y + 8.0, free_rect.end.y - pill_size.y - 8.0))
	return {
		"left": x,
		"top": y,
		"right": x + pill_size.x,
		"bottom": y + pill_size.y,
	}


## Screen-space top-left position for MixingDish beside the side palette, avoiding ZoomPill.
static func mixing_dish_pos(dish_size: Vector2, free_rect: Rect2, on_right: bool, zoom_pill_rect: Rect2 = Rect2()) -> Vector2:
	var x := (free_rect.end.x - SIDE_PAD - dish_size.x) if on_right else (free_rect.position.x + SIDE_PAD)
	var min_x := free_rect.position.x + 8.0
	var max_x := maxf(min_x, free_rect.end.x - dish_size.x - 8.0)
	x = clampf(x, min_x, max_x)
	var min_y := free_rect.position.y + 8.0
	var max_y := maxf(min_y, free_rect.end.y - dish_size.y - 8.0)
	var y := max_y
	if zoom_pill_rect.has_area() and Rect2(Vector2(x, y), dish_size).intersects(zoom_pill_rect.grow(8.0)):
		var above_y := zoom_pill_rect.position.y - dish_size.y - 10.0
		if above_y >= min_y:
			y = above_y
		else:
			var beside_x := (zoom_pill_rect.position.x - SIDE_PAD - dish_size.x) if on_right else (zoom_pill_rect.end.x + SIDE_PAD)
			x = clampf(beside_x, min_x, max_x)
	return Vector2(x, clampf(y, min_y, max_y))


## Screen-space rect for the tip chip anchored at bottom-center of the free area.
static func tip_chip_rect(chip_width: float, chip_height: float, free_rect: Rect2) -> Rect2:
	var max_w := maxf(120.0, free_rect.size.x - 24.0)
	var w := minf(chip_width, max_w)
	var x := clampf(free_rect.get_center().x - w * 0.5, free_rect.position.x + 12.0, maxf(free_rect.position.x + 12.0, free_rect.end.x - w - 12.0))
	var y := maxf(free_rect.position.y + 8.0, free_rect.end.y - 12.0 - chip_height)
	return Rect2(x, y, w, chip_height)
