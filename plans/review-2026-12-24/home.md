# Home (main.gd outside the shop, scenes/atlas): findings

Scripts, logs and screenshots: scratchpad/work/home/ (s1 = empty save, s3/s4/s5 = seeded save via work/home/seed.gd: Pets pack owned, 2 Studio + 1 Pets paintings complete, 1 Studio + 1 Pets in progress). Phone 393x852 unless noted. Line numbers are for HEAD c88f354.

### HOME-1: My Studio never shows paintings from packs (Completed or In Progress)
- Severity: high (every pack buyer; their finished pack paintings have no home, no Save Picture, no Paint Again)
- Evidence: reproduced (s3_seeded.gd). With pack_pets_aquarium_cat at 100% and pack_pets_yarn_calico at 30%: COMPLETED CARDS = [hero_camellia_teacup, hero_peony_vase], IN PROGRESS CARDS = [hero_kumquat_bonsai]. The Library at the same moment shows "Paws & Mischief 1 / 5 painted" and the Framed pill counts 3/36 (s3/p_01_packages.png vs s3/p_02_mystudio_completed.png).
- Where: scenes/main.gd:4232-4233 `_build_my_art` builds its list from `list_custom_canvases()` + `list_hero_canvases()` only.
- What happens: anyone who paints in a bought or gifted pack sees nothing of it in My Studio. The Continue Painting card and the Framed counter do use packs (`list_all_library_canvases`), so the app contradicts itself.
- Fix: use `AssetCache.list_all_library_canvases()` instead of `list_hero_canvases()` at 4233 (main.gd only). Optionally also show pack paintings whose pack was later revoked if they have progress (not needed for 1.0).
- Risk: low. Pack canvases have the same dict shape (id, dir, thumb_path, title); Save Picture and Paint Again only use those keys. No owner decision.

### HOME-2: Returning from a painting forgets where you were (tab, browse mode, category, Framed filter, scroll)
- Severity: high (felt on every painting session that does not start from the Library Packages list)
- Evidence: reproduced (s5_return.gd): BEFORE view=worlds browse=all cat=Botanical scroll=171, tap a card, paint screen, Back → AFTER view=worlds browse=packages cat=All scroll=0. canvas_controller.gd `_on_back_pressed` always does `transition_to_scene("res://scenes/main.tscn")`; main.gd `_ready` (240-247) only restores `last_home_pack_id` (session-only) and otherwise starts in "worlds" with `_home_browse_mode = "packages"`, `_active_category = "All"`, `_showing_framed_only = false`, `_my_studio_filter = ""`, scroll 0. Nothing saves scroll anywhere (`grep scroll_vertical` → only the two resets at 4968/4988).
- What happens, for whom:
  - Open a painting from My Studio "Continue" or the lightbox, or from Create → back lands on the Library, not on My Studio/Create.
  - Race (reproduced, s7_fast.gd): tap a Library pack card and then a tab within ~80 ms (during the fade-out). You end up on the tab, but `last_home_pack_id` stays "hero_studio" because only the Library tab clears it (main.gd:892). The next Back from any painting (here: My Studio → Continue) lands inside the Chalkin Studio pack ("after_mystudio_back: view=gallery title=Chalkin Studio"). Fix: clear `last_home_pack_id` in `_on_studio_tab_pressed` for every target, and set it in `_build_current_view` only when the gallery is actually built.
  - Library "All" + a category, scrolled down → back lands on Packages at the top; with 31 Studio + up to 37×5 pack paintings the player has to find their place again each time.
- Fix (main.gd + a few GameState session vars, no save format change): keep a session-only `GameState.home_return_state` = {view_mode, active_pack_id, browse_mode, category, framed_only, my_studio_filter, scroll}. Write it in `_open_canvas` (main.gd:5294) before the transition; in `_ready`, if present, apply it instead of the `last_home_pack_id` logic, then set `_cards_scroll.scroll_vertical` after two process frames (the grid needs its layout first) and clear it.
- Risk: low/medium (startup path; FTUE and pending_open_shop must keep priority). No owner decision.

