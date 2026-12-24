# Shop review findings (cut short by the quota; only what was established)
Screenshots: work/shop/shots (6 sizes, day and night), work/shop/flows, work/shop/flows2. Line numbers are approximate (±5).

### SHOP-1: Reset Progress wipes the localised StoreKit prices; the shop shows USD until relaunch
- Severity: medium. Evidence: reproduced (flows2.gd: set "1,09 €" prices, then reset_all_progress → shop shows "$0.99", store_prices size 0). Screenshots flows2/phone_b1_eur_prices.png, phone_b2_after_reset.png
- Where: autoload/game_state.gd:429 (`_RESET_KEEP_VARS` is missing `store_prices`), :468 (products are fetched only once, at launch)
- Fix: add "store_prices" to _RESET_KEEP_VARS. Also refetch products when the shop opens if store_prices is empty, which covers an offline launch too (unverified on a device). Touches game_state.gd and main.gd _on_shop_pressed. Low risk.

### SHOP-2: Every coin purchase rebuilds the whole shop and replays the fade-in
- Severity: medium (polish, seen on every hint buy). Evidence: reproduced (flows2/phone_a2_right_after_buy.png: all cards half-transparent right after tapping Buy). Scroll position is kept, so that part is fine.
- Where: scenes/main.gd:5577 `_on_settings_changed` → `_build_current_view` → `_build_shop` → `_animate_cards_stagger` (~2685)
- Fix: skip the stagger when the shop is rebuilt in place (e.g. set `_suppress_card_stagger` around rebuilds that come from settings_changed while the view is already "shop"). Low risk.

### SHOP-3: Pack confirm dialog repeats the painting count
- Severity: low (seen on every pack purchase). Evidence: reproduced (flows/phone_06_pack_confirm.png: "8 sunlit underwater marine paintings · 8 themed paintings")
- Where: scenes/main.gd ~3268, `_show_iap_pack_confirm` desc_lbl "%s · %d themed paintings"
- Fix: show the subtitle on its own (every subtitle already starts with its count), or "One-time purchase · %d paintings". Copy only.

### SHOP-4: Out-of-hints modal says "3 free hints refresh tomorrow" to Studio Pass owners (who get 6)
- Severity: low. Evidence: by reading
- Where: scenes/canvas/canvas_controller.gd ~2329; the buy buttons also hard-code "5 Coins" and "20 Coins" (~2340, ~2358) instead of reading HINT_BUNDLES
- Fix: use GameState.get_daily_free_hints_limit() and the bundle prices from GameState.get_hint_bundle(). Tiny.

### SHOP-5: Hint "Buy · 5" buttons have no coin unit next to real-money "$0.99" buttons
- Severity: low (clarity; also a possible App Review price-clarity concern). Evidence: screenshots (shots/phone_d_bottom.png)
- Where: scenes/main.gd ~2667 `buy_btn.text = "Buy · %d"`
- Fix: add the coin-dot icon (`_make_coin_dot_icon()`, as the atlas unlock button does) or the text "Buy · 5 coins". Tiny.

### SHOP-6: The owned Studio Pass card still says "Unlock all 17 packs…"
- Severity: low. Evidence: reproduced (flows/phone_15_shop_with_pass.png)
- Where: scenes/main.gd ~2262 pass_desc
- Fix: when pass_owned, use "All %d packs, unlimited Create from Photo and 6 free hints every day." Copy only.

### SHOP-7 (IDEA): "Owned · Open in Library" shows the library list, not the pack
- Severity: low. Evidence: reproduced (flows2/phone_c1_after_open_in_library.png lands on the Packages list, with no transition)
- Where: scenes/main.gd ~2705 `_configure_pack_action_button`
- Fix: call `_open_world_book(pid)`, as the celebration's "Start Painting" does. Small.

### SHOP-8: Shop toast is placed at a fixed 72 px from the top, not below the safe area (unverified)
- Severity: low. Evidence: by reading only. The harness has no notch; with a ~59 pt inset the toast may sit on the header.
- Where: scenes/main.gd ~3630 `_show_shop_toast` offset_top 72
- Fix: add UITheme.get_safe_insets(self).top to the offsets.

## Checked and fine
- Purchase flows driven with simulated bridge signals: ok gives a celebration; pending shows a toast and the pack stays locked; late Ask to Buy approval through an entitlements update gives one celebration; error, timeout and missing-product toasts read clearly; cancel stays silent; duplicate purchases are blocked by is_purchase_in_flight with a toast.
- StoreKit swift: all products are non-consumable, so there is no lost-consumable risk. Transactions are finished; BUSY and late results are handled; the initial snapshot is not celebrated.
- The welcome gift popup, picker, confirm and celebration work; the Studio Pass celebration fits 17 packs on a phone.
- Restore toasts and the "Restoring…" state; GameState handles the restore before main.gd (connection order).
- Coin arithmetic: buying a bundle checks the price, the coin setter clamps at ≥0, completion coins are paid once per canvas (Paint Again does not pay again), the hint discounts (20% and 33%) are correct, and coins shown match the bundle price.
- Shop layout on all 6 sizes in day and night: no clipping or overlap; the last card clears the tab bar.
- AdManager is unused, so the fake "Optional Short Video" is unreachable.
- Not covered (no time): refunds while the app is closed, family sharing revocation, clock-change exploits of the daily hints, Terms and Privacy links in the shop, pack preview modal sizes.
