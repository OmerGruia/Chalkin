# Chalkin — Agent Handoff

**Updated:** 2026-12-25  
**Branch / HEAD:** `main`, launch polish merged and pushed; see [plans/05-launch-polish.md](plans/05-launch-polish.md) for what was built and what is left  
**Bundle ID:** `com.omergruia.chalkin` · Version `1.0.0` (build `1`) · Team `V8K325A2N2`  
**Target Devices:**
- `Omer’s iPad` (iPad Air 11-inch M3): `00008122-001270D9226B801C` — launch polish build (`Debug`), 25 December 2026
- `Omer’s iPhone` (iPhone 14 Pro): `00008120-000A6D3E1182201E` — launch polish build (`Release`), 25 December 2026; Home scrolling confirmed smooth

---

## 1. Current State

- **App Store / Release readiness:** Codebase is feature-complete for v1.0.0 and **1012/1012** Godot headless tests pass. Lighting Moods removed completely; Settings `CheckButton` switches use custom Day/Night pill icons.
- **Blocker for live IAP testing & release:** Apple Developer Program enrollment has **not** been submitted/approved yet, so App Store Connect IAP items are not Ready to Submit and the Paid Applications Agreement is not active. As a result, `Product.products(for:)` returns `[]` from Apple's servers and the app displays `"Product not available in the App Store."` when attempting to buy on device.
- **Albums after launch:** Pocket Dragons, Lantern Night Market, Sweetheart Lane and Dinosaur Valley are built but not released: they show only in Xcode Run installs. How it works: `plans/06-playtest-features.md`, section 6. Art prompts: `plans/07-album-art-prompts.md`.
- **Pricing & catalog:** **Chalkin Studio Pass** (`com.omergruia.chalkin.studio_pass`) is **`$9.99`** (always displays a clean **`Best Value`** badge — no multiplier number), and all **36 store packs (`pack_*`, 316 paintings)** are **`$0.99` each** (`$35.64` total pack value; **343 total canvases** with `hero_studio` free 27, **343** `meta.json` files in `packs/`, **36** ODR datasets).
  - Updated in:
    - [client-godot/autoload/game_state.gd](client-godot/autoload/game_state.gd) (`STUDIO_PASS_PRICE_USD := "$9.99"`, 36 packs at `"$0.99"`, `get_studio_pass_value_label()` always returns `"Best Value"`)
    - [client-godot/ios/Chalkin.storekit](client-godot/ios/Chalkin.storekit) (37 Non-Consumable products: `"9.99"` / `"0.99"`)
    - [client-godot/scenes/main.gd](client-godot/scenes/main.gd) (dynamic Studio Pass pack/painting count, clean confirm modal, **Library `Packages | Paintings` navigation + `Continue Painting` card** with Neon Medium review fixes)
    - [client-godot/tests/run_headless_tests.gd](client-godot/tests/run_headless_tests.gd) (37 SKUs, 36 packs, `"Best Value"` badge, Library navigation tests)
    - [docs/APP_STORE_LISTING.md](docs/APP_STORE_LISTING.md), [docs/GAME_OVERVIEW.md](docs/GAME_OVERVIEW.md), [marketing/build_appstore_screenshots_iphone.py](marketing/build_appstore_screenshots_iphone.py)
  - **6 new packs added (`pipeline-python/raw_art/` → `client-godot/assets/packs/` + `ODR.xcassets`):**
    - `pack_sunlit_hilltowns` (8), `pack_grand_alpine_hotel` (8, border auto-cropped), `pack_cloudbound_isles` (7), `pack_hollow_creek` (7), `pack_coral_kingdom` (7), `pack_starlight_express` (7) — **44 new paintings**, `17 ODR datasets`. Counts here are without each pack's Grand Canvas.
  - **20 World packs added (149 paintings, paper borders kept):** specs in `pipeline-python/scripts/world_pack_specs.py`, built with `build_world_packs.py`. `Fossil & Glass` was named but has no art yet.
  - **39 paintings cut before release (2026-12-24, owner decision):** weak or near-duplicate art, including the whole Mainframe & Signal pack and its SKU. Remaining: 36 store packs (280 paintings) + 27 free (First Bloom, the short first painting, was added 2026-12-25).
  - **Screenshots (retaken 2026-12-25 with the launch polish, plus a My Studio slide):** raws in `marketing/raw_screenshots_iphone/01_…08_*.png` and `marketing/raw_screenshots/`; framed sets in `marketing/appstore_screenshots_iphone/` and `marketing/appstore_screenshots/`. They show the wax seal, 36 packs and no Daily page. `raw_screenshots/07_shop.png` is the IAP review shot. The `IMG_23xx.PNG` raws are old and unused.
  - **Pre-launch checks verified:** Support & Privacy URLs return HTTP `200`, `PrivacyInfo.xcprivacy` bundled, `icon.png` is `1024×1024` RGB (no alpha), `ITSAppUsesNonExemptEncryption = false`, and `Release` build passed `-validate-for-store`.

