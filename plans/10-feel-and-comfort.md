# Feel and comfort: 12 features

Written 26 December 2026 against `main` @ `ae939dbd`. **Plan only: do not build until the owner says so.**
Follow [00-shared-rules.md](00-shared-rules.md). Reviewed against the code in three rounds on 26 December 2026 by Opus 5.5 (high), ending in LGTM. Line numbers move, so search for the names.

**Release rule (owner):** no fixed split. What is finished and tested before 1.0 is submitted ships in 1.0; the rest ships in an update. Never hold 1.0 for this plan. Merge each feature on its own, so `main` can always be released.

## Decisions (owner, 26 December 2026)

| # | Feature | Decision |
|---|---|---|
| 1 | Hold to pick a color | Selects the color only; painting still needs a tap. Finger only, not Apple Pencil |
| 2 | Pick up where you left off | Whole picture first, then glide to the last spot, last color selected |
| 3 | Shapes left | Count on the selected color only. Finished colors stay in place, as today |
| 4 | Fading buttons | Top buttons fade to 25%, palette stays. Settings switch, on by default |
| 5 | iPad side palette | Two columns; the player picks left or right, right by default. Grand Canvas keeps the bottom row |
| 6 | Smarter Next | Next unfinished in the pack, "5 of 8 in this pack". Pack done: back to the Library and its gold frame |
| 7 | Card grows into the painting | Both ways. The paper curtain stays for slow loads |
| 8 | Favorites | Fourth Library filter. Heart in the painting menu, on the finish card and in the large view, not on cards. Photo paintings get no heart |
| 9 | Surprise me | Owned and not started. Shows the pick large, with Paint and Try Another |
| 10 | Sound sliders | Two: Music and Painting Sounds. Quick mute stays in the painting menu |
| 11 | Move My Progress | A file sent with AirDrop or the share sheet. Combines both devices. Includes photo paintings; coins, hints and bought sounds stay |
| 12 | Home Screen widget | Continue painting. Never shows photo paintings |

**Rejected:** save as wallpaper, studio journal, automatic iCloud sync, hiding or moving finished colors.

## Order

| Step | Features | Size | Needs |
|---|---|---|---|
| A | 1, 2, 3, 4, 6 | S each | Plugin rebuild for feature 1 on iPad only |
| B | 8, 9, 10 | S to M | - |
| C | 5 | L | iPad check |
| D | 7 | L | iPhone and iPad check |
| E | 11 | L | Plugin rebuild, two devices |
| F | 12 | L | Approved developer account, new Xcode target, plugin rebuild, the link handling from step E |

A comes first: most play time is spent there. 8 comes before 11, because the file includes favorites.

---

## 1. Hold to pick a color (S)

- `canvas_controller.gd`: a finger that stays within `TOUCH_DRAG_COMMIT_PX` for 0.35 s on an unfilled shape of another color selects that color. Use the shape directly under the finger, not the nearest match. Haptic `selection` and the usual pick sound.
- When the hold fires, drop the waiting touch and ignore the rest of the gesture with `_swallow_press_until_release`. Without this, a small slide after the hold paints the shape.
- The palette scrolls to the color and stays there. Do not use `_peek_swatch`: it scrolls back.
- A pan, a pinch, a second finger or an early release cancels it. An early release is a normal tap, as today.
- Locked mix color: open the mixing hint, as a tap on its swatch does.
- Holding a shape of the current color, a filled shape or the background does nothing new. Paint by number only.
- **Not with Apple Pencil.** A resting Pencil looks like a finger until it moves. `IOSBridge.is_pencil_active()` cannot answer this today: the shipped plugin (`chalkin_share`) has no Pencil code, so it always returns false. The plugin must report the touch type when the touch starts. Until that is built, turn holding off on iPad and ship it on iPhone.
- Add it to How to Play as text in an existing step, with no new picture.

**Done when:** tests, sent as `InputEventScreenTouch`, cover hold, slide after a hold, early release, second finger, filled shape and locked color. A Pencil resting on the iPad changes nothing.

## 2. Pick up where you left off (S)

- Save `view` and `last_color` with the painting. `view` is the zoom as a multiple of the fitted zoom, and the center as 0 to 1 across the picture. A raw zoom number is wrong on another screen.
- The 0.5 s with the full picture starts at `TransitionManager.uncovering`, so it also works with feature 7. Wait for it only if `TransitionManager.is_busy()`, as `_play_entrance` does; otherwise start at once, because an instant switch never sends it. Then glide in 0.6 s.
- A touch stops the glide at once, and that touch does not paint. Today only a pan stops a glide.
- If the last color is finished, `_pick_open_color` chooses, as today. No glide when the spot was the fitted zoom.
- Old saves without these fields open as today. Clamp values before use.
- Gentle Motion opens at the last spot directly. First painting and finished paintings do not change.

