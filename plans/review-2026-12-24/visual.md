# Visual / design review

Scripts: scratchpad/work/visual/ (main_a.gd = tabs, drawer, toast, shop modals, picker, celebration, info modals, lightbox; canvas_a.gd = painting screen, menu, out of hints, toast, completion). Env VARIANT=day|night, SAVE=empty|filled (filled = 3 packs owned, 12 heroes finished, 5 in progress, 1340 coins), PART=a|b.
Screenshots: scratchpad/work/visual/shots/<prefix>_<screen>.png (prefixes: p = phone 393x852, sp = small phone 375x667, lp = large phone 440x956, ip = iPad 1180x820, im = iPad mini 1133x744, i13 = iPad 13" 1376x1032). Contact sheets in work/visual/sheets/.
Not repeated here (already in plans/review-2026-12-24): SHOP-3 confirm repeats count, SHOP-4/5/6 copy, SHOP-8 toast safe area, BUTTONS-6 phone targets, Daily (disabled for 1.0).

### VISUAL-1: Every modal built on a CanvasLayer renders in Godot's fallback font (Open Sans), not Plus Jakarta
- Severity: medium (seen on every purchase, the first-run gift, out of hints; the app's typography visibly changes inside dialogs)
- Evidence: reproduced. Compare the shop's "Unlock · $0.99" (Plus Jakarta, light and rounded) with the same label inside the pack preview (heavier, wider Open Sans): work/visual/shots/p_day_empty_09_shop.png vs p_day_empty_12_pack_preview.png. Same in p_day_empty_13_iap_confirm.png, p_day_empty_14_pass_confirm.png, p_day_empty_15_picker.png (row subtitles, "Pick any pack you like"), p_day_empty_17_celebration.png ("19 new paintings, ready in your Library"), p_day_c04_out_of_hints.png (all buttons and the subtitle), and the welcome popup (shots/demo/phone_shop.png: "A gift for you", "Choose My Free Pack", "Later"). The How to Play / Credits info modal is a plain Control child of main and does get Plus Jakarta (p_day_empty_18_howto.png), which confirms the cause.
- Where: UITheme.apply_global_theme (autoload/ui_theme.gd:293, sets `root.theme` on main/canvas only: main.gd:5943, canvas_controller.gd:3516). Theme lookup does not pass through a CanvasLayer, so controls under main.gd:2742 (pack preview), :3101 (pass confirm), :3222 (pack confirm), :6241/:6393/:6779 (photo modals), welcome_gift.gd:164 (popup + picker), the UnlockCelebration layer (main.gd ~3565) and canvas_controller.gd:2298 (out of hints) fall back to the engine default font. Serif titles look right only because they set Lora explicitly.
- Fix (verified): one line at startup, e.g. at the top of UITheme.apply_global_theme or in main._ready: `ThemeDB.get_default_theme().default_font = get_sans_font()`. Every control that has no theme of its own then gets Plus Jakarta 500, including future modals. Verified with work/visual/fontfix.gd: work/visual/sheets/fontfix_AB.png (left = today, middle = this fix, now Plus Jakarta "Cancel / Confirm $0.99"). Two alternatives I tried do NOT work: `ThemeDB.fallback_font = …` (the default theme already has its own font) and setting a Theme on the root Window (right panel, unchanged). Touches ui_theme.gd only.
- Risk: low. Text in those dialogs gets slightly narrower, so wraps can change; re-snap the modals once. No owner decision.

### VISUAL-2: The shop toast is see-through and lands on the first shop card
- Severity: low
- Evidence: reproduced, work/visual/shots/p_day_empty_11_toast.png: "Purchases restored" sits at y 72-112 on top of the welcome-gift card, and the card's serif title and "Choose" button show through the toast (frosted pill is 92% surface with an 85% border, on a card of nearly the same colour, so there is no edge either).
- Where: scenes/main.gd:3616 `_show_shop_toast` (offset_top 72, `UITheme.make_frosted_pill(tokens, 20)`).
- Fix: give the toast its own opaque style (copy make_frosted_pill, bg alpha 1.0, shadow_size 12, shadow colour at 0.18) and anchor it above the tab bar instead of the header: anchor_top/bottom 1.0, offset_bottom = -(tab bar height + 10 + safe bottom), which is also clear of the notch issue in SHOP-8. The canvas "calm toast" (p_day_c05_toast.png) already reads fine because it sits over empty paper.
- Risk: low. No owner decision.

### VISUAL-3: Painting titles get cut off on phone cards
- Severity: low (most cards on phone)
- Evidence: reproduced, work/visual/shots/p_day_empty_02_library_all.png and p_day_empty_03_gallery_hero.png: "Morning Conservat…", "Keeper of the Jade …", "Bookshop Window …". Half the 31 hero titles are longer than the ~150 px label at serif 17.
- Where: scenes/main.gd:1595 (`_make_library_package_card` title_lbl, OVERRUN_TRIM_ELLIPSIS). Same pattern at :4150 (My Studio cards).
- Fix: on phone let the title wrap to two lines (`autowrap_mode = AUTOWRAP_WORD_SMART`, `max_lines_visible = 2`) and drop the difficulty line under it to 12 px, or keep one line and use apply_serif_title(label, 15) when `is_phone_portrait`. The darkened caption band grows by one line, which keeps the look.
- Risk: low. No owner decision.

### VISUAL-4: "Reset All Progress" looks like any other settings button
- Severity: low
- Evidence: reproduced, work/visual/shots/p_day_empty_10_drawer.png: a full-width neutral pill sitting between "Touch Vibration" and "About & Help", same style as How to Play / Credits. The canvas menu marks its destructive "Clear Canvas" with terracotta text and a trash icon (p_day_c03_menu.png), so the two destructive actions are styled differently. (It already needs two taps, per BUTTONS.)
- Where: scenes/main.tscn:292, styled in main.gd `_apply_theme` (~5941); the drawer order is in main.tscn.
- Fix: style it like _clear_btn in canvas_controller.gd (~3634): secondary pill, font_color = the same terracotta #C25442 the clear confirm uses (canvas_controller.gd:3640), trash icon via UITheme.set_button_icon, and move it to the very bottom of the drawer below About & Help.
- Risk: low. Moving it is a small taste call for the owner; the colour is not.

### VISUAL-5: Night mode primary buttons have 2.8:1 text contrast
- Severity: medium (every primary button and the active tab in Night Mode: Create, Completed, Choose from Photos, Save Picture, Unlock, Confirm, the active tab icon)
- Evidence: reproduced and measured. work/visual/shots/p_night_filled_06_my_art.png and p_night_filled_05_create.png: cream #FAF7F2 text on the night accent #6B9AC4 is 2.79:1 (WCAG AA needs 4.5:1 for text this size; day mode's #FAF7F2 on #3D5A80 is 6.6:1). The labels look washed out next to the warm dark cards.
- Where: autoload/ui_theme.gd `apply_pill_button` (`primary_fg := Color("#FAF7F2")`, ~line 274) and `set_button_icon` (fg for primary, ~line 66); tokens in autoload/game_state.gd:251 NIGHT_TOKENS.
- Fix: add an `on_accent` token (LIGHT `#FAF7F2`, NIGHT `#1E1B18`) and use it for primary text and icons in apply_pill_button and set_button_icon. Dark ink on the soft blue is 5.75:1 and keeps the night accent unchanged. If the owner prefers light text, darken the night button fill instead: accent `#47719C` gives 4.8:1 (then keep #6B9AC4 for toggles and links).
- Risk: low; one token plus two lines. The text-colour choice is a small taste call.

### VISUAL-6: Pack names are cut off in the gallery header on phones
- Severity: medium (every pack gallery on small phones; most on regular phones once coins pass 3 digits)
- Evidence: reproduced. Small phone: "Chalkin St…" and "Wildlife & …" (work/visual/shots/sp_day_filled_03_gallery_hero.png, sp_day_filled_03b_gallery_pack.png). Phone 393 with 1340 coins: "Chalkin Stud…" (p_night_filled_03_gallery_hero.png). The back button + serif 24 title + coin pill + profile button do not fit 375-393 pt, and 37 packs will bring longer names ("Wildlife & Wanderlust", "Grand Alpine Hotel", "Starlight & Reverie").
- Where: scenes/main.gd:1255-1263 `_update_header_for_view` (gallery branch: `apply_serif_title(_title_label, 24 if is_phone else 32)`).
- Fix: fit the size to the free width instead of a fixed 24: measure with `UITheme.get_serif_font().get_string_size(text, …, size)` and step down 24 → 18 (welcome_gift.gd:390 `_fit_title_size` already does exactly this; move it to UITheme as `fit_serif_size(text, max_w, sizes)`). Below 18, wrap to two lines rather than ellipsis. Optionally hide the coin pill in the gallery view on phones, where it has no action.
- Risk: low. No owner decision.

### VISUAL-7: After "Stamp Wax Seal" the completion banner loses its title and keeps an empty band
- Severity: low (every finished painting)
- Evidence: reproduced. work/visual/shots/p_day_c08_after_stamp.png and sp_day_filled_c08_after_stamp.png: once stamped, "Beautifully Finished!" and "Camellia & Porcelain · +1 Stamp · +40 Coins" disappear, and the two button rows sit at the top of a card with ~45 pt of empty paper under them. Before stamping (p_day_c07_complete_banner.png) the card is well balanced. The "Painted" button label also does not say what it does (it toggles the painted vs. final art).
- Where: scenes/canvas/canvas_controller.gd:404-407 (hides both labels), :423-~520 `_fit_celebration_banner_size` (manual HFlow height estimate on phones).
- Fix: keep `_completion_subtitle_label` visible after stamping (painting title, one line, 13 px muted) so the card keeps its name, and size the banner from the real layout: one frame after showing the buttons, set height to `BannerVBox.get_combined_minimum_size().y` + margins instead of the estimate. Rename "Painted" to "Compare" (or "Original"/"Painted" as a two-state label).
- Risk: low; the label rename is a copy call for the owner.

### VISUAL-8: Progress is worded five different ways
- Severity: low (copy consistency)
- Evidence: reproduced. "75% complete" (Continue card, p_night_filled_01_library.png), "12 / 31 painted" (pack card), "15% Colored" with a capital C (My Studio In Progress, sp_day_filled_07_my_art_inprogress.png), "Gilded & Framed" / "★ Framed" for finished work, "Completed ✓".
- Where: scenes/main.gd:1197, :1450, :1612, :4157, :4368.
- Fix: pick one verb. Suggest "painted" everywhere in progress ("75% painted", "12 of 31 painted") and "Framed" for finished. Change :1450 and :4157/:4368 to "%d%% painted". Copy only.
- Risk: none. No owner decision beyond the word.

### VISUAL-9: Small phone (375x667): chips and cards below 44 pt that BUTTONS-6 did not list
- Severity: low
- Evidence: reproduced by walking the live tree after each screenshot (work/visual/logs_sp_day_filled_*.txt, lines starting SMALL). Not in BUTTONS-6: Library "All" mode button 34x36 (also too narrow), Continue card "Resume" 90x38, category chips All/Botanical/Portraits/Cozy Spaces/Celestial 38 pt tall. Everything else on small phone is ≥44 pt except what BUTTONS-6 already lists (filter row, Restore, banner buttons, Stamp 42 pt). HUD, swatches, modal close buttons, tab bar and drawer toggles all pass.
- Where: scenes/main.gd category bar `_ensure_category_bar` (~507) / `_sync_category_bar_layout` (~608) for the chips and mode buttons; Continue card at ~1319 (Resume button).
- Fix: give the mode buttons and chips `custom_minimum_size.y = 44` (keep the visual pill at 36-38 by moving 3-4 px into content_margin_top/bottom of a transparent outer button, or simply accept the slightly taller pills), min width 44 for "All". Resume: 44 tall.
- Risk: low; re-snap the Library header on small phone after the change.

### VISUAL-10: Same action, different words: "Restart" vs "Paint Again", "Books" vs "Library"
- Severity: low (copy)
- Evidence: reproduced. The finished-painting lightbox says "Close / Restart / Save" on phone (work/visual/shots/p_day_empty_20_lightbox.png) but "Close / Paint Again / Save Picture" on iPad (ip_day_filled_20_lightbox.png). "Restart" reads like a destructive reset of a finished, framed painting. The iPad gallery back button says "Books" (ip_day_filled_03_gallery_hero.png) while the tab it returns to is "Library".
- Where: scenes/main.gd:4816 (`"Restart" if lb_phone else "Paint Again"`), :4946 and :4541 (Save vs Save Picture), :5210 and :5986 (`"Books"`).
- Fix: "Paint Again" on all sizes (fits a third of a 393 pt card at 15 px), "Save" or "Save Picture" on all sizes, and "Library" for the back label. Copy only.
- Risk: none.

### VISUAL-11: iPad: most secondary targets are 36-42 pt
- Severity: low (iPad is a primary target; HIG 44 pt applies there too)
- Evidence: reproduced by the tree walk at 1180x820 (work/visual/logs_ip_day_filled_*.txt, SMALL lines). Tab bar buttons 114-131x42, header CoinPill 96x42 and Settings 118x42, gallery back "Books" 102x42, My Studio In Progress/Completed 132x38, Library mode/filter pills and category chips 38, "Restore Purchases" 171x36, drawer About buttons 187x38, drawer close 46x40, pack preview close 41x40, How to Play / Credits Close 406x40, banner buttons 40, Continue "Resume" 96x40. Phone sizes of the same controls are mostly fine because the phone branch already bumps them to 44 (tab bar 44, header 44).
- Where: scenes/main.gd `_update_studio_tab_bar_theme` (~900, `Vector2(114, 42)` in the non-phone branch), `_apply_theme` (~5941) for header/back/drawer, `_show_store_pack_preview` (~2728) close button, `_show_info_modal` (~5827) Close, `_build_shop` Restore; canvas_controller.gd `_fit_celebration_banner_size` (`btn_h := 38.0 if is_phone else 40.0`).
- Fix: one constant, e.g. `UITheme.MIN_TAP := 44.0`, and use it for every custom_minimum_size.y above (tab bar 42 → 44, offset_top of the bar follows its min size already). Close buttons 44x44.
- Risk: low; 2-6 pt taller rows. Re-snap iPad Library header and the drawer.

### VISUAL-12: Night mode: secondary buttons disappear on the tinted hero cards
- Severity: low (Create tab's "Take a Photo", the welcome popup's "Later", "View" on My Studio cards)
- Evidence: reproduced and sampled. work/visual/shots/p_night_filled_05_create.png: "Take a Photo" fill is #36302B on a card of #383029, so only its 1 px #463E37 border separates it; it reads as loose text under "Choose from Photos". Same for "Later" in work/visual/shots/lp_night_empty_08_shop_entry.png. Day mode is fine because the border is darker than the cream fill.
- Where: autoload/ui_theme.gd `make_button_style` (secondary "normal": bg surface_alt, border token border); hero card colours at scenes/main.gd:3945 (`Color(0.22, 0.19, 0.16)` night) and the welcome popup card in welcome_gift.gd (~200).
- Fix: in make_button_style, when the theme is night, lift the secondary fill and edge: bg = surface_alt.lightened(0.07) (#433C36), border = border.lightened(0.18). That keeps the warm palette and gives about 1.3:1 fill separation plus a visible rim on any card. No change in day mode.
- Risk: low. No owner decision.

### VISUAL-13: iPad first run: Library and My Studio show one small card stuck top-left on a blank page
- Severity: medium (the first screen a new iPad player sees)
- Evidence: reproduced, empty save at 1376x1032: work/visual/shots/i13_day_empty_01_library.png (one 635 pt "Chalkin Studio" card in the top-left, about 80% of the page empty paper) and i13_day_empty_06_my_art.png ("No Paintings in Progress" is a 420 pt card in the top-left, the rest blank). Both cards also start at x 53 while the title, filter pills and the Create-from-Photo card start at x 36, so the content column is visibly out of line. Phones look fine (the single card fills the width).
- Where: scenes/main.gd `_build_world_books` (~1646; grid keeps 2-4 columns for a single package), My Studio empty cards at main.gd:4259 and :4415 (`custom_minimum_size = Vector2(360, 260)` on non-phone, inside the multi-column grid), and the iPad CardsMargin margin_left/right 16 at main.gd:5182-5183.
- Fix: (a) when the grid has one card on a non-phone layout, set `_cards_grid.columns = 1` and give the empty-state card SIZE_EXPAND_FILL with its content centred (max width ~560, centred via a CenterContainer); (b) on first run (only the free package owned) open the Library in "All" mode so 31 paintings fill the page, or add a "More worlds in the Shop" teaser card built with `_make_world_book_card` art from GameState.get_unowned_store_packs() that opens the Shop tab; (c) set CardsMargin left/right to 0 on iPad and put the shadow room on the scroll's outer margin instead (or reduce the header margin to 36+16), so cards line up with the title.
- Risk: (a) and (c) low. (b) is a product call for the owner (teaser vs. All mode).

### VISUAL-14 (IDEA): My Studio repeats the Create tab's photo card and pushes the player's own art below the fold on small phones
- Severity: low
- Evidence: reproduced. Small phone, filled save: work/visual/shots/sp_day_filled_06_my_art.png and sp_day_filled_07_my_art_inprogress.png: the "+ Create from Photo" card plus the In Progress/Completed switch take y 50-560 of 667, so only one painting is visible above the tab bar. The same action already has its own tab (Create) with a larger card.
- Where: scenes/main.gd `_build_my_art` (:4219-4227, `_ensure_create_photo_studio_card` shown when `_view_mode == "my_art"`).
- Fix: hide the photo card in My Studio once the player has any finished or in-progress painting (keep it only in the empty state), or shrink it to a single-line row (title + small "Create" pill, no subtitle) on phones. The "+" text glyph in its title can go too; the Create tab icon already says it.
- Risk: low; owner decision (it is a promo surface for the photo feature).

## Checked and fine
- Screens covered at phone 393x852 (day empty, night filled), small phone 375x667 (day filled), large phone 440x956 (night empty), iPad 1180x820 (day filled), iPad mini 1133x744 (night filled), iPad 13" 1376x1032 (day empty): Library (Packages, All, category chips), pack gallery (hero and an owned pack), Create, My Studio (both filters, empty and filled), Shop, settings drawer, shop toast, pack preview, pack confirm, Studio Pass confirm, welcome popup, pack picker list and confirm step, unlock celebration (5 and 19 paintings), How to Play, Credits, lightbox; painting screen fresh and in progress, Studio menu, out-of-hints modal, calm toast, bottom-up reveal, completion banner before and after stamping. Daily skipped (disabled for 1.0); Party is not reachable (party_enabled false).
- No clipping or overlap in any modal at any size: pack preview and picker scroll inside their cards, info modals scroll above a pinned Close, the celebration grid fits 19 paintings on a 667 pt phone, the drawer scrolls on small phones (the half-visible last row is a fair scroll hint).
- Night mode tokens are applied everywhere checked: the canvas background matches tokens.bg (#1E1B18, sampled), paper stays light on purpose, muted text passes (6.9:1 night, 5.0:1 day), day primary buttons 6.6:1.
- Radii and button styles are consistent (pill buttons via UITheme.apply_pill_button, paper cards 16-20). Serif titles (Lora) are applied explicitly everywhere, so headings are right even inside the CanvasLayer modals.
- Canvas HUD, swatches, modal close buttons (phone), tab bar and drawer toggles are ≥44 pt on phones; the iPad tab bar labels and the phone icon-only tab bar both centre correctly.
- Copy: no typos found in the screens above. The pack confirm duplicate count (SHOP-3) is already fixed in the current REPO (work/visual/shots/p_fontfix_13_iap_confirm.png).
