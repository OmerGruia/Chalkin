extends SceneTree
## Plays the exported game like a player: taps on real buttons, cards and shapes. Started by
## scripts/release_check.py, one process for each stage, so a new stage is a real app restart.
##
##   godot --headless --main-pack build-ios/Chalkin.pck --script <this file> -- <stage> <WxH>
##
##   play      new player: paint a free painting, get a pack, download a painting, paint it.
##             Ends by killing the app without a goodbye.
##   again     the same player opens the app without internet: all is there; finishes a painting.
##   upgrade   a player's files from an older version are already in user://.

const PACK := "pack_neon_noir"
const FREE := "hero_first_bloom"
const PAINTED := 6
const PLAN := "user://e2e.json"

var _failed := 0
var _checks := 0
var gs: Node


class ErrorCounter extends Logger:
	var found: Array[String] = []

	func _log_error(_f: String, file: String, line: int, code: String, why: String, _n: bool, type: int, _b: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			found.append("%s:%d %s %s" % [file, line, code, why])


var _errors := ErrorCounter.new()


func _initialize() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0] in ["play", "again", "upgrade"]:
		printerr("Usage: -- play|again|upgrade <WxH>")
		quit(2)
		return
	var wh := args[1].split("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	root.content_scale_size = root.size
	gs = root.get_node("GameState")
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	await _until("Home opens", func() -> bool: return _scene_is("Main"))
	await _frames(20)
	match args[0]:
		"play": await _play()
		"again": await _again()
		"upgrade": await _upgrade()
	for e in _errors.found:
		_check(false, "script error: " + e)
	OS.remove_logger(_errors)
	print("E2E %s %s: %d checks, %d failed" % [args[0], args[1], _checks, _failed])
	if args[0] == "play" and _failed == 0:
		# iOS ends an app without telling it. Nothing may depend on a clean exit.
		OS.kill(OS.get_process_id())
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------- stages

func _play() -> void:
	await _open_pack("hero_studio")
	await _open_painting(FREE)
	var free := await _paint(PAINTED)
	_check(free.size() == PAINTED, "a tap paints a shape", "%d of %d" % [free.size(), PAINTED])
	await _tap(current_scene.get("_undo_btn"))
	_check(_filled() == PAINTED - 1, "Undo takes one shape back", str(_filled()))
	_check(await _paint(1) == [free[-1]], "the shape can be painted again")
	await _tap(current_scene.get("_back_btn"))
	await _until("Back leads to Home", func() -> bool: return _scene_is("Main"))
	await _frames(20)
	_check(gs.get_canvas_completion(FREE) > 0.0, "the painting shows its progress")

	# What StoreKit reports after a purchase.
	var sku := str(gs.get_store_pack_meta(PACK).get("iap_sku", ""))
	gs._on_iap_entitlements_updated([sku])
	_check(not sku.is_empty() and gs.has_store_pack(PACK), "a bought pack is owned")
	var paid := str((root.get_node("PaintingFetch").list_of(PACK) as Dictionary).keys()[0])
	_check(not root.get_node("AssetCache").is_canvas_available(PACK, paid), "its paintings are not inside the app")
	current_scene._open_world_book(PACK)
	await _frames(30)
	await _open_painting(paid)
	var paid_ids := await _paint(PAINTED)
	_check(paid_ids.size() == PAINTED, "a downloaded painting can be painted", str(paid_ids.size()))
	var f := FileAccess.open(PLAN, FileAccess.WRITE)
	f.store_string(JSON.stringify({"free": free, "paid": paid, "paid_ids": paid_ids, "coins": gs.coins}))
	f.close()


func _again() -> void:
	root.get_node("PaintingFetch").base_url = "http://127.0.0.1:9" # no internet
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	_check(gs.has_store_pack(PACK), "after a restart the bought pack is still owned")
	_check(gs.coins == int(plan["coins"]), "after a restart the coins are the same")
	await _open_pack(PACK)
	await _open_painting(str(plan["paid"]))
	_check(_are_filled(plan["paid_ids"]), "the downloaded painting opens offline with its colors")
	await _tap(current_scene.get("_back_btn"))
	await _until("Back leads to the pack", func() -> bool: return _scene_is("Main"))
	await _open_pack("hero_studio")
	await _open_painting(FREE)
	_check(_are_filled(plan["free"]), "the free painting still has its colors")
	await _paint(100000)
	_check(_filled() == (current_scene.get("_regions_list") as Array).size(), "every shape can be painted by tapping", str(_filled()))
	await _until("the finished card appears", func() -> bool: return (current_scene.get("_celebration_banner") as Control).visible)
	_check(gs.get_canvas_completion(FREE) >= 1.0, "the painting counts as finished")
	_check(gs.coins > int(plan["coins"]), "finishing gives coins")


## user://e2e_expected.json was written by release_check.py --save-fixture with the old version.
func _upgrade() -> void:
	root.get_node("PaintingFetch").base_url = "http://127.0.0.1:9"
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://e2e_expected.json"))
	_check(not (want["paintings"] as Dictionary).is_empty(), "the old files hold paintings")
	for pack: String in want["owned_packs"]:
		_check(gs.has_store_pack(pack) or pack == "starter_conservatory", "an old player still owns " + pack)
	for key: String in ["coins", "palette_stamps", "extra_hints"]:
		_check(int(gs.get(key)) == int(want[key]), "an old player keeps their " + key, "%s, was %s" % [gs.get(key), want[key]])
	for cid: String in want["paintings"]:
		var p: Dictionary = want["paintings"][cid]
		_check(is_equal_approx(gs.get_canvas_completion(cid), float(p["completion"])), "old progress is kept: " + cid)
		if str(p["pack"]) != "hero_studio":
			_check(FileAccess.file_exists(gs.get_save_path(cid)), "the saved painting is still there: " + cid)
			continue
		await _open_pack("hero_studio")
		await _open_painting(cid)
		_check(_are_filled(p["ids"]), "an old painting still has its colors: " + cid)
		await _tap(current_scene.get("_back_btn"))
		await _until("Back leads to Home", func() -> bool: return _scene_is("Main"))
		await _frames(20)


# ---------------------------------------------------------------- what a player does

func _open_pack(pack: String) -> void:
	if str(current_scene.get("_view_mode")) == "gallery":
		if str(current_scene.get("_active_pack_id")) == pack:
			return
		current_scene._on_back_to_books_pressed()
		await _frames(30)
	var card := await _find("the card of " + pack, func(c: Control) -> bool: return c.name == "LibraryPackCard_" + pack)
	if card != null:
		await _tap(card)
	await _until("tapping the %s card opens the pack" % pack, func() -> bool: return str(current_scene.get("_view_mode")) == "gallery" and str(current_scene.get("_active_pack_id")) == pack)
	await _frames(30)


func _open_painting(cid: String) -> void:
	var card := await _find("the card of " + cid, func(c: Control) -> bool: return c.has_signal("open_requested") and c.get("_canvas_id") == cid)
	if card != null:
		await _tap(card)
	await _until("tapping %s opens it" % cid, func() -> bool: return _scene_is("CanvasView") and str(current_scene.get("_canvas_id")) == cid, 40.0)
	await _frames(20)


## Chooses the color of each open shape and taps the shape, up to `count` shapes.
func _paint(count: int) -> Array:
	var done: Array = []
	var ids: Image = current_scene.get("_id_map_img")
	var regions: Array = (current_scene.get("_regions_list") as Array).duplicate()
	regions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["target_palette_idx"]) < int(b["target_palette_idx"]))
	for r: Dictionary in regions:
		var rid := int(r["id"])
		if done.size() >= count or current_scene.call("_is_region_filled", rid):
			continue
		var idx := int(r["target_palette_idx"])
		if int(current_scene.get("_active_palette_idx")) != idx:
			current_scene.call("_scroll_swatch_idx_into_view", idx)
			await _frames(3)
			for entry: Dictionary in current_scene.get("_palette_buttons"):
				if int(entry["idx"]) == idx:
					await _tap(entry["btn"])
			if int(current_scene.get("_active_palette_idx")) != idx:
				_check(false, "tapping color %d chooses it" % idx)
				return done
		await _tap_at(_point_in(ids, r))
		if current_scene.call("_is_region_filled", rid):
			done.append(rid)
		else:
			_check(false, "tapping shape %d paints it" % rid)
			return done
	return done