**Done when:** tests cover save, load, old save, bad values, finished color, iPhone spot on an iPad, Grand Canvas and a touch during the glide.

## 3. Shapes left (S)

- A small badge over the top right edge of the selected swatch shows only the number, such as "12". There is no room for words: a selected swatch is about 62 pt in a 72 pt rail.
- It counts down with each fill and goes when the color is done. It must fit 3 digits (Grand Canvas) and must not be cut off by the scroll area.
- `swatch_button.gd` draws it; `_count_remaining_for_swatch` gives the number.

**Done when:** tests cover fill, undo, redo (called directly, the button is hidden), clear, changing color and 3 digits. Checked on the smallest iPhone with Larger Text.

## 4. Fading buttons (S)

- After 3 fills with no gap over 1.5 s, the top row (Back, count, Undo, Hint, menu) fades to 25% in 0.4 s. It returns in 0.15 s after 1.5 s without a fill.
- Fade each pill's own background with `self_modulate:a` and its contents (`LeftHBox`, `RightHBox`, `CenterHBox`) with `modulate:a`, in one tween of its own. Fading only the contents would leave empty pills over the picture. Never touch the pills' `modulate`: `_play_entrance` and `_set_celebration_hud_dimmed` animate it.
- Faded buttons still work, and touching one brings them back.
- Never fade during the first painting's tutorial, a replay, Daily or Party, or while a menu, dialog, tip chip or calm toast shows, or while the hint button points itself out. At completion, bring everything back and stop.
- Setting: "Fade Buttons While Painting" under Comfort, on by default. Gentle Motion changes opacity without animation.

**Done when:** tests cover fade, return, a tap on a faded button, an open menu, a tip, completion while faded and the switch.

## 5. iPad side palette (L)

- Use it when the window is wider than tall and at least 1,000 pt wide. Otherwise, and for Grand Canvas, keep the bottom rail. Switch live when the window changes.
- Two scrolling columns. Target: picture about 12% larger at the fitted zoom.
- The palette code assumes a horizontal rail. These need a vertical version: `_get_swatch_target_scroll`, `_is_swatch_in_view`, `_peek_swatch`, `_show_active_swatch`, the swatch wave in `_play_entrance`, and `_update_responsive_layout`, which forces `vertical = false`.
- `_compute_home_fit_rect` gets a `rail_side_rect` parameter with a default value, so existing tests and layouts stay the same.
- These are placed from the rail's top edge and need a side position: mixing dish, calm toast, zoom pill, tips, "More" cue. The finish card must not sit under the palette.
- The hidden `palette_on_right` setting and its Settings row return: "Palette Side: Right / Left", iPad only.
- With the palette on the left, check that swipe from the edge to go back (`edge_swipe_back.gd`, 28 pt) still works and never picks a color.

**Done when:** layout tests pass for both sides, 11 and 13 inch, and a resize across the limit. The owner has painted one picture on the iPad.

## 6. Smarter Next (S)

- **Bug today:** `_find_next_canvas_entry` never checks completion, so Next can open a finished painting. Skip finished ones, wrapping around the pack. Grand Canvas is already last in every pack.
- Finish card: "5 of 8 in this pack" means finished paintings out of all in the pack, this one and the Grand Canvas included.
- All finished: the button reads "Back to Library". Set `home_return_state` to the packs list, scrolled to this pack, because the gold frame plays only there. Today Back returns to wherever the player came from.
- Photo paintings: next unfinished photo, otherwise back to where the player came from. No pack count.
- Next painting not downloaded: go through `main.gd` with a pending-open flag, so `_download_and_open` runs. Opening `canvas_view.tscn` directly would fail.

**Done when:** tests cover the middle of a pack, a gap before the current painting, every other one finished, the last one, entry from My Studio, a photo painting and one not downloaded.

## 7. Card grows into the painting (L)

