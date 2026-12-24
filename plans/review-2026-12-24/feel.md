# Feel findings (painting screen and payoff moments)

Scripts and frames: scratchpad/work/feel/ (f1_tap.gd -> f1/, f2_flow.gd -> f2/). Phone 393x852 unless noted. Real ScreenTouch input pushed through the viewport.
Line numbers are at c88f354. Already covered elsewhere, not repeated here: CANVAS-5 (tapping a painted region buzzes), BUTTONS-4 (closing the menu also paints), BUTTONS-6 (38pt banner buttons).
Ranked roughly by how much a small change gains.

### FEEL-1: The swatch-complete and picture-complete haptics never play on iPhone
- Severity: high (the two biggest tactile payoffs are silent on every device)
- Evidence: by reading both sides, plus call order checked. Not testable without a device.
- Where: canvas_controller.gd:1567 (`trigger_haptic("light")` in `_apply_paint_action`), then in the same call stack :2680 (`"success"` in `_check_swatch_completion`) and :1656 (`"success"` in `_handle_canvas_completed`). Native: ios/plugins/chalkin_share/chalkin_share.m:365 drops any haptic within 0.04 s of the previous one, whatever its kind.
- What happens: the finishing tap sends "light" first. Both calls are queued to the main queue in the same frame, so "success" arrives less than 1 ms later and is dropped. Players feel the same soft tick on the last shape of a colour and on the last shape of the picture as on any other tap.
- Fix (GDScript only, no plugin rebuild): in `_apply_paint_action`, skip the "light" haptic when this fill completes the swatch or the canvas. For example, compute `var finishes := _mode == "paint_by_number" and _count_remaining_for_swatch(_active_palette_idx) == 0` after writing `_region_state`, and only send "light" when it is false. Better long term, in chalkin_share.m: apply the 40 ms throttle only to `light`/`tap`/`fill_soft`/`selection`, never to `success`/`wax_seal`/`error`.
- Risk: low. No owner decision.

### FEEL-2: The wax seal uses a generic "medium" tap; its own heavy two-beat pattern is never used
- Severity: low (quick win)
- Evidence: by reading. chalkin_share.m defines `wax_seal` (0.95 then 0.40 at +80 ms), and nothing in GDScript sends it (grep: the only caller is a test).
- Where: canvas_controller.gd:386 `IOSBridge.trigger_haptic("medium")`
- Fix: change "medium" to "wax_seal". One word.
- Risk: none.

### FEEL-3: A wrong tap fires iOS's system "Error" notification haptic (a harsh triple buzz)
- Severity: medium (cozy-game tone; players hit this tens of times per picture)
- Evidence: by reading. `error` maps to `UINotificationFeedbackTypeError` (chalkin_share.m, the `error` branch), the same buzz as a failed Apple Pay. Reproduced in game that the wrong-tap path runs on ordinary mis-taps and on the first tap of every double-tap (FEEL-5).
- Where: canvas_controller.gd:1507 (wrong colour) and :1481 (locked swatch).
- What happens: Happy Color, Lake and Zen Color give either no haptic or one soft tick on a wrong tap. A triple buzz reads as "you failed", the opposite of the calm brand. With the existing chalk ring, label pulse and swatch nudge, the visual cue is already clear.
- Fix: send "selection" (one crisp 0.50/0.85 tick that already exists natively, distinct from the soft 0.35/0.30 fill) at :1507 and :1481. Or add a native `wrong_soft` (one transient, intensity 0.30, sharpness 0.15) at the next plugin rebuild.
- Risk: low. Taste call, but strongly recommended.

### FEEL-4: Pan inertia is almost absent; a fast flick stops dead
- Severity: medium (felt on every pan when zoomed in)
- Evidence: reproduced. f1_tap.gd flicks at the 2200 pt/s cap at zoom 1.2: the camera glides 47 world px = 56 pt in total, and stops after about 15 frames (log line "FLING"). iOS scroll views glide about v x 0.5 s, so roughly 1000 pt for the same flick.
- Where: canvas_camera.gd:122 `_pan_velocity.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))`, which is a 55 ms time constant.
- Fix: 18.0 -> 5.0 (200 ms time constant, about 440 pt of glide from 2200 pt/s). Keep the 28 pt/s stop speed. The 65 ms "finger held still" reset in `_erase_touch` already stops accidental glides.
- Risk: low. Tune on device (4 to 6).