## A point of the shape well inside it, on the screen.
func _point_in(ids: Image, r: Dictionary) -> Vector2:
	var box: Array = r["bbox_uv"]
	var size := Vector2(ids.get_size())
	var from := Vector2(float(box[0]), float(box[1])) * size
	var to := Vector2(float(box[2]), float(box[3])) * size
	var best := Vector2.ZERO
	var best_room := -1
	var step := maxf(1.0, maxf(to.x - from.x, to.y - from.y) / 40.0)
	var y := from.y
	while y <= to.y:
		var x := from.x
		while x <= to.x:
			var room := 0
			while room < 12 and _all_around(ids, Vector2(x, y), room * step, int(r["id"])):
				room += 1
			if room > best_room:
				best_room = room
				best = Vector2(x, y)
			x += step
		y += step
	var world: Vector2 = best / size * Vector2(current_scene.get("_canvas_size"))
	return current_scene.get_viewport().get_canvas_transform() * world


func _all_around(ids: Image, p: Vector2, dist: float, rid: int) -> bool:
	for d in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var q: Vector2 = p + d * dist
		if current_scene.call("_hit_test_region_id", q / Vector2(ids.get_size())) != rid:
			return false
	return true


func _filled() -> int:
	return current_scene.call("_count_filled_regions")