---

## 1b. Feel and comfort features (merged to `main` 27 December 2026)

Plan: [plans/10-feel-and-comfort.md](plans/10-feel-and-comfort.md). Full suite: 1710 passed, 0 failed. Installed as a Debug build on Omer's iPhone; Omer's iPad has the build before the dice icon.

**Built, reviewed and committed:** 2 resume spot, 3 shapes left, 4 fading buttons, 5 iPad side palette, 6 Smarter Next, 8 Favorites, 9 Surprise Me, 10 sound sliders.

**Not built** (hold to pick a color was dropped by Omer):
- 7 Card grows into the painting, 11 Move My Progress: not started, Omer does not want them now.

**Device checks:** Omer tested the features and confirmed they look good (27 December 2026).

**Known small points:**
- After Undo from the finish card, on layouts with the bottom palette, the picture may keep its smaller size until Fit to Screen or a reopen. It was like this before these features; only the side palette refits.
- A pinch out to exactly the fitted view right after stopping the resume glide can keep the old spot.

**Tests:** a leftover free pack in this Mac's default test data makes three Home tests fail (41 cards instead of 27). Run the suite with a fresh `HOME`; split by `--filter` into three parts it takes about 10 seconds.

## 1c. Home Screen widget (branch `feat/home-widget`, 27 December 2026)

- Game side: `autoload/home_widget.gd` picks the painting, writes `.widget_request` and owns the one pending tap from `.widget_tap`. Each scene answers `widget_tap_state()` with WAIT, FORGET or OPEN. Photo paintings are never sent.
- Native side: `chalkin_widget.h` and `.swift` in the plugin; the widget is in `client-godot/ios/widget/`. App Group `group.com.omergruia.chalkin`, signed with the free Apple team.
- `scripts/patch_ios_widget.py` adds the target to `build-ios/`. Run it again after a full Godot export. `render_previews.swift` draws the widget on the Mac.
- Known small point: a reminder tap and a widget tap waiting at the same cold start can both try to open.

---

## 2. Recent Commits (`main`)

| Commit | Summary |
|---|---|
| `5275c0d` | `chore(iap): update Studio Pass price from $4.99 to $9.99` |
| `ee8468f` | `fix(iap): show restored toast when GameState applies entitlements first` (`GameState.last_restore_changed`) |
| `0a64612` | `fix(iap): surface StoreKit restore errors, guard concurrent syncs, check local entitlements first` |
| `73df35a` | `fix(ios): rebuild libchalkin_share.a with objective-c++ ABI for dummy.cpp` |
| `5895402` | `fix: apply round 1 & 2 engineering, shader, input, and iOS review fixes` |
| `abc775b` | `fix(ui): center download overlay for iPhone & iPad, handle resize/tween races, add layout tests` |
| `f54a6a0` | `feat(ios): show full-screen loading overlay with live progress bar during ODR pack downloads` |

---

## 3. StoreKit 2 & Downloads / Known Caveats

- **Native plugin:** `client-godot/ios/plugins/chalkin_share/` (`chalkin_storekit.swift`, `chalkin_share.m`, `chalkin_photo_seg.mm`, compiled into `libchalkin_share.a`). Copy at `build-ios/Chalkin/ios/plugins/chalkin_share/libchalkin_share.a` matches SHA-256 of the source archive.
- **IPC:** File-based under `user://exports/` (`Documents/exports/`), watched by `DISPATCH_VNODE_WRITE` in `chalkin_share.m` and polled in `client-godot/autoload/ios_bridge.gd`.
- **All 37 Non-Consumable SKUs match** between `game_state.gd` and `client-godot/ios/Chalkin.storekit`:
  - `com.omergruia.chalkin.studio_pass` (`$9.99`, Family Sharing ON)
  - 36 store packs (`pack_*`, 316 paintings total): 36 × `$0.99` = `$35.64`