### HOME-3: Night Mode rebuilds the whole Home twice; every setting, coin or progress change rebuilds it once and replays the fade-in
- Severity: medium (perf hitch + visible blink on device; scales with the 37-pack merge)
- Evidence: reproduced (s4_storm.gd, Studio Pass so all packs are owned, Library "All" = 196 cards, M4 Mac): one `_build_current_view` = 39 ms; Sound Effects toggle = 1 rebuild; Night Mode toggle = 2 rebuilds (86 ms measured synchronously); coins +5 = 1 rebuild. On an iPhone this is several times slower and 37 packs is ~1.8x the cards. The in-place rebuild also replays `_animate_cards_stagger` behind the open Settings sheet, so all cards fade out/in (the HEAD fix eabc7eb suppresses it for the shop only). Scroll position is kept (checked: 1500 before and after).
- Where: main.gd:5561 `_on_theme_changed` → `_apply_theme` + `_build_current_view`, and game_state.gd night_mode setter emits theme_changed then settings_changed → main.gd:5575 `_on_settings_changed` → `_build_current_view` again. Every settings_changed emitter (sound, haptics, magnifier, colour symbols, coins, display name, completion) does the full rebuild even when nothing on Home depends on it.
- Fix (main.gd only): (a) `_on_theme_changed`: only `_apply_theme()`; let the settings_changed that follows do the one rebuild. (b) In `_on_settings_changed`, keep a small snapshot of what the current view actually depends on (night_mode, reduced_motion, hide_completed_canvases, coins only in shop, completion map size/hash for worlds/my_art) and skip `_build_current_view` when it is unchanged; always run `_sync_profile_drawer` and `_update_coin_pill`. (c) Suppress the stagger for every in-place rebuild from settings_changed, not only the shop (extend the eabc7eb guard).
- Risk: low for (a) and (c); (b) needs care so a real change is not skipped. Not overlapping STATE-6 (that is Reset Progress only) or SHOP-2 (shop only).

### HOME-4: Pack titles are cut off in the header inside a pack on phone
- Severity: low (polish; gets worse with the 20 world packs, many with long names)
- Evidence: reproduced (s5/p_03_gallery.png: "Paws & Misch…" next to the coin and settings pills at 393 pt).
- Where: main.gd:1259-1263 `_update_header_for_view` sets the 24 pt serif pack title; the header row also holds the back button, coin pill and settings button.
- Fix: on phone, shrink the title to 20 pt when it is longer than ~14 characters (or let it wrap to two lines with a smaller font). main.gd only.
- Risk: none; visual check on 375 pt.

### HOME-5: Save Picture button says "Picture Saved!" before anything is saved, then comes back with the wrong label on phone
- Severity: low/medium
- Evidence: reproduced (s3/p_05_lightbox_saved.png, p_06_lightbox_after.png). Lightbox on phone: "Save" → "Picture Saved!" (button grows 106→139 px and squeezes Close/Restart) → after 2.2 s "Save Picture" (not "Save"; the row stays wider). Tooltip claims "Saved to Photos folder".
- Where: main.gd:4589-4616 `_on_save_picture_pressed`. It calls `IOSBridge.share_image(exported)`, which on iOS opens the share sheet; nothing is saved yet and the player may cancel. The label also hard-codes "Save Picture" on reset.
- Fix: store the original label (`var orig := btn.text`) and restore that; change the interim text to something true and short, e.g. "Shared ✓"/"Ready" or keep the label and only flash + haptic; drop the "Saved to Photos folder" tooltip. Copy is a small owner taste call. main.gd only.
- Risk: none.