- New `ui/card_transition.gd`, **owned by `TransitionManager`**. Home and the painting are separate scenes, so a layer inside either one is freed halfway.
- `transition_to_scene` gets an optional picture and start rectangle. Without them it uses today's curtain: reminders, widget, Next, downloads, and cards that are filtered out or off screen.
- While it runs, `is_busy()` is true, and `uncovering` fires at the same point as with the curtain. Reminders, tips, the entrance and the gold frame depend on both; check every use.
- **In:** the card's picture grows to the fitted canvas position in about 0.35 s while the page fades to paper, then cross-fades to line art.
- The painting loads on the main thread in `_ready`, so nothing can move during that time. Finish the growth first, then load under a still picture. If the still part passes 0.35 s on a device, make loading lighter before going on.
- Over 1 s: today's curtain and plant take over.
- **Out:** wait for `_restore_home_scroll` to finish before measuring the card. Then shrink into it, showing the new progress. No card found: today's paper wash.
- Gentle Motion stays as today: an instant switch.
- Finished-painting glint, gold frame and wide Grand Canvas cards must still work.

**First:** measure today's time from tap to first paintable frame, 5 runs each on iPhone and iPad, and write it here.

**Done when:** the same measurement is no slower, a frame-by-frame capture shows no jump, and the owner approves it on both devices.

## 8. Favorites (S)

- `GameState.favorites`, saved with settings. "Favorites" joins `LibraryFilter.MODES`, with a count and an empty page that explains the heart. Save the choice in `_capture_home_return_state` too, or Back from a painting resets the filter to All.
- **Heart places:** a "Favorite" row in the painting menu (•••); on the finish card, at the right end of the title line, because the four tools already fill their row; in the large view of a finished painting and of a Surprise Me pick. All use a small pop and a `selection` haptic.
- No heart on Library cards, in the Shop's preview, or for paintings made from photos.
- Reset All Progress clears favorites. "Paint Again" keeps them. Keep ids this version does not know.

**Done when:** tests cover add, remove, all three places staying in step, filter, empty page, reset and no heart on photos.

## 9. Surprise me (S)

- A "Surprise Me" button in the Library, under the Paintings view. It opens `ArtViewer` with **Paint** and **Try Another**.
- `ArtViewer` cannot change its picture today. Add a method that cross-fades to another painting and its title.
- Pool: free and owned packs, 0% painted. Grand Canvas is left out, because it is a long project. No repeat until the pool is used up.
- The app has no offline signal, so the pool does not depend on it. If Paint needs a download, the normal download screen handles it, errors included.
- An empty pool hides the button. With one painting left, "Try Another" is hidden.

**Done when:** tests cover the pool, no repeats, one left, an empty pool and a pick that is not downloaded.

## 10. Sound sliders (M)

- `music_volume` and `sound_volume`, 0 to 100, set on the buses: Music and Ambience, SFX and Foley. Use `linear_to_db(v / 100.0)`; 0 stops playback. 100 is today's level, so nothing gets louder.
- **Keep `muted` as its own setting.** Today the "Sound Effects" switch and the painting menu's mute are the same value. If mute became level 0, turning sound back on would stay silent.
- Old settings carry over: Sound Effects off becomes level 100 with `muted` still on. Music off becomes 0, on becomes 100.
- While muted, the Painting Sounds slider is grey and says "Muted". Moving it turns sound on again.
- While dragging, only change the bus. Save to `GameState` on release: every setter saves the file and rebuilds the Library.
- Letting go of Painting Sounds plays one note. New drawn slider next to `switch_knob.gd`, at least 44 pt to touch; it must not scroll the drawer.

**Done when:** tests cover all four old combinations, zero, mute and return, one save per drag. The owner has listened on a phone speaker.

## 11. Move My Progress (L)

**Player side:** Settings > "Move My Progress". It explains the steps, says that photo paintings are inside, makes the file and opens the share sheet. Opening the file on the other device starts Chalkin, which shows what is inside ("23 paintings, 4 from your photos") with **Add** and **Cancel**.

### File
- `Chalkin Progress.chalkin`. **Not a zip:** `ZIPReader` and `ZIPPacker` are left out of our iOS engine, though they work on the Mac, so tests would pass and the phone would fail.
- Own format with `FileAccess`: the bytes `CHLKPROG`, a format version, the size of a JSON index, the index (kind, id, size, SHA-256 per entry), then the raw data.
- Holds `paint_by_number` saves, completion, favorites, photo paintings, and the unlocked mix colors of those paintings (`unlocked_mixes_by_canvas`, joined from both devices). Not Daily, Party or free painting, coins, hints, sounds, settings or purchases.
- Delete the temporary copy when the share sheet closes.