- **Known caveats to keep in mind:**
  1. **`Chalkin.xcscheme` has no `.storekit` file attached.** `devicectl` installs always hit real Apple Sandbox servers. For offline/local StoreKit UI testing without App Store Connect, attach `client-godot/ios/Chalkin.storekit` to `Run → Options → StoreKit Configuration` and launch via Xcode (do not leave it attached for Archive/TestFlight).
  2. **Restore early-return (`0a64612`):** `chalkin_storekit.swift:restore()` checks `Transaction.currentEntitlements` first and returns immediately without calling `AppStore.sync()` if any local entitlement exists. This avoids repeated password prompts, but if a user already owns Pack A locally and buys Pack B on another device, tapping Restore won't force a sync until `Transaction.updates` delivers it.
  3. **Product fetch errors:** `ios_bridge.gd` silently ignores the `error` field from `.iap_products_ready` and falls back to hardcoded USD strings; products are only fetched once at launch (`GameState._ready()`).
  4. **Paid paintings come from the web** ([plans/09-smaller-downloads.md](plans/09-smaller-downloads.md)), one file each, also in builds from Xcode. Apple's On-Demand Resources are gone.
  5. **Offline packs (`autoload/pack_downloads.gd`):** a pack owned on its own downloads by itself, one painting at a time, right after it is unlocked; Studio Pass owners are asked once (`offline_all`). A tapped painting comes first. On mobile data only tapped packs come down. "Download All" is in the Shop and in Settings for anyone with packs. `ui/pack_status.gd` shows the state on the pack's page. Sizes come from each pack's `downloads.json`, written by `scripts/build_downloads.py`.
  6. **`Release-iphoneos/Chalkin.app`:** Passed `-validate-for-store` on `4c3c57a`; re-archive fresh after any new commit before TestFlight upload.

---

## 4. Key Commands

```bash
# 1. Run Godot headless test suite (last run: 405 passed, 0 failed)
/opt/homebrew/bin/godot --headless --path client-godot --script res://tests/run_headless_tests.gd
# 1b. While iterating, run only the tests you are working on; run the full suite once before merging
/opt/homebrew/bin/godot --headless --path client-godot --script res://tests/run_headless_tests.gd -- --filter=tap_guard,smooth_scroll
#     (--list shows the names; --timing and --fail-fast also work)

# 2. Re-export ONLY Chalkin.pck (preserves custom Xcode patches!)
scripts/export_ios_data.sh

# 2b. Rebuild the paid pack downloads (after paid paintings or their labels change)
pipeline-python/.venv/bin/python scripts/build_downloads.py && scripts/upload_downloads.sh

# 2d. Before every upload: no unreleased album in the App Store archive (default: the newest one)
scripts/check_archive.sh

# 2c. Steps 2, 3 and 4 in one command (Debug or Release, any connected device)
scripts/ios_deploy.sh Debug "Omer's iPad"

# 3. Rebuild Debug for Omer’s iPad
# (keeps a link cache: a relink takes about 3 s instead of 37 s; use this, not bare xcodebuild)
scripts/build_ios.sh Debug -destination 'id=00008122-001270D9226B801C' -allowProvisioningUpdates

# 4. Install & launch on Omer’s iPad
xcrun devicectl device install app --device 00008122-001270D9226B801C \
  build-ios/DerivedData/Build/Products/Debug-iphoneos/Chalkin.app
xcrun devicectl device process launch --device 00008122-001270D9226B801C com.omergruia.chalkin
```

> **Full export (checked 25 December 2026):** export from a throwaway copy of `client-godot` into another folder and compare; never over `build-ios/`. Godot refuses to export while `import_etc2_astc=false`, so set it to `true` in that copy only. A fresh export lacks `Unreleased.pck`, portrait iPhone, the A12 minimum and the small engine library, and has empty permission texts.

> **Warning:** Avoid running `--export-debug "iOS"` blindly — it can overwrite custom edits in `build-ios/Chalkin.xcodeproj` (such as `Unreleased.pck`, `Chalkin.storekit` ref, and orientation patches). Use `--export-pack` for GDScript/asset updates; only re-run full project export when plugin/plist config changes, then re-apply `scripts/patch_ios_orientations.py`, `scripts/patch_ios_downloads.py`, and `scripts/patch_ios_widget.py`, and verify `project.pbxproj`.

---

**Every App Store release (mandatory):** follow [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md). Xcode refuses to archive until `python3 scripts/release_check.py` passed.

