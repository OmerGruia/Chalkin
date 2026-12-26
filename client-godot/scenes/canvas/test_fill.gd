extends RefCounted
## Only in builds from Xcode's Run, never in the App Store or TestFlight: "Almost Finish" in
## the painting's menu fills everything but a few large shapes of one color, so the seal, the
## video and the gold frame can be tried without painting for an hour.

const LEAVE := 3


static func add_button(clear_btn: Button, on_press: Callable) -> Button:
	if not AlbumCatalog.is_preview_install():
		return null
	var btn := Button.new()
	btn.name = "AlmostFinishButton"
	btn.text = "Almost Finish (Test)"
	btn.custom_minimum_size = clear_btn.custom_minimum_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)
	clear_btn.get_parent().add_child(btn)
	clear_btn.get_parent().move_child(btn, clear_btn.get_index())
	return btn


## The shapes to fill, in the order they would be painted, and the color that is left.
static func plan(regions: Array, is_filled: Callable, is_locked: Callable) -> Dictionary:
	var open := regions.filter(func(r: Dictionary) -> bool: return not is_filled.call(int(r["id"])))
	var by_size := open.filter(func(r: Dictionary) -> bool: return not is_locked.call(int(r["target_palette_idx"])))
	if by_size.is_empty():
		return {"fill": [], "color": 0}
	by_size.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("area_px", 0)) > float(b.get("area_px", 0)))
	var color := int(by_size[0]["target_palette_idx"])
	var left := by_size.filter(func(r: Dictionary) -> bool: return int(r["target_palette_idx"]) == color).slice(0, LEAVE)
	return {"fill": open.filter(func(r: Dictionary) -> bool: return not left.has(r)), "color": color}
