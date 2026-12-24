# State / data integrity findings (review round, stopped early on request)

Scripts: scratchpad/work/state/scripts/ (probe_settings.gd, hints.gd, storm.gd, conv.gd, nan.gd, daily_month2.gd)

### STATE-1: The Daily picture repeats on the same day every month
- Severity: high. Evidence: reproduced by computing the index. Python gives (y*372+m*31+d)%31 → Dec 3, Jan 3 and Feb 3 all = 3, and hero_studio has 31 canvases. The rendered screenshot was not finished (unverified).
- Where: scenes/main.gd:1083 (`_get_daily_canvas_for_date`). 372 and 31 are both multiples of 31, so the index is just day % 31.
- From the second month on, "Today's Art" is a painting the player already finished, and it shows "Completed ✓" as soon as the day starts.
- Fix: index by days since epoch (unix time of the local date at noon / 86400) % N, and ideally prefer heroes the player has not finished. Touches main.gd only. Needs an owner decision on how the rotation should work.

### STATE-2: Past calendar days lose their check, or can never get one
- Severity: medium. Evidence: by reading.
- Where: main.gd:3869-3876 (a past day needs recorded_cid == day_cid), canvas_controller.gd:1623 (only `_handle_canvas_completed` records a date, and it never fires when you open a canvas that is already complete).
- If you finish today's painting from Home, today shows ✓, but the check is gone tomorrow. Combined with STATE-1, past days can never be checked from month 2 on.
- Fix: when a calendar cell or Today's card opens a canvas that is already ≥0.999, call mark_daily_date_completed. Also record today's date whenever today's hero is completed from any entry point.

### STATE-3: A wrong-typed value in settings.json stops all saving for the whole session
- Severity: medium (rare trigger, silent loss of a session's progress on every launch). Evidence: reproduced with probe_settings.gd. For `"night_mode":"true"`, `"coins":null`, `"extra_hints":null` and `completed_canvases` holding a string or null, you get SCRIPT ERROR "Nonexistent bool/int/float constructor", `_is_loading_settings` stays true, and setting coins=4321 is never written to disk.
- Where: game_state.gd:1265-1328.
- Fix: add small typed helpers `_as_bool(v, def)`, `_as_int(v, def)`, `_as_float(v, def)` that check typeof, plus clamps (1e30 currently becomes INT64_MAX, and get_total_hints_remaining overflows to a negative number; that part is reproduced too). Same class of bug, by reading only: in canvas_controller.gd:3113-3114 and in `_restore_lut`, int(null) on a canvas save aborts the load, and the next stroke then overwrites the save with an empty state.

### STATE-4: Changing the clock refills free hints in either direction
- Severity: low. Evidence: reproduced (hints.gd): used up on day 24, clock back to 23 gives 3, forward to 24 gives 3 again.
- Where: game_state.gd:821-825.
- Fix: reset only when today > daily_free_hints_date (ISO string compare). If the clock goes back, keep the used count.

### STATE-5: Reset Progress drops StoreKit's localized prices until relaunch
- Severity: low. Evidence: by reading (unverified on device). store_prices is missing from _RESET_KEEP_VARS (game_state.gd:429), and prices are fetched only at startup (game_state.gd:468).
- Non-USD players see the "$0.99" fallback after a reset.
- Fix: add "store_prices" to _RESET_KEEP_VARS.

### STATE-6: Reset Progress triggers about 10 full Home rebuilds
- Severity: low. Evidence: reproduced (storm.gd): 10 settings_changed emits, 158 ms headless.
- Where: the setters at game_state.gd:263-346 emit even while `_is_loading_settings` is set, during the loop at 573-586.
- Fix: skip the emits in the setters while `_is_loading_settings` is true. reset_all_progress already emits once at the end.

### STATE-7 (latent): Mix unlocks come back as floats after a restart
- Severity: low (dormant because mixing_enabled is false). Evidence: reproduced. JSON numbers parse as float, and `[2.0].has(2)` is false.
- Where: game_state.gd:744-754.
- Fix: convert the indices with int() on load.

## Known issue: 14 failures on the second run with the same HOME
Diagnosed by reproduction and bisection. **Test hygiene only, not a product bug.**
- `_test_storekit_config_and_bridge` (run_headless_tests.gd:112-119) leaves studio_pass_owned=true and pack_pets owned. The tests after it capture that as their "orig" state and restore it. The final reset keeps purchases (an owner decision), so settings.json carries both into run 2.
- Bisection: with studio_pass_owned=false, 12 failures go away (all the Hints, Hints HUD and custom-photo tests, plus "31 Hero Studio" showing 196). With pack_pets also removed, the last 2 go away (31 cards became 36). Promo dates and icloud_initial_sync_done also leak into grants/state.json but cause no failures.
- Fix: restore the pass and packs at the end of that test, and have `_run_all` start from a known state (pass off, owned_packs=[starter], promo dates cleared), or wipe user:// first.

## Checked and fine
Atomic write with .bak fallback: truncated, empty and non-dict settings recover from .bak (reproduced). Kill between the two renames falls back to .bak (reading). Grant ledger normalize/merge is type-safe. Canvas saves on pause, close and _exit_tree, with a debounced flush. Completion rewards are gated by the claimed dicts. Reset wipes everything in user:// except packs, logs and grants, and clears the network session. Home texture cache is LRU-bounded and cleared on memory warning. ODR has an in-flight guard. TransitionManager has a re-entrancy guard. SaveSync merge checks types. Not covered (stopped early): time zones and midnight while the app is open, beyond reading; future-version files; races in pack unlocks.