## 5. Next Steps (Once Apple Developer Enrollment Is Approved)

1. Activate the **Paid Applications Agreement** (tax & banking) in App Store Connect → **Business**.
2. Create all **37 Non-Consumable IAPs** under `com.omergruia.chalkin` using the exact IDs and prices in [docs/APP_STORE_LISTING.md](docs/APP_STORE_LISTING.md) (`studio_pass` = **`$9.99`**, 36 packs = **`$0.99` each**, Family Sharing ON for Studio Pass), complete localization + review screenshots so all reach **Ready to Submit**.
3. Do a clean **Release** Archive (`xcodebuild` / Xcode Organizer) and upload to **TestFlight**.
4. Test **1 purchase + 1 restore + 1 pack download** end-to-end on TestFlight (with a Sandbox account if needed).
5. Upload the retaken App Store screenshots (iPhone and iPad sets in `marketing/`).
6. Submit app + all 12 IAPs together for App Review.

---

## 6. Welcome Gift & Grant Ledger (iCloud setup pending)

**What ships now:** first store visit shows "Welcome to Chalkin" once; until claimed, a slim "Your free pack is waiting" card sits at the top of the store; the pack picker (`client-godot/scenes/shop/pack_picker.gd`) grants one free pack per Apple ID. Studio Pass owners and owners of every pack are not offered it.

**Ledger:** `client-godot/autoload/grant_ledger.gd` (format, merge rules) + `GameState` grant API. Stored in `user://grants/ledger.json` (kept by Reset Progress), the Keychain (service `com.omergruia.chalkin.grants`, account `grant_ledger_v1`, `kSecAttrAccessibleAfterFirstUnlock`, not synchronizable) and iCloud key-value storage (key `chalkin.grant_ledger.v1`). Native code: `client-godot/ios/plugins/chalkin_share/chalkin_grants.swift`; IPC files `.grant_ledger_read_request`, `.grant_ledger_write_request`, `.grant_ledger_update` in `Documents/exports/`.

**Merge rules:** entries are checked for shape only, so gifts and bonus picks for packs this build does not know (from a newer app version) are kept and still count as "gift claimed"; they just grant nothing until the pack exists. Union of bonus entries; on a conflict the earliest `claimed_at` wins, then the smaller `pack_id`. Godot and Swift implement the same rules and produce identical JSON.

**First-sync gate:** on iOS the gift is offered only after the first native read. If that read reports `kvs_pending` (signed in to iCloud, no iCloud value yet, no iCloud change seen since launch), the offer also waits for the first external iCloud update or 12 s from launch, whichever comes first. Either outcome is saved in `user://grants/state.json`, so only the first launch can wait. If iCloud delivers an earlier claim after the offer was shown, the merge swaps the gift, a short notice explains it, and an open celebration for the old pack is closed.

**Until the iCloud entitlement is added** (expected, not yet verified on device): the iCloud key-value calls should do nothing, so the Keychain copy alone keeps the gift across reinstalls on the same device and a second device can claim again. If `ubiquityIdentityToken` is non-nil without the entitlement, the first launch waits at most 12 s before offering the gift, and never again.

### Enable iCloud key-value storage (after Apple Developer enrollment is approved)

The entitlement was deliberately **not** added yet: without a paid team it can break device signing.

1. developer.apple.com → Certificates, IDs & Profiles → Identifiers → `com.omergruia.chalkin` → enable **iCloud** (key-value storage needs no container) → Save.
2. Xcode → `build-ios/Chalkin.xcodeproj` → target Chalkin → Signing & Capabilities → **+ Capability → iCloud** → tick **Key-value storage** only.
3. Check `build-ios/Chalkin/Chalkin.entitlements` now contains:
   ```xml
   <key>com.apple.developer.ubiquity-kvstore-identifier</key>
   <string>$(TeamIdentifierPrefix)$(CFBundleIdentifier)</string>
   ```
   which resolves to `V8K325A2N2.com.omergruia.chalkin`. Let automatic signing regenerate the provisioning profile.