func _are_filled(ids: Array) -> bool:
	return not ids.is_empty() and ids.all(func(rid: Variant) -> bool: return current_scene.call("_is_region_filled", int(rid)))


# ---------------------------------------------------------------- tools

func _check(ok: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if ok:
		print("  ok    ", what)
	else:
		_failed += 1
		printerr("  FAIL  %s %s" % [what, detail])


func _scene_is(scene_name: String) -> bool:
	return current_scene != null and current_scene.is_inside_tree() and current_scene.name == scene_name


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## A step that never comes ends the run: what follows would only fail with it.
func _until(what: String, ready: Callable, seconds: float = 20.0) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not ready.call():
		if Time.get_ticks_msec() > until:
			_check(false, what, "(waited %d s)" % int(seconds))
			quit(1)
			await create_timer(60.0).timeout
		await process_frame
	_check(true, what)


func _find(what: String, matches: Callable) -> Control:
	var until := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until:
		for c in current_scene.find_children("*", "Control", true, false):
			if matches.call(c) and (c as Control).is_visible_in_tree():
				return c
		await process_frame
	_check(false, "%s is on the page" % what)
	return null


## Scrolls to a control if needed and taps its middle, the way a finger does.
func _tap(c: Control) -> void:
	var up := c.get_parent()
	while up != null:
		if up is ScrollContainer:
			(up as ScrollContainer).ensure_control_visible(c)
			await create_timer(0.15).timeout # a tap on a page that still glides only stops it
		up = up.get_parent()
	var spot := c.get_global_rect().intersection(Rect2(Vector2.ZERO, Vector2(root.size)))
	if not c.is_visible_in_tree() or spot.size.x < 8.0 or spot.size.y < 8.0:
		_check(false, "%s can be reached" % c.name, str(c.get_global_rect()))
		return
	await _tap_at(spot.get_center())


func _tap_at(pos: Vector2) -> void:
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = pos
		touch.pressed = down
		root.push_input(touch, true)
		# iOS sends a mouse event with every touch; buttons listen to that one.
		var mouse := InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		mouse.position = pos
		mouse.global_position = pos
		root.push_input(mouse, true)
		await _frames(2)
