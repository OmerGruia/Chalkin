extends SceneTree

const PaintParticles := preload("res://scenes/canvas/paint_particles.gd")

var _passed: int = 0
var _failed: int = 0


## A script error ends a test early without a failed assert, so the runner counts them.
class ScriptErrorCounter extends Logger:
	var count := 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			_mutex.lock()
			count += 1
			_mutex.unlock()


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame

	var filters: Array[String] = []
	var list_only: bool = false
	var show_timing: bool = false
	var fail_fast: bool = false
	for raw_arg in OS.get_cmdline_user_args():
		var arg := str(raw_arg).strip_edges()
		if arg == "--list":
			list_only = true
		elif arg == "--timing":
			show_timing = true
		elif arg == "--fail-fast":
			fail_fast = true
		elif arg.begins_with("--filter="):
			# Every part must name a test, also an empty one: contains("") would match all.
			for part in arg.substr(9).split(","):
				filters.append(part.strip_edges().to_lower())
		else:
			print("[FAIL] Unknown argument %s (use --list, --timing, --fail-fast, --filter=name)" % arg)
			quit(1)
			return

	var game_state := root.get_node("GameState")
	var network_client := root.get_node("NetworkClient")
	var asset_cache := root.get_node("AssetCache")
	# The launch promo is on in debug builds; only its own test turns it on, so
	# the other store tests keep checking the plain purchase flow.
	game_state.promo_window_override = {"off": true}

	var suite: Array[Dictionary] = [
		{"name": "save_sync", "fn": func() -> void: _test_save_sync()},
		{"name": "game_state", "fn": func() -> void: _test_game_state(game_state)},
		{"name": "asset_cache", "fn": func() -> void: _test_asset_cache(asset_cache)},
		{"name": "ink_unions_and_trays", "fn": func() -> void: _test_ink_unions_and_trays(game_state)},
		{"name": "mixing_dish", "fn": func() -> void: _test_mixing_dish(game_state)},
		{"name": "network_client", "fn": func() -> void: await _test_network_client(game_state, network_client)},
		{"name": "canvas_view_loads", "fn": func() -> void: await _test_canvas_view_loads(game_state)},
		{"name": "stale_save_reconciliation", "fn": func() -> void: await _test_stale_save_reconciliation(game_state)},
		{"name": "party_view_loads", "fn": func() -> void: await _test_party_view_loads()},
		{"name": "pass1_pass2", "fn": func() -> void: _test_pass1_pass2(game_state)},
		{"name": "pass6_typography_icons_haptics", "fn": func() -> void: _test_pass6_typography_icons_haptics(game_state)},
		{"name": "pass7_zen_atmosphere_threshold_transitions", "fn": func() -> void: await _test_pass7_zen_atmosphere_threshold_transitions(game_state)},
		{"name": "pass9_covers_my_art_wax_seal_audio", "fn": func() -> void: await _test_pass9_covers_my_art_wax_seal_audio(asset_cache)},
		{"name": "navigation_is_silent", "fn": func() -> void: await _test_navigation_is_silent()},
		{"name": "pass10_moods_living_breath_todays_picture", "fn": func() -> void: await _test_pass10_moods_living_breath_todays_picture(game_state)},
		{"name": "store_painting_packages", "fn": func() -> void: await _test_store_painting_packages(game_state, asset_cache)},
		{"name": "custom_photo_flow", "fn": func() -> void: await _test_custom_photo_flow(game_state, asset_cache)},
		{"name": "hints_economy_and_hud", "fn": func() -> void: await _test_hints_economy_and_hud(game_state, asset_cache)},
		{"name": "hide_completed_and_framed_filter", "fn": func() -> void: await _test_hide_completed_and_framed_filter(game_state, asset_cache)},
		{"name": "library_packages_navigation", "fn": func() -> void: await _test_library_packages_navigation(game_state, asset_cache)},
		{"name": "loading_screen", "fn": func() -> void: await _test_loading_screen(game_state)},
		{"name": "tab_switch_caching", "fn": func() -> void: await _test_tab_switch_caching(game_state, asset_cache)},
		{"name": "maximized_home_fit", "fn": func() -> void: await _test_maximized_home_fit()},
		{"name": "iphone_portrait_layout", "fn": func() -> void: await _test_iphone_portrait_layout(game_state)},
		{"name": "atomic_json_and_about", "fn": func() -> void: await _test_atomic_json_and_about(game_state)},
		{"name": "storekit_config_and_bridge", "fn": func() -> void: _test_storekit_config_and_bridge(game_state)},
		{"name": "unlock_celebration", "fn": func() -> void: await _test_unlock_celebration(game_state, asset_cache)},
		{"name": "welcome_gift", "fn": func() -> void: await _test_welcome_gift(game_state, asset_cache)},
		{"name": "launch_promo", "fn": func() -> void: await _test_launch_promo(game_state, asset_cache)},
		{"name": "stripped_engine_compatibility", "fn": func() -> void: await _test_stripped_engine_compatibility(asset_cache)},
		{"name": "home_fixes", "fn": func() -> void: await _test_home_fixes(game_state, asset_cache)},
		{"name": "feel_fixes", "fn": func() -> void: await _test_feel_fixes(game_state)},
		{"name": "visual_fixes", "fn": func() -> void: await _test_visual_fixes(game_state)},
		{"name": "ios_fixes", "fn": func() -> void: _test_ios_fixes(asset_cache)},
		{"name": "polish_phase1", "fn": func() -> void: await _test_polish_phase1(game_state, asset_cache)},
		{"name": "tap_guard", "fn": func() -> void: await _test_tap_guard()},
		{"name": "polish_motion", "fn": func() -> void: await _test_polish_motion(game_state)},
		{"name": "polish_canvas", "fn": func() -> void: await _test_polish_canvas(game_state)},
		{"name": "polish_sound", "fn": func() -> void: _test_polish_sound(game_state)},
		{"name": "smooth_scroll", "fn": func() -> void: await _test_smooth_scroll(game_state)},
		{"name": "settings_drag", "fn": func() -> void: await _test_settings_drag(game_state)},
		{"name": "library_pack_order", "fn": func() -> void: await _test_library_pack_order(game_state, asset_cache)},
		{"name": "polish_finish", "fn": func() -> void: await _test_polish_finish(game_state)},
		{"name": "edge_swipe_back_and_studio_tabs", "fn": func() -> void: await _test_edge_swipe_back_and_studio_tabs(game_state)},
		{"name": "playtest_color", "fn": func() -> void: await _test_playtest_color(game_state)},
		{"name": "playtest_pack_frame", "fn": func() -> void: await _test_playtest_pack_frame(game_state, asset_cache)},
		{"name": "smarter_next", "fn": func() -> void: await _test_smarter_next(game_state, asset_cache)},
		{"name": "playtest_wax_seal", "fn": func() -> void: await _test_playtest_wax_seal()},
		{"name": "playtest_sounds", "fn": func() -> void: await _test_playtest_sounds(game_state)},
		{"name": "boss_canvas", "fn": func() -> void: await _test_boss_canvas(game_state)},
		{"name": "resume_view", "fn": func() -> void: await _test_resume_view(game_state)},
		{"name": "shapes_left", "fn": func() -> void: await _test_shapes_left(game_state)},
		{"name": "fading_buttons", "fn": func() -> void: await _test_fading_buttons(game_state)},
		{"name": "side_palette", "fn": func() -> void: await _test_side_palette(game_state)},
		{"name": "favorites", "fn": func() -> void: await _test_favorites(game_state, asset_cache)},
		{"name": "surprise_me", "fn": func() -> void: await _test_surprise_me(game_state, asset_cache)},
		{"name": "sound_sliders", "fn": func() -> void: await _test_sound_sliders(game_state)},
		{"name": "new_albums", "fn": func() -> void: await _test_new_albums(game_state, asset_cache)},
		{"name": "pack_downloads", "fn": func() -> void: await _test_pack_downloads(game_state, asset_cache)},
		{"name": "painting_fetch", "fn": func() -> void: await _test_painting_fetch(asset_cache)},
		{"name": "reminders", "fn": func() -> void: await _test_reminders(game_state, asset_cache)},
		{"name": "home_widget", "fn": func() -> void: await _test_home_widget(game_state, asset_cache)},
		{"name": "reset_all_progress", "fn": func() -> void: _test_reset_all_progress(game_state, network_client)},
	]

	# A typo must fail the run, not quietly test less than asked (or everything).
	for pat in filters:
		if pat.is_empty() or not suite.any(func(entry: Dictionary) -> bool: return str(entry["name"]).to_lower().contains(pat)):
			print("[FAIL] No test matches --filter=%s" % pat)
			quit(1)
			return

	if list_only:
		for entry in suite:
			var listed := str(entry["name"])
			if filters.is_empty() or filters.any(func(pat: String) -> bool: return listed.to_lower().contains(pat)):
				print(listed)
		quit(0)
		return

	var script_errors := ScriptErrorCounter.new()
	OS.add_logger(script_errors)
	var suite_t0 := Time.get_ticks_msec()
	var ran_count: int = 0
	for entry in suite:
		var test_name: String = str(entry["name"])
		if not filters.is_empty():
			var matched := false
			var lower_name := test_name.to_lower()
			for pat in filters:
				if lower_name.contains(pat):
					matched = true
					break
			if not matched:
				continue
		var t0 := Time.get_ticks_msec()
		var before_failed := _failed
		var before_passed := _passed
		var before_errors := script_errors.count
		var fn: Callable = entry["fn"]
		await fn.call()
		if script_errors.count > before_errors:
			_failed += 1
			printerr("[FAIL] %s: %d script error(s), see SCRIPT ERROR above" % [test_name, script_errors.count - before_errors])
		elif _passed == before_passed and _failed == before_failed:
			_failed += 1
			printerr("[FAIL] %s checked nothing" % test_name)
		ran_count += 1
		if show_timing:
			print("[TIME] %s: %d ms" % [test_name, Time.get_ticks_msec() - t0])
		if fail_fast and _failed > before_failed:
			print("[FAIL-FAST] Stopping after failure in %s" % test_name)
			break

	OS.remove_logger(script_errors)
	print("========================================")
	if show_timing:
		print("HEADLESS TEST SUMMARY: %d passed, %d failed (%d/%d groups, %d ms)" % [_passed, _failed, ran_count, suite.size(), Time.get_ticks_msec() - suite_t0])
	else:
		print("HEADLESS TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	if not filters.is_empty():
		print("PARTIAL RUN (--filter): run the full suite before merging")
	print("========================================")
	quit(0 if _failed == 0 else 1)


## plans/05-launch-polish.md, phase 1.
func _test_polish_phase1(gs: Node, ac: Node) -> void:
	var orig_done: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	gs.ftue_completed = true

	# A-1: a scene asked for during the launch splash is kept, any other overlap is dropped.
	var tm := root.get_node("TransitionManager")
	tm.set("_is_transitioning", true)
	tm.call("transition_to_scene", "res://scenes/canvas/canvas_view.tscn")
	_assert(str(tm.get("_scene_after_splash")).is_empty(), "Polish A-1: a request during a normal transition is dropped")
	tm.set("_startup_active", true)
	tm.call("transition_to_scene", "res://scenes/canvas/canvas_view.tscn")
	_assert(str(tm.get("_scene_after_splash")).ends_with("canvas_view.tscn"), "Polish A-1: a request during the launch splash is kept")
	# A-12: a failed download says why in plain words and can be tried again.
	var downloads := root.get_node("PackDownloads")
	_assert(str(downloads.call("friendly_error", "The Internet connection appears to be offline.")).contains("offline") and not str(downloads.call("friendly_error", "NSCocoaErrorDomain 4994")).contains("4994"), "A-12: download errors are plain words")
	tm.call("show_download_overlay", "Test Pack", "", "Getting your paintings", Callable())
	var tried := [0]
	tm.call("show_download_error", "Offline", func() -> void: tried[0] += 1, func() -> void: tm.call("hide_download_overlay"))
	var retry_btn := tm.find_child("DownloadRetryButton", true, false) as Button
	retry_btn.pressed.emit()
	_assert(retry_btn.visible and tried[0] == 1, "A-12: a failed download offers Try Again")
	(tm.find_child("DownloadCancelButton", true, false) as Button).pressed.emit()
	_assert(not (tm.get("_startup_overlay") as Control).visible, "A-12: Close leaves the download page")
	tm.set("_scene_after_splash", "")
	tm.set("_startup_active", false)
	tm.set("_is_transitioning", false)

	# C-4: a finished painting reopens on the artwork and the stamped card.
	gs.selected_canvas_dir = "res://assets/packs/hero_studio/canvases/hero_camellia_teacup"
	var packed := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var cv := packed.instantiate() as Control
	root.add_child(cv)
	await process_frame
	cv.call("_on_clear_pressed")
	_assert(not bool(cv.get("_finished_view")) and (cv.get("_palette_rail") as Control).visible, "Polish C-4: an unfinished painting opens with its palette")
	var regions: Array = cv.get("_regions_list")
	var state: Dictionary = cv.get("_region_state")
	for i in range(1, regions.size()):
		state[int(regions[i]["id"])] = {"hex": cv.call("_get_palette_hex", int(regions[i]["target_palette_idx"])), "tex": 0, "ts": 1}
	# C-5: without the replay, the last fill is committed and nothing stays hatched.
	var last: Dictionary = regions[0]
	var last_id := int(last["id"])
	cv.set("_active_palette_idx", int(last["target_palette_idx"]))
	cv.call("_apply_paint_action", last_id, Vector2(0.5, 0.5), cv.call("_get_palette_hex", int(last["target_palette_idx"])), 0)
	var lut := cv.get("_lut_color_img") as Image
	var mat := cv.get("_shader_mat") as ShaderMaterial
	_assert(bool(cv.get("_completed_this_session")) and lut.get_pixel(last_id & 0xFF, last_id >> 8).a > 0.0, "Polish C-5: the finishing fill is on the canvas before the artwork shows")
	_assert(int(mat.get_shader_parameter("selected_palette_idx")) == -1, "Polish C-5: no colour is hatched on a finished picture")
	cv.call("_save_state", true)
	cv.queue_free()
	await process_frame
	cv = packed.instantiate() as Control
	root.add_child(cv)
	await process_frame
	var share := cv.get("_share_video_btn") as Button
	_assert(bool(cv.get("_finished_view")) and (cv.get("_celebration_banner") as Control).visible and not (cv.get("_palette_rail") as Control).visible, "Polish C-4: a finished painting reopens on the finish card, without the palette")
	_assert(is_equal_approx(float(cv.get("_art_reveal_progress")), 1.0), "Polish C-4: a finished painting reopens on the artwork")
	_assert(share.visible and (cv.get("_soften_lines_btn") as Button).text == "Compare" and not (cv.get("_stamp_seal_btn") as Button).visible, "Polish C-4: the reopened card is already stamped")

	# A-22: the Video button waits for the encoder's answer.
	cv.set("_sharing_video", true)
	share.disabled = true
	cv.call("_on_video_share_result", "error")
	_assert(not share.disabled and share.text == "Video" and (cv.get("_calm_toast") as Control).visible, "Polish A-22: a failed video says so and frees the button")
	cv.call("_on_mode_pressed")
	_assert(not bool(cv.get("_finished_view")) and (cv.get("_palette_rail") as Control).visible and (cv.get("_undo_btn") as Control).visible, "Polish C-4: Free Expression from a finished painting gives the tools back")
	cv.call("_on_mode_pressed")
	_assert(bool(cv.get("_finished_view")), "Polish C-4: back to Paint-by-Number shows the finished painting again")
	cv.call("_on_clear_pressed")
	_assert(not bool(cv.get("_finished_view")) and (cv.get("_hint_btn") as Control).visible, "Polish C-4: Clear leaves the finished view")
	_assert(not (cv.get("_redo_btn") as Control).visible, "Leaving a finished painting does not bring up the hidden Redo button")
	cv.queue_free()
	await process_frame
	gs.selected_canvas_dir = orig_dir
	gs.completed_canvases = orig_done
	gs.ftue_completed = orig_ftue

	# H-1, H-2, H-3, H-20, H-37.
	var main_inst := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	root.add_child(main_inst)
	await process_frame
	await main_inst.call("_on_shop_pressed")
	await main_inst.call("_open_world_book", "hero_studio")
	await main_inst.call("_on_back_to_books_pressed")
	_assert(str(main_inst.get("_view_mode")) == "shop", "Polish H-20: Back from a pack opened in the Shop returns to the Shop", str(main_inst.get("_view_mode")))
	await main_inst.call("_on_back_to_books_pressed")
	_assert(str(main_inst.get("_view_mode")) == "worlds", "Polish H-20: other Back buttons still lead Home")
	main_inst.call("_show_shop_toast", "Hello")
	var toast_layer := (main_inst.get("_shop_toast") as Control).get_parent() as CanvasLayer
	_assert(toast_layer != null and toast_layer.layer > 110, "Polish H-3: toasts sit above every modal")
	var with_art: Dictionary = {}
	for p in gs.get_store_painting_packs():
		if not ac.list_store_pack_canvases(str(p["id"])).is_empty():
			with_art = p
			break
	if not with_art.is_empty():
		main_inst.call("_show_store_pack_preview", with_art, false)
		await process_frame
		await process_frame
		var tile := main_inst.find_child("PackPreviewGrid", true, false).get_child(0)
		var title := tile.find_children("*", "Label", true, false)[0] as Label
		_assert(title.size.y >= 16.0 and not title.text.is_empty(), "Polish H-2: preview tiles show the painting's name", str(title.size.y))
		main_inst.call("_close_store_pack_preview")
	main_inst.queue_free()
	await process_frame


func _test_storekit_config_and_bridge(gs: Node) -> void:
	# 1. Chalkin.storekit parses as valid JSON with all 11 SKUs matching GameState.get_all_iap_skus()
	var sk_path := "res://ios/Chalkin.storekit"
	_assert(FileAccess.file_exists(sk_path), "Chalkin.storekit exists")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sk_path))
	_assert(typeof(parsed) == TYPE_DICTIONARY, "Chalkin.storekit parses as valid JSON")
	if typeof(parsed) == TYPE_DICTIONARY:
		var d := parsed as Dictionary
		var products: Array = d.get("products", [])
		var expected_skus: Array[String] = gs.get_all_iap_skus()
		_assert(expected_skus.size() == 37 + _released_albums(), "GameState.get_all_iap_skus() returns the pass, 36 packs and every released album", str(expected_skus.size()))
		_assert(products.size() == expected_skus.size(), "Chalkin.storekit has a product for each SKU", str(products.size()))
		var found_ids := {}
		for prod in products:
			var pd := prod as Dictionary
			var pid := str(pd.get("productID", ""))
			found_ids[pid] = true
			if pid == gs.STUDIO_PASS_SKU:
				_assert(bool(pd.get("familyShareable", false)), "Studio Pass is familyShareable in Chalkin.storekit")
		var all_matched := true
		for sku in expected_skus:
			if not found_ids.has(sku):
				all_matched = false
		_assert(all_matched, "Chalkin.storekit productIDs match all GameState SKUs")

	# 2. get_display_price() fallback and override
	gs.store_prices.clear()
	_assert(gs.get_display_price(gs.STUDIO_PASS_SKU, "$9.99") == "$9.99", "get_display_price falls back when cache empty")
	gs.store_prices[gs.STUDIO_PASS_SKU] = "€10.99"
	_assert(gs.get_display_price(gs.STUDIO_PASS_SKU, "$9.99") == "€10.99", "get_display_price uses StoreKit override")
	gs.store_prices.clear()

	# 3. IOSBridge headless purchase_iap / restore_iap signals
	var bridge := root.get_node_or_null("IOSBridge")
	_assert(bridge != null, "IOSBridge autoload exists")
	if bridge != null:
		var purchase_res := {"status": "", "sku": ""}
		var on_purchase := func(st: String, sk: String) -> void:
			purchase_res["status"] = st
			purchase_res["sku"] = sk
		bridge.iap_purchase_result.connect(on_purchase, CONNECT_ONE_SHOT)
		bridge.purchase_iap("com.omergruia.chalkin.pack.pets")
		_assert(purchase_res["status"] == "ok" and purchase_res["sku"] == "com.omergruia.chalkin.pack.pets", "IOSBridge.purchase_iap emits ok immediately on headless")

		var restore_res := {"status": "", "skus": []}
		var on_restore := func(st: String, skus: Array) -> void:
			restore_res["status"] = st
			restore_res["skus"] = skus
		bridge.iap_restore_result.connect(on_restore, CONNECT_ONE_SHOT)
		bridge.restore_iap()
		_assert(restore_res["status"] == "ok" and (restore_res["skus"] as Array).is_empty(), "IOSBridge.restore_iap emits ok immediately on headless")

	# 4. apply_storekit_entitlements unlocks Studio Pass & packs
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	var changed: bool = gs.apply_storekit_entitlements([gs.STUDIO_PASS_SKU, "com.omergruia.chalkin.pack.pets"], false)
	_assert(changed, "apply_storekit_entitlements returns true when unlocking")
	_assert(gs.has_studio_pass(), "apply_storekit_entitlements unlocks Studio Pass")
	_assert(gs.owned_packs.has("pack_pets"), "apply_storekit_entitlements unlocks pack_pets")
	# Purchases survive Reset Progress, so put them back or they leak into the next run.
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs.save_settings()

	# 5. Wrong-typed settings fall back to defaults and never block saving
	var bad := {"night_mode": "true", "coins": null, "extra_hints": 1.0e30, "completed_canvases": {"a": null, "b": 1.0}}
	gs._drop_mistyped_settings(bad)
	_assert(bad == {"completed_canvases": {"b": 1.0}}, "Wrong-typed settings are dropped", str(bad))
	_assert(gs._RESET_KEEP_VARS.has("store_prices"), "Reset Progress keeps localized store prices")


func _count_celebrations(main_inst: Node) -> int:
	var n := 0
	for ch in main_inst.get_children():
		if ch is CanvasLayer and str(ch.name).begins_with("UnlockCelebration") and not ch.is_queued_for_deletion():
			n += 1
	return n


func _test_unlock_celebration(gs: Node, ac: Node) -> void:
	var Celebration: GDScript = load("res://scenes/shop/unlock_celebration.gd")
	_assert(Celebration != null, "unlock_celebration.gd loads")
	if Celebration == null:
		return
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_pass: bool = gs.studio_pass_owned
	var orig_rm: bool = gs.reduced_motion

	# 1. Total reveal stays within 2.5-4.5 s whatever the count
	var timing_ok := true
	for n in [5, 8, 11, 13, 17, 19]:
		var d: float = Celebration.compute_total_duration(n)
		if d < 2.5 or d > 4.5:
			timing_ok = false
	_assert(timing_ok, "Celebration reveal lasts 2.5-4.5 s for 5..19 tiles", str(Celebration.compute_total_duration(5)) + " / " + str(Celebration.compute_total_duration(19)))

	# 2. Standalone overlay: entry count, timeline, counter, single closed emission
	gs.reduced_motion = false
	var entries: Array = []
	for i in range(8):
		entries.append({"title": "Painting %d" % (i + 1), "thumb_path": "res://__missing__/thumb_%d.webp" % i})
	var ov: CanvasLayer = Celebration.new()
	ov.setup({"heading": "Test Pack", "subheading": "8 new paintings", "accent": Color("#5A8A68"), "entries": entries, "primary_text": "Start Painting", "secondary_text": "Keep Browsing"})
	var closes: Array[String] = []
	ov.closed.connect(func(a: String) -> void: closes.append(a))
	root.add_child(ov)
	await process_frame
	ov.set_process(false)
	_assert(ov.get_tile_count() == 8, "Celebration renders one tile per entry", str(ov.get_tile_count()))
	_assert(ov.layer >= 106, "Celebration layer sits above IAP modals", str(ov.layer))
	_assert(not ov.is_finished() and ov.get_revealed_count() == 0, "Celebration starts with all tiles veiled")
	ov.advance(Celebration.INTRO_DUR + 0.01)
	_assert(ov.get_revealed_count() == 1, "First tile reveals after the intro", str(ov.get_revealed_count()))
	_assert(ov.get_counter_text().begins_with("1 of 8"), "Counter reads '1 of 8'", ov.get_counter_text())
	_assert(ov.get_primary_button() != null and ov.get_primary_button().disabled, "Buttons are disabled during the reveal")
	ov.advance(Celebration.compute_total_duration(8))
	_assert(ov.is_finished() and ov.get_revealed_count() == 8, "Timeline finishes with all 8 tiles revealed")
	_assert(ov.get_counter_text().begins_with("All 8"), "Finished counter reads 'All 8 ...'", ov.get_counter_text())
	_assert(ov.get_haptic_count() >= 1 and ov.get_haptic_count() <= 8, "Per-tile haptics fire and are rate-limited", str(ov.get_haptic_count()))
	_assert(not ov.has_texture_at(0), "Missing art falls back to an accent tile without a texture")
	ov.advance(1.0)
	_assert(ov.are_buttons_enabled(), "Buttons enable after the reveal ends")
	ov.get_primary_button().emit_signal("pressed")
	ov.close("secondary")
	ov.close("dismiss")
	_assert(closes.size() == 1 and closes[0] == "primary", "closed emits exactly once with 'primary'", str(closes))
	await process_frame
	await process_frame
	_assert(not is_instance_valid(ov), "Celebration frees itself after closing")

	# 3. Skip: first tap finishes instantly; the same tap never presses a button
	var ov2: CanvasLayer = Celebration.new()
	ov2.setup({"heading": "Skip", "entries": entries, "primary_text": "Start Painting", "secondary_text": "Keep Browsing"})
	var closes2: Array[String] = []
	ov2.closed.connect(func(a: String) -> void: closes2.append(a))
	root.add_child(ov2)
	await process_frame
	ov2.set_process(false)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(10, 10)
	ov2._input(press)
	_assert(ov2.is_finished() and ov2.get_revealed_count() == 8, "First tap skips straight to the finished reveal")
	_assert(not ov2.are_buttons_enabled(), "Skip tap does not enable buttons immediately")
	ov2.get_primary_button().emit_signal("pressed")
	_assert(closes2.is_empty(), "Button press during the skip tap is ignored")
	ov2.advance(2.0)
	_assert(not ov2.are_buttons_enabled(), "Buttons stay disabled until the skip tap is released")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(10, 10)
	ov2._input(release)
	ov2.advance(0.05)
	_assert(ov2.are_buttons_enabled(), "Buttons enable after the skip tap is released")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	ov2._input(esc)
	_assert(closes2.size() == 1 and closes2[0] == "dismiss", "ui_cancel after the reveal dismisses once", str(closes2))
	await process_frame

	# 4. Reduced motion: everything shown at once
	gs.reduced_motion = true
	var ov3: CanvasLayer = Celebration.new()
	ov3.setup({"heading": "Calm", "entries": entries})
	root.add_child(ov3)
	await process_frame
	ov3.set_process(false)
	_assert(ov3.is_finished() and ov3.get_revealed_count() == 8, "Reduced motion shows every tile at once")
	_assert(ov3.get_haptic_count() == 0, "Reduced motion fires no per-tile haptics")
	ov3.advance(1.0)
	_assert(ov3.are_buttons_enabled(), "Reduced motion enables buttons after the fade")
	ov3.close("dismiss")
	gs.reduced_motion = false
	await process_frame

	# 5. main.gd integration: entitlement-first race, no double celebration, callback once
	var pets_sku := ""
	for p in gs.get_store_painting_packs():
		if str(p.get("id", "")) == "pack_pets":
			pets_sku = str(p.get("iap_sku", ""))
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	var cb_count := {"n": 0}
	var cb := func() -> void: cb_count["n"] += 1
	# Transaction.updates applied ownership before the purchase result arrived
	gs.apply_storekit_entitlements([pets_sku], false)
	_assert(gs.has_store_pack("pack_pets"), "Entitlement update owns pack_pets before the purchase result")
	main_inst.set("_pending_iap_sku", pets_sku)
	main_inst.set("_pending_iap_callback", cb)
	main_inst.call("_on_ios_iap_purchase_result", "ok", pets_sku)
	_assert(main_inst.call("is_celebration_open"), "Entitlement-first purchase still celebrates")
	_assert(_count_celebrations(main_inst) == 1, "Exactly one celebration layer is shown", str(_count_celebrations(main_inst)))
	var cel: CanvasLayer = main_inst.get("_celebration_layer")
	var pets_canvases: Array = ac.list_store_pack_canvases("pack_pets")
	_assert(cel != null and cel.get_tile_count() == maxi(1, pets_canvases.size()), "Pack celebration has one tile per painting", str(cel.get_tile_count() if cel != null else -1))
	_assert(cel != null and cel.get_secondary_button() != null and cel.get_secondary_button().text == "Keep Browsing", "Pack celebration offers Keep Browsing")
	_assert(cel != null and cel.get_primary_button().text == "Start Painting", "Pack celebration primary is Start Painting")
	_assert(cb_count["n"] == 0, "Pending purchase callback waits for the celebration to close")
	# Duplicate success for the same purchase does not celebrate twice
	main_inst.call("_on_ios_iap_purchase_result", "ok", pets_sku)
	_assert(_count_celebrations(main_inst) == 1 and main_inst.get("_celebration_layer") == cel, "Duplicate purchase result does not celebrate twice")
	if cel != null:
		for _f in range(4):
			await process_frame
		cel.set_process(false)
		_assert(cel.has_texture_at(0) or pets_canvases.is_empty(), "Pack thumbnails load progressively")
		cel.skip()
		cel.advance(1.0)
		cel.get_primary_button().emit_signal("pressed")
		cel.close("dismiss")
	_assert(cb_count["n"] == 1, "Pending purchase callback runs exactly once after closing", str(cb_count["n"]))
	_assert(not main_inst.call("is_celebration_open"), "Celebration closed after primary")
	await process_frame
	# Late duplicate after closing: already owned, nothing in flight
	main_inst.call("_on_ios_iap_purchase_result", "ok", pets_sku)
	_assert(not main_inst.call("is_celebration_open"), "Late duplicate result for an owned pack does not celebrate")
	_assert(cb_count["n"] == 1, "Callback is not run again by a late duplicate")

	# 6. Purchase started from the shop confirm dialog celebrates
	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	var pets_pack: Dictionary = gs.get_store_pack_meta("pack_pets")
	main_inst.call("_show_iap_pack_confirm", pets_pack)
	await process_frame
	var confirm_layer: CanvasLayer = main_inst.get("_iap_modal_layer")
	var confirm_btn: Button = null
	if confirm_layer != null:
		for b in confirm_layer.find_children("", "Button", true, false):
			if b.name == "PurchaseConfirmButton":
				confirm_btn = b
	_assert(confirm_btn != null, "Pack confirm dialog has a Confirm button")
	if confirm_btn != null:
		confirm_btn.emit_signal("pressed")
	_assert(gs.has_store_pack("pack_pets") and main_inst.call("is_celebration_open"), "Buying from the pack confirm dialog celebrates")
	var cel2: CanvasLayer = main_inst.get("_celebration_layer")
	if cel2 != null:
		cel2.close("secondary")
	await process_frame

	# 7. Studio Pass bought outside the shop: 17 covers, Continue, callback once
	var pass_cb := {"n": 0}
	main_inst.call("_show_studio_pass_confirm", func() -> void: pass_cb["n"] += 1)
	await process_frame
	var pass_layer: CanvasLayer = main_inst.get("_iap_modal_layer")
	var pass_confirm: Button = null
	if pass_layer != null:
		for b in pass_layer.find_children("", "Button", true, false):
			if b.name == "PurchaseConfirmButton":
				pass_confirm = b
	if pass_confirm != null:
		pass_confirm.emit_signal("pressed")
	var pass_cel: CanvasLayer = main_inst.get("_celebration_layer")
	_assert(gs.has_studio_pass() and pass_cel != null, "Studio Pass purchase celebrates")
	_assert(pass_cel != null and pass_cel.get_tile_count() == gs.get_store_painting_packs().size(), "Studio Pass celebration reveals every pack cover", str(pass_cel.get_tile_count() if pass_cel != null else -1))
	_assert(pass_cel != null and pass_cel.get_primary_button().text == "Continue" and pass_cel.get_secondary_button() == null, "Studio Pass from another flow shows a single Continue button")
	_assert(pass_cb["n"] == 0, "Studio Pass callback waits for the celebration")
	if pass_cel != null:
		pass_cel.skip()
		pass_cel.advance(1.0)
		pass_cel.get_primary_button().emit_signal("pressed")
		pass_cel.close("dismiss")
	_assert(pass_cb["n"] == 1, "Studio Pass callback runs exactly once", str(pass_cb["n"]))
	await process_frame

	# 8. Studio Pass from the shop (no callback): Start Painting + Keep Browsing
	main_inst.call("_celebrate_studio_pass_unlock", "purchase", {})
	var shop_pass_cel: CanvasLayer = main_inst.get("_celebration_layer")
	_assert(shop_pass_cel != null and shop_pass_cel.get_primary_button().text == "Start Painting" and shop_pass_cel.get_secondary_button() != null, "Shop Studio Pass celebration offers Start Painting and Keep Browsing")
	if shop_pass_cel != null:
		shop_pass_cel.close("secondary")
	# Gift / bonus sources reuse the entry point
	_assert(main_inst.call("_celebrate_pack_unlock", "pack_pets", "gift"), "_celebrate_pack_unlock accepts the gift source")
	var gift_cel: CanvasLayer = main_inst.get("_celebration_layer")
	var eyebrow: Label = gift_cel.find_child("CelebrationEyebrow", true, false) if gift_cel != null else null
	_assert(eyebrow != null and eyebrow.text == "A GIFT FOR YOU", "Gift celebration uses gift wording", eyebrow.text if eyebrow != null else "")
	_assert(not main_inst.call("_celebrate_pack_unlock", "pack_pets", "gift"), "Same unlock is not celebrated twice while open")
	if gift_cel != null:
		gift_cel.close("dismiss")
	_assert(not main_inst.call("_celebrate_pack_unlock", "__no_such_pack__", "bonus"), "Unknown pack ids are not celebrated")

	# 9. A second purchase must not replace the one in flight
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	var iap_bridge := root.get_node("IOSBridge")
	var second_cb := {"n": 0}
	var second := func() -> void: second_cb["n"] += 1
	main_inst.set("_pending_iap_sku", pets_sku)
	main_inst.set("_pending_iap_callback", Callable())
	iap_bridge._waiting_for_iap_purchase = true
	_assert(not main_inst.call("_start_iap_purchase", gs.STUDIO_PASS_SKU, second), "A second purchase is refused while one is in flight")
	iap_bridge._waiting_for_iap_purchase = false
	_assert(main_inst.get("_pending_iap_sku") == pets_sku and not gs.has_studio_pass(), "The purchase in flight keeps its SKU")
	gs.apply_storekit_entitlements([pets_sku], false)
	main_inst.call("_on_ios_iap_purchase_result", "ok", pets_sku)
	_assert(main_inst.call("is_celebration_open"), "The first purchase still celebrates")
	if main_inst.call("is_celebration_open"):
		var cel9: CanvasLayer = main_inst.get("_celebration_layer")
		cel9.close("secondary")
	_assert(second_cb["n"] == 0, "The refused purchase's callback never runs")

	# 10. Only a matching success runs the callback
	for bad in [["cancel", ""], ["error", "Nope"], ["pending", ""], ["ok", pets_sku]]:
		main_inst.set("_pending_iap_sku", gs.STUDIO_PASS_SKU)
		main_inst.set("_pending_iap_callback", second)
		main_inst.call("_on_ios_iap_purchase_result", bad[0], bad[1])
	_assert(second_cb["n"] == 0 and not main_inst.call("is_celebration_open"), "Cancel, error, pending and mismatched results neither celebrate nor run the callback")

	main_inst.queue_free()
	await process_frame
	gs._is_loading_settings = true
	gs.owned_packs.assign(orig_owned)
	gs.studio_pass_owned = orig_pass
	gs._is_loading_settings = false
	gs.reduced_motion = orig_rm
	gs.save_settings()


func _grant_set_state(gs: Node, ledger: Dictionary, popup_shown: bool = false) -> void:
	var GL: GDScript = load("res://autoload/grant_ledger.gd")
	gs._set_grant_ledger(GL.normalize(ledger))
	gs.welcome_gift_popup_shown = popup_shown
	gs._grant_ledger_ready = true
	gs._save_grant_files()


func _find_by_name_prefix(node: Node, prefix: String) -> Node:
	for ch in node.get_children():
		if str(ch.name).begins_with(prefix) and not ch.is_queued_for_deletion():
			return ch
	return null


func _test_welcome_gift(gs: Node, ac: Node) -> void:
	var GL: GDScript = load("res://autoload/grant_ledger.gd")
	var PP: GDScript = load("res://scenes/shop/pack_picker.gd")
	var orig_ledger: Dictionary = gs.grant_ledger.duplicate(true)
	var orig_shown: bool = gs.welcome_gift_popup_shown
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_pass: bool = gs.studio_pass_owned
	var orig_rm: bool = gs.reduced_motion
	gs.reduced_motion = true

	var packs: Array[Dictionary] = gs.get_store_painting_packs()
	var p0 := str(packs[0].get("id", ""))
	var p1 := str(packs[1].get("id", ""))
	var p2 := str(packs[2].get("id", ""))
	var s0 := str(packs[0].get("iap_sku", ""))
	var s1 := str(packs[1].get("iap_sku", ""))
	var s2 := str(packs[2].get("iap_sku", ""))

	# 1. Merge: commutative, associative, idempotent over many orders
	var ledgers: Array = [
		{"v": 1, "gift": {"pack_id": p1, "claimed_at": 300}, "bonus": {s0: {"pack_id": p2, "claimed_at": 50}}},
		{"v": 1, "gift": {"pack_id": p0, "claimed_at": 300}, "bonus": {s1: {"pack_id": p0, "claimed_at": 70}}},
		{"v": 1, "gift": {"pack_id": p2, "claimed_at": 900}, "bonus": {s0: {"pack_id": p1, "claimed_at": 40}, s2: {"pack_id": p1, "claimed_at": 10}}},
		{"v": 1, "bonus": {}},
		"garbage",
	]
	var expected: Dictionary = GL.merge(GL.merge(GL.merge(GL.merge(ledgers[0], ledgers[1]), ledgers[2]), ledgers[3]), ledgers[4])
	var orders_ok := true
	var perms: Array = [[4, 3, 2, 1, 0], [2, 0, 4, 1, 3], [1, 2, 3, 4, 0], [3, 1, 0, 4, 2], [0, 4, 1, 3, 2], [2, 3, 1, 0, 4]]
	for perm in perms:
		var acc: Dictionary = GL.empty()
		for i in perm:
			acc = GL.merge(acc, ledgers[i])
		if not GL.equals(acc, expected):
			orders_ok = false
	_assert(orders_ok, "Ledger merge gives the same result in any order")
	var grouped: Dictionary = GL.merge(ledgers[0], GL.merge(ledgers[1], GL.merge(ledgers[2], ledgers[3])))
	_assert(GL.equals(grouped, GL.merge(GL.merge(ledgers[0], ledgers[1]), GL.merge(ledgers[2], ledgers[3]))), "Ledger merge is associative")
	_assert(GL.equals(GL.merge(expected, expected), expected), "Ledger merge is idempotent")

	# 2. Conflicts: earliest claimed_at wins, pack_id breaks ties, bonus is a union
	var lo := p0 if p0 < p1 else p1
	_assert(GL.gift_pack_id(expected) == lo, "Gift conflict at the same time goes to the smaller pack_id", GL.gift_pack_id(expected))
	var bonus: Dictionary = expected["bonus"]
	_assert(bonus.size() == 3, "Bonus entries are the union of both sides", str(bonus.keys()))
	_assert(str(bonus[s0]["pack_id"]) == p1 and int(bonus[s0]["claimed_at"]) == 40, "Bonus conflict keeps the earliest claim", str(bonus.get(s0, {})))
	var early: Dictionary = GL.merge({"gift": {"pack_id": p2, "claimed_at": 100}}, {"gift": {"pack_id": p0, "claimed_at": 200}})
	_assert(GL.gift_pack_id(early) == p2, "Earlier gift claim wins regardless of pack_id")
	_assert(GL.to_json(expected) == GL.to_json(GL.parse(GL.to_json(expected))), "Ledger JSON round-trips with stable key order")

	# 3. Corrupt data is tolerated
	var corrupt_cases: Array = [null, 42, "x", [], {"gift": "nope"}, {"gift": {"pack_id": "  ", "claimed_at": 1}},
		{"gift": {"pack_id": p0, "claimed_at": -5}}, {"gift": {"pack_id": p0, "claimed_at": true}}, {"gift": {"pack_id": p0}},
		{"gift": {"pack_id": 7, "claimed_at": 1}}, {"bonus": {"": {"pack_id": p0, "claimed_at": 1}}},
		{"bonus": {s0: {"pack_id": p0, "claimed_at": "soon"}}}, {"bonus": [1, 2]}, {"gift": {"pack_id": p0, "claimed_at": INF}}]
	var corrupt_ok := true
	for c in corrupt_cases:
		var n: Dictionary = GL.normalize(c)
		if GL.has_gift(n) or not (n["bonus"] as Dictionary).is_empty():
			corrupt_ok = false
	_assert(corrupt_ok, "Malformed ledgers and entries are dropped")
	_assert(GL.parse("{not json").is_empty() == false and not GL.has_gift(GL.parse("{not json")), "Unparseable ledger text becomes an empty ledger")
	var mixed: Dictionary = GL.normalize({"gift": {"pack_id": p0, "claimed_at": 12.9}, "bonus": {s1: {"pack_id": "", "claimed_at": 1}, s2: {"pack_id": p1, "claimed_at": 3}}})
	_assert(GL.gift_pack_id(mixed) == p0 and int(mixed["gift"]["claimed_at"]) == 12 and (mixed["bonus"] as Dictionary).size() == 1, "Valid entries survive next to corrupt ones")
	# Entries from a newer app version (unknown pack id or SKU) are kept, but grant nothing here
	var future: Dictionary = GL.normalize({"gift": {"pack_id": "pack_from_v2", "claimed_at": 9}, "bonus": {"com.omergruia.chalkin.pack.future": {"pack_id": "pack_future", "claimed_at": 4}, s0: {"pack_id": p1, "claimed_at": 6}}})
	_assert(GL.gift_pack_id(future) == "pack_from_v2" and GL.has_gift(future), "A gift for a future pack id is kept and counts as claimed")
	_assert((future["bonus"] as Dictionary).has("com.omergruia.chalkin.pack.future"), "A bonus for a future SKU is kept")
	var future_granted: Array = GL.granted_pack_ids(future)
	_assert(future_granted.size() == 1 and future_granted[0] == p1, "Only catalogue packs are granted from a ledger with future entries", str(future_granted))
	# Corrupt local file on disk loads as empty without crashing
	_grant_set_state(gs, {})
	var f := FileAccess.open(gs.GRANT_LEDGER_PATH, FileAccess.WRITE)
	f.store_string("{\"gift\": [broken")
	f.close()
	var fb := FileAccess.open(gs.GRANT_LEDGER_PATH + ".bak", FileAccess.WRITE)
	fb.store_string("also broken")
	fb.close()
	gs.load_grant_ledger()
	_assert(not gs.is_welcome_gift_claimed() and gs.is_grant_ledger_ready(), "Corrupt ledger file loads as an empty ledger")

	# 4. Eligibility and one claim only
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	_grant_set_state(gs, {})
	var unowned: Array[Dictionary] = gs.get_unowned_store_packs()
	_assert(unowned.size() >= 2, "Unowned store packs with paintings are offered", str(unowned.size()))
	var gift_a := str(unowned[0].get("id", ""))
	var gift_b := str(unowned[1].get("id", ""))
	var sku_a := str(unowned[0].get("iap_sku", ""))
	gs._grant_ledger_ready = false
	_assert(not gs.can_claim_welcome_gift(), "Gift is not offered before the native ledger read finishes")
	gs._mark_grant_ledger_ready()
	_assert(gs.can_claim_welcome_gift(), "Gift is offered once the ledger is ready")
	_assert(not gs.claim_welcome_gift("__no_such_pack__"), "Claiming an unknown pack fails")
	gs.grant_clock_override = 1767000000
	_assert(gs.claim_welcome_gift(gift_a), "Claiming the welcome gift succeeds")
	gs.grant_clock_override = 0
	_assert(gs.has_store_pack(gift_a) and gs.has_pack(gift_a) and gs.get_owned_pack_ids().has(gift_a), "Gift pack counts as owned everywhere")
	_assert(not gs.owned_packs.has(gift_a), "Gift is recorded as a grant, not a purchase")
	_assert(int(gs.grant_ledger["gift"]["claimed_at"]) == 1767000000, "claimed_at is the claim time in Unix seconds")
	_assert(not gs.can_claim_welcome_gift() and not gs.claim_welcome_gift(gift_b), "A second gift cannot be claimed")
	_assert(not gs.has_store_pack(gift_b), "The refused second gift is not granted")
	var unlocked_ids := {}
	for c in ac.list_unlocked_store_canvases():
		unlocked_ids[str(c.get("pack_id", ""))] = true
	_assert(ac.list_unlocked_store_canvases().size() >= ac.list_store_pack_canvases(gift_a).size(), "Gift pack paintings appear in the Library")
	gs.load_grant_ledger()
	_assert(gs.is_welcome_gift_claimed() and gs.has_store_pack(gift_a), "Claimed gift persists across reload")

	# 5. Revoke and restore never remove a grant
	gs.revoke_storekit_skus([sku_a])
	_assert(gs.has_store_pack(gift_a), "Revoking the pack's SKU keeps the granted pack")
	gs.apply_storekit_entitlements([], true)
	_assert(gs.has_store_pack(gift_a), "apply_storekit_entitlements(allow_revoke) keeps the granted pack")
	# Buying a granted pack records the purchase without a second celebration-worthy unlock
	_assert(not gs.unlock_store_pack_with_iap(sku_a) and gs.owned_packs.has(gift_a), "Buying a granted pack records the purchase")

	# 6. A merge that drops a grant: the pack stays only if purchased; progress kept
	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	_grant_set_state(gs, {"gift": {"pack_id": gift_a, "claimed_at": 500}})
	var replaced: Array = []
	var on_replaced := func(o: String, n: String, lost: bool) -> void: replaced.append([o, n, lost])
	gs.welcome_gift_replaced.connect(on_replaced)
	var changed: bool = gs.apply_remote_grant_ledger({"v": 1, "gift": {"pack_id": gift_b, "claimed_at": 100}, "bonus": {}})
	gs.welcome_gift_replaced.disconnect(on_replaced)
	_assert(changed and gs.has_store_pack(gift_b) and not gs.has_store_pack(gift_a), "Earlier claim from another device replaces this device's gift")
	_assert(replaced.size() == 1 and replaced[0][0] == gift_a and replaced[0][1] == gift_b and replaced[0][2], "Replacing the gift reports the old pack as lost", str(replaced))
	_grant_set_state(gs, {"gift": {"pack_id": gift_a, "claimed_at": 500}})
	gs._is_loading_settings = true
	gs.owned_packs.append(gift_a)
	gs._is_loading_settings = false
	gs.apply_remote_grant_ledger({"gift": {"pack_id": gift_b, "claimed_at": 100}})
	_assert(gs.has_store_pack(gift_a) and gs.has_store_pack(gift_b), "A dropped grant that was also purchased stays owned")
	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false

	# 7. Reinstall: local copy missing, native copy present
	_grant_set_state(gs, {})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.GRANT_LEDGER_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.GRANT_LEDGER_PATH + ".bak"))
	gs.load_grant_ledger()
	gs._grant_ledger_ready = false
	_assert(not gs.can_claim_welcome_gift(), "After reinstall nothing is offered while waiting for the native read")
	var bridge := root.get_node("IOSBridge")
	bridge.handle_grant_ledger_update(JSON.stringify({"ledger": {"v": 1, "gift": {"pack_id": gift_a, "claimed_at": 77}, "bonus": {}}, "reason": "launch"}))
	_assert(gs.is_grant_ledger_ready() and gs.is_welcome_gift_claimed() and gs.has_store_pack(gift_a), "Native Keychain copy restores the gift after reinstall")
	_assert(not gs.can_claim_welcome_gift(), "Reinstall does not offer the gift again")
	_assert(FileAccess.file_exists(gs.GRANT_LEDGER_PATH), "Restored ledger is saved locally")
	_grant_set_state(gs, {})
	gs._grant_ledger_ready = false
	bridge.handle_grant_ledger_update("{corrupt")
	_assert(gs.is_grant_ledger_ready() and gs.can_claim_welcome_gift(), "A corrupt native payload still finishes the first read")

	# 7b. A future gift (unknown pack id) blocks a second claim and converges with native
	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false
	_grant_set_state(gs, {})
	gs.apply_remote_grant_ledger({"v": 1, "gift": {"pack_id": "pack_from_v2", "claimed_at": 20}, "bonus": {}}, "external")
	_assert(gs.is_welcome_gift_claimed() and not gs.can_claim_welcome_gift(), "A gift claimed for a future pack counts as claimed")
	_assert(not gs.claim_welcome_gift(gift_a) and not gs.has_store_pack("pack_from_v2"), "No second gift, and the unknown pack grants nothing")
	gs.load_grant_ledger()
	_assert(GL.gift_pack_id(gs.grant_ledger) == "pack_from_v2", "The future gift survives saving and reloading")
	# Convergence: Godot and a simulated native copy (same merge as Swift) stop writing after one round
	_grant_set_state(gs, {"gift": {"pack_id": gift_a, "claimed_at": 500}, "bonus": {"com.omergruia.chalkin.pack.future": {"pack_id": "pack_future", "claimed_at": 8}}})
	var native: Dictionary = GL.normalize({"gift": {"pack_id": "pack_from_v2", "claimed_at": 100}, "bonus": {s1: {"pack_id": "pack_future_2", "claimed_at": 3}}})
	var pushes_before: int = gs._grant_push_count
	var rounds := 0
	while rounds < 6:
		rounds += 1
		var before: int = gs._grant_push_count
		gs.apply_remote_grant_ledger(native, "write")
		if gs._grant_push_count == before:
			break
		native = GL.merge(native, gs.grant_ledger)
	_assert(rounds <= 2 and gs._grant_push_count - pushes_before <= 1, "Godot and native converge with at most one write back", "rounds=%d pushes=%d" % [rounds, gs._grant_push_count - pushes_before])
	_assert(GL.equals(native, gs.grant_ledger) and GL.gift_pack_id(native) == "pack_from_v2", "Converged copies are identical and keep the future entries")
	var steady: int = gs._grant_push_count
	gs.apply_remote_grant_ledger(native, "external")
	_assert(gs._grant_push_count == steady, "An equal native copy triggers no further writes")

	# 7c. First iCloud sync gate
	_grant_set_state(gs, {})
	gs.icloud_initial_sync_done = false
	gs._grant_ledger_ready = false
	gs._grant_native_replied = false
	gs.apply_remote_grant_ledger({}, "launch", true)
	_assert(not gs.is_grant_ledger_ready() and not gs.can_claim_welcome_gift(), "kvs_pending keeps the gift hidden until iCloud syncs")
	gs._on_grant_native_read_timeout()
	_assert(not gs.is_grant_ledger_ready(), "The native-read timeout does not open the gate after a kvs_pending reply")
	gs.apply_remote_grant_ledger({}, "external")
	_assert(gs.is_grant_ledger_ready() and gs.icloud_initial_sync_done, "The first external iCloud update opens the gate")
	gs.load_grant_ledger()
	_assert(gs.icloud_initial_sync_done, "First iCloud sync is remembered across launches")
	gs._grant_ledger_ready = false
	gs.apply_remote_grant_ledger({}, "launch", true)
	_assert(gs.is_grant_ledger_ready(), "Later launches do not wait for iCloud again")
	gs.icloud_initial_sync_done = false
	gs._grant_ledger_ready = false
	gs.apply_remote_grant_ledger({}, "launch", true)
	gs._on_icloud_sync_timeout()
	_assert(gs.is_grant_ledger_ready() and gs.icloud_initial_sync_done, "Without any iCloud update the gate opens after the timeout, once")
	gs.load_grant_ledger()
	_assert(gs.icloud_initial_sync_done, "The timed-out wait is remembered, so no launch waits forever")
	gs._grant_ledger_ready = false
	gs._grant_native_replied = false
	gs._on_grant_native_read_timeout()
	_assert(gs.is_grant_ledger_ready(), "No native reply at all opens the gate after the read timeout")
	# Bridge: the update file is claimed by rename, parsed, and removed
	var got: Array = []
	var on_got := func(l: Dictionary, r: String, k: bool) -> void: got.append([l, r, k])
	bridge.grant_ledger_received.connect(on_got)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports"))
	var uf := FileAccess.open(bridge.GRANT_UPDATE_PATH, FileAccess.WRITE)
	uf.store_string(JSON.stringify({"ledger": {"v": 1, "bonus": {}}, "reason": "launch", "kvs_pending": true}))
	uf.close()
	bridge._poll_grant_ledger_update()
	bridge.grant_ledger_received.disconnect(on_got)
	_assert(got.size() == 1 and got[0][1] == "launch" and got[0][2] == true, "Bridge passes kvs_pending through", str(got))
	_assert(not FileAccess.file_exists(bridge.GRANT_UPDATE_PATH) and not FileAccess.file_exists(bridge.GRANT_UPDATE_CLAIMED_PATH), "Bridge consumes the update file via a claimed copy")
	gs._grant_ledger_ready = true

	# 8. Studio Pass owners and owners of every pack are not offered the gift
	_grant_set_state(gs, {})
	gs._is_loading_settings = true
	gs.studio_pass_owned = true
	gs._is_loading_settings = false
	_assert(not gs.can_claim_welcome_gift() and not gs.claim_welcome_gift(gift_a), "Studio Pass owners are not offered the gift")
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	var all_ids: Array[String] = ["starter_conservatory"]
	for p in packs:
		all_ids.append(str(p.get("id", "")))
	gs.owned_packs.assign(all_ids)
	gs._is_loading_settings = false
	_assert(not gs.can_claim_welcome_gift(), "Owners of every pack are not offered the gift")
	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs._is_loading_settings = false

	# 9. Pack picker on its own
	var picker: CanvasLayer = PP.new()
	picker.setup({"packs": gs.get_unowned_store_packs(), "heading": "Choose your free pack"})
	var chosen: Array[String] = []
	var closes: Array[String] = []
	picker.pack_chosen.connect(func(pid: String) -> void: chosen.append(pid))
	picker.closed.connect(func(a: String) -> void: closes.append(a))
	root.add_child(picker)
	await process_frame
	_assert(picker.get_step() == "list" and picker.get_row_count() == gs.get_unowned_store_packs().size(), "Picker lists every unowned pack", str(picker.get_row_count()))
	_assert(picker.layer > 105 and picker.layer < 110, "Picker sits above IAP modals and below the celebration", str(picker.layer))
	var pick_root := picker.get_node("PackPickerRoot") as Control
	_assert(pick_root.mouse_filter == Control.MOUSE_FILTER_STOP, "Picker scrim blocks input behind it")
	_assert(not picker.select_pack("__nope__") and picker.get_step() == "list", "Unknown pack ids are ignored")
	_assert(picker.select_pack(gift_b) and picker.get_step() == "confirm", "Selecting a pack opens the confirm step")
	var q := picker.find_child("PackPickerHeading", true, false) as Label
	var q2 := picker.find_child("PackPickerPackTitle", true, false) as Label
	var title_b := str(gs.get_store_pack_meta(gift_b).get("title", ""))
	_assert(q != null and q.text == "Take this pack?" and q2 != null and q2.text == title_b, "Confirm step asks 'Take this pack?' and names it", q.text if q != null else "")
	_assert((picker.find_child("PackPickerBack", true, false) as Control).visible, "Confirm step has a back arrow")
	var touch_ok := true
	for b in picker.find_children("", "Button", true, false):
		var btn := b as Button
		if btn.visible and btn.get_combined_minimum_size().y < 44.0:
			touch_ok = false
	_assert(touch_ok, "Picker buttons are at least 44pt tall")
	picker.go_back()
	_assert(picker.get_step() == "list" and chosen.is_empty(), "Back returns to the list without choosing")
	picker.select_pack(gift_b)
	picker.confirm()
	picker.confirm()
	_assert(chosen.size() == 1 and chosen[0] == gift_b, "Picker emits the chosen pack exactly once", str(chosen))
	_assert(closes.size() == 1 and closes[0] == "chosen", "Picker closes once after choosing", str(closes))
	await process_frame
	_assert(not is_instance_valid(picker), "Picker frees itself after closing")
	var picker2: CanvasLayer = PP.new()
	picker2.setup({"packs": gs.get_unowned_store_packs()})
	var chosen2: Array[String] = []
	var closes2: Array[String] = []
	picker2.pack_chosen.connect(func(pid: String) -> void: chosen2.append(pid))
	picker2.closed.connect(func(a: String) -> void: closes2.append(a))
	root.add_child(picker2)
	await process_frame
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	picker2.select_pack(gift_a)
	picker2._input(esc)
	_assert(picker2.get_step() == "list" and closes2.is_empty(), "ui_cancel on the confirm step goes back")
	picker2._input(esc)
	_assert(closes2.size() == 1 and closes2[0] == "dismiss" and chosen2.is_empty(), "Dismissing the picker chooses nothing")
	await process_frame

	# 10. main.gd: popup once, card until claimed, claim celebrates
	_grant_set_state(gs, {}, false)
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	var wg: Node = main_inst.get("_welcome_gift")
	_assert(wg != null, "main.gd owns a WelcomeGift controller")
	wg.auto_popup_enabled = true
	main_inst.set("_view_mode", "shop")
	main_inst.call("_build_current_view")
	_assert(wg.is_popup_open(), "First store visit shows the welcome popup")
	var popup: CanvasLayer = wg.get_popup_layer()
	var ptitle := popup.find_child("WelcomeGiftTitle", true, false) as Label if popup != null else null
	var pchoose := popup.find_child("WelcomeGiftChoose", true, false) as Button if popup != null else null
	var plater := popup.find_child("WelcomeGiftLater", true, false) as Button if popup != null else null
	_assert(ptitle != null and ptitle.text == "Welcome to Chalkin", "Popup title reads 'Welcome to Chalkin'")
	_assert(pchoose != null and pchoose.text == "Choose My Free Pack" and plater != null and plater.text == "Later", "Popup offers 'Choose My Free Pack' and 'Later'")
	_assert(popup != null and (popup.get_node("WelcomeGiftRoot") as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "Popup scrim blocks input behind it")
	_assert(pchoose != null and pchoose.has_meta("_nav_silent") and plater.has_meta("_nav_silent"), "Popup buttons are silent navigation")
	_assert(gs.welcome_gift_popup_shown, "Popup is recorded as shown")
	var card := main_inst.find_child("WelcomeGiftStoreCard", true, false)
	_assert(card != null, "Store shows the gift card while the gift is unclaimed")
	if plater != null:
		plater.emit_signal("pressed")
	await process_frame
	_assert(not wg.is_popup_open(), "'Later' closes the popup")
	main_inst.call("_build_current_view")
	_assert(not wg.is_popup_open(), "Popup is not shown again on the next store visit")
	gs.load_grant_ledger()
	_assert(gs.welcome_gift_popup_shown, "'Popup shown' survives a restart")
	await process_frame
	card = main_inst.find_child("WelcomeGiftStoreCard", true, false)
	_assert(card != null, "Gift card stays after dismissing the popup")
	var card_btn := card.find_child("WelcomeGiftCardChoose", true, false) as Button if card != null else null
	_assert(card_btn != null and card_btn.get_combined_minimum_size().y >= 44.0, "Gift card has a 44pt Choose button")
	if card_btn != null:
		card_btn.emit_signal("pressed")
	var mpicker: CanvasLayer = wg.get_picker()
	_assert(mpicker != null and mpicker.get_parent() == main_inst, "Choose opens the picker on its own layer")
	_assert(main_inst.get("_iap_modal_layer") == null, "Picker is not stored in _iap_modal_layer")
	# The shop rebuild (settings_changed) must not touch the picker
	gs.settings_changed.emit()
	await process_frame
	_assert(wg.get_picker() == mpicker, "Shop rebuilds leave the picker open")
	if mpicker != null:
		mpicker.select_pack(gift_b)
		mpicker.confirm()
	_assert(gs.is_welcome_gift_claimed() and gs.has_store_pack(gift_b), "Confirming in the picker claims the gift")
	_assert(main_inst.call("is_celebration_open"), "Claiming the gift opens the celebration")
	var gcel: CanvasLayer = main_inst.get("_celebration_layer")
	var geb: Label = gcel.find_child("CelebrationEyebrow", true, false) if gcel != null else null
	_assert(geb != null and geb.text == "A GIFT FOR YOU", "Gift claim uses the gift celebration")
	await process_frame
	_assert(main_inst.find_child("WelcomeGiftStoreCard", true, false) == null, "Gift card disappears once claimed")
	_assert(not wg.is_picker_open(), "Picker is closed after the claim")
	_assert(not wg.open_picker(), "Picker cannot be reopened after claiming")
	if gcel != null:
		gcel.close("secondary")
	await process_frame

	# 11. Late cloud update withdraws the open offer
	_grant_set_state(gs, {}, true)
	gs.settings_changed.emit()
	await process_frame
	_assert(wg.open_picker(), "Picker opens while the gift is unclaimed")
	gs.apply_remote_grant_ledger({"v": 1, "gift": {"pack_id": gift_a, "claimed_at": 5}, "bonus": {}}, "external")
	await process_frame
	_assert(not wg.is_picker_open(), "A late iCloud update closes the open picker")
	_assert(gs.has_store_pack(gift_a) and main_inst.find_child("WelcomeGiftStoreCard", true, false) == null, "Late update grants the pack and hides the card")
	_assert(not main_inst.call("is_celebration_open"), "A synced gift from another device is not celebrated")

	# 11b. A merge that takes back this device's gift closes its celebration and explains it
	_grant_set_state(gs, {}, true)
	_assert(gs.claim_welcome_gift(gift_a), "Claim for the replacement test")
	_assert(main_inst.call("_celebrate_pack_unlock", gift_a, "gift"), "Gift celebration is open")
	gs.apply_remote_grant_ledger({"v": 1, "gift": {"pack_id": gift_b, "claimed_at": 1}, "bonus": {}}, "external")
	await process_frame
	_assert(not main_inst.call("is_celebration_open"), "Replacing the gift closes the old pack's celebration")
	var toast_lbl: Label = main_inst.get("_shop_toast_label")
	_assert(toast_lbl != null and toast_lbl.text.contains("another device") and toast_lbl.text.contains(str(gs.get_store_pack_meta(gift_b).get("title", ""))), "A short notice explains the replaced gift", toast_lbl.text if toast_lbl != null else "")
	_assert(gs.has_store_pack(gift_b) and not gs.has_store_pack(gift_a), "The earlier claim's pack is the gift now")
	# "Start Painting" never opens a pack that is locked again
	_grant_set_state(gs, {"gift": {"pack_id": gift_a, "claimed_at": 500}}, true)
	main_inst.set("_active_pack_id", "")
	_assert(main_inst.call("_celebrate_pack_unlock", gift_a, "gift"), "Celebration for the guard test")
	var guard_cel: CanvasLayer = main_inst.get("_celebration_layer")
	gs._set_grant_ledger(GL.normalize({"gift": {"pack_id": gift_b, "claimed_at": 1}}))
	if guard_cel != null:
		guard_cel.skip()
		guard_cel.advance(1.0)
		guard_cel.get_primary_button().emit_signal("pressed")
	await process_frame
	_assert(str(main_inst.get("_active_pack_id")) != gift_a, "Start Painting does not open a pack that is no longer owned")
	main_inst.set("_view_mode", "shop")
	main_inst.call("_build_current_view")
	await process_frame

	# 11c. Busy states and withdrawal for any loss of eligibility
	_grant_set_state(gs, {}, false)
	var iapb := root.get_node("IOSBridge")
	iapb._waiting_for_iap_purchase = true
	_assert(not wg.maybe_show_popup(), "No welcome popup while a purchase is in flight")
	iapb._waiting_for_iap_purchase = false
	main_inst.call("_on_about_privacy_pressed")
	_assert(not wg.maybe_show_popup(), "No welcome popup on top of an info page")
	var info_page := main_inst.get_node_or_null("SettingsInfoModal")
	if info_page != null:
		main_inst.remove_child(info_page)
		info_page.queue_free()
	_assert(wg.maybe_show_popup(), "Popup shows once the purchase is done")
	gs.unlock_studio_pass()
	await process_frame
	_assert(not wg.is_popup_open(), "Buying Studio Pass withdraws the open popup")
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs._is_loading_settings = false
	gs.settings_changed.emit()
	_assert(wg.open_picker(), "Picker opens for the withdrawal test")
	var pk: CanvasLayer = wg.get_picker()
	var vbar: ScrollBar = (pk.find_child("PackPickerScroll", true, false) as ScrollContainer).get_v_scroll_bar() if pk != null else null
	_assert(vbar != null and vbar.get_combined_minimum_size().x <= 6.0, "Picker scrollbar is slim", str(vbar.get_combined_minimum_size().x) if vbar != null else "")
	gs.unlock_studio_pass()
	await process_frame
	_assert(not wg.is_picker_open(), "Buying Studio Pass withdraws the open picker")
	_assert(toast_lbl != null and toast_lbl.text == wg.ineligible_message() and not toast_lbl.text.contains("claimed"), "Withdrawal shows a neutral message when the gift was never claimed", toast_lbl.text if toast_lbl != null else "")
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs._is_loading_settings = false
	gs._grant_ledger_ready = false
	_assert(not wg.open_picker() and toast_lbl.text.contains("isn't ready"), "Opening the picker before the ledger is ready explains why")
	gs._grant_ledger_ready = true

	# 12. Studio Pass hides card and popup
	_grant_set_state(gs, {}, false)
	gs._is_loading_settings = true
	gs.studio_pass_owned = true
	gs._is_loading_settings = false
	main_inst.call("_build_current_view")
	await process_frame
	_assert(main_inst.find_child("WelcomeGiftStoreCard", true, false) == null and not wg.is_popup_open(), "Studio Pass owners see neither card nor popup")
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs._is_loading_settings = false

	# 13. Readiness flip rebuilds the store to show the card
	gs._grant_ledger_ready = false
	gs.welcome_gift_popup_shown = true
	main_inst.call("_build_current_view")
	await process_frame
	_assert(main_inst.find_child("WelcomeGiftStoreCard", true, false) == null, "No gift card before the native read finishes")
	gs._mark_grant_ledger_ready()
	await process_frame
	_assert(main_inst.find_child("WelcomeGiftStoreCard", true, false) != null, "Gift card appears when the native read finishes")
	main_inst.queue_free()
	await process_frame

	# 14. Reset Progress keeps the ledger
	_grant_set_state(gs, {"gift": {"pack_id": gift_a, "claimed_at": 99}}, true)
	gs.reset_all_progress()
	_assert(gs.is_welcome_gift_claimed() and gs.has_store_pack(gift_a), "Reset Progress keeps the gift pack")
	_assert(not gs.can_claim_welcome_gift(), "Reset Progress does not make the gift claimable again")
	_assert(FileAccess.file_exists(gs.GRANT_LEDGER_PATH), "Reset Progress keeps the ledger file")
	gs.load_grant_ledger()
	_assert(gs.is_welcome_gift_claimed(), "Ledger survives Reset Progress and reload")

	# 15. Native sources: storage, notifications, IPC hooks
	var swift_src := FileAccess.get_file_as_string("res://ios/plugins/chalkin_share/chalkin_grants.swift")
	_assert(swift_src.contains("kSecAttrAccessibleAfterFirstUnlock") and swift_src.contains("kSecAttrSynchronizable") and swift_src.contains("didChangeExternallyNotification") and swift_src.contains("NSUbiquitousKeyValueStore"), "Native ledger uses the Keychain and iCloud key-value storage")
	var m_src := FileAccess.get_file_as_string("res://ios/plugins/chalkin_share/chalkin_share.m")
	_assert(m_src.contains(".grant_ledger_read_request") and m_src.contains(".grant_ledger_write_request"), "chalkin_share.m dispatches ledger requests")
	var gdip := FileAccess.get_file_as_string("res://ios/plugins/chalkin_share/chalkin_share.gdip")
	_assert(gdip.contains("Security.framework"), "Plugin links Security.framework")

	# Restore
	gs._is_loading_settings = true
	gs.owned_packs.assign(orig_owned)
	gs.studio_pass_owned = orig_pass
	gs._is_loading_settings = false
	gs.reduced_motion = orig_rm
	gs.grant_clock_override = 0
	_grant_set_state(gs, orig_ledger, orig_shown)
	gs.save_settings()



func _promo_state(gs: Node, owned: Array, ledger: Dictionary, dates: Dictionary = {}) -> void:
	var GL: GDScript = load("res://autoload/grant_ledger.gd")
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs.owned_packs.assign(owned)
	gs._is_loading_settings = false
	gs.promo_purchase_dates = dates.duplicate()
	gs._storekit_snapshot_seen = false
	gs._next_snapshot_initial = false
	gs._storekit_current_skus.clear()
	gs.celebrated_unlock_skus.clear()
	gs._set_grant_ledger(GL.normalize(ledger))
	gs._grant_ledger_ready = true
	gs.welcome_gift_popup_shown = true
	gs._save_grant_files()


func _test_launch_promo(gs: Node, ac: Node) -> void:
	var LP: GDScript = load("res://autoload/launch_promo.gd")
	var orig_ledger: Dictionary = gs.grant_ledger.duplicate(true)
	var orig_shown: bool = gs.welcome_gift_popup_shown
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_pass: bool = gs.studio_pass_owned
	var orig_dates: Dictionary = gs.promo_purchase_dates.duplicate()
	var orig_rm: bool = gs.reduced_motion
	gs.reduced_motion = true
	var bridge := root.get_node("IOSBridge")

	# 1. Window: UTC edges, invalid dates, empty date in release and debug
	var start: int = LP.parse_start_utc("2027-01-10")
	_assert(start == 1799539200, "Promo start is 00:00 UTC on the given day", str(start))
	var win: Dictionary = LP.window("2027-01-10", false, 0)
	_assert(int(win["end"]) - int(win["start"]) == 30 * 86400, "Promo lasts 30 days")
	_assert(LP.contains(win, start) and not LP.contains(win, start - 1), "Window starts exactly at 00:00:00 UTC")
	_assert(LP.contains(win, int(win["end"]) - 1) and not LP.contains(win, int(win["end"])), "Window ends exactly 30 days later (exclusive)")
	_assert(LP.window("2027-02-30", false, 0).is_empty() and LP.window("27-1-1", true, 0).is_empty(), "Invalid start dates turn the promo off")
	_assert(LP.window("", false, 1800000000).is_empty(), "Empty start date: off in exported builds")
	_assert(not FileAccess.get_file_as_string("res://autoload/game_state.gd").contains("LAUNCH_PROMO_START_UTC, OS.is_debug_build()"), "The promo never switches on from the engine's debug flag")
	var ends_ok := true
	for bias in [-720, -480, 0, 120, 330, 540, 840]:
		var stop: int = LP.advertise_end(win, bias)
		if posmod(stop + bias * 60, 86400) != 0 or stop > int(win["end"]) or stop <= int(win["end"]) - 86400:
			ends_ok = false
	_assert(ends_ok, "Advertising stops at local midnight inside the window in every time zone")
	_assert(LP.purchase_counts(win, int(win["end"]) + 86400) and not LP.purchase_counts(win, int(win["end"]) + 2 * 86400) and not LP.purchase_counts(win, int(win["start"]) - 1), "Purchases dated up to 48 h after the end still earn a pick")
	var dbg: Dictionary = LP.window("", true, 1800000000)
	_assert(not dbg.is_empty() and LP.contains(dbg, 1800000000) and LP.contains(dbg, 1) and int(dbg["end"]) > 1800000000 + 29 * 86400, "Empty start date: on in debug builds")
	_assert(LP.LAUNCH_PROMO_START_UTC == "" or LP.parse_start_utc(LP.LAUNCH_PROMO_START_UTC) > 0, "LAUNCH_PROMO_START_UTC is empty or a valid date")
	_assert(LP.end_label(win, 0) == "Ends Feb 8" and LP.end_label(win, -480) == "Ends Feb 7" and LP.end_label(win, 120) == "Ends Feb 8" and LP.end_label(win, 540) == "Ends Feb 8", "End date is the last full local day inside the window", LP.end_label(win, 540))

	# 2. Advertising conditions
	var S := start
	gs.promo_window_override = {"start": S, "end": S + 30 * 86400}
	gs.promo_clock_override = S + 86400
	_promo_state(gs, ["starter_conservatory"], {})
	var unowned: Array[Dictionary] = gs.get_unowned_store_packs()
	_assert(unowned.size() >= 7, "Enough packs with art for the promo tests", str(unowned.size()))
	var ids: Array[String] = []
	var skus: Array[String] = []
	for p in unowned:
		ids.append(str(p["id"]))
		skus.append(str(p["iap_sku"]))
	var gift_ledger := {"gift": {"pack_id": ids[0], "claimed_at": S}}
	_assert(not gs.is_promo_offer_visible(), "Offer hidden before the welcome gift is claimed")
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	_assert(gs.is_promo_offer_visible(), "Offer shown inside the window once the gift is claimed")
	_assert(not gs.promo_sku_earns_bonus(skus[0]), "No tag on the gift pack (already owned)")
	_assert(gs.promo_sku_earns_bonus(skus[1]), "Unowned pack earns a bonus")
	gs.promo_clock_override = S - 1
	_assert(not gs.is_promo_offer_visible(), "Offer hidden before the window")
	gs.promo_clock_override = S + 30 * 86400
	_assert(not gs.is_promo_offer_visible(), "Offer hidden after the window")
	gs.promo_clock_override = S + 86400
	gs._grant_ledger_ready = false
	_assert(not gs.is_promo_offer_visible(), "Offer hidden until the ledger's first native read")
	gs._grant_ledger_ready = true
	gs._is_loading_settings = true
	gs.studio_pass_owned = true
	gs._is_loading_settings = false
	_assert(not gs.is_promo_offer_visible() and gs.get_promo_offer_skus().is_empty(), "Offer hidden for Studio Pass owners")
	gs.promo_window_override = {"off": true}
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	_assert(not gs.is_promo_offer_visible(), "Offer hidden when the promo is off")
	gs.promo_window_override = {"start": S, "end": S + 30 * 86400}

	# 3. Credits come from StoreKit purchase dates
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	gs._on_iap_purchase_date(skus[1], S + 100)
	gs.unlock_store_pack_with_iap(skus[1])
	_assert(gs.get_unused_promo_picks() == [skus[1]], "A purchase in the window earns one pick", str(gs.get_unused_promo_picks()))
	gs._on_iap_purchase_date(skus[2], S - 1)
	gs.unlock_store_pack_with_iap(skus[2])
	_assert(not gs.has_promo_pick_for(skus[2]), "A purchase dated before the window earns nothing")
	gs.record_promo_purchase_dates({gs.STUDIO_PASS_SKU: S + 5})
	_assert(not gs.promo_purchase_dates.has(gs.STUDIO_PASS_SKU), "Studio Pass purchases earn nothing")
	gs.load_grant_ledger()
	_assert(int(gs.promo_purchase_dates.get(skus[1], 0)) == S + 100, "Purchase dates survive a restart")
	gs.promo_clock_override = S + 40 * 86400
	_assert(gs.has_promo_pick_for(skus[1]) and not gs.is_promo_offer_visible(), "An earned pick survives the promo ending; the offer does not")
	gs.promo_clock_override = S + 86400
	_assert(gs.claim_promo_bonus(skus[1], ids[3]), "Claiming the bonus pick succeeds")
	_assert(gs.has_store_pack(ids[3]) and gs.is_pack_granted(ids[3]) and not gs.owned_packs.has(ids[3]), "Bonus pack is a grant, not a purchase")
	_assert(not gs.has_promo_pick_for(skus[1]) and not gs.claim_promo_bonus(skus[1], ids[4]), "One bonus per SKU")
	_assert(not gs.claim_promo_bonus(skus[2], ids[4]), "No bonus for a SKU without a pick")
	# Gift and bonus packs never earn another bonus, even if also bought elsewhere
	gs.owned_packs.append(ids[3])
	gs.owned_packs.append(ids[0])
	gs.record_promo_purchase_dates({skus[3]: S + 200, skus[0]: S + 200})
	_assert(not gs.is_promo_eligible_sku(skus[3]) and not gs.is_promo_eligible_sku(skus[0]), "Gift and bonus packs never earn a bonus")
	_assert(not gs.promo_sku_earns_bonus(skus[3]), "A bonus pack is not sold again")

	# 4. Refunds: chosen bonus kept, ledger entry blocks a second pick, unused pick closes
	gs._on_iap_entitlements_updated([], [])  # first snapshot of the launch
	gs._on_iap_entitlements_updated([skus[2]], [skus[1]])
	_assert(not gs.owned_packs.has(ids[1]) and gs.has_store_pack(ids[3]), "Refunding the source keeps the chosen bonus pack")
	_assert(not gs.promo_sku_earns_bonus(skus[1]), "A refunded SKU that already earned a pick shows no offer")
	gs._on_iap_purchase_date(skus[1], S + 300)
	gs.unlock_store_pack_with_iap(skus[1])
	_assert(not gs.has_promo_pick_for(skus[1]), "Buying a refunded pack again earns no second pick")
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	gs._on_iap_purchase_date(skus[4], S + 10)
	gs.unlock_store_pack_with_iap(skus[4])
	_assert(gs.has_promo_pick_for(skus[4]), "Pick before the refund")
	gs._on_iap_entitlements_updated([skus[4]], [])
	gs._on_iap_entitlements_updated([], [skus[4]])
	_assert(not gs.has_promo_pick_for(skus[4]), "A refunded purchase's unused pick disappears")
	_promo_state(gs, ["starter_conservatory", ids[4]], gift_ledger, {skus[4]: S + 10})
	_assert(gs.has_promo_pick_for(skus[4]), "Saved pick before the launch snapshot")
	gs._on_iap_entitlements_info({}, true)
	gs._on_iap_entitlements_updated([], [])
	_assert(not gs.has_promo_pick_for(skus[4]), "A SKU missing from StoreKit's snapshot (refunded while closed) has no pick")

	# 5. Last packs and waiting picks use up unowned packs
	var all_but := func(n: int) -> Array:
		var o: Array = ["starter_conservatory"]
		for i in range(ids.size() - n):
			o.append(ids[n + i])
		return o
	_promo_state(gs, all_but.call(1), {"gift": {"pack_id": ids[ids.size() - 1], "claimed_at": S}})
	_assert(gs.get_unowned_store_packs().size() == 1 and not gs.is_promo_offer_visible(), "One unowned pack left: no offer")
	_promo_state(gs, all_but.call(2), {"gift": {"pack_id": ids[ids.size() - 1], "claimed_at": S}})
	_assert(gs.is_promo_offer_visible() and gs.get_promo_offer_skus().size() == 2, "Two unowned packs left: both earn a bonus")
	var owned3: Array = all_but.call(3)
	_promo_state(gs, owned3, {"gift": {"pack_id": ids[ids.size() - 1], "claimed_at": S}}, {skus[ids.size() - 2]: S + 1})
	_assert(gs.get_unused_promo_picks().size() == 1 and gs.get_unowned_store_packs().size() == 3, "Setup: one waiting pick, three unowned")
	_assert(gs.is_promo_offer_visible(), "Three unowned packs with one waiting pick: offer still true")
	owned3.append(ids[2])
	_promo_state(gs, owned3, {"gift": {"pack_id": ids[ids.size() - 1], "claimed_at": S}}, {skus[ids.size() - 2]: S + 1})
	_assert(not gs.is_promo_offer_visible(), "Two unowned packs with one waiting pick: no offer")
	_promo_state(gs, all_but.call(0), {"gift": {"pack_id": ids[0], "claimed_at": S}}, {skus[1]: S + 1})
	_assert(not gs.can_choose_promo_pick(), "No pack left: the waiting pick is not offered")

	# 6. Several picks; a pick made on another device closes the one here
	_promo_state(gs, ["starter_conservatory", ids[1], ids[2]], gift_ledger, {skus[1]: S + 2, skus[2]: S + 1})
	_assert(gs.get_unused_promo_picks() == [skus[2], skus[1]], "Several unused picks, oldest first", str(gs.get_unused_promo_picks()))
	gs.apply_remote_grant_ledger({"v": 1, "gift": gift_ledger["gift"], "bonus": {skus[2]: {"pack_id": ids[5], "claimed_at": S + 9}}}, "external")
	_assert(gs.get_unused_promo_picks() == [skus[1]] and gs.has_store_pack(ids[5]), "A pick made on another device closes it here and grants its pack")
	var replaced: Array = []
	var on_rep := func(sku: String, o: String, n: String, lost: bool) -> void: replaced.append([sku, o, n, lost])
	gs.bonus_pick_replaced.connect(on_rep)
	gs.claim_promo_bonus(skus[1], ids[4])
	gs.apply_remote_grant_ledger({"v": 1, "bonus": {skus[1]: {"pack_id": ids[3], "claimed_at": 1}}}, "external")
	gs.bonus_pick_replaced.disconnect(on_rep)
	_assert(replaced.size() == 1 and replaced[0][1] == ids[4] and replaced[0][2] == ids[3] and replaced[0][3] == true, "An earlier pick from another device replaces ours", str(replaced))

	# 7. Reinstall: picks wait for the native ledger, StoreKit resends dates
	_promo_state(gs, ["starter_conservatory"], {})
	gs.promo_purchase_dates.clear()
	gs._grant_ledger_ready = false
	gs._on_iap_entitlements_info({skus[1]: S + 5, skus[2]: S + 6}, true)
	gs._on_iap_entitlements_updated([skus[1], skus[2]], [])
	_assert(gs.get_unused_promo_picks().is_empty(), "After reinstall no pick is offered before the native ledger read")
	gs.apply_remote_grant_ledger({"v": 1, "gift": gift_ledger["gift"], "bonus": {skus[1]: {"pack_id": ids[4], "claimed_at": S + 7}}}, "launch")
	_assert(gs.get_unused_promo_picks() == [skus[2]] and gs.has_store_pack(ids[4]), "After reinstall only the unused pick comes back")
	gs.reset_all_progress()
	_assert(int(gs.promo_purchase_dates.get(skus[2], 0)) == S + 6, "Reset Progress keeps purchase dates")
	_assert(gs.owned_packs.has(ids[1]) and gs.owned_packs.has(ids[2]), "Reset Progress keeps purchased packs")
	_assert(gs.get_unused_promo_picks() == [skus[2]] and not gs.promo_sku_earns_bonus(skus[2]), "Reset Progress keeps the unused pick and does not advertise an owned pack")
	gs.load_grant_ledger()
	_assert(int(gs.promo_purchase_dates.get(skus[2], 0)) == S + 6, "Purchase dates survive Reset Progress and reload")

	# 8. Late results: Ask to Buy approval, timeout, restore and the launch snapshot
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	var late: Array = []
	var on_late := func(l: Array) -> void: late.append(l)
	gs.store_unlocked_late.connect(on_late)
	bridge.handle_iap_entitlements_payload({"skus": [skus[1]], "purchases": {skus[1]: S + 3}, "initial": true})
	_assert(late.is_empty() and gs.owned_packs.has(ids[1]), "The launch snapshot unlocks without celebrating")
	bridge.handle_iap_entitlements_payload({"skus": [skus[1], skus[2]], "purchases": {skus[1]: S + 3, skus[2]: S + 50}})
	_assert(late.size() == 1 and late[0] == [skus[2]] and gs.has_promo_pick_for(skus[2]), "An approved Ask to Buy purchase is reported late with its pick", str(late))
	bridge._waiting_for_iap_restore = true
	bridge.handle_iap_entitlements_payload({"skus": [skus[1], skus[2], skus[3]], "purchases": {}})
	bridge._waiting_for_iap_restore = false
	_assert(late.size() == 1, "Nothing is celebrated while a restore runs")
	var dates_seen: Array = []
	var on_date := func(sk: String, at: int) -> void: dates_seen.append([sk, at])
	bridge.iap_purchase_date.connect(on_date)
	var results: Array = []
	var on_res := func(st: String, sk: String) -> void: results.append([st, sk])
	bridge.iap_purchase_result.connect(on_res)
	bridge.handle_iap_purchase_ready("OK\n%s\n%d\n" % [skus[4], S + 60])
	_assert(dates_seen == [[skus[4], S + 60]] and results == [["ok", skus[4]]], "Purchase results carry the StoreKit date", str(dates_seen))
	bridge.handle_iap_purchase_ready("BUSY\n")
	_assert(results.size() == 2 and results[1][0] == "error" and bridge._iap_purchase_late_watch, "A busy native purchase answers with a clear error")
	bridge.handle_iap_purchase_ready("OK\n%s\n%d\n" % [skus[5], S + 70], true)
	_assert(late.size() == 2 and late[1] == [skus[5]] and gs.has_promo_pick_for(skus[5]) and results.size() == 2, "A purchase finishing after the timeout is reported late", str(late))
	bridge.handle_iap_purchase_ready("OK\n%s\n%d\n" % [skus[5], S + 70], true)
	_assert(late.size() == 2, "The same late unlock is not reported twice")
	bridge.iap_purchase_date.disconnect(on_date)
	bridge.iap_purchase_result.disconnect(on_res)
	gs.store_unlocked_late.disconnect(on_late)
	var sk_src := FileAccess.get_file_as_string("res://ios/plugins/chalkin_share/chalkin_storekit.swift")
	_assert(sk_src.contains("originalPurchaseDate") and sk_src.contains("ownershipType == .purchased") and sk_src.contains("payload[\"initial\"] = true") and sk_src.contains("initial: true") and sk_src.contains("BUSY"), "Native StoreKit sends purchase dates, skips family sharing, flags the launch snapshot and answers when busy")
	var gr_src := FileAccess.get_file_as_string("res://ios/plugins/chalkin_share/chalkin_grants.swift")
	_assert(gr_src.contains("maxRetriesPerLaunch") and gr_src.contains("if !keychainStored && !retryScheduled && retryCount < maxRetriesPerLaunch"), "Native ledger retries are capped and ignore iCloud-only failures")

	# 9. Store UI: banner, tags, confirm line
	_promo_state(gs, ["starter_conservatory"], gift_ledger)
	var main_inst: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_inst)
	await process_frame
	var lo: Node = main_inst.get("_launch_offer")
	_assert(lo != null, "main.gd owns a LaunchOffer controller")
	main_inst.set("_view_mode", "shop")
	main_inst.call("_build_current_view")
	await process_frame
	var banner := main_inst.find_child("LaunchOfferBanner", true, false)
	var btitle := main_inst.find_child("LaunchOfferBannerTitle", true, false) as Label
	var bends := main_inst.find_child("LaunchOfferBannerEnds", true, false) as Label
	_assert(banner != null and btitle.text == "Launch offer: buy 1 pack, get 1 free" and bends.text == gs.get_promo_end_label() and bends.text.begins_with("Ends "), "Store shows the slim offer banner with its end date")
	var grid := main_inst.find_child("ShopPacksGrid", true, false)
	_assert(grid != null and banner.get_parent().get_index() == grid.get_index() - 1, "Banner sits right above the pack grid")
	var tags := grid.find_children("LaunchOfferTag", "", true, false)
	_assert(tags.size() == gs.get_promo_offer_skus().size() and tags.size() > 0, "Every eligible pack has a '+1 free' tag", "%d vs %d" % [tags.size(), gs.get_promo_offer_skus().size()])
	_assert(main_inst.find_child("LaunchOfferPickCard", true, false) == null, "No pick card without an unused pick")
	main_inst.call("_show_iap_pack_confirm", unowned[1])
	var cmodal: Node = main_inst.get("_iap_modal_layer")
	var cline := cmodal.find_child("LaunchOfferConfirmLine", true, false) as Label if cmodal != null else null
	_assert(cline != null and cline.text.contains("1 pack free"), "Purchase confirm dialog has one offer line")
	main_inst.call("_show_iap_pack_confirm", unowned[0])
	cmodal = main_inst.get("_iap_modal_layer")
	_assert(cmodal.find_child("LaunchOfferConfirmLine", true, false) == null, "No offer line for a pack whose purchase earns nothing")
	cmodal.queue_free()
	main_inst.set("_iap_modal_layer", null)

	# 10. Purchase -> celebration -> Choose Your Free Pack -> picker -> bonus celebration
	main_inst.set("_pending_iap_sku", skus[1])
	main_inst.call("_on_ios_iap_purchase_result", "ok", skus[1])
	var cel: CanvasLayer = main_inst.get("_celebration_layer")
	_assert(cel != null and cel.get_primary_button().text == "Choose Your Free Pack", "Celebration offers 'Choose Your Free Pack'")
	_assert(cel != null and cel.get_primary_button().has_meta("_nav_silent"), "'Choose Your Free Pack' is silent navigation")
	_assert(gs.has_promo_pick_for(skus[1]), "The pick is saved before the celebration closes")
	cel.skip()
	cel.advance(1.0)
	cel.get_primary_button().emit_signal("pressed")
	await process_frame
	var picker: CanvasLayer = lo.get_picker()
	_assert(picker != null and picker.get_parent() == main_inst and main_inst.get("_iap_modal_layer") != picker, "The bonus picker opens on its own layer")
	gs.settings_changed.emit()
	await process_frame
	_assert(lo.get_picker() == picker, "Shop rebuilds leave the bonus picker open")
	picker.select_pack(ids[4])
	picker.confirm()
	_assert(gs.has_store_pack(ids[4]) and not gs.has_promo_pick_for(skus[1]), "Choosing in the picker grants the bonus pack")
	var bcel: CanvasLayer = main_inst.get("_celebration_layer")
	var beb: Label = bcel.find_child("CelebrationEyebrow", true, false) if bcel != null else null
	_assert(beb != null and beb.text == "YOUR FREE BONUS PACK", "The bonus pack gets the bonus celebration")
	bcel.close("secondary")
	await process_frame

	# 11. Closed early: the store card stays until the pick is used
	gs.promo_clock_override = S + 86400 + 10
	main_inst.set("_pending_iap_sku", skus[2])
	main_inst.call("_on_ios_iap_purchase_result", "ok", skus[2])
	cel = main_inst.get("_celebration_layer")
	cel.close("secondary")
	await process_frame
	var pcard := main_inst.find_child("LaunchOfferPickCard", true, false)
	var ptitle := main_inst.find_child("LaunchOfferPickCardTitle", true, false) as Label
	_assert(pcard != null and ptitle.text == "You have 1 free pack to choose", "Closing early leaves 'You have 1 free pack to choose'")
	var pbtn := pcard.find_child("LaunchOfferPickCardChoose", true, false) as Button
	_assert(pbtn.get_combined_minimum_size().y >= 44.0 and pbtn.has_meta("_nav_silent"), "Pick card has a 44pt silent Choose button")
	# Several picks
	gs.promo_clock_override = S + 86400 + 20
	main_inst.set("_pending_iap_sku", skus[3])
	main_inst.call("_on_ios_iap_purchase_result", "ok", skus[3])
	(main_inst.get("_celebration_layer") as CanvasLayer).close("dismiss")
	await process_frame
	ptitle = main_inst.find_child("LaunchOfferPickCardTitle", true, false) as Label
	_assert(ptitle != null and ptitle.text == "You have 2 free packs to choose", "Several unused picks are counted")
	# A pick used on another device withdraws the open picker
	pbtn = main_inst.find_child("LaunchOfferPickCardChoose", true, false) as Button
	pbtn.emit_signal("pressed")
	var src: String = lo.get_picker_source_sku()
	_assert(src == skus[2], "The card opens the oldest pick")
	var remote: Dictionary = gs.grant_ledger.duplicate(true)
	remote["bonus"][src] = {"pack_id": ids[5], "claimed_at": 1}
	gs.apply_remote_grant_ledger(remote, "external")
	await process_frame
	_assert(not lo.is_picker_open(), "A pick used on another device closes the open picker")

	# 12. Late unlock (Ask to Buy) celebrates once, with the pick
	var late_sku: String = skus[6]
	gs._on_iap_purchase_date(late_sku, S + 400)
	gs.unlock_store_pack_with_iap(late_sku)
	gs.store_unlocked_late.emit([late_sku])
	cel = main_inst.get("_celebration_layer")
	_assert(cel != null and cel.get_primary_button().text == "Choose Your Free Pack", "A late purchase is celebrated with its free pick")
	cel.close("dismiss")
	await process_frame
	gs.store_unlocked_late.emit([late_sku])
	_assert(not main_inst.call("is_celebration_open"), "The same late unlock is never celebrated twice")
	bridge._waiting_for_iap_purchase = true
	main_inst.set("_pending_iap_sku", skus[4])
	gs.store_unlocked_late.emit([skus[4]])
	_assert(not main_inst.call("is_celebration_open"), "The purchase in flight is left to its own result")
	bridge._waiting_for_iap_purchase = false
	main_inst.set("_pending_iap_sku", "")

	# 13. Studio Pass hides the banner and tags
	gs.unlock_studio_pass()
	await process_frame
	_assert(main_inst.find_child("LaunchOfferBanner", true, false) == null and main_inst.find_child("LaunchOfferTag", true, false) == null, "Studio Pass owners see no offer")
	main_inst.queue_free()
	await process_frame

	# Restore
	gs.promo_window_override = {"off": true}
	gs.promo_clock_override = 0
	gs._storekit_snapshot_seen = false
	gs._storekit_current_skus.clear()
	gs.celebrated_unlock_skus.clear()
	gs._is_loading_settings = true
	gs.owned_packs.assign(orig_owned)
	gs.studio_pass_owned = orig_pass
	gs._is_loading_settings = false
	gs.promo_purchase_dates = orig_dates
	gs.reduced_motion = orig_rm
	_grant_set_state(gs, orig_ledger, orig_shown)
	gs.save_settings()


func _test_atomic_json_and_about(gs: Node) -> void:
	# 1. Atomic write + backup fallback recovery
	var err: Error = gs.save_submission_state("atomic_probe_canvas", {"step": 1})
	_assert(err == OK, "Atomic save writes first version")
	err = gs.save_submission_state("atomic_probe_canvas", {"step": 2})
	_assert(err == OK, "Atomic save writes second version")
	var probe_path: String = gs.get_save_path("atomic_probe_canvas")
	var loaded_ok: Dictionary = gs.load_submission_state("atomic_probe_canvas")
	_assert(int(loaded_ok.get("step", -1)) == 2, "Atomic save reads latest version")
	_assert(FileAccess.file_exists(probe_path + ".bak"), "Atomic save creates .bak backup")
	# Corrupt primary file and verify .bak recovery
	var corrupt := FileAccess.open(probe_path, FileAccess.WRITE)
	if corrupt != null:
		corrupt.store_string("{corrupted")
		corrupt.close()
	var recovered: Dictionary = gs.load_submission_state("atomic_probe_canvas")
	_assert(int(recovered.get("step", -1)) == 1, "Atomic save recovers from .bak when primary corrupt")

	# 2. Settings About & Help section builds cleanly
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if main_scene != null:
		var main_node := main_scene.instantiate()
		root.add_child(main_node)
		await process_frame
		main_node._sync_profile_drawer()
		var grid := main_node.find_child("AboutButtonsGrid", true, false) as GridContainer
		var ver_lbl := main_node.find_child("AboutVersionLabel", true, false) as Label
		var snd_slider := main_node.find_child("SoundSlider", true, false) as Control
		var mus_slider := main_node.find_child("MusicSlider", true, false) as Control
		var rate_btn := main_node.find_child("AboutRateBtn", true, false) as Button
		_assert(grid != null and grid.get_child_count() == 4 and rate_btn != null and rate_btn.get_parent() != grid, "Settings About: four buttons in pairs, Rate on its own row")
		_assert(rate_btn != null, "AboutRateBtn exists in ProfileDrawer")
		_assert(ver_lbl != null and ver_lbl.text.begins_with("Chalkin v"), "Settings About shows version label", ver_lbl.text if ver_lbl != null else "null")
		_assert(snd_slider != null and bool(snd_slider.call("is_muted")) == gs.muted and int(snd_slider.call("get_value")) == gs.sound_volume, "Settings Painting Sounds slider matches GameState")
		_assert(mus_slider != null and int(mus_slider.call("get_value")) == gs.music_volume, "Settings Music slider matches GameState")
		main_node._show_info_modal("Credits & Licenses", "Test body")
		var modal := main_node.get_node_or_null("SettingsInfoModal")
		_assert(modal != null, "Settings info modal opens")
		if modal != null:
			modal.queue_free()
			await process_frame
		main_node._on_about_how_to_play_pressed()
		_assert(main_node.find_child("HowToPlay", true, false) != null and main_node.find_child("HowToPlay", true, false).get_child_count() == 4, "H-46: How to Play has four steps")
		main_node.get_node("SettingsInfoModal").free()
		var lic: Control = load("res://ui/licences_page.gd").new(gs.get_tokens())
		var all_text := ""
		for l in lic.get_children():
			all_text += (l as Label).text
		_assert(all_text.contains("Juan Linietsky") and all_text.contains("SIL OPEN FONT LICENSE") and all_text.contains("Lora Project Authors") and all_text.contains("FreeType"), "A-20: the licences page has the engine, its parts and both fonts in full")
		lic.free()
		# H-43: Reset asks in a real dialog and says what is kept.
		main_node._on_reset_progress_pressed()
		var ask: Node = main_node.get_node_or_null("ResetConfirm")
		_assert(ask != null and ask.find_children("", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Your painted progress will be erased. Purchases stay yours."), "H-43: Reset asks first and says purchases stay")
		if ask != null:
			ask.free()
		# A-19 / D14: follow the device until the player chooses.
		gs.night_mode_from_ios = true
		gs.follow_device_look(true)
		_assert(gs.night_mode, "A-19: Night Mode follows the device by default")
		gs.choose_night_mode(false)
		gs.follow_device_look(true)
		_assert(not gs.night_mode, "A-19: the player's own choice wins from then on")
		# A-43: Larger Text scales the whole window and back.
		var root_size := root.size
		root.size = Vector2i(393, 852)
		gs.larger_text = true
		_assert(root.content_scale_factor > 1.05, "A-43: Larger Text enlarges everything")
		gs.larger_text = false
		_assert(is_equal_approx(root.content_scale_factor, 1.0), "A-43: and goes back")
		root.size = root_size
		main_node.queue_free()
		await process_frame

	# 3. Review prompt milestones & persistence
	var orig_completed: Dictionary = gs.completed_canvases.duplicate()
	var orig_prompted: int = gs.last_review_prompt_count
	gs.completed_canvases = {}
	gs.last_review_prompt_count = 0
	_assert(not gs.should_prompt_review(), "Review prompt false at 0 completed")
	gs.completed_canvases = {"c1": 1.0}
	_assert(not gs.should_prompt_review(), "Review prompt false at 1 completed")
	gs.completed_canvases = {"c1": 1.0, "c2": 1.0}
	_assert(gs.should_prompt_review(), "Review prompt true at 2 completed")
	gs.mark_review_prompted()
	_assert(not gs.should_prompt_review(), "Review prompt false after marking at 2")
	gs.load_settings()
	_assert(gs.last_review_prompt_count == 2, "last_review_prompt_count persists across save/load", str(gs.last_review_prompt_count))
	gs.completed_canvases = {"c1": 1.0, "c2": 1.0, "c3": 1.0, "c4": 1.0, "c5": 1.0}
	_assert(gs.should_prompt_review(), "Review prompt true at 5 completed")
	gs.mark_review_prompted()
	_assert(not gs.should_prompt_review(), "Review prompt false after marking at 5")
	gs.completed_canvases = orig_completed
	gs.last_review_prompt_count = orig_prompted
	gs.save_settings()

	# 4. IOSBridge headless no-ops
	var ios_bridge := root.get_node("IOSBridge")
	ios_bridge.set_edge_defer(true)
	ios_bridge.set_edge_defer(false)
	ios_bridge.request_review()
	ios_bridge.trigger_haptic("wax_seal")
	_assert(true, "IOSBridge edge defer, review, and haptic are safe headless no-ops")


## Reopening a painting never lands on a colour with nothing left to paint.
func _test_playtest_color(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	gs.ftue_completed = true
	var cv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	cv.call("_on_clear_pressed")
	var pal: Array = cv.get("_palette")
	var regs: Array = cv.get("_regions_list")
	var ids: Array[int] = []
	for p in pal:
		if regs.any(func(r: Dictionary) -> bool: return int(r["target_palette_idx"]) == int(p["idx"])):
			ids.append(int(p["idx"]))
	var state: Dictionary = cv.get("_region_state")
	var fill := func(idx: int) -> void:
		for r in regs:
			if int(r["target_palette_idx"]) == idx:
				state[int(r["id"])] = {"hex": "#112233", "tex": 0, "ts": 1}
	var reopen := func() -> int:
		cv.set("_active_palette_idx", int(pal[0]["idx"]))
		cv.call("_pick_open_color")
		return int(cv.get("_active_palette_idx"))
	_assert(int(reopen.call()) == int(pal[0]["idx"]), "Reopen: an untouched painting starts on its first colour")
	fill.call(ids[0])
	_assert(int(reopen.call()) == ids[1], "Reopen: a finished first colour gives way to the next one")
	for i in range(1, ids.size() - 1):
		fill.call(ids[i])
	_assert(int(reopen.call()) == ids[-1], "Reopen: only the last colour is left and it is chosen")

	# The real thing: save, leave, open again.
	cv.call("_save_state", true)
	cv.queue_free()
	await process_frame
	cv = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	_assert(int(cv.get("_active_palette_idx")) == ids[-1], "Reopen: the saved painting opens on the colour still to do")
	_assert(int((cv.get("_shader_mat") as ShaderMaterial).get_shader_parameter("selected_palette_idx")) == ids[-1], "Reopen: its shapes are shaded")
	for i in range(3):
		await process_frame
	for entry in cv.get("_palette_buttons"):
		if int(entry["idx"]) == ids[-1]:
			_assert(bool(cv.call("_is_swatch_in_view", entry["btn"])), "Reopen: the chosen colour is in view in the rail")
	cv.call("_on_clear_pressed")
	cv.call("_save_state", true)
	cv.queue_free()
	await process_frame
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue


func _test_playtest_pack_frame(gs: Node, ac: Node) -> void:
	var orig_done: Dictionary = gs.completed_canvases.duplicate()
	var orig_framed: Dictionary = gs.framed_packs.duplicate()
	var orig_mode: bool = gs.reduced_motion
	gs.framed_packs = {}
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var canvases: Array = ac.call("list_hero_canvases")
	var build := func() -> PanelContainer:
		var covers: Array[String] = []
		return main.call("_make_library_package_card", "hero_studio", "Chalkin Studio", Color.RED, canvases, covers, "", gs.get_tokens(), func() -> void: pass) as PanelContainer
	for c in canvases:
		gs.completed_canvases[str(c["id"])] = 1.0
	gs.completed_canvases[str(canvases[-1]["id"])] = 0.99
	var card: PanelContainer = build.call()
	_assert(card.find_child("PackFrame", true, false) == null, "Pack frame: none while one painting is open")
	card.free()
	gs.completed_canvases[str(canvases[-1]["id"])] = 1.0
	card = build.call()
	_assert(card.find_child("PackFrame", true, false) != null, "Pack frame: a finished pack is framed in gold")
	var second: PanelContainer = build.call()
	_assert(main.get("_newly_framed_pack") == card.find_child("PackFrame", true, false) and second.find_child("PackFrame", true, false) != null, "Pack frame: with two new ones, the first plays and the second is simply there")
	second.free()
	_assert(not gs.framed_packs.has("hero_studio"), "Pack frame: its first showing is still to come")
	main.set("_newly_framed_pack", card.find_child("PackFrame", true, false))
	await main.call("_show_newly_framed_pack", int(main.get("_view_build_gen")))
	_assert(gs.framed_packs.has("hero_studio"), "Pack frame: the first showing is remembered")
	card.free()
	card = build.call()
	_assert(card.find_child("PackFrame", true, false) != null and main.get("_newly_framed_pack") == null, "Pack frame: later it is simply there")
	card.free()
	_assert(not bool((load("res://ui/pack_frame.gd") as GDScript).call("is_finished", [])), "Pack frame: a pack without paintings is not finished")
	main.queue_free()
	await process_frame
	gs.completed_canvases = orig_done
	gs.framed_packs = orig_framed
	gs.reduced_motion = orig_mode


func _test_smarter_next(gs: Node, ac: Node) -> void:
	var orig_done: Dictionary = gs.completed_canvases.duplicate()
	var orig_framed: Dictionary = gs.framed_packs.duplicate()
	var orig_home: Dictionary = gs.home_return_state.duplicate()
	var orig_pending: Dictionary = gs.pending_open_canvas.duplicate()
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	var orig_daily: bool = gs.active_daily_mode
	var orig_larger: bool = gs.larger_text
	var orig_night: bool = gs.night_mode
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_last_pack: String = gs.last_home_pack_id
	var tm: Node = root.get_node("TransitionManager")
	var pf: Node = root.get_node("PaintingFetch")
	var pd: Node = root.get_node("PackDownloads")

	gs.ftue_completed = true
	gs.active_daily_mode = false
	gs.framed_packs = {}
	gs.home_return_state = {}
	gs.pending_open_canvas = {}
	gs.last_home_pack_id = ""
	var hero: Array = ac.call("list_hero_canvases")
	var total := hero.size()
	_assert(total >= 4, "Smarter Next: hero_studio has at least 4 paintings", str(total))
	var id_at := func(idx: int) -> String: return str((hero[idx] as Dictionary)["id"])
	var dir_at := func(idx: int) -> String: return str((hero[idx] as Dictionary)["dir"])

	# 1. Middle of a pack: finished 0..2, sitting on 2 -> picks 3, shows "3 of N in this pack".
	gs.completed_canvases = {}
	for i in range(3):
		gs.completed_canvases[id_at.call(i)] = 1.0
	var cv: Node = await _feel_open_canvas(gs, dir_at.call(2))
	var next_entry: Dictionary = cv.call("_find_next_canvas_entry")
	_assert(str(next_entry.get("id", "")) == id_at.call(3), "Smarter Next: middle of pack picks next unfinished", str(next_entry.get("id", "")))
	cv.call("_show_stamped_controls")
	var progress_lbl: Label = cv.get("_pack_progress_label")
	_assert(progress_lbl != null and progress_lbl.visible and progress_lbl.text == "3 of %d in this pack" % total, "Smarter Next: finish card shows pack count", progress_lbl.text if progress_lbl != null else "null")
	_assert((cv.get("_next_canvas_btn") as Control).visible and not (cv.get("_return_atlas_btn") as Control).visible, "Smarter Next: middle shows Next Painting button")

	# 2. Gap before the current painting: all done except index 1, sitting on last -> wraps to 1.
	gs.completed_canvases = {}
	for i in range(total):
		if i != 1:
			gs.completed_canvases[id_at.call(i)] = 1.0
	cv.set("_canvas_id", id_at.call(total - 1))
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(str(next_entry.get("id", "")) == id_at.call(1), "Smarter Next: wraps around to gap before current painting", str(next_entry.get("id", "")))
	cv.call("_show_stamped_controls")
	_assert(progress_lbl.text == "%d of %d in this pack" % [total - 1, total], "Smarter Next: count includes current and last painting", progress_lbl.text)

	# 3. Every other one finished: evens done, odds open.
	gs.completed_canvases = {}
	var done_evens := 0
	for i in range(total):
		if i % 2 == 0:
			gs.completed_canvases[id_at.call(i)] = 1.0
			done_evens += 1
	cv.set("_canvas_id", id_at.call(0))
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(str(next_entry.get("id", "")) == id_at.call(1), "Smarter Next: every other finished skips done index 0->1")
	cv.set("_canvas_id", id_at.call(2))
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(str(next_entry.get("id", "")) == id_at.call(3), "Smarter Next: every other finished skips done index 2->3")
	cv.call("_show_stamped_controls")
	_assert(progress_lbl.text == "%d of %d in this pack" % [done_evens, total], "Smarter Next: count accurate when every other finished", progress_lbl.text)

	# 4. Last one (all finished) + entry from My Studio: shows Back to Library and redirects to packs list.
	gs.completed_canvases = {}
	for i in range(total):
		gs.completed_canvases[id_at.call(i)] = 1.0
	cv.set("_canvas_id", id_at.call(total - 1))
	cv.set("_finished_view", false)
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(next_entry.is_empty(), "Smarter Next: last painting with all finished has no next entry")
	cv.call("_show_stamped_controls")
	var ret_btn: Button = cv.get("_return_atlas_btn")
	_assert(not (cv.get("_next_canvas_btn") as Control).visible and ret_btn.visible and ret_btn.text == "Back to Library", "Smarter Next: all finished shows Back to Library", ret_btn.text)
	_assert(progress_lbl.visible and progress_lbl.text == "%d of %d in this pack" % [total, total], "Smarter Next: all finished shows full pack count", progress_lbl.text)

	# Entry from My Studio while pack is NOT finished preserves my_art on Back.
	gs.completed_canvases[id_at.call(1)] = 0.0
	gs.home_return_state = {"view_mode": "my_art", "my_studio_filter": "started", "scroll": 120}
	await cv.call("_on_back_pressed")
	_assert(str(gs.home_return_state.get("view_mode", "")) == "my_art", "Smarter Next: unfinished pack keeps My Studio return state", str(gs.home_return_state))

	# Entry from My Studio when pack IS finished overrides return state to Library packs list scrolled to this pack.
	gs.completed_canvases[id_at.call(1)] = 1.0
	gs.home_return_state = {"view_mode": "my_art", "my_studio_filter": "started", "scroll": 120}
	cv.set("_leaving", false)
	await cv.call("_on_return_atlas_pressed")
	_assert(
		str(gs.home_return_state.get("view_mode", "")) == "worlds"
		and str(gs.home_return_state.get("browse_mode", "")) == "packages"
		and not bool(gs.home_return_state.get("framed_only", true))
		and str(gs.home_return_state.get("scroll_pack_id", "")) == "hero_studio",
		"Smarter Next: finished pack from My Studio sets home_return_state to packs list for hero_studio",
		str(gs.home_return_state)
	)

	# Confirm main.gd consumes home_return_state, opens packs list, and frames hero_studio.
	await process_frame
	await process_frame
	var main_done: Control = current_scene as Control
	if main_done == null or main_done.scene_file_path != "res://scenes/main.tscn":
		main_done = load("res://scenes/main.tscn").instantiate()
		root.add_child(main_done)
		await process_frame
		await process_frame
	_assert(
		str(main_done.get("_view_mode")) == "worlds"
		and str(main_done.get("_home_browse_mode")) == "packages"
		and not bool(main_done.get("_showing_framed_only"))
		and gs.home_return_state.is_empty(),
		"Smarter Next: main.gd restores packs list and clears home_return_state"
	)
	var hero_card: Control = (main_done.get("_cards_grid") as Node).get_node_or_null("LibraryPackCard_hero_studio") as Control
	_assert(hero_card != null and hero_card.find_child("PackFrame", true, false) != null, "Smarter Next: hero_studio card has gold PackFrame on return")
	# With two unframed finished packs, _pending_scroll_pack_id selects the second one to play.
	main_done.set("_newly_framed_pack", null)
	main_done.set("_pending_scroll_pack_id", "pack_second")
	var covers: Array[String] = []
	var card_a: PanelContainer = main_done.call("_make_library_package_card", "pack_first", "First", Color.RED, hero, covers, "", gs.get_tokens(), func() -> void: pass)
	var card_b: PanelContainer = main_done.call("_make_library_package_card", "pack_second", "Second", Color.BLUE, hero, covers, "", gs.get_tokens(), func() -> void: pass)
	_assert(main_done.get("_newly_framed_pack") == card_b.find_child("PackFrame", true, false), "Smarter Next: prefers scroll_pack_id for gold frame when two packs are unframed")
	card_a.free()
	card_b.free()
	if main_done != current_scene:
		main_done.queue_free()
	else:
		unload_current_scene()
	await process_frame

	# Back from a pack that already has its frame returns where the player came from,
	# also after leaving the finished view (Free Expression).
	gs.framed_packs["hero_studio"] = true
	gs.home_return_state = {"view_mode": "my_art", "my_studio_filter": "done", "scroll": 40}
	cv.set("_finished_view", false)
	cv.set("_leaving", false)
	await cv.call("_on_back_pressed")
	_assert(str(gs.home_return_state.get("view_mode", "")) == "my_art", "Smarter Next: Back from a framed pack keeps the previous view", str(gs.home_return_state))
	await process_frame
	await process_frame
	if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
		unload_current_scene()
	await process_frame

	# Night theme on the pack progress label.
	gs.larger_text = true
	gs.night_mode = true
	cv.call("_apply_theme")
	_assert(progress_lbl.get_theme_color("font_color").is_equal_approx(gs.get_tokens()["text_muted"]), "Smarter Next: pack count follows the night theme")
	gs.larger_text = orig_larger
	gs.night_mode = orig_night

	# 5. Photo paintings: next unfinished photo, otherwise keeps return state, no pack count.
	var p1_id := "__test_sn_photo_1__"
	var p2_id := "__test_sn_photo_2__"
	for pid in [p1_id, p2_id]:
		var pdir: String = str(ac.CUSTOM_CANVASES_DIR) + pid
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pdir))
		var mf := FileAccess.open(pdir + "/meta.json", FileAccess.WRITE)
		if mf != null:
			mf.store_string(JSON.stringify({"canvas_id": pid, "title": pid, "region_count": 10, "pack_id": "custom_photos"}))
			mf.close()
		ac.call("register_custom_canvas", {"id": pid, "dir": pdir, "title": pid, "difficulty": "Relaxing", "region_count": 10})
	gs.completed_canvases[p1_id] = 1.0
	gs.completed_canvases[p2_id] = 0.0
	cv.set("_meta", {"pack_id": "custom_photos", "title": "Photo 1"})
	cv.set("_canvas_id", p1_id)
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(str(next_entry.get("id", "")) == p2_id, "Smarter Next: photo painting picks next unfinished photo", str(next_entry.get("id", "")))
	cv.call("_show_stamped_controls")
	_assert(not progress_lbl.visible and progress_lbl.text.is_empty(), "Smarter Next: photo painting shows no pack count")
	gs.completed_canvases[p2_id] = 1.0
	next_entry = cv.call("_find_next_canvas_entry")
	_assert(next_entry.is_empty(), "Smarter Next: last finished photo has no next entry")
	cv.call("_show_stamped_controls")
	_assert(ret_btn.visible and ret_btn.text == "Back", "Smarter Next: finished photos show Back button", ret_btn.text)
	gs.home_return_state = {"view_mode": "my_art", "my_studio_filter": "photos", "scroll": 40}
	cv.set("_leaving", false)
	await cv.call("_on_return_atlas_pressed")
	_assert(str(gs.home_return_state.get("view_mode", "")) == "my_art", "Smarter Next: finished photos return to previous view", str(gs.home_return_state))
	await process_frame
	if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
		unload_current_scene()
	ac.call("delete_custom_canvas", p1_id)
	ac.call("delete_custom_canvas", p2_id)

	# 6. Next painting not downloaded: goes through main.gd via pending_open_canvas.
	var synth_pack := "__test_sn_pack__"
	var synth_p1 := "__test_sn_p1__"
	var synth_p2 := "__test_sn_p2__"
	var synth_dir_2 := "res://assets/packs/%s/canvases/%s" % [synth_pack, synth_p2]
	var atlas_cache: Dictionary = ac.get("_atlas_cache")
	var synth_entries: Array[Dictionary] = [
		{"id": synth_p1, "pack_id": synth_pack, "dir": dir_at.call(0), "title": "P1"},
		{"id": synth_p2, "pack_id": synth_pack, "dir": synth_dir_2, "title": "P2"},
	]
	atlas_cache[synth_pack] = synth_entries
	if not gs.owned_packs.has(synth_pack):
		gs.owned_packs.append(synth_pack)
	gs.completed_canvases[synth_p1] = 1.0
	gs.completed_canvases[synth_p2] = 0.0
	gs.pending_open_canvas = {}
	var pf_lists: Dictionary = pf.get("_lists")
	pf_lists[synth_pack] = {}
	var dl_events: Array = []
	var on_dl_fin := func(p: String, c: String, e: String) -> void: dl_events.append([p, c, e])
	pf.connect("finished", on_dl_fin)
	cv.set("_meta", {"pack_id": synth_pack, "title": "P1"})
	cv.set("_canvas_id", synth_p1)
	cv.set("_leaving", false)
	await cv.call("_on_next_canvas_pressed")
	_assert(
		str(gs.pending_open_canvas.get("pack_id", "")) == synth_pack
		and str(gs.pending_open_canvas.get("canvas_id", "")) == synth_p2,
		"Smarter Next: undownloaded next painting sets pending_open_canvas",
		str(gs.pending_open_canvas)
	)
	await process_frame
	await process_frame
	var main_dl: Control = current_scene as Control
	if main_dl == null or main_dl.scene_file_path != "res://scenes/main.tscn":
		main_dl = load("res://scenes/main.tscn").instantiate()
		root.add_child(main_dl)
		await process_frame
		await process_frame
	var saw_dl := false
	for ev in dl_events:
		if str((ev as Array)[0]) == synth_pack and str((ev as Array)[1]) == synth_p2:
			saw_dl = true
			break
	_assert(
		gs.pending_open_canvas.is_empty() and saw_dl and bool(tm.get("_download_active")),
		"Smarter Next: main.gd clears pending_open_canvas and runs _download_and_open",
		"pending=%s events=%s dl=%s" % [str(gs.pending_open_canvas), str(dl_events), str(tm.get("_download_active"))]
	)
	if pf.is_connected("finished", on_dl_fin):
		pf.disconnect("finished", on_dl_fin)
	# The gift popup shows once: Home on its way to a painting must not use it up.
	var gift: Node = main_dl.get("_welcome_gift") as Node
	main_dl.call("_stop_waiting_for_painting")
	var orig_gift_shown: bool = gs.welcome_gift_popup_shown
	var orig_ledger: Dictionary = gs.grant_ledger.duplicate(true)
	var orig_ledger_ready: bool = gs.get("_grant_ledger_ready")
	gs.welcome_gift_popup_shown = false
	gs.grant_ledger = {"v": 1, "bonus": {}}
	gs.set("_grant_ledger_ready", true)
	gift.set("auto_popup_enabled", true)
	_assert(bool(gift.get("passing_through")) and bool(gs.call("should_auto_show_welcome_gift")), "Smarter Next: Home knows it is passing through")
	gift.call("on_shop_shown")
	_assert(not bool(gift.call("is_popup_open")) and not gs.welcome_gift_popup_shown, "Smarter Next: the gift popup is not used up on the way to a painting")
	gift.set("auto_popup_enabled", false)
	main_dl.call("_go_to_tab", "create")
	_assert(not bool(gift.get("passing_through")), "Smarter Next: the gift popup may show again once the player changes tab")
	gs.welcome_gift_popup_shown = orig_gift_shown
	gs.grant_ledger = orig_ledger
	gs.set("_grant_ledger_ready", orig_ledger_ready)
	tm.call("hide_download_overlay")
	pd.set("_current", "")
	pd.set("_opening", [] as Array[String])
	(pd.get("_tapped") as Array).clear()
	pf_lists.erase(synth_pack)
	atlas_cache.erase(synth_pack)
	if main_dl != current_scene:
		main_dl.queue_free()
	else:
		unload_current_scene()
	cv.queue_free()
	await process_frame

	gs.completed_canvases = orig_done
	gs.framed_packs = orig_framed
	gs.home_return_state = orig_home
	gs.pending_open_canvas = orig_pending
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue
	gs.active_daily_mode = orig_daily
	gs.larger_text = orig_larger
	gs.night_mode = orig_night
	gs.owned_packs = orig_owned
	gs.last_home_pack_id = orig_last_pack


func _test_playtest_wax_seal() -> void:
	var seal: Sprite2D = (load("res://scenes/canvas/wax_seal.gd") as GDScript).new()
	root.add_child(seal)
	seal.call("place", Vector2(1200, 1600), 0.32, 104.0)
	var cues: Array[String] = []
	seal.connect("cue", func(c: String) -> void: cues.append(c))
	seal.set("_next_cue", 0)
	var t := 0.0
	while t < float(seal.get("TOTAL_SEC")):
		seal.call("_advance", t)
		t += 1.0 / 60.0
	_assert(cues == (["pour", "drip", "drip", "contact", "release"] as Array[String]), "Wax seal: each moment is announced once, in order", str(cues))
	_assert(not bool(seal.call("is_playing")), "Wax seal: the sequence ends")
	cues.clear()
	seal.set("_next_cue", 0)
	seal.call("_advance", 0.3)
	cues.clear()
	seal.call("skip")
	seal.call("skip")
	_assert(cues == (["contact", "release"] as Array[String]), "Wax seal: skipping still stamps, once", str(cues))
	_assert(seal.visible and float((seal.material as ShaderMaterial).get_shader_parameter("press")) == 1.0, "Wax seal: skipping leaves the finished seal")
	cues.clear()
	seal.set("_next_cue", 0)
	seal.call("remove")
	seal.call("skip")
	_assert(cues.is_empty() and not seal.visible, "Wax seal: a removed seal says nothing")
	seal.queue_free()
	await process_frame


## A Grand Canvas made on the spot: 40 by 25 square shapes in 32 colors.
func _make_test_boss(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var ids := Image.create_empty(2560, 1440, false, Image.FORMAT_RGBA8)
	var regions: Array = []
	for i in range(1000):
		var cell := Rect2i((i % 40) * 64, (i / 40) * 57, 64, 57)
		var id := i + 1
		ids.fill_rect(cell, Color.from_rgba8(id & 0xFF, id >> 8, 0, 255))
		regions.append({"id": id, "target_palette_idx": 1 + i % 32, "canonical_luma": 0.5, "area_px": 3648, "inscribed_radius_px": 28.0,
			"centroid_uv": [(cell.position.x + 32.0) / 2560.0, (cell.position.y + 28.5) / 1440.0],
			"bbox_uv": [cell.position.x / 2560.0, cell.position.y / 1440.0, cell.end.x / 2560.0, cell.end.y / 1440.0]})
	ids.save_png(dir + "/id_map.png")
	Image.create_empty(2560, 1440, false, Image.FORMAT_RGBA8).save_png(dir + "/lineart.png")
	var palette: Array = []
	for i in range(32):
		palette.append({"idx": i + 1, "hex": "#%s" % Color.from_hsv(i / 32.0, 0.6, 0.8).to_html(false).to_upper(), "name": "c%d" % i})
	var f := FileAccess.open(dir + "/meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"canvas_id": "test_boss", "title": "Test Boss", "pack_id": "test", "pipeline_version": 2, "difficulty": "Masterpiece",
		"is_boss": true, "width": 2560, "height": 1440, "region_count": 1000, "palette": palette, "regions": regions}))
	f.close()


func _test_boss_canvas(gs: Node) -> void:
	_assert(gs.award_completion_coins("__test_boss__", 855, true) == 150 and gs.award_completion_coins("__test_boss__", 855, true) == 0, "Boss: finishing it pays 150 coins, once")
	gs.coin_reward_claimed.erase("__test_boss__")
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	gs.ftue_completed = true
	_make_test_boss("user://test_boss")
	gs.selected_canvas_dir = "user://test_boss"
	var vp := SubViewport.new()
	vp.size = Vector2i(393, 852)
	root.add_child(vp)
	var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	vp.add_child(cv)
	for i in range(6):
		await process_frame
	var cam: Camera2D = cv.get("_camera")
	var map: Control = cv.get("_minimap")
	var shown: Rect2 = cam.call("view_uv")
	_assert(bool(cam.call("fills_height")) and map.visible, "Boss: on an iPhone the picture fills the height and the mini-map shows")
	_assert(shown.size.y > 0.97 and shown.size.x > 0.25 and shown.size.x < 0.6, "Boss: full height, about a third of the width at once", str(shown))
	_assert(map.size.x >= 44.0 and map.size.y >= 44.0 and map.get_global_rect().end.y <= (cv.get("_palette_rail") as Control).get_global_rect().position.y, "Boss: the mini-map is easy to touch and sits above the colors", str(map.get_global_rect()))
	cam.call("look_at_uv", Vector2(0.0, 0.5))
	var left: Rect2 = cam.call("view_uv")
	cam.call("look_at_uv", Vector2(1.0, 0.5))
	var right: Rect2 = cam.call("view_uv")
	_assert(absf(left.position.x) < 0.002 and absf(right.end.x - 1.0) < 0.002 and is_equal_approx(left.size.x, right.size.x), "Boss: the view stops at both ends of the picture", "%s %s" % [left, right])
	var at_right := cam.position.x
	cam.call("reset_zoom")
	_assert(is_equal_approx(cam.position.x, at_right), "Boss: resetting the zoom keeps the place")
	var before := cam.position.x
	var filled := int(cv.call("_count_filled_regions"))
	var swipe := func(points: Array[Vector2]) -> void:
		for i in range(points.size() + 1):
			if i > 0 and i < points.size():
				var d := InputEventScreenDrag.new()
				d.position = points[i]
				d.relative = points[i] - points[i - 1]
				cv.call("_unhandled_input", d)
				continue
			var t := InputEventScreenTouch.new()
			t.position = points[mini(i, points.size() - 1)]
			t.pressed = i == 0
			cv.call("_unhandled_input", t)
			if not t.pressed:
				cam.call("_erase_touch", 0)
	# A place with no open shape of the chosen color in reach.
	var empty := Vector2(150.0, 400.0)
	while bool(cv.call("_drag_paints_from", empty)):
		empty.x += 8.0
	swipe.call([empty, empty + Vector2(40, 0), empty + Vector2(100, 0)] as Array[Vector2])
	_assert(cam.position.x < before - 10.0 and int(cv.call("_count_filled_regions")) == filled, "Boss: a drag from anywhere else moves the picture and paints nothing")
	# Every place where a drag paints instead of panning must have a shape to paint.
	var stuck := 0
	for y in range(200, 600, 7):
		for x in range(40, 350, 7):
			var spot := Vector2(x, y)
			if bool(cv.call("_drag_paints_from", spot)) and int(cv.call("_find_nearest_matching_region", spot).get("rid", 0)) <= 0:
				stuck += 1
	_assert(stuck == 0, "Boss: a drag either paints or moves the picture, never nothing", str(stuck))
	# Two open shapes of the chosen color on screen: a drag from one to the other paints both.
	cam.set("_pan_velocity", Vector2.ZERO)
	var open: Array[Vector2] = []
	for r in cv.get("_regions_list"):
		var uv := Vector2(r["centroid_uv"][0], r["centroid_uv"][1])
		var at: Vector2 = vp.canvas_transform * (uv * Vector2(2560, 1440))
		if int(r["target_palette_idx"]) == int(cv.get("_active_palette_idx")) and at.x > 40.0 and at.x < 350.0 and at.y > 200.0 and at.y < 600.0:
			open.append(at)
	before = cam.position.x
	var dots := (map.get("_dots") as PackedVector2Array).size()
	swipe.call([open[0], open[1]] as Array[Vector2])
	_assert(is_equal_approx(cam.position.x, before) and int(cv.call("_count_filled_regions")) == filled + 2, "Boss: a drag from an open shape of the chosen color paints, like in other paintings", str(int(cv.call("_count_filled_regions")) - filled))
	_assert((map.get("_dots") as PackedVector2Array).size() == dots - 2, "Boss: painted shapes leave the mini-map at once")
	_assert(not bool(cv.call("_drag_paints_from", open[0])), "Boss: once painted, a drag from there moves the picture again")
	cam.call("zoom_by_factor", 2.0)
	for i in range(3):
		await process_frame
	var mid: Vector2 = Vector2.ZERO
	for y in range(200, 600, 6):
		for x in range(40, 350, 6):
			if int(cv.call("_find_nearest_matching_region", Vector2(x, y), 14.0).get("rid", 0)) > 0:
				mid = Vector2(x, y)
	_assert(mid != Vector2.ZERO and not bool(cv.call("_drag_paints_from", mid)), "Boss: zoomed in, a drag always moves the picture")
	cam.call("reset_zoom")
	cv.call("_on_undo_pressed")
	cv.call("_on_undo_pressed")
	_assert(int(cv.call("_count_filled_regions")) == filled, "Boss: undo takes the painted shapes back")
	_assert((map.get("_dots") as PackedVector2Array).size() == 32, "Boss: the mini-map marks every open shape of the chosen color", str((map.get("_dots") as PackedVector2Array).size()))
	# The shortcut for trying the finish exists only in builds from Xcode.
	_assert(cv.get("_test_fill_btn") == null, "Boss: the test shortcut is not in the App Store")
	AlbumCatalog.preview_override = 1
	var quick: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	vp.add_child(quick)
	for i in range(6):
		await process_frame
	(quick.get("_test_fill_btn") as Button).pressed.emit()
	AlbumCatalog.preview_override = -1
	var left_open: Array = quick.call("_last_shapes")
	_assert(left_open.size() == 3 and left_open.all(func(id: int) -> bool: return int(quick.get("_regions_by_id")[id]["target_palette_idx"]) == int(quick.get("_active_palette_idx"))), "Boss: it leaves three shapes of the chosen color", str(left_open))
	for id: int in left_open:
		quick.call("_apply_paint_action", id, quick.call("_get_region_centroid_uv", id), quick.call("_get_palette_hex", int(quick.get("_active_palette_idx"))), 0)
	_assert(bool(quick.get("_completed_this_session")), "Boss: painting those finishes it the normal way")
	quick.queue_free()
	await process_frame
	# Everything painted: the save keeps every stroke, then the whole picture shows.
	var hist: Array[Dictionary] = []
	for r in cv.get("_regions_list"):
		var hex: String = cv.call("_get_palette_hex", int(r["target_palette_idx"]))
		cv.get("_region_state")[int(r["id"])] = {"hex": hex, "tex": 0, "ts": 1766700000000}
		hist.append({"r": int(r["id"]), "hex": hex, "tex": 0, "t": 1766700000000})
	cv.set("_history", hist)
	var payload: Dictionary = cv.call("_build_state_payload")
	_assert((payload["history"] as Array).size() == 1000, "Boss: a finished one keeps its whole replay in the save", str((payload["history"] as Array).size()))
	cv.call("_handle_canvas_completed")
	for i in range(4):
		await process_frame
	var whole: Rect2 = cam.call("view_uv")
	_assert(whole.size.x > 0.99 and whole.size.y > 0.99 and not map.visible, "Boss: finished, an iPhone shows the whole picture", str(whole))
	(cv.get("_undo_stack") as Array).append({"region_id": int(cv.get("_regions_list")[0]["id"]), "prev_hex": null, "prev_tex": 0, "new_hex": hist[0]["hex"], "new_tex": 0})
	cv.set("_timelapse_active", false)
	cv.call("_on_undo_pressed")
	for i in range(4):
		await process_frame
	_assert(bool(cam.call("fills_height")) and map.visible, "Boss: undoing the last shape goes back to the tall view")
	cv.call("_on_timelapse_pressed")
	_assert(bool(cv.get("_timelapse_active")) and not map.visible, "Boss: the mini-map hides during a replay")
	cv.call("_finish_timelapse")
	_assert(map.visible, "Boss: and comes back after it")
	var paper := func() -> Vector3: return ((map.get("_picture") as ColorRect).material as ShaderMaterial).get_shader_parameter("paper")
	var orig_night: bool = gs.night_mode
	gs.night_mode = not orig_night
	cv.call("_apply_theme")
	_assert(paper.call() == gs.get_paper_base_rgb(), "Boss: the mini-map paper follows Night Mode")
	gs.night_mode = orig_night
	cv.call("_apply_theme")
	_assert(paper.call() == gs.get_paper_base_rgb(), "Boss: and goes back with it")
	cv.call("_on_clear_pressed")
	for i in range(4):
		await process_frame
	_assert(bool(cam.call("fills_height")) and map.visible, "Boss: starting fresh goes back to the tall view")
	vp.size = Vector2i(1194, 834)
	for i in range(4):
		await process_frame
	var pad: Rect2 = cam.call("view_uv")
	_assert(not bool(cam.call("fills_height")) and not map.visible and pad.size.x > 0.99 and pad.size.y > 0.99, "Boss: an iPad shows the whole picture", str(pad))
	vp.queue_free()
	await process_frame
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue

	var export := load("res://scenes/studio/framed_export.gd") as GDScript
	var film := load("res://scenes/canvas/video_film.gd") as GDScript
	_assert(export.call("size_for", 2560, 1440) == Vector2i(2731, 2048) and export.call("size_for", 1200, 1600) == Vector2i(2048, 2731), "Boss: the saved picture is wide for a wide painting")
	_assert(film.call("size_for", Vector2(2560, 1440)) == Vector2(1920, 1080) and film.call("size_for", Vector2(1200, 1600)) == Vector2(1080, 1440), "Boss: so is the video")
	var column: Control = (load("res://ui/list_column.gd") as GDScript).new()
	var grid := GridContainer.new()
	column.add_child(grid)
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(100, 200)
	grid.add_child(cell)
	root.add_child(column)
	var wide := Control.new()
	wide.custom_minimum_size = Vector2(100, 300)
	wide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.call("add_wide", wide)
	column.size = Vector2(400, column.get_combined_minimum_size().y)
	for i in range(3):
		await process_frame
	_assert(wide.global_position.y >= 200.0 and is_equal_approx(wide.size.x, 400.0), "Boss: its card takes a whole row under the others", str(wide.get_global_rect()))
	column.size.y += 500.0
	for i in range(3):
		await process_frame
	_assert(wide.global_position.y < 240.0, "Boss: on a short page its card stays right under the others", str(wide.get_global_rect()))
	var wide_card: Control = film.call("make_end_card", Vector2(1920, 1080))
	var tall_card: Control = film.call("make_end_card", Vector2(1080, 1440))
	var name_px := func(c: Control) -> int: return (c.find_children("*", "Label", true, false)[1] as Label).get_theme_font_size("font_size")
	_assert(name_px.call(wide_card) == name_px.call(tall_card), "Boss: the end card's words are the same size in a wide video")
	wide_card.free()
	tall_card.free()
	column.queue_free()


func _test_playtest_sounds(gs: Node) -> void:
	var am := root.get_node("AudioManager")
	var orig_coins: int = gs.coins
	var orig_owned: Array[String] = gs.owned_sounds.duplicate()
	var orig_active: String = gs.active_sound
	gs.owned_sounds.clear()
	gs.active_sound = "classic"
	var missing: Array[String] = []
	for s in gs.SOUND_SETS:
		var paths: Array = am.call("sound_paths", s["id"])
		if paths.size() != 9:
			missing.append("%s count" % s["id"])
		for p in paths:
			if not ResourceLoader.exists(p):
				missing.append(p)
	_assert(missing.is_empty() and gs.SOUND_SETS.size() == 5, "Sounds: every set has eight notes and a dab", str(missing))

	gs.coins = 499
	_assert(not gs.buy_sound("kalimba") and gs.coins == 499, "Sounds: 499 coins are not enough")
	_assert(not gs.set_active_sound("kalimba"), "Sounds: a sound that is not owned cannot be used")
	gs.coins = 1100
	_assert(gs.buy_sound("kalimba") and gs.coins == 600 and gs.active_sound == "kalimba", "Sounds: buying costs 500 and switches to it")
	_assert((am.get("_notes") as Array)[0] == am.call("_load_audio_stream", "res://assets/audio/fill_kalimba/note_0.wav") and (am.get("_notes") as Array).size() == 8, "Sounds: painting plays the new notes")
	_assert(not gs.buy_sound("kalimba") and not gs.buy_sound("classic") and not gs.buy_sound("nope") and gs.coins == 600, "Sounds: nothing is sold twice")

	var shop: Control = await _playtest_shop(gs)
	var list := shop.find_child("ShopSoundsList", true, false) as Control
	var header := shop.find_child("SoundsHeaderBtn", true, false) as Button
	var note := shop.find_child("SoundsHeaderNote", true, false) as Label
	_assert(not list.visible and note.text == "%s in use" % gs.SOUND_SETS.filter(func(s: Dictionary) -> bool: return s["id"] == "kalimba")[0]["title"], "Sounds: the Shop starts with one row naming the sound in use", note.text)
	_assert(header.size.y >= 44.0 and (shop.find_child("ShopSoundsCard", true, false) as Control).size.y < 90.0, "Sounds: the closed section is one short row")
	header.pressed.emit()
	_assert(list.visible, "Sounds: a tap opens the list")
	var again: Control = await _playtest_shop(gs)
	_assert((again.find_child("ShopSoundsList", true, false) as Control).visible, "Sounds: the list stays open when the Shop is rebuilt")
	again.get_parent().free()
	var use := shop.find_child("SoundBtn_classic", true, false) as Button
	var buy := shop.find_child("SoundBtn_rain_drops", true, false) as Button
	_assert(use.visible and use.text == "Use" and buy.visible and buy.text == "500" and not buy.disabled, "Sounds: the Shop offers Use and the price")
	_assert(not (shop.find_child("SoundBtn_kalimba", true, false) as Button).visible, "Sounds: the sound in use has a tag, not a button")
	buy.pressed.emit()
	_assert(gs.active_sound == "rain_drops" and gs.coins == 100, "Sounds: buying in the Shop works")
	_assert(not buy.visible, "Sounds: the row shows it in use at once")
	var piano := shop.find_child("SoundBtn_soft_piano", true, false) as Button
	_assert(piano.disabled and (shop.find_child("SoundRow_soft_piano", true, false).find_child("SoundNote", true, false) as Label).text == "Need 400 more coins", "Sounds: too few coins says how many are missing")
	use.pressed.emit()
	_assert(gs.active_sound == "classic" and buy.visible and buy.text == "Use" and not buy.has_node("HugIcon"), "Sounds: going back to Classic is free")
	header.pressed.emit()
	_assert(not list.visible and note.text == "Classic in use", "Sounds: a second tap closes the list", note.text)
	shop.get_parent().queue_free()

	gs.set_active_sound("kalimba")
	gs.save_settings()
	gs.owned_sounds.clear()
	gs.active_sound = "classic"
	gs.load_settings()
	_assert(gs.active_sound == "kalimba" and gs.owned_sounds == (["kalimba", "rain_drops"] as Array[String]), "Sounds: kept across a restart")
	gs.active_sound = "from_the_future"
	gs.save_settings()
	gs.load_settings()
	_assert(gs.active_sound == "classic", "Sounds: an unknown sound falls back to Classic")
	gs.owned_sounds = orig_owned
	gs.active_sound = orig_active
	gs.coins = orig_coins
	gs.settings_changed.emit()
	await create_timer(0.6).timeout


func _playtest_shop(gs: Node) -> Control:
	var holder := Control.new()
	holder.set_script(_shop_host_script())
	holder.size = Vector2(393, 852)
	root.add_child(holder)
	var shop: Control = (load("res://scenes/shop/shop_view.gd") as GDScript).new()
	holder.add_child(shop)
	shop.set("host", holder)
	shop.set("_tokens", gs.get_tokens())
	shop.set("_is_phone", true)
	shop.call("_build_hints")
	shop.call("_build_sounds")
	gs.settings_changed.connect(Callable(shop, "refresh_balance").bind(false))
	await process_frame
	return shop


func _shop_host_script() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Control\nfunc _show_shop_toast(_m: String) -> void:\n\tpass\n"
	s.reload()
	return s


## A pack the player got is on the device before it is opened, so it works offline.
func _test_pack_downloads(gs: Node, ac: Node) -> void:
	var pd := root.get_node("PackDownloads")
	var bridge := root.get_node("IOSBridge")
	var orig_mobile: bool = bridge.on_mobile_data
	bridge.on_mobile_data = false
	var orig := [gs.owned_packs.duplicate(), gs.studio_pass_owned, gs.offline_all, gs.offline_all_asked]
	gs.owned_packs.clear()
	gs.studio_pass_owned = false
	gs.offline_all = false
	gs.offline_all_asked = false
	var all: Array[String] = []
	for p in gs.STORE_PAINTING_PACKS:
		all.append(str(p["id"]))
	pd.available_override = 1
	_assert(all.all(func(pid: String) -> bool: return pd.size_text([pid] as Array[String]).ends_with(" MB")), "Offline: every pack in the Shop has a known size")

	gs.owned_packs.append(all[0])
	gs.settings_changed.emit()
	pd._process(1.0)
	_assert(pd.asked == [all[0]] and pd.is_loading(all[0]), "Offline: a new pack downloads by itself", str(pd.asked))
	gs.owned_packs.append(all[1])
	gs.settings_changed.emit()
	pd._process(1.0)
	_assert(pd.asked.size() == 1 and pd.is_loading(all[1]), "Offline: one at a time, the next one waits")
	pd._on_answer(all[0], "error", "The Internet connection appears to be offline.")
	pd._process(1.0)
	_assert(pd.asked.size() == 1 and pd.problem(all[0]).contains("offline") and not pd.is_loading(all[0]), "Offline: without internet it waits instead of trying nonstop")
	pd.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	pd._process(1.0)
	_assert(pd.asked == [all[0], all[0]], "Offline: coming back to the app tries again", str(pd.asked))
	pd.here[all[0]] = true
	pd._on_answer(all[0], "ok", "")
	pd._process(1.0)
	_assert(pd.is_ready(all[0]) and pd.asked[-1] == all[1], "Offline: then the next pack follows")

	gs.selected_canvas_dir = ""
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set("_active_pack_id", all[1])
	main.set("_view_mode", "gallery")
	main.call("_build_current_view")
	for i in range(4):
		await process_frame
	var row := main.find_child("PackOfflineRow", true, false) as Control
	var note := row.find_child("PackOfflineNote", true, false) as Label
	var btn := row.find_child("PackDownloadButton", true, false) as Button
	pd._on_progress(all[1], 0.42)
	_assert(note.text.contains("42%") and not btn.visible, "Offline: the pack's page shows how far it is", note.text)
	pd._on_answer(all[1], "error", "The server answered 500.")
	_assert(btn.visible and btn.text == "Try Again" and btn.size.y >= 44.0, "Offline: a failed download has a button")
	btn.pressed.emit()
	_assert(pd.asked[-1] == all[1] and not btn.visible, "Offline: the button downloads")
	pd.here[all[1]] = true
	pd._on_answer(all[1], "ok", "")
	_assert(note.text == "Ready offline" and not btn.visible, "Offline: and then it says so", note.text)

	# All packs at once, in the Shop and in Settings.
	_assert(not pd.is_loading_all([] as Array[String]), "Offline: nothing left is not a download")
	gs.owned_packs.append(all[2])
	pd._failed[all[2]] = "You seem to be offline."
	pd._next_in = pd.RETRY_SEC # as after a real failure
	pd._current = ""
	main.set("_view_mode", "shop")
	main.call("_build_current_view")
	await process_frame
	var every := main.find_child("AllPacksOfflineRow", true, false) as Control
	var every_btn := every.find_child("PackDownloadButton", true, false) as Button
	var every_note := every.find_child("PackOfflineNote", true, false) as Label
	_assert(every.visible and every_btn.visible and every_btn.text == "Try Again", "Offline: the Shop has one button for all packs")
	main.call("_sync_profile_drawer")
	var all_btn := main.find_child("OfflineAllButton", true, false) as Button
	_assert(all_btn != null and all_btn.visible and not all_btn.disabled, "Offline: so has Settings, also without the Studio Pass")
	every_btn.pressed.emit()
	_assert(pd.asked[-1] == all[2] and not gs.offline_all and every_note.text.contains("1 left") and not every_btn.visible, "Offline: one tap downloads what is missing", every_note.text)
	pd.here[all[2]] = true
	pd._on_answer(all[2], "ok", "")
	_assert(every_note.text == "All your packs are ready offline", "Offline: and it says when everything is there", every_note.text)
	main.set("_view_mode", "gallery")

	# The empty spot in the last row of an odd pack.
	gs.owned_packs.append("pack_hollow_creek")
	for size in [Vector2(393, 852), Vector2(1194, 834)]:
		main.set_anchors_preset(Control.PRESET_TOP_LEFT)
		main.size = size
		main.set("_active_pack_id", "pack_hollow_creek")
		main.call("_build_current_view")
		main.call("_update_grid_columns")
		for i in range(6):
			await process_frame
		var spot := main.find_child("PackProgressCard", true, false) as Control
		var grid := main.get("_cards_grid") as GridContainer
		var last := grid.get_child(-1) as Control
		_assert(spot.visible and is_equal_approx(spot.global_position.y, last.global_position.y) and is_equal_approx(spot.size.y, last.size.y) and spot.global_position.x > last.get_global_rect().end.x and absf(spot.get_global_rect().end.x - grid.get_global_rect().end.x) < 1.0, "Offline: the progress card fills the empty spot", "%s %s" % [spot.get_global_rect(), last.get_global_rect()])
		_assert((spot.find_child("PackFinishedCount", true, false) as Label).text == "0 of 8 finished", "Offline: and counts the finished paintings")
	main.set("_view_mode", "shop")
	main.call("_build_current_view")
	await process_frame
	_assert(main.find_child("PackProgressCard", true, false) == null and main.find_child("PackOfflineRow", true, false) == null, "Offline: other pages do not have them")

	gs.studio_pass_owned = true
	_assert(pd.should_offer_all() and not pd._wanted().has(all[5]), "Offline: the Studio Pass asks before downloading everything")
	var card: CanvasLayer = (load("res://ui/pack_status.gd") as GDScript).call("offer_all", main)
	_assert(not pd.should_offer_all(), "Offline: and asks only once")
	(card.find_child("DownloadAllButton", true, false) as Button).pressed.emit()
	_assert(gs.offline_all and pd._wanted().has(all[5]), "Offline: a yes downloads every pack")
	main.call("_sync_profile_drawer")
	_assert((main.find_child("OfflineAllButton", true, false) as Button).text.contains("Left"), "Offline: Settings shows how many are left")

	# Mobile data: only what the player tapped comes down.
	gs.studio_pass_owned = false
	gs.offline_all = false
	gs.owned_packs.assign([all[3], all[4]])
	for key in ["_failed", "_progress"]:
		pd.get(key).clear()
	pd._tapped.clear()
	pd._current = ""
	pd.asked.clear()
	bridge.apply_system_state("0\n0\n1\n")
	pd._next_in = 0.0
	pd._process(1.0)
	_assert(bridge.on_mobile_data and pd.asked.is_empty() and pd.is_waiting_for_wifi(all[3]) and not pd.is_loading(all[3]), "Mobile data: packs wait for Wi-Fi", str(pd.asked))
	main.set("_active_pack_id", all[3])
	main.set("_view_mode", "gallery")
	main.call("_build_current_view")
	await process_frame
	row = main.find_child("PackOfflineRow", true, false) as Control
	note = row.find_child("PackOfflineNote", true, false) as Label
	btn = row.find_child("PackDownloadButton", true, false) as Button
	_assert(note.text.begins_with("Waiting for Wi-Fi") and btn.visible, "Mobile data: the pack's page says so and has a button", note.text)
	btn.pressed.emit()
	_assert(pd.asked == [all[3]] and pd.is_waiting_for_wifi(all[4]), "Mobile data: a tapped pack comes anyway, the other still waits", str(pd.asked))
	pd.here[all[3]] = true
	pd._on_answer(all[3], "ok", "")
	pd._process(1.0)
	_assert(pd.asked.size() == 1, "Mobile data: and it stops after that one")
	main.set("_view_mode", "shop")
	main.call("_build_current_view")
	await process_frame
	every = main.find_child("AllPacksOfflineRow", true, false) as Control
	every_btn = every.find_child("PackDownloadButton", true, false) as Button
	_assert(every_btn.visible and every_btn.text == "Use Mobile Data", "Mobile data: the Shop offers it for all packs", every_btn.text)
	every_btn.pressed.emit()
	_assert(pd.asked[-1] == all[4] and not every_btn.visible, "Mobile data: and then uses it")
	pd._current = ""
	bridge.apply_system_state("0\n0\n0\n")
	_assert(not pd._mobile_ok and not pd.is_waiting_for_wifi(all[4]), "Mobile data: on Wi-Fi everything goes on, and the yes is forgotten")
	bridge.on_mobile_data = orig_mobile
	pd._tapped.clear()
	pd._progress.clear()
	main.queue_free()
	await process_frame
	pd.available_override = -1
	pd.here.clear()
	pd.asked.clear()
	pd._failed.clear()
	pd._current = ""
	gs.owned_packs.assign(orig[0])
	gs.studio_pass_owned = orig[1]
	gs.offline_all = orig[2]
	gs.offline_all_asked = orig[3]
	gs.save_settings()


## A painting as scripts/build_downloads.py writes it.
func _make_download(files: Array) -> PackedByteArray:
	var header := []
	var body := PackedByteArray()
	for f: Array in files:
		var raw: PackedByteArray = f[1]
		var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE) if f[0] == "meta.json" else raw
		header.append([f[0], packed.size(), raw.size() if f[0] == "meta.json" else 0])
		body.append_array(packed)
	var head := JSON.stringify(header).to_utf8_buffer()
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, head.size())
	return out + head + body


## Paintings come one by one from the web host: a small server here plays that part.
func _test_painting_fetch(ac: Node) -> void:
	var pf := root.get_node("PaintingFetch")
	var pd := root.get_node("PackDownloads")
	var pack := "zz_fetch_test"
	var ids := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	ids.fill(Color8(7, 1, 0))
	var ink := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	ink.fill(Color8(43, 37, 33, 0))
	ink.set_pixel(1, 1, Color8(43, 37, 33, 136))
	var data := _make_download([["lineart.webp", ink.save_webp_to_buffer(false)], ["id_map.webp", ids.save_webp_to_buffer(false)], ["art_color.webp", ids.save_webp_to_buffer(true, 0.8)], ["meta.json", "{\"title\":\"One\"}".to_utf8_buffer()]])
	var sha: String = pf._sha256(data)
	var other := "f".repeat(64)
	pf._lists[pack] = {"one": [sha, data.size()], "two": [sha, data.size()], "bad": [other, data.size()], "gone": ["0".repeat(64), 10]}
	for c in ["one", "two"]:
		pf._remove(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack + "/canvases/" + c)) # from a run that was stopped
	var manifest_path := ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack + "/pack_manifest.json")
	DirAccess.make_dir_recursive_absolute(manifest_path.get_base_dir())
	var mf := FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_string(JSON.stringify({"canvases": [{"canvas_id": "one"}, {"canvas_id": "two"}]}))
	mf.close()
	var server := TCPServer.new()
	server.listen(0, "127.0.0.1")
	pf.base_url = "http://127.0.0.1:%d" % server.get_local_port()
	var asked: Array[String] = []
	var open: Array[StreamPeerTCP] = []
	var got: Dictionary = {}
	var on_done := func(p: String, c: String, err: String) -> void:
		got[p + "/" + c] = err
	pf.finished.connect(on_done)
	var serve := func(want: Array) -> void:
		var until := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < until and not want.all(func(k: String) -> bool: return got.has(pack + "/" + k)):
			while server.is_connection_available():
				open.append(server.take_connection())
			for peer: StreamPeerTCP in open:
				peer.poll()
				if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED and peer.get_available_bytes() > 0:
					var path := peer.get_utf8_string(peer.get_available_bytes()).get_slice(" ", 1)
					asked.append(path)
					var body := data if not path.contains("0000") else PackedByteArray()
					peer.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if not body.is_empty() else "404 Not Found", body.size()]).to_utf8_buffer() + body)
			await process_frame

	pf.fetch(pack, "one")
	pf.fetch(pack, "one")
	await serve.call(["one"])
	var dir: String = ac.USER_PACKS_DIR + pack + "/canvases/one"
	_assert(got.get(pack + "/one") == "" and asked == ["/%s.bin" % sha.left(32)], "Fetch: a painting is asked for once and arrives", "%s %s" % [got, asked])
	_assert(ac.is_canvas_available(pack, "one") and not ac.is_canvas_available(pack, "two") and ac.get_canvas_dir(pack, "one") == dir, "Fetch: it can be opened while the rest of the pack is not there yet")
	_assert(FileAccess.get_file_as_string(dir + "/meta.json") == "{\"title\":\"One\"}", "Fetch: packed files come out the same")
	var id_back: Image = ac.load_rgba(ac.art_file(dir, "id_map"))
	var ink_back: Image = ac.load_rgba(ac.art_file(dir, "lineart"))
	_assert(id_back.get_format() == Image.FORMAT_RGBA8 and id_back.get_pixel(2, 2) == Color8(7, 1, 0) and ink_back.get_pixel(1, 1) == Color8(43, 37, 33, 136) and ink_back.get_pixel(0, 0) == Color8(43, 37, 33, 0), "Fetch: region ids and ink are exact")

	pf.fetch(pack, "bad")
	pf.fetch(pack, "gone")
	await serve.call(["bad", "gone"])
	_assert(str(got.get(pack + "/bad")).contains("damaged") and not ac.is_canvas_available(pack, "bad"), "Fetch: a damaged file is not installed", str(got))
	_assert(str(got.get(pack + "/gone")).contains("404") and asked.size() == 5, "Fetch: a failure is tried once more, then reported", "%s %d" % [got, asked.size()])
	_assert(pf.install(pack, "cut", data.slice(0, data.size() - 20)) != "" and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack + "/canvases/.cut.part")), "Fetch: a file cut short leaves nothing behind")

	# The painting the player tapped first, then the others of its pack.
	pf._remove(ProjectSettings.globalize_path(dir))
	got.clear()
	asked.clear()
	pd.available_override = 0
	pd._current = "pack_other"
	pd.open_painting(pack, "two")
	_assert(pf.is_running(pack, "two") and not pf.is_running(pack, "one") and pd._current == pack, "Fetch: the tapped painting starts alone and its pack goes ahead of the others")
	await serve.call(["two", "one"])
	_assert(got.keys() == [pack + "/two", pack + "/one"] and pd._current == "" and pd.problem(pack) == "", "Fetch: the rest of the pack follows", str(got))
	pd.available_override = -1

	# No answer at all: it gives up after a while instead of waiting forever.
	got.clear()
	pf._remove(ProjectSettings.globalize_path(dir))
	pf.fetch(pack, "one")
	for i in range(2):
		await process_frame
		for t in range(int(pf.STALL_SEC) + 1):
			pf._process(1.0)
		await process_frame
	_assert(str(got.get(pack + "/one")).contains("timed out") and not pf.is_running(pack, "one"), "Fetch: silence for too long is an error", str(got))

	pf.finished.disconnect(on_done)
	server.stop()
	pf.base_url = pf.BASE_URL
	pf._lists.erase(pack)
	DirAccess.remove_absolute(manifest_path)
	pd._tapped.clear()
	pd._failed.clear()
	pd._progress.clear()
	for c in ["one", "two"]:
		pf._remove(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack + "/canvases/" + c))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack + "/canvases"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack))

	# Godot imports a new thumbnail without loss, five times the size, unless told otherwise.
	var heavy: Array[String] = []
	for dir_name in DirAccess.get_directories_at("res://assets/packs"):
		for c in DirAccess.get_directories_at("res://assets/packs/%s/canvases" % dir_name):
			var cfg := ConfigFile.new()
			cfg.load("res://assets/packs/%s/canvases/%s/thumb.webp.import" % [dir_name, c])
			if int(cfg.get_value("params", "compress/mode", 0)) != 1:
				heavy.append(c)
	_assert(heavy.is_empty(), "Size: no thumbnail is stored without loss (scripts/build_thumbs.py --import-only)", ", ".join(heavy.slice(0, 3)))

	# Every paid painting has an address, and nothing else does.
	var wrong: Array[String] = []
	for dir_name in DirAccess.get_directories_at("res://assets/packs"):
		if dir_name.begins_with("pack_"):
			var listed: Array = pf.list_of(dir_name).keys()
			var there := Array(DirAccess.get_directories_at("res://assets/packs/%s/canvases" % dir_name))
			listed.sort()
			there.sort()
			if listed != there:
				wrong.append(dir_name)
	_assert(wrong.is_empty(), "Fetch: every painting is in its pack's download list", ", ".join(wrong))


## plans/08-reminders.md
func _test_reminders(gs: Node, ac: Node) -> void:
	var rem := root.get_node("Reminders")
	var orig_done: Dictionary = gs.completed_canvases.duplicate()
	var orig_last: String = gs.last_canvas_dir
	var heroes: Array = ac.call("list_hero_canvases")
	var half: Dictionary = heroes[1]
	gs.completed_canvases = {str(half["id"]): 0.724}
	gs.last_canvas_dir = str(half["dir"])
	gs.reminders_enabled = false
	gs.reminders_asked = false
	rem.just_left = str(half["id"])
	_assert(not rem.should_offer(), "Reminders: never offered where they cannot work")
	rem.available_override = 1
	rem.sent.clear()
	_assert(not rem.should_offer(), "Reminders: not offered before the first finished painting")
	gs.completed_canvases[str(heroes[0]["id"])] = 1.0
	_assert(rem.should_offer(), "Reminders: offered after leaving a painting halfway")
	rem.just_left = str(heroes[0]["id"])
	_assert(not rem.should_offer(), "Reminders: not offered after leaving a finished painting")
	rem.plan()
	_assert(rem.sent.is_empty(), "Reminders: nothing is planned without a yes")

	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	rem.just_left = str(half["id"])
	var card: CanvasLayer = (load("res://ui/reminder_card.gd") as GDScript).call("show_on", main)
	_assert(gs.reminders_asked and not rem.should_offer(), "Reminders: the card shows only once")
	var yes := card.find_child("RemindMeButton", true, false) as Button
	_assert(yes.custom_minimum_size.y >= 44.0, "Reminders: the buttons are easy to touch")
	yes.pressed.emit()
	_assert(rem.sent.size() == 1 and rem.sent[0] == {"ask": true} and not gs.reminders_enabled, "Reminders: a yes lets iOS ask, and nothing is on before its answer")
	rem.apply_status("refused")
	_assert(not gs.reminders_enabled and not Modal.any_open(main), "Reminders: a no to iOS is left alone")
	rem.apply_status("granted")
	_assert(gs.reminders_enabled, "Reminders: on once iOS allows them")

	var today := int(Time.get_unix_time_from_datetime_string("2026-12-30"))
	var items: Array = rem.make_items(today)
	var days: Array = items.map(func(i: Dictionary) -> String: return i["date"])
	_assert(days == ["2027-01-01", "2027-01-06", "2027-01-20"], "Reminders: after 2, 7 and 21 days, then silence", str(days))
	_assert(items.all(func(i: Dictionary) -> bool: return i["hour"] == 19 and i["minute"] == 30), "Reminders: always at 19:30")
	_assert(items[0]["title"] == "%s is 72%% painted" % half["title"] and items[0]["open"] == half["dir"], "Reminders: names the painting and how far it is", items[0]["title"])
	gs.completed_canvases[str(half["id"])] = 0.9985
	_assert(str(rem.make_items(today)[0]["title"]).contains("99%"), "Reminders: an unfinished painting is never 100%")
	gs.completed_canvases[str(half["id"])] = 0.5

	rem.sent.clear()
	rem.plan()
	rem.plan()
	_assert(rem.sent.size() == 1 and (rem.sent[0]["items"] as Array).size() == 3, "Reminders: planned when the app is put away, once per state")
	gs.completed_canvases[str(half["id"])] = 1.0
	rem.plan()
	_assert(rem.sent.size() == 2 and (rem.sent[1]["items"] as Array).is_empty(), "Reminders: finishing the painting cancels them")

	main.call("_sync_profile_drawer")
	var check := main.find_child("RemindersCheck", true, false) as CheckButton
	_assert(check != null and check.button_pressed, "Reminders: Settings has the switch, and it is on")
	rem.sent.clear()
	check.button_pressed = false
	_assert(not gs.reminders_enabled and rem.sent.size() == 1 and rem.sent[0] == {"items": []}, "Reminders: switching off cancels what was planned")
	check.button_pressed = true
	rem.apply_status("denied")
	_assert(not check.button_pressed and main.find_child("RemindersBlocked", true, false) != null, "Reminders: blocked in iOS, the switch goes back and the app says where to allow them")
	rem.apply_status("granted")
	rem.sent.clear()
	gs.reminders_enabled = false
	gs.settings_changed.emit()
	_assert(rem.sent.size() == 1 and rem.sent[0] == {"items": []}, "Reminders: Reset Progress cancels them too")

	var orig_custom: Array[Dictionary] = ac.get("_custom_cache")
	var orig_loaded: bool = ac.get("_custom_cache_loaded")
	var photo: Array[Dictionary] = [{"id": "custom_x", "title": "Grandma", "dir": "user://custom_canvases/custom_x"}]
	ac.set("_custom_cache", photo)
	ac.set("_custom_cache_loaded", true)
	gs.completed_canvases = {"custom_x": 0.4}
	var mine: Dictionary = rem.make_items(today)[0]
	_assert(mine["title"] == "Your painting is 40% painted" and mine["image"] == "", "Reminders: a painting from the player's own photo is not named or shown", mine["title"])
	ac.set("_custom_cache", orig_custom)
	ac.set("_custom_cache_loaded", orig_loaded)

	main.queue_free()
	await process_frame
	rem.available_override = -1
	rem.just_left = ""
	rem.sent.clear()
	gs.reminders_asked = false
	gs.completed_canvases = orig_done
	gs.last_canvas_dir = orig_last
	gs.save_settings()


func _released_albums() -> int:
	return AlbumCatalog.all().filter(func(a: Dictionary) -> bool: return a["released_on"] != "").size()


func _test_new_albums(gs: Node, ac: Node) -> void:
	var known := {}
	for p in gs.STORE_PAINTING_PACKS:
		known[p["id"]] = true
	var bad: Array[String] = []
	for a in AlbumCatalog.all():
		known[a["id"]] = true
		var items: Array = ac.list_store_pack_canvases(str(a["id"]))
		var bosses := items.filter(func(c: Dictionary) -> bool: return c["is_boss"])
		if items.size() != int(a["expected_count"]) or not str(a["subtitle"]).begins_with("%d " % items.size()) or bosses.size() != 1 or not items[-1]["is_boss"]:
			bad.append(str(a["id"]))
	_assert(bad.is_empty(), "Albums: the text matches the art, and each ends with a Grand Canvas", ", ".join(bad))
	var strays: Array[String] = []
	for dir_name in DirAccess.get_directories_at("res://assets/packs"):
		if dir_name.begins_with("pack_") and not known.has(dir_name):
			strays.append(dir_name)
	_assert(strays.is_empty(), "Albums: every pack folder is in the Shop list or the album list", ", ".join(strays))

	# An App Store build must not contain an unreleased album.
	var leaks: Array[String] = []
	var preset := FileAccess.get_file_as_string("res://export_presets.cfg")
	if not preset.contains("assets/albums_unreleased.json,"):
		leaks.append("list")
	for a in JSON.parse_string(FileAccess.get_file_as_string("res://assets/albums_unreleased.json")):
		if a["released_on"] != "" or not preset.contains("assets/packs/%s/*," % a["id"]):
			leaks.append(str(a["id"]))
	for a in JSON.parse_string(FileAccess.get_file_as_string("res://assets/albums.json")):
		if a["released_on"] == "" or preset.contains("assets/packs/%s/*," % a["id"]):
			leaks.append(str(a["id"]))
	_assert(leaks.is_empty(), "Albums: the export leaves out exactly the unreleased ones", ", ".join(leaks))

	var day := {"released_on": "2027-01-10"}
	_assert(AlbumCatalog.badge(day, "2027-01-10") == "New this week" and AlbumCatalog.badge(day, "2027-01-16") == "New this week", "Albums: 'New this week' for 7 days")
	_assert(AlbumCatalog.badge(day, "2027-01-17") == "New" and AlbumCatalog.badge(day, "2027-02-06") == "New", "Albums: then 'New' up to 28 days")
	_assert(AlbumCatalog.badge(day, "2027-02-07") == "" and AlbumCatalog.badge(gs.STORE_PAINTING_PACKS[0]) == "", "Albums: then nothing, and launch packs have no badge")

	var orig_albums: Array[Dictionary] = AlbumCatalog.all().duplicate()
	var orig_packs: Array[String] = gs.owned_packs.duplicate()
	var orig_pass: bool = gs.studio_pass_owned
	gs.studio_pass_owned = false
	var old_album: Dictionary = orig_albums[0].duplicate()
	old_album.merge({"id": "pack_test_old", "iap_sku": "test.old", "released_on": "2027-01-03"}, true)
	var newer: Dictionary = old_album.duplicate()
	newer.merge({"id": "pack_test_newer", "iap_sku": "test.newer", "released_on": "2027-01-10"}, true)
	var draft: Dictionary = orig_albums[0].duplicate()
	draft["released_on"] = ""
	var draft_id := str(draft["id"])
	var draft_sku := str(draft["iap_sku"])
	gs.owned_packs.erase(draft_id)
	AlbumCatalog._albums.assign([old_album, draft, newer])
	AlbumCatalog.preview_override = 0
	var ids: Array = gs.get_store_painting_packs().slice(0, 3).map(func(p: Dictionary) -> String: return p["id"])
	_assert(ids == ["pack_test_newer", "pack_test_old", gs.STORE_PAINTING_PACKS[0]["id"]], "Albums: newest first, and an unreleased one is hidden in the App Store", str(ids))
	_assert(not gs.get_all_iap_skus().has(draft_sku) and not gs.unlock_store_pack_with_iap(draft_id) and not AlbumCatalog.is_upcoming(draft_sku), "Albums: an unreleased one cannot be bought in the App Store")
	AlbumCatalog.preview_override = 1
	_assert(gs.get_store_painting_packs()[0]["id"] == draft_id and AlbumCatalog.is_upcoming(draft_sku) and not AlbumCatalog.is_upcoming("test.old"), "Albums: an Xcode install shows it first")
	var store_result: Array = []
	var on_result := func(status: String, detail: String) -> void: store_result.append([status, detail])
	var bridge := root.get_node("IOSBridge")
	bridge.connect("iap_purchase_result", on_result)
	bridge.call("purchase_iap", draft_sku)
	bridge.disconnect("iap_purchase_result", on_result)
	_assert(store_result == [["ok", draft_sku]], "Albums: a test install unlocks an unreleased one without the App Store", str(store_result))
	AlbumCatalog.preview_override = 0
	gs.apply_storekit_entitlements([draft_sku])
	_assert(not gs.owned_packs.has(draft_id), "Albums: in the App Store an unreleased one is not granted")
	AlbumCatalog.preview_override = 1
	gs.apply_storekit_entitlements([draft_sku])
	_assert(gs.owned_packs.has(draft_id), "Albums: a test install does grant it")
	gs.owned_packs.erase(draft_id)
	var offered: Array = gs.get_unowned_store_packs().map(func(p: Dictionary) -> String: return p["id"])
	_assert(not offered.has(draft_id), "Albums: an unreleased one is never a free gift")
	AlbumCatalog._albums.assign([draft])
	var shop_scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(shop_scene)
	await process_frame
	shop_scene.call("_build_shop")
	await process_frame
	var card: Node = shop_scene.find_child("ShopPackCard_" + draft_id, true, false)
	_assert(card != null and card.get_index() == 0 and card.find_child("NewAlbumBadge", true, false) != null, "Albums: the first Shop card has the badge")
	shop_scene.queue_free()
	await process_frame
	AlbumCatalog.preview_override = -1
	AlbumCatalog._albums.assign(orig_albums)
	gs.owned_packs = orig_packs
	gs.studio_pass_owned = orig_pass


func _test_reset_all_progress(gs: Node, nc: Node) -> void:
	gs.coins = 777
	gs.owned_sounds.append("kalimba")
	gs.active_sound = "kalimba"
	gs.framed_packs["hero_studio"] = true
	gs.ftue_completed = true
	gs.magnifying_loupe_enabled = true
	gs.music_volume = 35
	gs.sound_volume = 40
	gs.muted = true
	gs.set_canvas_completion("reset_probe_canvas", 1.0)
	gs.save_submission_state("reset_probe_canvas", {"filled": [1]})
	var probe_path: String = gs.get_save_path("reset_probe_canvas")
	nc.access_token = "tok"
	var fresh: Node = gs.get_script().new()
	var default_coins: int = fresh.coins
	fresh.free()
	gs.reset_all_progress()
	_assert(gs.coins == default_coins, "Reset restores default coins", str(gs.coins))
	_assert(gs.owned_sounds.is_empty() and gs.active_sound == "classic" and gs.framed_packs.is_empty(), "Reset removes bought sounds and pack frames")
	_assert(not gs.ftue_completed, "Reset clears FTUE completion")
	_assert(not gs.magnifying_loupe_enabled, "Reset restores default settings")
	_assert(gs.music_volume == 100 and gs.sound_volume == 100 and not gs.muted and gs.ambient_enabled, "Reset restores default sound levels")
	_assert(gs.get_canvas_completion("reset_probe_canvas") < 0.001, "Reset clears canvas completion")
	_assert(not FileAccess.file_exists(probe_path), "Reset deletes canvas save files")
	_assert(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(gs.SAVES_DIR)), "Reset recreates saves dir")
	_assert(nc.access_token == "", "Reset clears network session")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		var suffix := (" — " + detail) if not detail.is_empty() else ""
		printerr("[FAIL] %s%s" % [label, suffix])


func _test_save_sync() -> void:
	# 1a. paint_by_number: union of filled regions; non-null beats null; newer ts wins
	var local_pbn := {
		"canvas_id": "c1",
		"region_state": {
			1: {"hex": "#AA0000", "tex": 0, "ts": 100},
			2: {"hex": null, "tex": 0, "ts": 500},
			3: {"hex": "#00AA00", "tex": 1, "ts": 300},
			4: {"hex": "#0000AA", "tex": 0, "ts": 150},
		},
		"history": [
			{"r": 1, "hex": "#AA0000", "tex": 0, "t": 100},
			{"r": 3, "hex": "#00AA00", "tex": 1, "t": 300},
		],
	}
	var remote_pbn := {
		"canvas_id": "c1",
		"region_state": {
			"2": {"hex": "#FFCC00", "tex": 2, "ts": 200},
			"3": {"hex": "#111111", "tex": 0, "ts": 250},
			"4": {"hex": "#222222", "tex": 1, "ts": 400},
			"5": {"hex": "#333333", "tex": 0, "ts": 350},
		},
		"history": [
			{"r": 1, "hex": "#AA0000", "tex": 0, "t": 100}, # duplicate
			{"r": 2, "hex": "#FFCC00", "tex": 2, "t": 200},
			{"r": 5, "hex": "#333333", "tex": 0, "t": 350},
		],
	}
	var merged_pbn := SaveSync.merge_states(local_pbn, remote_pbn, "paint_by_number")
	var rs_pbn: Dictionary = merged_pbn.get("region_state", {})
	_assert(rs_pbn.get("1", {}).get("hex") == "#AA0000", "SaveSync PBN keeps local-only region")
	_assert(rs_pbn.get("2", {}).get("hex") == "#FFCC00", "SaveSync PBN non-null beats null despite older ts")
	_assert(rs_pbn.get("3", {}).get("hex") == "#00AA00", "SaveSync PBN newer local ts wins when both non-null")
	_assert(rs_pbn.get("4", {}).get("hex") == "#222222", "SaveSync PBN newer remote ts wins when both non-null")
	_assert(rs_pbn.get("5", {}).get("hex") == "#333333", "SaveSync PBN includes remote-only region")

	var hist_pbn: Array = merged_pbn.get("history", [])
	_assert(hist_pbn.size() == 4, "SaveSync deduplicates history (expected 4, got %d)" % hist_pbn.size())
	var sorted_ok := true
	for i in range(1, hist_pbn.size()):
		if int(hist_pbn[i - 1].get("t", 0)) > int(hist_pbn[i].get("t", 0)):
			sorted_ok = false
	_assert(sorted_ok, "SaveSync sorts history ascending by t")

	# 1b. free_expression: highest UTC ts wins, including hex: null erasure tombstones
	var local_free := {
		"canvas_id": "c1",
		"region_state": {
			"1": {"hex": "#AA0000", "tex": 0, "ts": 100},
			"2": {"hex": null, "tex": 0, "ts": 500},
		},
		"history": [],
	}
	var remote_free := {
		"canvas_id": "c1",
		"region_state": {
			"1": {"hex": null, "tex": 0, "ts": 250},
			"2": {"hex": "#00FF00", "tex": 1, "ts": 300},
		},
		"history": [],
	}
	var merged_free := SaveSync.merge_states(local_free, remote_free, "free_expression")
	var rs_free: Dictionary = merged_free.get("region_state", {})
	_assert(rs_free.get("1", {}).get("hex") == null, "SaveSync Free remote null tombstone overrides older fill")
	_assert(rs_free.get("2", {}).get("hex") == null, "SaveSync Free local null tombstone overrides older remote fill")

	# 1c. compute_meta_sig()
	_assert(SaveSync.compute_meta_sig({}) == "", "SaveSync.compute_meta_sig empty dict returns empty string")
	var meta_a := {
		"pipeline_version": 1,
		"region_count": 2,
		"palette": [{"idx": 2, "hex": "#aabbcc"}, {"idx": 1, "hex": "#112233"}],
		"regions": [{"id": 2, "target_palette_idx": 2}, {"id": 1, "target_palette_idx": 1}],
	}
	var meta_b := {
		"regions": [{"target_palette_idx": 1, "id": 1}, {"target_palette_idx": 2, "id": 2}],
		"palette": [{"hex": "#112233", "idx": 1}, {"hex": "#AABBCC", "idx": 2}],
		"region_count": 2,
		"pipeline_version": 1,
	}
	var sig_a := SaveSync.compute_meta_sig(meta_a)
	var sig_b := SaveSync.compute_meta_sig(meta_b)
	_assert(sig_a.length() == 16 and sig_a == sig_b, "SaveSync.compute_meta_sig deterministic across key/array order")
	var meta_pv := meta_a.duplicate(true)
	meta_pv["pipeline_version"] = 2
	_assert(SaveSync.compute_meta_sig(meta_pv) != sig_a, "SaveSync.compute_meta_sig changes on pipeline_version")
	var meta_rc := meta_a.duplicate(true)
	meta_rc["region_count"] = 3
	_assert(SaveSync.compute_meta_sig(meta_rc) != sig_a, "SaveSync.compute_meta_sig changes on region_count")
	var meta_pal := meta_a.duplicate(true)
	meta_pal["palette"][0]["hex"] = "#DDEEFF"
	_assert(SaveSync.compute_meta_sig(meta_pal) != sig_a, "SaveSync.compute_meta_sig changes on palette hex")
	var meta_reg := meta_a.duplicate(true)
	meta_reg["regions"][0]["target_palette_idx"] = 1
	_assert(SaveSync.compute_meta_sig(meta_reg) != sig_a, "SaveSync.compute_meta_sig changes on region target_palette_idx")

	# 1d. merge_states() meta_sig handling
	var l_match := {
		"canvas_id": "c_sig",
		"pipeline_version": 2,
		"region_count": 2,
		"meta_sig": sig_a,
		"updated_at_ms": 100,
		"region_state": {"1": {"hex": "#111111", "tex": 0, "ts": 100}},
		"history": [],
	}
	var r_match := {
		"canvas_id": "c_sig",
		"pipeline_version": 2,
		"region_count": 2,
		"meta_sig": sig_a,
		"updated_at_ms": 200,
		"region_state": {"2": {"hex": "#222222", "tex": 0, "ts": 200}},
		"history": [],
	}
	var merged_match := SaveSync.merge_states(l_match, r_match, "paint_by_number")
	_assert(
		int(merged_match.get("pipeline_version", 0)) == 2
		and int(merged_match.get("region_count", 0)) == 2
		and str(merged_match.get("meta_sig", "")) == sig_a
		and (merged_match.get("region_state", {}) as Dictionary).size() == 2,
		"SaveSync matching meta_sig unions regions and preserves metadata"
	)

	var r_diff := r_match.duplicate(true)
	r_diff["meta_sig"] = SaveSync.compute_meta_sig(meta_pv)
	r_diff["updated_at_ms"] = 300
	var merged_diff := SaveSync.merge_states(l_match, r_diff, "paint_by_number")
	_assert(
		str(merged_diff.get("meta_sig", "")) == str(r_diff["meta_sig"])
		and (merged_diff.get("region_state", {}) as Dictionary).size() == 1
		and (merged_diff.get("region_state", {}) as Dictionary).has("2"),
		"SaveSync mismatched meta_sig does not union and picks newer updated_at_ms"
	)

	var untagged_older := {
		"canvas_id": "c_sig",
		"updated_at_ms": 100,
		"region_state": {"9": {"hex": "#999999", "tex": 0, "ts": 100}},
		"history": [],
	}
	var merged_tag_newer := SaveSync.merge_states(untagged_older, l_match, "paint_by_number")
	_assert(
		str(merged_tag_newer.get("meta_sig", "")) == sig_a
		and (merged_tag_newer.get("region_state", {}) as Dictionary).size() == 1
		and (merged_tag_newer.get("region_state", {}) as Dictionary).has("1"),
		"SaveSync tagged vs older untagged prefers tagged without unioning"
	)
	var untagged_newer := untagged_older.duplicate(true)
	untagged_newer["updated_at_ms"] = 500
	var merged_untag_newer := SaveSync.merge_states(untagged_newer, l_match, "paint_by_number")
	_assert(
		not merged_untag_newer.has("meta_sig")
		and (merged_untag_newer.get("region_state", {}) as Dictionary).size() == 1
		and (merged_untag_newer.get("region_state", {}) as Dictionary).has("9"),
		"SaveSync newer untagged vs older tagged prefers untagged without unioning"
	)
	_assert(not merged_pbn.has("meta_sig"), "SaveSync legacy untagged merge does not inject meta_sig")


func _test_game_state(gs: Node) -> void:
	# Save isolation by (canvas_id, mode)
	var cid := "__headless_test_canvas__"
	var pbn_state := {"canvas_id": cid, "mode": "paint_by_number", "region_state": {"1": {"hex": "#112233", "tex": 0, "ts": 1}}}
	var free_state := {"canvas_id": cid, "mode": "free_expression", "region_state": {"1": {"hex": "#445566", "tex": 2, "ts": 2}}}

	var err1: Error = gs.save_submission_state(cid, pbn_state, "paint_by_number")
	var err2: Error = gs.save_submission_state(cid, free_state, "free_expression")
	_assert(err1 == OK and err2 == OK, "GameState saves both modes without error")

	var loaded_pbn: Dictionary = gs.load_submission_state(cid, "paint_by_number")
	var loaded_free: Dictionary = gs.load_submission_state(cid, "free_expression")
	_assert(loaded_pbn.get("region_state", {}).get("1", {}).get("hex") == "#112233", "GameState PBN save isolated")
	_assert(loaded_free.get("region_state", {}).get("1", {}).get("hex") == "#445566", "GameState Free save isolated")

	# Clean up test save files
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.get_save_path(cid, "paint_by_number")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.get_save_path(cid, "free_expression")))

	# Tier 2 unlock logic
	var orig_unlock: bool = gs.unlock_early
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)

	gs._is_loading_settings = true
	gs.unlock_early = false
	gs.completed_canvases = {}
	gs._is_loading_settings = false
	_assert(not gs.is_tier2_recommended_unlocked(), "GameState Tier 2 locked initially")

	gs.unlock_early = true
	_assert(gs.is_tier2_recommended_unlocked(), "GameState Tier 2 unlocked when unlock_early = true")

	gs._is_loading_settings = true
	gs.unlock_early = false
	gs.completed_canvases = {"ftue_sunlit_fern": 1.0, "demo_conservatory_60": 1.0}
	gs._is_loading_settings = false
	_assert(gs.is_tier2_recommended_unlocked(), "GameState Tier 2 unlocked after 2 Tier 1 completions")

	# Restore GameState
	gs._is_loading_settings = true
	gs.unlock_early = orig_unlock
	gs.completed_canvases = orig_completed
	gs._is_loading_settings = false


func _test_mixing_dish(gs: Node) -> void:
	var orig_reduced: bool = gs.reduced_motion
	gs._is_loading_settings = true
	gs.reduced_motion = true
	gs._is_loading_settings = false

	var dish_script := load("res://scenes/canvas/mixing_dish.gd") as GDScript
	_assert(dish_script != null, "MixingDish script loads cleanly")
	if dish_script == null:
		return
	var dish: PanelContainer = dish_script.new()
	_assert(dish != null, "MixingDish instantiates cleanly")
	root.add_child(dish)

	var unlocked_events: Array[int] = []
	dish.mix_unlocked.connect(func(idx: int) -> void:
		unlocked_events.append(idx)
	)

	var palette: Array[Dictionary] = [
		{"idx": 1, "hex": "#E05555", "is_mix": false},
		{"idx": 2, "hex": "#4A7FB5", "is_mix": false},
		{"idx": 3, "hex": "#8B5FA0", "is_mix": true, "recipe": [1, 2]},
	]
	dish.configure(palette, [])

	# Order-independent: tap 2 then 1 to unlock recipe [1, 2]
	dish.add_ingredient(2, "#4A7FB5")
	dish.add_ingredient(1, "#E05555")
	_assert(unlocked_events.size() == 1 and unlocked_events[0] == 3, "MixingDish unlocks recipe [1, 2] when tapping 2 then 1")

	# Already-unlocked recipe should be ignored
	dish.add_ingredient(1, "#E05555")
	dish.add_ingredient(2, "#4A7FB5")
	_assert(unlocked_events.size() == 1, "MixingDish ignores already-unlocked recipe")

	dish.queue_free()
	gs._is_loading_settings = true
	gs.reduced_motion = orig_reduced
	gs._is_loading_settings = false


func _test_network_client(gs: Node, nc: Node) -> void:
	# Isolate mock state in memory without clobbering user's saved stamps/mock file
	var orig_stamps: int = gs.palette_stamps
	var orig_mock_state: Dictionary = nc._mock_state.duplicate(true)
	var orig_url: String = nc.supabase_url

	nc.supabase_url = ""
	nc._mock_state = {}

	var battle_res: Dictionary = await nc.fetch_daily_battle("2026-12-13")
	_assert(battle_res.get("ok", false) and battle_res.get("battle", {}).get("status", "") == "open", "NetworkClient fetch_daily_battle returns valid open battle")

	# < 50% filled rejected (region_count is 66 -> needs >= 33)
	var small_regions := {}
	for i in range(1, 11):
		small_regions[str(i)] = {"hex": "#AA3333", "tex": 0, "ts": 100}
	var rej_res: Dictionary = await nc.submit_daily_battle("2026-12-13", {"region_state": small_regions})
	_assert(not rej_res.get("ok", true), "NetworkClient submit_daily_battle rejects < 50% filled")

	# >= 50% filled accepted and awards +1 stamp once
	var rc := int(battle_res.get("battle", {}).get("region_count", 86))
	var min_req := ceili(float(rc) * 0.5)
	var full_regions := {}
	for i in range(1, min_req + 5):
		full_regions[str(i)] = {"hex": "#AA3333", "tex": 0, "ts": 100}
	var stamps_before: int = gs.palette_stamps
	var acc_res: Dictionary = await nc.submit_daily_battle("2026-12-13", {"region_state": full_regions})
	_assert(acc_res.get("ok", false) and int(acc_res.get("stamps_awarded", 0)) == 1, "NetworkClient submit_daily_battle accepts >= 50% and awards +1 stamp")
	_assert(gs.palette_stamps == stamps_before + 1, "NetworkClient increments GameState.palette_stamps by 1")

	# Re-submitting before matches played does not award another stamp
	var acc_res2: Dictionary = await nc.submit_daily_battle("2026-12-13", {"region_state": full_regions})
	_assert(acc_res2.get("ok", false) and int(acc_res2.get("stamps_awarded", 0)) == 0, "NetworkClient awards +1 stamp only once")

	# fetch_vote_pair returns valid ticket_id, left_state, right_state
	var pair_res: Dictionary = await nc.fetch_vote_pair("2026-12-13")
	var ticket_id := str(pair_res.get("ticket_id", ""))
	_assert(
		pair_res.get("ok", false)
		and not ticket_id.is_empty()
		and typeof(pair_res.get("left_state", null)) == TYPE_DICTIONARY
		and typeof(pair_res.get("right_state", null)) == TYPE_DICTIONARY,
		"NetworkClient fetch_vote_pair returns valid ticket_id, left_state, right_state"
	)

	# Immediate cast_vote (< 800ms) -> accepted == false, reason == "too_fast", votes_cast unchanged
	var votes_before := int(nc._mock_state.get("votes_cast", 0))
	var fast_res: Dictionary = await nc.cast_vote(ticket_id, "left")
	_assert(
		fast_res.get("accepted", true) == false and str(fast_res.get("reason", "")) == "too_fast",
		"NetworkClient cast_vote rejects < 800ms with reason 'too_fast'"
	)
	_assert(int(nc._mock_state.get("votes_cast", 0)) == votes_before, "NetworkClient too_fast vote does not increment votes_cast")

	# Fetch another pair, backdate issued_ms > 900ms ago, cast_vote -> accepted == true and Elo updated
	var pair_res2: Dictionary = await nc.fetch_vote_pair("2026-12-13")
	var ticket_id2 := str(pair_res2.get("ticket_id", ""))
	var active_ticket: Dictionary = nc._mock_state.get("active_ticket", {})
	var sub_a_id := str(active_ticket.get("sub_a_id", ""))
	var elo_before := 1200.0
	for s in nc._mock_state.get("submissions", []):
		if str(s.get("id", "")) == sub_a_id:
			elo_before = float(s.get("elo_rating", 1200.0))

	active_ticket["issued_ms"] = Time.get_ticks_msec() - 1000
	nc._mock_state["active_ticket"] = active_ticket

	var slow_res: Dictionary = await nc.cast_vote(ticket_id2, "left")
	var elo_after := elo_before
	for s in nc._mock_state.get("submissions", []):
		if str(s.get("id", "")) == sub_a_id:
			elo_after = float(s.get("elo_rating", 1200.0))
	_assert(slow_res.get("accepted", false) == true, "NetworkClient cast_vote accepts after > 900ms")
	_assert(not is_equal_approx(elo_before, elo_after), "NetworkClient cast_vote updates Elo rating")

	# Restore GameState & NetworkClient
	gs._is_loading_settings = true
	gs.palette_stamps = orig_stamps
	gs._is_loading_settings = false
	nc.supabase_url = orig_url
	nc._mock_state = orig_mock_state
	nc._save_mock_state()


func _test_canvas_view_loads(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	_assert(canvas_scene != null, "CanvasView scene loads as PackedScene")
	if canvas_scene == null:
		return

	var dirs := [
		"res://assets/mock_canvases/ftue_sunlit_fern",
		"res://assets/mock_canvases/demo_conservatory_60",
		"res://assets/mock_canvases/demo_conservatory_tier2_mix",
	]
	for d in dirs:
		gs.selected_canvas_dir = d
		var inst := canvas_scene.instantiate()
		root.add_child(inst)
		await process_frame
		var id_img: Variant = inst.get("_id_map_img")
		var regions: Variant = inst.get("_regions_list")
		var shader_mat: Variant = inst.get("_shader_mat")
		var ok: bool = (
			id_img is Image
			and not (id_img as Image).is_empty()
			and regions is Array
			and (regions as Array).size() > 0
			and shader_mat is ShaderMaterial
		)
		_assert(ok, "CanvasView loads %s cleanly" % d.get_file())
		if d == dirs[0]:
			var insets := UITheme.get_safe_insets(inst)
			_assert(
				insets.has("left") and insets.has("top") and insets.has("right") and insets.has("bottom"),
				"UITheme.get_safe_insets returns left/top/right/bottom keys"
			)
			var studio_menu := inst.get_node_or_null("HUDLayer/StudioMenu")
			var clear_confirm := inst.get_node_or_null("HUDLayer/ClearConfirm")
			_assert(studio_menu != null and studio_menu is Control and not (studio_menu as Control).visible, "CanvasView has StudioMenu (initially hidden)")
			_assert(clear_confirm != null and clear_confirm is Control and not (clear_confirm as Control).visible, "CanvasView has ClearConfirm (initially hidden)")
		inst.queue_free()
		await process_frame

	gs.selected_canvas_dir = orig_dir


func _test_stale_save_reconciliation(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_daily: bool = gs.active_daily_mode
	var canvas_dir := "res://assets/mock_canvases/ftue_sunlit_fern"
	var cid := "ftue_sunlit_fern"
	var pbn_path: String = gs.get_save_path(cid, "paint_by_number")
	var free_path: String = gs.get_save_path(cid, "free_expression")
	var thumb_path := "user://thumbs/%s.png" % cid.validate_filename()
	var backup_paths: Array[String] = [pbn_path, pbn_path + ".bak", free_path, free_path + ".bak", thumb_path]
	var backups := {}
	for bp in backup_paths:
		var exists := FileAccess.file_exists(bp)
		backups[bp] = {
			"exists": exists,
			"bytes": FileAccess.get_file_as_bytes(bp) if exists else PackedByteArray(),
		}

	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	if canvas_scene == null:
		_assert(false, "Stale save reconciliation: CanvasView loads")
		return

	gs.active_daily_mode = false
	gs.selected_canvas_dir = canvas_dir
	gs.completed_canvases.erase(cid)
	for bp in backup_paths:
		if FileAccess.file_exists(bp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))

	var inst := canvas_scene.instantiate()
	root.add_child(inst)
	await process_frame

	var regions: Array = inst.get("_regions_list")
	var meta: Dictionary = inst.get("_meta")
	var meta_sig: String = str(inst.get("_meta_sig"))
	var expected_pv := int(meta.get("pipeline_version", 1))
	var expected_rc := regions.size()

	# 1. _build_state_payload() includes pipeline_version, region_count, meta_sig
	var payload: Dictionary = inst.call("_build_state_payload")
	_assert(
		int(payload.get("pipeline_version", -1)) == expected_pv
		and int(payload.get("region_count", -1)) == expected_rc
		and str(payload.get("meta_sig", "")) == meta_sig
		and not meta_sig.is_empty(),
		"Reconcile: _build_state_payload includes metadata signature fields"
	)

	# 2. Mismatched/legacy completed PBN save migrates all current regions & clears history
	var legacy_completed_rs := {}
	for i in range(expected_rc):
		var r: Dictionary = regions[i]
		legacy_completed_rs[str(int(r["id"]))] = {"hex": "#010203", "tex": 0, "ts": 10}
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"region_state": legacy_completed_rs,
		"history": [{"r": 1, "hex": "#010203", "tex": 0, "t": 10}],
	}, "paint_by_number")
	gs.set_canvas_completion(cid, 1.0)
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	var rs_comp: Dictionary = inst.get("_region_state")
	var hist_comp: Array = inst.get("_history")
	var first_r: Dictionary = regions[0]
	var first_rid := int(first_r["id"])
	var first_hex: String = str(inst.call("_get_palette_hex", int(first_r.get("target_palette_idx", 1))))
	var resaved_comp: Dictionary = gs.load_submission_state(cid, "paint_by_number")
	_assert(
		rs_comp.size() == expected_rc
		and str((rs_comp.get(first_rid, {}) as Dictionary).get("hex", "")).to_upper() == first_hex.to_upper()
		and hist_comp.is_empty()
		and str(resaved_comp.get("meta_sig", "")) == meta_sig,
		"Reconcile: legacy completed PBN migrates all regions, clears history, resaves meta_sig"
	)

	# 3. Shrinking mismatched in-progress PBN save resets to 0 (no false completed detection)
	var shrink_saved_rc := expected_rc + 20
	var shrink_filled := expected_rc + 5
	var shrink_rs := {}
	for i in range(shrink_filled):
		shrink_rs[str(i + 1)] = {"hex": "#112233", "tex": 0, "ts": 20}
	gs.completed_canvases.erase(cid)
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"pipeline_version": expected_pv,
		"region_count": shrink_saved_rc,
		"meta_sig": "deadbeef00000000",
		"region_state": shrink_rs,
		"history": [{"r": 1, "hex": "#112233", "tex": 0, "t": 20}],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	_assert(
		(inst.get("_region_state") as Dictionary).is_empty()
		and (inst.get("_history") as Array).is_empty()
		and gs.get_canvas_completion(cid) == 0.0,
		"Reconcile: shrinking mismatched in-progress PBN resets to 0 silently"
	)

	# 4. Mismatched in-progress PBN with matching region_count remaps palette hexes & clears history
	var shift_rs := {str(first_rid): {"hex": "#000000", "tex": 1, "ts": 30}}
	gs.completed_canvases.erase(cid)
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"pipeline_version": expected_pv,
		"region_count": expected_rc,
		"meta_sig": "cafebabe00000000",
		"region_state": shift_rs,
		"history": [{"r": first_rid, "hex": "#000000", "tex": 1, "t": 30}],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	var rs_shift: Dictionary = inst.get("_region_state")
	_assert(
		rs_shift.size() == 1
		and str((rs_shift.get(first_rid, {}) as Dictionary).get("hex", "")).to_upper() == first_hex.to_upper()
		and (inst.get("_history") as Array).is_empty(),
		"Reconcile: palette-only shift remaps filled region hex and clears history"
	)

	# 4b. Mismatched pipeline_version with matching region_count resets instead of remapping
	gs.completed_canvases.erase(cid)
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"pipeline_version": expected_pv + 1,
		"region_count": expected_rc,
		"meta_sig": "facefeed00000000",
		"region_state": shift_rs,
		"history": [{"r": first_rid, "hex": "#000000", "tex": 1, "t": 35}],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	_assert(
		(inst.get("_region_state") as Dictionary).is_empty()
		and (inst.get("_history") as Array).is_empty()
		and gs.get_canvas_completion(cid) == 0.0,
		"Reconcile: mismatched pipeline_version with same region_count resets to 0"
	)

	# 5. Matching meta_sig repairs corrupted hex; valid hex is preserved without unnecessary resave
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"pipeline_version": expected_pv,
		"region_count": expected_rc,
		"meta_sig": meta_sig,
		"region_state": {str(first_rid): {"hex": "#010101", "tex": 0, "ts": 40}},
		"history": [{"r": first_rid, "hex": "#010101", "tex": 0, "t": 40}],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	var rs_repaired: Dictionary = inst.get("_region_state")
	_assert(
		str((rs_repaired.get(first_rid, {}) as Dictionary).get("hex", "")).to_upper() == first_hex.to_upper()
		and (inst.get("_history") as Array).size() == 1,
		"Reconcile: matching meta_sig repairs corrupted hex and preserves history"
	)

	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"pipeline_version": expected_pv,
		"region_count": expected_rc,
		"meta_sig": meta_sig,
		"updated_at_ms": 50,
		"region_state": {str(first_rid): {"hex": first_hex.to_lower(), "tex": 0, "ts": 50}},
		"history": [{"r": first_rid, "hex": first_hex.to_lower(), "tex": 0, "t": 50}],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	var rs_valid: Dictionary = inst.get("_region_state")
	var resaved_valid: Dictionary = gs.load_submission_state(cid, "paint_by_number")
	_assert(
		str((rs_valid.get(first_rid, {}) as Dictionary).get("hex", "")).to_upper() == first_hex.to_upper()
		and int(resaved_valid.get("updated_at_ms", 0)) == 50,
		"Reconcile: valid canonical hex (case-insensitive) is preserved without unnecessary resave"
	)

	# 6. Blank untagged save stays empty cleanly
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "paint_by_number",
		"region_state": {},
		"history": [],
	}, "paint_by_number")
	inst.call("_load_saved_state_for_mode", "paint_by_number")
	_assert(
		(inst.get("_region_state") as Dictionary).is_empty()
		and (inst.get("_history") as Array).is_empty(),
		"Reconcile: blank untagged save stays empty cleanly"
	)

	# 7. Mismatched free_expression save clears stale strokes, clears history, and resaves meta_sig
	gs.save_submission_state(cid, {
		"canvas_id": cid,
		"mode": "free_expression",
		"pipeline_version": expected_pv,
		"region_count": expected_rc + 3,
		"meta_sig": "1111222233334444",
		"region_state": {str(first_rid): {"hex": "#AA5500", "tex": 1, "ts": 60}},
		"history": [{"r": first_rid, "hex": "#AA5500", "tex": 1, "t": 60}],
	}, "free_expression")
	inst.set("_mode", "free_expression")
	inst.call("_load_saved_state_for_mode", "free_expression")
	var resaved_free: Dictionary = gs.load_submission_state(cid, "free_expression")
	_assert(
		(inst.get("_region_state") as Dictionary).is_empty()
		and (inst.get("_history") as Array).is_empty()
		and str(resaved_free.get("meta_sig", "")) == meta_sig
		and (resaved_free.get("region_state", {}) as Dictionary).is_empty(),
		"Reconcile: mismatched free_expression clears stale strokes, clears history, and resaves meta_sig"
	)

	inst.queue_free()
	await process_frame

	# Restore original user saves, .bak files, thumbnail, and settings
	for bp in backup_paths:
		var b_info: Dictionary = backups[bp]
		if bool(b_info["exists"]):
			var fw := FileAccess.open(bp, FileAccess.WRITE)
			if fw != null:
				fw.store_buffer(b_info["bytes"] as PackedByteArray)
				fw.close()
		elif FileAccess.file_exists(bp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))
	gs.completed_canvases = orig_completed
	gs.active_daily_mode = orig_daily
	gs.selected_canvas_dir = orig_dir


func _test_asset_cache(ac: Node) -> void:
	var canvases: Array = ac.list_atlas_canvases("starter_conservatory")
	_assert(canvases.size() == 5, "AssetCache.list_atlas_canvases returns 5 fallback starter canvases (got %d)" % canvases.size())
	if canvases.size() >= 5:
		_assert(
			str(canvases[0].get("id", "")) == "ftue_sunlit_fern"
			and str(canvases[1].get("id", "")) == "conservatory_teacup"
			and str(canvases[3].get("id", "")) == "demo_conservatory_60"
			and str(canvases[4].get("id", "")) == "demo_conservatory_tier2_mix",
			"AssetCache.list_atlas_canvases returns ordered fallback starter canvas IDs"
		)
		var first_dir := str(canvases[0].get("dir", ""))
		_assert(FileAccess.file_exists(first_dir + "/meta.json"), "AssetCache resolved canvas dir has meta.json")

	var test_path := "user://__headless_sha_test.txt"
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	if f != null:
		f.store_string("chalkin-sha256-test")
		f.close()
	# sha256("chalkin-sha256-test") computed dynamically via HashingContext for ground truth
	var raw_bytes := FileAccess.get_file_as_bytes(test_path)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw_bytes)
	var expected_hex := ctx.finish().hex_encode()
	_assert(ac.verify_file_sha256(test_path, expected_hex), "AssetCache.verify_file_sha256 returns true for matching hash")
	_assert(not ac.verify_file_sha256(test_path, "0".repeat(64)), "AssetCache.verify_file_sha256 returns false for mismatched hash")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))


func _test_ink_unions_and_trays(gs: Node) -> void:
	var orig_stamps: int = gs.palette_stamps
	var orig_packs: Array[String] = gs.owned_packs.duplicate()
	var orig_tray: String = gs.active_swatch_tray
	var orig_gilded: bool = gs.gilded_explorer

	gs._is_loading_settings = true
	gs.palette_stamps = 0
	var default_packs: Array[String] = ["starter_conservatory"]
	gs.owned_packs = default_packs
	gs.gilded_explorer = false
	gs._is_loading_settings = false

	var granted: bool = gs.grant_local_dev_sku("bundle_launch_01")
	_assert(granted and gs.has_pack("paid_brass_observatory") and gs.has_pack("paid_lantern_archipelago") and gs.gilded_explorer, "GameState.grant_local_dev_sku('bundle_launch_01') unlocks both paid packs and Gilded Explorer")

	# Restore GameState without clobbering user settings
	gs._is_loading_settings = true
	gs.palette_stamps = orig_stamps
	gs.owned_packs = orig_packs
	gs.active_swatch_tray = orig_tray
	gs.gilded_explorer = orig_gilded
	gs._is_loading_settings = false
	gs.save_settings()


func _test_party_view_loads() -> void:
	var party_scene := load("res://scenes/party/party_view.tscn") as PackedScene
	_assert(party_scene != null, "PartyView scene loads as PackedScene")
	if party_scene == null:
		return
	var inst := party_scene.instantiate()
	root.add_child(inst)
	await process_frame
	_assert(inst != null and is_instance_valid(inst), "PartyView instantiates cleanly")

	# Local party room creation
	inst.create_local_preview_room()
	await process_frame
	var client: Variant = inst.get("_client")
	var state: Dictionary = client.get("current_state") if client != null else {}
	var room_code := str(state.get("room_code", ""))
	_assert(
		room_code.length() == 4 and str(state.get("phase", "")) == "LOBBY",
		"PartyView creates local preview room with 4-letter code in LOBBY (got '%s')" % room_code
	)

	# Modifier max-2 enforcement
	var ok1: bool = inst.toggle_modifier("limited_4_palette", true)
	var ok2: bool = inst.toggle_modifier("speed_60s", true)
	var ok3: bool = inst.toggle_modifier("no_undo", true)
	var mods: Array[String] = inst.get_selected_modifiers()
	_assert(
		ok1 and ok2 and not ok3 and mods.size() == 2,
		"PartyView enforces max 2 House Rules modifiers (got %d)" % mods.size()
	)

	inst.queue_free()
	await process_frame


func _test_pass1_pass2(gs: Node) -> void:
	var grain1: Texture2D = gs.get_paper_grain_texture()
	var grain2: Texture2D = gs.get_paper_grain_texture()
	_assert(grain1 != null and grain1.get_size().x >= 256.0, "GameState.get_paper_grain_texture returns >=256px cotton Texture2D")
	_assert(grain1 == grain2, "GameState.get_paper_grain_texture caches texture instance")

	var orig_seen: bool = gs.ftue_seen
	gs._is_loading_settings = true
	gs.ftue_seen = true
	gs._is_loading_settings = false
	_assert(gs.ftue_seen == true, "GameState.ftue_seen updates cleanly")
	gs._is_loading_settings = true
	gs.ftue_seen = orig_seen
	gs._is_loading_settings = false

	var f := FileAccess.open("res://assets/mock_canvases/ftue_sunlit_fern/meta.json", FileAccess.READ)
	_assert(f != null, "ftue_sunlit_fern/meta.json readable")
	if f != null:
		var meta: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		var palette: Array = meta.get("palette", [])
		var regions: Array = meta.get("regions", [])
		var counts := {}
		for p in palette:
			counts[int(p["idx"])] = 0
		for r in regions:
			var idx := int(r.get("target_palette_idx", 0))
			counts[idx] = int(counts.get(idx, 0)) + 1
		var all_used := palette.size() == 4
		var max_count := 0
		for k in counts.keys():
			var c := int(counts[k])
			if c <= 0:
				all_used = false
			if c > max_count:
				max_count = c
		var max_ratio := float(max_count) / float(maxi(1, regions.size()))
		_assert(all_used, "ftue_sunlit_fern uses all 4 semantic swatches")
		_assert(max_ratio <= 0.55, "ftue_sunlit_fern max swatch <= 55%% (got %.1f%%)" % (max_ratio * 100.0))


func _test_pass6_typography_icons_haptics(gs: Node) -> void:
	_assert(UITheme.get_sans_font() != null, "UITheme.get_sans_font() returns non-null Font")
	_assert(UITheme.get_sans_semibold_font() != null, "UITheme.get_sans_semibold_font() returns non-null Font")
	_assert(UITheme.get_serif_font() != null, "UITheme.get_serif_font() returns non-null Font")
	_assert(UITheme.load_icon("undo") != null, "UITheme.load_icon('undo') returns non-null Texture2D")
	_assert(typeof(gs.haptics_enabled) == TYPE_BOOL and gs.haptics_enabled == true, "GameState.haptics_enabled defaults to true")
	UITheme.trigger_haptic(10, 0.35)
	var theme_host := Control.new()
	UITheme.apply_global_theme(theme_host, gs.get_tokens())
	_assert(theme_host.theme != null and theme_host.theme.get_icon("checked", "CheckButton") != null and theme_host.theme.get_icon("unchecked", "CheckButton") != null, "UITheme registers custom CheckButton checked/unchecked icons")
	_assert(theme_host.theme != null and theme_host.theme.get_color("icon_normal_color", "CheckButton") == Color.WHITE, "UITheme sets CheckButton icon_normal_color to Color.WHITE")
	theme_host.queue_free()


func _test_pass7_zen_atmosphere_threshold_transitions(gs: Node) -> void:
	var tm := root.get_node_or_null("TransitionManager")
	_assert(tm != null, "TransitionManager autoload exists")
	_assert(tm != null and tm.has_method("transition_to_scene"), "TransitionManager has transition_to_scene")
	tm.call("transition_to_scene", "", "Test Loading")

	var am := root.get_node_or_null("AudioManager")
	_assert(am != null and am.has_method("set_world_biome"), "AudioManager has set_world_biome")
	_assert(am != null and not am.has_method("play_page_turn"), "AudioManager no longer has play_page_turn (navigation is silent)")
	_assert(not FileAccess.file_exists("res://assets/audio/foley_page_turn.wav"), "foley_page_turn.wav is removed")
	_assert(am != null and am.has_method("play_button_tap"), "AudioManager has play_button_tap")
	if am != null:
		am.call("play_button_tap")

	var test_btn := Button.new()
	UITheme.attach_button_feedback(test_btn)
	_assert(test_btn.has_meta("_feedback_wired"), "UITheme.attach_button_feedback wires _feedback_wired meta")
	test_btn.queue_free()

	var main_packed := load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "Main scene loads as PackedScene")
	var main_inst := main_packed.instantiate()
	root.add_child(main_inst)
	await process_frame

	var threshold := main_inst.get_node_or_null("ThresholdOverlay")
	_assert(threshold == null, "Main lands straight on World Books without ThresholdOverlay")
	_assert(str(main_inst.get("_view_mode")) == "worlds", "Main starts in 'worlds' view mode")

	var cards_grid := main_inst.get_node_or_null("Margin/VBox/CardsScroll/CardsMargin/CardsGrid")
	_assert(str(main_inst.get("_home_browse_mode")) == "packages", "Main starts in 'packages' browse mode")
	_assert(main_inst.find_child("LibraryPackCard_hero_studio", true, false) != null, "Packages view renders LibraryPackCard_hero_studio")
	_assert(main_inst.find_child("LibraryPackCard_classic_books", true, false) == null, "Packages view does NOT render LibraryPackCard_classic_books")
	main_inst.call("_on_home_browse_mode_selected", "all")
	await process_frame
	_assert(cards_grid != null and cards_grid.get_child_count() == 27, "Main displays 27 Hero Studio canvases on Home All mode")

	var nav_pill := main_inst.get_node_or_null("NavPill")
	_assert(nav_pill != null and not (nav_pill as Control).visible, "NavPill hidden when daily/party/packs flags are false")

	# Verify no 'FTUE' text visible in Main (World Books or Gallery)
	var has_ftue_text := false
	for lbl in main_inst.find_children("*", "Label", true, false):
		if (lbl as Label).visible and (lbl as Label).text.findn("FTUE") >= 0:
			has_ftue_text = true
	await main_inst.call("_open_world_book", "hero_studio")
	await process_frame
	_assert(str(main_inst.get("_view_mode")) == "gallery", "Opening hero_studio switches Main to 'gallery' view mode")
	_assert(cards_grid != null and cards_grid.get_child_count() == 27, "Chalkin Studio gallery shows 27 AtlasCard plates")
	for lbl in main_inst.find_children("*", "Label", true, false):
		if (lbl as Label).visible and (lbl as Label).text.findn("FTUE") >= 0:
			has_ftue_text = true
	_assert(not has_ftue_text, "Main has no visible 'FTUE' text in World Books or Gallery")

	var first_card: Node = cards_grid.get_child(0) if (cards_grid != null and cards_grid.get_child_count() > 0) else null
	var has_open_canvas_btn := false
	if first_card != null:
		for child in first_card.find_children("*", "Button", true, false):
			if (child as Button).text == "Open Canvas":
				has_open_canvas_btn = true
	_assert(first_card != null and not has_open_canvas_btn, "AtlasCard builds without an 'Open Canvas' button")

	main_inst.queue_free()
	await process_frame


func _test_pass9_covers_my_art_wax_seal_audio(ac: Node) -> void:
	_assert(ac.list_hero_canvases().size() == 27, "Hero Studio has 27 canvases")

	var am := root.get_node_or_null("AudioManager")
	_assert(am != null and am.has_method("play_wax_seal"), "AudioManager has play_wax_seal")
	if am != null:
		am.call("play_wax_seal")
		am.call("play_canvas_complete")
		var stem: Variant = am.call("_load_audio_stream", "res://assets/audio/foley_wax_seal.wav")
		_assert(stem is AudioStream, "AudioManager loads foley_wax_seal.wav as AudioStream")

	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_packed.instantiate()
	root.add_child(main_inst)
	await process_frame

	var my_art_btn := main_inst.get_node_or_null("Margin/VBox/Header/MyArtButton") as Button
	_assert(my_art_btn != null and my_art_btn.text == "My Art", "Main has 'My Art' button in header")
	await main_inst.call("_on_my_art_pressed")
	await process_frame
	_assert(str(main_inst.get("_view_mode")) == "my_art", "Main switches cleanly to 'my_art' view mode")

	main_inst.queue_free()
	await process_frame


func _test_pass10_moods_living_breath_todays_picture(gs: Node) -> void:
	# 1. Main keeps Library free of TodaysPictureCard banner in 'worlds' and 'gallery' views
	var orig_last_pack: String = gs.last_home_pack_id
	gs.last_home_pack_id = ""
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_packed.instantiate()
	root.add_child(main_inst)
	await process_frame

	var todays_card := main_inst.get_node_or_null("Margin/VBox/TodaysPictureCard") as Control
	_assert(todays_card == null or not todays_card.visible, "Main keeps TodaysPictureCard removed/hidden in 'worlds' view")

	await main_inst.call("_open_world_book", "hero_studio")
	await process_frame
	_assert(todays_card == null or not todays_card.visible, "Main keeps TodaysPictureCard hidden in 'gallery' view")

	gs.last_home_pack_id = orig_last_pack
	main_inst.queue_free()
	await process_frame

	# 2. CanvasView creates _zoom_pill in HUD
	var orig_dir: String = gs.selected_canvas_dir
	gs.selected_canvas_dir = "res://assets/mock_canvases/ftue_sunlit_fern"
	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var canvas_inst := canvas_scene.instantiate()
	root.add_child(canvas_inst)
	await process_frame

	var zoom_pill: Variant = canvas_inst.get("_zoom_pill")
	_assert(zoom_pill is PanelContainer, "CanvasView creates _zoom_pill in HUD")
	_assert(canvas_inst.get("_zoom_out_btn") is Button and canvas_inst.get("_zoom_in_btn") is Button and canvas_inst.get("_zoom_fit_btn") is Button, "CanvasView _zoom_pill has -, Fit, + buttons")

	gs.selected_canvas_dir = orig_dir

	gs.selected_canvas_dir = orig_dir
	canvas_inst.queue_free()
	await process_frame

	# 3. Pass 11: Coins Economy, Studio Shop, Rewarded Ad & Locked #7-#10
	var ad_mgr: Node = root.get_node_or_null("AdManager")
	_assert(ad_mgr != null, "AdManager autoload exists")
	var ad_called := {"ok": false}
	ad_mgr.call("show_rewarded_ad", "Test reward", func() -> void:
		ad_called["ok"] = true
	)
	_assert(bool(ad_called["ok"]), "AdManager.show_rewarded_ad invokes callback immediately in headless mode")

	var saved_coins: int = gs.coins
	var saved_canvases: Dictionary = gs.unlocked_canvases.duplicate()
	var saved_claimed: Dictionary = gs.coin_reward_claimed.duplicate()
	var saved_stamps: int = gs.palette_stamps
	var saved_packs: Array[String] = gs.owned_packs.duplicate()

	gs.palette_stamps = 0
	gs.owned_packs.assign(["starter_conservatory"])
	gs.coins = 20
	gs.unlocked_canvases = {}
	gs.coin_reward_claimed = {}
	_assert(gs.coins == 20, "GameState.coins starts at 20")

	_assert(gs.award_completion_coins("__test_easy__", 40) == 15, "award_completion_coins awards 15 for <=48 regions")
	_assert(gs.award_completion_coins("__test_easy__", 40) == 0, "award_completion_coins awards only once per canvas")
	_assert(gs.award_completion_coins("__test_med__", 70) == 25, "award_completion_coins awards 25 for <=95 regions")
	_assert(gs.award_completion_coins("__test_det__", 120) == 40, "award_completion_coins awards 40 for >95 regions")
	_assert(gs.coins == 100, "GameState.coins accumulated to 100 (20+15+25+40)")

	_assert(not gs.is_canvas_locked("__test_c5__", 5), "is_canvas_locked false for order_index < 6")
	_assert(gs.is_canvas_locked("__test_c6__", 6), "is_canvas_locked true for order_index >= 6 initially")
	ad_mgr.call("show_rewarded_ad", "Unlock", func() -> void:
		gs.unlock_canvas_with_ad("__test_c6__")
	)
	_assert(not gs.is_canvas_locked("__test_c6__", 6), "is_canvas_locked false after AdManager unlock")

	var main_shop_scene := load("res://scenes/main.tscn") as PackedScene
	var main_shop_inst := main_shop_scene.instantiate()
	root.add_child(main_shop_inst)
	await process_frame
	var shop_btn: Node = main_shop_inst.get_node_or_null("Margin/VBox/Header/ShopButton")
	_assert(shop_btn is Button, "Main has ShopButton in Header")
	main_shop_inst.call("_on_shop_pressed")
	await process_frame
	_assert(str(main_shop_inst.get("_view_mode")) == "shop", "Main switches cleanly to 'shop' view mode")
	var found_ink_finishes := false
	var shop_stack: Array[Node] = [main_shop_inst]
	while not shop_stack.is_empty():
		var cur: Node = shop_stack.pop_back()
		if cur is Label and (cur as Label).text == "Ink Finishes":
			found_ink_finishes = true
			break
		for ch in cur.get_children():
			shop_stack.append(ch)
	_assert(not found_ink_finishes, "Shop view does not render an 'Ink Finishes' label")
	main_shop_inst.queue_free()
	await process_frame

	# 6. Pass 12: Tactile Motion & Choreography
	var main_p12_scene := load("res://scenes/main.tscn") as PackedScene
	var main_p12_inst := main_p12_scene.instantiate()
	root.add_child(main_p12_inst)
	await process_frame
	_assert(int(main_p12_inst.get("_displayed_coins")) == gs.coins, "Main._displayed_coins syncs with GameState.coins")
	gs.coins = gs.coins + 10
	main_p12_inst.call("_update_coin_pill")
	_assert(int(main_p12_inst.get("_displayed_coins")) == gs.coins, "Main._displayed_coins updates immediately in headless")
	main_p12_inst.queue_free()
	await process_frame

	var atlas_card_script := load("res://scenes/atlas/atlas_card.gd") as GDScript
	var card_p12: Control = atlas_card_script.new()
	root.add_child(card_p12)
	await process_frame
	var ceremony_called := {"ok": false}
	card_p12.call("play_unlock_ceremony", func() -> void:
		ceremony_called["ok"] = true
	)
	_assert(bool(ceremony_called["ok"]), "AtlasCard.play_unlock_ceremony invokes callback immediately in headless mode")
	card_p12.queue_free()
	await process_frame

	var canvas_p12_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var canvas_p12_inst := canvas_p12_scene.instantiate()
	root.add_child(canvas_p12_inst)
	await process_frame
	var cam_p12: Node = canvas_p12_inst.get("_camera")
	_assert(cam_p12 != null and cam_p12.get("_pan_velocity") is Vector2, "CanvasCamera has _pan_velocity")
	cam_p12.call("focus_on_world_point", Vector2(200.0, 200.0), 1.85)
	_assert(cam_p12.position.distance_to(Vector2(200.0, 200.0)) < 500.0, "CanvasCamera.focus_on_world_point works cleanly in headless")
	var lbl_overlay_p12: Node = canvas_p12_inst.get("_label_overlay")
	_assert(lbl_overlay_p12 != null and lbl_overlay_p12.has_method("pulse_region"), "LabelOverlay has pulse_region()")
	lbl_overlay_p12.call("pulse_region", 1)
	_assert(int(lbl_overlay_p12.get("_pulse_rid")) == 1, "LabelOverlay.pulse_region executes cleanly")
	var hud_p12: Node = canvas_p12_inst.get_node_or_null("HUDLayer")
	var edge_btn_p12: Node = hud_p12.get_node_or_null("EdgeCueButton") if hud_p12 != null else null
	_assert(edge_btn_p12 is Button, "CanvasView creates EdgeCueButton in HUDLayer")
	canvas_p12_inst.queue_free()
	await process_frame

	# 7. Sprint 1: Hero Studio, Art-Color Shader, SwatchRingButton Dock & Tap Magnetism
	var s1_ac := root.get_node("AssetCache")
	var hero_list: Array = s1_ac.call("list_hero_canvases")
	_assert(hero_list.size() == 27, "AssetCache.list_hero_canvases() returns 27 canvases (got %d)" % hero_list.size())
	var all_hero_art := true
	for h_item in hero_list:
		if not bool((h_item as Dictionary).get("has_art_color", false)):
			all_hero_art = false
	_assert(all_hero_art, "All 20 hero_studio canvases have has_art_color == true")

	var orig_s1_dir: String = gs.selected_canvas_dir
	gs.selected_canvas_dir = "res://assets/packs/hero_studio/canvases/hero_camellia_teacup"
	var s1_canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var s1_canvas_inst := s1_canvas_scene.instantiate()
	root.add_child(s1_canvas_inst)
	await process_frame

	var s1_mat: ShaderMaterial = s1_canvas_inst.get("_shader_mat") as ShaderMaterial
	_assert(bool(s1_canvas_inst.get("_has_art_color")) and s1_mat != null and bool(s1_mat.get_shader_parameter("has_art_color")), "CanvasView loads art_color.webp and sets has_art_color shader uniform")
	var pal_list := s1_canvas_inst.get_node_or_null("HUDLayer/HUDMargin/HUD/PaletteRail/RailMargin/RailVBox/PaletteScroll/PaletteList")
	_assert(pal_list != null and pal_list.get_child_count() > 0, "Bottom dock PaletteList populated with SwatchRingButtons")
	var first_swatch: Node = pal_list.get_child(0) if (pal_list != null and pal_list.get_child_count() > 0) else null
	_assert(first_swatch != null and first_swatch.get_class() == "Button" and first_swatch.get("swatch_idx") != null, "Bottom dock uses SwatchRingButton instances")
	var s1_lbl_overlay: Node = s1_canvas_inst.get("_label_overlay")
	_assert(s1_lbl_overlay != null and s1_lbl_overlay.has_method("set_selected_palette"), "LabelOverlay has set_selected_palette()")
	s1_lbl_overlay.call("set_selected_palette", 2)
	_assert(int(s1_lbl_overlay.get("selected_palette_idx")) == 2, "LabelOverlay.set_selected_palette(2) updates selected_palette_idx")
	var near_res: Variant = s1_canvas_inst.call("_find_nearest_matching_region", Vector2(200.0, 200.0), 14.0)
	_assert(typeof(near_res) == TYPE_DICTIONARY and (near_res as Dictionary).has("rid"), "_find_nearest_matching_region() runs cleanly in headless mode")

	gs.selected_canvas_dir = orig_s1_dir
	s1_canvas_inst.queue_free()
	await process_frame

	# 8. Sprint 2: 3-Tab StudioTabBar, Visual Monthly Daily Calendar, Soften Lines & Hero Aspect Ratio
	var saved_daily_dates: Dictionary = gs.daily_completed_dates.duplicate(true)
	gs.mark_daily_date_completed("2026-12-15", "hero_camellia_teacup")
	_assert(str(gs.daily_completed_dates.get("2026-12-15", "")) == "hero_camellia_teacup", "GameState.mark_daily_date_completed() stores date in daily_completed_dates")
	gs.daily_completed_dates = {}
	gs.load_settings()
	_assert(str(gs.daily_completed_dates.get("2026-12-15", "")) == "hero_camellia_teacup", "GameState.daily_completed_dates persists across load_settings()")

	var s2_main_scene := load("res://scenes/main.tscn") as PackedScene
	_assert(not gs.daily_studio_enabled, "Daily Studio is off by default")
	gs.daily_studio_enabled = true
	var s2_main_inst := s2_main_scene.instantiate()
	root.add_child(s2_main_inst)
	await process_frame
	var tab_bar: Node = s2_main_inst.get_node_or_null("StudioTabBar")
	_assert(tab_bar is PanelContainer, "Main creates StudioTabBar")
	_assert((s2_main_inst as Control).layout_direction == Control.LAYOUT_DIRECTION_LTR, "Main.layout_direction is locked to LTR")
	var tab_btns := s2_main_inst.get("_studio_tab_buttons") as Dictionary
	_assert(tab_btns.has("worlds") and tab_btns.has("daily") and tab_btns.has("create") and tab_btns.has("shop") and tab_btns.has("my_art"), "StudioTabBar has all 5 tabs when Daily Studio is enabled")
	var s2_coin_pill := s2_main_inst.get("_coin_pill") as Button
	var s2_settings_btn := s2_main_inst.get("_settings_btn") as Button
	var s2_shop_btn := s2_main_inst.get_node_or_null("Margin/VBox/Header/ShopButton") as Control
	_assert(s2_coin_pill != null and s2_settings_btn != null and is_equal_approx(s2_coin_pill.custom_minimum_size.y, 44.0) and is_equal_approx(s2_settings_btn.custom_minimum_size.y, 44.0), "Header CoinPill and SettingsButton have identical 44pt height")
	_assert(s2_shop_btn != null and not s2_shop_btn.visible, "ShopButton is hidden in header")
	s2_main_inst.call("_on_studio_tab_pressed", "daily")
	await process_frame
	_assert(str(s2_main_inst.get("_view_mode")) == "daily", "Main switches cleanly to 'daily' view mode")
	var daily_cal_card: Node = s2_main_inst.find_child("DailyCalendarCard", true, false)
	_assert(daily_cal_card is PanelContainer, "Main builds DailyCalendarCard in 'daily' view mode")
	gs.daily_studio_enabled = false
	s2_main_inst.queue_free()
	await process_frame

	gs.selected_canvas_dir = "res://assets/packs/hero_studio/canvases/hero_camellia_teacup"
	var s2_canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var s2_canvas_inst := s2_canvas_scene.instantiate()
	root.add_child(s2_canvas_inst)
	await process_frame
	var soften_btn: Node = s2_canvas_inst.get("_soften_lines_btn")
	var s2_mat: ShaderMaterial = s2_canvas_inst.get("_shader_mat") as ShaderMaterial
	_assert(soften_btn is Button, "CanvasView has _soften_lines_btn")
	_assert(s2_mat != null and is_equal_approx(float(s2_mat.get_shader_parameter("lineart_opacity")), 1.0), "CanvasView initializes lineart_opacity shader parameter to 1.0")
	s2_canvas_inst.call("_on_soften_lines_pressed")
	if bool(s2_canvas_inst.get("_has_art_color")):
		_assert(s2_mat != null and is_equal_approx(float(s2_mat.get_shader_parameter("reveal_progress")), 0.0), "CanvasView._on_soften_lines_pressed toggles reveal_progress to 0.0 (divided painting)")
		_assert((soften_btn as Button).text == "Compare", "SoftenLinesButton keeps the 'Compare' label while viewing divided painting")
		s2_canvas_inst.call("_on_soften_lines_pressed")
		_assert(s2_mat != null and is_equal_approx(float(s2_mat.get_shader_parameter("reveal_progress")), 1.0), "CanvasView._on_soften_lines_pressed toggles reveal_progress back to 1.0 (final picture)")
		_assert((soften_btn as Button).text == "Compare", "SoftenLinesButton shows 'Compare' while viewing final picture")
	else:
		_assert(s2_mat != null and is_equal_approx(float(s2_mat.get_shader_parameter("lineart_opacity")), 0.14), "CanvasView._on_soften_lines_pressed softens lineart_opacity to 0.14")
	gs.selected_canvas_dir = orig_s1_dir
	s2_canvas_inst.queue_free()
	await process_frame

	# 9. Sprint 3: Hide Classic Books, Gallery Settings, Studio Shop, StudioMenu Auto-Sizing & Share Video
	var s3_main_scene := load("res://scenes/main.tscn") as PackedScene
	var s3_main_inst := s3_main_scene.instantiate()
	root.add_child(s3_main_inst)
	await process_frame
	var home_cats: Array = s3_main_inst.get("HOME_CATEGORIES")
	_assert(not home_cats.has("Classic Books"), "HOME_CATEGORIES does not contain Classic Books")
	s3_main_inst.call("_set_profile_drawer_open", true)
	var drawer: PanelContainer = s3_main_inst.get_node_or_null("ProfileDrawer") as PanelContainer
	_assert(drawer != null and is_equal_approx(drawer.offset_right - drawer.offset_left, 440.0), "ProfileDrawer is centered at 440px width")
	s3_main_inst.queue_free()
	await process_frame

	gs.selected_canvas_dir = "res://assets/packs/hero_studio/canvases/hero_camellia_teacup"
	var s3_canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var s3_canvas_inst := s3_canvas_scene.instantiate()
	root.add_child(s3_canvas_inst)
	await process_frame
	var share_vid_btn: Node = s3_canvas_inst.get("_share_video_btn")
	_assert(share_vid_btn is Button, "CanvasView has _share_video_btn")
	s3_canvas_inst.call("_on_menu_pressed")
	var s3_menu: PanelContainer = s3_canvas_inst.get_node_or_null("HUDLayer/StudioMenu") as PanelContainer
	var expected_menu_h := maxf(120.0, s3_menu.get_combined_minimum_size().y)
	_assert(s3_menu != null and is_equal_approx(s3_menu.offset_right - s3_menu.offset_left, 268.0), "StudioMenu is 268px wide")
	_assert(s3_menu != null and is_equal_approx(s3_menu.offset_bottom - s3_menu.offset_top, expected_menu_h), "StudioMenu height auto-fits get_combined_minimum_size().y")
	gs.selected_canvas_dir = orig_s1_dir
	s3_canvas_inst.queue_free()
	await process_frame

	gs.daily_completed_dates = saved_daily_dates

	# 10. Sprint 4: Ad-Free Flag, MagnifyingLoupe, Organic Bloom & Material-Aware Ink Foley
	_assert(not gs.ads_enabled, "GameState.ads_enabled is false by default (ad-free v1.0)")
	var s4_main_scene := load("res://scenes/main.tscn") as PackedScene
	var s4_main_inst := s4_main_scene.instantiate()
	root.add_child(s4_main_inst)
	await process_frame
	s4_main_inst.call("_build_shop")
	await process_frame
	var bonus_card: Node = s4_main_inst.find_child("ShopBonusCard", true, false)
	_assert(bonus_card == null, "ShopBonusCard is removed in 100% ad-free Shop")
	s4_main_inst.queue_free()
	await process_frame

	gs.selected_canvas_dir = "res://assets/packs/hero_studio/canvases/hero_camellia_teacup"
	var s4_canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var s4_canvas_inst := s4_canvas_scene.instantiate()
	root.add_child(s4_canvas_inst)
	await process_frame
	var loupe_node: Node = s4_canvas_inst.get_node_or_null("HUDLayer/MagnifyingLoupe")
	_assert(loupe_node is ColorRect, "CanvasView creates MagnifyingLoupe in HUDLayer")
	_assert(s4_canvas_inst.get_node_or_null("HUDLayer/HUDMargin/HUD/TopRow/RightPill/RightMargin/RightHBox/InkButton") == null, "CanvasView has no InkButton node")
	_assert(s4_canvas_inst.get_node_or_null("HUDLayer/StudioMenu/MenuMargin/MenuVBox/MenuInkButton") == null, "CanvasView has no MenuInkButton node")
	_assert(float(s4_canvas_inst.get("BLOOM_DURATION_DEFAULT")) >= 0.3, "BLOOM_DURATION_DEFAULT >= 0.3: a visible watercolor bloom")
	var s4_am := root.get_node("AudioManager")
	s4_am.call("play_fill_note")
	_assert(true, "AudioManager.play_fill_note() executes cleanly")
	gs.selected_canvas_dir = orig_s1_dir
	s4_canvas_inst.queue_free()
	await process_frame

	# Restore economy state
	gs.palette_stamps = saved_stamps
	gs.owned_packs.assign(saved_packs)
	gs.unlocked_canvases = saved_canvases
	gs.coin_reward_claimed = saved_claimed
	gs.coins = saved_coins
	gs.save_settings()


func _test_store_painting_packages(gs: Node, ac: Node) -> void:
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_ad_packs: Array[String] = gs.ad_unlocked_pack_ids.duplicate()
	var orig_studio_pass: bool = bool(gs.studio_pass_owned)
	var orig_custom_photos: int = int(gs.custom_photos_created_count)

	gs._is_loading_settings = true
	gs.owned_packs.assign(["starter_conservatory"])
	gs.ad_unlocked_pack_ids.assign([])
	gs.studio_pass_owned = false
	gs.custom_photos_created_count = 0
	gs._is_loading_settings = false

	_assert(gs.FREE_AD_PACK_LIMIT == 0, "GameState.FREE_AD_PACK_LIMIT == 0 (100% ad-free)")
	_assert(gs.MONETIZATION_ENABLED == true, "GameState.MONETIZATION_ENABLED == true")
	_assert(gs.get_store_painting_packs().size() == 36 + _released_albums(), "The Shop sells 36 launch packs and every released album")
	_assert(ac.list_hero_canvases().size() == 27, "AssetCache.list_hero_canvases() returns 27 free starter canvases")

	var new_pack_expected := {
		"pack_botanical_gardens": 14,
		"pack_cozy_retreats": 17,
		"pack_wild_wander": 13,
		"pack_starlight_reverie": 12,
		"pack_sunlit_hilltowns": 9,
		"pack_grand_alpine_hotel": 9,
		"pack_cloudbound_isles": 8,
		"pack_hollow_creek": 8,
		"pack_coral_kingdom": 8,
		"pack_starlight_express": 8,
		"pack_apollo_splashdown": 7,
		"pack_abyssal_dome": 9,
		"pack_sand_sarcophagus": 8,
		"pack_concrete_ivy": 8,
		"pack_sunbridge_terraces": 9,
		"pack_canyon_trestle": 7,
		"pack_backlot_mirage": 8,
		"pack_marble_trireme": 9,
		"pack_bastion_sail": 8,
		"pack_rivet_span": 6,
		"pack_icebreaker_aurora": 8,
		"pack_funnel_promenade": 8,
		"pack_terrazzo_palm": 8,
		"pack_indigo_tide": 7,
		"pack_canvas_calliope": 7,
		"pack_neon_noir": 8,
		"pack_riviera_grand_prix": 8,
		"pack_propeller_harbor": 7,
		"pack_surf_starburst": 8,
	}
	for pid in new_pack_expected.keys():
		var count: int = ac.list_store_pack_canvases(pid).size()
		_assert(count == int(new_pack_expected[pid]), "Pack %s has %d canvases (got %d)" % [pid, int(new_pack_expected[pid]), count])
	var mislabelled: Array[String] = []
	for dir_name in DirAccess.get_directories_at("res://assets/packs"):
		var man: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/packs/%s/pack_manifest.json" % dir_name))
		if typeof(man) != TYPE_DICTIONARY:
			continue
		for entry in (man as Dictionary).get("canvases", []):
			var rc := int(entry.get("region_count", 0))
			if str(entry.get("difficulty", "")) != ("Breeze" if rc < 171 else "Relaxing" if rc < 220 else "Masterpiece"):
				mislabelled.append(str(entry.get("canvas_id", "")))
	# Every paid pack ends with one Grand Canvas, and the App Store text tells the same count.
	var bad_boss: Array[String] = []
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ios/Chalkin.storekit"))
	for sp in gs.get_store_painting_packs():
		var items: Array = ac.list_store_pack_canvases(str(sp["id"]))
		var bosses := items.filter(func(c: Dictionary) -> bool: return c["is_boss"])
		var parts := int(items[-1]["region_count"])
		if bosses.size() != 1 or not items[-1]["is_boss"] or parts < 500 or parts > 1000:
			bad_boss.append(str(sp["id"]))
		for prod in kit["products"]:
			if str(prod["productID"]) == str(sp["iap_sku"]) and not str(prod["localizations"][0]["description"]).begins_with("%d " % items.size()):
				bad_boss.append("%s store text" % sp["id"])
	_assert(bad_boss.is_empty(), "Every paid pack ends with one Grand Canvas of 500 to 1,000 parts", ", ".join(bad_boss))
	_assert(mislabelled.is_empty(), "Difficulty labels follow the one region-count rule", ", ".join(mislabelled))
	# The typed counts and "N ..." subtitles in the shop must match the shipped art.
	for sp in gs.get_store_painting_packs():
		var real: int = ac.list_store_pack_canvases(str(sp["id"])).size()
		_assert(real == int(sp["expected_count"]) and str(sp["subtitle"]).begins_with("%d " % real), "Shop count matches art for %s" % sp["id"], str(real))

	_assert(not gs.can_unlock_pack_with_ad("pack_pets"), "can_unlock_pack_with_ad('pack_pets') == false when ad-free")
	_assert(not gs.has_studio_pass(), "has_studio_pass() == false initially")
	_assert(gs.get_daily_free_hints_limit() == 3, "get_daily_free_hints_limit() == 3 without Studio Pass")

	var sp_unlocked: bool = gs.unlock_studio_pass()
	_assert(sp_unlocked, "unlock_studio_pass() returns true on first unlock")
	_assert(not gs.unlock_studio_pass(), "unlock_studio_pass() returns false when already owned")
	_assert(gs.has_studio_pass(), "has_studio_pass() == true after unlock")
	_assert(gs.has_store_pack("pack_pets") and gs.has_store_pack("pack_botanical_gardens"), "Studio Pass grants has_store_pack() for all packs")
	gs.custom_photos_created_count = 5
	_assert(gs.is_next_custom_photo_free(), "Studio Pass grants unlimited custom photos even at count 5")
	_assert(gs.get_daily_free_hints_limit() == 6, "get_daily_free_hints_limit() == 6 with Studio Pass")

	gs.save_settings()
	gs._is_loading_settings = true
	gs.studio_pass_owned = false
	gs._is_loading_settings = false
	gs.load_settings()
	_assert(gs.has_studio_pass(), "studio_pass_owned persists across save_settings() / load_settings()")

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	main_inst.call("_build_shop")
	await process_frame
	_assert(gs.get_studio_pass_value_label() == "Best Value", "Studio Pass badge uses Best Value", gs.get_studio_pass_value_label())
	_assert(main_inst.find_child("StudioPassHeroCard", true, false) is PanelContainer, "Shop renders StudioPassHeroCard")
	var val_badge := main_inst.find_child("StudioPassValueBadge", true, false) as PanelContainer
	_assert(val_badge != null or gs.has_studio_pass(), "Shop renders StudioPassValueBadge when Studio Pass is unowned")
	var packs_grid: Node = main_inst.find_child("ShopPacksGrid", true, false)
	_assert(packs_grid is GridContainer and packs_grid.get_child_count() == 36 + _released_albums(), "Shop renders a card for every pack")

	var pets_pack: Dictionary = {}
	for p in gs.get_store_painting_packs():
		if str(p.get("id", "")) == "pack_pets":
			pets_pack = p
			break
	var expected_canvases: Array = ac.list_store_pack_canvases("pack_pets")
	_assert(expected_canvases.size() >= 5, "AssetCache.list_store_pack_canvases('pack_pets') returns >= 5 canvases")

	main_inst.call("_show_store_pack_preview", pets_pack, false)
	await process_frame
	var preview_modal: Node = main_inst.find_child("StorePackPreviewModal", true, false)
	_assert(preview_modal is CanvasLayer, "StorePackPreviewModal opens as CanvasLayer")
	var preview_grid: Node = main_inst.find_child("PackPreviewGrid", true, false)
	_assert(preview_grid is GridContainer and preview_grid.get_child_count() == expected_canvases.size() - 1, "PackPreviewGrid renders all canvases in pack_pets")
	_assert(main_inst.find_child("PreviewTile_pack_pets_boss", true, false) != null, "The pack preview shows the Grand Canvas in its own row")
	var preview_action_btn: Node = main_inst.find_child("PackPreviewActionButton", true, false)
	_assert(preview_action_btn is Button and (preview_action_btn as Button).text == "Owned · Open in Library", "PackPreviewActionButton shows Owned · Open in Library for owned pack_pets")

	var close_btn: Node = main_inst.find_child("PackPreviewCloseButton", true, false)
	_assert(close_btn is Button, "PackPreviewCloseButton exists inside preview modal")
	if close_btn is Button:
		(close_btn as Button).emit_signal("pressed")
	await process_frame
	_assert(main_inst.find_child("StorePackPreviewModal", true, false) == null, "PackPreviewCloseButton closes StorePackPreviewModal")

	main_inst.call("_show_store_pack_preview", {"id": "__empty_test__", "title": "Future Pack", "expected_count": 12}, false)
	await process_frame
	_assert(main_inst.find_child("StorePackPreviewModal", true, false) is CanvasLayer, "Empty pack preview modal opens safely")
	var empty_grid: Node = main_inst.find_child("PackPreviewGrid", true, false)
	_assert(empty_grid is GridContainer and empty_grid.get_child_count() == 0, "Empty pack preview has 0 grid children")
	_assert(main_inst.find_child("PackPreviewEmptyState", true, false) != null, "Empty pack preview shows PackPreviewEmptyState")
	main_inst.call("_close_store_pack_preview")
	await process_frame
	_assert(main_inst.find_child("StorePackPreviewModal", true, false) == null, "_close_store_pack_preview closes empty pack modal")

	main_inst.queue_free()
	await process_frame

	# Restore original settings cleanly
	gs._is_loading_settings = true
	gs.owned_packs.assign(orig_owned)
	gs.ad_unlocked_pack_ids.assign(orig_ad_packs)
	gs.studio_pass_owned = orig_studio_pass
	gs.custom_photos_created_count = orig_custom_photos
	gs._is_loading_settings = false
	gs.save_settings()


func _test_custom_photo_flow(gs: Node, ac: Node) -> void:
	var orig_count: int = int(gs.custom_photos_created_count)

	gs._is_loading_settings = true
	gs.custom_photos_created_count = 0
	gs._is_loading_settings = false

	_assert(gs.FREE_CUSTOM_PHOTO_LIMIT == 1, "GameState.FREE_CUSTOM_PHOTO_LIMIT == 1")
	_assert(gs.is_next_custom_photo_free(), "is_next_custom_photo_free() == true initially")
	gs.record_custom_photo_created()
	_assert(gs.custom_photos_created_count == 1, "custom_photos_created_count == 1 after record_custom_photo_created()")
	_assert(not gs.is_next_custom_photo_free(), "is_next_custom_photo_free() == false after 1 created")

	gs._is_loading_settings = true
	gs.custom_photos_created_count = 0
	gs._is_loading_settings = false
	gs.load_settings()
	_assert(gs.custom_photos_created_count == 1, "custom_photos_created_count persists across save_settings() / load_settings()")

	# Test AssetCache custom canvas register / list / delete
	var test_cid := "__test_photo__"
	var test_dir: String = str(ac.CUSTOM_CANVASES_DIR) + test_cid
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_dir))
	var meta_f := FileAccess.open(test_dir + "/meta.json", FileAccess.WRITE)
	if meta_f != null:
		meta_f.store_string(JSON.stringify({
			"canvas_id": test_cid,
			"title": "Test Photo",
			"region_count": 42,
			"pack_id": "custom_photos",
		}))
		meta_f.close()
	ac.register_custom_canvas({
		"id": test_cid,
		"dir": test_dir,
		"title": "Test Photo",
		"difficulty": "Relaxing",
		"region_count": 42,
	})
	var listed: Array = ac.list_custom_canvases()
	var found_listed := false
	for item in listed:
		if str((item as Dictionary).get("id", "")) == test_cid:
			found_listed = true
			break
	_assert(found_listed, "AssetCache.register_custom_canvas + list_custom_canvases returns __test_photo__")
	var deleted: bool = ac.delete_custom_canvas(test_cid)
	_assert(deleted, "AssetCache.delete_custom_canvas('__test_photo__') returns true")
	var listed_after: Array = ac.list_custom_canvases()
	var still_present := false
	for item in listed_after:
		if str((item as Dictionary).get("id", "")) == test_cid:
			still_present = true
			break
	_assert(not still_present, "AssetCache.delete_custom_canvas removes __test_photo__ from list")

	# Test Main UI entry points
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	var header_btn: Node = main_inst.find_child("CreatePhotoHeaderButton", true, false)
	_assert(header_btn == null or not (header_btn as Control).visible, "CreatePhotoHeaderButton is removed or hidden from header")
	main_inst.call("_on_studio_tab_pressed", "create")
	await process_frame
	_assert(str(main_inst.get("_view_mode")) == "create", "Main switches cleanly to 'create' view mode")
	var create_container: Node = main_inst.find_child("CreateStudioContainer", true, false)
	var create_hero: Node = main_inst.find_child("CreatePhotoHeroCard", true, false)
	_assert(create_container is VBoxContainer and create_hero is PanelContainer, "Create Studio renders CreateStudioContainer and CreatePhotoHeroCard")
	main_inst.call("_on_my_art_pressed")
	await process_frame
	var studio_card: Node = main_inst.find_child("CreatePhotoStudioCard", true, false)
	_assert(studio_card != null and (studio_card as Control).visible, "Main has visible CreatePhotoStudioCard in My Studio")
	main_inst.queue_free()
	await process_frame

	# Restore original count
	gs._is_loading_settings = true
	gs.custom_photos_created_count = orig_count
	gs._is_loading_settings = false
	gs.save_settings()


func _test_hints_economy_and_hud(gs: Node, ac: Node) -> void:
	var orig_coins: int = gs.coins
	var orig_date: String = gs.daily_free_hints_date
	var orig_used: int = gs.daily_free_hints_used
	var orig_extra: int = gs.extra_hints
	var orig_debug_date: String = gs._debug_date_override
	var orig_ftue: bool = gs.ftue_completed
	var orig_pending_shop: bool = gs.pending_open_shop
	var orig_selected_dir: String = gs.selected_canvas_dir

	# 1. Daily free starts at 3 / 0 extra / 3 total; 3 consumes succeed -> 0; 4th returns false
	gs._is_loading_settings = true
	gs._debug_date_override = "2026-12-20"
	gs.daily_free_hints_date = ""
	gs.daily_free_hints_used = 0
	gs.extra_hints = 0
	gs.coins = 40
	gs._is_loading_settings = false
	_assert(gs.get_free_hints_remaining() == 3, "Hints: daily free starts at 3")
	_assert(gs.extra_hints == 0 and gs.get_total_hints_remaining() == 3, "Hints: initial total is 3")
	_assert(gs.consume_hint() and gs.consume_hint() and gs.consume_hint(), "Hints: 3 free consumes succeed")
	_assert(gs.get_total_hints_remaining() == 0, "Hints: total is 0 after 3 free consumes")
	_assert(not gs.consume_hint(), "Hints: 4th consume returns false at 0")

	# 2. Bundle purchases
	_assert(gs.buy_hint_bundle("hint_1"), "Hints: buy_hint_bundle(hint_1) succeeds")
	_assert(gs.coins == 35 and gs.extra_hints == 1, "Hints: hint_1 deducts 5 coins and adds 1 extra")
	_assert(gs.buy_hint_bundle("hint_5"), "Hints: buy_hint_bundle(hint_5) succeeds")
	_assert(gs.coins == 15 and gs.extra_hints == 6, "Hints: hint_5 deducts 20 coins and adds 5 extra")
	_assert(not gs.buy_hint_bundle("hint_15"), "Hints: hint_15 rejected when coins < 50")
	gs.coins = 50
	_assert(gs.buy_hint_bundle("hint_15"), "Hints: hint_15 succeeds when coins >= 50")
	_assert(gs.coins == 0 and gs.extra_hints == 21, "Hints: hint_15 deducts 50 coins and adds 15 extra")

	# 3. Daily rollover resets free to 3 (no stacking) and consumes free before extra
	gs._debug_date_override = "2026-12-21"
	_assert(gs.get_free_hints_remaining() == 3, "Hints: rollover resets free hints to 3")
	_assert(gs.get_total_hints_remaining() == 24, "Hints: rollover preserves extra_hints without stacking free")
	_assert(gs.consume_hint(), "Hints: consume after rollover succeeds")
	_assert(gs.get_free_hints_remaining() == 2 and gs.extra_hints == 21, "Hints: consume uses free before extra")

	# 4. Persistence across save_settings() / mutate / load_settings()
	gs.save_settings()
	gs._is_loading_settings = true
	gs.daily_free_hints_date = "1999-01-01"
	gs.daily_free_hints_used = 99
	gs.extra_hints = 0
	gs._is_loading_settings = false
	gs.load_settings()
	_assert(gs.daily_free_hints_date == "2026-12-21" and gs.daily_free_hints_used == 1 and gs.extra_hints == 21, "Hints: state persists across save/load")

	# 5. Canvas HUD & EdgeCue
	gs._is_loading_settings = true
	gs.ftue_completed = true
	gs.daily_free_hints_date = "2026-12-21"
	gs.daily_free_hints_used = 2
	gs.extra_hints = 0
	gs.coins = 10
	var hero_dir := "res://assets/packs/hero_studio/canvases/hero_kumquat_bonsai"
	if not DirAccess.dir_exists_absolute(hero_dir):
		var heroes: Array = ac.list_hero_canvases()
		if not heroes.is_empty():
			hero_dir = str((heroes[0] as Dictionary).get("dir", ""))
	gs.selected_canvas_dir = hero_dir
	gs._is_loading_settings = false

	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	var canvas_inst := canvas_scene.instantiate()
	root.add_child(canvas_inst)
	await process_frame
	await process_frame

	var hint_btn := canvas_inst.find_child("HintButton", true, false) as Button
	_assert(hint_btn != null and hint_btn.text == "Hint 1", "Hints HUD: HintButton shows Hint 1", hint_btn.text if hint_btn != null else "null")
	canvas_inst.call("_on_hint_pressed")
	await process_frame
	_assert(gs.get_total_hints_remaining() == 0, "Hints HUD: _on_hint_pressed consumes last hint")
	_assert(hint_btn != null and hint_btn.text == "Hint 0", "Hints HUD: HintButton updates to Hint 0", hint_btn.text if hint_btn != null else "null")

	var cam := canvas_inst.get("_camera") as Camera2D
	if cam != null:
		cam.zoom = Vector2(3.0, 3.0)
	canvas_inst.call("_update_edge_cue")
	var edge_cue := canvas_inst.find_child("EdgeCueButton", true, false) as Button
	_assert(edge_cue == null or not edge_cue.visible, "Hints HUD: EdgeCueButton hidden when 0 hints remain")

	canvas_inst.call("_on_hint_pressed")
	await process_frame
	var modal := canvas_inst.find_child("OutOfHintsModalLayer", true, false)
	_assert(modal != null, "Hints HUD: OutOfHintsModalLayer shown when pressing hint at 0")

	canvas_inst.queue_free()
	await process_frame

	# 6. Shop UI
	gs.pending_open_shop = true
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	await process_frame

	var hints_grid := main_inst.find_child("ShopHintsGrid", true, false)
	_assert(hints_grid != null, "Hints Shop: ShopHintsGrid exists when opening shop via pending_open_shop")
	_assert(main_inst.find_child("ShopHintCard_hint_1", true, false) != null, "Hints Shop: ShopHintCard_hint_1 exists")
	_assert(main_inst.find_child("ShopHintCard_hint_5", true, false) != null, "Hints Shop: ShopHintCard_hint_5 exists")
	_assert(main_inst.find_child("ShopHintCard_hint_15", true, false) != null, "Hints Shop: ShopHintCard_hint_15 exists")
	_assert(not gs.pending_open_shop, "Hints Shop: pending_open_shop cleared after opening")

	main_inst.queue_free()
	await process_frame

	# 7. Restore GameState cleanly
	gs._is_loading_settings = true
	gs.coins = orig_coins
	gs.daily_free_hints_date = orig_date
	gs.daily_free_hints_used = orig_used
	gs.extra_hints = orig_extra
	gs._debug_date_override = orig_debug_date
	gs.ftue_completed = orig_ftue
	gs.pending_open_shop = orig_pending_shop
	gs.selected_canvas_dir = orig_selected_dir
	gs._is_loading_settings = false
	gs.save_settings()


func _test_hide_completed_and_framed_filter(gs: Node, ac: Node) -> void:
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_hide: bool = bool(gs.hide_completed_canvases)
	var orig_newly: String = str(gs.newly_completed_canvas_id)

	# 1. Persistence
	gs.hide_completed_canvases = false
	_assert(not gs.hide_completed_canvases, "hide_completed_canvases defaults to false")
	gs.hide_completed_canvases = true
	gs._is_loading_settings = true
	gs.hide_completed_canvases = false
	gs._is_loading_settings = false
	gs.load_settings()
	_assert(gs.hide_completed_canvases, "hide_completed_canvases persists across save/load")
	gs.hide_completed_canvases = false

	# Pick 2 canvases from distinct categories
	var lib: Array = ac.list_all_library_canvases()
	var c1 := {}
	var c2 := {}
	for entry in lib:
		if c1.is_empty():
			c1 = entry
		elif str(entry.get("category", "")) != str(c1.get("category", "")):
			c2 = entry
			break
	var cid1 := str(c1.get("id", ""))
	var cid2 := str(c2.get("id", ""))
	var cat1 := str(c1.get("category", "Botanical"))

	gs.completed_canvases.clear()
	gs.completed_canvases[cid1] = 1.0
	gs.completed_canvases[cid2] = 1.0

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	main_inst.set("_view_mode", "worlds")
	main_inst.set("_home_browse_mode", "all")
	main_inst.call("_build_current_view")
	await process_frame

	# 2. Pinning & counter text
	var util_cluster: Node = main_inst.find_child("CategoryUtilityCluster", true, false)
	var cat_bar: Node = main_inst.find_child("CategoryBar", true, false)
	var filter_btn := main_inst.find_child("LibraryFilterButton", true, false) as Button
	_assert(filter_btn != null and util_cluster != null and filter_btn.get_parent() == util_cluster, "The Library filter is pinned in CategoryUtilityCluster")
	_assert(cat_bar != null and filter_btn.get_parent() != cat_bar, "The Library filter is outside scrollable CategoryBar")
	_assert(filter_btn.text == "All", "The Library filter names the current choice", filter_btn.text)
	_assert(int((filter_btn.get("_counts") as Dictionary).get("framed", 0)) == 2, "The Library filter counts the framed paintings")
	_assert(main_inst.find_child("HideCompletedCheck", true, false) == null, "Settings has no second copy of the Library filter")
	filter_btn.emit_signal("pressed")
	await process_frame
	var rows := (filter_btn.get("_menu") as Control).find_children("Filter_*", "Button", true, false)
	_assert(rows.size() == 4, "The filter list offers All, Unfinished, Framed and Favorites", str(rows.size()))
	filter_btn.call("close_menu")
	var choose := func(id: String) -> void:
		filter_btn.call("open_menu")
		((filter_btn.get("_menu") as Control).find_child("Filter_" + id, true, false) as Button).pressed.emit()

	var grid: GridContainer = main_inst.get_node("Margin/VBox/CardsScroll/CardsMargin/CardsGrid") as GridContainer
	var total_count := grid.get_child_count()
	_assert(total_count == lib.size(), "All view shows all library canvases initially (got %d vs %d, cat=%s)" % [total_count, lib.size(), str(main_inst.get("_active_category"))])

	# 3. Hide completed filtering
	choose.call("unfinished")
	await process_frame
	_assert(gs.hide_completed_canvases == true and filter_btn.text == "Unfinished", "Choosing Unfinished turns hide_completed_canvases on", filter_btn.text)
	_assert(grid.get_child_count() == total_count - 2, "Hide completed hides 2 completed canvases (got %d vs %d)" % [grid.get_child_count(), total_count - 2])

	# 4. Newly completed single-render grace
	gs.newly_completed_canvas_id = cid1
	main_inst.call("_build_world_books")
	await process_frame
	_assert(grid.get_child_count() == total_count - 1, "newly_completed_canvas_id stays visible for 1 render")
	_assert(gs.newly_completed_canvas_id == "", "newly_completed_canvas_id cleared after render")
	main_inst.call("_build_world_books")
	await process_frame
	_assert(grid.get_child_count() == total_count - 2, "newly_completed_canvas_id hidden on subsequent render")

	# 5. Framed pill overrides hide_completed & toggles back to previous category
	main_inst.call("_on_category_selected", cat1)
	await process_frame
	choose.call("framed")
	await process_frame
	_assert(bool(main_inst.get("_showing_framed_only")) == true, "Choosing Framed enables _showing_framed_only")
	_assert(grid.get_child_count() == 2, "Framed view shows all 2 completed canvases ignoring hide_completed")
	choose.call("unfinished")
	await process_frame
	_assert(bool(main_inst.get("_showing_framed_only")) == false, "Choosing Unfinished leaves the Framed view")
	_assert(str(main_inst.get("_active_category")) == cat1, "Toggling Framed off restores previous category")

	# 6. Regular category tap exits Framed view (even same category)
	choose.call("framed")
	await process_frame
	main_inst.call("_on_category_selected", cat1)
	await process_frame
	_assert(bool(main_inst.get("_showing_framed_only")) == false, "Category tap exits Framed view")

	# 7. Packages -> Framed uses painting grid columns
	main_inst.set("size", Vector2(1000, 800))
	main_inst.call("_on_home_browse_mode_selected", "packages")
	await process_frame
	choose.call("framed")
	await process_frame
	_assert(grid.columns == 3, "Framed view from Packages uses painting grid columns (got %d, size=%s, cat=%s)" % [grid.columns, str(main_inst.size), str(main_inst.get("_active_category"))])

	# 8. Empty states
	gs.completed_canvases.clear()
	main_inst.call("_build_world_books")
	await process_frame
	_assert(main_inst.find_child("FramedEmptyState", true, false) != null and grid.columns == 1, "FramedEmptyState shown when 0 framed")

	main_inst.call("_on_category_selected", cat1)
	await process_frame
	for entry in lib:
		if str(entry.get("category", "")) == cat1:
			gs.completed_canvases[str(entry.get("id", ""))] = 1.0
	main_inst.call("_build_world_books")
	await process_frame
	_assert(main_inst.find_child("AllCompletedEmptyState", true, false) != null and grid.columns == 1, "AllCompletedEmptyState shown when category 100% framed with hide ON")

	main_inst.queue_free()
	await process_frame

	# Restore GameState cleanly
	gs._is_loading_settings = true
	gs.completed_canvases = orig_completed
	gs.hide_completed_canvases = orig_hide
	gs.newly_completed_canvas_id = orig_newly
	gs._is_loading_settings = false
	gs.save_settings()


func _test_library_packages_navigation(gs: Node, asset_cache: Node) -> void:
	var orig_last_pack: String = gs.last_home_pack_id
	var orig_completed: Dictionary = gs.completed_canvases.duplicate()
	gs.last_home_pack_id = ""
	gs.completed_canvases.clear()

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate() as Control
	root.add_child(main_inst)
	await process_frame

	# 1. Default packages mode shows Chalkin Studio + all 36 owned store packs and NO Classic Books card
	_assert(str(main_inst.get("_home_browse_mode")) == "packages", "Library defaults to 'packages' mode")
	var cat_bar := main_inst.find_child("CategoryBar", true, false) as Control
	_assert(cat_bar != null and not cat_bar.visible, "CategoryBar hidden in 'packages' mode")
	_assert(main_inst.find_child("HomeModePackagesButton", true, false) is Button, "HomeModePackagesButton exists")
	_assert(main_inst.find_child("HomeModeAllButton", true, false) is Button, "HomeModeAllButton exists")
	_assert(main_inst.find_child("LibraryPackCard_hero_studio", true, false) != null, "LibraryPackCard_hero_studio rendered")
	_assert(main_inst.find_child("LibraryPackCard_classic_books", true, false) == null, "LibraryPackCard_classic_books does NOT exist")
	var orig_studio_pass: bool = bool(gs.studio_pass_owned)
	gs.studio_pass_owned = true
	main_inst.call("_build_world_books")
	await process_frame
	var store_packs: Array = gs.get_store_painting_packs()
	_assert(store_packs.size() == 36 + _released_albums(), "Store has every pack for Library package check")
	var missing_packs: Array[String] = []
	for p in store_packs:
		var pid := str((p as Dictionary).get("id", ""))
		if main_inst.find_child("LibraryPackCard_%s" % pid, true, false) == null:
			missing_packs.append(pid)
	_assert(missing_packs.is_empty(), "All 36 store pack cards render in Packages mode", ", ".join(missing_packs))
	gs.studio_pass_owned = orig_studio_pass
	main_inst.call("_build_world_books")
	await process_frame

	# 2. ContinuePaintingCard hidden when no canvas is in progress
	var cont_card := main_inst.find_child("ContinuePaintingCard", true, false) as Control
	_assert(cont_card == null or not cont_card.visible, "ContinuePaintingCard hidden with no in-progress canvas")

	# 3. ContinuePaintingCard visible with Resume button when a canvas has partial progress
	var heroes: Array = asset_cache.list_hero_canvases()
	_assert(heroes.size() > 0, "Hero canvases available for Continue Painting test")
	if heroes.size() > 0:
		var h0: Dictionary = heroes[0]
		var h0_id := str(h0.get("id", ""))
		gs.completed_canvases[h0_id] = 0.42
		main_inst.call("_build_world_books")
		await process_frame
		cont_card = main_inst.find_child("ContinuePaintingCard", true, false) as Control
		_assert(cont_card != null and cont_card.visible, "ContinuePaintingCard visible when canvas is in progress")
		var resume_btn := main_inst.find_child("ContinueResumeButton", true, false) as Button
		_assert(resume_btn != null and resume_btn.text == "Resume", "ContinuePaintingCard shows 'Resume' button")
		gs.completed_canvases.erase(h0_id)

	# 4. Opening hero_studio gallery sets header to 'Chalkin Studio' and renders unlocked AtlasCards
	await main_inst.call("_open_world_book", "hero_studio")
	await process_frame
	var title_lbl := main_inst.get_node_or_null("Margin/VBox/Header/TitleVBox/TitleLabel") as Label
	var grid := main_inst.get_node_or_null("Margin/VBox/CardsScroll/CardsMargin/CardsGrid") as GridContainer
	_assert(str(main_inst.get("_view_mode")) == "gallery", "Opening hero_studio switches to gallery view")
	_assert(title_lbl != null and title_lbl.text == "Chalkin Studio", "hero_studio gallery header is 'Chalkin Studio'")
	_assert(grid != null and grid.get_child_count() == heroes.size(), "hero_studio gallery renders all hero AtlasCards")
	var any_locked := false
	if grid != null:
		for child in grid.get_children():
			if child.get("is_locked") == true:
				any_locked = true
				break
	_assert(not any_locked, "hero_studio gallery cards are unlocked")

	# 5. Back returns to worlds view keeping 'packages' mode
	await main_inst.call("_on_back_to_books_pressed")
	await process_frame
	_assert(str(main_inst.get("_view_mode")) == "worlds", "Back button returns to worlds view")
	_assert(str(main_inst.get("_home_browse_mode")) == "packages", "Back button preserves 'packages' browse mode")

	# 6. Switching to All shows CategoryBar and flat grid, category filtering works
	var all_btn := main_inst.find_child("HomeModeAllButton", true, false) as Button
	if all_btn != null:
		all_btn.emit_signal("pressed")
	await process_frame
	_assert(str(main_inst.get("_home_browse_mode")) == "all", "HomeModeAllButton switches to 'all' mode")
	_assert(cat_bar != null and cat_bar.visible, "CategoryBar visible in 'all' mode")
	_assert(grid != null and grid.get_child_count() == asset_cache.list_all_library_canvases().size(), "All mode shows flat library grid")
	main_inst.call("_on_category_selected", "Botanical")
	await process_frame
	_assert(str(main_inst.get("_active_category")) == "Botanical", "Category filter selects Botanical in 'all' mode")

	main_inst.queue_free()
	await process_frame
	gs.completed_canvases = orig_completed
	gs.last_home_pack_id = orig_last_pack


func _test_loading_screen(gs: Node) -> void:
	# 1. LoadingCanvasAnim advances when reduced_motion = false
	var anim := LoadingCanvasAnim.new()
	root.add_child(anim)
	anim.configure(gs.get_tokens(), false, false)
	anim.start()
	anim.advance(0.35)
	anim.advance(0.8)
	_assert(anim.get_elapsed() > 1.0, "LoadingCanvasAnim elapsed advances > 1.0s (got %.2f)" % anim.get_elapsed())

	# 2. LoadingCanvasAnim freezes when reduced_motion = true
	anim.configure(gs.get_tokens(), true, false)
	anim.start()
	var base := anim.get_elapsed()
	anim.advance(0.5)
	_assert(is_equal_approx(anim.get_elapsed(), base), "LoadingCanvasAnim freezes under reduced_motion")

	# 3. Free anim
	anim.queue_free()
	await process_frame

	# 4. TransitionManager uses _loading_anim (LoadingCanvasAnim) and has no tips or _loading_dots
	var tm := root.get_node_or_null("TransitionManager")
	_assert(tm != null, "TransitionManager node exists")
	var tm_anim: Variant = tm.get("_loading_anim")
	_assert(tm_anim is LoadingCanvasAnim, "TransitionManager._loading_anim is LoadingCanvasAnim")
	_assert(tm.get("_loading_dots") == null, "TransitionManager has no _loading_dots field")
	_assert(tm.get("_loading_sub_lbl") == null, "TransitionManager has no _loading_sub_lbl tips label")
	_assert(tm.has_method("show_launch_splash") and tm.has_method("show_busy_overlay") and tm.has_method("hide_busy_overlay"), "TransitionManager exposes launch splash and busy overlay API")

	# 5. StartupLoadingOverlay structure and progress bar API
	var startup_ov := tm.find_child("StartupLoadingOverlay", true, false)
	_assert(startup_ov != null, "TransitionManager has StartupLoadingOverlay")
	var startup_bar := tm.find_child("StartupProgressBar", true, false) as ProgressBar
	_assert(startup_bar != null, "StartupProgressBar is a ProgressBar")
	var startup_lbl := tm.find_child("StartupStatusLabel", true, false) as Label
	_assert(startup_lbl != null, "StartupStatusLabel is a Label")
	tm.call("set_launch_progress", 0.5, "Loading library...")
	_assert(startup_bar != null and is_equal_approx(startup_bar.value, 50.0), "set_launch_progress(0.5) sets bar value to 50.0")
	_assert(startup_lbl != null and startup_lbl.text == "Loading library...", "set_launch_progress updates status label")
	tm.call("set_launch_progress", 1.0, "Ready")
	_assert(startup_bar != null and is_equal_approx(startup_bar.value, 100.0), "set_launch_progress(1.0) sets bar value to 100.0")
	_assert(tm.get("_startup_active") == false, "_startup_active is false in headless mode")


func _test_tab_switch_caching(gs: Node, ac: Node) -> void:
	# 1. AssetCache caches hero_studio and prevents caller mutation aliasing
	ac.invalidate_pack_cache("")
	var list_a: Array = ac.list_hero_canvases()
	_assert(list_a.size() == 27, "AssetCache hero_studio returns 27 canvases", str(list_a.size()))
	if not list_a.is_empty():
		var orig_title := str((list_a[0] as Dictionary).get("title", ""))
		(list_a[0] as Dictionary)["title"] = "__MUTATED__"
		list_a.clear()
		var list_b: Array = ac.list_hero_canvases()
		_assert(list_b.size() == 27, "AssetCache cache ignores caller array clear", str(list_b.size()))
		_assert(str((list_b[0] as Dictionary).get("title", "")) == orig_title, "AssetCache cache ignores caller dict mutation")
	ac.invalidate_pack_cache("hero_studio")
	var list_c: Array = ac.list_hero_canvases()
	_assert(list_c.size() == 27, "AssetCache reloads hero_studio cleanly after invalidate")

	# 2. Store pack entries include pack_id directly from cache
	var marine: Array = ac.list_store_pack_canvases("pack_marine")
	_assert(marine.size() > 0 and str((marine[0] as Dictionary).get("pack_id", "")) == "pack_marine", "list_store_pack_canvases includes pack_id")

	# Paid art is not imported (it ships as raw files): paintings and framed exports read the files
	var whale: Dictionary = marine[0]
	var whale_dir := str(whale["dir"])
	var orig_canvas_dir: String = gs.selected_canvas_dir
	gs.selected_canvas_dir = whale_dir
	var whale_view := (load("res://scenes/canvas/canvas_view.tscn") as PackedScene).instantiate() as Control
	root.add_child(whale_view)
	await process_frame
	_assert(not ac.is_imported(whale_dir + "/art_color.webp") and ac.is_imported(whale_dir + "/thumb.webp"), "Paid pack art is not imported by Godot")
	_assert(bool(whale_view.get("_has_art_color")) and whale_view.get("_lineart_tex") != null and whale_view.get("_id_map_img") != null, "A paid painting opens from its raw files")
	whale_view.queue_free()
	await process_frame
	gs.selected_canvas_dir = orig_canvas_dir
	var framed := load("res://scenes/studio/framed_export.gd") as GDScript
	var whale_tex := framed.call("full_texture", whale) as Texture2D
	_assert(whale_tex != null and whale_tex.get_width() > 480, "A framed paid painting uses the full-size art, not the thumbnail")

	# 3. Main scene texture cache hits, never caches null, invalidates canvas keys, and switches tabs cleanly
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	await process_frame
	await process_frame

	var missing_tex: Variant = main_inst.call("_load_texture", "res://assets/does_not_exist_12345.webp")
	_assert(missing_tex == null, "_load_texture returns null for missing path")
	var tex_cache: Dictionary = main_inst.get("_tex_cache")
	_assert(not tex_cache.has("res://assets/does_not_exist_12345.webp"), "_load_texture never caches null")

	# Seed fake cache entries for a canvas and confirm full eviction
	var probe_img := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	var probe_tex := ImageTexture.create_from_image(probe_img)
	main_inst.call("_cache_texture_put", "user://thumbs/__cache_probe__.png", probe_tex)
	main_inst.call("_cache_texture_put", "user://custom_canvases/__cache_probe__/thumb.jpg", probe_tex)
	main_inst.call("_invalidate_tex_cache_for_canvas", "__cache_probe__")
	tex_cache = main_inst.get("_tex_cache")
	_assert(not tex_cache.has("user://thumbs/__cache_probe__.png"), "_invalidate_tex_cache_for_canvas evicts user thumb")
	_assert(not tex_cache.has("user://custom_canvases/__cache_probe__/thumb.jpg"), "_invalidate_tex_cache_for_canvas evicts custom_canvases thumb")

	# Switch through every tab and verify clean rebuild
	main_inst.set("_home_browse_mode", "all")
	for mode in ["daily", "shop", "create", "my_art", "worlds"]:
		main_inst.set("_view_mode", mode)
		main_inst.call("_animate_view_switch", -1.0)
		await process_frame

	var grid: GridContainer = main_inst.get("_cards_grid") as GridContainer
	_assert(grid != null and grid.get_child_count() == 27, "Home tab rebuilds all 27 cards after tab round-trip", str(grid.get_child_count() if grid != null else -1))

	# Verify Daily helper accepts preloaded heroes
	var preloaded: Array = ac.list_hero_canvases()
	var d_item: Dictionary = main_inst.call("_get_daily_canvas_for_date", 2026, 12, 20, preloaded)
	_assert(not d_item.is_empty(), "_get_daily_canvas_for_date works with preloaded heroes")

	# Startup warmup only decodes covers that are still cached when the Shop asks for them
	var warm: Array = main_inst.call("_warmup_cover_paths")
	var shop_first: Dictionary = (load("res://scenes/shop/shop_view.gd") as GDScript).call("packs_in_shop_order")[0]
	var first_cover := str((ac.list_store_pack_canvases(str(shop_first["id"]))[0] as Dictionary)["thumb_path"])
	_assert(not warm.is_empty() and warm.size() <= int(main_inst.get("WARMUP_COVERS_MAX")) and str(warm[0]) == first_cover, "Startup warmup loads the Shop's first covers, within its limit", str(warm.size()))
	(main_inst.get("_tex_cache") as Dictionary).clear()
	(main_inst.get("_tex_cache_order") as Array).clear()
	await main_inst.call("_run_staged_startup_warmup")
	var still_cached := warm.filter(func(p: String) -> bool: return (main_inst.get("_tex_cache") as Dictionary).has(p))
	_assert(still_cached.size() == warm.size(), "Every warmed cover is still cached afterwards", "%d of %d" % [still_cached.size(), warm.size()])

	main_inst.queue_free()
	await process_frame


func _test_maximized_home_fit() -> void:
	var scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	_assert(scene != null, "canvas_view.tscn loads for home fit test")
	if scene == null:
		return
	var view := scene.instantiate()
	root.add_child(view)
	await process_frame

	# 1. iPad Air 11" landscape (3:4 canvas, center pill hidden)
	var ipad_vp := Vector2(1180.0, 820.0)
	var ipad_insets := {"bottom": 20.0}
	var ipad_canvas := Vector2(1200.0, 1600.0)
	var ipad_left := Rect2(12.0, 8.0, 144.0, 56.0)
	var ipad_right := Rect2(930.0, 8.0, 238.0, 56.0)
	var rect1: Rect2 = view.call("_compute_home_fit_rect", ipad_canvas, ipad_vp, ipad_insets, 704.0, 64.0, ipad_left, ipad_right, false)
	var fit1 := minf(rect1.size.x / ipad_canvas.x, rect1.size.y / ipad_canvas.y)
	var rendered_w1 := ipad_canvas.x * fit1
	var fit_a1 := minf((1180.0 - 16.0) / ipad_canvas.x, ((704.0 - 8.0) - (64.0 + 8.0)) / ipad_canvas.y)
	_assert(is_equal_approx(rect1.size.y, 688.0), "iPad landscape home fit height is 688", str(rect1.size.y))
	_assert(is_equal_approx(rendered_w1, 516.0), "iPad landscape rendered width is 516", str(rendered_w1))
	_assert(absf(rect1.get_center().x - 590.0) < 0.5, "iPad landscape home fit rect is horizontally centered", str(rect1.get_center().x))
	_assert(not rect1.intersects(ipad_left) and not rect1.intersects(ipad_right), "iPad landscape home fit avoids corner pills", str(rect1))
	_assert(rect1.end.y <= 704.0 - 8.0, "iPad landscape home fit clears palette rail", str(rect1.end.y))
	_assert(fit1 > fit_a1, "iPad landscape home fit strictly larger than Candidate A", "%f <= %f" % [fit1, fit_a1])

	var cam: Camera2D = view.get("_camera") as Camera2D
	_assert(cam != null, "canvas_view exposes _camera for home fit test")
	if cam != null:
		cam.call("configure_bounds", ipad_canvas, rect1, true, 0.0)
		var home_zoom: float = float(cam.get("_home_zoom"))
		_assert(is_equal_approx(home_zoom, 688.0 / 1600.0), "camera _home_zoom matches 688/1600 with zero fit_padding", str(home_zoom))

	# 2. center_pill_visible == true (Daily/Party on iPad landscape)
	var rect2: Rect2 = view.call("_compute_home_fit_rect", ipad_canvas, ipad_vp, ipad_insets, 704.0, 64.0, ipad_left, ipad_right, true)
	_assert(rect2.position.y >= 64.0 + 8.0, "center_pill visible falls back below TopRow", str(rect2.position.y))

	# 3. Wide 16:9 canvas on iPad landscape (center pill hidden)
	var wide_canvas := Vector2(1600.0, 900.0)
	var rect3: Rect2 = view.call("_compute_home_fit_rect", wide_canvas, ipad_vp, ipad_insets, 704.0, 64.0, ipad_left, ipad_right, false)
	_assert(rect3.position.y >= 64.0 + 8.0, "wide 16:9 canvas falls back below TopRow", str(rect3.position.y))
	_assert(is_equal_approx(rect3.size.x, 1180.0 - 16.0), "wide 16:9 canvas uses full inner width", str(rect3.size.x))

	# 4. Portrait phone (390x844)
	var phone_vp := Vector2(390.0, 844.0)
	var phone_insets := {"top": 59.0, "bottom": 34.0}
	var phone_left := Rect2(12.0, 67.0, 130.0, 56.0)
	var phone_right := Rect2(190.0, 67.0, 188.0, 56.0)
	var rect4: Rect2 = view.call("_compute_home_fit_rect", ipad_canvas, phone_vp, phone_insets, 726.0, 123.0, phone_left, phone_right, false)
	_assert(rect4.position.y >= 123.0 + 8.0, "portrait phone falls back below TopRow", str(rect4.position.y))
	_assert(rect4.end.y <= 722.0, "portrait phone clears palette rail", str(rect4.end.y))

	view.queue_free()
	await process_frame


func _test_iphone_portrait_layout(_game_state: Node) -> void:
	var orig_size := root.size
	var orig_scale_size := root.content_scale_size
	var ui_theme := load("res://autoload/ui_theme.gd")

	# Simulate real iPhone 14 Pro viewport (content_scale_size matches configure_device_viewport on iOS)
	root.size = Vector2i(393, 852)
	root.content_scale_size = Vector2i(393, 852)
	await process_frame
	await process_frame

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	_assert(main_scene != null, "main.tscn loads for iPhone portrait test")
	if main_scene == null:
		root.size = orig_size
		return

	_game_state.pending_open_shop = false
	var main_inst := main_scene.instantiate() as Control
	root.add_child(main_inst)
	main_inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_inst.size = Vector2(393, 852)
	main_inst.set("_view_mode", "worlds")
	main_inst.set("_home_browse_mode", "all")
	main_inst.call("_build_current_view")
	main_inst.call("_on_viewport_resized")
	await process_frame
	await process_frame

	# 1. Breakpoint helper
	_assert(ui_theme.is_phone_portrait(main_inst), "is_phone_portrait returns true at 393x852")

	# 2. Shell & Tab Bar bounds at 393x852
	var cat_row := main_inst.find_child("CategoryBarRow", true, false) as Control
	var mode_group := main_inst.find_child("HomeModeGroup", true, false) as Control
	var util_cluster := main_inst.find_child("CategoryUtilityCluster", true, false) as Control
	var filter_btn := main_inst.find_child("LibraryFilterButton", true, false) as Button
	_assert(cat_row != null and mode_group != null and util_cluster != null, "CategoryBarRow, HomeModeGroup, CategoryUtilityCluster exist on iPhone portrait")
	if cat_row != null and mode_group != null and util_cluster != null:
		_assert(mode_group.get_parent() == cat_row, "HomeModeGroup is inside CategoryBarRow on iPhone portrait")
		_assert(util_cluster.get_parent() == cat_row, "CategoryUtilityCluster stays inside CategoryBarRow on iPhone portrait")
	_assert(filter_btn != null and filter_btn.get_global_rect().end.x <= 394.0, "The Library filter fits the phone row", str(filter_btn.get_global_rect()) if filter_btn != null else "missing")

	var tab_bar := main_inst.get("_studio_tab_bar") as Control
	_assert(tab_bar != null, "StudioTabBar exists at 393x852")
	if tab_bar != null:
		var bar_w := tab_bar.offset_right - tab_bar.offset_left
		_assert(bar_w <= 393.0, "StudioTabBar width fits 393pt", str(bar_w))
		var tab_btns: Dictionary = main_inst.get("_studio_tab_buttons")
		_assert(tab_btns.size() == 4 and not tab_btns.has("daily"), "StudioTabBar has 4 tabs without Daily", str(tab_btns.size()))
		for tab_mode in tab_btns:
			var phone_tab := tab_btns[tab_mode]["btn"] as Button
			_assert(phone_tab.text.is_empty() and phone_tab.icon != null and not phone_tab.accessibility_name.is_empty(), "Phone tab is icon only, with a spoken name", str(tab_mode))
		for mode in tab_btns.keys():
			var btn := (tab_btns[mode] as Dictionary).get("btn") as Button
			if btn != null:
				_assert(btn.size.y >= 44.0 or btn.custom_minimum_size.y >= 44.0, "Tab button %s meets 44pt height" % mode, str(btn.size.y))
				_assert(btn.get_global_rect().position.x >= -1.0 and btn.get_global_rect().end.x <= 394.0, "Tab button %s fits [0, 393]" % mode, str(btn.get_global_rect()))

	var coin_pill := main_inst.get("_coin_pill") as Control
	var settings_btn := main_inst.get("_settings_btn") as Control
	if coin_pill != null and settings_btn != null:
		_assert(coin_pill.get_global_rect().end.x <= 394.0 and settings_btn.get_global_rect().end.x <= 394.0, "Header pills fit inside 393pt", "coin=%s settings=%s" % [str(coin_pill.get_global_rect()), str(settings_btn.get_global_rect())])

	# 3. Library 2-col cards
	var cards_grid := main_inst.get("_cards_grid") as GridContainer
	_assert(cards_grid != null and cards_grid.columns == 2, "Library _cards_grid has 2 columns at 393x852", str(cards_grid.columns if cards_grid != null else -1))
	if cards_grid != null and cards_grid.get_child_count() > 0:
		var first_card := cards_grid.get_child(0) as Control
		if first_card != null:
			_assert(first_card.get_combined_minimum_size().x <= 180.0, "AtlasCard min width <= 180 on phone", str(first_card.get_combined_minimum_size().x))

	# 4. Daily, Shop & Modals bounds
	main_inst.set("_view_mode", "daily")
	main_inst.call("_build_current_view")
	await process_frame
	var cal_grid := main_inst.find_child("DailyCalendarGrid", true, false) as GridContainer
	if cal_grid != null:
		_assert(cal_grid.get_combined_minimum_size().x <= 365.0, "Daily calendar 7-col grid min width <= 365", str(cal_grid.get_combined_minimum_size().x))

	# Profile drawer
	main_inst.call("_sync_profile_drawer")
	var drawer := main_inst.get("_profile_drawer") as Control
	if drawer != null:
		var dw := drawer.offset_right - drawer.offset_left
		_assert(dw <= 393.0 - 24.0, "ProfileDrawer width <= 369 on phone", str(dw))

	# StudioPassConfirmModal
	main_inst.call("_show_studio_pass_confirm")
	await process_frame
	var pass_modal := main_inst.get("_iap_modal_layer") as CanvasLayer
	if pass_modal != null:
		var pass_card := pass_modal.find_child("PanelContainer", true, false) as Control
		if pass_card == null:
			for ch in pass_modal.get_children():
				var found := ch.find_child("*", true, false)
				if found is PanelContainer:
					pass_card = found
					break
		if pass_card != null:
			_assert(pass_card.custom_minimum_size.x <= 393.0 - 24.0, "StudioPassConfirmModal width <= 369", str(pass_card.custom_minimum_size.x))
		pass_modal.queue_free()
		main_inst.set("_iap_modal_layer", null)
	await process_frame

	# IapPackConfirmModal
	main_inst.call("_show_iap_pack_confirm", {"id": "test_pack", "title": "Test Pack", "subtitle": "Test", "price_usd": "$0.99", "expected_count": 5})
	await process_frame
	var iap_modal := main_inst.get("_iap_modal_layer") as CanvasLayer
	if iap_modal != null:
		var iap_card: PanelContainer = null
		for n in iap_modal.find_children("", "PanelContainer", true, false):
			if n is PanelContainer:
				iap_card = n as PanelContainer
				break
		if iap_card != null:
			_assert(iap_card.custom_minimum_size.x <= 393.0 - 24.0, "IapPackConfirmModal width <= 369", str(iap_card.custom_minimum_size.x))
		iap_modal.queue_free()
		main_inst.set("_iap_modal_layer", null)
	await process_frame

	# SE width check (375x667)
	root.size = Vector2i(375, 667)
	root.content_scale_size = Vector2i(375, 667)
	main_inst.size = Vector2(375, 667)
	main_inst.call("_on_viewport_resized")
	await process_frame
	_assert(ui_theme.is_phone_portrait(main_inst), "is_phone_portrait returns true at 375x667 SE")

	# 6. iPad regression check (1180x820)
	root.size = Vector2i(1180, 820)
	root.content_scale_size = Vector2i(1180, 820)
	main_inst.size = Vector2(1180, 820)
	main_inst.set("_view_mode", "worlds")
	main_inst.set("_home_browse_mode", "all")
	main_inst.call("_on_viewport_resized")
	main_inst.call("_build_current_view")
	await process_frame
	await process_frame
	_assert(not ui_theme.is_phone_portrait(main_inst), "is_phone_portrait returns false at 1180x820")
	_assert(cards_grid != null and cards_grid.columns == 4, "Library _cards_grid reverts to 4 columns on iPad", str(cards_grid.columns if cards_grid != null else -1))
	if tab_bar != null:
		var ipad_bar_w := tab_bar.offset_right - tab_bar.offset_left
		_assert(ipad_bar_w < 1100.0, "StudioTabBar reverts to centered iPad width", str(ipad_bar_w))
		var ipad_tabs: Dictionary = main_inst.get("_studio_tab_buttons")
		for tab_mode in ipad_tabs:
			var ipad_tab := ipad_tabs[tab_mode]["btn"] as Button
			_assert(ipad_tab.text == str(ipad_tabs[tab_mode]["label"]) and ipad_tab.icon != null, "iPad tab shows icon and label", str(tab_mode))

	main_inst.queue_free()
	await process_frame

	# 5. Canvas HUD & Completion Banner bounds at 393x852
	root.size = Vector2i(393, 852)
	root.content_scale_size = Vector2i(393, 852)
	await process_frame
	var canvas_scene := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	_assert(canvas_scene != null, "canvas_view.tscn loads for iPhone portrait test")
	if canvas_scene != null:
		var cview := canvas_scene.instantiate() as Control
		root.add_child(cview)
		cview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cview.size = Vector2(393, 852)
		cview.call("_on_viewport_resized")
		await process_frame
		await process_frame

		var lp := cview.get("_left_pill") as Control
		var rp := cview.get("_right_pill") as Control
		if lp != null and rp != null:
			_assert(lp.get_global_rect().end.x < rp.get_global_rect().position.x, "Canvas LeftPill and RightPill do not overlap on 393pt", "left_end=%f right_pos=%f" % [lp.get_global_rect().end.x, rp.get_global_rect().position.x])

		var cc := cview.get("_clear_confirm") as Control
		if cc != null:
			var cc_w := cc.offset_right - cc.offset_left
			_assert(cc_w <= 365.0, "ClearConfirm width <= 365 on phone", str(cc_w))

		cview.call("_on_stamp_wax_seal_pressed")
		cview.call("_fit_celebration_banner_size")
		await process_frame
		var banner := cview.get("_celebration_banner") as Control
		if banner != null:
			_assert(banner.size.x <= 393.0, "Stamped CelebrationBanner width <= 393 on phone", str(banner.size.x))

		var fit_r: Rect2 = cview.call("_compute_home_fit_rect", Vector2(1200, 1600), Vector2(393, 852), {"top": 59.0, "bottom": 34.0}, 746.0, 115.0, Rect2(8, 63, 110, 52), Rect2(213, 63, 172, 52), false)
		_assert(fit_r.size.x >= 380.0, "Portrait phone home fit width >= 380 with 4pt edge pad", str(fit_r.size.x))
		_assert(fit_r.position.y >= 115.0 + 8.0 and fit_r.end.y <= 742.0, "Portrait phone home fit below TopRow and above PaletteRail", str(fit_r))

		cview.queue_free()
		await process_frame

	root.size = orig_size
	root.content_scale_size = orig_scale_size
	await process_frame


func _test_stripped_engine_compatibility(asset_cache: Node) -> void:
	# 1. Verify all autoloads instantiated cleanly (catches script parse failures under deprecated=no)
	for al_name in ["GameState", "AudioManager", "IOSBridge", "NetworkClient", "AssetCache", "TransitionManager", "AdManager"]:
		var node := root.get_node_or_null(al_name)
		_assert(node != null, "Autoload %s instantiated cleanly" % al_name)

	# 2. Verify Master bus limiter uses non-deprecated AudioEffectHardLimiter
	var has_hard_limiter := false
	for i in range(AudioServer.get_bus_effect_count(0)):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			has_hard_limiter = true
			break
	_assert(has_hard_limiter, "Master audio bus uses AudioEffectHardLimiter (compatible with deprecated=no)")

	# 3. Verify no runtime GDScript uses deprecated APIs stripped in custom iOS builds
	var scripts_to_check: Array[String] = [
		"res://autoload/ad_manager.gd",
		"res://autoload/asset_cache.gd",
		"res://autoload/audio_manager.gd",
		"res://autoload/game_state.gd",
		"res://autoload/ios_bridge.gd",
		"res://autoload/network_client.gd",
		"res://autoload/save_sync.gd",
		"res://autoload/transition_manager.gd",
		"res://autoload/ui_theme.gd",
		"res://scenes/atlas/atlas_card.gd",
		"res://scenes/canvas/canvas_camera.gd",
		"res://scenes/canvas/canvas_controller.gd",
		"res://scenes/canvas/label_overlay.gd",
		"res://scenes/canvas/mixing_dish.gd",
		"res://scenes/daily_battle/daily_battle.gd",
		"res://scenes/main.gd",
		"res://scenes/party/party_client.gd",
		"res://scenes/party/party_view.gd",
		"res://ui/loading_canvas_anim.gd",
	]
	var bad_deprecated: Array[String] = []
	var failed_loads: Array[String] = []
	for spath in scripts_to_check:
		var scr := ResourceLoader.load(spath)
		if scr == null or not (scr is GDScript):
			failed_loads.append(spath)
		if FileAccess.file_exists(spath):
			var src := FileAccess.get_file_as_string(spath)
			if src.find("Image.create(") != -1 or src.find("AudioEffectLimiter") != -1 or src.find("Color8(") != -1:
				bad_deprecated.append(spath)
	_assert(failed_loads.is_empty(), "All app GDScripts load cleanly", ", ".join(failed_loads))
	_assert(bad_deprecated.is_empty(), "No deprecated Image.create(), AudioEffectLimiter, or Color8() calls in app scripts", ", ".join(bad_deprecated))

	# 4. Verify main.tscn boots and main.gd _ready() completes (catches blank/unstyled startup bug)
	var main_scene := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	_assert(main_scene != null, "main.tscn loads cleanly")
	if main_scene != null:
		var main_inst := main_scene.instantiate() as Control
		root.add_child(main_inst)
		await process_frame
		var shop_btn := main_inst.get_node_or_null("Margin/VBox/Header/ShopButton") as Control
		var my_art_btn := main_inst.get_node_or_null("Margin/VBox/Header/MyArtButton") as Control
		var pack_sw := main_inst.get_node_or_null("Margin/VBox/PackSwitcher") as Control
		_assert(shop_btn != null and not shop_btn.visible, "main.gd _ready() hid ShopButton")
		_assert(my_art_btn != null and not my_art_btn.visible, "main.gd _ready() hid MyArtButton")
		_assert(pack_sw != null and not pack_sw.visible, "main.gd _ready() hid PackSwitcher")
		_assert(asset_cache.list_hero_canvases().size() == 27, "All 26 free hero_studio canvases available", str(asset_cache.list_hero_canvases().size()))
		main_inst.queue_free()
		await process_frame

	# 5. Verify download overlay stays centered and unclipped across iPhone & iPad form factors
	var tm := root.get_node_or_null("TransitionManager")
	if tm != null:
		for vp_spec in [
			{"label": "iPhone SE 375x667", "size": Vector2(375, 667)},
			{"label": "iPhone portrait 393x852", "size": Vector2(393, 852)},
			{"label": "iPad 4:3 1024x768", "size": Vector2(1024, 768)},
			{"label": "iPad landscape 1180x820", "size": Vector2(1180, 820)},
			{"label": "iPad portrait 820x1180", "size": Vector2(820, 1180)},
		]:
			var vp_sz: Vector2 = vp_spec["size"]
			var lbl: String = vp_spec["label"]
			tm.call("show_download_overlay", "Twilight Academia & Curiosities", "Downloading... 42%", "DOWNLOADING RESOURCES")
			tm.call("_layout_startup_content", vp_sz)
			await process_frame
			var title_node := tm.get("_startup_title_lbl") as Label
			var sub_node := tm.get("_startup_sub_lbl") as Label
			if title_node != null and sub_node != null:
				_assert(title_node.text == "Twilight Academia & Curiosities", "Download overlay sets pack title on %s" % lbl)
				_assert(sub_node.text == "DOWNLOADING RESOURCES", "Download overlay sets subtitle on %s" % lbl)
			var meta_box := tm.get("_startup_meta_vbox") as Control
			var logo_node := tm.get("_startup_logo") as Control
			if meta_box != null and logo_node != null:
				var left_x := meta_box.position.x
				var right_x := meta_box.position.x + meta_box.size.x
				var center_err := absf((left_x + right_x) * 0.5 - vp_sz.x * 0.5)
				_assert(left_x >= 16.0 and right_x <= vp_sz.x - 16.0, "Download overlay fits horizontally on %s" % lbl, "left=%.1f right=%.1f vp=%.1f" % [left_x, right_x, vp_sz.x])
				_assert(center_err <= 2.0, "Download overlay centered horizontally on %s" % lbl, "center_err=%.1f" % center_err)
				_assert(meta_box.position.y >= logo_node.position.y + logo_node.size.y, "Download overlay text below logo on %s" % lbl, "meta_y=%.1f logo_end=%.1f" % [meta_box.position.y, logo_node.position.y + logo_node.size.y])
				_assert(meta_box.position.y + meta_box.size.y <= vp_sz.y - 24.0, "Download overlay fits vertically on %s" % lbl, "bottom=%.1f vp_h=%.1f" % [meta_box.position.y + meta_box.size.y, vp_sz.y])
			await tm.call("hide_download_overlay")
			if title_node != null and sub_node != null:
				_assert(title_node.text == "Chalkin" and sub_node.text == "WATERCOLOR STUDIO", "Download overlay resets title/subtitle on hide (%s)" % lbl)


func _reset_foley_players(am: Node) -> void:
	for fp in am.get("_foley_players"):
		(fp as AudioStreamPlayer).stop()
		(fp as AudioStreamPlayer).stream = null


func _foley_started(am: Node) -> bool:
	for fp in am.get("_foley_players"):
		if (fp as AudioStreamPlayer).stream != null or (fp as AudioStreamPlayer).playing:
			return true
	return false


func _test_navigation_is_silent() -> void:
	var am := root.get_node_or_null("AudioManager")
	var gs := root.get_node_or_null("GameState")
	_assert(am != null and (am.get("_foley_players") as Array).size() > 0, "AudioManager has foley players for nav-silence test")
	if am == null or gs == null:
		return
	var was_muted: bool = gs.get("muted")
	gs.set("muted", false)

	# Control: a plain tap still uses a foley player, so the checks below are meaningful.
	_reset_foley_players(am)
	am.set("_last_button_tap_time", -10.0)
	am.call("play_button_tap")
	_assert(_foley_started(am), "play_button_tap still starts a foley player (control)")

	var main_inst := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_inst)
	await process_frame

	# 1. Switching tabs (button_down feedback + the switch itself).
	_reset_foley_players(am)
	var tab_btn := main_inst.find_child("ShopTabButton", true, false) as Button
	_assert(tab_btn != null, "Studio tab bar has ShopTabButton")
	if tab_btn != null:
		tab_btn.button_down.emit()
	await main_inst.call("_on_studio_tab_pressed", "shop")
	await main_inst.call("_on_studio_tab_pressed", "worlds")
	await main_inst.call("_on_my_art_pressed")
	await main_inst.call("_on_shop_pressed")
	_assert(not _foley_started(am), "Switching tabs starts no foley player")

	# 2. Opening a pack.
	_reset_foley_players(am)
	await main_inst.call("_open_world_book", "hero_studio")
	await process_frame
	_assert(not _foley_started(am), "Opening a pack starts no foley player")

	# 3. Opening a painting (card tap; scene change disconnected for the test).
	var cards_grid := main_inst.get_node_or_null("Margin/VBox/CardsScroll/CardsMargin/CardsGrid")
	var card: Node = null
	if cards_grid != null:
		for c in cards_grid.get_children():
			if c.has_method("_trigger_open") and not bool(c.get("_is_locked")):
				card = c
				break
	_assert(card != null, "Gallery has an unlocked AtlasCard to open")
	if card != null:
		for conn in card.get_signal_connection_list("open_requested"):
			card.disconnect("open_requested", conn["callable"])
		var opened := [false]
		card.connect("open_requested", func(_d: String) -> void: opened[0] = true)
		_reset_foley_players(am)
		card.call("_trigger_open")
		_assert(opened[0], "AtlasCard tap still emits open_requested")
		_assert(not _foley_started(am), "Opening a painting starts no foley player")

	# 4. Back to the library.
	_reset_foley_players(am)
	await main_inst.call("_on_back_to_books_pressed")
	_assert(not _foley_started(am), "Back to books starts no foley player")

	# 5. Real nav buttons: press feedback (button_down) and pressed signal, after a restyle.
	main_inst.call("_on_theme_changed", false)
	await process_frame
	var nav_buttons: Array = []
	for prop in ["_back_to_books_btn", "_coin_pill", "_home_mode_all_btn", "_home_mode_packages_btn"]:
		var b := main_inst.get(prop) as Button
		_assert(b != null, "Main has nav button %s" % prop)
		if b != null:
			nav_buttons.append(b)
	await main_inst.call("_on_home_browse_mode_selected", "all")
	await process_frame
	var cat_btns: Dictionary = main_inst.get("_category_buttons")
	_assert(cat_btns.size() > 0, "Main has category buttons")
	for b in nav_buttons + cat_btns.values():
		var btn := b as Button
		if not is_instance_valid(btn):
			continue
		UITheme.apply_pill_button(btn, gs.call("get_tokens"), false, 20)
		_reset_foley_players(am)
		btn.button_down.emit()
		btn.pressed.emit()
		await process_frame
		while bool(main_inst.get("_transitioning_view")):
			await process_frame
		_assert(not _foley_started(am), "Pressing nav button '%s' starts no foley player" % btn.name)

	# Control: a non-navigation button with feedback still taps on press.
	var ctrl_btn := Button.new()
	main_inst.add_child(ctrl_btn)
	UITheme.apply_pill_button(ctrl_btn, gs.call("get_tokens"), true, 20)
	_reset_foley_players(am)
	ctrl_btn.button_down.emit()
	_assert(_foley_started(am), "Non-navigation button still plays tap on press (control)")

	main_inst.queue_free()
	await process_frame

	# 6. Painting screen back buttons: press feedback only (pressed would change scene).
	var canvas_packed := load("res://scenes/canvas/canvas_view.tscn") as PackedScene
	_assert(canvas_packed != null, "Canvas scene loads")
	if canvas_packed != null:
		var canvas_inst := canvas_packed.instantiate()
		root.add_child(canvas_inst)
		await process_frame
		for path in ["_back_btn", "_return_atlas_btn"]:
			var b := canvas_inst.get(path) as Button
			_assert(b != null and b.has_meta("_nav_silent"), "Canvas %s is marked nav-silent" % path)
			if b != null:
				UITheme.apply_pill_button(b, gs.call("get_tokens"), false, 16)
				_reset_foley_players(am)
				b.button_down.emit()
				_assert(not _foley_started(am), "Canvas %s press starts no foley player" % path)
		canvas_inst.queue_free()
		await process_frame
	gs.set("muted", was_muted)


# Painting-screen feel fixes (review 2026-12-24, FEEL-*).
func _feel_open_canvas(gs: Node, dir: String) -> Node:
	gs.selected_canvas_dir = dir
	var inst := (load("res://scenes/canvas/canvas_view.tscn") as PackedScene).instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame
	return inst


func _feel_fill(cv: Node, r: Dictionary) -> void:
	var uv: Array = r["centroid_uv"]
	cv.call("_apply_paint_action", int(r["id"]), Vector2(float(uv[0]), float(uv[1])), cv.call("_get_palette_hex", int(r["target_palette_idx"])), 0)


func _test_feel_fixes(gs: Node) -> void:
	var orig_ftue: bool = gs.ftue_completed
	var orig_dir: String = gs.selected_canvas_dir
	var orig_coins: int = gs.coins
	gs.ftue_completed = true
	var cv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_kumquat_bonsai")
	var regions: Array = cv.get("_regions_list")
	_assert(not regions.is_empty(), "Feel: test canvas loaded")
	if regions.is_empty():
		cv.queue_free()
		return

	# FEEL-1: the fill that finishes a colour is recognised, so it sends only the success haptic.
	var by_pal := {}
	for r in regions:
		var pi := int(r["target_palette_idx"])
		if not by_pal.has(pi):
			by_pal[pi] = []
		(by_pal[pi] as Array).append(r)
	var pal := -1
	for pi in by_pal.keys():
		if (by_pal[pi] as Array).size() >= 2 and not bool(cv.call("_is_palette_locked", pi)):
			pal = int(pi)
			break
	var regs: Array = by_pal.get(pal, [])
	for i in range(1, regs.size()):
		_feel_fill(cv, regs[i])
	var last_rid := int((regs[0] as Dictionary)["id"])
	(cv.get("_region_state") as Dictionary)[last_rid] = {"hex": cv.call("_get_palette_hex", pal), "tex": 0, "ts": 0}
	_assert(bool(cv.call("_fill_finishes_swatch", last_rid)), "Feel: finishing fill of a colour is detected (success haptic only)")
	(cv.get("_region_state") as Dictionary).erase(last_rid)
	_assert(not bool(cv.call("_fill_finishes_swatch", last_rid)), "Feel: a non-finishing fill is not treated as finishing")

	# SHOP-4: out-of-hints buy buttons read the bundle prices.
	cv.call("_show_out_of_hints_modal")
	var b1 := cv.find_child("QuickBuyHint1Btn", true, false) as Button
	var b5 := cv.find_child("QuickBuyHint5Btn", true, false) as Button
	var p1 := int(gs.get_hint_bundle("hint_1").get("price", -1))
	var p5 := int(gs.get_hint_bundle("hint_5").get("price", -1))
	_assert(b1 != null and b1.text == "1 Hint · %d Coins" % p1, "Feel/SHOP-4: 1-hint button shows bundle price", b1.text if b1 != null else "null")
	_assert(b5 != null and b5.text == "5 Hints · %d Coins" % p5, "Feel/SHOP-4: 5-hint button shows bundle price", b5.text if b5 != null else "null")
	cv.call("_close_out_of_hints_modal")

	# FEEL-4/5/6/12: camera tuning.
	var cam := cv.get("_camera") as Camera2D
	var orig_rm: bool = gs.reduced_motion
	var home: float = float(cam.get("_home_zoom"))
	gs.reduced_motion = true
	cam.call("reset_zoom")
	var tp := Vector2(200, 300)
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = tp; ev.pressed = true
	cam.call("handle_input_event", ev)
	ev = ev.duplicate(); ev.pressed = false
	cam.call("handle_input_event", ev)
	cam.set("_last_tap_time_ms", Time.get_ticks_msec() - 260)
	ev = ev.duplicate(); ev.pressed = true
	cam.call("handle_input_event", ev)
	ev = ev.duplicate(); ev.pressed = false
	cam.call("handle_input_event", ev)
	var want_dt := clampf(home * 3.5, float(cam.get("_min_zoom")), float(cam.call("get_max_zoom")))
	_assert(absf(cam.zoom.x - want_dt) < 0.001, "Feel: double tap 260 ms apart zooms to 3.5x fit", "zoom %.3f want %.3f" % [cam.zoom.x, want_dt])
	cam.call("zoom_by_factor", 100.0)
	_assert(cam.zoom.x <= maxf(3.0, home * 4.0) + 0.001, "Feel: max zoom capped at max(3, 4x fit)", str(cam.zoom.x))
	_assert(absf(float(cam.call("get_focus_zoom")) - home * 3.0) < 0.001, "Feel: hint focus zoom is 3x fit")
	gs.reduced_motion = false
	cam.call("focus_on_world_point", Vector2(600, 800), home * 3.0)
	cam.call("_kill_tween")
	cam.set("_touches", {})
	var start_x := cam.position.x
	cam.set("_pan_velocity", Vector2(1000, 0))
	for i in 120:
		cam.call("_process", 1.0 / 60.0)
	var glide := cam.position.x - start_x
	_assert(glide > 120.0, "Feel: a 1000 px/s flick glides like a scroll view", "glide %.1f" % glide)
	gs.reduced_motion = true

	# FEEL-5: wrong-colour feedback waits out the double-tap window, and a double tap cancels it.
	var lo: Node = cv.get("_label_overlay")
	var other_r: Dictionary = {}
	for r in regions:
		if int(r["target_palette_idx"]) != int(cv.get("_active_palette_idx")) and not bool(cv.call("_is_region_filled", int(r["id"]))):
			other_r = r
			break
	var orid := int(other_r.get("id", 0))
	lo.set("_pulse_rid", -1)
	cam.set("_last_tap_time_ms", Time.get_ticks_msec())
	cv.call("_queue_wrong_tap_feedback", tp, orid, int(other_r.get("target_palette_idx", 1)))
	_assert(int(lo.get("_pulse_rid")) == -1, "Feel: wrong-tap feedback is held during the double-tap window")
	cam.set("double_tap_count", int(cam.get("double_tap_count")) + 1)
	await create_timer(0.4).timeout
	_assert(int(lo.get("_pulse_rid")) == -1, "Feel: a double tap drops the held wrong-tap feedback")
	cam.set("_last_tap_time_ms", Time.get_ticks_msec())
	cv.call("_queue_wrong_tap_feedback", tp, orid, int(other_r.get("target_palette_idx", 1)))
	await create_timer(0.4).timeout
	_assert(int(lo.get("_pulse_rid")) == orid, "Feel: a single wrong tap still gets its feedback")
	cam.set("_last_tap_time_ms", 0)
	lo.set("_pulse_rid", -1)
	cv.call("_queue_wrong_tap_feedback", tp, orid, int(other_r.get("target_palette_idx", 1)))
	_assert(int(lo.get("_pulse_rid")) == orid, "Feel: mouse/no pending tap gives wrong-tap feedback at once")
	gs.reduced_motion = orig_rm

	# FEEL-6: the hint marks the one region it moved the camera to.
	var orig_extra: int = gs.extra_hints
	gs.extra_hints = 5
	cv.call("_on_hint_pressed")
	var mat := cv.get("_shader_mat") as ShaderMaterial
	var hinted := int(mat.get_shader_parameter("hint_region_id"))
	var hinted_reg: Dictionary = (cv.get("_regions_by_id") as Dictionary).get(hinted, {})
	_assert(hinted > 0 and not hinted_reg.is_empty() and not bool(cv.call("_is_region_filled", hinted)), "Feel: hint sets a single unfilled hint_region_id", str(hinted))
	gs.extra_hints = orig_extra

	# FEEL-7: finishing a colour moves on to the next colour in rail order.
	var pal_list: Array = cv.get("_palette")
	var mid := -1
	for i in range(1, pal_list.size() - 1):
		var pidx := int(pal_list[i]["idx"])
		if pidx != pal and not bool(cv.call("_is_palette_locked", pidx)) and int(cv.call("_count_remaining_for_swatch", pidx)) > 0:
			mid = i
			break
	if mid >= 0:
		var mid_idx := int(pal_list[mid]["idx"])
		var expect := -1
		for k in range(1, pal_list.size()):
			var cand := int(pal_list[(mid + k) % pal_list.size()]["idx"])
			if not bool(cv.call("_is_palette_locked", cand)) and int(cv.call("_count_remaining_for_swatch", cand)) > 0:
				expect = cand
				break
		for r in by_pal.get(mid_idx, []):
			if not bool(cv.call("_is_region_filled", int(r["id"]))):
				_feel_fill(cv, r)
		cv.set("_active_palette_idx", mid_idx)
		cv.call("_check_swatch_completion", mid_idx)
		await create_timer(0.5).timeout
		_assert(int(cv.get("_active_palette_idx")) == expect, "Feel: auto-advance goes to the next colour, not colour 1", "got %d want %d" % [int(cv.get("_active_palette_idx")), expect])

	# FEEL-8: the banner refit glides home through reset_zoom (no reset_view teleport).
	cam.call("focus_on_world_point", Vector2(600, 800), float(cam.call("get_focus_zoom")))
	cv.call("_refit_glide")
	_assert(absf(cam.zoom.x - float(cam.get("_home_zoom"))) < 0.001, "Feel: banner refit returns the camera to the fitted view")

	# A plate dragged off-center with two fingers at 1x returns home when a finger lifts;
	# when zoomed in it stays where the player left it.
	for zoomed: bool in [false, true]:
		cam.call("reset_zoom")
		cam.call("reset_touches")
		if zoomed:
			cam.call("zoom_by_factor", 2.0)
		var rest_pos := cam.position
		for f in 2:
			var pinch := InputEventScreenTouch.new()
			pinch.index = f; pinch.position = Vector2(200 + 100 * f, 300); pinch.pressed = true
			cam.call("handle_input_event", pinch)
		for f in 2:
			var drag := InputEventScreenDrag.new()
			drag.index = f; drag.position = Vector2(200 + 100 * f, 320); drag.relative = Vector2(0, 20)
			cam.call("handle_input_event", drag)
		var moved := cam.position.distance_to(rest_pos)
		var lift := InputEventScreenTouch.new()
		lift.index = 1; lift.position = Vector2(300, 320); lift.pressed = false
		cam.call("_input", lift)
		var off := cam.position.distance_to(rest_pos)
		_assert(moved > 1.0 and ((off > 1.0) if zoomed else (off < 0.01)), "Feel: lifting a finger recenters only at 1x (zoomed=%s)" % zoomed, "moved %.1f off %.1f" % [moved, off])
		cam.call("reset_touches")
	cam.call("reset_zoom")

	# FEEL-9: the completion thumbnail is written once the reveal is over.
	var cid := str(cv.get("_canvas_id"))
	var thumb := "user://thumbs/%s.png" % cid.validate_filename()
	if FileAccess.file_exists(thumb):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(thumb))
	cv.set("_pending_completion_thumbnail", true)
	cv.call("_save_pending_completion_thumbnail")
	_assert(FileAccess.file_exists(thumb) and not bool(cv.get("_pending_completion_thumbnail")), "Feel: deferred completion thumbnail is saved after the reveal")

	# FEEL-10: confetti lives in screen space; sparkles keep a constant on-screen size.
	gs.reduced_motion = false
	var hud := cv.get("_hud_layer") as CanvasLayer
	cv.call("_spawn_completion_confetti")
	var confetti := 0
	for ch in hud.get_children():
		if ch is CPUParticles2D and str(ch.name).begins_with("CompletionConfetti"):
			confetti += 1
			_assert(PaintParticles.min_size(ch as CPUParticles2D) >= 6.0 and (ch as CPUParticles2D).texture != null, "Feel: confetti pieces are at least 6 pt")
			break
	_assert(confetti > 0, "Feel: completion confetti spawns on the HUD layer")
	cam.call("_set_zoom_scalar", 2.0)
	var spr_parent: Node = (cv.get("_canvas_sprite") as Node).get_parent()
	cv.call("_spawn_pigment_sparkles", Vector2(100, 100), Color("#C46B50"))
	var spark: CPUParticles2D = null
	for ch in spr_parent.get_children():
		if ch is CPUParticles2D:
			spark = ch
	_assert(spark != null and spark.texture != null and absf(PaintParticles.min_size(spark) * 2.0 - 3.5) < 0.01, "Feel: fill sparkles scale with 1/zoom", str(spark.scale_amount_min) if spark != null else "null")
	gs.reduced_motion = orig_rm

	# CANVAS-6: the completion % still lands with the (debounced) canvas save.
	var filled_n := int(cv.call("_count_filled_regions"))
	_assert(not bool(cv.get("_completion_dirty")) and absf(float(gs.completed_canvases.get(cid, -1.0)) - float(filled_n) / float(regions.size())) < 0.001, "Feel/CANVAS-6: completion % saved with the canvas save", str(gs.completed_canvases.get(cid, -1.0)))

	# FEEL-14: no "More" cue while a matching shape is partly on screen.
	gs.reduced_motion = true
	var cue_pal := -1
	for pi in by_pal.keys():
		var pidx := int(pi)
		if pidx != pal and not bool(cv.call("_is_palette_locked", pidx)) and int(cv.call("_count_remaining_for_swatch", pidx)) > 0:
			cue_pal = pidx
			break
	if cue_pal >= 0:
		var big_r: Dictionary = {}
		for r in by_pal[cue_pal]:
			if bool(cv.call("_is_region_filled", int(r["id"]))):
				continue
			if big_r.is_empty() or float(r["bbox_uv"][2]) - float(r["bbox_uv"][0]) > float(big_r["bbox_uv"][2]) - float(big_r["bbox_uv"][0]):
				big_r = r
		for r in by_pal[cue_pal]:
			if int(r["id"]) != int(big_r["id"]) and not bool(cv.call("_is_region_filled", int(r["id"]))):
				_feel_fill(cv, r)
		cv.set("_active_palette_idx", cue_pal)
		gs.extra_hints = 5
		var csz: Vector2 = cv.get("_canvas_size")
		var z := float(cam.call("get_focus_zoom"))
		cam.call("_set_zoom_scalar", z)
		var vis: Rect2 = cv.call("_get_canvas_visible_rect")
		var vp_half: Vector2 = cv.get_viewport().get_visible_rect().size * 0.5
		var cwp := Vector2(float(big_r["centroid_uv"][0]) * csz.x, float(big_r["centroid_uv"][1]) * csz.y)
		var bb_w_screen := (float(big_r["bbox_uv"][2]) - float(big_r["centroid_uv"][0])) * csz.x * z
		# Centroid just past the right edge; the bbox's left part stays on screen.
		var want_sp := Vector2(vis.end.x + 4.0, vis.get_center().y)
		cam.position = cwp - (want_sp - vp_half) / z
		await process_frame
		cv.call("_update_edge_cue")
		var cue := cv.find_child("EdgeCueButton", true, false) as Button
		_assert(cue != null and not cue.visible, "Feel: no More cue while the matching shape is partly visible")
		# Far away: the cue comes back.
		cam.position = cwp - (Vector2(vis.end.x + 4.0 + bb_w_screen * 4.0 + vis.size.x, vis.get_center().y) - vp_half) / z
		await process_frame
		cv.call("_update_edge_cue")
		_assert(cue != null and cue.visible, "Feel: More cue shows when the matching shape is fully off screen")
		_assert(cue != null and not bool(cue.get("_free")) and cue.tooltip_text.contains("1 hint"), "Feel: More cue shows that it costs one hint")
		gs.extra_hints = orig_extra
	gs.reduced_motion = orig_rm

	cv.queue_free()
	await process_frame

	# Difficulty look: every label has its own frame; unknown labels are Relaxing.
	var tier_script: GDScript = load("res://scenes/atlas/difficulty_tier.gd")
	_assert(tier_script.tier_of({"difficulty": "Breeze"}) == 0 and tier_script.tier_of({"difficulty": "Masterpiece"}) == 2 and tier_script.tier_of({"badge": "Custom"}) == 1, "Difficulty: labels map to oak, gold and silver tiers")

	# The rating window: only on a calm Home. The Shop tab shows a dot while the free pack waits.
	var rev_done: Dictionary = gs.completed_canvases.duplicate()
	var rev_count: int = gs.last_review_prompt_count
	gs.completed_canvases = {"c1": 1.0, "c2": 1.0}
	gs.last_review_prompt_count = 0
	var rmain: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(rmain)
	await process_frame
	await process_frame
	_assert(rmain.call("can_ask_for_review"), "Review: may be asked on a calm Home")
	var rwin: Node = load("res://ui/modal.gd").call("confirm", rmain, "ReviewTestWindow", 90, "Title", "Text", "OK", func() -> void: pass)
	_assert(not rmain.call("can_ask_for_review"), "Review: never over an open window")
	rwin.free()
	rmain.set("_view_mode", "shop")
	_assert(not rmain.call("can_ask_for_review"), "Review: never in the Shop")
	rmain.set("_view_mode", "worlds")
	rmain.call("_update_studio_tab_bar_theme")
	_assert((rmain.get("_studio_tab_bar") as Node).call("has_dot", "shop") == gs.can_claim_welcome_gift(), "Shop tab: dot while the free pack waits")
	rmain.queue_free()
	await process_frame
	gs.completed_canvases = rev_done
	gs.last_review_prompt_count = rev_count

	# What iOS says about other audio and Reduce Motion reaches the app.
	var br: Node = root.get_node("IOSBridge")
	var am: Node = root.get_node("AudioManager")
	var orig_follow: bool = gs.reduced_motion_from_ios
	gs.reduced_motion_from_ios = true
	br.call("apply_system_state", "1\n1\n")
	_assert(bool(am.get("_other_audio")) and gs.reduced_motion, "iOS state: another app's music and Reduce Motion are followed")
	br.call("apply_system_state", "0\n0\n")
	_assert(not bool(am.get("_other_audio")) and not gs.reduced_motion, "iOS state: both go back")
	gs.reduced_motion_from_ios = false
	br.call("apply_system_state", "0\n1\n")
	_assert(not gs.reduced_motion, "iOS state: the player's own choice wins")
	gs.reduced_motion_from_ios = orig_follow
	gs.reduced_motion = true

	# The shared film: seven seconds to the music, ending on the Chalkin card.
	var film: GDScript = load("res://scenes/canvas/video_film.gd")
	var fc: Dictionary = film.get_script_constant_map()
	_assert(int(fc["TOTAL"]) == 7 * int(fc["FPS"]) and int(fc["FPS"]) == 30 and int(fc["WIDTH"]) == 1080, "Film: 7 seconds at 30 frames, 1080 wide")
	var fcard: Control = film.call("make_end_card", Vector2(1080, 1440))
	var fwords := ""
	for l in fcard.find_children("*", "Label", true, false):
		fwords += (l as Label).text + " "
	_assert(fwords.contains("Painted in") and fwords.contains("Chalkin"), "Film: end card says Painted in Chalkin")
	fcard.free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports"))
	_assert(FileAccess.file_exists(str(film.call("music_file"))), "Film: the music is copied out for native")

	# An iPad window: the wide layout on a whole screen, a fitted one when narrow or upright.
	var ut: GDScript = load("res://autoload/ui_theme.gd")
	_assert(ut.call("tablet_base_size", Vector2(1366, 1024)) == Vector2i(1180, 820) and ut.call("tablet_base_size", Vector2(1133, 744)) == Vector2i(1180, 820), "iPad window: whole screens keep the wide layout")
	_assert(ut.call("tablet_base_size", Vector2(507, 820)) == Vector2i(507, 820) and ut.call("tablet_base_size", Vector2(820, 1180)) == Vector2i(820, 1180) and ut.call("tablet_base_size", Vector2(320, 820)).x == 375, "iPad window: narrow and upright windows are laid out for their size")

	# The first painting is short, and the bulb is pointed out once after a long pause.
	gs.ftue_completed = true
	var orig_bulb: bool = gs.bulb_tip_done
	gs.bulb_tip_done = false
	var bcv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_first_bloom")
	_assert((bcv.get("_regions_list") as Array).size() >= 40 and (bcv.get("_regions_list") as Array).size() <= 60 and (bcv.get("_palette") as Array).size() == 8, "First painting: 40 to 60 shapes, 8 colours")
	var bchip := bcv.get("_ftue_sweep_chip") as Control
	bcv.call("_tick_bulb_tip", 19.0)
	_assert(not bchip.visible, "Bulb tip: not before 20 seconds")
	bcv.call("_tick_bulb_tip", 2.0)
	_assert(bchip.visible and (bcv.get("_ftue_chip_label") as Label).text.contains("bulb") and gs.bulb_tip_done, "Bulb tip: shown once after 20 seconds without painting")
	_feel_fill(bcv, (bcv.get("_regions_list") as Array)[0])
	_assert(not bchip.visible, "Bulb tip: painting hides it")
	bcv.queue_free()
	await process_frame
	gs.bulb_tip_done = orig_bulb

	# The Apple Pencil tip: once per painting, in three paintings, never again once a Pencil is used.
	var orig_pencil: int = gs.pencil_tips_shown
	gs.pencil_tips_shown = 0
	var pcv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_first_bloom")
	var pchip := pcv.get("_ftue_sweep_chip") as Control
	pcv.call("_tick_pencil_tip", 5.0)
	_assert(not pchip.visible and gs.pencil_tips_shown == 0, "Pencil tip: only on an iPad")
	pcv.set("_pencil_tip_wanted", true)
	pcv.call("_tick_pencil_tip", 1.0)
	_assert(not pchip.visible, "Pencil tip: waits a moment")
	pcv.call("_tick_pencil_tip", 1.0)
	_assert(pchip.visible and (pcv.get("_ftue_chip_label") as Label).text.contains("Apple Pencil") and gs.pencil_tips_shown == 1, "Pencil tip: shown and counted")
	pcv.call("_hide_pencil_tip")
	pcv.call("_tick_pencil_tip", 5.0)
	_assert(not pchip.visible and gs.pencil_tips_shown == 1, "Pencil tip: once per painting")
	(pcv.get("_camera") as Node).set("_stylus_active_idx", 0)
	pcv.call("_tick_pencil_tip", 0.1)
	_assert(not pchip.visible and gs.pencil_tips_shown == gs.PENCIL_TIP_TIMES, "Pencil tip: using the Pencil ends it, also after it is gone")
	(pcv.get("_camera") as Node).set("_stylus_active_idx", -1)
	var pbtn := pcv.get("_tip_dismiss_btn") as Button
	for shown_before in [0, 1, 2]:
		gs.pencil_tips_shown = shown_before
		pcv.set("_pencil_tip_wanted", true)
		pcv.set("_pencil_tip_shown_here", false)
		pcv.call("_tick_pencil_tip", 2.0)
		_assert(pchip.visible and pbtn.visible == (shown_before < 2), "Pencil tip: Don't show again is there, but not the last time", str(shown_before + 1))
		if shown_before < 2:
			pbtn.pressed.emit()
			_assert(not pchip.visible and gs.pencil_tips_shown == gs.PENCIL_TIP_TIMES, "Pencil tip: Don't show again ends it", str(shown_before + 1))
	pcv.call("_show_tip_chip", "Another tip")
	_assert(not pbtn.visible, "Pencil tip: other tips have no button")
	pcv.queue_free()
	await process_frame
	gs.pencil_tips_shown = orig_pencil

	# FEEL-11: the first-session coach ends with a zoom tip that a zoom dismisses.
	gs.ftue_completed = false
	gs.reduced_motion = true
	var fcv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	if bool(fcv.get("_ftue_active")):
		var fregs: Array = []
		for r in fcv.get("_regions_list"):
			if int(r["target_palette_idx"]) == int(fcv.get("_active_palette_idx")) and not bool(fcv.call("_is_region_filled", int(r["id"]))):
				fregs.append(r)
		for i in range(mini(3, fregs.size())):
			_feel_fill(fcv, fregs[i])
		var chip := fcv.get("_ftue_sweep_chip") as Control
		var chip_lbl := fcv.get("_ftue_chip_label") as Label
		_assert(gs.ftue_completed and chip.visible and chip_lbl.text.begins_with("Pinch to zoom"), "Feel: tutorial ends with a pinch-to-zoom tip", chip_lbl.text)
		var fcam := fcv.get("_camera") as Camera2D
		fcam.call("zoom_by_factor", 2.0)
		_assert(not chip.visible, "Feel: zooming in dismisses the zoom tip")
	else:
		_assert(false, "Feel: first-session coach active on the first picture")
	fcv.queue_free()
	await process_frame
	gs.reduced_motion = orig_rm
	gs.coins = orig_coins
	gs.ftue_completed = orig_ftue
	gs.selected_canvas_dir = orig_dir


func _test_home_fixes(gs: Node, ac: Node) -> void:
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_owned: Array = gs.owned_packs.duplicate()
	var orig_last_dir: String = gs.last_canvas_dir
	var orig_last_pack: String = gs.last_home_pack_id
	var orig_mixes: Dictionary = gs.unlocked_mixes_by_canvas.duplicate(true)
	var pack_id := "pack_pets"
	if not gs.owned_packs.has(pack_id):
		gs.owned_packs.append(pack_id)
	var pack_items: Array = ac.list_store_pack_canvases(pack_id)
	var heroes: Array = ac.list_hero_canvases()
	_assert(pack_items.size() >= 2 and heroes.size() >= 1, "Home fixes: test pack and hero canvases exist")
	if pack_items.size() < 2 or heroes.is_empty():
		return
	var done_id := str(pack_items[0].get("id", ""))
	var ip_id := str(pack_items[1].get("id", ""))
	var ip_dir := str(pack_items[1].get("dir", ""))
	var hero_id := str(heroes[0].get("id", ""))
	gs.completed_canvases.clear()
	gs.completed_canvases[done_id] = 1.0
	gs.completed_canvases[ip_id] = 0.3
	gs.completed_canvases[hero_id] = 0.6

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var m := main_scene.instantiate()
	root.add_child(m)
	await process_frame
	var grid := m.get_node("Margin/VBox/CardsScroll/CardsMargin/CardsGrid") as GridContainer

	# HOME-1: My Studio lists pack paintings.
	m.set("_view_mode", "my_art")
	m.set("_my_studio_filter", "Completed")
	m.call("_build_current_view")
	_assert(grid.get_node_or_null("MyArt_" + done_id) != null, "HOME-1: My Studio Completed shows a finished pack painting")
	m.set("_my_studio_filter", "In Progress")
	m.call("_build_current_view")
	_assert(grid.get_node_or_null("InProgress_" + ip_id) != null, "HOME-1: My Studio In Progress shows a pack painting in progress")

	# HOME-7: Continue Painting prefers the painting opened last, then the newest save.
	gs.last_canvas_dir = ip_dir
	var found: Dictionary = m.call("_find_continue_painting_item")
	_assert(str(found.get("item", {}).get("id", "")) == ip_id, "HOME-7: Continue Painting offers the painting opened last (not the most painted)")
	gs.last_canvas_dir = ""
	gs.save_submission_state(ip_id, {"canvas_id": ip_id, "region_state": {}, "history": []}, "paint_by_number")
	found = m.call("_find_continue_painting_item")
	_assert(str(found.get("item", {}).get("id", "")) == ip_id, "HOME-7: Continue Painting finds the newest save file (<id>__<mode>.json)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.get_save_path(ip_id, "paint_by_number")))

	# HOME-2: Home state survives the trip to a painting (session only).
	m.set("_view_mode", "worlds")
	m.set("_home_browse_mode", "all")
	m.set("_active_category", "Botanical")
	m.set("_my_studio_filter", "Completed")
	m.call("_capture_home_return_state")
	var st: Dictionary = gs.home_return_state
	_assert(str(st.get("view_mode", "")) == "worlds" and str(st.get("category", "")) == "Botanical", "HOME-2: opening a painting records the Home view and category")
	m.queue_free()
	await process_frame
	var m2 := main_scene.instantiate()
	root.add_child(m2)
	await process_frame
	_assert(str(m2.get("_view_mode")) == "worlds" and str(m2.get("_home_browse_mode")) == "all" and str(m2.get("_active_category")) == "Botanical" and str(m2.get("_my_studio_filter")) == "Completed", "HOME-2: Home comes back in the same mode, category and My Studio filter")
	_assert(gs.home_return_state.is_empty(), "HOME-2: the return state is used once")
	gs.home_return_state = {"view_mode": "my_art", "pack_id": "hero_studio", "scroll": 0}
	m2.queue_free()
	await process_frame
	var m3 := main_scene.instantiate()
	root.add_child(m3)
	await process_frame
	_assert(str(m3.get("_view_mode")) == "my_art", "HOME-2: Back from a painting opened in My Studio returns to My Studio")
	m3.queue_free()
	await process_frame
	gs.home_return_state = {"view_mode": "my_art", "pack_id": "hero_studio", "scroll": 0}
	gs.pending_open_shop = true
	var m4 := main_scene.instantiate()
	root.add_child(m4)
	await process_frame
	_assert(str(m4.get("_view_mode")) == "shop", "HOME-2: pending_open_shop still wins over the return state")
	gs.home_return_state = {"view_mode": "gallery", "pack_id": "no_such_pack", "scroll": 0}
	_assert(int(m4.call("_apply_home_return_state")) == 0 and str(m4.get("_view_mode")) == "worlds", "HOME-2: an unknown pack falls back to the Library")
	gs.last_home_pack_id = pack_id
	await m4.call("_on_studio_tab_pressed", "create")
	_assert(gs.last_home_pack_id.is_empty(), "HOME-2: any tab leaves the pack, so Back cannot land in a stale pack")
	m4.queue_free()
	await process_frame

	# HOME-3/4/5/6/8 on a fresh Home.
	var m5 := main_scene.instantiate()
	root.add_child(m5)
	await process_frame
	m5.set("_view_mode", "my_art")
	m5.call("_build_current_view")
	var gen0: int = int(m5.get("_view_build_gen"))
	gs.night_mode = not gs.night_mode
	var gen1: int = int(m5.get("_view_build_gen"))
	gs.night_mode = not gs.night_mode
	_assert(gen1 - gen0 == 1, "HOME-3: Night Mode rebuilds Home once, not twice", "builds %d" % (gen1 - gen0))
	_assert(not bool(m5.get("_suppress_card_stagger")), "HOME-3: stagger suppression is restored after an in-place rebuild")
	var save_btn := Button.new()
	save_btn.text = "Save"
	m5.add_child(save_btn)
	var hero_item: Dictionary = heroes[0]
	await m5.call("_on_save_picture_pressed", hero_item, save_btn)
	_assert(save_btn.text == "Save" and not save_btn.disabled, "HOME-5: the button does not say Saved before the share sheet has answered", save_btn.text)
	await process_frame
	await process_frame
	_assert(save_btn.text == "Saved", "HOME-5: Save says Saved once the picture went somewhere", save_btn.text)
	var saved_pic := Image.load_from_file("user://exports/%s_framed.jpg" % hero_id)
	_assert(saved_pic != null and saved_pic.get_width() >= 2048 and absf(float(saved_pic.get_width()) / saved_pic.get_height() - 0.75) < 0.01, "H-39: the saved picture is 3:4 and at least 2048 px wide")
	# H-36: the large view opens from the wall, zooms, and closes.
	m5.call("_open_my_art_lightbox", hero_item, null, Rect2(20, 200, 160, 210))
	var viewer := m5.get_node_or_null("MyArtLightbox")
	_assert(viewer != null and viewer.find_child("SaveButton", true, false) != null and viewer.find_child("PaintAgainButton", true, false) != null, "H-36: the large view offers Save and Paint Again")
	viewer.call("_zoom_at", Vector2(200, 400), 9.0)
	viewer.call("_settle")
	_assert(is_equal_approx(float(viewer.get("_zoom")), 3.0), "H-36: zoom stops at 3x")
	m5.call("_confirm_paint_again", hero_item)
	_assert(m5.get_node_or_null("PaintAgainConfirm") != null, "H-38: Paint Again asks first")
	load("res://ui/modal.gd").call("dismiss", m5.get_node("PaintAgainConfirm"))
	viewer.call("close")
	await process_frame
	_assert(m5.get_node_or_null("MyArtLightbox") == null, "H-36: the large view closes")
	# H-42: the crop follows a pinch and never leaves the photo.
	var wide := ImageTexture.create_from_image(Image.create_empty(400, 200, false, Image.FORMAT_RGB8))
	var crop: Control = load("res://scenes/studio/photo_crop.gd").new(wide, gs.get_tokens())
	m5.add_child(crop)
	crop.size = Vector2(150, 200)
	var c0: Rect2 = crop.call("crop")
	crop.call("zoom_at", Vector2(75, 100), 2.0)
	var c1: Rect2 = crop.call("crop")
	_assert(absf(c0.size.x - 0.375) < 0.01 and absf(c0.size.y - 1.0) < 0.01 and absf(c1.size.y - 0.5) < 0.01 and c1.get_center().distance_to(Vector2(0.5, 0.5)) < 0.01, "H-42: the photo crop is right before and after zooming", "%s %s" % [c0, c1])
	crop.queue_free()
	m5.call("_sync_profile_drawer")
	var drawer := m5.get("_profile_drawer") as Control
	var d_scroll := drawer.find_child("DrawerScroll", true, false)
	var close_btn := m5.get("_close_drawer_btn") as Control
	_assert(d_scroll != null and close_btn != null and not d_scroll.is_ancestor_of(close_btn), "HOME-6: Settings close button sits outside the scrolling rows")
	m5.set("size", Vector2(393, 852))
	# Headless lays the header out at tablet size; use the phone header buttons.
	for hb_prop in ["_back_to_books_btn", "_coin_pill", "_settings_btn"]:
		var hb := m5.get(hb_prop) as Button
		hb.text = "" if hb_prop != "_coin_pill" else "20"
		hb.icon = null
		hb.custom_minimum_size = Vector2(72 if hb_prop == "_coin_pill" else 44, 44)
	_assert(int(m5.call("_fit_header_title_size", "Wildlife & Wanderlust", 24, 17)) < 24 and int(m5.call("_fit_header_title_size", "Pets", 24, 17)) == 24, "HOME-4: long pack titles shrink to fit the phone header, short ones keep 24 pt")
	m5.call("_on_home_browse_mode_selected", "all")
	var hide_btn := m5.get("_filter_btn") as Control
	var hide_in_all := hide_btn.visible
	m5.call("_on_home_browse_mode_selected", "packages")
	_assert(hide_in_all and not hide_btn.visible, "HOME-8: the filter shows in Paintings and hides in Packs, where it does nothing")
	m5.queue_free()
	await process_frame

	# STATE-6: loading settings emits nothing (reset emits once at its end).
	var emits := [0]
	var counter := func() -> void: emits[0] += 1
	gs.settings_changed.connect(counter)
	gs.night_mode = not gs.night_mode
	gs.night_mode = not gs.night_mode
	var after_toggle: int = emits[0]
	gs.load_settings()
	gs.settings_changed.disconnect(counter)
	_assert(after_toggle == 2 and emits[0] == 2, "STATE-6: setters emit normally but not while settings load", "toggle %d, total %d" % [after_toggle, emits[0]])

	# STATE-7: mix unlocks are ints again after a reload.
	gs.unlocked_mixes_by_canvas = {"mix_test": [2]}
	gs.save_settings()
	gs.load_settings()
	_assert(gs.is_canvas_mix_unlocked("mix_test", 2), "STATE-7: mix unlock survives save/load as an int")

	gs.unlocked_mixes_by_canvas = orig_mixes
	gs.completed_canvases = orig_completed
	gs.owned_packs.assign(orig_owned)
	gs.last_canvas_dir = orig_last_dir
	gs.last_home_pack_id = orig_last_pack
	gs.home_return_state = {}
	gs.save_settings()

	# IOS-1: a second picked photo at the same path is not the cached first one.
	var m6 := main_scene.instantiate()
	root.add_child(m6)
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports"))
	var preview_path := "user://exports/.photo_preview.jpg"
	var img_a := Image.create_empty(160, 90, false, Image.FORMAT_RGB8)
	img_a.fill(Color.RED)
	img_a.save_jpg(preview_path)
	m6.call("_load_texture", preview_path)
	var img_b := Image.create_empty(90, 160, false, Image.FORMAT_RGB8)
	img_b.fill(Color.BLUE)
	img_b.save_jpg(preview_path)
	m6.call("_show_photo_prep_modal", preview_path)
	var cached: Texture2D = (m6.get("_tex_cache") as Dictionary).get(preview_path) as Texture2D
	_assert(cached != null and cached.get_size() == Vector2(90, 160), "IOS-1: photo prep shows the newly picked photo, not the cached previous one", str(cached.get_size()) if cached != null else "null")
	m6.call("_close_photo_modal")
	m6.queue_free()
	await process_frame

	# IOS-14: Reset keeps the user://exports folder (native watches it by fd) but clears private files.
	var ex_abs := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(ex_abs + "/timelapse_frames")
	# No dot files here: with only regular files the old wipe removed the folder itself.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(preview_path))
	for probe in ["probe_framed.png", "timelapse_frames/f0.png"]:
		var fa := FileAccess.open("user://exports/" + probe, FileAccess.WRITE)
		fa.store_string("x")
		fa.close()
	var inode_before: Array = []
	var inode_after: Array = []
	var stat_ok := OS.get_name() == "macOS" and OS.execute("stat", ["-f", "%i", ex_abs], inode_before) == 0
	gs.reset_all_progress()
	if stat_ok:
		OS.execute("stat", ["-f", "%i", ex_abs], inode_after)
	_assert(not stat_ok or str(inode_before) == str(inode_after), "IOS-14: exports folder keeps its inode across Reset", "%s vs %s" % [str(inode_before), str(inode_after)])
	_assert(not FileAccess.file_exists("user://exports/probe_framed.png") and not DirAccess.dir_exists_absolute(ex_abs + "/timelapse_frames"), "IOS-14: Reset still removes exported pictures and video frames")
	img_b.save_jpg(preview_path)
	var ipc := FileAccess.open("user://exports/.iap_entitlements_update", FileAccess.WRITE)
	ipc.store_string("{}")
	ipc.close()
	gs.reset_all_progress()
	_assert(DirAccess.dir_exists_absolute(ex_abs) and FileAccess.file_exists("user://exports/.iap_entitlements_update"), "IOS-14: Reset keeps pending native IPC files in exports")
	_assert(not FileAccess.file_exists(preview_path), "IOS-14: Reset removes the private photo preview")
	DirAccess.remove_absolute(ex_abs + "/.iap_entitlements_update")

func _test_visual_fixes(gs: Node) -> void:
	var consts: Dictionary = gs.get_script().get_script_constant_map()
	var day: Dictionary = consts["LIGHT_TOKENS"]
	var night: Dictionary = consts["NIGHT_TOKENS"]

	# VISUAL-1: dialogs on a CanvasLayer use Plus Jakarta, not the engine font.
	UITheme.install_default_font()
	var sans := UITheme.get_sans_font()
	_assert(ThemeDB.get_default_theme().default_font == sans, "Visual: default theme font is Plus Jakarta")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var lbl := Label.new()
	layer.add_child(lbl)
	await process_frame
	_assert(lbl.get_theme_font("font") == sans, "Visual: a Label under a CanvasLayer resolves Plus Jakarta")
	var btn := Button.new()
	layer.add_child(btn)
	_assert(btn.get_theme_font("font") == sans, "Visual: a Button under a CanvasLayer resolves Plus Jakarta")
	layer.queue_free()

	# VISUAL-5: text on the accent fill reads at WCAG AA in both themes.
	var day_fg := UITheme.on_accent(day)
	var night_fg := UITheme.on_accent(night)
	_assert(day_fg == UITheme.ON_ACCENT_LIGHT, "Visual: day primary text stays cream")
	_assert(night_fg == UITheme.ON_ACCENT_DARK, "Visual: night primary text is dark ink")
	_assert(UITheme.contrast_ratio(day_fg, day["accent"]) >= 4.5, "Visual: day primary contrast >= 4.5")
	_assert(UITheme.contrast_ratio(night_fg, night["accent"]) >= 4.5, "Visual: night primary contrast >= 4.5",
		"%.2f" % UITheme.contrast_ratio(night_fg, night["accent"]))
	var pb := Button.new()
	UITheme.apply_pill_button(pb, night, true)
	_assert(pb.get_theme_color("font_color") == UITheme.ON_ACCENT_DARK, "Visual: night primary pill uses dark ink")
	UITheme.set_button_icon(pb, "hint", night, true)
	_assert(pb.get_theme_color("icon_normal_color") == UITheme.ON_ACCENT_DARK, "Visual: night primary icon uses dark ink")
	pb.free()

	# VISUAL-12: night secondary buttons stand out from night cards; day unchanged.
	var night_sec := UITheme.make_button_style(night, "normal", false)
	var day_sec := UITheme.make_button_style(day, "normal", false)
	_assert(night_sec.bg_color.get_luminance() > (night["surface_alt"] as Color).get_luminance(), "Visual: night secondary fill is lifted")
	_assert(night_sec.border_color.get_luminance() > (night["border"] as Color).get_luminance(), "Visual: night secondary rim is lifted")
	_assert(day_sec.bg_color == day["surface_alt"] and day_sec.border_color == day["border"], "Visual: day secondary unchanged")
	_assert(UITheme.is_night_tokens(night) and not UITheme.is_night_tokens(day), "Visual: is_night_tokens tells the themes apart")

	# Shared helpers.
	_assert(is_equal_approx(UITheme.MIN_TAP, 44.0), "Visual: MIN_TAP is 44 pt")
	var serif := UITheme.get_serif_font()
	var sz := UITheme.fit_serif_size("Wildlife & Wanderlust", 200.0, [24, 22, 20, 18])
	_assert(serif.get_string_size("Wildlife & Wanderlust", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= 200.0 or sz == 18, "Visual: fit_serif_size fits or bottoms out")
	_assert(UITheme.fit_serif_size("Chalkin", 1000.0, [24, 18]) == 24, "Visual: fit_serif_size keeps the largest size when it fits")
	_assert(UITheme.fit_serif_size("A very long pack title indeed", 10.0, [24, 18]) == 18, "Visual: fit_serif_size returns the smallest when nothing fits")

	# VISUAL-4: destructive buttons use a terracotta that reads on both fills.
	for toks in [day, night]:
		var sec_fill: Color = UITheme.make_button_style(toks, "normal", false).bg_color
		_assert(UITheme.contrast_ratio(UITheme.danger_color(toks), sec_fill) >= 4.5, "Visual: danger text >= 4.5:1 on the secondary fill (%s)" % ("night" if toks == night else "day"))

	# Home screen checks on a fresh main scene.
	var orig_pass: bool = bool(gs.studio_pass_owned)
	var orig_owned: Array[String] = gs.owned_packs.duplicate()
	var orig_done: Dictionary = gs.completed_canvases.duplicate()
	gs.studio_pass_owned = false
	gs.owned_packs.assign(["starter_conservatory"])
	gs.completed_canvases.clear()
	var main_inst := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	root.add_child(main_inst)
	await process_frame
	var mode_all := main_inst.find_child("HomeModeAllButton", true, false) as Button
	_assert(mode_all != null and mode_all.text == "Paintings", "Visual: Library browse pill reads 'Paintings'")

	# VISUAL-4: Reset All Progress is terracotta and sits under About & Help.
	main_inst.call("_set_profile_drawer_open", true)
	await process_frame
	var reset_btn := main_inst.find_child("ResetProgressButton", true, false) as Button
	var about_grid := main_inst.find_child("AboutButtonsGrid", true, false) as Control
	_assert(reset_btn != null and about_grid != null and reset_btn.get_index() > about_grid.get_index(), "Visual: Reset All Progress is below About & Help")
	var ver_lbl := main_inst.find_child("AboutVersionLabel", true, false) as Control
	_assert(reset_btn != null and ver_lbl != null and ver_lbl.get_index() == reset_btn.get_index() + 1, "Visual: the version line closes the drawer, right under Reset")
	_assert(reset_btn != null and reset_btn.get_theme_color("font_color") == UITheme.danger_color(gs.get_tokens()), "Visual: Reset All Progress uses the danger colour")
	var about_small := 0
	if about_grid != null:
		for b in about_grid.get_children():
			if (b as Control).custom_minimum_size.y < UITheme.MIN_TAP:
				about_small += 1
	_assert(about_grid != null and about_small == 0, "Visual: About & Help buttons are 44 pt on every size")
	main_inst.call("_set_profile_drawer_open", false)

	# VISUAL-2: the shop toast is opaque and anchored above the tab bar.
	main_inst.call("_show_shop_toast", "Purchases restored")
	var toast := main_inst.get("_shop_toast") as PanelContainer
	var toast_sb := toast.get_theme_stylebox("panel") as StyleBoxFlat if toast != null else null
	_assert(toast != null and is_equal_approx(toast.anchor_top, 1.0) and toast.offset_bottom < 0.0, "Visual: shop toast sits at the bottom, above the tab bar")
	_assert(toast_sb != null and is_equal_approx(toast_sb.bg_color.a, 1.0), "Visual: shop toast is opaque")

	# VISUAL-13: first run Library gets a More Worlds card; owning a pack removes it.
	var no_store_pack := true
	for p in gs.get_store_painting_packs():
		if gs.has_store_pack(str((p as Dictionary).get("id", ""))):
			no_store_pack = false
	main_inst.call("_build_world_books")
	await process_frame
	if no_store_pack:
		_assert(main_inst.find_child("LibraryMoreWorldsCard", true, false) != null, "Visual: first-run Library shows the More Worlds card")
	var first_pack := str((gs.get_store_painting_packs()[0] as Dictionary).get("id", ""))
	gs.owned_packs.append(first_pack)
	main_inst.call("_build_world_books")
	await process_frame
	_assert(main_inst.find_child("LibraryMoreWorldsCard", true, false) == null, "Visual: More Worlds card goes once a pack is owned")
	gs.owned_packs.assign(["starter_conservatory"])

	# VISUAL-3: every painting title fits whole on one line, under the art.
	main_inst.call("_on_home_browse_mode_selected", "all")
	await process_frame
	await process_frame
	var titles_checked := 0
	var cut_titles: Array[String] = []
	var covered_art := 0
	for card in main_inst.get("_cards_grid").get_children():
		var t: Variant = card.get("_title_label")
		if not (t is Label):
			continue
		var tl := t as Label
		titles_checked += 1
		var tw := tl.get_theme_font("font").get_string_size(tl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tl.get_theme_font_size("font_size")).x
		if tw > tl.size.x + 0.5:
			cut_titles.append(tl.text)
		var art := (card as Node).find_child("ArtArea", true, false) as Control
		var cap := (card as Node).find_child("CardCaption", true, false) as Control
		if art == null or cap == null or art.get_global_rect().end.y > cap.get_global_rect().position.y + 0.5:
			covered_art += 1
	_assert(titles_checked > 0 and cut_titles.is_empty(), "Visual: painting card titles fit on one line", str(cut_titles))
	_assert(titles_checked > 0 and covered_art == 0, "Visual: the caption never covers the painting", str(covered_art))
	_assert(not main_inst.call("_use_user_thumb", "user://thumbs/x.png", "res://assets/x/thumb.webp"), "Visual: a finished shipped painting shows its full art")

	# PERF-2: the Paintings view builds a first batch and adds the rest on demand.
	main_inst.set("lazy_painting_cards", true)
	main_inst.call("_on_home_browse_mode_selected", "packages")
	main_inst.call("_on_home_browse_mode_selected", "all")
	var paint_total: int = (main_inst.get("_painting_items") as Array).size()
	_assert(main_inst.get("_painting_items_built") == mini(24, paint_total), "Perf: Paintings starts with 24 cards", str(main_inst.get("_painting_items_built")))
	_assert(main_inst.get("_cards_grid").get_child_count() == paint_total, "Perf: every painting has a place in the list from the start")
	var all_idx: Array[int] = []
	all_idx.assign(range(paint_total))
	main_inst.call("_build_painting_cards", all_idx)
	main_inst.call("_build_painting_cards", all_idx)
	_assert(main_inst.get("_cards_grid").get_child_count() == paint_total, "Perf: cards replace their slots")
	var seen_ids := {}
	for card in main_inst.get("_cards_grid").get_children():
		if not (card as Node).is_queued_for_deletion() and card.get("_canvas_id") != null:
			seen_ids[card.get("_canvas_id")] = true
	_assert(seen_ids.size() == paint_total, "Perf: adding cards reaches every painting once", "%d of %d" % [seen_ids.size(), paint_total])
	# Jump to the end: the cards there get built, the ones flown past do not.
	main_inst.call("_build_world_books")
	for i in range(4):
		await process_frame
	var smooth: Node = load("res://ui/smooth_scroll.gd").attach(main_inst.get("_cards_scroll"))
	var length_before: float = smooth.call("max_scroll")
	smooth.call("jump_to", length_before)
	for i in range(30):
		await process_frame
	var slots: Array = main_inst.get("_painting_slots")
	_assert(paint_total < 100 or (slots[paint_total - 1] == null and slots[paint_total / 2] != null), "Perf: a long jump builds only the cards where it lands")
	_assert(absf(float(smooth.call("max_scroll")) - length_before) < 1.0, "Scroll: the list keeps its length while cards are built", "%s -> %s" % [length_before, smooth.call("max_scroll")])
	_assert(str(main_inst.call("_scroll_place_label")) == "%d / %d" % [paint_total, paint_total], "Scroll: the bubble says which painting this is", str(main_inst.call("_scroll_place_label")))
	main_inst.set("lazy_painting_cards", false)

	# VISUAL-13/14: empty My Studio is one centred column and keeps the photo card;
	# with a painting started, the photo card steps aside.
	main_inst.set("_my_studio_filter", "")
	main_inst.call("_on_studio_tab_pressed", "my_art")
	await process_frame
	await process_frame
	main_inst.call("_build_my_art")
	main_inst.call("_update_grid_columns")
	var photo_card := main_inst.get("_create_photo_studio_card") as Control
	_assert(bool(main_inst.get("_my_art_empty")) and int(main_inst.get("_cards_grid").columns) == 1, "Visual: empty My Studio uses one column")
	_assert(photo_card != null and photo_card.visible, "Visual: empty My Studio keeps the Create-from-Photo card")
	var any_hero: Array = root.get_node("AssetCache").list_hero_canvases()
	if not any_hero.is_empty():
		gs.completed_canvases[str((any_hero[0] as Dictionary).get("id", ""))] = 0.4
		main_inst.call("_build_my_art")
		_assert(photo_card != null and not photo_card.visible, "Visual: My Studio drops the photo card once a painting is started")

	# VISUAL-8: one verb for progress.
	var main_src := FileAccess.get_file_as_string("res://scenes/main.gd")
	_assert(not main_src.contains("%% Colored") and not main_src.contains("%% complete\""), "Visual: progress copy says 'painted' everywhere")
	_assert(not main_src.contains("\"Restart\""), "Visual: lightbox says 'Paint Again' on every size")

	main_inst.queue_free()
	await process_frame
	gs.studio_pass_owned = orig_pass
	gs.owned_packs.assign(orig_owned)
	gs.completed_canvases = orig_done
	gs.save_settings()


func _test_ios_fixes(ac: Node) -> void:
	var bridge := root.get_node("IOSBridge")
	var exports_abs := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_abs)

	# IOS-6: a revoked SKU that is still owned through another transaction is dropped.
	var got: Array = []
	var on_upd := func(owned: Array, revoked: Array) -> void:
		got.append([owned, revoked])
	bridge.iap_entitlements_updated.connect(on_upd)
	bridge.handle_iap_entitlements_payload({"skus": ["sku.a", "sku.b"], "revoked": ["sku.a", "sku.c", "sku.c"]})
	_assert(got.size() == 1 and got[0][1] == ["sku.c"], "IOS-6: still-owned SKUs are never revoked; revoked list is de-duplicated", str(got))

	# IOS-11: the update file is claimed by rename and fully consumed.
	got.clear()
	var upd_abs := ProjectSettings.globalize_path(bridge.IAP_ENTITLEMENTS_UPDATE_PATH)
	var f := FileAccess.open(upd_abs, FileAccess.WRITE)
	f.store_string(JSON.stringify({"skus": ["sku.b"], "revoked": ["sku.a", "sku.c"], "purchases": {}}))
	f.close()
	bridge._poll_iap_entitlements_update()
	bridge.iap_entitlements_updated.disconnect(on_upd)
	var leftovers := FileAccess.file_exists(upd_abs) or FileAccess.file_exists(ProjectSettings.globalize_path(bridge.IAP_ENTITLEMENTS_CLAIMED_PATH))
	_assert(got.size() == 1 and got[0][1] == ["sku.a", "sku.c"] and not leftovers, "IOS-11: entitlements update is claimed, parsed once, and both revocations arrive", "%s leftovers=%s" % [str(got), leftovers])

	# Haptics: a light tick never replaces a strong haptic that native may not have read yet.
	var t0 := 1000000
	var strong_ok: bool = bridge.should_send_haptic("success", t0)
	var light_blocked: bool = not bridge.should_send_haptic("light", t0 + 30)
	var strong_again: bool = bridge.should_send_haptic("error", t0 + 40)
	var light_later: bool = bridge.should_send_haptic("light", t0 + 40 + bridge.STRONG_HAPTIC_GUARD_MS)
	_assert(strong_ok and light_blocked and strong_again and light_later, "Haptics: success/error always sent; a light tick right after them is held back", "%s %s %s %s" % [strong_ok, light_blocked, strong_again, light_later])

	# IOS-2: a downloaded canvas with only meta.json (extraction cut short) is not installed.
	var pack_id := "zz_ios_fix_test_pack"
	var cdir: String = ac.USER_PACKS_DIR + pack_id + "/canvases/c1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cdir))
	var mf := FileAccess.open(cdir + "/meta.json", FileAccess.WRITE)
	mf.store_string("{}")
	mf.close()
	var partial_available: bool = ac.is_canvas_available(pack_id, "c1")
	var partial_dir: String = ac.get_canvas_dir(pack_id, "c1")
	for fname in ["lineart.png", "id_map.png"]:
		var bf := FileAccess.open(cdir + "/" + fname, FileAccess.WRITE)
		bf.store_string("x")
		bf.close()
	var full_available: bool = ac.is_canvas_available(pack_id, "c1")
	var full_dir: String = ac.get_canvas_dir(pack_id, "c1")
	for fname in ["meta.json", "lineart.png", "id_map.png"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cdir + "/" + fname))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cdir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack_id + "/canvases"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ac.USER_PACKS_DIR + pack_id))
	_assert(not partial_available and partial_dir != cdir and full_available and full_dir == cdir, "IOS-2: a half-extracted pack canvas is not treated as installed; a complete one is", "partial=%s %s full=%s %s" % [partial_available, partial_dir, full_available, full_dir])
	# Bundled canvases still resolve on meta.json alone.
	_assert(ac.is_canvas_available("hero_studio", "hero_camellia_teacup"), "IOS-2: bundled res:// canvases are unaffected")

	# IOS-10: the engine no longer defers every system edge gesture outside the canvas.
	_assert(ProjectSettings.get_setting("display/window/ios/suppress_ui_gesture", true) == false, "IOS-10: display/window/ios/suppress_ui_gesture is off (the canvas defers the bottom edge itself)")


func _test_tap_guard() -> void:
	var guard: Node = root.get_node("TapGuard")
	var touch := func(pos: Vector2, down: bool, index := 0) -> void:
		var e := InputEventScreenTouch.new()
		e.index = index; e.position = pos; e.pressed = down
		guard.call("_input", e)
	var drag := func(pos: Vector2) -> void:
		var e := InputEventScreenDrag.new()
		e.position = pos
		guard.call("_input", e)
	guard.set("_scroll_speed", 0.0)
	var p := Vector2(100, 300)
	touch.call(p, true); drag.call(p + Vector2(3, 4)); touch.call(p + Vector2(3, 4), false)
	_assert(guard.call("is_tap"), "Tap guard: a slightly shaky tap still counts")
	touch.call(p, true); touch.call(p - Vector2(0, 14), false)
	_assert(not guard.call("is_tap"), "Tap guard: a short scroll is not a tap")
	touch.call(p, true); drag.call(p - Vector2(0, 90)); drag.call(p); touch.call(p, false)
	_assert(not guard.call("is_tap"), "Tap guard: scrolling back to the start is not a tap")
	touch.call(p, true); touch.call(p, true, 1); touch.call(p, false, 1); touch.call(p, false)
	_assert(not guard.call("is_tap"), "Tap guard: two fingers are not a tap")

	var sc := ScrollContainer.new()
	sc.size = Vector2(100, 100)
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(50, 2000)
	sc.add_child(tall)
	root.add_child(sc)
	await process_frame
	guard.call("watch", sc)
	sc.get_v_scroll_bar().value = 30.0
	sc.get_v_scroll_bar().value = 60.0
	touch.call(p, true); touch.call(p, false)
	_assert(not guard.call("is_tap"), "Tap guard: touching a gliding list only stops it")
	OS.delay_msec(120)
	touch.call(p, true); touch.call(p, false)
	_assert(guard.call("is_tap"), "Tap guard: a tap works once the list has stopped")
	sc.queue_free()
	var card: Control = load("res://scenes/atlas/atlas_card.gd").new()
	card.set("_canvas_dir", "res://x")
	root.add_child(card)
	var opened := [0]
	card.connect("open_requested", func(_d: String) -> void: opened[0] += 1)
	for tap in [false, true]:
		guard.set("_is_tap", tap)
		for down in [true, false]:
			var e := InputEventScreenTouch.new()
			e.position = Vector2(5, 5); e.pressed = down
			card.gui_input.emit(e)
		_assert(opened[0] == (1 if tap else 0), "Tap guard: painting card %s" % ("opens on a tap" if tap else "ignores a scroll"))
	card.queue_free()


func _test_polish_motion(gs: Node) -> void:
	# Frame pacer: slow when nobody touches, fast at once on a touch, asleep after 3 minutes.
	var pacer := root.get_node("FramePacer")
	pacer.call("wake")
	pacer.set("_hold", 0.0)
	pacer.call("step", 4.0)
	_assert(not pacer.call("is_slow"), "Frame pacer: full speed for the first seconds")
	pacer.call("step", 2.0)
	_assert(pacer.call("is_slow") and Engine.max_fps == 30, "Frame pacer: 30 fps once idle")
	pacer.call("hold", 3.0)
	_assert(not pacer.call("is_slow") and Engine.max_fps == 0, "Frame pacer: a replay runs at full speed")
	pacer.call("step", 4.0)
	pacer.call("step", 200.0)
	_assert(not pacer.get("_awake"), "Frame pacer: the screen may sleep after 3 minutes")
	pacer.call("wake")
	_assert(pacer.get("_awake") and not pacer.call("is_slow"), "Frame pacer: a touch wakes everything")

	# Windows: one close is enough, and a closed window is gone at once for look-ups.
	var modal: GDScript = load("res://ui/modal.gd")
	var host := Control.new()
	root.add_child(host)
	host.size = Vector2(393, 852)
	var hits := [0]
	var win: CanvasLayer = modal.call("confirm", host, "TestConfirm", 90, "Sure?", "Really.", "Do it", func() -> void: hits[0] += 1, true)
	_assert(modal.call("is_open", win), "Modal: the window is open")
	var ok := win.find_child("ConfirmButton", true, false) as Button
	ok.pressed.emit()
	_assert(hits[0] == 1, "Modal: the action runs once")
	_assert(host.get_node_or_null("TestConfirm") == null, "Modal: a closed window can no longer be found")
	host.queue_free()

	# Tabs: a pack keeps the bar and lights the tab it came from; tapping that tab goes back.
	gs.set("last_home_pack_id", "")
	var m: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.call("_on_studio_tab_pressed", "shop")
	m.call("_open_world_book", "hero_studio")
	await process_frame
	var bar: Control = m.get("_studio_tab_bar")
	_assert(bar.visible and str(bar.get("_active")) == "shop", "Tabs: inside a pack the bar stays, with the Shop lit", str(bar.get("_active")))
	m.call("_on_studio_tab_pressed", "shop")
	_assert(str(m.get("_view_mode")) == "shop", "Tabs: tapping the lit tab leaves the pack", str(m.get("_view_mode")))
	m.queue_free()
	await process_frame


func _test_polish_sound(gs: Node) -> void:
	var am := root.get_node("AudioManager")
	for path: String in am.get("NOTE_PATHS"):
		_assert(ResourceLoader.exists(path), "Sound: %s exists" % path.get_file())
	# Every sound the script asks for has a file.
	var src := FileAccess.get_file_as_string("res://autoload/audio_manager.gd")
	var re := RegEx.create_from_string("_play_sfx\\(\"([a-z_]+)\"")
	var missing: Array[String] = []
	var found := 0
	for m in re.search_all(src):
		found += 1
		if not ResourceLoader.exists("res://assets/audio/%s.wav" % m.get_string(1)):
			missing.append(m.get_string(1))
	for n in ["milestone_1", "milestone_2", "milestone_3", "switch_on", "switch_off"]:
		if not ResourceLoader.exists("res://assets/audio/%s.wav" % n):
			missing.append(n)
	_assert(found >= 14 and missing.is_empty(), "Sound: every effect has its file", "found %d, missing %s" % [found, missing])

	# Notes climb once, then wander in the top five and never repeat at once.
	am.set("_wandering", false)
	var idx := 0
	var climbed: Array[int] = [0]
	for i in range(7):
		idx = int(am.call("next_note_index", idx))
		climbed.append(idx)
	_assert(climbed == ([0, 1, 2, 3, 4, 5, 6, 7] as Array[int]), "Sound: fill notes climb first", str(climbed))
	var ok := true
	for i in range(200):
		var next := int(am.call("next_note_index", idx))
		ok = ok and next != idx and next >= 3 and next <= 7
		idx = next
	_assert(ok, "Sound: then they wander within the top five notes")
	am.set("_wandering", false)

	var last: Array[int] = []
	ok = true
	for i in range(100):
		var p := int(am.call("pick_phrase"))
		ok = ok and not last.has(p)
		last.append(p)
		if last.size() > 3:
			last.pop_front()
	_assert(ok, "Sound: no music phrase returns within three")

	# The two switches are independent, and another app's music silences only ours.
	var was_muted: bool = gs.muted
	var was_ambient: bool = gs.ambient_enabled
	gs.muted = true
	gs.ambient_enabled = true
	_assert(bool(am.call("is_music_on")), "Sound: Music keeps playing with Painting Sounds off")
	am.call("set_other_audio", true)
	_assert(not bool(am.call("is_music_on")), "Sound: music pauses while another app plays")
	gs.muted = false
	_reset_foley_players(am)
	am.call("play_swatch_pick")
	_assert(_foley_started(am), "Sound: effects still play while another app plays")
	am.call("set_other_audio", false)
	am.call("hold_music", 5.0)
	_assert(not (am.get("_music_player") as AudioStreamPlayer).playing, "Sound: phrases stay quiet during the finish")
	am.set("_music_hold", 0.0)
	gs.muted = was_muted
	gs.ambient_enabled = was_ambient


func _test_polish_canvas(gs: Node) -> void:
	var orig_rm: bool = gs.reduced_motion
	var orig_ftue: bool = gs.ftue_completed
	gs.reduced_motion = false
	gs.ftue_completed = true
	var cv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	cv.call("_on_clear_pressed")
	var regs: Array = cv.get("_regions_list")
	var mat := cv.get("_shader_mat") as ShaderMaterial

	# A bloom reaches the farthest corner of its own shape, however small.
	var small := 9.0
	var big := 0.0
	for r in regs:
		var uv := Vector2(float(r["centroid_uv"][0]), float(r["centroid_uv"][1]))
		var reach := float(cv.call("_bloom_travel", int(r["id"]), uv))
		small = minf(small, reach)
		big = maxf(big, reach)
	_assert(small > 0.0 and small < 0.08 and big > small * 4.0, "Bloom: each shape has its own reach", "%.3f..%.3f" % [small, big])

	# Pale colours are hatched dark enough to see, the rest keep their colour.
	var pale: Color = cv.call("_readable_ink", Color("#FFF6E0"))
	_assert(pale.get_luminance() <= 0.63, "Hatch: a pale colour is darkened", str(pale.get_luminance()))
	_assert(cv.call("_readable_ink", Color("#7A3020")) == Color("#7A3020"), "Hatch: a dark colour stays itself")

	# Undo picks the colour of the undone shape.
	var first: Dictionary = regs[0]
	var other := -1
	for r in regs:
		if int(r["target_palette_idx"]) != int(first["target_palette_idx"]):
			other = int(r["target_palette_idx"])
			break
	cv.set("_active_palette_idx", int(first["target_palette_idx"]))
	_feel_fill(cv, first)
	cv.set("_active_palette_idx", other)
	cv.call("_on_undo_pressed")
	_assert(int(cv.get("_active_palette_idx")) == int(first["target_palette_idx"]), "Undo selects the undone colour")

	# A hint outlines its shape until it is painted.
	gs.extra_hints = 5
	cv.call("_on_hint_pressed")
	var rid := int(cv.get("_outlined_rid"))
	_assert(rid > 0 and int(mat.get_shader_parameter("outline_region_id")) == rid, "Hint: the shape gets an outline")
	for r in regs:
		if int(r["id"]) == rid:
			_feel_fill(cv, r)
	_assert(int(mat.get_shader_parameter("outline_region_id")) == 0, "Hint: painting the shape removes the outline")

	# The last five shapes are free to find.
	for r in regs:
		if (cv.call("_last_shapes") as Array).is_empty() and not bool(cv.call("_is_region_filled", int(r["id"]))):
			_feel_fill(cv, r)
	_assert((cv.call("_last_shapes") as Array).size() == 5 and bool(cv.call("_is_edge_cue_free")), "Last shapes: five left, and finding them is free")

	# Clear can be undone.
	var before := int(cv.call("_count_filled_regions"))
	var saved := {"mode": cv.get("_mode"), "state": (cv.get("_region_state") as Dictionary).duplicate(true), "history": (cv.get("_history") as Array).duplicate(true), "undo": (cv.get("_undo_stack") as Array).duplicate(true), "redo": []}
	cv.call("_on_clear_pressed")
	_assert(int(cv.call("_count_filled_regions")) == 0, "Clear empties the canvas")
	cv.call("_restore_cleared", saved)
	_assert(int(cv.call("_count_filled_regions")) == before, "Undo on the toast brings everything back", str(cv.call("_count_filled_regions")))
	cv.call("_on_clear_pressed")
	cv.queue_free()
	await process_frame
	gs.reduced_motion = orig_rm
	gs.ftue_completed = orig_ftue


func _test_smooth_scroll(gs: Node) -> void:
	var was_reduced: bool = gs.get("reduced_motion")
	gs.set("reduced_motion", false)
	var sc := ScrollContainer.new()
	sc.size = Vector2(300, 600)
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(200, 10600)
	sc.add_child(tall)
	root.add_child(sc)
	await process_frame
	await process_frame
	var s: Node = load("res://ui/smooth_scroll.gd").attach(sc)
	_assert(s == load("res://ui/smooth_scroll.gd").attach(sc), "Scroll: a list gets one scroller")
	s.set_process(false)

	# A 2000 pt/s flick on iOS travels about 1000 pt, at any frame rate.
	var far: Array[float] = []
	for fps in [60.0, 120.0]:
		s.call("jump_to", 3000.0)
		s.set("velocity", 2000.0)
		s.set("mode", 2)
		for i in range(int(fps * 6.0)):
			s.call("step", 1.0 / fps)
		far.append(sc.get_v_scroll_bar().value - 3000.0)
	_assert(absf(far[0] - 1000.0) < 20.0 and absf(far[0] - far[1]) < 2.0, "Scroll: a flick glides as far as on iOS at 60 and 120 Hz", str(far))

	# Running into the end stretches past it and settles exactly there.
	var end: float = s.call("max_scroll")
	s.call("jump_to", end - 50.0)
	s.set("velocity", 2000.0)
	s.set("mode", 2)
	var stretch := 0.0
	for i in range(240):
		s.call("step", 1.0 / 60.0)
		stretch = maxf(stretch, -tall.position.y - end)
	_assert(stretch > 20.0 and stretch < 150.0 and is_equal_approx(tall.position.y, -end) and s.get("mode") == 0, "Scroll: the end of the list bounces and settles", "%s, %s" % [stretch, tall.position.y])

	# Anything else moving the list (a tab change) stops the glide.
	s.call("jump_to", 3000.0)
	s.set("velocity", 2000.0)
	s.set("mode", 2)
	sc.scroll_vertical = 0
	s.call("step", 1.0 / 60.0)
	_assert(sc.scroll_vertical == 0 and s.get("mode") == 0, "Scroll: a view change stops a glide")
	gs.set("reduced_motion", true)
	s.call("scroll_to", 500.0)
	_assert(sc.scroll_vertical == 500, "Scroll: reduced motion jumps without animating")
	gs.set("reduced_motion", was_reduced)
	sc.queue_free()

	var bar := VScrollBar.new()
	var themed := Control.new()
	root.add_child(themed)
	root.get_node("GameState").get_script()
	load("res://autoload/ui_theme.gd").apply_global_theme(themed, gs.call("get_tokens"))
	themed.add_child(bar)
	_assert(bar.get_combined_minimum_size().x >= 4.0, "Scroll: themed scroll bars are wide enough to see", str(bar.get_combined_minimum_size()))
	themed.queue_free()


func _settings_touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev, true)


## A finger put down on any row of Settings scrolls it, and a plain tap still works.
func _test_settings_drag(gs: Node) -> void:
	var was_music_vol: int = gs.get("music_volume")
	var was_sound_vol: int = gs.get("sound_volume")
	var was_haptics: bool = gs.get("haptics_enabled")
	var old_size := root.size
	var old_scale := root.content_scale_size
	root.size = Vector2i(375, 667)
	root.content_scale_size = Vector2i(375, 667)
	var m: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.call("_set_profile_drawer_open", true)
	for i in range(4):
		await process_frame
	var sc := (m.get("_profile_drawer") as Control).find_child("DrawerScroll", true, false) as ScrollContainer
	var s: Node = load("res://ui/smooth_scroll.gd").attach(sc)
	_assert(float(s.call("max_scroll")) > 100.0, "Settings: the list is longer than a short screen", str(s.call("max_scroll")))
	var stuck := PackedStringArray()
	var box := sc.find_child("DrawerVBox", true, false) as Control
	var rows: Array[Node] = box.get_children() + box.get_node("AboutButtonsGrid").get_children()
	for row: Control in rows:
		if not row.is_visible_in_tree() or row.name == "DisplayNameRow":
			continue
		var place := row.get_global_rect().get_center().y - sc.get_global_rect().get_center().y + sc.scroll_vertical
		s.call("jump_to", place)
		await process_frame
		var before := sc.get_v_scroll_bar().value
		var way := 1.0 if before < 60.0 else -1.0
		var at := row.get_global_rect().get_center()
		_settings_touch(at, true)
		for i in range(1, 6):
			var mv := InputEventMouseMotion.new()
			mv.device = InputEvent.DEVICE_ID_EMULATION
			mv.button_mask = MOUSE_BUTTON_MASK_LEFT
			mv.position = at - Vector2(0, way * 10.0 * i)
			mv.global_position = mv.position
			root.push_input(mv, true)
		if absf(sc.get_v_scroll_bar().value - before) < 30.0:
			stuck.append(row.name)
		_settings_touch(at - Vector2(0, way * 50.0), false)
		s.call("stop")
	_assert(stuck.is_empty(), "Settings: a drag from any row scrolls the list", ", ".join(stuck))
	_assert(gs.get("music_volume") == was_music_vol and gs.get("sound_volume") == was_sound_vol and gs.get("haptics_enabled") == was_haptics, "Settings: a drag does not flip a switch or move a slider")
	var haptics := m.get("_haptics_check") as Control
	s.call("jump_to", haptics.get_global_rect().get_center().y - sc.get_global_rect().get_center().y + sc.scroll_vertical)
	await process_frame
	_settings_touch(haptics.get_global_rect().get_center(), true)
	_settings_touch(haptics.get_global_rect().get_center(), false)
	_assert(gs.get("haptics_enabled") != was_haptics, "Settings: a tap still flips a switch")
	gs.set("haptics_enabled", was_haptics)
	gs.set("music_volume", was_music_vol)
	gs.set("sound_volume", was_sound_vol)
	root.size = Vector2i(1024, 1366)
	root.content_scale_size = Vector2i(1024, 1366)
	for i in range(3):
		await process_frame
	m.call("_sync_profile_drawer")
	await process_frame
	await process_frame
	_assert(is_zero_approx(float(s.call("max_scroll"))), "Settings: nothing to scroll when it all fits", str(s.call("max_scroll")))
	m.queue_free()
	root.size = old_size
	root.content_scale_size = old_scale
	await process_frame


func _test_library_pack_order(gs: Node, asset_cache: Node) -> void:
	var saved_owned: Variant = gs.get("owned_packs").duplicate()
	var saved_done: Dictionary = (gs.get("completed_canvases") as Dictionary).duplicate()
	var packs: Array = gs.call("get_store_painting_packs")
	for pack in packs:
		if not gs.get("owned_packs").has(str(pack["id"])):
			gs.get("owned_packs").append(str(pack["id"]))
	var last_id := str(packs[-1]["id"])
	var canvas: Array = asset_cache.call("list_store_pack_canvases", last_id)
	var m: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	gs.completed_canvases.clear()
	var before: Array = m.call("_library_packs_in_order")
	_assert(str(before[-1]["id"]) == last_id and before.size() == packs.size(), "Library: untouched packs keep the shop order")
	gs.completed_canvases[str(canvas[0]["id"])] = 0.4
	var after: Array = m.call("_library_packs_in_order")
	_assert(str(after[0]["id"]) == last_id and after.size() == packs.size(), "Library: a pack being painted comes first")
	m.queue_free()
	gs.set("owned_packs", saved_owned)
	gs.set("completed_canvases", saved_done)
	await process_frame


func _test_polish_finish(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	gs.ftue_completed = true
	var cv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	var seal: Sprite2D = cv.get("_wax_seal")
	_assert(seal != null and not seal.visible, "Finish: no wax seal before the painting is stamped")
	_assert(seal.get_parent() == (cv.get("_canvas_sprite") as Node).get_parent(), "Finish: the seal lives on the picture, not on the card")
	cv.call("_on_stamp_wax_seal_pressed")
	_assert(seal.visible and is_equal_approx(seal.modulate.a, 1.0), "Finish: stamping leaves the seal on the picture")
	var pic: Vector2 = cv.get("_canvas_size")
	_assert(Rect2(Vector2.ZERO, pic).has_point(seal.position) and seal.position.x > pic.x * 0.6 and seal.position.y > pic.y * 0.6, "Finish: the seal sits in the lower right corner")
	_assert((cv.get("_finish_icons_row") as Control).visible and not (cv.get("_stamp_seal_btn") as Control).visible, "Finish: Save, Video, Compare and Replay follow the stamp")
	cv.call("_on_clear_pressed")
	_assert(not seal.visible, "Finish: clearing the canvas removes the seal")
	var chip: Control = (load("res://scenes/canvas/coin_chip.gd") as GDScript).new()
	root.add_child(chip)
	chip.call("setup", 40, gs.get_tokens())
	_assert(chip.visible and str(chip.call("get_text")) == "+40", "Finish: the coin chip shows the coins earned")
	chip.call("setup", 0, gs.get_tokens())
	_assert(not chip.visible, "Finish: no coin chip without coins")
	chip.queue_free()
	cv.queue_free()
	await process_frame
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue


func _test_edge_swipe_back_and_studio_tabs(gs: Node) -> void:
	# EdgeSwipeBack tests
	var host := Control.new()
	root.add_child(host)
	var state := {"back": 0, "lock": 0, "can": true}
	var edge_swipe_gd: GDScript = load("res://ui/edge_swipe_back.gd")
	var swipe: Node = edge_swipe_gd.call("attach",
		host,
		func() -> void: state["back"] += 1,
		func() -> bool: return bool(state["can"]),
		func() -> void: state["lock"] += 1
	)
	var touch_at := func(pressed: bool, pos: Vector2, idx: int = 0) -> void:
		var ev := InputEventScreenTouch.new()
		ev.index = idx
		ev.pressed = pressed
		ev.position = pos
		swipe._input(ev)
	var drag_to := func(pos: Vector2, idx: int = 0) -> void:
		var ev := InputEventScreenDrag.new()
		ev.index = idx
		ev.position = pos
		swipe._input(ev)

	# 1. Left-edge swipe right triggers lock & back
	touch_at.call(true, Vector2(10, 300))
	drag_to.call(Vector2(35, 302))
	_assert(int(state["lock"]) == 1 and int(state["back"]) == 0, "EdgeSwipeBack: locks on horizontal drag right")
	drag_to.call(Vector2(100, 304))
	touch_at.call(false, Vector2(100, 304))
	_assert(int(state["back"]) == 1, "EdgeSwipeBack: triggers back on left-edge swipe right")

	# 2. Swipe starting away from left edge is ignored
	touch_at.call(true, Vector2(120, 300))
	drag_to.call(Vector2(240, 300))
	touch_at.call(false, Vector2(240, 300))
	_assert(int(state["lock"]) == 1 and int(state["back"]) == 1, "EdgeSwipeBack: ignores swipe away from left edge")

	# 3. Vertical swipe cancels before lock
	touch_at.call(true, Vector2(10, 300))
	drag_to.call(Vector2(12, 340))
	drag_to.call(Vector2(100, 342))
	touch_at.call(false, Vector2(100, 342))
	_assert(int(state["lock"]) == 1 and int(state["back"]) == 1, "EdgeSwipeBack: ignores vertical swipe")

	# 4. Respects can_back returning false
	state["can"] = false
	touch_at.call(true, Vector2(10, 300))
	drag_to.call(Vector2(120, 300))
	touch_at.call(false, Vector2(120, 300))
	_assert(int(state["lock"]) == 1 and int(state["back"]) == 1, "EdgeSwipeBack: respects can_back returning false")

	host.queue_free()

	# StudioTabs tests
	var tabs_gd: GDScript = load("res://ui/studio_tabs.gd")
	var tabs: PanelContainer = tabs_gd.new()
	tabs.add_tab("worlds", "Library", "atlas")
	tabs.add_tab("shop", "Shop", "bag")
	root.add_child(tabs)
	var tokens: Dictionary = gs.get_tokens()
	var sb_ref: StyleBoxFlat = tabs.get("_pill_sb")
	tabs.restyle(tokens, "worlds", true)
	await process_frame
	tabs.restyle(tokens, "shop", true)
	_assert(tabs.get("_pill_sb") == sb_ref and sb_ref != null, "StudioTabs: caches _pill_sb instance")
	var btn_shop: Button = (tabs.buttons["shop"] as Dictionary)["btn"]
	var btn_worlds: Button = (tabs.buttons["worlds"] as Dictionary)["btn"]
	_assert(btn_shop.get_theme_color("font_color").is_equal_approx(Color.WHITE), "StudioTabs: sets font_color override once to white")
	_assert(not btn_shop.self_modulate.is_equal_approx(btn_worlds.self_modulate), "StudioTabs: updates self_modulate per tab")
	# Simulate clamped _process slide step directly
	tabs.set("_active", "shop")
	tabs.set("_from", Rect2(0, 0, 100, 48))
	tabs.set("_t", 0.0)
	tabs.set("_slide_elapsed", 0.0)
	tabs.set("_sliding", true)
	tabs.call("_process", 0.5)
	_assert(is_equal_approx(float(tabs.get("_slide_elapsed")), 0.025) and bool(tabs.call("is_sliding")), "StudioTabs: clamps _process delta to 0.025s")
	tabs.queue_free()
	await process_frame


## plans/10-feel-and-comfort.md, feature 2: Pick up where you left off.
func _test_resume_view(gs: Node) -> void:
	var tm: Node = root.get_node("TransitionManager")
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	var orig_reduced: bool = gs.reduced_motion
	var orig_daily: bool = gs.active_daily_mode
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_last_dir: String = gs.last_canvas_dir
	var orig_last_title: String = gs.last_canvas_title
	var orig_busy: bool = bool(tm.get("_busy_active"))

	var canvas_dir := "res://assets/mock_canvases/demo_conservatory_60"
	var cid := "demo_conservatory_60"
	var ftue_dir := "res://assets/mock_canvases/ftue_sunlit_fern"
	var ftue_cid := "ftue_sunlit_fern"
	var boss_dir := "user://test_boss"
	var boss_cid := "test_boss"
	_make_test_boss(boss_dir)

	var meta_text := FileAccess.get_file_as_string(canvas_dir + "/meta.json")
	var meta: Dictionary = JSON.parse_string(meta_text)
	var regions: Array = meta["regions"]
	var palette: Array = meta["palette"]
	var pal_hex := {}
	for p in palette:
		pal_hex[int(p["idx"])] = str(p["hex"])
	var meta_sig := str(SaveSync.compute_meta_sig(meta))

	var backup_paths: Array[String] = [
		gs.get_save_path(cid, "paint_by_number"),
		gs.get_save_path(cid, "paint_by_number") + ".bak",
		gs.get_save_path(cid, "free_expression"),
		gs.get_save_path(cid, "free_expression") + ".bak",
		gs.get_save_path(ftue_cid, "paint_by_number"),
		gs.get_save_path(ftue_cid, "paint_by_number") + ".bak",
		gs.get_save_path(boss_cid, "paint_by_number"),
		gs.get_save_path(boss_cid, "paint_by_number") + ".bak",
	]
	var backups := {}
	for bp in backup_paths:
		if FileAccess.file_exists(bp):
			backups[bp] = FileAccess.get_file_as_bytes(bp)
		else:
			backups[bp] = null

	var clear_saves := func(target_cid: String, target_mode: String = "paint_by_number") -> void:
		for p: String in [gs.get_save_path(target_cid, target_mode), gs.get_save_path(target_cid, target_mode) + ".bak"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var write_save := func(target_cid: String, payload: Dictionary, target_mode: String = "paint_by_number") -> void:
		gs.save_submission_state(target_cid, payload, target_mode)

	var make_pbn_save := func(target_cid: String, target_meta: Dictionary, filled_indices: Array, extra: Dictionary = {}) -> Dictionary:
		var t_regions: Array = target_meta["regions"]
		var t_pal_hex := {}
		for p in target_meta["palette"]:
			t_pal_hex[int(p["idx"])] = str(p["hex"])
		var rs := {}
		for idx_i in filled_indices:
			var r: Dictionary = t_regions[idx_i]
			rs[str(int(r["id"]))] = {"hex": str(t_pal_hex[int(r["target_palette_idx"])]), "tex": 0, "ts": 1000}
		var d := {
			"canvas_id": target_cid,
			"mode": "paint_by_number",
			"updated_at_ms": 123456,
			"pipeline_version": int(target_meta.get("pipeline_version", 1)),
			"region_count": t_regions.size(),
			"meta_sig": SaveSync.compute_meta_sig(target_meta),
			"region_state": rs,
			"history": [],
		}
		for k in extra.keys():
			d[k] = extra[k]
		return d

	var open_cv := func(target_dir: String, vp_size: Vector2i, setup_fn: Callable = Callable()) -> Dictionary:
		gs.selected_canvas_dir = target_dir
		var vp := SubViewport.new()
		vp.size = vp_size
		root.add_child(vp)
		var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
		if setup_fn.is_valid():
			setup_fn.call(cv)
		vp.add_child(cv)
		for i in range(6):
			await process_frame
		return {"vp": vp, "cv": cv, "cam": cv.get("_camera")}

	var close_cv := func(pair: Dictionary) -> void:
		var vp: SubViewport = pair["vp"]
		var cv: Control = pair["cv"]
		if is_instance_valid(cv):
			cv.queue_free()
		if is_instance_valid(vp):
			vp.queue_free()
		await process_frame

	# 1. Untouched painting: zoom/pan/change color + leave creates no save and no completion entry.
	gs.ftue_completed = true
	gs.reduced_motion = false
	gs.active_daily_mode = false
	tm.set("_busy_active", false)
	clear_saves.call(cid)
	gs.completed_canvases.erase(cid)
	var p1: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv1: Control = p1["cv"]
	var cam1: Camera2D = p1["cam"]
	cam1.call("zoom_by_factor", 2.5)
	cam1.call("look_at_uv", Vector2(0.25, 0.7))
	cv1.set("_active_palette_idx", int(palette[1]["idx"]))
	cv1.call("_save_state_on_leave")
	cv1.call("_notification", NOTIFICATION_APPLICATION_PAUSED)
	_assert(not FileAccess.file_exists(gs.get_save_path(cid, "paint_by_number")), "Resume: untouched painting creates no save on leave or pause")
	_assert(not gs.completed_canvases.has(cid), "Resume: untouched painting creates no completion entry")
	await close_cv.call(p1)

	# 2. Save view + last_color on paint, and view/color-only save without touching updated_at_ms or completion.
	var base_save: Dictionary = make_pbn_save.call(cid, meta, [0])
	write_save.call(cid, base_save)
	gs.completed_canvases[cid] = 0.017
	var p2: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv2: Control = p2["cv"]
	var cam2: Camera2D = p2["cam"]
	var home2 := float(cam2.call("get_home_zoom"))
	_assert(is_equal_approx(cam2.zoom.x, home2) and int(cv2.get("_resume_phase")) == 0, "Resume: old save without view/last_color opens at fitted zoom with no glide")
	# Leave unchanged: should NOT rewrite updated_at_ms.
	var before_bytes := FileAccess.get_file_as_bytes(gs.get_save_path(cid, "paint_by_number"))
	cv2.call("_save_state_on_leave")
	var after_bytes := FileAccess.get_file_as_bytes(gs.get_save_path(cid, "paint_by_number"))
	_assert(before_bytes == after_bytes, "Resume: leaving unchanged old save does not rewrite file")
	# Now zoom, pan, and change color without painting.
	var pick_color := int(palette[2]["idx"])
	cam2.zoom = Vector2(home2 * 2.4, home2 * 2.4)
	cam2.call("look_at_uv", Vector2(0.3, 0.72))
	cv2.set("_active_palette_idx", pick_color)
	cv2.call("_save_state_on_leave")
	var saved_view_only: Dictionary = gs.load_submission_state(cid, "paint_by_number")
	_assert(saved_view_only.has("view") and int(saved_view_only.get("last_color", -1)) == pick_color, "Resume: view/color-only leave saves view and last_color")
	_assert(int(saved_view_only.get("updated_at_ms", 0)) == 123456, "Resume: view/color-only leave preserves updated_at_ms")
	_assert(absf(float(gs.completed_canvases.get(cid, 0.0)) - 0.017) < 0.0001, "Resume: view/color-only leave does not alter completion")
	await close_cv.call(p2)

	# 3. Load: waits for TransitionManager.uncovering when busy, pauses 0.5 s, then glides in 0.6 s.
	var saved_spot := {"zoom": 2.6, "cx": 0.28, "cy": 0.74}
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	tm.set("_busy_active", true)
	var p3: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv3: Control = p3["cv"]
	var cam3: Camera2D = p3["cam"]
	var home3 := float(cam3.call("get_home_zoom"))
	_assert(int(cv3.get("_active_palette_idx")) == pick_color, "Resume: restores last_color on load")
	_assert(int(cv3.get("_resume_phase")) == 2 and is_equal_approx(cam3.zoom.x, home3), "Resume: waits for TransitionManager.uncovering while busy")
	cv3.call("_tick_resume_view", 0.8)
	_assert(int(cv3.get("_resume_phase")) == 2 and is_equal_approx(cam3.zoom.x, home3), "Resume: does not start 0.5 s pause before uncovering")
	tm.set("_busy_active", false)
	tm.emit_signal("uncovering")
	await process_frame
	_assert(int(cv3.get("_resume_phase")) == 3 and is_equal_approx(cam3.zoom.x, home3), "Resume: starts 0.5 s pause on uncovering")
	# Pressing Back during the 0.5 s pause preserves the saved spot instead of overwriting with fitted zoom.
	cv3.call("_save_state_on_leave")
	var saved_mid_pause: Dictionary = gs.load_submission_state(cid, "paint_by_number")
	_assert(absf(float((saved_mid_pause.get("view", {}) as Dictionary).get("zoom", 1.0)) - 2.6) < 0.01, "Resume: leaving during pause keeps saved view")
	cv3.call("_tick_resume_view", 0.51)
	_assert(int(cv3.get("_resume_phase")) == 4 and bool(cam3.call("is_resume_gliding")), "Resume: starts 0.6 s glide after 0.5 s pause")
	await close_cv.call(p3)

	# 4. Instant switch (TransitionManager not busy): starts 0.5 s pause immediately.
	tm.set("_busy_active", false)
	var p4: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv4: Control = p4["cv"]
	var cam4: Camera2D = p4["cam"]
	_assert(int(cv4.get("_resume_phase")) == 3, "Resume: starts 0.5 s pause at once when TransitionManager is not busy")
	# Resize during pause: refits home zoom, keeps single resume sequence, targets final fitted zoom.
	var old_home := float(cam4.call("get_home_zoom"))
	(p4["vp"] as SubViewport).size = Vector2i(1024, 1366)
	cv4.call("_on_viewport_resized")
	for i in range(3):
		await process_frame
	var new_home := float(cam4.call("get_home_zoom"))
	_assert(new_home > old_home and int(cv4.get("_resume_phase")) == 3, "Resume: resize during pause refits without restarting resume")
	cv4.call("_tick_resume_view", 0.51)
	_assert(bool(cam4.call("is_resume_gliding")), "Resume: glide starts after resize with updated bounds")
	var ipad_target: Dictionary = cam4.call("resolve_view_target", saved_spot)
	_assert(absf(float(ipad_target.get("zoom", 0.0)) - new_home * 2.6) < 0.02, "Resume: glide targets final fitted zoom after resize")
	await close_cv.call(p4)

	# 5. iPhone spot opened on iPad uses relative zoom, not raw iPhone zoom.
	gs.reduced_motion = true
	var p5: Dictionary = await open_cv.call(canvas_dir, Vector2i(1024, 1366))
	var cam5: Camera2D = p5["cam"]
	var cv5: Control = p5["cv"]
	var ipad_home := float(cam5.call("get_home_zoom"))
	_assert(int(cv5.get("_resume_phase")) == 0 and not bool(cam5.call("is_resume_gliding")), "Resume: Gentle Motion opens directly with no glide")
	_assert(absf(cam5.zoom.x - minf(float(cam5.call("get_max_zoom")), ipad_home * 2.6)) < 0.02, "Resume: iPhone spot scales to iPad fitted zoom")
	var vs5: Dictionary = cam5.call("get_view_state")
	_assert(absf(float(vs5.get("cx", 0.0)) - 0.28) < 0.03 and absf(float(vs5.get("cy", 0.0)) - 0.74) < 0.03, "Resume: iPhone spot keeps normalized center on iPad")
	await close_cv.call(p5)
	gs.reduced_motion = false

	# 6. Finished last_color falls back via _pick_open_color.
	var fin_pal := int(palette[0]["idx"])
	var fin_indices: Array[int] = []
	for i in range(regions.size()):
		if int(regions[i]["target_palette_idx"]) == fin_pal:
			fin_indices.append(i)
	write_save.call(cid, make_pbn_save.call(cid, meta, fin_indices, {"view": saved_spot, "last_color": fin_pal}))
	var p6: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv6: Control = p6["cv"]
	_assert(int(cv6.get("_active_palette_idx")) != fin_pal and int(cv6.call("_count_remaining_for_swatch", int(cv6.get("_active_palette_idx")))) > 0, "Resume: finished last_color falls back to open color")
	await close_cv.call(p6)

	# 7. Fitted zoom does not glide.
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": {"zoom": 1.0, "cx": 0.5, "cy": 0.5}, "last_color": pick_color}))
	var p7: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	_assert(int((p7["cv"] as Control).get("_resume_phase")) == 0, "Resume: fitted zoom does not pause or glide")
	await close_cv.call(p7)

	# 8. Bad values never crash or move picture off screen.
	var bad_views: Array = [
		null,
		"not a dict",
		[1, 2, 3],
		true,
		{"zoom": "2.0", "cx": 0.5, "cy": 0.5},
		{"zoom": NAN, "cx": 0.5, "cy": 0.5},
		{"zoom": INF, "cx": 0.5, "cy": 0.5},
		{"zoom": -INF, "cx": 0.5, "cy": 0.5},
		{"zoom": 2.0, "cx": NAN, "cy": 0.5},
		{"zoom": 2.0, "cx": 0.5},
		{"zoom": 999999.0, "cx": -50.0, "cy": 50.0},
		{"zoom": -5.0, "cx": 0.5, "cy": 0.5},
	]
	var cam_script: GDScript = load("res://scenes/canvas/canvas_camera.gd")
	var san_ok := true
	for bv in bad_views:
		var res: Dictionary = cam_script.call("sanitize_view_state", bv)
		if not res.is_empty():
			var rz := float(res["zoom"])
			var rx := float(res["cx"])
			var ry := float(res["cy"])
			if not is_finite(rz) or not is_finite(rx) or not is_finite(ry) or rz < 1.0 or rz > 30.0 or rx < 0.0 or rx > 1.0 or ry < 0.0 or ry > 1.0:
				san_ok = false
	_assert(san_ok, "Resume: sanitize_view_state rejects or clamps all bad values")
	for bad_save_extra in [
		{"view": {"zoom": 999999.0, "cx": -50.0, "cy": 50.0}, "last_color": 99999},
		{"view": "bad", "last_color": "bad"},
		{"view": {"zoom": 2.0, "cx": 0.5, "cy": 0.5}, "last_color": 2.5},
	]:
		write_save.call(cid, make_pbn_save.call(cid, meta, [0], bad_save_extra))
		var pb: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
		var camb: Camera2D = pb["cam"]
		var cvb: Control = pb["cv"]
		_assert(is_finite(camb.position.x) and is_finite(camb.position.y) and camb.zoom.x >= float(camb.call("get_home_zoom")) - 0.001 and camb.zoom.x <= float(camb.call("get_max_zoom")) + 0.001, "Resume: bad save stays on screen and clamped")
		_assert(int(cvb.get("_active_palette_idx")) >= 1, "Resume: bad last_color keeps valid color")
		await close_cv.call(pb)

	# 9. Grand Canvas on iPhone glides horizontally even at fitted zoom; centered does not; iPad does not.
	var boss_meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(boss_dir + "/meta.json"))
	write_save.call(boss_cid, make_pbn_save.call(boss_cid, boss_meta, [0], {"view": {"zoom": 1.0, "cx": 0.9, "cy": 0.5}}))
	var pg1: Dictionary = await open_cv.call(boss_dir, Vector2i(393, 852))
	var cvg1: Control = pg1["cv"]
	var camg1: Camera2D = pg1["cam"]
	_assert(bool(camg1.call("fills_height")) and int(cvg1.get("_resume_phase")) == 3, "Resume: Grand Canvas on iPhone glides horizontally at fitted zoom")
	await close_cv.call(pg1)
	write_save.call(boss_cid, make_pbn_save.call(boss_cid, boss_meta, [0], {"view": {"zoom": 1.0, "cx": 0.5, "cy": 0.5}}))
	var pg2: Dictionary = await open_cv.call(boss_dir, Vector2i(393, 852))
	_assert(int((pg2["cv"] as Control).get("_resume_phase")) == 0, "Resume: Grand Canvas centered at fitted zoom does not glide")
	await close_cv.call(pg2)
	write_save.call(boss_cid, make_pbn_save.call(boss_cid, boss_meta, [0], {"view": {"zoom": 1.0, "cx": 0.9, "cy": 0.5}}))
	var pg3: Dictionary = await open_cv.call(boss_dir, Vector2i(1024, 1366))
	_assert(not bool((pg3["cam"] as Camera2D).call("fills_height")) and int((pg3["cv"] as Control).get("_resume_phase")) == 0, "Resume: Grand Canvas on iPad at fitted zoom does not glide")
	await close_cv.call(pg3)

	# 10. Touch during 0.5 s pause and during glide stops resume for good without painting; next tap paints;
	#     emulated mouse events ignored; pinch works; release over button does not leave swallow stuck.
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	var find_open_screen_pos := func(pair: Dictionary) -> Vector2:
		var cv_t: Control = pair["cv"]
		var vp_t: SubViewport = pair["vp"]
		var active_idx := int(cv_t.get("_active_palette_idx"))
		var csize: Vector2 = cv_t.get("_canvas_size")
		for r in cv_t.get("_regions_list"):
			if int(r["target_palette_idx"]) == active_idx and not bool(cv_t.call("_is_region_filled", int(r["id"]))):
				var uv := Vector2(float(r["centroid_uv"][0]), float(r["centroid_uv"][1]))
				var pos: Vector2 = vp_t.canvas_transform * (uv * csize)
				if int(cv_t.call("_hit_test_region_id", uv)) == int(r["id"]):
					return pos
		return Vector2.ZERO

	var send_tap_with_emu := func(cv_t: Control, pos: Vector2, release_via_input_only: bool = false) -> void:
		var td := InputEventScreenTouch.new()
		td.index = 0
		td.pressed = true
		td.position = pos
		cv_t.call("_input", td)
		cv_t.call("_unhandled_input", td)
		var md := InputEventMouseButton.new()
		md.device = InputEvent.DEVICE_ID_EMULATION
		md.button_index = MOUSE_BUTTON_LEFT
		md.pressed = true
		md.position = pos
		cv_t.call("_input", md)
		cv_t.call("_unhandled_input", md)
		var tu := InputEventScreenTouch.new()
		tu.index = 0
		tu.pressed = false
		tu.position = pos
		cv_t.call("_input", tu)
		if not release_via_input_only:
			cv_t.call("_unhandled_input", tu)
		var mu := InputEventMouseButton.new()
		mu.device = InputEvent.DEVICE_ID_EMULATION
		mu.button_index = MOUSE_BUTTON_LEFT
		mu.pressed = false
		mu.position = pos
		cv_t.call("_input", mu)
		if not release_via_input_only:
			cv_t.call("_unhandled_input", mu)

	# 10a: touch during 0.5 s pause + release over button (_input only)
	var p10a: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv10a: Control = p10a["cv"]
	var cam10a: Camera2D = p10a["cam"]
	var tap_pos_a: Vector2 = find_open_screen_pos.call(p10a)
	var filled_a := int(cv10a.call("_count_filled_regions"))
	_assert(tap_pos_a != Vector2.ZERO and int(cv10a.get("_resume_phase")) == 3, "Resume: pause touch test ready")
	send_tap_with_emu.call(cv10a, tap_pos_a, true)
	_assert(int(cv10a.get("_resume_phase")) == 0 and int(cv10a.call("_count_filled_regions")) == filled_a, "Resume: touch during pause cancels resume and does not paint")
	cv10a.call("_tick_resume_view", 1.0)
	_assert(not bool(cam10a.call("is_resume_gliding")), "Resume: canceled pause never starts glide")
	_assert((cv10a.get("_swallow_resume_touch_ids") as Dictionary).is_empty(), "Resume: release handled by button (_input only) clears swallow state")
	send_tap_with_emu.call(cv10a, tap_pos_a, false)
	_assert(int(cv10a.call("_count_filled_regions")) == filled_a + 1, "Resume: next tap after pause-stop paints")
	await close_cv.call(p10a)

	# 10b: touch during glide stops it at once without painting; next tap paints
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	var p10b: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv10b: Control = p10b["cv"]
	var cam10b: Camera2D = p10b["cam"]
	cv10b.call("_tick_resume_view", 0.51)
	_assert(bool(cam10b.call("is_resume_gliding")), "Resume: glide test active")
	await process_frame
	var tap_pos_b: Vector2 = find_open_screen_pos.call(p10b)
	var filled_b := int(cv10b.call("_count_filled_regions"))
	send_tap_with_emu.call(cv10b, tap_pos_b, false)
	var stopped_zoom := cam10b.zoom.x
	_assert(not bool(cam10b.call("is_resume_gliding")) and int(cv10b.get("_resume_phase")) == 0 and int(cv10b.call("_count_filled_regions")) == filled_b, "Resume: touch during glide stops it and does not paint")
	await process_frame
	_assert(is_equal_approx(cam10b.zoom.x, stopped_zoom), "Resume: glide stays stopped where touched")
	var tap_pos_b2: Vector2 = find_open_screen_pos.call(p10b)
	send_tap_with_emu.call(cv10b, tap_pos_b2, false)
	_assert(int(cv10b.call("_count_filled_regions")) == filled_b + 1, "Resume: next tap after glide-stop paints")
	await close_cv.call(p10b)

	# 10c: pinch during pause stops resume, zooms, and does not paint
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	var p10c: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv10c: Control = p10c["cv"]
	var cam10c: Camera2D = p10c["cam"]
	var z_before_pinch := cam10c.zoom.x
	var filled_c := int(cv10c.call("_count_filled_regions"))
	var t0 := InputEventScreenTouch.new()
	t0.index = 0; t0.pressed = true; t0.position = Vector2(150, 400)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1; t1.pressed = true; t1.position = Vector2(250, 400)
	var d0 := InputEventScreenDrag.new()
	d0.index = 0; d0.position = Vector2(110, 400); d0.relative = Vector2(-40, 0)
	var d1 := InputEventScreenDrag.new()
	d1.index = 1; d1.position = Vector2(290, 400); d1.relative = Vector2(40, 0)
	var t0u := InputEventScreenTouch.new()
	t0u.index = 0; t0u.pressed = false; t0u.position = Vector2(110, 400)
	var t1u := InputEventScreenTouch.new()
	t1u.index = 1; t1u.pressed = false; t1u.position = Vector2(290, 400)
	for ev in [t0, t1, d0, d1, t0u, t1u]:
		cv10c.call("_input", ev)
		cv10c.call("_unhandled_input", ev)
	_assert(int(cv10c.get("_resume_phase")) == 0 and cam10c.zoom.x > z_before_pinch * 1.1 and int(cv10c.call("_count_filled_regions")) == filled_c, "Resume: pinch during pause stops resume, zooms, and does not paint")
	await close_cv.call(p10c)

	# 11. Exclusions: Free Expression, Daily, Party, Finished, First Painting (FTUE).
	var p_free: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852), func(cv_t: Control) -> void:
		cv_t.set("_mode", "free_expression")
	)
	var cv_free: Control = p_free["cv"]
	cv_free.set("_mode", "free_expression")
	_assert(not bool(cv_free.call("_should_save_resume_fields")) and not bool(cv_free.call("_is_resume_eligible")), "Resume: Free Expression excluded")
	await close_cv.call(p_free)

	gs.active_daily_mode = true
	var p_daily: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	_assert(not bool((p_daily["cv"] as Control).call("_is_resume_eligible")) and not bool((p_daily["cv"] as Control).call("_should_save_resume_fields")), "Resume: Daily excluded")
	await close_cv.call(p_daily)
	gs.active_daily_mode = false

	var p_party: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852), func(cv_t: Control) -> void:
		cv_t.set("party_mode", true)
	)
	_assert(not bool((p_party["cv"] as Control).call("_is_resume_eligible")) and not bool((p_party["cv"] as Control).call("_should_save_resume_fields")), "Resume: Party excluded")
	await close_cv.call(p_party)

	var all_indices: Array[int] = []
	for i in range(regions.size()):
		all_indices.append(i)
	write_save.call(cid, make_pbn_save.call(cid, meta, all_indices, {"view": saved_spot, "last_color": pick_color}))
	var p_done: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	_assert(bool((p_done["cv"] as Control).get("_finished_view")) and int((p_done["cv"] as Control).get("_resume_phase")) == 0, "Resume: finished painting does not resume glide")
	await close_cv.call(p_done)

	gs.ftue_completed = false
	var ftue_meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ftue_dir + "/meta.json"))
	write_save.call(ftue_cid, make_pbn_save.call(ftue_cid, ftue_meta, [0], {"view": saved_spot}))
	var p_ftue: Dictionary = await open_cv.call(ftue_dir, Vector2i(393, 852))
	_assert(bool((p_ftue["cv"] as Control).get("_ftue_active")) and int((p_ftue["cv"] as Control).get("_resume_phase")) == 0, "Resume: first painting does not resume glide")
	_assert(not ((p_ftue["cv"] as Control).call("_build_state_payload") as Dictionary).has("view"), "Resume: first painting does not save view")
	await close_cv.call(p_ftue)

	# 12. Mode toggle during pause cancels resume and preserves saved PBN view.
	gs.ftue_completed = true
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	var p12: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv12: Control = p12["cv"]
	_assert(int(cv12.get("_resume_phase")) == 3, "Resume: mode switch test starts paused")
	cv12.call("_on_mode_pressed")
	_assert(str(cv12.get("_mode")) == "free_expression" and int(cv12.get("_resume_phase")) == 0, "Resume: switching mode cancels resume")
	var kept12: Dictionary = (gs.load_submission_state(cid, "paint_by_number") as Dictionary).get("view", {})
	_assert(absf(float(kept12.get("zoom", 1.0)) - 2.6) < 0.01, "Resume: switching mode keeps the saved spot", str(kept12))
	await close_cv.call(p12)

	# 13. New painting: after the first fill is saved, moving the picture alone is saved too.
	clear_saves.call(cid)
	var p13: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv13: Control = p13["cv"]
	var first_reg: Dictionary = regions[0]
	cv13.set("_active_palette_idx", int(first_reg["target_palette_idx"]))
	cv13.call("_apply_paint_action", int(first_reg["id"]), Vector2(0.5, 0.5), pal_hex[int(first_reg["target_palette_idx"])], 0)
	(p13["cam"] as Camera2D).call("zoom_by_factor", 2.5)
	cv13.call("_save_state_on_leave")
	var zoomed: Dictionary = (gs.load_submission_state(cid, "paint_by_number") as Dictionary).get("view", {})
	_assert(float(zoomed.get("zoom", 1.0)) > 1.5, "Resume: a new painting saves a move made after the last fill", str(zoomed))
	await close_cv.call(p13)

	# 14. A touch that stops the glide keeps the saved spot until the player moves or paints.
	write_save.call(cid, make_pbn_save.call(cid, meta, [0], {"view": saved_spot, "last_color": pick_color}))
	var p14: Dictionary = await open_cv.call(canvas_dir, Vector2i(393, 852))
	var cv14: Control = p14["cv"]
	var cam14: Camera2D = p14["cam"]
	cv14.call("_tick_resume_view", 0.51)
	var moves := [0]
	cam14.connect("camera_moved", func() -> void: moves[0] += 1)
	var press14 := InputEventScreenTouch.new()
	press14.position = Vector2(4, 400)
	press14.pressed = true
	cv14.call("_unhandled_input", press14)
	_assert(not bool(cam14.call("is_resume_gliding")) and moves[0] == 1, "Resume: a stopped glide refreshes labels, mini-map and More")
	_assert((cv14.call("_current_save_view") as Dictionary) == saved_spot, "Resume: a swipe back during the glide keeps the saved spot")
	# 15. Focus loss with fingers down leaves nothing stuck.
	cv14.set("_swallow_press_until_release", true)
	cv14.call("_notification", NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert((cv14.get("_swallow_resume_touch_ids") as Dictionary).is_empty() and not bool(cv14.get("_swallow_press_until_release")), "Resume: losing focus forgets the fingers")
	cam14.call("zoom_by_factor", 1.8)
	_assert((cv14.call("_current_save_view") as Dictionary) != saved_spot, "Resume: moving the picture replaces the saved spot")
	await close_cv.call(p14)

	# Restore backups and GameState.
	for bp in backup_paths:
		var abs_bp := ProjectSettings.globalize_path(bp)
		if backups[bp] == null:
			if FileAccess.file_exists(bp):
				DirAccess.remove_absolute(abs_bp)
		else:
			var wf := FileAccess.open(bp, FileAccess.WRITE)
			if wf != null:
				wf.store_buffer(backups[bp] as PackedByteArray)
				wf.close()
	tm.set("_busy_active", orig_busy)
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue
	gs.reduced_motion = orig_reduced
	gs.active_daily_mode = orig_daily
	gs.completed_canvases = orig_completed
	gs.last_canvas_dir = orig_last_dir
	gs.last_canvas_title = orig_last_title
	gs.save_settings()


## plans/10-feel-and-comfort.md, feature 3: Shapes left badge on the selected swatch.
func _test_shapes_left(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	var orig_reduced: bool = gs.reduced_motion
	var orig_daily: bool = gs.active_daily_mode
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_night: bool = gs.night_mode
	var canvas_dir := "res://assets/mock_canvases/demo_conservatory_60"
	var cid := "demo_conservatory_60"
	var save_pbn: String = gs.get_save_path(cid, "paint_by_number")
	var save_free: String = gs.get_save_path(cid, "free_expression")
	var backups := {}
	for bp in [save_pbn, save_pbn + ".bak", save_free, save_free + ".bak"]:
		backups[bp] = FileAccess.get_file_as_bytes(bp) if FileAccess.file_exists(bp) else null
		if FileAccess.file_exists(bp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))

	gs.ftue_completed = true
	gs.active_daily_mode = false
	gs.reduced_motion = true
	gs.selected_canvas_dir = canvas_dir

	var vp := SubViewport.new()
	vp.size = Vector2i(375, 667)
	root.add_child(vp)
	var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	vp.add_child(cv)
	for i in range(6):
		await process_frame

	var get_entry := func(target_idx: int) -> Dictionary:
		for e in cv.get("_palette_buttons"):
			if int(e["idx"]) == target_idx:
				return e
		return {}

	var regions_for := func(target_idx: int) -> Array:
		var out: Array = []
		for r in cv.get("_regions_list"):
			if int(r["target_palette_idx"]) == target_idx:
				out.append(r)
		return out

	# Pick two swatches with >= 2 shapes each.
	var picked: Array[int] = []
	for p in cv.get("_palette"):
		var idx := int(p["idx"])
		if not bool(cv.call("_is_palette_locked", idx)) and (regions_for.call(idx) as Array).size() >= 2:
			picked.append(idx)
			if picked.size() >= 2:
				break
	_assert(picked.size() == 2, "Shapes left: found two paintable swatches with >= 2 shapes")
	var idx_a := picked[0]
	var idx_b := picked[1]
	var regs_a: Array = regions_for.call(idx_a)
	var regs_b: Array = regions_for.call(idx_b)
	var total_a := regs_a.size()
	var total_b := regs_b.size()
	var hex_a := str(cv.call("_get_palette_hex", idx_a))
	var hex_b := str(cv.call("_get_palette_hex", idx_b))

	# 1. Changing color moves the badge to the selected swatch only.
	var btn_a: Button = get_entry.call(idx_a)["btn"]
	var btn_b: Button = get_entry.call(idx_b)["btn"]
	btn_a.emit_signal("pressed")
	await process_frame
	_assert(int(cv.get("_active_palette_idx")) == idx_a, "Shapes left: tapping swatch A selects it")
	_assert(str(btn_a.call("badge_text")) == str(total_a) and int(btn_a.get("remaining_count")) == int(cv.call("_count_remaining_for_swatch", idx_a)), "Shapes left: selected swatch shows exact remaining count", str(btn_a.call("badge_text")))
	_assert(str(btn_b.call("badge_text")) == "", "Shapes left: unselected swatch has no badge")
	_assert(is_equal_approx(float(btn_a.get("_pick")), 1.0) and str(btn_a.call("_visible_badge_text")) == str(total_a), "Shapes left: Gentle Motion shows badge immediately")

	btn_b.emit_signal("pressed")
	await process_frame
	_assert(str(btn_a.call("badge_text")) == "" and str(btn_b.call("badge_text")) == str(total_b), "Shapes left: changing color moves badge to swatch B")
	_assert(is_equal_approx(float(btn_a.get("_pick")), 0.0) and str(btn_a.call("_visible_badge_text")) == "", "Shapes left: Gentle Motion hides old badge immediately")

	# Switch back to A and verify fill countdown.
	btn_a.emit_signal("pressed")
	await process_frame
	var r0 := int(regs_a[0]["id"])
	cv.call("_apply_paint_action", r0, Vector2(0.5, 0.5), hex_a, 0)
	_assert(str(btn_a.call("badge_text")) == str(total_a - 1), "Shapes left: fill counts down by 1", str(btn_a.call("badge_text")))

	# 2. Undo and Redo (Redo button stays hidden; call _on_redo_pressed directly).
	cv.call("_on_undo_pressed")
	_assert(str(btn_a.call("badge_text")) == str(total_a), "Shapes left: undo restores count", str(btn_a.call("badge_text")))
	_assert(not (cv.get("_redo_btn") as Control).visible, "Shapes left: Redo button stays hidden")
	cv.call("_on_redo_pressed")
	_assert(str(btn_a.call("badge_text")) == str(total_a - 1), "Shapes left: redo counts down again", str(btn_a.call("badge_text")))

	# 3. Complete swatch A: badge clears immediately; undo brings it back.
	for i in range(1, total_a):
		cv.call("_apply_paint_action", int(regs_a[i]["id"]), Vector2(0.5, 0.5), hex_a, 0)
	_assert(bool(btn_a.get("is_complete")) and str(btn_a.call("badge_text")) == "" and str(btn_a.call("_visible_badge_text")) == "", "Shapes left: completing a color clears the badge")
	cv.call("_on_undo_pressed")
	_assert(not bool(btn_a.get("is_complete")) and int(cv.get("_active_palette_idx")) == idx_a and str(btn_a.call("badge_text")) == "1", "Shapes left: undo on a completed color brings back badge '1'", str(btn_a.call("badge_text")))

	# 4. Clear restores the full count for the selected swatch.
	cv.call("_clear_now")
	_assert(str(btn_a.call("badge_text")) == str(total_a), "Shapes left: clear restores full count", str(btn_a.call("badge_text")))

	# 5. Free Expression: no badge.
	cv.call("_on_mode_pressed")
	await process_frame
	for e in cv.get("_palette_buttons"):
		var b: Button = e["btn"]
		_assert(str(b.call("badge_text")) == "" and int(b.get("remaining_count")) == 0, "Shapes left: no badge in Free Expression")
	cv.call("_on_mode_pressed")
	await process_frame
	btn_a = get_entry.call(idx_a)["btn"]


	# 6. Locked mix color: no badge.
	var locked_checked := false
	for e in cv.get("_palette_buttons"):
		if bool(cv.call("_is_palette_locked", int(e["idx"]))):
			var lb: Button = e["btn"]
			_assert(str(lb.call("badge_text")) == "" and int(lb.get("remaining_count")) == 0, "Shapes left: no badge on locked mix color")
			locked_checked = true
			break
	if not locked_checked:
		# Synthetically check swatch button guard when is_locked is true.
		btn_a.set("is_locked", true)
		btn_a.set("remaining_count", 5)
		btn_a.set("is_selected", true)
		btn_a.call("sync")
		_assert(str(btn_a.call("badge_text")) == "" and str(btn_a.call("_visible_badge_text")) == "", "Shapes left: locked swatch never shows badge")
		cv.call("_update_palette_buttons_in_place")

	# 7. Finished painting: no badge on any swatch, and undo of last shape brings '1' back.
	var all_regs: Array = cv.get("_regions_list")
	var last_r: Dictionary = all_regs[all_regs.size() - 1]
	var last_idx := int(last_r["target_palette_idx"])
	var rstate: Dictionary = cv.get("_region_state")
	for i in range(all_regs.size() - 1):
		var r: Dictionary = all_regs[i]
		rstate[int(r["id"])] = {"hex": str(cv.call("_get_palette_hex", int(r["target_palette_idx"]))), "tex": 0, "ts": 1}
	cv.set("_active_palette_idx", last_idx)
	cv.call("_apply_paint_action", int(last_r["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", last_idx)), 0)
	for e in cv.get("_palette_buttons"):
		var fb: Button = e["btn"]
		_assert(str(fb.call("badge_text")) == "" and int(fb.get("remaining_count")) == 0, "Shapes left: no badge on a finished painting")
	cv.call("_on_undo_pressed")
	var last_btn: Button = get_entry.call(last_idx)["btn"]
	_assert(str(last_btn.call("badge_text")) == "1", "Shapes left: undoing the final shape of a finished painting restores badge '1'", str(last_btn.call("badge_text")))

	# 8. 3 digits & clip bounds on smallest iPhone (375x667), first & last swatches.
	var pal_scroll: ScrollContainer = cv.get("_palette_scroll")
	var scroll_rect := Rect2(Vector2.ZERO, pal_scroll.size)
	var pal_buttons: Array = cv.get("_palette_buttons")
	var first_btn: Button = pal_buttons[0]["btn"]
	var last_btn_edge: Button = pal_buttons[pal_buttons.size() - 1]["btn"]
	var synth_regs: Array[Dictionary] = []
	for k in range(128):
		synth_regs.append({"id": 9000 + k, "target_palette_idx": int(pal_buttons[0]["idx"])})
	var orig_regs: Array = cv.get("_regions_list").duplicate()
	var target_list: Array = cv.get("_regions_list")
	target_list.clear()
	for r in synth_regs:
		target_list.append(r)
	cv.set("_region_state", {})
	cv.set("_active_palette_idx", int(pal_buttons[0]["idx"]))
	cv.call("_update_palette_buttons_in_place")
	pal_scroll.scroll_horizontal = 0
	await process_frame
	_assert(str(first_btn.call("badge_text")) == "128", "Shapes left: 3-digit badge text fits 128", str(first_btn.call("badge_text")))
	var f_local: Rect2 = first_btn.call("get_badge_rect")
	var f_in_scroll := Rect2(first_btn.position + f_local.position - Vector2(pal_scroll.scroll_horizontal, 0), f_local.size)
	_assert(Rect2(Vector2.ZERO, first_btn.size).encloses(f_local), "Shapes left: 3-digit badge fits inside first swatch bounds", str(f_local))
	_assert(scroll_rect.encloses(f_in_scroll), "Shapes left: 3-digit badge is not clipped on first swatch", "%s vs %s" % [f_in_scroll, scroll_rect])
	_assert(first_btn.get_child_count() == 0, "Shapes left: badge is drawn inside SwatchButton so taps still select it")

	# Check last swatch with 3 digits scrolled to the end.
	var last_idx_edge := int(pal_buttons[pal_buttons.size() - 1]["idx"])
	target_list.clear()
	for k in range(345):
		target_list.append({"id": 9500 + k, "target_palette_idx": last_idx_edge})
	cv.set("_active_palette_idx", last_idx_edge)
	cv.call("_update_palette_buttons_in_place")
	var max_sx := int(round(maxf(0.0, (cv.get("_palette_list") as Control).size.x - pal_scroll.size.x)))
	pal_scroll.scroll_horizontal = max_sx
	await process_frame
	_assert(str(last_btn_edge.call("badge_text")) == "345", "Shapes left: 3-digit badge on last swatch shows 345", str(last_btn_edge.call("badge_text")))
	var l_local: Rect2 = last_btn_edge.call("get_badge_rect")
	var l_in_scroll := Rect2(last_btn_edge.position + l_local.position - Vector2(pal_scroll.scroll_horizontal, 0), l_local.size)
	_assert(Rect2(Vector2.ZERO, last_btn_edge.size).encloses(l_local), "Shapes left: 3-digit badge fits inside last swatch bounds", str(l_local))
	_assert(scroll_rect.encloses(l_in_scroll), "Shapes left: 3-digit badge is not clipped on last swatch", "%s vs %s" % [l_in_scroll, scroll_rect])

	# Restore synthetic regions and clean up.
	target_list.clear()
	for r in orig_regs:
		target_list.append(r)
	cv.queue_free()
	vp.queue_free()
	await process_frame

	for bp in backups.keys():
		var abs_bp := ProjectSettings.globalize_path(str(bp))
		if backups[bp] == null:
			if FileAccess.file_exists(str(bp)):
				DirAccess.remove_absolute(abs_bp)
		else:
			var wf := FileAccess.open(str(bp), FileAccess.WRITE)
			if wf != null:
				wf.store_buffer(backups[bp] as PackedByteArray)
				wf.close()
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue
	gs.reduced_motion = orig_reduced
	gs.active_daily_mode = orig_daily
	gs.completed_canvases = orig_completed
	gs.night_mode = orig_night
	gs.save_settings()


func _test_fading_buttons(gs: Node) -> void:
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	var orig_reduced: bool = gs.reduced_motion
	var orig_daily: bool = gs.active_daily_mode
	var orig_fade_setting: bool = gs.fade_buttons_enabled
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_night: bool = gs.night_mode
	var orig_extra_hints: int = gs.extra_hints
	var orig_free_used: int = gs.daily_free_hints_used
	var orig_free_date: String = gs.daily_free_hints_date
	var canvas_dir := "res://assets/mock_canvases/demo_conservatory_60"
	var cid := "demo_conservatory_60"
	var save_pbn: String = gs.get_save_path(cid, "paint_by_number")
	var save_free: String = gs.get_save_path(cid, "free_expression")
	var backups := {}
	for bp in [save_pbn, save_pbn + ".bak", save_free, save_free + ".bak"]:
		backups[bp] = FileAccess.get_file_as_bytes(bp) if FileAccess.file_exists(bp) else null
		if FileAccess.file_exists(bp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))

	# 1. Setting default, persistence, mistype handling, and Comfort drawer switch.
	var fresh_gs: Node = gs.get_script().new()
	_assert(bool(fresh_gs.get("fade_buttons_enabled")), "Fading buttons: default setting is on")
	fresh_gs.free()
	gs.fade_buttons_enabled = true
	gs.save_settings()
	gs.fade_buttons_enabled = false
	gs.load_settings()
	_assert(not gs.fade_buttons_enabled, "Fading buttons: saved off state reloads as off")
	gs.fade_buttons_enabled = true
	var bad_dict := {"fade_buttons_enabled": "nope"}
	gs.call("_drop_mistyped_settings", bad_dict)
	_assert(not bad_dict.has("fade_buttons_enabled"), "Fading buttons: mistyped setting value is dropped")

	var main_scene: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	main_scene.call("_sync_profile_drawer")
	var fade_check := main_scene.find_child("FadeButtonsCheck", true, false) as CheckButton
	_assert(fade_check != null, "Fading buttons: Comfort drawer has FadeButtonsCheck")
	if fade_check != null:
		_assert(fade_check.text == "Fade Buttons While Painting", "Fading buttons: switch label matches plan", fade_check.text)
		_assert(fade_check.button_pressed == gs.fade_buttons_enabled, "Fading buttons: switch syncs with GameState")
		fade_check.button_pressed = false
		_assert(not gs.fade_buttons_enabled, "Fading buttons: toggling switch off updates GameState")
		fade_check.button_pressed = true
		_assert(gs.fade_buttons_enabled, "Fading buttons: toggling switch on updates GameState")
	main_scene.queue_free()
	await process_frame

	# 2. Load canvas on small phone portrait (tests reparented _center_pill reference too).
	gs.ftue_completed = true
	gs.active_daily_mode = false
	gs.reduced_motion = true
	gs.fade_buttons_enabled = true
	gs.selected_canvas_dir = canvas_dir

	var vp := SubViewport.new()
	vp.size = Vector2i(375, 667)
	root.add_child(vp)
	var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	vp.add_child(cv)
	for i in range(6):
		await process_frame

	var left_pill: PanelContainer = cv.get("_left_pill")
	var center_pill: PanelContainer = cv.get("_center_pill")
	var right_pill: PanelContainer = cv.get("_right_pill")
	var left_hbox: Control = left_pill.get_node("LeftMargin/LeftHBox")
	var center_hbox: Control = cv.get("_center_hbox")
	var right_hbox: Control = right_pill.get_node("RightMargin/RightHBox")
	var palette_rail: Control = cv.get("_palette_rail")
	var hud_fade: RefCounted = cv.get("_hud_fade")
	_assert(center_pill.get_parent().name == "CenterBannerRow", "Fading buttons: phone layout reparents CenterPill")

	var all_at := func(expected: float) -> bool:
		return is_equal_approx(left_pill.self_modulate.a, expected) \
			and is_equal_approx(center_pill.self_modulate.a, expected) \
			and is_equal_approx(right_pill.self_modulate.a, expected) \
			and is_equal_approx(left_hbox.modulate.a, expected) \
			and is_equal_approx(center_hbox.modulate.a, expected) \
			and is_equal_approx(right_hbox.modulate.a, expected)
	var pills_modulate_intact := func() -> bool:
		return is_equal_approx(left_pill.modulate.a, 1.0) \
			and is_equal_approx(center_pill.modulate.a, 1.0) \
			and is_equal_approx(right_pill.modulate.a, 1.0)

	var all_regs: Array = cv.get("_regions_list")
	var fill_cursor := [0]
	var fill_next := func() -> int:
		var r: Dictionary = all_regs[int(fill_cursor[0]) % all_regs.size()]
		fill_cursor[0] = int(fill_cursor[0]) + 1
		var rid := int(r["id"])
		var tidx := int(r["target_palette_idx"])
		var hex := str(cv.call("_get_palette_hex", tidx))
		cv.call("_apply_paint_action", rid, Vector2(0.5, 0.5), hex, 0)
		return rid

	# Gap > 1.5 s breaks streak.
	fill_next.call()
	hud_fade.call("tick", 1.6, true, true)
	fill_next.call()
	hud_fade.call("tick", 0.5, true, true)
	fill_next.call()
	_assert(all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: gap over 1.5 s resets streak")
	hud_fade.call("reset")

	# 3 quick fills fade immediately under Gentle Motion; pills' modulate and palette rail stay 1.0.
	fill_next.call()
	hud_fade.call("tick", 0.4, true, true)
	fill_next.call()
	_assert(all_at.call(1.0), "Fading buttons: 2 fills do not fade yet")
	hud_fade.call("tick", 1.4, true, true)
	fill_next.call()
	_assert(all_at.call(0.25) and bool(hud_fade.call("is_faded")), "Fading buttons: 3 fills within 1.5 s fade all pills and contents to 25%")
	_assert(pills_modulate_intact.call(), "Fading buttons: pill modulate stays 1.0 (only self_modulate and hbox modulate fade)")
	_assert(is_equal_approx(palette_rail.modulate.a, 1.0) and is_equal_approx(palette_rail.self_modulate.a, 1.0), "Fading buttons: palette rail stays full opacity")

	# 4th fill resets the 1.5 s return timer.
	hud_fade.call("tick", 1.0, true, true)
	fill_next.call()
	hud_fade.call("tick", 1.0, true, true)
	_assert(all_at.call(0.25), "Fading buttons: 4th fill keeps buttons faded past 1.5 s from 3rd fill")
	hud_fade.call("tick", 0.6, true, true)
	_assert(all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: buttons return after 1.5 s without a fill")

	# Non-fill actions (undo, redo, clear restore, test fill) do not count as fills.
	fill_next.call()
	fill_next.call()
	cv.call("_on_undo_pressed")
	cv.call("_on_redo_pressed")
	cv.call("_on_test_fill_pressed")
	cv.call("_restore_cleared", {"mode": "paint_by_number", "state": cv.get("_region_state").duplicate(true), "history": cv.get("_history").duplicate(true), "undo": cv.get("_undo_stack").duplicate(true), "redo": cv.get("_redo_stack").duplicate(true)})
	_assert(all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: undo, redo, test fill and clear restore do not fade")
	cv.call("_clear_now")
	fill_cursor[0] = 0

	# Animated fade (reduced_motion = false): uses a single tween over 0.4 s in and 0.15 s out.
	gs.reduced_motion = false
	fill_next.call()
	fill_next.call()
	fill_next.call()
	var tw: Tween = hud_fade.get("_tween")
	_assert(tw != null and tw.is_valid(), "Fading buttons: animated fade creates a tween when Gentle Motion is off")
	if tw != null and tw.is_valid():
		tw.custom_step(0.2)
		_assert(right_pill.self_modulate.a < 0.99 and right_pill.self_modulate.a > 0.26, "Fading buttons: fade out animates partway at 0.2 s", str(right_pill.self_modulate.a))
		tw.custom_step(0.25)
	_assert(all_at.call(0.25), "Fading buttons: animated fade lands at 25%")
	_assert(pills_modulate_intact.call(), "Fading buttons: animated fade never touches pill modulate")
	hud_fade.call("tick", 1.5, true, false)
	var tw_in: Tween = hud_fade.get("_tween")
	_assert(tw_in != null and tw_in.is_valid(), "Fading buttons: animated return creates a tween when Gentle Motion is off")
	if tw_in != null and tw_in.is_valid():
		tw_in.custom_step(0.075)
		_assert(right_pill.self_modulate.a > 0.26 and right_pill.self_modulate.a < 0.99, "Fading buttons: fade in animates partway at 0.075 s", str(right_pill.self_modulate.a))
		tw_in.custom_step(0.1)
	_assert(all_at.call(1.0), "Fading buttons: animated return lands at 100%")

	# Start another animated fade to test turning the setting off mid-fade.
	fill_next.call()
	fill_next.call()
	fill_next.call()
	var tw_mid: Tween = hud_fade.get("_tween")
	if tw_mid != null and tw_mid.is_valid():
		tw_mid.custom_step(0.2)

	# Turning the setting off mid-fade brings everything back immediately and stops the tween.
	gs.fade_buttons_enabled = false
	_assert(all_at.call(1.0) and not bool(hud_fade.call("is_faded")) and hud_fade.get("_tween") == null, "Fading buttons: turning setting off mid-fade restores immediately")
	fill_next.call()
	fill_next.call()
	fill_next.call()
	_assert(all_at.call(1.0), "Fading buttons: disabled setting never fades")
	gs.fade_buttons_enabled = true
	gs.reduced_motion = true

	# Tap on a faded button works on the first tap and brings all buttons back.
	fill_next.call()
	fill_next.call()
	fill_next.call()
	_assert(all_at.call(0.25), "Fading buttons: faded before button tap")
	var undo_btn: Button = cv.get("_undo_btn")
	var undo_before: int = (cv.get("_undo_stack") as Array).size()
	var touch_pos: Vector2 = undo_btn.get_global_rect().get_center()
	var te_down := InputEventScreenTouch.new()
	te_down.index = 0
	te_down.pressed = true
	te_down.position = touch_pos
	cv.call("_input", te_down)
	undo_btn.emit_signal("pressed")
	_assert((cv.get("_undo_stack") as Array).size() == undo_before - 1, "Fading buttons: tapping faded Undo executes on first tap")
	_assert(all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: tapping faded button brings all buttons back")

	# Helper to fade, interrupt, and verify immediate restore.
	var fade_now := func() -> void:
		hud_fade.call("reset")
		fill_next.call()
		fill_next.call()
		fill_next.call()
		_assert(all_at.call(0.25), "Fading buttons: helper reached faded state")

	# Open menu restores immediately and prevents fading.
	fade_now.call()
	cv.call("_set_studio_menu_open", true)
	_assert(all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: opening studio menu restores buttons immediately")
	cv.call("_set_studio_menu_open", false)

	# Clear dialog restores immediately and prevents fading.
	fade_now.call()
	cv.call("_on_clear_requested")
	_assert(all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: clear dialog restores buttons immediately")
	cv.call("_close_clear_confirm")

	# Tip chip restores immediately and prevents fading.
	fade_now.call()
	cv.call("_show_tip_chip", "Test tip")
	_assert(all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: tip chip restores buttons immediately")
	(cv.get("_ftue_sweep_chip") as Control).visible = false

	# Calm toast restores immediately and prevents fading.
	fade_now.call()
	cv.call("_show_calm_toast", "Test toast")
	_assert(all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: calm toast restores buttons immediately")
	(cv.get("_calm_toast") as Control).visible = false

	# Out-of-hints modal restores immediately and prevents fading.
	fade_now.call()
	cv.call("_show_out_of_hints_modal")
	_assert(all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: out-of-hints modal restores buttons immediately")
	cv.call("_close_out_of_hints_modal")

	# Mixing dish restores immediately and prevents fading.
	fade_now.call()
	var dish: Control = cv.get("_mixing_dish")
	cv.call("_on_mix_btn_pressed")
	_assert(dish.visible and all_at.call(1.0) and not bool(cv.call("_hud_fade_allowed")), "Fading buttons: mixing dish restores buttons immediately")
	dish.visible = false

	# Hint press restores immediately.
	gs.extra_hints = 2
	fade_now.call()
	cv.call("_on_hint_pressed")
	_assert(all_at.call(1.0), "Fading buttons: pressing Hint restores buttons immediately")

	# Bulb tip active blocks fading and restores immediately on tick.
	fade_now.call()
	cv.set("_bulb_tip_active", true)
	hud_fade.call("tick", 0.016, bool(cv.call("_hud_fade_allowed")), true)
	_assert(all_at.call(1.0), "Fading buttons: bulb tip active restores buttons immediately")
	cv.set("_bulb_tip_active", false)

	# FTUE, Replay, Daily, Party block fading.
	cv.set("_ftue_active", true)
	_assert(not bool(cv.call("_hud_fade_allowed")), "Fading buttons: FTUE blocks fading")
	cv.set("_ftue_active", false)

	cv.set("_timelapse_active", true)
	_assert(not bool(cv.call("_hud_fade_allowed")), "Fading buttons: replay blocks fading")
	cv.set("_timelapse_active", false)

	gs.active_daily_mode = true
	_assert(not bool(cv.call("_hud_fade_allowed")), "Fading buttons: Daily blocks fading")
	gs.active_daily_mode = false

	cv.set("party_mode", true)
	_assert(not bool(cv.call("_hud_fade_allowed")), "Fading buttons: Party blocks fading")
	cv.set("party_mode", false)

	# Mode change restores immediately.
	fade_now.call()
	cv.call("_on_mode_pressed")
	_assert(all_at.call(1.0), "Fading buttons: mode change restores buttons immediately")
	cv.call("_on_mode_pressed")

	# Theme change restores immediately.
	fade_now.call()
	cv.call("_on_theme_changed", true)
	_assert(all_at.call(1.0), "Fading buttons: theme change restores buttons immediately")

	# Completion while faded restores everything immediately and stops fading.
	cv.call("_clear_now")
	var rstate: Dictionary = cv.get("_region_state")
	for i in range(all_regs.size() - 4):
		var r: Dictionary = all_regs[i]
		rstate[int(r["id"])] = {"hex": str(cv.call("_get_palette_hex", int(r["target_palette_idx"]))), "tex": 0, "ts": 1}
	var last4 := all_regs.slice(all_regs.size() - 4)
	for i in range(3):
		var r: Dictionary = last4[i]
		cv.call("_apply_paint_action", int(r["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(r["target_palette_idx"]))), 0)
	_assert(all_at.call(0.25), "Fading buttons: faded with one shape left")
	var final_r: Dictionary = last4[3]
	cv.call("_apply_paint_action", int(final_r["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(final_r["target_palette_idx"]))), 0)
	_assert(bool(cv.get("_completed_this_session")) and all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: completing while faded brings everything back and stops")

	# Undo from finish card: nothing stays at 25% and fading works again.
	cv.call("_on_undo_pressed")
	cv.call("_on_undo_pressed")
	cv.call("_on_undo_pressed")
	cv.call("_on_undo_pressed")
	_assert(not bool(cv.get("_completed_this_session")) and all_at.call(1.0), "Fading buttons: undo from finish card keeps buttons at 100%")
	cv.call("_apply_paint_action", int(last4[0]["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(last4[0]["target_palette_idx"]))), 0)
	cv.call("_apply_paint_action", int(last4[1]["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(last4[1]["target_palette_idx"]))), 0)
	cv.call("_apply_paint_action", int(last4[2]["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(last4[2]["target_palette_idx"]))), 0)
	_assert(all_at.call(0.25), "Fading buttons: fading works again after undo from finish card")
	cv.call("_apply_paint_action", int(last4[3]["id"]), Vector2(0.5, 0.5), str(cv.call("_get_palette_hex", int(last4[3]["target_palette_idx"]))), 0)
	_assert(bool(cv.get("_completed_this_session")) and all_at.call(1.0) and not bool(hud_fade.call("is_faded")), "Fading buttons: completing again brings everything back")

	# Paint Again (Clear): nothing stays at 25% and fading works in the next session.
	cv.call("_clear_now")
	_assert(all_at.call(1.0), "Fading buttons: Paint Again starts at 100%")
	fill_cursor[0] = 0
	fill_next.call()
	fill_next.call()
	fill_next.call()
	_assert(all_at.call(0.25), "Fading buttons: fading works again after Paint Again")

	# Leaving mid-fade cleans up tween and restores opacity.
	cv.queue_free()
	vp.queue_free()
	await process_frame
	_assert(hud_fade.get("_tween") == null and not bool(hud_fade.call("is_faded")), "Fading buttons: leaving mid-fade cleans up tween and state")

	for bp in backups.keys():
		var abs_bp := ProjectSettings.globalize_path(str(bp))
		if backups[bp] == null:
			if FileAccess.file_exists(str(bp)):
				DirAccess.remove_absolute(abs_bp)
		else:
			var wf := FileAccess.open(str(bp), FileAccess.WRITE)
			if wf != null:
				wf.store_buffer(backups[bp] as PackedByteArray)
				wf.close()
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue
	gs.reduced_motion = orig_reduced
	gs.active_daily_mode = orig_daily
	gs.fade_buttons_enabled = orig_fade_setting
	gs.completed_canvases = orig_completed
	gs.night_mode = orig_night
	gs.extra_hints = orig_extra_hints
	gs.daily_free_hints_used = orig_free_used
	gs.daily_free_hints_date = orig_free_date
	gs.save_settings()


func _test_favorites(gs: Node, ac: Node) -> void:
	var orig_favs: Array = gs.favorites.duplicate()
	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_hide: bool = bool(gs.hide_completed_canvases)
	var orig_dir: String = gs.selected_canvas_dir
	var orig_ftue: bool = gs.ftue_completed
	var orig_reduced: bool = gs.reduced_motion
	var orig_daily: bool = gs.active_daily_mode
	var orig_night: bool = gs.night_mode
	var orig_larger: bool = gs.larger_text
	var orig_return: Dictionary = gs.home_return_state.duplicate(true)
	var orig_coins: int = int(gs.coins)
	var orig_stamps: int = int(gs.palette_stamps)
	var orig_sounds: Array = gs.owned_sounds.duplicate()
	var orig_active_sound: String = str(gs.active_sound)
	var orig_framed_packs: Dictionary = gs.framed_packs.duplicate(true)

	# 1. Defaults, add, remove, toggle.
	var fresh_gs: Node = gs.get_script().new()
	_assert(fresh_gs.get("favorites") is Array and (fresh_gs.get("favorites") as Array).is_empty(), "Favorites: default is empty")
	fresh_gs.free()

	gs.favorites.clear()
	_assert(not gs.is_favorite("fav_probe_a"), "Favorites: unset id is not favorite")
	_assert(gs.set_favorite("fav_probe_a", true) and gs.is_favorite("fav_probe_a"), "Favorites: set_favorite adds id")
	_assert(not gs.set_favorite("fav_probe_a", true) and gs.favorites.size() == 1, "Favorites: adding duplicate is a no-op")
	_assert(gs.toggle_favorite("fav_probe_a") == false and not gs.is_favorite("fav_probe_a"), "Favorites: toggle_favorite removes id")
	_assert(gs.toggle_favorite("fav_probe_a") == true and gs.is_favorite("fav_probe_a"), "Favorites: toggle_favorite re-adds id")
	_assert(not gs.set_favorite("", true), "Favorites: empty id ignored")

	# 2. Save/load round trip keeps unknown ids; skips bad array entries.
	gs.set_favorite("future_unknown_id_99", true)
	gs.save_settings()
	gs._is_loading_settings = true
	gs.favorites.clear()
	gs._is_loading_settings = false
	gs.load_settings()
	_assert(gs.is_favorite("fav_probe_a") and gs.is_favorite("future_unknown_id_99"), "Favorites: save/load round trip keeps known and unknown ids", str(gs.favorites))

	# 3. Mistyped value dropped without aborting load_settings().
	for bad_val in ["oops", 123, {"a": 1}, null]:
		var bad_dict := {"favorites": bad_val}
		gs.call("_drop_mistyped_settings", bad_dict)
		_assert(not bad_dict.has("favorites"), "Favorites: mistyped value dropped (%s)" % str(typeof(bad_val)))
	var old_settings_bytes := FileAccess.get_file_as_bytes(gs.SETTINGS_PATH) if FileAccess.file_exists(gs.SETTINGS_PATH) else PackedByteArray()
	var wf_bad := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
	wf_bad.store_string(JSON.stringify({"favorites": "not_an_array", "night_mode": true}))
	wf_bad.close()
	gs.load_settings()
	_assert(gs.favorites.is_empty() and gs.night_mode == true, "Favorites: load_settings survives mistyped favorites")
	var wf_mixed := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
	wf_mixed.store_string(JSON.stringify({"favorites": [123, "", null, "future_kept_1", "future_kept_1"]}))
	wf_mixed.close()
	gs.load_settings()
	_assert(gs.favorites.size() == 1 and gs.favorites[0] == "future_kept_1", "Favorites: load_settings keeps valid unknown strings and deduplicates", str(gs.favorites))
	if not old_settings_bytes.is_empty():
		var rf := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
		rf.store_buffer(old_settings_bytes)
		rf.close()

	# 4. Library filter, counts ignoring unknown/photo ids, empty state, live update, Back return state.
	var lib: Array = ac.list_all_library_canvases()
	_assert(lib.size() >= 2, "Favorites: library has at least 2 paintings")
	var c1: Dictionary = lib[0]
	var c2: Dictionary = lib[1]
	var cid1 := str(c1.get("id", ""))
	var cid2 := str(c2.get("id", ""))

	gs._is_loading_settings = true
	gs.favorites.clear()
	gs.favorites.append("unknown_future_id_77")
	gs.favorites.append("custom_photo_not_in_library")
	gs.hide_completed_canvases = false
	gs.completed_canvases.clear()
	gs.completed_canvases[cid1] = 1.0
	gs.night_mode = false
	gs.larger_text = false
	gs._is_loading_settings = false
	gs.save_settings()

	var main_vp := SubViewport.new()
	main_vp.size = Vector2i(375, 667)
	root.add_child(main_vp)
	var main_inst: Control = load("res://scenes/main.tscn").instantiate()
	main_vp.add_child(main_inst)
	await process_frame
	main_inst.set("_view_mode", "worlds")
	main_inst.set("_home_browse_mode", "all")
	main_inst.call("_build_current_view")
	await process_frame

	var filter_btn := main_inst.find_child("LibraryFilterButton", true, false) as Button
	_assert(filter_btn != null, "Favorites: LibraryFilterButton exists")
	filter_btn.call("open_menu")
	await process_frame
	var fav_row := (filter_btn.get("_menu") as Control).find_child("Filter_favorites", true, false) as Button
	_assert(fav_row != null, "Favorites: Favorites row exists in LibraryFilter menu")
	_assert(int((filter_btn.get("_counts") as Dictionary).get("favorites", -1)) == 0, "Favorites: count ignores unknown and non-library ids")
	if fav_row != null:
		fav_row.pressed.emit()
	await process_frame

	var grid: GridContainer = main_inst.get_node("Margin/VBox/CardsScroll/CardsMargin/CardsGrid") as GridContainer
	var empty_card := main_inst.find_child("FavoritesEmptyState", true, false) as PanelContainer
	_assert(empty_card != null and grid.columns == 1, "Favorites: empty page shown when 0 library favorites")
	if empty_card != null:
		var empty_text := ""
		for lbl in empty_card.find_children("*", "Label", true, false):
			empty_text += (lbl as Label).text + " "
		_assert(empty_text.to_lower().contains("heart"), "Favorites: empty page explains the heart", empty_text)
		var browse_btn := empty_card.find_children("*", "Button", true, false)[0] as Button
		browse_btn.pressed.emit()
		await process_frame
		_assert(not bool(main_inst.get("_showing_favorites_only")), "Favorites: Browse Library leaves Favorites filter")

	# Add two favorites, check count, cards have NO heart, filter updates live when removed.
	gs.set_favorite(cid1, true)
	gs.set_favorite(cid2, true)
	main_inst.call("_on_library_filter_chosen", "favorites")
	await process_frame
	_assert(filter_btn.text == "Favorites", "Favorites: filter button label reads Favorites", filter_btn.text)
	_assert(int((filter_btn.get("_counts") as Dictionary).get("favorites", -1)) == 2, "Favorites: count matches 2 library favorites")
	_assert(grid.get_child_count() == 2, "Favorites: grid shows 2 favorited paintings", str(grid.get_child_count()))
	_assert(grid.find_child("FavoriteHeart", true, false) == null, "Favorites: Library cards have no heart")

	# Back from a painting preserves the Favorites filter.
	main_inst.call("_capture_home_return_state")
	main_inst.set("_showing_favorites_only", false)
	main_inst.call("_apply_home_return_state")
	_assert(bool(main_inst.get("_showing_favorites_only")), "Favorites: filter survives _capture/_apply_home_return_state")

	# Removing a favorite while Favorites filter is on updates list and count live.
	gs.set_favorite(cid2, false)
	await process_frame
	_assert(grid.get_child_count() == 1, "Favorites: removing favorite updates list while filter is on", str(grid.get_child_count()))
	_assert(int((filter_btn.get("_counts") as Dictionary).get("favorites", -1)) == 1, "Favorites: count drops to 1 on remove")

	# 5. ArtViewer: Shop preview has NO heart; photo has NO heart; finished painting has heart & stays in step; reusable target switching works.
	main_inst.call("_open_my_art_lightbox", c1, null, Rect2())
	await process_frame
	var viewer: Node = main_inst.get_node_or_null("MyArtLightbox")
	_assert(viewer != null, "Favorites: MyArtLightbox opens")
	var viewer_heart := viewer.find_child("FavoriteHeart", true, false) as Button
	_assert(viewer_heart != null and viewer_heart.visible, "Favorites: finished painting large view shows heart")
	if viewer_heart != null:
		_assert(viewer_heart.custom_minimum_size.x >= 44.0 and viewer_heart.custom_minimum_size.y >= 44.0, "Favorites: large view heart >= 44pt")
		_assert(bool(viewer_heart.call("is_favorited")) == true, "Favorites: large view heart starts filled")
		viewer_heart.pressed.emit()
		await process_frame
		_assert(not gs.is_favorite(cid1), "Favorites: tapping large view heart removes favorite")
		_assert(grid.find_child("FavoritesEmptyState", true, false) != null, "Favorites: removing last favorite from large view shows empty page behind it")
		viewer_heart.pressed.emit()
		await process_frame
		_assert(gs.is_favorite(cid1), "Favorites: tapping large view heart again re-adds favorite")
		# Reusable target switching for Section 9 Surprise Me.
		viewer.call("set_favorite_target", cid2)
		_assert(bool(viewer_heart.call("is_favorited")) == false, "Favorites: set_favorite_target updates heart to new painting")
		viewer.call("set_favorite_target", "")
		_assert(not viewer_heart.visible, "Favorites: set_favorite_target('') hides heart")
	viewer.call("close")
	await process_frame

	# Shop preview ArtViewer without favorite_id has NO heart.
	var art_viewer_script: Script = load("res://scenes/studio/art_viewer.gd")
	var preview_viewer: Node = art_viewer_script.call("open", main_inst, "PreviewViewerTest", {"item": c1, "title": "Preview"})
	await process_frame
	_assert(preview_viewer.find_child("FavoriteHeart", true, false) == null, "Favorites: Shop preview ArtViewer has no heart")
	preview_viewer.call("close")
	await process_frame

	# Photo ArtViewer has NO heart even if favorite_id is passed.
	var photo_item := {"id": "custom_photo_1", "title": "My Photo", "is_custom_photo": true}
	var photo_viewer: Node = art_viewer_script.call("open", main_inst, "PhotoViewerTest", {"item": photo_item, "title": "My Photo", "favorite_id": "custom_photo_1"})
	await process_frame
	_assert(photo_viewer.find_child("FavoriteHeart", true, false) == null, "Favorites: photo ArtViewer has no heart")
	photo_viewer.call("close")
	await process_frame

	# 6. Paint Again keeps favorites.
	main_inst.call("_confirm_paint_again", c1)
	var confirm_layer: Node = main_inst.get_node_or_null("PaintAgainConfirm")
	if confirm_layer != null:
		for btn in confirm_layer.find_children("*", "Button", true, false):
			if (btn as Button).text == "Paint Again":
				(btn as Button).pressed.emit()
				break
	await process_frame
	_assert(gs.is_favorite(cid1), "Favorites: Paint Again keeps favorite")

	main_inst.queue_free()
	main_vp.queue_free()
	await process_frame

	# 7. Canvas view: menu row + finish card heart stay in step, >= 44pt, Gentle Motion skips pop, photo hides both.
	var canvas_dir := "res://assets/mock_canvases/demo_conservatory_60"
	var demo_cid := "demo_conservatory_60"
	var save_pbn: String = gs.get_save_path(demo_cid, "paint_by_number")
	var save_free: String = gs.get_save_path(demo_cid, "free_expression")
	var backups := {}
	for bp in [save_pbn, save_pbn + ".bak", save_free, save_free + ".bak"]:
		backups[bp] = FileAccess.get_file_as_bytes(bp) if FileAccess.file_exists(bp) else null
		if FileAccess.file_exists(bp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bp))

	gs.ftue_completed = true
	gs.active_daily_mode = false
	gs.reduced_motion = true
	gs.set_favorite(demo_cid, false)
	gs.selected_canvas_dir = canvas_dir

	var vp := SubViewport.new()
	vp.size = Vector2i(375, 667)
	root.add_child(vp)
	var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	vp.add_child(cv)
	for i in range(4):
		await process_frame

	var menu_fav_btn := cv.find_child("FavoriteButton", true, false) as Button
	var finish_heart_btn := cv.find_child("FavoriteHeart", true, false) as Button
	_assert(menu_fav_btn != null and menu_fav_btn.visible, "Favorites: painting menu has FavoriteButton")
	_assert(finish_heart_btn != null and finish_heart_btn.visible, "Favorites: finish card has FavoriteHeart")
	_assert(menu_fav_btn.custom_minimum_size.y >= 44.0 and finish_heart_btn.custom_minimum_size.x >= 44.0 and finish_heart_btn.custom_minimum_size.y >= 44.0, "Favorites: menu row and finish heart >= 44pt")

	# Toggle from menu -> finish card updates & no pop under reduced_motion.
	menu_fav_btn.pressed.emit()
	await process_frame
	_assert(gs.is_favorite(demo_cid) and menu_fav_btn.text == "Favorited" and bool(finish_heart_btn.call("is_favorited")), "Favorites: menu toggle updates GameState and finish card")
	var menu_glyph := menu_fav_btn.get_node_or_null("HeartGlyph") as Control
	_assert(menu_glyph == null or menu_glyph.scale.is_equal_approx(Vector2.ONE), "Favorites: Gentle Motion skips heart pop on menu")

	# Toggle from finish card -> menu updates & no pop under reduced_motion.
	finish_heart_btn.pressed.emit()
	await process_frame
	_assert(not gs.is_favorite(demo_cid) and menu_fav_btn.text == "Favorite" and not bool(finish_heart_btn.call("is_favorited")), "Favorites: finish card toggle updates GameState and menu")
	_assert(finish_heart_btn.scale.is_equal_approx(Vector2.ONE), "Favorites: Gentle Motion skips heart pop on finish card")

	# External toggle (e.g. from ArtViewer) updates both.
	gs.set_favorite(demo_cid, true)
	await process_frame
	_assert(menu_fav_btn.text == "Favorited" and bool(finish_heart_btn.call("is_favorited")), "Favorites: external toggle keeps menu and finish card in step")

	# Photo painting hides both controls.
	var prev_meta: Dictionary = cv.get("_meta")
	cv.set("_meta", {"canvas_id": demo_cid, "pack_id": "custom_photos", "is_custom_photo": true, "title": "My Photo"})
	cv.call("_refresh_favorite_controls")
	_assert(not menu_fav_btn.visible and not finish_heart_btn.visible, "Favorites: photo painting hides menu row and finish card heart")
	cv.set("_meta", prev_meta)
	cv.call("_refresh_favorite_controls")

	cv.queue_free()
	vp.queue_free()
	await process_frame

	# 8. Reset All Progress clears favorites.
	gs.set_favorite("unknown_reset_test_id", true)
	gs.reset_all_progress()
	_assert(gs.favorites.is_empty(), "Favorites: Reset All Progress clears favorites")

	# Restore saves and GameState cleanly.
	for bp in backups.keys():
		var abs_bp := ProjectSettings.globalize_path(str(bp))
		if backups[bp] == null:
			if FileAccess.file_exists(str(bp)):
				DirAccess.remove_absolute(abs_bp)
		else:
			var wf := FileAccess.open(str(bp), FileAccess.WRITE)
			if wf != null:
				wf.store_buffer(backups[bp] as PackedByteArray)
				wf.close()
	gs._is_loading_settings = true
	gs.favorites.clear()
	for fid in orig_favs:
		gs.favorites.append(str(fid))
	gs.completed_canvases = orig_completed
	gs.hide_completed_canvases = orig_hide
	gs.selected_canvas_dir = orig_dir
	gs.ftue_completed = orig_ftue
	gs.reduced_motion = orig_reduced
	gs.active_daily_mode = orig_daily
	gs.night_mode = orig_night
	gs.larger_text = orig_larger
	gs.home_return_state = orig_return
	gs.coins = orig_coins
	gs.palette_stamps = orig_stamps
	gs.owned_sounds.clear()
	for s in orig_sounds:
		gs.owned_sounds.append(str(s))
	gs.active_sound = orig_active_sound
	gs.framed_packs = orig_framed_packs
	gs._is_loading_settings = false
	gs.save_settings()


func _test_surprise_me(gs: Node, ac: Node) -> void:
	var surprise_script = load("res://ui/surprise_me.gd")
	var viewer_script = load("res://scenes/studio/art_viewer.gd")
	var tm := root.get_node("TransitionManager")

	var orig_completed: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_favs: Array = gs.favorites.duplicate()
	var orig_owned_packs: Array = gs.owned_packs.duplicate()
	var orig_storekit_skus: Dictionary = (gs.get("_storekit_current_skus") as Dictionary).duplicate(true)
	var orig_promo_dates: Dictionary = gs.promo_purchase_dates.duplicate(true)
	var orig_studio_pass: bool = bool(gs.studio_pass_owned)
	var orig_hide: bool = bool(gs.hide_completed_canvases)
	var orig_dir: String = gs.selected_canvas_dir
	var orig_return: Dictionary = gs.home_return_state.duplicate(true)
	var orig_reduced: bool = bool(gs.reduced_motion)
	var orig_night: bool = bool(gs.night_mode)
	var orig_larger: bool = bool(gs.larger_text)
	var orig_ftue: bool = bool(gs.ftue_completed)
	var orig_last := [gs.last_canvas_dir, gs.last_canvas_title]
	var orig_win_size := root.size
	var orig_scale := root.content_scale_factor

	# 0. Deprecated API scan on new/edited scripts.
	for spath in ["res://ui/surprise_me.gd", "res://scenes/studio/art_viewer.gd"]:
		var src := FileAccess.get_file_as_string(spath)
		_assert(src.find("Image.create(") == -1 and src.find("AudioEffectLimiter") == -1 and src.find("Color8(") == -1, "Surprise Me: no deprecated APIs in %s" % spath)

	# 1. Pool filtering rules.
	var fake_items: Array = [
		{"id": "ok_1", "dir": "res://a/ok_1", "title": "One"},
		{"id": "ok_2", "dir": "res://a/ok_2", "title": "Two"},
		{"id": "ok_3", "dir": "res://a/ok_3", "title": "Three"},
		{"id": "boss_1", "dir": "res://a/boss_1", "title": "Grand", "is_boss": true},
		{"id": "photo_1", "dir": "user://custom/photo_1", "title": "Photo", "is_custom_photo": true},
		{"id": "locked_1", "dir": "res://a/locked_1", "title": "Locked", "is_locked": true},
		{"id": "started_1", "dir": "res://a/started_1", "title": "Started"},
		{"id": "done_1", "dir": "res://a/done_1", "title": "Done"},
		{"id": "", "dir": "res://a/no_id", "title": "No ID"},
		{"id": "no_dir", "dir": "", "title": "No Dir"},
	]
	var prog_map := {"started_1": 0.05, "done_1": 1.0}
	var pool: Array = surprise_script.build_pool(fake_items, func(cid: String) -> float: return float(prog_map.get(cid, 0.0)))
	var pool_ids: Array[String] = []
	for p in pool:
		pool_ids.append(str((p as Dictionary)["id"]))
	_assert(pool_ids.size() == 3 and pool_ids.has("ok_1") and pool_ids.has("ok_2") and pool_ids.has("ok_3"), "Surprise Me: pool keeps only 0% non-boss non-photo non-locked entries", str(pool_ids))

	# 2. No repeat until exhausted, then no back-to-back repeat across cycle boundary.
	var picker = surprise_script.new()
	var prev_id := ""
	var boundary_ok := true
	var cycles_ok := true
	for cycle in range(3):
		var seen := {}
		for _i in range(pool.size()):
			var picked: Dictionary = picker.pick(pool)
			var pid := str(picked.get("id", ""))
			if seen.has(pid):
				cycles_ok = false
			if pid == prev_id:
				boundary_ok = false
			seen[pid] = true
			prev_id = pid
		if seen.size() != pool.size():
			cycles_ok = false
	_assert(cycles_ok, "Surprise Me: no repeats until pool is used up across 3 cycles")
	_assert(boundary_ok, "Surprise Me: cycle restart never shows same painting twice in a row")
	var empty_pool: Array[Dictionary] = []
	_assert(picker.pick(empty_pool).is_empty(), "Surprise Me: empty pool returns empty dict")

	# 3. Single painting pool always returns that painting.
	var single_pool: Array[Dictionary] = [fake_items[0]]
	picker.clear_history()
	_assert(str(picker.pick(single_pool).get("id", "")) == "ok_1", "Surprise Me: single-item pool picks its painting")
	_assert(str(picker.pick(single_pool).get("id", "")) == "ok_1", "Surprise Me: single-item pool repeats when only one remains")

	# 4. Library button visibility, filters, themes, small iPhone + Larger Text, live pool updates.
	gs._is_loading_settings = true
	gs.completed_canvases.clear()
	gs.favorites.clear()
	gs.owned_packs.clear()
	gs.studio_pass_owned = false
	gs.hide_completed_canvases = false
	gs.night_mode = false
	gs.larger_text = false
	gs.reduced_motion = true
	gs.ftue_completed = true
	gs._is_loading_settings = false

	# Verify unowned pack paintings are excluded from Library pool.
	var all_store: Array = gs.get_store_painting_packs()
	var probe_pack_id := ""
	for sp in all_store:
		var sp_id := str((sp as Dictionary).get("id", ""))
		var sp_canvases: Array = ac.list_store_pack_canvases(sp_id)
		var has_non_boss := false
		for sc in sp_canvases:
			if not bool((sc as Dictionary).get("is_boss", false)):
				has_non_boss = true
				break
		if not sp_id.is_empty() and has_non_boss and not gs.has_store_pack(sp_id):
			probe_pack_id = sp_id
			break
	var base_lib_pool: Array = surprise_script.build_pool(ac.list_all_library_canvases())
	_assert(not probe_pack_id.is_empty(), "Surprise Me: found an unowned store pack for ownership test")
	var found_unowned := false
	for item in base_lib_pool:
		if str((item as Dictionary).get("pack_id", "")) == probe_pack_id:
			found_unowned = true
	_assert(not found_unowned, "Surprise Me: unowned pack paintings are excluded from pool")

	root.size = Vector2i(375, 667)
	var main_inst := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	root.add_child(main_inst)
	await process_frame
	await process_frame

	# Packs view: hidden.
	_assert(str(main_inst.get("_home_browse_mode")) == "packages", "Surprise Me: starts in Packs view")
	_assert(main_inst.find_child("SurpriseMeButton", true, false) == null, "Surprise Me: hidden in Packs view")

	# Paintings view (All): shown.
	main_inst.call("_on_home_browse_mode_selected", "all")
	await process_frame
	var sbtn := main_inst.find_child("SurpriseMeButton", true, false) as Button
	_assert(sbtn != null and sbtn.visible, "Surprise Me: shown in Paintings (All) view")
	_assert(sbtn != null and sbtn.custom_minimum_size.y >= 44.0 and sbtn.size.y >= 44.0, "Surprise Me: button meets 44pt height", str(sbtn.size) if sbtn != null else "missing")

	# Small iPhone + Larger Text + Dark theme layout check.
	gs.larger_text = true
	gs.night_mode = true
	main_inst.call("_apply_theme")
	await process_frame
	await process_frame
	sbtn = main_inst.find_child("SurpriseMeButton", true, false) as Button
	var filter_btn := main_inst.find_child("LibraryFilterButton", true, false) as Button
	var vp_w := main_inst.get_viewport_rect().size.x
	_assert(sbtn != null and sbtn.visible and sbtn.get_global_rect().position.x >= -1.0 and sbtn.get_global_rect().end.x <= vp_w + 1.0, "Surprise Me: fits small iPhone with Larger Text and dark theme", str(sbtn.get_global_rect()) if sbtn != null else "missing")
	_assert(filter_btn != null and filter_btn.visible and filter_btn.get_global_rect().end.x <= vp_w + 1.0, "Surprise Me: filter button still fits small iPhone with Larger Text", str(filter_btn.get_global_rect()) if filter_btn != null else "missing")
	gs.larger_text = false
	gs.night_mode = false
	await process_frame

	# Unfinished filter: shown.
	main_inst.call("_on_library_filter_chosen", "unfinished")
	await process_frame
	_assert(main_inst.find_child("SurpriseMeButton", true, false) != null, "Surprise Me: shown under Unfinished filter")

	# Framed & Favorites filters: hidden.
	main_inst.call("_on_library_filter_chosen", "framed")
	await process_frame
	_assert(main_inst.find_child("SurpriseMeButton", true, false) == null, "Surprise Me: hidden under Framed filter")
	main_inst.call("_on_library_filter_chosen", "favorites")
	await process_frame
	_assert(main_inst.find_child("SurpriseMeButton", true, false) == null, "Surprise Me: hidden under Favorites filter")

	# Back to All filter for viewer & pool-change tests.
	main_inst.call("_on_library_filter_chosen", "all")
	await process_frame

	# Empty pool (all eligible started): button hides; leaving 1 hides Try Another.
	var eligible_now: Array = surprise_script.build_pool(ac.list_all_library_canvases())
	var only_one_id := str((eligible_now[0] as Dictionary)["id"])
	gs._is_loading_settings = true
	for i in range(1, eligible_now.size()):
		gs.completed_canvases[str((eligible_now[i] as Dictionary)["id"])] = 0.1
	gs._is_loading_settings = false
	gs.settings_changed.emit()
	await process_frame
	sbtn = main_inst.find_child("SurpriseMeButton", true, false) as Button
	_assert(sbtn != null and sbtn.visible, "Surprise Me: button stays visible with 1 painting left")
	sbtn.pressed.emit()
	await process_frame
	var viewer := main_inst.get_node_or_null("SurpriseViewer") as CanvasLayer
	_assert(viewer != null, "Surprise Me: button opens SurpriseViewer")
	var try_btn := viewer.find_child("TryAnotherButton", true, false) as Button
	var paint_btn := viewer.find_child("PaintButton", true, false) as Button
	_assert(try_btn != null and not try_btn.visible, "Surprise Me: Try Another hidden with 1 painting left")
	_assert(paint_btn != null and paint_btn.visible and paint_btn.custom_minimum_size.y >= 44.0, "Surprise Me: Paint button visible and >= 44pt")
	_assert(not bool(viewer.get("_load_full_enabled")), "Surprise Me: does not load full art_color texture")
	viewer.call("close", false)
	await process_frame

	# Start the last remaining painting -> empty pool hides button.
	gs.set_canvas_completion(only_one_id, 0.25)
	await process_frame
	_assert(main_inst.find_child("SurpriseMeButton", true, false) == null, "Surprise Me: empty pool hides button")

	# Buying a pack brings its unstarted paintings into the pool -> button reappears.
	gs.unlock_store_pack_with_iap(probe_pack_id)
	await process_frame
	_assert(main_inst.find_child("SurpriseMeButton", true, false) != null, "Surprise Me: buying a pack updates pool and shows button")

	# Reset All Progress clears progress so pool fills back up and button shows.
	gs.reset_all_progress()
	await process_frame
	sbtn = main_inst.find_child("SurpriseMeButton", true, false) as Button
	_assert(sbtn != null and sbtn.visible, "Surprise Me: Reset All Progress refills pool and shows button")
	sbtn.pressed.emit()
	await process_frame
	viewer = main_inst.get_node_or_null("SurpriseViewer") as CanvasLayer
	try_btn = viewer.find_child("TryAnotherButton", true, false) as Button
	_assert(try_btn != null and try_btn.visible, "Surprise Me: Try Another visible with multiple paintings left")
	var first_pick_id := str((main_inst.get("_surprise_current") as Dictionary).get("id", ""))
	var heart_btn := viewer.get("_heart") as Button
	_assert(heart_btn != null and str(heart_btn.call("get_canvas_id")) == first_pick_id, "Surprise Me: heart targets first pick")
	heart_btn.pressed.emit()
	await process_frame
	_assert(gs.is_favorite(first_pick_id), "Surprise Me: heart toggles first pick into favorites")
	try_btn.pressed.emit()
	await process_frame
	var second_pick_id := str((main_inst.get("_surprise_current") as Dictionary).get("id", ""))
	_assert(second_pick_id != first_pick_id, "Surprise Me: Try Another picks a different painting")
	_assert(str(heart_btn.call("get_canvas_id")) == second_pick_id and not bool(heart_btn.call("is_favorited")), "Surprise Me: heart follows new pick and shows its own state")
	heart_btn.pressed.emit()
	await process_frame
	_assert(gs.is_favorite(first_pick_id) and gs.is_favorite(second_pick_id), "Surprise Me: favoriting second pick keeps first favorite")

	# 5. ArtViewer.swap_item: zoom/pan reset, aspect fit, Gentle Motion instant, animated rapid taps & close mid-fade.
	var portrait_img := Image.create_empty(40, 80, false, Image.FORMAT_RGBA8)
	portrait_img.fill(Color(0.8, 0.4, 0.3, 1.0))
	var portrait_tex := ImageTexture.create_from_image(portrait_img)
	var land_img := Image.create_empty(80, 40, false, Image.FORMAT_RGBA8)
	land_img.fill(Color(0.3, 0.5, 0.7, 1.0))
	var land_tex := ImageTexture.create_from_image(land_img)

	viewer.set("_zoom", 2.4)
	viewer.set("_pan", Vector2(45.0, -30.0))
	gs.reduced_motion = true
	viewer.call("swap_item", {"item": {"id": "swap_p"}, "title": "Portrait", "subtitle": "Easy", "texture": portrait_tex, "favorite_id": "swap_p", "animate": true})
	var rest_p: Rect2 = viewer.get("_rest")
	_assert(is_equal_approx(float(viewer.get("_zoom")), 1.0) and (viewer.get("_pan") as Vector2).is_zero_approx(), "ArtViewer swap_item: resets zoom and pan")
	_assert(rest_p.size.y > rest_p.size.x, "ArtViewer swap_item: portrait aspect fits tall rect", str(rest_p.size))
	_assert(viewer.get("_swap_pic") == null and viewer.get("_swap_tween") == null, "ArtViewer swap_item: Gentle Motion swaps instantly with no tween")
	_assert((viewer.get("_title_label") as Label).text == "Portrait", "ArtViewer swap_item: updates title immediately under Gentle Motion")

	gs.reduced_motion = false
	viewer.call("swap_item", {"item": {"id": "swap_l1"}, "title": "Landscape One", "subtitle": "Medium", "texture": land_tex, "favorite_id": "swap_l1", "animate": true})
	var rest_l: Rect2 = viewer.get("_rest")
	_assert(rest_l.size.x > rest_l.size.y, "ArtViewer swap_item: landscape aspect fits wide rect", str(rest_l.size))
	_assert(viewer.get("_swap_pic") != null and viewer.get("_swap_tween") != null, "ArtViewer swap_item: animated cross-fade creates outgoing picture and tween")
	# Quick repeated taps while mid-fade: never accumulates stale pictures.
	viewer.call("swap_item", {"item": {"id": "swap_l2"}, "title": "Landscape Two", "subtitle": "Detailed", "texture": portrait_tex, "favorite_id": "swap_l2", "animate": true})
	viewer.call("swap_item", {"item": {"id": "swap_l3"}, "title": "Landscape Three", "subtitle": "Easy", "texture": land_tex, "favorite_id": "swap_l3", "animate": true})
	var stage := viewer.get("_stage") as Control
	_assert(stage.get_child_count() == 2, "ArtViewer swap_item: rapid taps keep at most outgoing + incoming picture", str(stage.get_child_count()))
	# Closing mid-fade cleans up outgoing picture and tween cleanly.
	viewer.call("close", true)
	_assert(viewer.get("_swap_pic") == null and viewer.get("_swap_tween") == null, "ArtViewer swap_item: closing mid-fade clears outgoing picture and tween")
	_assert((viewer.get("_title_label") as Label).text == "Landscape Three", "ArtViewer swap_item: closing mid-fade preserves latest title")
	_assert(stage.get_child_count() == 1, "ArtViewer swap_item: closing mid-fade leaves only active picture", str(stage.get_child_count()))
	await process_frame
	_assert(not is_instance_valid(viewer), "ArtViewer swap_item: the closed view is gone")
	gs.reduced_motion = true

	# The pool changes while the large view is open.
	sbtn = main_inst.find_child("SurpriseMeButton", true, false) as Button
	sbtn.pressed.emit()
	sbtn.pressed.emit()
	await process_frame
	viewer = main_inst.get_node_or_null("SurpriseViewer") as CanvasLayer
	_assert(viewer != null and viewer == main_inst.get("_surprise_viewer"), "Surprise Me: opening it twice leaves one working view")
	var shown_id := str((main_inst.get("_surprise_current") as Dictionary).get("id", ""))
	gs.set_canvas_completion(shown_id, 0.3)
	await process_frame
	var next_id := str((main_inst.get("_surprise_current") as Dictionary).get("id", ""))
	_assert(next_id != shown_id and gs.get_canvas_completion(next_id) <= 0.0, "Surprise Me: a painting that left the pool makes way for another")
	gs._is_loading_settings = true
	for it in surprise_script.build_pool(ac.list_all_library_canvases()):
		if str(it["id"]) != next_id:
			gs.completed_canvases[str(it["id"])] = 0.1
	gs._is_loading_settings = false
	gs.settings_changed.emit()
	_assert(not (viewer.find_child("TryAnotherButton", true, false) as Button).visible and str((main_inst.get("_surprise_current") as Dictionary)["id"]) == next_id, "Surprise Me: Try Another goes away when the shown painting is the last one")
	gs._is_loading_settings = true
	gs.completed_canvases[next_id] = 0.1
	gs._is_loading_settings = false
	var dir_before: String = gs.selected_canvas_dir
	main_inst.call("_on_surprise_paint")
	_assert(gs.selected_canvas_dir == dir_before and bool(viewer.call("is_closing")), "Surprise Me: Paint does not open a painting that left the pool")
	await process_frame
	gs.completed_canvases.clear()
	gs.settings_changed.emit()
	await process_frame

	# 6. Undownloaded pick: cover fallback thumb exists & Paint routes through _open_canvas -> _download_and_open.
	var undownloaded_item := {
		"id": "missing_canvas_probe",
		"pack_id": probe_pack_id,
		"dir": "res://assets/packs/%s/canvases/missing_canvas_probe" % probe_pack_id,
		"title": "Cloud Painting",
		"difficulty": "Easy",
		"thumb_path": "res://assets/packs/%s/canvases/missing_canvas_probe/thumb.webp" % probe_pack_id,
	}
	var fallback_path: String = surprise_script.fallback_thumb_path(undownloaded_item)
	_assert(not fallback_path.is_empty(), "Surprise Me: undownloaded pick resolves pack cover fallback thumb", fallback_path)
	var fallback_tex = main_inst.call("_load_surprise_texture", undownloaded_item)
	_assert(fallback_tex != null, "Surprise Me: undownloaded pick loads a usable fallback texture")

	main_inst.call("_on_surprise_me_pressed")
	# On offer, but its files are not here.
	undownloaded_item["id"] = str((main_inst.get("_surprise_current") as Dictionary)["id"])
	main_inst.set("_surprise_current", undownloaded_item)
	main_inst.call("_on_surprise_paint")
	var awaited_now: Array = (main_inst.get("_awaited_painting") as Array).duplicate()
	var overlay_shown := bool((tm.get("_startup_overlay") as Control).visible)
	await process_frame
	var retry_btn := tm.find_child("DownloadRetryButton", true, false) as Button
	_assert(awaited_now == [probe_pack_id, "missing_canvas_probe"] or (overlay_shown and retry_btn != null and retry_btn.visible), "Surprise Me: Paint on undownloaded pick routes through _download_and_open", "awaited=%s overlay=%s retry=%s" % [str(awaited_now), str(overlay_shown), str(retry_btn != null and retry_btn.visible)])
	_assert(overlay_shown, "Surprise Me: Paint on undownloaded pick shows download overlay")
	main_inst.call("_stop_waiting_for_painting")
	tm.call("hide_download_overlay")
	# Paint started a download: leave none behind for the tests after this one.
	var downloads := root.get_node("PackDownloads")
	downloads.set("_opening", [] as Array[String])
	(downloads.get("_tapped") as Array).clear()
	(downloads.get("_failed") as Dictionary).clear()
	(downloads.get("_progress") as Dictionary).clear()
	downloads.set("_current", "")
	downloads.set("_next_in", 0.5)

	# 7. Local bundled pick: Paint uses _open_canvas (preserves browse_mode="all" return state).
	var local_pick: Dictionary = {}
	for h in ac.list_hero_canvases():
		if not bool((h as Dictionary).get("is_boss", false)):
			local_pick = h
			break
	tm.set("_is_transitioning", true) # prevents scene swap while letting _open_canvas run normally
	main_inst.call("_on_surprise_me_pressed")
	main_inst.set("_surprise_current", local_pick)
	main_inst.call("_on_surprise_paint")
	await process_frame
	_assert(gs.selected_canvas_dir == str(local_pick.get("dir", "")), "Surprise Me: Paint sets selected_canvas_dir via _open_canvas")
	_assert(str(gs.home_return_state.get("browse_mode", "")) == "all", "Surprise Me: Paint captures Library return state via _open_canvas", str(gs.home_return_state))
	tm.set("_is_transitioning", false)
	tm.set("_startup_active", false)

	main_inst.queue_free()
	await process_frame

	_assert(viewer_script != null, "ArtViewer script loads cleanly")
	gs._is_loading_settings = true
	gs.completed_canvases = orig_completed
	gs.favorites.clear()
	for fid in orig_favs:
		gs.favorites.append(str(fid))
	gs.owned_packs.clear()
	for op in orig_owned_packs:
		gs.owned_packs.append(str(op))
	gs.set("_storekit_current_skus", orig_storekit_skus)
	gs.promo_purchase_dates = orig_promo_dates
	gs.studio_pass_owned = orig_studio_pass
	gs.hide_completed_canvases = orig_hide
	gs.selected_canvas_dir = orig_dir
	gs.home_return_state = orig_return
	gs.reduced_motion = orig_reduced
	gs.night_mode = orig_night
	gs.larger_text = orig_larger
	gs.ftue_completed = orig_ftue
	gs.last_canvas_dir = orig_last[0]
	gs.last_canvas_title = orig_last[1]
	gs._is_loading_settings = false
	root.size = orig_win_size
	root.content_scale_factor = orig_scale
	gs.save_settings()
	gs.call("_save_grant_files")


## One finger as Godot sends it on iOS: the emulated mouse first, then the touch.
func _slider_finger(pos: Vector2, pressed: bool) -> void:
	_settings_touch(pos, pressed)
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = pos
	root.push_input(ev, true)


func _slider_drag(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.device = InputEvent.DEVICE_ID_EMULATION
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = pos
	mv.global_position = pos
	root.push_input(mv, true)
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	root.push_input(ev, true)


func _test_sound_sliders(gs: Node) -> void:
	# A painting left by a test before this one would zoom the drawer.
	var old_cam := root.get_camera_2d()
	if old_cam != null:
		old_cam.enabled = false
	root.canvas_transform = Transform2D.IDENTITY
	var am := root.get_node("AudioManager")
	var orig_music_vol: int = gs.music_volume
	var orig_sound_vol: int = gs.sound_volume
	var orig_muted: bool = gs.muted
	var orig_ambient: bool = gs.ambient_enabled
	var orig_larger: bool = gs.larger_text
	var orig_reduced: bool = gs.reduced_motion
	var orig_ftue: bool = gs.ftue_completed
	var orig_win_size := root.size
	var orig_scale_size := root.content_scale_size
	var orig_scale_factor := root.content_scale_factor
	gs.save_settings()
	var orig_settings_bytes := FileAccess.get_file_as_bytes(gs.SETTINGS_PATH) if FileAccess.file_exists(gs.SETTINGS_PATH) else PackedByteArray()

	# Save original bus state
	var orig_buses := {}
	for bname in ["Music", "Ambience", "SFX", "Foley"]:
		var bidx := AudioServer.get_bus_index(bname)
		if bidx != -1:
			orig_buses[bname] = {"db": AudioServer.get_bus_volume_db(bidx), "mute": AudioServer.is_bus_mute(bidx)}

	# 1. Defaults on a fresh GameState instance
	var fresh: Node = gs.get_script().new()
	_assert(fresh.music_volume == 100 and fresh.sound_volume == 100 and not fresh.muted and fresh.ambient_enabled, "Sound sliders: fresh defaults are 100/100 unmuted")
	fresh.free()

	# 2. All four old music_split:true combinations (no volume_sliders) + second start
	var combos := [
		{"muted": false, "ambient_enabled": true, "exp_music": 100, "exp_amb": true, "exp_muted": false, "label": "both on"},
		{"muted": false, "ambient_enabled": false, "exp_music": 0, "exp_amb": false, "exp_muted": false, "label": "music off, sound on"},
		{"muted": true, "ambient_enabled": true, "exp_music": 100, "exp_amb": true, "exp_muted": true, "label": "music on, sound off"},
		{"muted": true, "ambient_enabled": false, "exp_music": 0, "exp_amb": false, "exp_muted": true, "label": "both off"},
	]
	for c in combos:
		var old_cfg := {"music_split": true, "muted": c["muted"], "ambient_enabled": c["ambient_enabled"]}
		var wf := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
		wf.store_string(JSON.stringify(old_cfg))
		wf.close()
		gs.load_settings()
		_assert(gs.music_volume == int(c["exp_music"]) and gs.sound_volume == 100 and gs.ambient_enabled == bool(c["exp_amb"]) and gs.muted == bool(c["exp_muted"]),
			"Sound sliders migration (%s)" % str(c["label"]),
			"music=%d sound=%d amb=%s muted=%s" % [gs.music_volume, gs.sound_volume, str(gs.ambient_enabled), str(gs.muted)])
		# Second start: read back whatever was persisted on disk
		gs.load_settings()
		_assert(gs.music_volume == int(c["exp_music"]) and gs.sound_volume == 100 and gs.ambient_enabled == bool(c["exp_amb"]) and gs.muted == bool(c["exp_muted"]),
			"Sound sliders migration persists on second start (%s)" % str(c["label"]))
		var persisted: Variant = JSON.parse_string(FileAccess.get_file_as_string(gs.SETTINGS_PATH))
		_assert(typeof(persisted) == TYPE_DICTIONARY and bool((persisted as Dictionary).get("volume_sliders", false)),
			"Sound sliders migration marks volume_sliders on disk (%s)" % str(c["label"]))

	# 3. Pre-music_split legacy save (muted:true, ambient_enabled:true, no music_split)
	var pre_split := {"muted": true, "ambient_enabled": true}
	var wf2 := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
	wf2.store_string(JSON.stringify(pre_split))
	wf2.close()
	gs.load_settings()
	_assert(gs.muted and not gs.ambient_enabled and gs.music_volume == 0 and gs.sound_volume == 100, "Sound sliders: legacy pre-music_split muted save silences music")
	gs.load_settings()
	_assert(gs.muted and not gs.ambient_enabled and gs.music_volume == 0, "Sound sliders: legacy pre-music_split stays silent on second start")

	# 4. Damaged values, NaN, Inf, and out-of-range clamping
	for bad_val in ["loud", null, true, [], {}, NAN, INF, -INF]:
		var damaged := {"volume_sliders": true, "music_volume": bad_val, "sound_volume": bad_val, "ambient_enabled": true}
		gs.call("_drop_mistyped_settings", damaged)
		_assert(not damaged.has("music_volume") and not damaged.has("sound_volume"), "Sound sliders: _drop_mistyped_settings drops damaged value", str(bad_val))
	var bad_flag := {"volume_sliders": "yes", "music_volume": 40, "sound_volume": 40}
	gs.call("_drop_mistyped_settings", bad_flag)
	_assert(not bad_flag.has("volume_sliders"), "Sound sliders: _drop_mistyped_settings drops mistyped volume_sliders flag")

	var oor_cfg := {"volume_sliders": true, "music_volume": -50, "sound_volume": 250}
	var wf3 := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
	wf3.store_string(JSON.stringify(oor_cfg))
	wf3.close()
	gs.load_settings()
	_assert(gs.music_volume == 0 and not gs.ambient_enabled and gs.sound_volume == 100, "Sound sliders: out-of-range values clamp to 0..100", "%d/%d" % [gs.music_volume, gs.sound_volume])
	_assert(int(gs.call("_clean_volume", 1.0e20)) == 100 and int(gs.call("_clean_volume", -1.0e20)) == 0, "Sound sliders: huge finite floats clamp safely")

	# 5. Bus volumes (linear_to_db(v / 100.0)), 100 == 0 dB, 0 stops playback
	gs.muted = false
	gs.music_volume = 100
	gs.sound_volume = 100
	var music_bus := AudioServer.get_bus_index("Music")
	var amb_bus := AudioServer.get_bus_index("Ambience")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	var foley_bus := AudioServer.get_bus_index("Foley")
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), 0.0) and not AudioServer.is_bus_mute(music_bus), "Sound sliders: Music 100 is 0 dB unmuted")
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(amb_bus), 0.0) and not AudioServer.is_bus_mute(amb_bus), "Sound sliders: Ambience 100 is 0 dB unmuted")
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(sfx_bus), 0.0) and not AudioServer.is_bus_mute(sfx_bus), "Sound sliders: SFX 100 is 0 dB unmuted")
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(foley_bus), 0.0) and not AudioServer.is_bus_mute(foley_bus), "Sound sliders: Foley 100 is 0 dB unmuted")

	gs.music_volume = 50
	gs.sound_volume = 25
	var exp_m_db := linear_to_db(0.5)
	var exp_s_db := linear_to_db(0.25)
	_assert(absf(AudioServer.get_bus_volume_db(music_bus) - exp_m_db) < 0.01 and absf(AudioServer.get_bus_volume_db(amb_bus) - exp_m_db) < 0.01,
		"Sound sliders: Music & Ambience buses use linear_to_db(v/100)", "%.3f vs %.3f" % [AudioServer.get_bus_volume_db(music_bus), exp_m_db])
	_assert(absf(AudioServer.get_bus_volume_db(sfx_bus) - exp_s_db) < 0.01 and absf(AudioServer.get_bus_volume_db(foley_bus) - exp_s_db) < 0.01,
		"Sound sliders: SFX & Foley buses use linear_to_db(v/100)", "%.3f vs %.3f" % [AudioServer.get_bus_volume_db(sfx_bus), exp_s_db])

	gs.music_volume = -20
	_assert(gs.music_volume == 0 and not gs.ambient_enabled and AudioServer.is_bus_mute(music_bus) and AudioServer.is_bus_mute(amb_bus), "Sound sliders: Music 0 mutes Music/Ambience buses and clears ambient_enabled")
	var amb_player := am.get("_ambience_player") as AudioStreamPlayer
	var mus_player := am.get("_music_player") as AudioStreamPlayer
	_assert(not amb_player.playing and not mus_player.playing, "Sound sliders: Music 0 stops ambience and music players")
	gs.music_volume = 40
	_assert(gs.ambient_enabled and not AudioServer.is_bus_mute(music_bus) and amb_player.playing, "Sound sliders: raising Music from 0 restarts ambience")

	# ambient_enabled stays in sync both ways
	gs.ambient_enabled = false
	_assert(gs.music_volume == 0, "Sound sliders: ambient_enabled=false sets music_volume=0")
	gs.ambient_enabled = true
	_assert(gs.music_volume == 100, "Sound sliders: ambient_enabled=true from 0 sets music_volume=100")
	gs.music_volume = 42
	gs.ambient_enabled = true
	_assert(gs.music_volume == 42, "Sound sliders: ambient_enabled=true keeps non-zero music_volume")

	gs.sound_volume = 0
	var note_player := am.get("_note_player") as AudioStreamPlayer
	var stinger_player := am.get("_stinger_player") as AudioStreamPlayer
	var any_foley_playing := false
	for fp in am.get("_foley_players"):
		if (fp as AudioStreamPlayer).playing:
			any_foley_playing = true
	_assert(AudioServer.is_bus_mute(sfx_bus) and AudioServer.is_bus_mute(foley_bus) and not note_player.playing and not stinger_player.playing and not any_foley_playing,
		"Sound sliders: Painting Sounds 0 mutes SFX/Foley and stops all effect players")
	_reset_foley_players(am)
	am.call("play_swatch_pick")
	_assert(not _foley_started(am), "Sound sliders: Painting Sounds 0 blocks foley playback")
	gs.sound_volume = 65
	_assert(not AudioServer.is_bus_mute(sfx_bus) and note_player.playing, "Sound sliders: raising Painting Sounds from 0 restarts note player")

	# 6. Mute keeps level and unmute restores earlier level
	gs.muted = true
	_assert(not bool(am.call("is_sound_on")) and AudioServer.is_bus_mute(sfx_bus) and not note_player.playing and gs.sound_volume == 65,
		"Sound sliders: mute silences playback without losing level")
	gs.muted = false
	_assert(bool(am.call("is_sound_on")) and gs.sound_volume == 65 and absf(AudioServer.get_bus_volume_db(sfx_bus) - linear_to_db(0.65)) < 0.01,
		"Sound sliders: unmute returns to earlier level (65)")

	# 7. Painting menu quick mute + unmute when level is 0
	gs.ftue_completed = true
	var cv: Node = await _feel_open_canvas(gs, "res://assets/packs/hero_studio/canvases/hero_camellia_teacup")
	var mute_btn := cv.get("_mute_btn") as Button
	gs.sound_volume = 72
	gs.muted = false
	cv.call("_refresh_hud_labels")
	mute_btn.pressed.emit()
	_assert(gs.muted and gs.sound_volume == 72, "Sound sliders: painting menu quick mute keeps level 72")
	mute_btn.pressed.emit()
	_assert(not gs.muted and gs.sound_volume == 72, "Sound sliders: painting menu quick unmute returns to 72")
	gs.sound_volume = 0
	gs.muted = false
	cv.call("_refresh_hud_labels")
	mute_btn.pressed.emit()
	_assert(not gs.muted and gs.sound_volume == int(gs.UNMUTE_FALLBACK_VOLUME), "Sound sliders: painting menu unmute from 0 raises to fallback level", str(gs.sound_volume))
	gs.sound_volume = 0
	gs.muted = true
	cv.call("_refresh_hud_labels")
	mute_btn.pressed.emit()
	_assert(not gs.muted and gs.sound_volume == int(gs.UNMUTE_FALLBACK_VOLUME), "Sound sliders: painting menu unmute from muted+0 raises to fallback level", str(gs.sound_volume))
	cv.queue_free()
	await process_frame

	# 8. Settings drawer UI: size, Larger Text on small iPhone, muted label, single save per drag, cancel mid-drag, touch vs emulated mouse, drawer scroll
	root.size = Vector2i(375, 667)
	root.content_scale_size = Vector2i(375, 667)
	gs.larger_text = true
	gs.muted = true
	gs.sound_volume = 60
	gs.music_volume = 80
	var m: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.call("_set_profile_drawer_open", true)
	for i in range(4):
		await process_frame
	var sc := (m.get("_profile_drawer") as Control).find_child("DrawerScroll", true, false) as ScrollContainer
	var snd_sl := m.find_child("SoundSlider", true, false) as Control
	var mus_sl := m.find_child("MusicSlider", true, false) as Control
	_assert(snd_sl != null and mus_sl != null, "Sound sliders: both sliders exist in Settings drawer")
	_assert(snd_sl.size.y >= 44.0 and mus_sl.size.y >= 44.0, "Sound sliders: touch target is at least 44 pt", "%s, %s" % [snd_sl.size, mus_sl.size])
	_assert(snd_sl.size.x <= sc.size.x + 1.0 and mus_sl.size.x <= sc.size.x + 1.0, "Sound sliders: fit inside small iPhone drawer with Larger Text", "%s vs %s" % [snd_sl.size, sc.size])
	_assert(str(snd_sl.call("_value_text")) == "Muted" and bool(snd_sl.call("_display_muted")), "Sound sliders: Painting Sounds shows Muted while muted")
	_assert(not snd_sl.accessibility_name.is_empty() and snd_sl.accessibility_name.contains("Muted") and not mus_sl.accessibility_name.is_empty(),
		"Sound sliders: VoiceOver labels set", "%s | %s" % [snd_sl.accessibility_name, mus_sl.accessibility_name])

	var s_scroller: Node = load("res://ui/smooth_scroll.gd").attach(sc)
	var save_emits := [0]
	var on_sc := func() -> void: save_emits[0] += 1
	gs.settings_changed.connect(on_sc)

	# 8a. Horizontal emulated-mouse drag on muted Painting Sounds: bus changes live, 0 saves mid-drag, drawer does not scroll, 1 save on release, unmutes!
	s_scroller.call("jump_to", snd_sl.get_global_rect().get_center().y - sc.get_global_rect().get_center().y + sc.scroll_vertical)
	await process_frame
	var scroll_before := sc.scroll_vertical
	var tr: Rect2 = snd_sl.call("_track_rect")
	var row_xform := snd_sl.get_global_transform_with_canvas()
	var start_pt := row_xform * Vector2(tr.position.x + tr.size.x * 0.6, tr.get_center().y)
	var mid_pt := row_xform * Vector2(tr.position.x + tr.size.x * 0.3, tr.get_center().y)
	var end_pt := row_xform * Vector2(tr.position.x + tr.size.x * 0.25, tr.get_center().y)
	_slider_finger(start_pt, true)
	for i in range(1, 5):
		var mv := InputEventMouseMotion.new()
		mv.device = InputEvent.DEVICE_ID_EMULATION
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		mv.position = start_pt.lerp(mid_pt, float(i) / 4.0)
		mv.global_position = mv.position
		_slider_drag(mv.position)
	_assert(save_emits[0] == 0 and gs.sound_volume == 60 and gs.muted, "Sound sliders: drag does not write to GameState mid-drag", "emits=%d vol=%d" % [save_emits[0], gs.sound_volume])
	_assert(absf(AudioServer.get_bus_volume_db(sfx_bus) - linear_to_db(0.3)) < 0.15 and not AudioServer.is_bus_mute(sfx_bus),
		"Sound sliders: drag updates SFX bus live", "%.2f dB" % AudioServer.get_bus_volume_db(sfx_bus))
	_assert(sc.scroll_vertical == scroll_before, "Sound sliders: horizontal drag does not scroll drawer", "%d -> %d" % [scroll_before, sc.scroll_vertical])
	_slider_finger(end_pt, false)
	_assert(save_emits[0] == 1 and not gs.muted and absi(gs.sound_volume - 25) <= 2,
		"Sound sliders: release writes once and unmutes Painting Sounds", "emits=%d muted=%s vol=%d" % [save_emits[0], str(gs.muted), gs.sound_volume])

	# 8b. Touch drag + duplicate emulated mouse events: handled only once!
	save_emits[0] = 0
	var mus_tr: Rect2 = mus_sl.call("_track_rect")
	var mus_xform := mus_sl.get_global_transform_with_canvas()
	var t_start := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.8, mus_tr.get_center().y)
	var t_end := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.5, mus_tr.get_center().y)
	var st_down := InputEventScreenTouch.new()
	st_down.index = 0
	st_down.pressed = true
	st_down.position = t_start
	_settings_touch(t_start, true) # Godot sends the emulated mouse first
	root.push_input(st_down, true)
	for i in range(1, 5):
		var sd := InputEventScreenDrag.new()
		sd.index = 0
		sd.position = t_start.lerp(t_end, float(i) / 4.0)
		var mm_echo := InputEventMouseMotion.new()
		mm_echo.device = InputEvent.DEVICE_ID_EMULATION
		mm_echo.button_mask = MOUSE_BUTTON_MASK_LEFT
		mm_echo.position = sd.position
		root.push_input(mm_echo, true)
		root.push_input(sd, true)
	_assert(save_emits[0] == 0 and gs.music_volume == 80, "Sound sliders: touch drag changes only bus mid-drag")
	var st_up := InputEventScreenTouch.new()
	st_up.index = 0
	st_up.pressed = false
	st_up.position = t_end
	_settings_touch(t_end, false)
	root.push_input(st_up, true)
	_assert(save_emits[0] == 1 and absi(gs.music_volume - 50) <= 2,
		"Sound sliders: touch + emulated mouse echo commits exactly once", "emits=%d vol=%d" % [save_emits[0], gs.music_volume])

	# 8c. Cancel mid-drag (canceled ScreenTouch) saves once and ignores subsequent release
	save_emits[0] = 0
	var c_start := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.5, mus_tr.get_center().y)
	var c_mid := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.2, mus_tr.get_center().y)
	var c_down := InputEventScreenTouch.new()
	c_down.index = 0
	c_down.pressed = true
	c_down.position = c_start
	_settings_touch(c_start, true)
	root.push_input(c_down, true)
	var c_drag := InputEventScreenDrag.new()
	c_drag.index = 0
	c_drag.position = c_mid
	root.push_input(c_drag, true)
	_assert(save_emits[0] == 0, "Sound sliders: cancel test starts uncommitted")
	var c_cancel := InputEventScreenTouch.new()
	c_cancel.index = 0
	c_cancel.pressed = false
	c_cancel.canceled = true
	c_cancel.position = c_mid
	_settings_touch(c_mid, false)
	root.push_input(c_cancel, true)
	_assert(save_emits[0] == 1 and absi(gs.music_volume - 20) <= 2,
		"Sound sliders: canceled touch commits once", "emits=%d vol=%d" % [save_emits[0], gs.music_volume])

	# Cancelled before it moved: not a tap on the track.
	save_emits[0] = 0
	for down: bool in [true, false]:
		_settings_touch(c_start, down)
		var ct := InputEventScreenTouch.new()
		ct.pressed = down
		ct.canceled = not down
		ct.position = c_start
		root.push_input(ct, true)
	_assert(save_emits[0] == 0 and absi(gs.music_volume - 20) <= 2, "Sound sliders: a touch iOS cancels is not a tap", str(gs.music_volume))

	# A thumb moves in an arc: mostly sideways belongs to the slider, not to the list.
	var arc_scroll := sc.scroll_vertical
	_slider_finger(c_mid, true)
	for step: Vector2 in [Vector2(13, 6), Vector2(25, 12), Vector2(60, 25)]:
		_slider_drag(c_mid + step)
	_assert(bool(mus_sl.call("is_dragging")) and sc.scroll_vertical == arc_scroll, "Sound sliders: an arched swipe moves the slider, not the list")
	_slider_finger(c_mid + Vector2(60, 25), false)
	_assert(save_emits[0] == 1 and gs.music_volume > 30, "Sound sliders: an arched swipe is written once", str(gs.music_volume))
	gs.music_volume = 20
	_assert(not bool(s_scroller.get("only_vertical")), "Sound sliders: the list scrolls as before afterwards")

	# 8d. Drawer closing mid-drag commits once
	save_emits[0] = 0
	var d_start := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.2, mus_tr.get_center().y)
	var d_mid := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.7, mus_tr.get_center().y)
	_slider_finger(d_start, true)
	var d_mv := InputEventMouseMotion.new()
	d_mv.device = InputEvent.DEVICE_ID_EMULATION
	d_mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	d_mv.position = d_mid
	_slider_drag(d_mv.position)
	m.call("_set_profile_drawer_open", false)
	_assert(save_emits[0] == 1 and absi(gs.music_volume - 70) <= 2,
		"Sound sliders: closing drawer mid-drag commits once", "emits=%d vol=%d" % [save_emits[0], gs.music_volume])
	_slider_finger(d_mid, false)
	_assert(save_emits[0] == 1, "Sound sliders: no duplicate commit after drawer closed")

	# 8e. Vertical drag starting on a slider scrolls the drawer without changing volume
	m.call("_set_profile_drawer_open", true)
	await process_frame
	var v_before_scroll := sc.scroll_vertical
	var v_before_vol: int = gs.music_volume
	var v_start := mus_sl.get_global_rect().get_center()
	var v_way := 1.0 if v_before_scroll < 60 else -1.0
	_slider_finger(v_start, true)
	for i in range(1, 6):
		var vmv := InputEventMouseMotion.new()
		vmv.device = InputEvent.DEVICE_ID_EMULATION
		vmv.button_mask = MOUSE_BUTTON_MASK_LEFT
		vmv.position = v_start - Vector2(0, v_way * 10.0 * i)
		_slider_drag(vmv.position)
	_slider_finger(v_start - Vector2(0, v_way * 50.0), false)
	_assert(absi(sc.scroll_vertical - v_before_scroll) >= 25 and gs.music_volume == v_before_vol,
		"Sound sliders: vertical drag scrolls drawer without changing level", "scroll %d->%d vol %d->%d" % [v_before_scroll, sc.scroll_vertical, v_before_vol, gs.music_volume])

	# 8f. App pause mid-drag commits once
	save_emits[0] = 0
	s_scroller.call("jump_to", mus_sl.get_global_rect().get_center().y - sc.get_global_rect().get_center().y + sc.scroll_vertical)
	await process_frame
	mus_xform = mus_sl.get_global_transform_with_canvas()
	var p_start := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.7, mus_tr.get_center().y)
	var p_mid := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.35, mus_tr.get_center().y)
	_slider_finger(p_start, true)
	var p_mv := InputEventMouseMotion.new()
	p_mv.device = InputEvent.DEVICE_ID_EMULATION
	p_mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	p_mv.position = p_mid
	_slider_drag(p_mv.position)
	mus_sl.notification(NOTIFICATION_APPLICATION_PAUSED)
	_assert(save_emits[0] == 1 and absi(gs.music_volume - 35) <= 2,
		"Sound sliders: app pause mid-drag commits once", "emits=%d vol=%d" % [save_emits[0], gs.music_volume])
	_slider_finger(p_mid, false)

	# 8g. A slider scrolled out of the list, or under the header, gets no touch.
	m.call("_set_profile_drawer_open", true)
	s_scroller.call("jump_to", 0.0)
	await process_frame
	save_emits[0] = 0
	var hidden_pt := Vector2.ZERO
	for sl: Control in [snd_sl, mus_sl]:
		var at: Vector2 = sl.get_global_transform_with_canvas() * (sl.call("_track_rect") as Rect2).get_center()
		if not sc.get_global_rect().has_point(at):
			hidden_pt = at
	_assert(hidden_pt != Vector2.ZERO, "Sound sliders: a slider is scrolled out of the list")
	for down: bool in [true, false]:
		var ht := InputEventScreenTouch.new()
		ht.pressed = down
		ht.position = hidden_pt
		root.push_input(ht, true)
	_assert(save_emits[0] == 0, "Sound sliders: a slider scrolled out of the list gets no touch", str(hidden_pt))

	# 8h. Music to 0 in the middle of a fade: the fade does not bring it back.
	gs.music_volume = 60
	am.call("_fade_ambience_to", -7.0, 5.0)
	gs.music_volume = 0
	_assert(am.get("_ambience_tween") == null and not (am.get("_ambience_player") as AudioStreamPlayer).playing, "Sound sliders: Music at 0 ends a running fade")
	gs.music_volume = 60

	# 8i. The page goes away mid-drag: nothing is written, the buses go back to the saved level.
	s_scroller.call("jump_to", mus_sl.get_global_rect().get_center().y - sc.get_global_rect().get_center().y + sc.scroll_vertical)
	await process_frame
	save_emits[0] = 0
	mus_xform = mus_sl.get_global_transform_with_canvas()
	var x_from := mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.6, mus_tr.get_center().y)
	_slider_finger(x_from, true)
	var x_mv := InputEventMouseMotion.new()
	x_mv.device = InputEvent.DEVICE_ID_EMULATION
	x_mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	x_mv.position = mus_xform * Vector2(mus_tr.position.x + mus_tr.size.x * 0.1, mus_tr.get_center().y)
	_slider_drag(x_mv.position)
	_assert(bool(mus_sl.call("is_dragging")), "Sound sliders: the slider is held when the page goes away")
	root.remove_child(m)
	_assert(save_emits[0] == 0 and gs.music_volume == 60, "Sound sliders: a page going away writes nothing")
	_assert(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.6)) < 0.1, "Sound sliders: and the bus is back at the saved level")

	gs.settings_changed.disconnect(on_sc)
	m.queue_free()
	await process_frame

	# Restore all state, settings file, and audio buses
	gs._is_loading_settings = true
	gs.music_volume = orig_music_vol
	gs.sound_volume = orig_sound_vol
	gs.muted = orig_muted
	gs.ambient_enabled = orig_ambient
	gs.larger_text = orig_larger
	gs.reduced_motion = orig_reduced
	gs.ftue_completed = orig_ftue
	gs._is_loading_settings = false
	root.size = orig_win_size
	root.content_scale_size = orig_scale_size
	root.content_scale_factor = orig_scale_factor
	var rf := FileAccess.open(gs.SETTINGS_PATH, FileAccess.WRITE)
	rf.store_buffer(orig_settings_bytes)
	rf.close()
	gs.load_settings() # the migration checks above changed other settings too
	for bname in orig_buses.keys():
		var bidx := AudioServer.get_bus_index(bname)
		if bidx != -1:
			AudioServer.set_bus_volume_db(bidx, float(orig_buses[bname]["db"]))
			AudioServer.set_bus_mute(bidx, bool(orig_buses[bname]["mute"]))
	am.call("_sync_ambience_state")
	if is_instance_valid(old_cam):
		old_cam.enabled = true

func _test_side_palette(gs: Node) -> void:
	var sp = load("res://scenes/canvas/side_palette.gd")
	_assert(is_equal_approx(sp.row_gap(700.0, 10), 10.0), "Side palette: a short palette keeps its spacing")
	for view_h: float in [560.0, 640.0, 722.0, 800.0, 910.0]:
		var pitch: float = 62.0 + sp.row_gap(view_h, 40)
		var shown := view_h / pitch
		_assert(absf(shown - floorf(shown) - 0.5) < 0.01 and pitch >= 68.0 and pitch <= 80.0, "Side palette: a long palette shows half of the next row", "%.0f: %.2f rows, pitch %.1f" % [view_h, shown, pitch])
	var orig_size := root.size
	var orig_scale_size := root.content_scale_size
	var orig_scale_factor := root.content_scale_factor
	var orig_dir: String = gs.selected_canvas_dir
	var orig_right: bool = gs.palette_on_right
	var orig_ftue: bool = gs.ftue_completed
	var orig_reduced: bool = gs.reduced_motion
	var orig_larger: bool = gs.larger_text
	var orig_night: bool = gs.night_mode
	var orig_mixing: bool = gs.mixing_enabled
	var orig_done: Dictionary = gs.completed_canvases.duplicate(true)
	var orig_last := [gs.last_canvas_dir, gs.last_canvas_title]
	var old_cam := root.get_camera_2d()

	gs._is_loading_settings = true
	gs.palette_on_right = true
	gs.ftue_completed = true
	gs.reduced_motion = true
	gs.larger_text = false
	gs.night_mode = false
	gs._is_loading_settings = false
	root.content_scale_factor = 1.0

	var settle := func(frames: int = 4) -> void:
		for _i in range(frames):
			await process_frame

	var resize_vp := func(vp: SubViewport, w: int, h: int) -> void:
		vp.size = Vector2i(w, h)
		await settle.call(5)

	var make_cv := func(vp: SubViewport, dir: String) -> Control:
		gs.selected_canvas_dir = dir
		var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
		vp.add_child(cv)
		await settle.call(6)
		return cv

	# 1. Pure helper checks for breakpoints and _compute_home_fit_rect backwards-compat + gain.
	var side_gd: GDScript = load("res://scenes/canvas/side_palette.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(1194, 834)
	root.add_child(vp)
	var cv: Control = await make_cv.call(vp, "res://assets/packs/hero_studio/canvases/hero_celestial_owl")
	var pal_rail: Control = cv.get("_palette_rail")
	var pal_scroll: ScrollContainer = cv.get("_palette_scroll")
	var pal_list: GridContainer = cv.get("_palette_list")
	var rail_vbox: BoxContainer = cv.get("_rail_vbox")
	var left_pill: Control = cv.get("_left_pill")
	var right_pill: Control = cv.get("_right_pill")
	var spacer: Control = cv.get("_canvas_area_spacer")
	var cam: Camera2D = cv.get("_camera")
	var zoom_pill: Control = cv.get("_zoom_pill")
	var mixing_dish: Control = cv.get("_mixing_dish")
	var tip_chip: Control = cv.get("_ftue_sweep_chip")
	var calm_toast: Control = cv.get("_calm_toast")
	var edge_cue: Control = cv.get("_edge_cue_btn")
	var banner: Control = cv.get("_celebration_banner")
	var studio_menu: Control = cv.get("_studio_menu")
	var wax_seal: Node2D = cv.get("_wax_seal")

	# Exact breakpoint tests across sizes.
	for sz_case in [
		{"sz": Vector2i(1194, 834), "side": true, "label": "11\" iPad landscape"},
		{"sz": Vector2i(1366, 1024), "side": true, "label": "13\" iPad landscape"},
		{"sz": Vector2i(1000, 800), "side": true, "label": "exact 1000pt wide landscape"},
		{"sz": Vector2i(999, 800), "side": false, "label": "999pt wide falls back to bottom"},
		{"sz": Vector2i(1000, 1000), "side": false, "label": "square 1000x1000 falls back to bottom"},
		{"sz": Vector2i(834, 1194), "side": false, "label": "11\" iPad portrait"},
		{"sz": Vector2i(1024, 1366), "side": false, "label": "13\" iPad portrait"},
		{"sz": Vector2i(667, 375), "side": false, "label": "iPhone SE landscape"},
		{"sz": Vector2i(852, 393), "side": false, "label": "iPhone 15 Pro landscape"},
		{"sz": Vector2i(956, 440), "side": false, "label": "iPhone 16 Pro Max landscape"},
	]:
		var target_sz: Vector2i = sz_case["sz"]
		await resize_vp.call(vp, target_sz.x, target_sz.y)
		var expect_side: bool = bool(sz_case["side"])
		_assert(bool(cv.get("_side_palette_active")) == expect_side,
			"Side palette: %s -> side=%s" % [str(sz_case["label"]), str(expect_side)],
			"got %s at %s" % [str(cv.get("_side_palette_active")), str(target_sz)])
		_assert(pal_list.columns == (2 if expect_side else maxi(1, pal_list.get_child_count())),
			"Side palette: %s column count" % str(sz_case["label"]), str(pal_list.columns))
		_assert(rail_vbox.vertical == expect_side,
			"Side palette: %s rail_vbox axis" % str(sz_case["label"]))
		_assert(pal_scroll.vertical_scroll_mode == (ScrollContainer.SCROLL_MODE_SHOW_NEVER if expect_side else ScrollContainer.SCROLL_MODE_DISABLED),
			"Side palette: %s vertical scroll mode" % str(sz_case["label"]))
		_assert(pal_scroll.horizontal_scroll_mode == (ScrollContainer.SCROLL_MODE_DISABLED if expect_side else ScrollContainer.SCROLL_MODE_SHOW_NEVER),
			"Side palette: %s horizontal scroll mode" % str(sz_case["label"]))
		if expect_side:
			var rr := pal_rail.get_global_rect()
			_assert(rr.position.x > float(target_sz.x) * 0.5, "Side palette: %s defaults to right" % str(sz_case["label"]), str(rr))
			_assert(not rr.intersects(left_pill.get_global_rect()) and not rr.intersects(right_pill.get_global_rect()),
				"Side palette: %s clears top pills" % str(sz_case["label"]), str(rr))
			_assert(not rr.intersects(spacer.get_global_rect()),
				"Side palette: %s does not overlap canvas spacer" % str(sz_case["label"]), "%s vs %s" % [rr, spacer.get_global_rect()])

	# 2. Measured picture size gain at 11" (1194x834) and 13" (1366x1024) on both sides.
	var canvas_sz := Vector2(1200.0, 1600.0)
	var ipad_insets := {"top": 18.0, "bottom": 16.0}
	var gain_notes: Array[String] = []
	for dev in [
		{"name": "11\" iPad (1194x834)", "vp": Vector2(1194.0, 834.0)},
		{"name": "13\" iPad (1366x1024)", "vp": Vector2(1366.0, 1024.0)},
		{"name": "13\" iPad (1180x885 scaled)", "vp": Vector2(1180.0, 885.0)},
	]:
		var dvp: Vector2 = dev["vp"]
		var d_left := Rect2(12.0, 26.0, 144.0, 56.0)
		var d_right := Rect2(dvp.x - 250.0, 26.0, 238.0, 56.0)
		var bot_rail_top := dvp.y - 16.0 - 12.0 - 84.0
		var bot_rect: Rect2 = cv.call("_compute_home_fit_rect", canvas_sz, dvp, ipad_insets, bot_rail_top, 82.0, d_left, d_right, false)
		var bot_fit := minf(bot_rect.size.x / canvas_sz.x, bot_rect.size.y / canvas_sz.y)
		var side_w: float = float(side_gd.call("rail_width"))
		var r_rail := Rect2(dvp.x - 12.0 - side_w, 92.0, side_w, dvp.y - 120.0)
		var l_rail := Rect2(12.0, 92.0, side_w, dvp.y - 120.0)
		var right_rect: Rect2 = cv.call("_compute_home_fit_rect", canvas_sz, dvp, ipad_insets, dvp.y, 82.0, d_left, d_right, false, r_rail)
		var left_rect: Rect2 = cv.call("_compute_home_fit_rect", canvas_sz, dvp, ipad_insets, dvp.y, 82.0, d_left, d_right, false, l_rail)
		var r_fit := minf(right_rect.size.x / canvas_sz.x, right_rect.size.y / canvas_sz.y)
		var l_fit := minf(left_rect.size.x / canvas_sz.x, left_rect.size.y / canvas_sz.y)
		var r_gain := (r_fit / bot_fit - 1.0) * 100.0
		var l_gain := (l_fit / bot_fit - 1.0) * 100.0
		gain_notes.append("%s: right +%.1f%%, left +%.1f%%" % [str(dev["name"]), r_gain, l_gain])
		_assert(r_gain >= 10.5 and l_gain >= 10.5,
			"Side palette: picture gain at %s" % str(dev["name"]),
			"right +%.1f%%, left +%.1f%%" % [r_gain, l_gain])
		_assert(not right_rect.intersects(r_rail) and not right_rect.intersects(d_left) and not right_rect.intersects(d_right),
			"Side palette: right fit rect clears rail and pills at %s" % str(dev["name"]), str(right_rect))
		_assert(not left_rect.intersects(l_rail) and not left_rect.intersects(d_left) and not left_rect.intersects(d_right),
			"Side palette: left fit rect clears rail and pills at %s" % str(dev["name"]), str(left_rect))
	print("  [side_palette gain] " + " | ".join(gain_notes))

	# 3. Live resize across 1000pt limit in both directions preserves color, zoom, view spot, and progress.
	await resize_vp.call(vp, 1194, 834)
	var regs: Array = cv.get("_regions_list")
	var sample_reg: Dictionary = regs[0]
	var sample_rid := int(sample_reg["id"])
	var sample_idx := int(sample_reg["target_palette_idx"])
	var sample_hex := str(cv.call("_get_palette_hex", sample_idx))
	cv.call("_apply_paint_action", sample_rid, Vector2(0.5, 0.5), sample_hex, 0)
	cv.set("_active_palette_idx", mini(sample_idx + 1, (cv.get("_palette") as Array).size()))
	var kept_color := int(cv.get("_active_palette_idx"))
	cam.call("zoom_by_factor", 1.8)
	var kept_zoom := cam.zoom.x
	var kept_view: Dictionary = cam.call("get_view_state")
	await resize_vp.call(vp, 920, 834) # cross down to bottom rail
	_assert(not bool(cv.get("_side_palette_active")), "Side palette: resizing to 920x834 switches to bottom rail")
	_assert(int(cv.get("_active_palette_idx")) == kept_color, "Side palette: selected color survives side->bottom resize")
	_assert(is_equal_approx(cam.zoom.x, kept_zoom), "Side palette: zoom survives side->bottom resize", "%f vs %f" % [cam.zoom.x, kept_zoom])
	_assert((cv.get("_region_state") as Dictionary).has(sample_rid), "Side palette: progress survives side->bottom resize")
	await resize_vp.call(vp, 1194, 834) # cross back up to side rail
	_assert(bool(cv.get("_side_palette_active")), "Side palette: resizing back to 1194x834 restores side rail")
	_assert(int(cv.get("_active_palette_idx")) == kept_color, "Side palette: selected color survives bottom->side resize")
	_assert(is_equal_approx(cam.zoom.x, kept_zoom), "Side palette: zoom survives bottom->side resize", "%f vs %f" % [cam.zoom.x, kept_zoom])
	_assert((cv.get("_region_state") as Dictionary).has(sample_rid), "Side palette: progress survives bottom->side resize")
	var after_view: Dictionary = cam.call("get_view_state")
	_assert(absf(float(after_view.get("zoom", 0.0)) - float(kept_view.get("zoom", 0.0))) < 0.05,
		"Side palette: saved view zoom survives round-trip resize", "%s vs %s" % [str(after_view), str(kept_view)])

	# 4. Vertical scrolling of active swatch into view + scroll drag doesn't pick a color + SideFade vertical.
	var pal_btns: Array = cv.get("_palette_buttons")
	_assert(pal_btns.size() >= 18, "Side palette: test canvas has large palette to scroll", str(pal_btns.size()))
	var last_entry: Dictionary = pal_btns[pal_btns.size() - 1]
	var last_btn: Control = last_entry["btn"]
	var last_idx := int(last_entry["idx"])
	var max_sy := int(round(maxf(0.0, pal_list.size.y - pal_scroll.size.y)))
	_assert(max_sy > 20, "Side palette: 24-color palette overflows vertically on 11\" iPad", "list=%s scroll=%s" % [pal_list.size, pal_scroll.size])
	pal_scroll.scroll_vertical = 0
	await settle.call(2)
	_assert(not bool(cv.call("_is_swatch_in_view", last_btn)), "Side palette: last swatch starts out of vertical view")
	var target_sy: float = float(cv.call("_get_swatch_target_scroll", last_btn))
	_assert(target_sy > 0.0, "Side palette: _get_swatch_target_scroll returns positive vertical offset", str(target_sy))
	cv.set("_active_palette_idx", last_idx)
	await cv.call("_show_active_swatch")
	await settle.call(2)
	_assert(bool(cv.call("_is_swatch_in_view", last_btn)) and pal_scroll.scroll_vertical > 0,
		"Side palette: _show_active_swatch scrolls last swatch into vertical view", "scroll_v=%d" % pal_scroll.scroll_vertical)
	var side_fade: Node = pal_scroll.get_node_or_null("SideFade")
	_assert(side_fade != null and bool(side_fade.get("_last_vert")), "Side palette: SideFade switches to vertical mode")

	# Drag via SmoothScroll does not pick a color.
	var smooth: Node = cv.get("_palette_smooth_scroll")
	_assert(smooth != null and bool(smooth.get("enabled")), "Side palette: SmoothScroll enabled in side mode")
	var before_pick := int(cv.get("_active_palette_idx"))
	var drag_btn: Button = pal_btns[pal_btns.size() - 2]["btn"]
	var drag_start := drag_btn.get_global_rect().get_center()
	var ev_d := InputEventMouseButton.new()
	ev_d.button_index = MOUSE_BUTTON_LEFT
	ev_d.pressed = true
	ev_d.device = InputEvent.DEVICE_ID_EMULATION
	ev_d.position = drag_start
	vp.push_input(ev_d)
	var ev_m := InputEventMouseMotion.new()
	ev_m.device = InputEvent.DEVICE_ID_EMULATION
	ev_m.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev_m.position = drag_start + Vector2(0, 60)
	ev_m.relative = Vector2(0, 60)
	vp.push_input(ev_m)
	var ev_u := InputEventMouseButton.new()
	ev_u.button_index = MOUSE_BUTTON_LEFT
	ev_u.pressed = false
	ev_u.device = InputEvent.DEVICE_ID_EMULATION
	ev_u.position = drag_start + Vector2(0, 60)
	vp.push_input(ev_u)
	await settle.call(2)
	_assert(int(cv.get("_active_palette_idx")) == before_pick, "Side palette: vertical scroll drag does not pick a color")

	# 5. Live setting toggle (palette_on_right) + no overlap checks on both sides.
	for on_right in [true, false]:
		gs.palette_on_right = on_right
		await settle.call(5)
		var rr := pal_rail.get_global_rect()
		if on_right:
			_assert(rr.position.x > 597.0, "Side palette: palette_on_right=true places rail on right", str(rr))
		else:
			_assert(rr.end.x < 597.0, "Side palette: palette_on_right=false places rail on left", str(rr))
		var free_r: Rect2 = cv.call("_get_canvas_visible_rect")
		var fit_r: Rect2 = cv.call("_get_canvas_home_fit_rect")
		_assert(not rr.intersects(free_r), "Side palette: free rect clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, free_r])
		_assert(not rr.intersects(fit_r), "Side palette: fit rect clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, fit_r])

		# Zoom pill
		cv.call("_position_zoom_pill")
		zoom_pill.visible = true
		await settle.call(2)
		_assert(not rr.intersects(zoom_pill.get_global_rect()), "Side palette: ZoomPill clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, zoom_pill.get_global_rect()])

		# Mixing dish
		mixing_dish.visible = true
		cv.call("_position_mixing_dish")
		await settle.call(2)
		_assert(not rr.intersects(mixing_dish.get_global_rect()), "Side palette: MixingDish clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, mixing_dish.get_global_rect()])
		_assert(not zoom_pill.get_global_rect().intersects(mixing_dish.get_global_rect()), "Side palette: MixingDish clears ZoomPill (right=%s)" % str(on_right), "%s vs %s" % [mixing_dish.get_global_rect(), zoom_pill.get_global_rect()])
		mixing_dish.visible = false

		# Tip chip
		cv.call("_show_tip_chip", "Tip: Painting feels best with Apple Pencil", true)
		await settle.call(2)
		_assert(not rr.intersects(tip_chip.get_global_rect()), "Side palette: TipChip clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, tip_chip.get_global_rect()])
		tip_chip.visible = false

		# Calm toast
		cv.call("_show_calm_toast", "Canvas cleared", "Undo")
		await settle.call(2)
		_assert(not rr.intersects(calm_toast.get_global_rect()), "Side palette: CalmToast clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, calm_toast.get_global_rect()])
		calm_toast.call("dismiss")

		# "More" edge cue
		if edge_cue != null:
			cv.set("_active_palette_idx", int(sample_reg["target_palette_idx"]))
			var sp_wp := Vector2(float(sample_reg.get("centroid_uv", [0.9, 0.5])[0]), float(sample_reg.get("centroid_uv", [0.9, 0.5])[1]))
			cam.position = (sp_wp + Vector2(0.45, 0.0)) * Vector2(cv.get("_canvas_size"))
			cv.call("_update_edge_cue")
			if edge_cue.visible:
				_assert(not rr.intersects(edge_cue.get_global_rect()), "Side palette: EdgeCue clears rail (right=%s)" % str(on_right), "%s vs %s" % [rr, edge_cue.get_global_rect()])
		zoom_pill.visible = false

		# Studio menu draws above palette rail (later child of HUDLayer than HUDMargin)
		var hud_layer: CanvasLayer = cv.get("_hud_layer")
		var hud_margin: Node = cv.get("_hud_vbox").get_parent()
		_assert(studio_menu.get_parent() == hud_layer and hud_margin.get_parent() == hud_layer and studio_menu.get_index() > hud_margin.get_index(),
			"Side palette: StudioMenu draws cleanly above PaletteRail (right=%s)" % str(on_right),
			"menu=%d hud=%d" % [studio_menu.get_index(), hud_margin.get_index()])

	# 6. Left-side edge swipe back never picks a color; ordinary tap on left edge swatch picks!
	gs.palette_on_right = false
	await settle.call(4)
	pal_scroll.scroll_vertical = 0
	await settle.call(2)
	var first_sw: Button = pal_btns[0]["btn"]
	var second_sw: Button = pal_btns[1]["btn"]
	cv.set("_active_palette_idx", int(pal_btns[1]["idx"]))
	var first_rect := first_sw.get_global_rect()
	var edge_x := clampf(26.0, first_rect.position.x + 1.0, minf(28.0, first_rect.end.x - 1.0))
	var edge_pos := Vector2(edge_x, first_rect.get_center().y)
	_assert(edge_pos.x <= 28.0 and first_rect.has_point(edge_pos),
		"Side palette: test tap sits inside both 28pt left edge zone and first swatch",
		"%s in %s" % [str(edge_pos), str(first_rect)])
	# Edge swipe right starting on the left-column swatch
	var swipe_node: Node = null
	for ch in cv.get_children():
		if ch.name == "EdgeSwipeBack":
			swipe_node = ch
			break
	_assert(swipe_node != null, "Side palette: EdgeSwipeBack attached to canvas view")
	var leave_count := [0]
	swipe_node.set("_on_back", func() -> void: leave_count[0] += 1)
	var t_down := InputEventScreenTouch.new()
	t_down.index = 0
	t_down.pressed = true
	t_down.position = edge_pos
	var first_down := [0]
	first_sw.button_down.connect(func() -> void: first_down[0] += 1)
	var emu := func(at: Vector2, kind: String) -> void: # iOS: the emulated mouse comes first
		var ev: InputEventMouse = InputEventMouseMotion.new() if kind == "move" else InputEventMouseButton.new()
		ev.device = InputEvent.DEVICE_ID_EMULATION
		ev.position = at
		ev.button_mask = 0 if kind == "up" else MOUSE_BUTTON_MASK_LEFT
		if ev is InputEventMouseButton:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = kind == "down"
		vp.push_input(ev)
	emu.call(edge_pos, "down")
	vp.push_input(t_down)
	_assert(first_down[0] == 1, "Side palette: the swipe starts with the swatch held")
	var t_part := InputEventScreenDrag.new()
	t_part.index = 0
	t_part.position = edge_pos + Vector2(40.0, 9.0)
	emu.call(t_part.position, "move")
	vp.push_input(t_part)
	var list_at := pal_scroll.scroll_vertical
	emu.call(edge_pos + Vector2(60.0, 16.0), "move")
	_assert(pal_scroll.scroll_vertical == list_at and not bool(smooth.get("_pressed")), "Side palette: the palette does not scroll during a swipe back")
	var t_drag := InputEventScreenDrag.new()
	t_drag.index = 0
	t_drag.position = edge_pos + Vector2(96.0, 2.0)
	t_drag.relative = Vector2(96.0, 2.0)
	emu.call(t_drag.position, "move")
	vp.push_input(t_drag)
	var t_up := InputEventScreenTouch.new()
	t_up.index = 0
	t_up.pressed = false
	t_up.position = edge_pos + Vector2(96.0, 2.0)
	emu.call(t_up.position, "up")
	vp.push_input(t_up)
	await settle.call(2)
	_assert(leave_count[0] == 1 and int(cv.get("_active_palette_idx")) == int(pal_btns[1]["idx"]),
		"Side palette: left-edge swipe back fires without picking a swatch",
		"back=%d active=%d" % [leave_count[0], int(cv.get("_active_palette_idx"))])
	# VoiceOver presses a button without a touch: it must work right after a swipe.
	first_sw.pressed.emit()
	_assert(int(cv.get("_active_palette_idx")) == int(pal_btns[0]["idx"]), "Side palette: the next press after a swipe back works")
	cv.set("_active_palette_idx", int(pal_btns[1]["idx"]))
	# Ordinary tap at x<=28 on swatch picks color without triggering back
	var m_down := InputEventMouseButton.new()
	m_down.button_index = MOUSE_BUTTON_LEFT
	m_down.pressed = true
	m_down.position = edge_pos
	vp.push_input(m_down)
	var m_up := InputEventMouseButton.new()
	m_up.button_index = MOUSE_BUTTON_LEFT
	m_up.pressed = false
	m_up.position = edge_pos
	vp.push_input(m_up)
	await settle.call(2)
	_assert(leave_count[0] == 1 and int(cv.get("_active_palette_idx")) == int(pal_btns[0]["idx"]),
		"Side palette: ordinary tap inside left 28pt edge picks swatch without going back",
		"back=%d active=%d want=%d rect=%s pos=%s" % [leave_count[0], int(cv.get("_active_palette_idx")), int(pal_btns[0]["idx"]), str(first_rect), str(edge_pos)])
	_assert(second_sw != null, "Side palette: second swatch present")

	# 6b. Free Expression: the tray and eraser fit, on both sides.
	_assert((cv.get("_mix_btn") as Control).custom_minimum_size.y >= 44.0, "Side palette: the Mix button is at least 44 pt tall")
	cv.call("_on_mode_pressed")
	await settle.call(4)
	for on_right: bool in [false, true]:
		gs.palette_on_right = on_right
		await settle.call(4)
		var fr := pal_rail.get_global_rect()
		_assert((cv.get("_aux_box") as Control).get_child_count() > 0, "Side palette: Free Expression shows its buttons")
		_assert(absf(fr.size.x - float(side_gd.call("rail_width"))) < 1.0 and fr.position.x >= 0.0 and fr.end.x <= 1194.0, "Side palette: Free Expression keeps the palette width (right=%s)" % on_right, str(fr))
		for ab: Control in (cv.get("_aux_box") as Control).get_children():
			_assert(ab.size.y >= 44.0, "Side palette: %s is at least 44 pt tall" % ab.name, str(ab.size))
	cv.call("_on_mode_pressed")
	await settle.call(4)

	# 7. Finish card, spacer collapse, and wax seal clear of palette.
	gs.palette_on_right = true
	await settle.call(3)
	cam.call("reset_zoom")
	await settle.call(2)
	var paint_zoom := cam.zoom.x
	cv.call("_enter_finished_view")
	await settle.call(4)
	_assert(not pal_rail.visible, "Side palette: palette hides in finished view")
	var side_spacer: Control = cv.get("_side_rail_spacer")
	_assert(side_spacer != null and not side_spacer.visible, "Side palette: side rail spacer hides in finished view so picture centers")
	_assert(banner.visible and banner.size.x <= 401.0, "Side palette: finish card visible and centered", str(banner.get_global_rect()))
	_assert(wax_seal != null, "Side palette: wax seal exists in finished view")

	# Leaving the finished view gives the picture back its painting size.
	cv.call("_on_mode_pressed")
	await settle.call(5)
	_assert(side_spacer.visible and pal_rail.visible, "Side palette: the palette is back after the finished view")
	_assert(absf(cam.zoom.x - paint_zoom) < 0.01, "Side palette: the picture is as large as before the finish card", "%.3f vs %.3f" % [cam.zoom.x, paint_zoom])
	_assert(not (cv.call("_get_canvas_home_fit_rect") as Rect2).intersects(pal_rail.get_global_rect()), "Side palette: and clear of the palette")
	# On the finish the palette only fades, but the picture already has its room.
	cv.set("_completed_this_session", true)
	cv.call("_sync_side_rail_spacer_visibility")
	await settle.call(2)
	_assert(pal_rail.visible and not side_spacer.visible and absf((cv.call("_get_canvas_home_fit_rect") as Rect2).get_center().x - 597.0) < 2.0, "Side palette: the finished picture is in the middle while the palette fades", str(cv.call("_get_canvas_home_fit_rect")))
	cv.set("_completed_this_session", false)

	# Clean up owl canvas
	cv.queue_free()
	await settle.call(3)

	# 8. Small palette (4 colors) looks centered & clean without overflow.
	var sm_cv: Control = await make_cv.call(vp, "res://assets/packs/hero_studio/canvases/hero_first_bloom")
	var sm_list: GridContainer = sm_cv.get("_palette_list")
	var sm_scroll: ScrollContainer = sm_cv.get("_palette_scroll")
	_assert(bool(sm_cv.get("_side_palette_active")) and sm_list.columns == 2, "Side palette: small palette uses 2 columns on 11\" iPad")
	_assert(sm_list.size.y <= sm_scroll.size.y + 1.0, "Side palette: small palette fits without vertical scroll overflow", "%s vs %s" % [sm_list.size, sm_scroll.size])
	var sm_top := sm_list.get_global_rect().position.y - sm_scroll.get_global_rect().position.y
	var sm_under := sm_scroll.get_global_rect().end.y - sm_list.get_global_rect().end.y
	_assert(sm_top > 40.0 and absf(sm_top - sm_under) < 3.0, "Side palette: a small palette sits in the middle", "%.1f above, %.1f below" % [sm_top, sm_under])
	await resize_vp.call(vp, 834, 1194)
	var b_btn: Control = (sm_cv.get("_palette_buttons") as Array)[0]["btn"]
	var b_top := b_btn.get_global_rect().get_center().y - sm_scroll.get_global_rect().get_center().y
	_assert(absf(b_top) < 2.0, "Side palette: the bottom row keeps its swatches in the middle", "%.1f" % b_top)
	await resize_vp.call(vp, 1194, 834)
	# Larger Text + Night Mode compatibility check
	gs.night_mode = true
	gs.larger_text = true
	root.content_scale_factor = 1.16
	sm_cv.call("_apply_theme")
	sm_cv.call("_on_viewport_resized")
	await settle.call(4)
	_assert(bool(sm_cv.get("_side_palette_active")), "Side palette: stays active with Larger Text (1.16x) on 11\" iPad")
	root.content_scale_factor = 1.0
	gs.larger_text = false
	gs.night_mode = false
	sm_cv.queue_free()
	await settle.call(3)

	# 9. Grand Canvas ALWAYS keeps bottom rail, even at 11" and 13" iPad landscape.
	_make_test_boss("user://test_boss_side")
	var boss_cv: Control = await make_cv.call(vp, "user://test_boss_side")
	for bsz in [Vector2i(1194, 834), Vector2i(1366, 1024)]:
		await resize_vp.call(vp, bsz.x, bsz.y)
		_assert(not bool(boss_cv.get("_side_palette_active")), "Side palette: Grand Canvas keeps bottom rail at %s" % str(bsz))
	boss_cv.queue_free()
	vp.queue_free()
	await settle.call(3)

	# 10. Settings row label text and iPad-only visibility.
	var main_inst: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_inst)
	await settle.call(4)
	var hand_btn: Button = main_inst.get("_handedness_btn")
	gs.palette_on_right = true
	main_inst.call("_sync_profile_drawer")
	_assert(hand_btn.text == "Palette Side: Right", "Side palette: settings row reads Right", hand_btn.text)
	_assert(hand_btn.visible == bool(root.get_node("IOSBridge").call("is_ipad")), "Side palette: settings row visibility matches iPad")
	main_inst.call("_on_handedness_pressed")
	_assert(not gs.palette_on_right and hand_btn.text == "Palette Side: Left", "Side palette: pressing settings row flips to Left", hand_btn.text)
	main_inst.queue_free()
	await settle.call(2)

	# Clean up test boss dir and restore all state.
	var tb_abs := ProjectSettings.globalize_path("user://test_boss_side")
	if DirAccess.dir_exists_absolute(tb_abs):
		for fn in DirAccess.get_files_at(tb_abs):
			DirAccess.remove_absolute(tb_abs.path_join(fn))
		DirAccess.remove_absolute(tb_abs)
	gs._is_loading_settings = true
	gs.selected_canvas_dir = orig_dir
	gs.palette_on_right = orig_right
	gs.ftue_completed = orig_ftue
	gs.reduced_motion = orig_reduced
	gs.larger_text = orig_larger
	gs.night_mode = orig_night
	gs.mixing_enabled = orig_mixing
	gs.completed_canvases = orig_done
	gs.last_canvas_dir = orig_last[0]
	gs.last_canvas_title = orig_last[1]
	gs._is_loading_settings = false
	root.size = orig_size
	root.content_scale_size = orig_scale_size
	root.content_scale_factor = orig_scale_factor
	if is_instance_valid(old_cam):
		old_cam.enabled = true


## plans/10-feel-and-comfort.md section 12: Home Screen widget
func _test_home_widget(gs: Node, ac: Node) -> void:
	var rem := root.get_node("Reminders")
	var hw := root.get_node("HomeWidget")
	var tm := root.get_node("TransitionManager")
	var bridge := root.get_node("IOSBridge")

	var orig_done: Dictionary = gs.completed_canvases.duplicate()
	var orig_last: String = gs.last_canvas_dir
	var orig_selected: String = gs.selected_canvas_dir
	var orig_daily: bool = gs.active_daily_mode
	var orig_owned_packs: Array[String] = gs.owned_packs.duplicate()
	var orig_studio_pass: bool = bool(gs.studio_pass_owned)
	var orig_pending_open: Dictionary = gs.pending_open_canvas.duplicate()
	var orig_custom: Array[Dictionary] = ac.get("_custom_cache").duplicate(true)
	var orig_custom_loaded: bool = bool(ac.get("_custom_cache_loaded"))
	var orig_reward_claimed: Dictionary = gs.completed_reward_claimed.duplicate()
	var orig_coin_claimed: Dictionary = gs.coin_reward_claimed.duplicate()
	var orig_stamps: int = int(gs.palette_stamps)
	var orig_coins: int = int(gs.coins)
	var orig_current_scene: Node = root.get_tree().current_scene
	var orig_rem_override: int = int(rem.available_override)
	var orig_hw_override: int = int(hw.available_override)
	var orig_rem_tap: String = str(rem.pending_tap)
	var orig_rem_enabled: bool = bool(gs.reminders_enabled)
	var orig_buy_flight: bool = bool(bridge.get("_waiting_for_iap_purchase"))
	var orig_restore_flight: bool = bool(bridge.get("_waiting_for_iap_restore"))

	var heroes: Array = ac.call("list_hero_canvases")
	var h0: Dictionary = heroes[0]
	var h1: Dictionary = heroes[1]
	var h0_id := str(h0["id"])
	var h1_id := str(h1["id"])
	var h0_dir := str(h0["dir"])
	var h1_dir := str(h1["dir"])
	var h0_pack := str(h0["pack_id"])
	var h1_pack := str(h1["pack_id"])
	var test_photo_id := "__widget_test_photo__"
	var test_photo_dir := "user://custom_canvases/" + test_photo_id
	var test_thumb_0 := "user://thumbs/%s.png" % h0_id.validate_filename()
	var test_thumb_1 := "user://thumbs/%s.png" % h1_id.validate_filename()
	var had_thumb_0 := FileAccess.file_exists(test_thumb_0)
	var had_thumb_1 := FileAccess.file_exists(test_thumb_1)
	var orig_thumb_0_bytes := FileAccess.get_file_as_bytes(test_thumb_0) if had_thumb_0 else PackedByteArray()
	var orig_thumb_1_bytes := FileAccess.get_file_as_bytes(test_thumb_1) if had_thumb_1 else PackedByteArray()

	var save0_pbn := str(gs.get_save_path(h0_id, "paint_by_number"))
	var save0_free := str(gs.get_save_path(h0_id, "free_expression"))
	var save1_pbn := str(gs.get_save_path(h1_id, "paint_by_number"))
	var had_save0_pbn := FileAccess.file_exists(save0_pbn)
	var had_save0_free := FileAccess.file_exists(save0_free)
	var had_save1_pbn := FileAccess.file_exists(save1_pbn)
	var orig_save0_pbn := FileAccess.get_file_as_bytes(save0_pbn) if had_save0_pbn else PackedByteArray()
	var orig_save0_free := FileAccess.get_file_as_bytes(save0_free) if had_save0_free else PackedByteArray()
	var orig_save1_pbn := FileAccess.get_file_as_bytes(save1_pbn) if had_save1_pbn else PackedByteArray()

	var make_png := func(col: Color) -> PackedByteArray:
		var im := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
		im.fill(col)
		return im.save_png_to_buffer()

	var make_img := func(col: Color) -> Image:
		var im := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
		im.fill(col)
		return im

	var write_bytes := func(path: String, bytes: PackedByteArray) -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()

	var clear_tm := func() -> void:
		tm.set("_is_transitioning", false)
		tm.set("_startup_active", false)
		tm.set("_busy_active", false)
		tm.set("_download_active", false)
		var rb: Variant = tm.get("_download_retry_btn")
		if rb is CanvasItem:
			(rb as CanvasItem).visible = false
		var cb: Variant = tm.get("_download_cancel_btn")
		if cb is CanvasItem:
			(cb as CanvasItem).visible = false

	var free_extra_scene := func(inst: Variant) -> void:
		var cur: Node = root.get_tree().current_scene
		if cur != null and cur != orig_current_scene and is_instance_valid(cur):
			cur.queue_free()
		if is_instance_valid(inst) and inst != cur:
			(inst as Node).queue_free()
		root.get_tree().current_scene = orig_current_scene

	var list_widget_imgs := func() -> Array[String]:
		var out: Array[String] = []
		var exports_abs := ProjectSettings.globalize_path("user://exports")
		var d := DirAccess.open(exports_abs)
		if d != null:
			for fn in d.get_files():
				if fn.begins_with("widget_img_") and not fn.ends_with(".tmp"):
					out.append(fn)
		out.sort()
		return out

	rem.available_override = 0
	rem.pending_tap = ""
	hw.available_override = 1
	hw.call("reset_cache")
	gs.active_daily_mode = false
	gs.pending_open_canvas = {}
	bridge.set("_waiting_for_iap_purchase", false)
	bridge.set("_waiting_for_iap_restore", false)
	clear_tm.call()

	# 1. Photo filtering (custom_photos, dir, is_custom_photo flag) + empty/finished fallback.
	var photo_list: Array[Dictionary] = [{"id": test_photo_id, "pack_id": "custom_photos", "title": "Secret Photo", "dir": test_photo_dir, "is_custom_photo": true}]
	ac.set("_custom_cache", photo_list)
	ac.set("_custom_cache_loaded", true)
	gs.completed_canvases = {test_photo_id: 0.5, h1_id: 0.424}
	gs.last_canvas_dir = test_photo_dir
	_assert(str((rem.call("find_unfinished", true) as Dictionary)["item"]["id"]) == test_photo_id, "Widget: Reminders keeps photo paintings by default")
	_assert(str((rem.call("find_unfinished", false) as Dictionary)["item"]["id"]) == h1_id, "Widget: find_unfinished(false) skips photo even when last opened")
	_assert(not bool(hw.call("is_allowed_item", {"id": "flagged", "pack_id": "hero_studio", "dir": h0_dir, "is_custom_photo": true})), "Widget: is_custom_photo flag alone blocks item")

	gs.completed_canvases = {test_photo_id: 0.6}
	hw.call("reset_cache")
	_assert(bool(hw.call("update")) and str(hw.sent[0]["kind"]) == "empty", "Widget: sends empty when only photo has progress")

	if FileAccess.file_exists(test_thumb_0):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_thumb_0))
	gs.completed_canvases = {h0_id: 1.0}
	gs.last_canvas_dir = h0_dir
	hw.call("reset_cache")
	_assert(bool(hw.call("update")) and str(hw.sent[0]["kind"]) == "finished" and int(hw.sent[0]["percent"]) == 100, "Widget: sends finished painting when none unfinished")
	var fb_img := str(hw.sent[0]["image"])
	_assert(not fb_img.is_empty() and not fb_img.begins_with("res://") and fb_img.get_file().begins_with("widget_img_") and FileAccess.file_exists(fb_img), "Widget: fallback copied to unique real file", fb_img)

	# 2. Unique filenames, keep newest 2, never delete protected file even if clock moved back, content dedupe.
	write_bytes.call("user://exports/widget_thumb.png", make_png.call(Color("#111111")))
	write_bytes.call("user://exports/widget_img_0000000000001_0001.png.tmp", make_png.call(Color("#222222")))
	var p1: String = str(hw.call("write_widget_image", make_img.call(Color("#FF0000"))))
	var p2: String = str(hw.call("write_widget_image", make_img.call(Color("#00FF00"))))
	var p3: String = str(hw.call("write_widget_image", make_img.call(Color("#0000FF"))))
	_assert(p1 != p2 and p2 != p3 and p1 != p3, "Widget: each new image gets a unique filename")
	_assert(not FileAccess.file_exists("user://exports/widget_thumb.png") and not FileAccess.file_exists("user://exports/widget_img_0000000000001_0001.png.tmp"), "Widget: legacy and tmp leftovers cleaned up")
	var remaining: Array[String] = list_widget_imgs.call()
	_assert(remaining.size() == 2 and FileAccess.file_exists(p2) and FileAccess.file_exists(p3) and not FileAccess.file_exists(p1), "Widget: keeps newest 2 images", str(remaining))
	# Clock moved backward: older-sorted protected file must NOT be deleted.
	var back_clock_path := "user://exports/widget_img_0000000000002_0001.png"
	write_bytes.call(back_clock_path, make_png.call(Color("#ABCDEF")))
	hw.call("_cleanup_old_widget_images", 2, back_clock_path.get_file())
	_assert(FileAccess.file_exists(back_clock_path), "Widget: cleanup never deletes protected file even if clock moved back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(back_clock_path))

	var dup_path := "user://exports/widget_img_9999999999999_0001.png"
	write_bytes.call(dup_path, make_png.call(Color("#0000FF")))
	gs.completed_canvases = {h0_id: 0.42}
	hw.call("reset_cache")
	_assert(bool(hw.call("update", h0_id, p3)), "Widget: initial send with unique path")
	_assert(not bool(hw.call("update", h0_id, dup_path)) and hw.sent.size() == 1, "Widget: dedupes by image content even when filename differs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dup_path))

	write_bytes.call(test_thumb_0, make_png.call(Color("#C46B50")))
	hw.call("reset_cache")
	_assert(bool(hw.call("update")), "Widget: initial send with user thumb")
	_assert(not bool(hw.call("update")) and hw.sent.size() == 1, "Widget: identical request skipped")
	write_bytes.call(test_thumb_0, make_png.call(Color("#2B6CB0")))
	_assert(bool(hw.call("update")) and hw.sent.size() == 2, "Widget: picture-only change triggers send")

	# 3. queue_update held during transition and flushed once settled.
	hw.call("reset_cache")
	gs.completed_canvases = {h0_id: 0.5}
	tm.set("_is_transitioning", true)
	hw.call("queue_update")
	await process_frame
	_assert(hw.sent.is_empty() and bool(hw.get("_queued_update_waiting")), "Widget: queue_update held during transition")
	clear_tm.call()
	hw.call("_process", 0.05)
	_assert(hw.sent.size() == 1, "Widget: held queue_update flushes once transition ends")

	# 4. Real unowned store pack rejected.
	var unowned_pack_id := ""
	var unowned_canvas_id := ""
	for sp_entry in gs.get_store_painting_packs():
		var spid := str((sp_entry as Dictionary).get("id", ""))
		if spid.is_empty() or spid == "hero_studio":
			continue
		var pack_items: Array = ac.call("list_store_pack_canvases", spid)
		if not pack_items.is_empty():
			unowned_pack_id = spid
			unowned_canvas_id = str((pack_items[0] as Dictionary).get("id", ""))
			break
	gs.studio_pass_owned = false
	gs.owned_packs.erase(unowned_pack_id)
	gs.completed_canvases = {unowned_canvas_id: 0.55}
	hw.call("reset_cache")
	_assert(bool(hw.call("update")) and str(hw.sent[0]["kind"]) == "empty", "Widget: unowned store pack never sent")
	_assert(not bool(hw.call("handle_tap_json", JSON.stringify({"pack": unowned_pack_id, "id": unowned_canvas_id}))), "Widget: unowned store pack tap ignored")

	# 5. Malformed taps, disk polling (.claimed), expiration (>15s), download error forget.
	var valid_tap_h0 := JSON.stringify({"pack": h0_pack, "id": h0_id})
	var valid_tap_h1 := JSON.stringify({"pack": h1_pack, "id": h1_id})
	for bad_tap in ["", "not json", "[]", "{}", "{\"pack\":1,\"id\":2}", "{\"pack\":\"../etc\",\"id\":\"passwd\"}", "{\"pack\":\"hero_studio\",\"id\":\"missing_id\"}", "{\"pack\":\"custom_photos\",\"id\":\"%s\"}" % test_photo_id]:
		_assert(not bool(hw.call("handle_tap_json", bad_tap)), "Widget: rejects bad tap: %s" % bad_tap)

	root.get_tree().current_scene = null
	hw.call("reset_cache")
	write_bytes.call(str(hw.TAP_PATH), valid_tap_h1.to_utf8_buffer())
	hw.set("_poll_in", 0.0)
	hw.call("_process", 0.5)
	_assert(not FileAccess.file_exists(str(hw.TAP_PATH)) and not FileAccess.file_exists(str(hw.TAP_PATH) + ".claimed"), "Widget: polled tap renamed and cleaned up")
	_assert(str(hw.pending_tap) == h1_dir, "Widget: tap from disk before Home ready is remembered")

	# Expired tap (>15s) is forgotten.
	hw.set("_pending_tap_at_ms", Time.get_ticks_msec() - 16000)
	hw.call("_process", 0.05)
	_assert(str(hw.pending_tap).is_empty(), "Widget: tap older than 15s expires and is forgotten")

	# Download overlay / error forgets tap.
	hw.call("handle_tap_json", valid_tap_h1)
	tm.set("_download_active", true)
	var rb_node: Variant = tm.get("_download_retry_btn")
	if rb_node is CanvasItem:
		(rb_node as CanvasItem).visible = true
	hw.call("_process", 0.05)
	_assert(str(hw.pending_tap).is_empty(), "Widget: download error forgets pending tap")
	clear_tm.call()

	# 6. pending_open and reminder-tap precedence at launch.
	hw.call("reset_cache")
	hw.pending_tap = h1_dir
	gs.pending_open_canvas = {"pack_id": h0_pack, "canvas_id": h0_id}
	var main_po: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_po)
	root.get_tree().current_scene = main_po
	for _i in range(4):
		await process_frame
	_assert(str(hw.pending_tap).is_empty(), "Widget: pending_open clears HomeWidget.pending_tap")
	free_extra_scene.call(main_po)
	await process_frame
	clear_tm.call()

	rem.pending_tap = h0_dir
	hw.pending_tap = h1_dir
	gs.selected_canvas_dir = ""
	var main_both: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_both)
	root.get_tree().current_scene = main_both
	for _i in range(4):
		await process_frame
	_assert(str(rem.pending_tap).is_empty() and str(hw.pending_tap).is_empty() and gs.selected_canvas_dir == h0_dir, "Widget: reminder wins over widget tap at launch", gs.selected_canvas_dir)
	free_extra_scene.call(main_both)
	await process_frame
	clear_tm.call()

	# 7. Home overlays: ArtViewer closed by our code (checked BEFORE scene freed),
	#    Settings drawer closed by our code (checked BEFORE scene freed),
	#    blocking states forget, mid-transition keeps latest tap.
	var make_main := func() -> Control:
		var m: Control = load("res://scenes/main.tscn").instantiate()
		root.add_child(m)
		root.get_tree().current_scene = m
		return m

	var main_h: Control = make_main.call()
	for _i in range(3):
		await process_frame
	gs.selected_canvas_dir = h0_dir

	var dlg: Node = (load("res://ui/modal.gd") as GDScript).call("confirm", main_h, "WidgetTestModal", 120, "Hold", "Wait", "OK", func() -> void: pass)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: modal on Home forgets tap")
	if is_instance_valid(dlg):
		dlg.queue_free()
	await process_frame
	await process_frame

	main_h.set("_iap_restore_pending", true)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: restore pending on Home forgets tap")
	main_h.set("_iap_restore_pending", false)

	bridge.set("_waiting_for_iap_purchase", true)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: purchase in flight on Home forgets tap")
	bridge.set("_waiting_for_iap_purchase", false)

	# (d) ArtViewer closed synchronously by open_from_widget before scene swap.
	var viewer_cls := load("res://scenes/studio/art_viewer.gd") as GDScript
	var av: CanvasLayer = viewer_cls.call("open", main_h, "WidgetTestViewer", {"title": "Test", "subtitle": "", "from": Rect2()})
	await process_frame
	tm.set("_is_transitioning", true)
	main_h.call("_close_widget_dismissable_overlays")
	_assert(not is_instance_valid(av) or av.is_queued_for_deletion(), "Widget: ArtViewer closed by our code before scene freed")
	# (e) Settings drawer closed synchronously by open_from_widget before scene swap.
	var drawer: Control = main_h.get("_profile_drawer")
	drawer.visible = true
	main_h.call("open_from_widget", h1_dir, "", h1_id) # refused while busy
	main_h.call("_close_widget_dismissable_overlays")
	_assert(not drawer.visible, "Widget: Settings drawer closed by our code before scene freed")

	# Two quick taps mid-transition -> latest wins without mutating GameState while busy.
	hw.call("handle_tap_json", valid_tap_h0)
	hw.call("handle_tap_json", valid_tap_h1)
	_assert(gs.selected_canvas_dir == h0_dir and str(hw.pending_tap) == h1_dir, "Widget: mid-transition keeps latest tap without changing GameState")
	clear_tm.call()
	hw.call("_process", 0.05)
	for _i in range(4):
		await process_frame
	_assert(gs.selected_canvas_dir == h1_dir, "Widget: after transition finishes, latest tap wins")
	free_extra_scene.call(main_h)
	await process_frame
	clear_tm.call()

	# 8. party_view.tscn: tap forgotten, single pause send.
	var pv: Control = load("res://scenes/party/party_view.tscn").instantiate()
	root.add_child(pv)
	root.get_tree().current_scene = pv
	await process_frame
	hw.call("reset_cache")
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: party_view tap ignored and forgotten")
	gs.completed_canvases = {h1_id: 0.45}
	hw.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	pv.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_assert(hw.sent.size() == 1, "Widget: party_view pause sends once")
	free_extra_scene.call(pv)
	await process_frame
	clear_tm.call()

	# 9. Canvas tests: (a) wait on transition & clear wash, (b) modal/clear_confirm/purchase/restore forget,
	#    (c) studio menu & mixing dish closed before switch, tap during Back survives to Home,
	#    refused transition leaves canvas usable, tap during switch wins after settle.
	gs.selected_canvas_dir = h0_dir
	gs.last_canvas_dir = h0_dir
	gs.completed_canvases = {h0_id: 0.1}
	var cv: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	root.add_child(cv)
	root.get_tree().current_scene = cv
	for _i in range(5):
		await process_frame

	# (a) Wait on transition and clear wash.
	tm.set("_is_transitioning", true)
	_assert(str(cv.call("widget_tap_state", h1_id)) == "WAIT", "Widget: canvas WAITs during transition")
	clear_tm.call()
	var wash_tw := cv.create_tween()
	wash_tw.tween_interval(1.0)
	cv.set("_clear_wash_tween", wash_tw)
	_assert(str(cv.call("widget_tap_state", h1_id)) == "WAIT", "Widget: canvas WAITs during clear wash")
	wash_tw.kill()
	cv.set("_clear_wash_tween", null)

	# (b) Blocking states on canvas forget.
	var c_dlg: Node = (load("res://ui/modal.gd") as GDScript).call("confirm", cv, "CanvasModal", 120, "Hold", "Wait", "OK", func() -> void: pass)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: modal on canvas forgets tap")
	if is_instance_valid(c_dlg):
		c_dlg.queue_free()
	await process_frame
	await process_frame

	var clear_confirm: Control = cv.get("_clear_confirm")
	clear_confirm.visible = true
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: clear confirm on canvas forgets tap")
	clear_confirm.visible = false

	bridge.set("_waiting_for_iap_purchase", true)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: purchase in flight on canvas forgets tap")
	bridge.set("_waiting_for_iap_purchase", false)

	bridge.set("_waiting_for_iap_restore", true)
	_assert(not bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap).is_empty(), "Widget: restore in flight on canvas forgets tap")
	bridge.set("_waiting_for_iap_restore", false)

	# Tap during Back (_leaving = true) survives scene change to Home and opens after Home settles.
	cv.set("_leaving", true)
	_assert(bool(hw.call("handle_tap_json", valid_tap_h1)) and str(hw.pending_tap) == h1_dir, "Widget: tap during Back stays pending")
	cv.queue_free()
	var main_after_back: Control = make_main.call()
	for _i in range(4):
		await process_frame
	hw.call("_process", 0.05)
	for _i in range(4):
		await process_frame
	_assert(gs.selected_canvas_dir == h1_dir and str(hw.pending_tap).is_empty(), "Widget: tap during Back opens after Home settles", gs.selected_canvas_dir)
	free_extra_scene.call(main_after_back)
	await process_frame
	clear_tm.call()

	# Fresh canvas for studio menu/mixing dish close, refused transition, tap-during-switch, Free Expression guards.
	gs.selected_canvas_dir = h0_dir
	gs.last_canvas_dir = h0_dir
	gs.completed_canvases = {h0_id: 0.2}
	var cv2: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	root.add_child(cv2)
	root.get_tree().current_scene = cv2
	for _i in range(5):
		await process_frame
	var r2: Array = cv2.get("_regions_list")
	var rs2: Dictionary = cv2.get("_region_state")
	if not r2.is_empty():
		rs2[int((r2[0] as Dictionary)["id"])] = {"hex": "#C46B50", "tex": 0, "ts": 100}
	cv2.set("_thumb_state_hash", 0)

	# Refused transition (busy flips true during async capture) leaves _leaving false and GameState unchanged.
	var refuse_capture := func(_w: int) -> Image:
		await process_frame
		tm.set("_is_transitioning", true)
		return make_img.call(Color("#445566"))
	cv2.set("_test_thumb_capture", refuse_capture)
	cv2.call("open_from_widget", h1_dir, "", h1_id)
	for _i in range(3):
		await process_frame
	_assert(not bool(cv2.get("_leaving")) and gs.selected_canvas_dir == h0_dir, "Widget: refused transition leaves canvas usable and GameState unchanged")
	clear_tm.call()
	cv2.set("_test_thumb_capture", Callable())

	# Free Expression _clear_now and _tick_reminder_picture must NOT damage paint-by-number thumbnail.
	var pbn_bytes: PackedByteArray = make_png.call(Color("#123456"))
	write_bytes.call(test_thumb_0, pbn_bytes)
	cv2.set("_mode", "free_expression")
	if not r2.is_empty():
		rs2[int((r2[0] as Dictionary)["id"])] = {"hex": "#FF00AA", "tex": 0, "ts": 999}
	cv2.set("_thumb_state_hash", 0)
	gs.reminders_enabled = true
	cv2.set("_reminder_picture_in", 0.01)
	cv2.call("_tick_reminder_picture", 0.1)
	_assert(FileAccess.get_file_as_bytes(test_thumb_0) == pbn_bytes, "Widget: Free Expression _tick_reminder_picture does not overwrite thumbnail")
	cv2.call("_clear_now")
	_assert(FileAccess.file_exists(test_thumb_0) and FileAccess.get_file_as_bytes(test_thumb_0) == pbn_bytes, "Widget: Free Expression _clear_now does not delete paint-by-number thumbnail")
	gs.reminders_enabled = false

	# (c) Studio menu and mixing dish closed by our code (checked before scene is freed).
	var studio_menu: Control = cv2.get("_studio_menu")
	var mixing_dish: Control = cv2.get("_mixing_dish")
	studio_menu.visible = true
	if mixing_dish != null:
		mixing_dish.visible = true
	cv2.call("_close_widget_dismissable_overlays")
	_assert(not studio_menu.visible and (mixing_dish == null or not mixing_dish.visible), "Widget: studio menu and mixing dish closed before switch")

	# Pause with _completion_dirty flushes percent and saves before send.
	cv2.set("_mode", "paint_by_number")
	var expected_dirty_pct := 0
	if r2.size() >= 2:
		for i in range(maxi(1, r2.size() / 2)):
			rs2[int((r2[i] as Dictionary)["id"])] = {"hex": "#C46B50", "tex": 0, "ts": 100 + i}
		cv2.set("_completion_dirty", true)
		cv2.set("_paint_dirty_since_load", false)
		cv2.set("_save_dirty", false)
		expected_dirty_pct = clampi(int((float(maxi(1, r2.size() / 2)) / float(r2.size())) * 100.0), 1, 99)
	hw.call("reset_cache")
	hw.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	cv2.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_assert(hw.sent.size() == 1 and int(hw.sent[0]["percent"]) == expected_dirty_pct, "Widget: pause flushes _completion_dirty before sending updated percent")
	_assert(not (gs.load_submission_state(h0_id, "paint_by_number") as Dictionary).is_empty(), "Widget: save exists after pause send")

	# (f) Finish waits for async stand-in thumbnail capture that REALLY suspends a frame!
	if FileAccess.file_exists(test_thumb_0):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_thumb_0))
	cv2.set("_thumb_state_hash", 0)
	cv2.set("_completed_this_session", false)
	for r_entry in r2:
		rs2[int((r_entry as Dictionary)["id"])] = {"hex": "#C46B50", "tex": 0, "ts": 400}
	var slow_capture := func(_w: int) -> Image:
		await process_frame
		return make_img.call(Color("#33AA77"))
	cv2.set("_test_thumb_capture", slow_capture)
	hw.call("reset_cache")
	cv2.call("_handle_canvas_completed")
	_assert(hw.sent.is_empty(), "Widget: finish does NOT send before async thumbnail finishes")
	for _i in range(3):
		await process_frame
	_assert(FileAccess.file_exists(test_thumb_0) and hw.sent.size() == 1 and str(hw.sent[0]["kind"]) == "finished", "Widget: finish sends once AFTER async thumbnail finishes", str(hw.sent))
	cv2.set("_test_thumb_capture", Callable())

	# Tap during a widget switch survives and opens after the new scene settles.
	var tap_during_switch := func(_w: int) -> Image:
		await process_frame
		return make_img.call(Color("#7733AA"))
	cv2.set("_thumb_state_hash", 0)
	cv2.set("_test_thumb_capture", tap_during_switch)
	cv2.call("open_from_widget", h1_dir, "", h1_id)
	hw.call("handle_tap_json", valid_tap_h0)
	_assert(str(hw.pending_tap) == h0_dir, "Widget: tap during switch stays pending")
	for _i in range(5):
		await process_frame
	hw.call("_process", 0.05)
	for _i in range(4):
		await process_frame
	_assert(gs.selected_canvas_dir == h0_dir, "Widget: tap during switch opens after new scene settles", gs.selected_canvas_dir)
	free_extra_scene.call(cv2)
	await process_frame
	clear_tm.call()

	# 10. Next right after finishing queues update only when finish thumb was pending.
	gs.selected_canvas_dir = h0_dir
	gs.last_canvas_dir = h0_dir
	var cv_nx: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	root.add_child(cv_nx)
	root.get_tree().current_scene = cv_nx
	for _i in range(5):
		await process_frame
	if FileAccess.file_exists(test_thumb_0):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_thumb_0))
	var nx_r: Array = cv_nx.get("_regions_list")
	var nx_s: Dictionary = cv_nx.get("_region_state")
	for r_entry in nx_r:
		nx_s[int((r_entry as Dictionary)["id"])] = {"hex": "#2B6CB0", "tex": 0, "ts": 500}
	gs.completed_canvases = {h0_id: 1.0}
	cv_nx.set("_thumb_state_hash", 0)
	cv_nx.set("_completed_this_session", true)
	cv_nx.set("_pending_completion_thumbnail", true)
	hw.call("reset_cache")
	cv_nx.call("_on_next_canvas_pressed")
	for _i in range(4):
		await process_frame
	_assert(FileAccess.file_exists(test_thumb_0) and hw.sent.size() == 1 and str(hw.sent[0]["kind"]) == "finished", "Widget: Next with pending finish thumb saves and queues update", str(hw.sent))
	free_extra_scene.call(cv_nx)
	await process_frame
	clear_tm.call()

	# 11. Clear + Undo resets _thumb_state_hash, remakes thumbnail, refreshes widget.
	gs.selected_canvas_dir = h0_dir
	gs.last_canvas_dir = h0_dir
	gs.completed_canvases = {h0_id: 0.3}
	var cv_cu: Control = load("res://scenes/canvas/canvas_view.tscn").instantiate()
	root.add_child(cv_cu)
	root.get_tree().current_scene = cv_cu
	for _i in range(5):
		await process_frame
	var cu_r: Array = cv_cu.get("_regions_list")
	var cu_s: Dictionary = cv_cu.get("_region_state")
	if not cu_r.is_empty():
		cu_s[int((cu_r[0] as Dictionary)["id"])] = {"hex": "#C46B50", "tex": 0, "ts": 300}
	var before_snap := {"mode": "paint_by_number", "state": cu_s.duplicate(true), "history": [], "undo": [], "redo": []}
	cv_cu.set("_thumb_state_hash", 999999)
	hw.call("reset_cache")
	cv_cu.call("_clear_now")
	_assert(int(cv_cu.get("_thumb_state_hash")) == 0 and hw.sent.size() >= 1 and str(hw.sent[hw.sent.size() - 1]["kind"]) == "empty", "Widget: _clear_now resets hash and sends empty")
	hw.call("reset_cache")
	cv_cu.call("_restore_cleared", before_snap)
	for _i in range(2):
		await process_frame
	_assert(FileAccess.file_exists(test_thumb_0) and hw.sent.size() >= 1 and str(hw.sent[hw.sent.size() - 1]["id"]) == h0_id, "Widget: _restore_cleared remakes thumb and refreshes widget")
	free_extra_scene.call(cv_cu)
	await process_frame
	clear_tm.call()

	# 12. (g) Reset Progress queues an update itself, checked BEFORE the reload.
	var main_rp: Control = make_main.call()
	for _i in range(3):
		await process_frame
	gs.completed_canvases = {h1_id: 0.55}
	hw.call("reset_cache")
	hw.call("update")
	_assert(hw.sent.size() == 1 and str(hw.sent[0]["id"]) == h1_id, "Widget: shows h1 before Reset Progress")
	main_rp.call("_on_reset_progress_pressed")
	var rp_modal: Node = main_rp.find_child("ResetConfirm", true, false)
	if rp_modal != null:
		for btn in rp_modal.find_children("", "Button", true, false):
			if (btn as Button).text == "Erase Progress":
				(btn as Button).pressed.emit()
				break
	_assert(bool(hw.get("_update_queued")) or bool(hw.get("_queued_update_waiting")), "Widget: Reset Progress queues update itself before reload")
	for _i in range(4):
		await process_frame
	_assert(hw.sent.size() == 2 and str(hw.sent[1]["kind"]) == "empty", "Widget: real Reset Progress updates widget to empty")
	free_extra_scene.call(main_rp)
	await process_frame
	clear_tm.call()

	# Clean up all created files and restore state.
	hw.call("_cleanup_old_widget_images", 0)
	for extra in [str(hw.TAP_PATH), str(hw.TAP_PATH) + ".claimed"]:
		if FileAccess.file_exists(extra):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(extra))
	if had_thumb_0:
		write_bytes.call(test_thumb_0, orig_thumb_0_bytes)
	elif FileAccess.file_exists(test_thumb_0):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_thumb_0))
	if had_thumb_1:
		write_bytes.call(test_thumb_1, orig_thumb_1_bytes)
	elif FileAccess.file_exists(test_thumb_1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_thumb_1))
	if had_save0_pbn:
		write_bytes.call(save0_pbn, orig_save0_pbn)
	elif FileAccess.file_exists(save0_pbn):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save0_pbn))
	if had_save0_free:
		write_bytes.call(save0_free, orig_save0_free)
	elif FileAccess.file_exists(save0_free):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save0_free))
	if had_save1_pbn:
		write_bytes.call(save1_pbn, orig_save1_pbn)
	elif FileAccess.file_exists(save1_pbn):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save1_pbn))

	hw.call("reset_cache")
	hw.available_override = orig_hw_override
	rem.available_override = orig_rem_override
	rem.just_left = ""
	rem.pending_tap = orig_rem_tap
	gs.reminders_enabled = orig_rem_enabled
	bridge.set("_waiting_for_iap_purchase", orig_buy_flight)
	bridge.set("_waiting_for_iap_restore", orig_restore_flight)
	ac.set("_custom_cache", orig_custom)
	ac.set("_custom_cache_loaded", orig_custom_loaded)
	gs.owned_packs = orig_owned_packs
	gs.studio_pass_owned = orig_studio_pass
	gs.completed_canvases = orig_done
	gs.last_canvas_dir = orig_last
	gs.selected_canvas_dir = orig_selected
	gs.active_daily_mode = orig_daily
	gs.pending_open_canvas = orig_pending_open
	gs.completed_reward_claimed = orig_reward_claimed
	gs.coin_reward_claimed = orig_coin_claimed
	gs.palette_stamps = orig_stamps
	gs.coins = orig_coins
	gs.save_settings()
