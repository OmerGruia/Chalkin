# Canvas findings (painting engine)

Scripts and screenshots: scratchpad/work/canvas/ (base.gd, play.gd, interact.gd; out/ = before, out2/ out3/ = after).
Fixed in commit beb0816 (client-godot/scenes/canvas/canvas_controller.gd only). test.sh: 741 passed, 0 failed.

## Fixed

### CANVAS-1: Loupe stays frozen on screen through the whole celebration
- Severity: medium (only with the Magnifying Loupe setting on, which is off by default)
- Evidence: reproduced. play.gd finishes the painting with a real touch drag sweep. Before the fix: loupe=true through the reveal, the banner, the Painted/Final toggle and Replay (out/phone_05_banner.png, out/phone_07_painted.png). After the fix: loupe=false (out3 log).
- Where: canvas_controller.gd `_unhandled_input` returns early while `_timelapse_active`, so the release that hides the loupe never arrives. The same drag event also re-showed the loupe after completion.
- Fix: new `_end_stroke()` is called from `_handle_canvas_completed`, and `_update_loupe` refuses to show during a timelapse or after completion. Risk: low.

### CANVAS-2: Free Expression paints when you pan while zoomed in
- Severity: medium
- Evidence: reproduced. interact.gd zooms in and does a one-finger pan in Free Expression. Before: the camera moved, filled went 0 -> 1 and undo=1. After: the camera moved, filled 0, undo 0.
- Where: `_process` committed the pending touch after 55 ms even when zoomed in. The ScreenDrag zoomed-in guard only covered Paint-by-Number.
- Fix: when zoomed in, both modes treat a finger drag as a pan and a tap as paint. The stylus still paints. Not zoomed in, Free Expression drag-to-paint is unchanged. Risk: low.

### CANVAS-3: Rotation/resize keeps the previous orientation's fit
- Severity: medium (iPad rotation, split view, Stage Manager)
- Evidence: reproduced. interact.gd goes portrait -> landscape -> portrait. Before: landscape kept zoom 0.32 against a home zoom of 0.2, so the canvas spilled under the HUD and the 1x pill showed (out/int_D1_landscape.png). Back in portrait, home stayed 0.2, so tapping "1x" would shrink to the landscape fit (out/int_D2_portrait_again.png). After: landscape is 0.2/0.2 and portrait is 0.33/0.33.
- Where: `_on_viewport_resized` used `call_deferred("_sync_camera_bounds", false)`, which read the CanvasAreaSpacer rect before the containers had laid out.
- Fix: `_refit_after_resize()` waits one frame, then refits. It resets the view only if the player was at the fitted view. Risk: low.

## Confirmed by reading, not fixed
- CANVAS-4 (low): tapping the canvas to dismiss the Studio Menu (or the mixing dish) also paints or error-buzzes at that spot. `_unhandled_input` closes the menu and keeps processing the press. My first repro tap landed under the menu, so this is unverified in game. Fix: return after closing a popup.
- CANVAS-5 (low): with a different swatch selected, tapping an already-painted region plays the error tap, haptic and nudge. On a reopened, completed canvas every tap buzzes. Fix: skip the error when `_is_region_filled(direct_rid)`.
- CANVAS-6 (low): `GameState.set_canvas_completion` calls `save_settings()` on every fill, so every tap writes the full settings file, several times per sweep. Fix: debounce, or write the completion % on the canvas save flush.
- CANVAS-7 (low): the menu's Timelapse always plays the bottom-up reveal, because `_region_state` keeps null entries after undo or clear. The history-order replay path is effectively dead, and after undoing everything the button does nothing.
- IDEA: a Hint with only locked mixes left spends a hint to show the recipe, which tapping the locked swatch shows for free. Moot today: no canvas has mix swatches and `mixing_enabled` defaults to false.

## Checked and fine
Full play-through in the rendered phone build with real touch input: 155/155 taps landed, swatch auto-advance 17/17, completion (+1 stamp, +40 coins, completion 1.0), the bottom-up reveal, then the banner, wax seal, Painted/Final toggle and Replay. Also checked: hit testing (CPU and shader use the same texel mapping; every id_map is imported lossless and matches meta size across all 196 canvases), nearest-region snap, the PBN sweep vs zoomed pan split, pinch start cancels a pending tap, and a surviving finger after a pinch neither paints nor jumps. Also fine: undo/redo bookkeeping, clear (rewards are not farmable), mode-switch save/load per mode, the stale-save reconcile path, the 64 KB save cap (max 320 regions), the pause save, and touch reset on focus loss.
