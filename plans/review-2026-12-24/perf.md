# PERF review (read-only, measured in the rendered game)

Method: scratchpad/work/perf/*.gd via tool/run.sh on the M4 (vsync off for stall timing, on for idle frame counts). Each figure is the median of 3+ repeats unless noted. Window renders at logical size (1x), so GPU fill on device is 4x (iPad 2x) to 9x (iPhone 3x) larger than here. Daily skipped (disabled for 1.0).

Target: snapshot of full-review-fixes at 296c928 (work/perf/snap, APFS clone).

## Baseline numbers measured before the snapshot (REPO fe8cc02, still representative)
- Startup, iPad size, one run: engine+autoloads 425 ms to first script line; load main.tscn 210 ms, of which compiling main.gd alone is 168 ms (3 runs: 166/168/172); main _ready incl. building Home 44 ms; first frame 63 ms; staged thumb warmup 169 ms with one 84 ms frame; splash hides at 1.0 s after _ready (0.8 s minimum by design). Process start to interactive 1.68 s.
- Opening a painting (pack_marine_blue_whale, phone, 5 runs each): canvas _ready is one main-thread frame of 55 ms from res:// (hero paintings) and 75 ms from user://packs (how every store-pack painting ships: ODR extracts raw PNG/WebP). Stages, user path: art_color WebP decode 31.7 ms, id_map PNG decode 10.6, lineart PNG decode 4.7, CPU mipmaps 1.1 each, upload 2.1; res path: art_color load 19.7, id_map load+get_image 7.1, lineart load 6.8. It happens behind the loading curtain, so it freezes the curtain animation instead of adding wait. Not a finding by itself.

## Findings

### PERF-1: With many packs owned, the first frame freezes for 0.2 to 0.35 s on M4 (about 1 s on iPhone), and it grows with every pack
- Severity: high (paying players, every cold start, gets worse when the 20 world packs merge)
- Evidence: reproduced. work/perf/startup2.gd, phone size, Studio Pass owned; scale.gd for the 17 vs 37 pack comparison (work/perf/snap37 is the snapshot with the world-packs assets and catalog added).
  - Home _ready (main scene add_child): no packs owned 47 to 52 ms; 17 packs 145 to 186 ms; 37 packs 258 to 302 ms (3 runs each). First frame, ready included: 101 / 190 to 199 / 309 to 364 ms. Nothing is drawn in that time, so the splash bar is frozen (on device the launch image stays).
  - Cause: `_make_library_package_card` loads 3 cover thumbnails synchronously for every owned pack (111 thumbnail decodes at 37 packs), all inside `_ready -> _build_current_view -> _build_world_books`. Later the staged warmup loads the same thumbs again from cache.
  - Measured fix (temp copy work/perf/fix37, 3 A/B runs): load covers synchronously for the first 4 cards only, queue the rest and load 6 per frame (same pattern as `_load_world_book_textures_async`). Home _ready 105/110/125 ms vs 259/258/302; first frame 155/167/187 ms vs 309/319/364 (about -50%). Later frames 13 to 23 ms while covers stream in, during the splash.
- Where: scenes/main.gd `_make_library_package_card` (cover loop, about line 1600 in full-review-fixes) and `_build_world_books` packages branch (about line 1695).
- Fix: give `_make_library_package_card` a sync budget (first 4 cards or what fits on screen), push the remaining `[TextureRect, path]` pairs to a list, and stream them from a `build_gen`-guarded coroutine. Keep `_tex_cache.has(path)` as a sync shortcut so rebuilds don't flicker. Optionally drop the then-redundant `_run_staged_startup_warmup` thumb list, or limit it to packs the player does NOT own (the shop triptychs). Touches main.gd only.
- Risk: low. Covers below the fold appear a few frames later (behind the splash at cold start). No owner decision.

### PERF-2: Library "All" builds a card and loads a thumbnail for every painting, then rebuilds all of it on each category tap
- Severity: medium now, high after world-packs (cost is linear in the catalog)
- Evidence: reproduced. work/perf/scale.gd and allview.gd, phone size, Studio Pass owned, 2 to 3 runs each.
  - 17 packs (196 cards): entering All 43 to 48 ms sync, worst frame 73 to 88 ms; 1,927 nodes (9 per card); texture memory 36 -> 110 MB (+74 MB, one RGB8 320x426 thumb is about 0.4 MB, all 196 decoded even if the player never scrolls, streamed 6 per frame).
  - 37 packs (345 cards): entering All 62 to 63 ms sync, worst frame 113 to 114 ms; 3,288 nodes; texture memory 187 MB; RAM 87 MB vs 69.
  - Every category chip tap back to All rebuilds the whole grid: 38 to 43 ms sync, worst frame 60 to 69 ms (17 packs); 57 to 60 ms sync at 37 packs. Going to a small category is 10 ms.
  - Measured alternative on the same 196 built cards: filtering by `visible` instead of rebuilding costs 1 to 2 ms sync, worst frame 11 to 26 ms (about 4x better). AtlasCard.setup itself is 0.1 to 0.2 ms per card, so the rest is node creation, layout and first draw.
  - On an iPhone (roughly 3 to 4x slower CPU) the All entry stall is 250 to 450 ms and every chip tap back to All 200 to 250 ms.
- Where: scenes/main.gd `_build_world_books` (All branch, about line 1745) and `_load_world_book_textures_async` (about line 1820); `_on_category_selected`.
- Fix, two small steps: (1) Load deferred thumbs only for cards near the viewport: keep `deferred_items`, and on `_cards_scroll.get_v_scroll_bar().value_changed` (plus once after build) load those whose rect is within about 1.5 screens. This bounds entry work and keeps texture memory near 36 MB + what was scrolled past. (2) For category and hide-completed changes inside All, keep the built cards and toggle `visible` by category (store category and id in card meta), rebuilding only when the catalog, ownership or completion changes. Touches main.gd only.
- Risk: low to medium. Thumbs pop in while flinging fast (they already stream today). Card order and the stagger animation must be kept. No owner decision.

### PERF-3: The completion thumbnail is rendered pixel by pixel in GDScript, a 65 to 74 ms freeze just as the celebration banner appears (FEEL-9 moved it, did not remove it)
- Severity: medium (every finished painting, on the screen players stare at most)
- Evidence: reproduced. work/perf/canvas.gd (real finishing tap, 320-region pack_fantasy_orrery_hall, phone size, 3 runs) and thumb.gd (2 runs).
  - FEEL-9 confirmed fixed: the finishing tap itself costs 0.02 to 0.03 ms and no frame near the tap is over 16 ms.
  - But 3.1 to 3.2 s later, when the banner fade ends (`_reveal_celebration_banner` tween callback -> `_save_pending_completion_thumbnail`), one frame takes 65 / 66 / 74 ms. Breakdown: `_render_colored_image(320)` 40 to 53 ms (136k get_pixel/set_pixel calls), `save_png` 13 to 14 ms, first GPU readback of lineart + art 6.5 to 11 ms. On iPhone that is about 200 to 300 ms of a frozen banner, exactly when the player reaches for Stamp / Next.
  - The class already has `_capture_gpu_canvas_image(out_w)` (SubViewport, UPDATE_ONCE). Measured: 3.6 to 16.6 ms spread over 2 frames, worst frame 1.9 to 7.2 ms. Its output for the finished painting is visually identical to the CPU render (work/perf/out/thumb_cpu.png vs thumb_gpu.png).
- Where: scenes/canvas/canvas_controller.gd `_save_colored_thumbnail` (about line 2700 in full-review-fixes), `_render_colored_image_from_fills` (about line 2600).
- Fix: in `_save_colored_thumbnail`, `var out_img := await _capture_gpu_canvas_image(320)` and fall back to `_render_colored_image(320)` only when it returns null (headless tests). Then move `save_png` off the main thread with `WorkerThreadPool.add_task` (Image.save_png is safe off-thread), or save it as a `.webp`/`.jpg` which encodes faster. The thumbnail must be written before the scene can be left; the Home grace render already reads it after return, so keep the existing call order. Touches canvas_controller.gd only.
- Risk: low to medium. The GPU path renders the live shader, so it must run while reveal_progress is 1.0 and soften-lines is off (true at that callback). Check a custom photo canvas too. No owner decision.

### PERF-4: Back from any painting with paint on it runs the same CPU thumbnail render synchronously (about 55 to 70 ms on M4)
- Severity: medium (every exit from an in-progress painting)
- Evidence: cost measured (thumb.gd: `_render_colored_image(320)` 40 to 53 ms + `save_png` 13 to 14 ms + first readback 6.5 to 11 ms); the call site was found by reading. The 20-cycle run that would have timed it end to end was stopped on the quota limit, so the end-to-end number is not measured.
- Where: scenes/canvas/canvas_controller.gd `_on_back_pressed` (line 2663 in full-review-fixes) calls `_save_colored_thumbnail()` before `transition_to_scene`.
- What happens: the Back tap freezes for about 60 ms on M4 (about 200 to 250 ms on iPhone) before the ink-wash curtain starts.
- Fix: same as PERF-3. In `_on_back_pressed`, `await` a `_save_colored_thumbnail()` that uses `_capture_gpu_canvas_image(320)` (worst frame 2 to 7 ms measured) before calling `transition_to_scene`. Or skip it when nothing changed since the last thumbnail: set a `_thumb_dirty` flag in `_apply_paint_action`/undo/redo/clear and clear it after saving. Touches canvas_controller.gd only.
- Risk: low. My Studio "In Progress" thumbnails must still update after painting (the dirty flag keeps that).

## Confirmations requested
- FEEL-9 (finishing-tap stall): fixed. Finishing tap handler 0.02 to 0.03 ms, no frame over 16 ms near the tap (3 runs). The remaining cost moved to the end of the banner fade: see PERF-3.
- CANVAS-6 (settings write on every fill): fixed by reading. `_apply_paint_action` only sets `_completion_dirty`; completion is written by `_flush_completion` with the 0.6 s debounced save. Measured: 12 taps plus a 39-region drag produced no frame over 18.5 ms.
- HOME-3 (Home rebuild per setting change): not re-measured (stopped on the quota limit).

## Checked and fine (measured)
- Tapping a region: handler 0.04 to 0.14 ms, frames up to 14 ms (12 taps, 3 runs, 320-region canvas). Dragging across 39 regions: every region filled, motion handler median 0.05 to 0.11 ms, max 1.7, worst frame 11.6 to 18.5 ms.
- Canvas save flush near completion: 1.8 to 2.6 ms for a 32.8 KB save with 319 history entries; settings.json is under 1 KB.
- Shop scroll (4,795 px): worst frame 4.6 to 11.4 ms. All-library scroll (22,030 px, 196 cards): median 4.5 to 5.2 ms, worst 15.5 to 20.6 ms. The cost is in building the view, not scrolling (PERF-2).
- Tab switches (Create/Shop/My Studio/Library, 3 rounds): build 6 to 15 ms; worst frame 12 to 54 ms, Shop the worst (18 to 54); 37 packs: Shop build 24 ms, 814 nodes, worst frame 31 to 40 ms. Borderline on iPhone. Caching the Shop subtree would help; I did not test it.
- Idle: Home always has changes to draw (dust motes CPUParticles2D, BotanicalSway at 24 Hz, TIME-based atmosphere shader); forced draw costs 0.6 to 2.5 ms of CPU per frame. The canvas had 0 RenderingServer changes in 747 idle frames, but the selected-swatch pulse animates through the `current_time` uniform, which does not flag a redraw, so `low_processor_usage_mode` would freeze the pulse. Not proposed. No frame cap or low-processor mode is set, so the app redraws at the display refresh rate.
- Opening a painting: one 55 ms (res://) / 75 ms (user://packs ODR) main-thread frame behind the loading curtain (see the baseline notes).
- Not measured (stopped): node/orphan counts after 20 open/close cycles, exit leaks, texture cache limits beyond what is above, 37-pack startup warmup beyond PERF-1.