### Receiving it on iOS
- The app uses iOS scenes, so the file arrives in `scene:openURLContexts:` (app running) and `scene:willConnectToSession:options:` (app closed). The plugin receives both through `+[GDTApplicationDelegate addService:]`. Register from an `__attribute__((constructor))` function in `chalkin_share.m`. It runs after every `+load` and before `main`, so Godot's service list already exists and the linker cannot drop the file. A `+load` can run before Godot's and is then silently ignored. The plugin's normal setup may run after iOS has already delivered the file. Check this first, on a device.
- A patch script, like `patch_ios_orientations.py`, adds `CFBundleDocumentTypes` and `UTExportedTypeDeclarations` (conforms to `public.data`). A full re-export removes them, so add the script to the re-apply list in `HANDOFF.md`, and let `release_check.py` check the archive for them.
- The plugin moves the file into `user://exports/` and reports it like the other bridge files. Clean `Documents/Inbox` after Add or Cancel.
- **A painting is open:** save it, go back to the Library, then ask. Merge only from the Library. An open painting would write its old state over the merged save.

### Combining
`SaveSync.merge_states` joins shapes and replay history but only tests use it today, and it is not enough:
- **Different art (`meta_sig`):** it keeps the newer save, which can erase progress that fits this device. Instead keep the save that matches this device's `meta.json`. With no `meta.json` here, keep the local save, or the incoming one if there is none. A save that does not match never replaces one that does.
- It drops unknown fields. Keep this device's `view` and `last_color`; take the incoming ones only when there is no local save.
- Trim history to `MAX_SAVE_BYTES` or `MAX_BOSS_SAVE_BYTES`. Never trim painted shapes.
- Recalculate `completed_canvases` from the painted shapes. The total comes from `meta.json` when this device has it, otherwise from the save's `region_count`. For finished paintings, set both `completed_reward_claimed` and `coin_reward_claimed`, so they pay no coins.
- Delete `user://thumbs/<id>.png` so the picture is made again, and call `_invalidate_tex_cache_for_canvas`, or the Library keeps the old one in memory. Check that Library and My Studio look right without it.
- A pack finished by the import plays its gold frame on the next Library visit, as usual.
- A photo id that exists here with a different `meta_sig` gets a new id.
- **Known limit:** a painting cleared on only one device comes back. Say so in the help text.
- Saves for packs not owned here are kept and appear after Restore. The page links to Restore Purchases.

### Safety
- Treat the file as untrusted. Cap total size, entry count, entry size and image dimensions. Check every hash before writing anything.
- Never use a path from the file, including `dir` and `thumb_path` in the photo index. Accept photo ids only as `^custom_\d+$` and other ids only from a known manifest; skip and count the rest. Build paths from the id.
- Back up every save it will change, write, and put the backup back after an error or a stop halfway. Local progress must survive a full disk and a killed app.
- Newer format version: ask for an app update and change nothing.

**Done when:** tests cover both directions, the same file twice, different art, a photo id clash, damaged and cut-off files, a newer version, bad paths, huge sizes, an error halfway, coins, completion and pictures. **On devices:** iPhone to iPad and back with AirDrop, with the app closed, on Home, and with a painting open.

## 12. Home Screen widget (L)

- Small and medium. Shows the half-painted picture, title and percentage.
- Choice: `Reminders.find_unfinished` with a new `include_photos` option. Filtering afterwards is wrong: it returns early for the last painting, so a photo would hide every other one.
- None unfinished: a finished painting. None at all: Chalkin art and "Start painting".
- **Data:** GDScript cannot reach an App Group or refresh a widget, so the plugin does both. The app hands it one small picture and one JSON file. No timers and no network.
- **Picture:** make it when the app pauses, with the CPU path `_render_colored_image`. Today's progress pictures are made only on Back or Next, on the graphics chip, which may not finish while the app closes. Measure the time on the largest Grand Canvas. That path exists only while a painting is open: on Home, hand over `user://thumbs/<id>.png`, or the painting's `thumb.webp` if it is missing.
- Update right away after finishing a painting, Reset and an import.
- **Tap:** a `chalkin://paint` link with pack and painting id, checked against known paintings. It arrives through the same plugin service as feature 11. `_open_reminded_painting` works only from Home, so an open painting is saved and left first; the same painting stays open.
- **Project:** a WidgetKit target and an App Group for app and widget. Swift files live in `client-godot/ios/widget/`. `build-ios/` is not in git, so a script adds the target, signing and link type, and running it twice is safe. Release and archive checks must cover the widget and its version number.

**Done when:** it works on iPhone and iPad with the app closed, on Home and with another painting open; with no progress; with a photo as the latest painting; and after Reset. An archive passes the release check.

---

## Every step ends with

1. New tests, then the full suite once.
2. Day, night, Gentle Motion, Larger Text, small iPhone and iPad.
3. A device check for A and C to F. B needs only the phone speaker check. The Mac tests cannot show what our smaller iOS engine leaves out.
4. Updated `HANDOFF.md`, and store text only once the feature ships.
