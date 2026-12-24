# Buttons: findings (cut short; quota)

Scripts and logs: scratchpad/work/buttons/ (inv_base.gd walks the live tree, hit-tests each control's centre via the hovered control, and taps with device-like ScreenTouch through Input so Godot also emits emulated mouse events). Ran on phone 393x852 only. No small-phone or iPad pass, no full inventory table.

## Fixed (commit 25e340d, scenes/main.gd only)

### BUTTONS-1: One touch ran card tap actions twice
- Severity: medium. Evidence: reproduced. t_verify.gd shows the Create-photo studio card gets 2 press events per touch (ScreenTouch + emulated mouse). The Continue Painting card, Library pack cards, world book cards and Create studio card acted on both. Mostly hidden by the transition guards, but the actions really ran twice.
- Fix: ignore `DEVICE_ID_EMULATION` mouse events in those handlers. Other handlers in main.gd already do this.
### BUTTONS-2: Photo crop dragged at 2x finger speed
- Severity: medium. Evidence: by reading. The crop_frame added the emulated MouseMotion relative on top of ScreenDrag. Fixed the same way. Not verified on device.
### BUTTONS-3: Sound Effects toggle 28pt tall (others 44pt)
- Severity: low. Evidence: reproduced (inventory). Now 44pt (verified 328x44).

## Confirmed, not fixed (outside allowed files)
### BUTTONS-4: Studio menu open → a tap on the canvas closes the menu AND paints
- Severity: medium. Reproduced (t_canvas2.gd: filled 0→1 while closing the menu). canvas_controller.gd:1283 should `return` after closing the menu or mixing dish on that press.
### BUTTONS-5: "Start Fresh?" clear confirm has no scrim; the HUD stays live
- Severity: medium. Reproduced (out/phone_c2_clear_plus_menu.png). With the confirm open, Undo, Menu (it opens over the dialog), swatches and Back all work. After Undo empties the canvas, "Clear" is still offered. Fix: add a full-rect STOP scrim behind ClearConfirm (canvas_view.tscn/canvas_controller.gd), or disable the HUD while it is open.
### BUTTONS-6: Targets under 44pt
- Reproduced (inventory, phone). Library filter row: Packages/All/Hide ✓/★ Framed are 36pt tall (main.gd category bar). Celebration banner: Save/Video/Painted/Replay/Next/Library are 38pt tall and Stamp Wax Seal is 42pt (canvas_controller.gd). Shop "Restore" is 73x38. Low/medium. Raising the height changes the layout, so it needs a visual check.
### BUTTONS-7: Daily calendar day buttons have no pressed state
- Low. Inventory: the pressed style is the same as normal.

## Note
test.sh: 652 pass / 10 fail. The fails are CanvasView load tests, caused by another agent's uncommitted canvas_controller.gd edits (the script fails to load), plus "Several unused picks are counted" (promo picker, not touched here). main.gd diff is only the lines above.

## Checked and fine (phone)
Tab bar, header coin/settings buttons (44pt+). Out-of-hints modal: scrim blocks the HUD, and a scrim tap closes it. Zoom pill and "More" edge cue reach their targets. Drawer toggles: Sound Effects and Gentle Motion state match GameState after real taps. Reset All Progress needs two taps. The welcome-gift scrim blocks everything beneath it.