4. A full Godot re-export (`--export-debug "iOS"`) rewrites the Xcode project: re-check the entitlement afterwards (or add it to the iOS export preset's additional entitlements).
5. **Two-device test** (same Apple ID, iCloud on both, fresh installs):
   1. Device A: open Shop → popup → choose pack X → celebration. Force-quit.
   2. Device B: open Shop shortly after launch. Expected: for up to 12 s after launch the store shows neither popup nor gift card while B waits for iCloud's first sync; once the sync arrives, pack X is owned (Library shows it) and nothing is offered. If iCloud takes longer than 12 s, B may show the offer; when the sync arrives the offer closes (or, if B already claimed pack Y, Y is replaced by X with a short notice and Y's progress is kept).
   3. Offline conflict: put both devices in Airplane Mode, claim X on A, then Y on B; go online and reopen the app on both. Expected: both end with whichever claim was earlier; the other device loses its pack unless it was bought (its painting progress stays).
   4. Delete and reinstall on A: no popup, pack still owned (Keychain), even with iCloud off.
   5. Settings → Reset Progress on A: gift pack still owned, gift not offered again.

### Native archive

`libchalkin_share.a` was rebuilt for device arm64 (min iOS 15.0) with a fourth object, `chalkin_grants.o`, again for the launch offer (below), again for the review fixes, again for the video reply file `.video_ready`, and again on 2026-12-25 for the launch polish: `chalkin_video.h` (1080x1440 film with music), the `canvas_complete` haptic, the display rate request and `.system_state`; on 2026-12-26 for painting reminders, `chalkin_notify.h` and for pack downloads side by side (`.odr_ready.<pack>`, `.odr_progress.<pack>`) ; later that day without the On-Demand Resources code, with mobile data in `.system_state`, for iOS 17; on 2026-12-27 with the Home Screen widget bridge (`chalkin_widget.h` and fifth object `chalkin_widget.o`, SHA-256 `8de339d37b926aa86b883c4b1389612627baeaaa0987883986a3881b6ce9b9fd`). The copy in `build-ios/Chalkin/ios/plugins/chalkin_share/` was updated on 2026-12-27. After each rebuild, copy the archive there again. **Never keep another `libchalkin_share.a` anywhere under `build-ios/`**: the project's library search path is `$(PROJECT_DIR)/**`, so Xcode can silently link the wrong one.

After a full Godot iOS export, re-apply `scripts/patch_ios_orientations.py`, `scripts/patch_ios_downloads.py`, and `scripts/patch_ios_widget.py` (in that order) so orientations, `Unreleased.pck` exclusion, the release gate, the `ChalkinWidget` target, App Group `group.com.omergruia.chalkin` entitlements, and the `chalkin://` URL scheme are restored.