### FEEL-5: Double-tap zoom: 220 ms window is too tight, the first tap error-buzzes, and it jumps to 7.5x
- Severity: medium
- Evidence: reproduced (f1/ph_06_doubletap_gap150.png). Press-to-press gap of 150 ms: zooms. Gap of 260 ms: nothing happens (log "DT gap=0.26 ... zoom_after=0.3216"). On the 150 ms run the first tap landed on a colour-5 region with colour 9 active, so it played the wrong-tap error, ring and swatch nudge before the zoom (the palette scrolled to 5). The zoom lands on 2.40 against a phone fit of 0.32: 7.5x, with visibly stair-stepped line art and two labels on screen.
- Where: canvas_camera.gd:10 `DOUBLE_TAP_MS := 220`, :12 `DOUBLE_TAP_ZOOM := 2.4`, :345 `maxf(DOUBLE_TAP_ZOOM, _home_zoom * 1.8)`. canvas_controller.gd:1500-1510 (the wrong-tap branch fires on the first tap).
- Fix: (a) `DOUBLE_TAP_MS` 220 -> 300 (close to UIKit's default). (b) Make the target relative to fit: `clampf(_home_zoom * 3.5, _min_zoom, MAX_ZOOM)`, about 1.13 on phone (smallest region still 13 pt across, 95% above 22 pt) and about 1.5 on iPad. (c) In the wrong-tap branch, delay the error ring, sound and haptic by `DOUBLE_TAP_MS` (one `create_timer`) and drop it if `_camera` reports a double tap meanwhile. A correct fill must stay instant.
- Risk: (a) and (b) low. (c) is about 15 lines; wrong-tap feedback becomes 300 ms late, which is fine for a negative cue.

### FEEL-6: Hint zooms to 5.8x and does not show which shape it means
- Severity: medium (hints are a paid resource; the payoff should feel precise)
- Evidence: reproduced (f2/ph_10_hint_t0300.png, _t1000, _t2600). On phone the hint glides to zoom 1.85 (fit 0.32). For 2.4 s it tints every unfilled region of that colour with gold over the existing blue-grey hatch, which reads as khaki. Because the selected colour's regions are already hatched, the tint adds nothing; nothing marks the one region the camera moved to.
- Where: canvas_controller.gd:2270 (`_hint_timer = 2.4`), :2277 and :3869 (`maxf(_camera.zoom.x, 1.85)`). Shader canvas_fill.gdshader, the "Hint pulse" block (palette-wide).
- Fix: (a) Zoom relative to fit: `maxf(_camera.zoom.x, _camera._home_zoom * 3.0)`, and keep the 0.58 s glide. (b) Pulse only the target region: add `uniform highp int hint_region_id`, set it to `best_region.id`, and replace the palette-wide check with `id == hint_region_id`. Use a brighter warm lift (mix toward vec3(1.0, 0.86, 0.45) at 0.35 + 0.25 x pulse) so it shows through the hatch. (c) Also call `_label_overlay.pulse_region(rid)` twice. Happy Color and Zen Color both zoom to one shape and blink it.
- Risk: low. Shader edit is about 5 lines.

### FEEL-7: Finishing a colour jumps back to colour 1 instead of moving on to the next
- Severity: low/medium (felt on every colour change; up to 18 colours per picture)
- Evidence: reproduced (f2 log "AUTOADV active now=1 was=5", frames f2/ph_21_swatch_t0500.png). After colour 5 is finished, the rail scrolls back to 1 and the "← More" cue appears because colour 1's shapes are elsewhere.
- Where: canvas_controller.gd:2717 `for p in _palette:` starts from the first entry every time.
- Fix: start the search at the entry after `completed_idx` and wrap around (`for k in _palette.size(): var p := _palette[(start + k) % _palette.size()]`). That is what Happy Color, Lake and Zen Color do.
- Risk: low.

### FEEL-8: The finishing tap hard-cuts the camera to the full view instead of gliding
- Severity: medium (it happens at the single most important moment of every picture)
- Evidence: reproduced (work/feel/f4_hitch.gd, f3/ log). Zoomed in at 0.90, tap the last shape: the next frame is already at 0.32 with `is_gliding=false` (frame delta 0.075 s, so the 0.38 s glide did not just finish). A stack captured on `zoom_changed` with `godot -d` shows `_sync_camera_bounds` -> `configure_bounds(reset_view=true)`. Compare: a plain `reset_zoom()` glides 0.85, 0.81, 0.76... Frames: f2/ph_30_complete_before.png (zoomed in) then f2/ph_31_complete_t0050.png (full view, 50 ms later).
- Where: canvas_controller.gd:530. `_fit_celebration_banner_size()` ends with `call_deferred("_sync_camera_bounds", true)`; `_handle_canvas_completed` defers that fit, and the wax seal press runs it again. `configure_bounds(..., true)` kills the `reset_zoom()` tween started at :1660 and teleports the camera. When the banner fades in (about 2.8 s) the picture also jumps up about 30 pt, because the fit rect now leaves room for the banner (compare ph_31_complete_t2800 with t3400).
- Fix: at :530, use `call_deferred("_refit_glide")` with `func _refit_glide(): _sync_camera_bounds(false); _camera.reset_zoom()`. `configure_bounds(false)` updates the home centre and zoom without moving the camera; `reset_zoom()` then glides there with its 0.38 s quart ease-out.
- Risk: low.

### FEEL-9: The finishing tap freezes the game for about 75 ms (Mac M4), mostly to render a thumbnail
- Severity: medium (it lands on the last tap: the final bloom, the stinger start and the reveal all start late; an iPhone will be slower than an M4)
- Evidence: reproduced. f4_hitch.gd times the synchronous work of the release event: a normal tap takes 1.4 to 3.2 ms, the finishing tap 74 to 80 ms. `_save_colored_thumbnail()` alone takes 57 ms (CPU render of the 320 px thumbnail and a PNG write).
- Where: canvas_controller.gd `_handle_canvas_completed` (:1653 `_save_colored_thumbnail()`, then `_flush_pending_save()`).
- Fix: move `_save_colored_thumbnail()` out of the tap frame. Call it from `_reveal_celebration_banner()` (the reveal is over and the picture is still, so a hitch is invisible there), and keep the existing calls in `_on_next_canvas_pressed`/back as a safety net. Keep `_flush_pending_save()` where it is: the progress save is cheap and must not be lost.
- Risk: low. If the app is killed during the 3 s reveal, the library shows the previous thumbnail until the next save; the region state itself is already saved.

### FEEL-10: Completion confetti and fill sparkles are sized in canvas pixels, so on a phone they are 1 to 3 pt specks
- Severity: medium (the confetti is the celebration's only particle moment, and on phone it is effectively invisible)
- Evidence: reproduced (f2/ph_31_complete_t0250.png: a few coloured dots at the cup's rim, about 2 px each). Also worked out from the code: both effects are CPUParticles2D added next to the canvas sprite (world space). The camera is back at fit (phone 0.32, iPad about 0.43) when confetti fires, so `scale_amount` 4.5 to 8.5 world px becomes 1.4 to 2.7 pt, and the 90 to 220 px/s speed becomes 29 to 71 pt/s. 28 particles in total. Fill sparkles (3.5 to 7 px, 45 to 120 px/s) are about 1 to 2 pt at fit, but 8 to 17 pt squares flying 290 pt/s after a double-tap to 2.4x. Their colour is the fill colour lightened by 0.18, drawn over that same fill, so contrast is low anyway.
- Where: canvas_controller.gd `_spawn_completion_confetti` (:3705) and `_spawn_pigment_sparkles` (:3674).
- Fix: confetti in screen space. Add the particles to `_hud_layer` at the canvas's on-screen centre, or across the top edge of the visible rect pointing down. Proposed: amount 7 -> 18 per colour (72 total), scale 4.5-8.5 -> 6-11, velocity 90-220 -> 260-520, gravity 90 -> 520, lifetime 1.1 -> 1.6, and free after 1.8 s. Sparkles: multiply scale and velocity by `1.0 / _camera.zoom.x` so they stay 3.5 to 7 pt on screen at any zoom, and use `fill_color.lightened(0.45)` for contrast. Optionally fire the confetti from `_reveal_celebration_banner()` (the climax) rather than the first frame, when the canvas has just been wiped for the reveal replay.
- Risk: low. The particle counts are tiny. Taste on timing.

### FEEL-11: The first-session tutorial never teaches zoom, but the first picture needs it
- Severity: medium (new players on phones)
- Evidence: reproduced (f3/ph_40_ftue_start.png, f3 log). New players start on hero_camellia_teacup (155 shapes, 18 colours). At phone fit (zoom 0.32) the twelve colour-1 shapes are 11 to 35 pt across (log), and across all 196 pictures 88% of shapes are under 22 pt at that zoom. The tutorial shows "Tap any shaded shape to paint", then after the first tap "Tip: Drag across matching shapes to sweep". After the third tap it ends for good (`ftue_completed = true`, canvas_controller.gd:1599-1603). Pinch zoom and double-tap are never mentioned, and the nearest-shape snap is only 14 pt.
- Where: canvas_controller.gd:1589-1604 (`_apply_paint_action` FTUE block); first chip text at :1209.
- Fix: after the third tap, show one last chip, "Pinch to zoom in on small shapes", instead of ending immediately. Hide it on the first pinch or double-tap (`_on_camera_zoom_changed` with `_camera.is_zoomed_in()`) or after 5 s, then set `ftue_completed`. Happy Color and Zen Color both coach zoom in their first picture.
- Risk: low. Chip copy is the owner's call.
- Side note (dead code, no player impact): `_is_free_ftue_hints()` (:935) checks for `ftue_sunlit_fern`, a mock canvas that new players never open. Free tutorial hints never apply on the real first picture. Because the tutorial ends after 3 taps anyway, fix it with this item or delete it.

### FEEL-12: Max zoom is 6x absolute (about 19x fit on phone): line art turns to blurry stair-steps long before the limit
- Severity: low
- Evidence: reproduced visually at 2.4x (f1/ph_06_doubletap_gap150.png already shows stepped lines). Measured: across all 45,097 shapes, the smallest (inscribed radius 5.8 px) is already 28 pt across at zoom 2.4. Zooming further only magnifies 1200x1600 textures; at 6x on a 3x screen one texel spans 18 device pixels.
- Where: canvas_camera.gd:7 `const MAX_ZOOM := 6.0`.
- Fix: 6.0 -> 3.0 (smallest shape 35 pt across, 4 to 5 device pixels per texel on iPad). The "+" button then disables sooner, which is correct.
- Risk: low.

### FEEL-13 (IDEA): The watercolour bloom is only visible on the largest shapes; most fills look instant and flat
- Severity: low (brand feel: "watercolour" is the hook)
- Evidence: reproduced plus worked out. At zoom 1.0 one of the biggest shapes (inscribed radius 54 px) is fully covered by 119 ms (f1/ph_02_bloom_01_t022.png shows a half-wet blob, ph_02_bloom_02_t119.png is done). A large tea shape at 0.9 is half covered at 100 ms (f2/ph_21_swatch_t0100.png), and that frame looks lovely. But the wave radius is in whole-canvas UV units (`wave = 0.22t + 0.98t³`, t = elapsed / 0.52 s, canvas_fill.gdshader bloom block). A median shape (radius 22 px = 0.014 UV) is covered at t of about 0.06, roughly 30 ms or 2 frames, so the bloom and wet ring never show. The curve also eases in (slow start, fast end), the opposite of ink spreading from a drop.
- Where: canvas_fill.gdshader (bloom loop), canvas_controller.gd `_start_bloom` (:1741) and `BLOOM_DURATION_DEFAULT := 0.52`.
- Fix: send a per-slot scale. Put the shape's inscribed radius in UV units in `bloom_origins[i]` (pack it as a 4th component with `vec4`, or in a new `bloom_scales[32]`). In the shader use `dist / scale` with an ease-out wave, `wave = 1.0 - pow(1.0 - t, 3.0)` mapped to 0..2.2 radii, and drop the duration to 0.34 s. Every fill then visibly blooms for about a third of a second, small or large. Tap-to-first-pixel latency is unchanged.
- Risk: low/medium (shader edit, with the `t >= 0.999` safety already in place). Taste: check on device.

### FEEL-14: The "More →" edge cue spends a hint without saying so, and shows while matching shapes are already on screen
- Severity: low (needs an owner decision; the cost is documented in GAME_OVERVIEW.md:197 as intended)
- Evidence: reproduced. f1/ph_02_bloom_02_t119.png: "← More" is showing while a hatched colour-1 shape is clearly visible at the left edge, because only shape centroids are tested (`vis_rect.has_point(sp)`). By reading: `_on_edge_cue_pressed` (:3862) calls `GameState.consume_hint()`. The pill says only "More →", which reads as free navigation, and the hint count in the top bar drops silently.
- Where: canvas_controller.gd `_update_edge_cue` (:3874 onwards) and `_on_edge_cue_pressed` (:3862).
- Fix: (a) Hide the cue when any matching shape's bbox (`bbox_uv`, already in meta) intersects the visible rect, not just its centroid. (b) Owner decision: make the cue free (it only pans; the hint button is the paid helper), or show the cost on the pill ("More → 💡1").
- Risk: (a) low. (b) economy decision.

### FEEL-15 (IDEA): No way to skip the 3 s reveal, and a stamp tap is required before Next
- Severity: low (owner taste)
- Evidence: reproduced (f2 log). From the last tap: 1.5 s bottom-up replay (canvas input blocked by `_timelapse_active`), 1.2 s art reveal, 0.34 s banner fade. The banner then offers only "Stamp Wax Seal"; Next, Save, Video and Library appear after that tap. That is lovely the first few times. By the 30th picture it is about 3.5 s plus a mandatory tap before "Next", and the menu Replay has the same unskippable 1.5 s. Happy Color and Zen Color let a tap skip their finish animation.
- Where: canvas_controller.gd `_play_bottom_up_reveal` (:2474), `_finish_timelapse`, `_on_stamp_wax_seal_pressed` (:381).
- Fix: during the replay or reveal, a canvas tap jumps to the end (set `_timelapse_idx` to the end, `_set_art_reveal(1.0)`, `_reveal_celebration_banner()`). Optionally show Next next to the stamp button, or auto-stamp from the second completed picture onwards.
- Risk: low. The stamp ritual is a product choice.

## Checked and fine
- Tap latency: in Paint-by-Number a tap paints on release (needed so a pan never paints). The release work is 1.4 to 3.2 ms and the bloom starts the same frame (f4 log). Zoomed out, a drag sweeps; zoomed in, a drag pans after a 20 pt dead zone. Pinch cancels a pending tap. The 14 pt nearest-shape snap makes small shapes forgiving.
- Wrong-tap visuals: chalk ring (0.26 s), label pulse (0.32 s) and a swatch nudge that scrolls the rail to the right colour (f1/ph_04_wrong_*). Clear without being loud; only the haptic is harsh (FEEL-3).
- Selected-colour hatch: high contrast and readable at fit and zoomed (f1/ph_00_fit.png). Selected labels stay drawn down to small shapes; others fade at alpha 0.32 and hide below 9 pt, so the fit view is not cluttered.
- Swatch-complete moment: progress ring, check mark, cream shimmer (0.16 s up, 0.34 s down), a 0.35 s pause so the check is seen, then auto-advance with a 0.28 s rail scroll (f2/ph_21_*). The timing is good; only the direction (FEEL-7) and the missing haptic (FEEL-1) need work.
- Camera eases: reset 0.38 s quart-out, hint glide 0.58 s cubic in-out, double-tap 0.32 s cubic-out, +/- buttons 0.22 s. All well chosen. Pinch is clamped per step (0.75 to 1.35x), and pan bounds keep every plate edge reachable past the HUD.
- Completion art: the bottom-up replay into the original-art reveal, with the shimmer band, looks beautiful (f2/ph_31_complete_t0800 to t3400). The HUD fades out over 0.38 s, the banner fades in over 0.34 s, the wax seal drops in with a back ease (1.6 -> 1.0, 0.32 s), and the living-breath shimmer runs after completion.
- Next: picks the next unlocked picture in the pack (wraps, skips locked ones) and uses the normal scene transition (f2/ph_33_*).
- Haptics setting: both `IOSBridge.trigger_haptic` and `UITheme.trigger_haptic` return early when `haptics_enabled` is off. There is no double buzz on iOS (UITheme defers to the bridge). Fill haptics during a fast sweep are capped at 25 Hz by the native 40 ms throttle, which is fine for light ticks (FEEL-1 asks to exempt only the payoff kinds).
- Reduced motion: bloom becomes a crossfade, pulses go static, particles, rings and the reveal are skipped, and camera moves become instant. Checked by reading every `reduced_motion` branch in canvas_controller.gd, canvas_camera.gd and label_overlay.gd.
- Hint flow: chooses the nearest unfilled shape of the active colour, switches colour if needed, and the out-of-hints modal appears at zero.
- Not covered: device-only feel (real haptic strength, 120 Hz ProMotion pacing, true iPhone frame cost of FEEL-9) and an iPad frame pass. The camera, labels and particles use the same code paths there, with home zoom about 0.43 instead of 0.32.