### HOME-6: Settings sheet on phone: the close button scrolls away and only 14 pt strips close it
- Severity: medium (every phone user who opens About & Help; the sheet looks stuck)
- Evidence: reproduced (s1/p_09_settings_scrolled.png; s7_fast.gd: after scrolling to the About section the close button is at y = -42, outside the sheet's scroll rect). The sheet is 366x820 on a 393x852 screen, so the scrim that closes it is a 14 pt strip on each side and 16 pt top/bottom (smaller still under the notch and home indicator).
- Also: on a 375x667 phone the first screen of the sheet ends at Touch Vibration with no visible scrollbar or fade, so Reset and About & Help (Privacy, Support, Credits) are easy to miss (s8/sp_07_settings.png). iPad has the same scroll-away header (s11/ipad_04_settings.png) but a large scrim, so it matters less there.
- Where: main.gd:5639-5651 `_sync_profile_drawer` wraps the whole DrawerVBox, including DrawerHeader (title + close), in the new DrawerScroll; 5631/5659 size the sheet to almost the full screen.
- Fix (main.gd only): when building DrawerScroll, move DrawerHeader out of DrawerVBox into a new VBox above the scroll (header fixed, rows scroll). Optionally cap the phone sheet height at ~85% so more scrim shows.
- Risk: low; node paths in main.tscn stay the same except DrawerHeader's parent (the @onready path for `_drawer_title`/`_close_drawer_btn` is resolved before the move, so it keeps working). Check tests that look up the header by path.

### HOME-7: "Continue Painting" offers the most-painted picture, not the one you were just painting
- Severity: medium/high (the main resume shortcut on Home points at the wrong painting for anyone with 2+ paintings in progress)
- Evidence: reproduced (s10_continue.gd): kumquat at 42%, yarn calico at 30% with a fresh save file and `last_canvas_dir` set to it → card shows Kumquat. The saves folder holds `pack_pets_yarn_calico__paint_by_number.json`.
- Where: main.gd:1308 `_find_continue_painting_item` reads the mtime of `"user://saves/%s.json" % cid`, but saves are written to `GameState.get_save_path(cid, mode)` = `user://saves/<id>__<mode>.json` (game_state.gd:650-653). The file never exists, every mtime is 0, so the tie-break "highest progress" always wins.
- What happens: start a new painting, go back to Home → Continue Painting still shows the older, further-along one. The pick never changes until that one is finished.
- Fix (main.gd only): use `GameState.get_save_path(cid)` (default mode "paint_by_number"); for custom photos also try their mode if they use another. Simpler still: prefer `GameState.last_canvas_dir` when that canvas is in progress (it is already saved in settings), and fall back to the mtime scan.
- Risk: low. No owner decision.

### HOME-8: Library filter row: two "All" pills, and "Hide Done" does nothing in Packages
- Severity: low (confusing labels on the main screen)
- Evidence: reproduced (s8/ipad_02_all.png: "Packages | All | All | Botanical …" side by side; s1/p_02_all.png on phone: "All" mode pill above an "All" category chip). By reading for Hide Done: main.gd:1659-1695 builds the Packages list without looking at `hide_completed_canvases`, yet the "Hide ✓" pill stays on that row and lights up when tapped, with no visible change.
- Where: main.gd:543-555 (mode button "All"), 3 (HOME_CATEGORIES starts with "All"), 583-592 (Hide Done button always in the utility cluster).
- Fix (main.gd only): rename the mode button to "Paintings" (or "All Paintings" on iPad), and hide `_hide_completed_btn` while `_home_browse_mode == "packages"` and not framed (in `_update_category_bar_theme`). Label wording is an owner taste call.
- Risk: none.

### HOME-9 (IDEA): Finishing a painting has no moment on Home; the "newly completed" reveal is dead code
- Severity: low (game feel)
- Evidence: by reading. `newly_completed_canvas_id` is passed to `AtlasCard.setup` as `animate_from_zero` (main.gd:1725, 5038), but every Library card is the art-colour style (`has_art_color`), and `_setup_hero_card` returns before `_shader_mat` is created, so `animate_reveal` (atlas_card.gd:481) returns at once. The id is then cleared (main.gd:1751). `_build_todays_picture_card` (main.gd:1093) and its sheen are also never called.
- Fix: in `_setup_hero_card`, when `animate_from_zero` and complete, play a short gold-border fade + `pulse_scale` on the card and scroll it into view (`_cards_scroll.ensure_control_visible(card)` after layout). Small, atlas_card.gd + main.gd. Owner taste.
- Risk: low.

## Checked and fine
- Tab switching, including 7 real taps 40 ms apart and taps during the fade-in (s7_fast.gd): the view, title, tab highlight and grid always agree, alpha ends at 1, no x drift, `_transitioning_view` resets. A killed tween leaves the old coroutine parked (harmless).
- Tab bar is hidden inside a pack on purpose; Back ("Books") returns to the list. Double taps on pack/book cards are guarded by `_transitioning_view`.
- Empty save (s1): Packages shows only Chalkin Studio; All grid; Framed empty state with Browse Library; Hide Done with nothing to hide; My Studio defaults to In Progress with a clear empty card; Create empty text. Seeded save: Framed counter 3/36 counts packs; Continue card shows; pack cards show "n / m painted" bars.
- Framed pill toggles on/off from both Packages and All and returns correctly (s2). "All Caught Up" card buttons work by reading.
- Stale async: `_load_world_book_textures_async` stops on a new `_view_build_gen`; Save button and Reset-armed timers check `is_instance_valid`; lightbox breathing tween is owned by the overlay; coin roll tween is killed before restart.
- Settings rows: all toggles write GameState and re-sync without feedback loops (`_syncing_drawer`); scroll position of the Library is kept across settings rebuilds (1500 before/after). Reset needs two taps within 4 s.
- Info modals (How to Play, Credits, Privacy, Support): open above the sheet, scroll, close by Close or by a tap outside; only one at a time. Rate shows a toast above the sheet.
- Lightbox on phone/small phone/iPad: Close, Paint Again confirm (own scrim, tap-outside cancels), Reset & Paint clears save, completion, thumb and texture cache, then opens the canvas.
- Custom photo delete: confirm, invalidates cache, deletes, rebuilds.
- iPad 1180x820 and small phone 375x667: Library, All, My Studio, Create, lightbox lay out without overlap (except HOME-4/6/8).
- Not covered: Daily (being disabled), Create photo pipeline (needs iOS picker), ODR download path (iOS only).