Step-by-step setup and test guide: [AFTER_ENROLLMENT.md](AFTER_ENROLLMENT.md). Rebuild recipe (reproduces the previous archive's objects at identical sizes and symbols):

```bash
SDK=$(xcrun --sdk iphoneos --show-sdk-path); P=client-godot/ios/plugins/chalkin_share
xcrun --sdk iphoneos clang -x objective-c++ -fobjc-arc -arch arm64 -miphoneos-version-min=17.0 -isysroot $SDK -O2 -c $P/chalkin_share.m -o chalkin_share.o
xcrun --sdk iphoneos clang++ -x objective-c++ -fobjc-arc -arch arm64 -miphoneos-version-min=17.0 -isysroot $SDK -O2 -std=c++17 -c $P/chalkin_photo_seg.mm -o chalkin_photo_seg.o
xcrun --sdk iphoneos swiftc -target arm64-apple-ios17.0 -sdk $SDK -parse-as-library -module-name chalkin_storekit -O -emit-object $P/chalkin_storekit.swift -o chalkin_storekit.o
xcrun --sdk iphoneos swiftc -target arm64-apple-ios17.0 -sdk $SDK -parse-as-library -module-name chalkin_grants -O -emit-object $P/chalkin_grants.swift -o chalkin_grants.o
xcrun --sdk iphoneos swiftc -target arm64-apple-ios17.0 -sdk $SDK -parse-as-library -module-name chalkin_widget -O -emit-object $P/chalkin_widget.swift -o chalkin_widget.o
xcrun ar rcs libchalkin_share.a chalkin_share.o chalkin_photo_seg.o chalkin_storekit.o chalkin_grants.o chalkin_widget.o && xcrun ranlib libchalkin_share.a
```

Rebuilding the Swift objects is not byte-identical: only the 16-byte `__LLVM,__swift_modhash` section changes between builds; code (`otool -tV`) and symbols (`nm`) are identical.

---

## 7. Launch Offer: Buy 1 Pack, Get 1 Free

> **Before submission: set `LAUNCH_PROMO_START_UTC`** in `client-godot/autoload/launch_promo.gd` to the release day, e.g. `const LAUNCH_PROMO_START_UTC := "2027-01-15"`. The window is that day 00:00 UTC + 30 days (exclusive). **Empty = off in every exported app, including Debug builds on a device**; it is on only when run from the Godot editor binary (there every purchase counts and "Ends" is 30 days from today). To test on a device, set a real date. An invalid date turns the offer off. Also swap in the listing copy in `docs/APP_STORE_LISTING.md` → "Launch Offer" for the 30 days.

**Credits come from purchases.** Each owned single-pack SKU whose StoreKit `originalPurchaseDate` is inside the window, or up to 48 hours after it (slow payment sheet, Ask to Buy), earns one pick, keyed by that SKU in the ledger's `bonus` map (`GrantLedger.with_bonus`). An unused pick = eligible SKU with no ledger entry. Purchase dates are saved in `user://grants/state.json` (`promo_purchase_dates`, kept by Reset Progress) and StoreKit resends them after a reinstall. Off iOS the purchase time is "now".

- Eligible SKU (`GameState.is_promo_eligible_sku`): a store pack SKU, still owned as a purchase (`owned_packs`), present in this session's latest StoreKit snapshot (so a refund while the app was closed closes the pick), not also a gift/bonus pack, and its date inside the window. Studio Pass and family-shared transactions get no date, so they earn nothing.
- Picks are hidden until the ledger's first native read (`is_grant_ledger_ready`), so a reinstall or a second device never offers a pick that was used already; a pick made on another device arrives through the ledger merge and closes the pick here. If two devices pick different packs for the same purchase, the earliest claim wins and a notice explains it (`bonus_pick_replaced`).
- **Refunds:** a chosen bonus pack is permanent; the ledger entry stays, so buying the same pack again earns nothing.

**Offer shown** (banner, "+1 free" tags, confirm line) only when all hold: monetization on, no Studio Pass, ledger ready, welcome gift claimed, device clock inside the window (advertising stops at the last local midnight before the end, so "Ends <date>" is always a full day), and the next purchase really earns a pack: the pack is unowned, its SKU has no ledger entry, and after buying it at least (waiting picks + 1) unowned packs with art remain (`GameState.promo_sku_earns_bonus`). The banner shows if any pack qualifies; tags go only on qualifying packs.

**Flow:** purchase → celebration with "Choose Your Free Pack" (+ "Later") → PackPicker → `_celebrate_pack_unlock(id, "bonus")`. Closing early leaves "You have 1 free pack to choose" at the top of the store (counts several picks). The pick is derived from saved data, so a scene teardown loses nothing. UI lives in `client-godot/scenes/shop/launch_offer.gd`.

**Late results:** `GameState.store_unlocked_late` fires when ownership arrives without a purchase result: an Ask to Buy approval or a purchase from another device (`Transaction.updates`), or a purchase that finished after the bridge's 180 s timeout (the bridge keeps watching `.iap_purchase_ready` and emits `iap_purchase_late`). Never for the launch snapshot (`"initial": true`), during a restore, or for the purchase in flight; each SKU is celebrated at most once per session. If native is still busy with a timed-out purchase it now answers `BUSY` and Godot shows "The App Store is still finishing your previous purchase…".

**Native payloads:** `.iap_entitlements_update` = `{"skus": [...], "purchases": {sku: unix}, "initial": true?, "revoked": [...]?}`; the restore reply also carries `"purchases"`; `.iap_purchase_ready` = `OK\n<sku>\n<originalPurchaseDate>\n` or `BUSY`.

**Grant ledger retries:** `chalkin_grants.swift` retries a failed reconcile after 30 s at most 3 times per launch, and only for Keychain failures; iCloud-only failures (e.g. no entitlement) wait for the next write or external change.

**Device test (after IAP is live; Sandbox account):**
1. Set `LAUNCH_PROMO_START_UTC` to today or earlier (within 30 days). Claim the welcome gift, open Shop: banner "Launch offer: buy 1 pack, get 1 free · Ends <date>", "+1 free" on unowned packs.
2. Buy a pack → "Choose Your Free Pack" → pick → bonus celebration. Buy another, tap "Later": the store card appears; force-quit and relaunch: the card is still there.
3. Delete and reinstall: the used pick is not offered again; an unused one comes back after the ledger read.
4. Ask to Buy (Sandbox child account): "Purchase pending approval." → approve → celebration with the free pick.
5. Refund a pack in Sandbox: its bonus pack stays; its "+1 free" tag does not come back.
