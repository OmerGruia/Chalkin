# Chalkin — Agent Handoff

**Updated:** 2026-12-22  
**Branch / HEAD:** `main` @ `5275c0d` (clean, pushed to `origin/main`)  
**Bundle ID:** `com.omergruia.chalkin` · Version `1.0.0` (build `1`) · Team `V8K325A2N2`  
**Target Devices:**
- `Omer’s iPad` (iPad Air 11-inch M3): `00008122-001270D9226B801C` — **latest build `5275c0d` (`Debug`) installed & launched**
- `Omer’s iPhone` (iPhone 14 Pro): `00008120-000A6D3E1182201E`

---

## 1. Current State

- **App Store / Release readiness:** Codebase is feature-complete for v1.0.0 and **405/405** Godot headless tests pass (`5275c0d`).
- **Blocker for live IAP testing & release:** Apple Developer Program enrollment has **not** been submitted/approved yet, so App Store Connect IAP items are not Ready to Submit and the Paid Applications Agreement is not active. As a result, `Product.products(for:)` returns `[]` from Apple's servers and the app displays `"Product not available in the App Store."` when attempting to buy on device.
- **Pricing updated:** **Chalkin Studio Pass** (`com.omergruia.chalkin.studio_pass`) is **`$9.99`**, and all 11 store packs (`pack_*`) are **`$0.99` each** (`$10.89` total pack value; `Best Value` badge until total value reaches `1.5×` as new packs are added).
  - Updated in:
    - [client-godot/autoload/game_state.gd](client-godot/autoload/game_state.gd) (`STUDIO_PASS_PRICE_USD := "$9.99"`, all packs `"$0.99"`)
    - [client-godot/ios/Chalkin.storekit](client-godot/ios/Chalkin.storekit) (`"displayPrice" : "9.99"` / `"0.99"`)
    - [client-godot/tests/run_headless_tests.gd](client-godot/tests/run_headless_tests.gd) (fallback test + multiplier `>= 1.0`)
    - [docs/APP_STORE_LISTING.md](docs/APP_STORE_LISTING.md), [docs/GAME_OVERVIEW.md](docs/GAME_OVERVIEW.md), [marketing/build_appstore_screenshots_iphone.py](marketing/build_appstore_screenshots_iphone.py)
  - **Note:** Legacy `client-godot/scenes/store/store_view.gd` and `client-godot/ios_plugins/chalkin_ios/Chalkin.storekit` still list `$4.99` for legacy `paid_lantern_archipelago` — intentionally untouched.
  - **Screenshots:** `marketing/raw_screenshots_iphone/IMG_2322.PNG`, `marketing/appstore_screenshots_iphone/appstore_iphone_04_studio_pass.png`, and `marketing/raw_screenshots/07_shop.png` refreshed to `$9.99` Studio Pass / `$0.99` packs / `Best Value` badge.
  - **Pre-launch checks verified:** Support & Privacy URLs return HTTP `200`, `PrivacyInfo.xcprivacy` bundled, `icon.png` is `1024×1024` RGB (no alpha), `ITSAppUsesNonExemptEncryption = false`, and `Release` build passed `-validate-for-store`.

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

## 3. StoreKit 2 & ODR Architecture / Known Caveats

- **Native plugin:** `client-godot/ios/plugins/chalkin_share/` (`chalkin_storekit.swift`, `chalkin_share.m`, `chalkin_photo_seg.mm`, compiled into `libchalkin_share.a`). Copy at `build-ios/Chalkin/ios/plugins/chalkin_share/libchalkin_share.a` matches SHA-256 of the source archive.
- **IPC:** File-based under `user://exports/` (`Documents/exports/`), watched by `DISPATCH_VNODE_WRITE` in `chalkin_share.m` and polled in `client-godot/autoload/ios_bridge.gd`.
- **All 12 Non-Consumable SKUs match** between `game_state.gd` and `client-godot/ios/Chalkin.storekit`:
  - `com.omergruia.chalkin.studio_pass` (`$9.99`, Family Sharing ON)
  - 11 store packs (`pack_*`, 121 paintings total): 11 × `$0.99` = `$10.89`
- **Known caveats to keep in mind:**
  1. **`Chalkin.xcscheme` has no `.storekit` file attached.** `devicectl` installs always hit real Apple Sandbox servers. For offline/local StoreKit UI testing without App Store Connect, attach `client-godot/ios/Chalkin.storekit` to `Run → Options → StoreKit Configuration` and launch via Xcode (do not leave it attached for Archive/TestFlight).
  2. **Restore early-return (`0a64612`):** `chalkin_storekit.swift:restore()` checks `Transaction.currentEntitlements` first and returns immediately without calling `AppStore.sync()` if any local entitlement exists. This avoids repeated password prompts, but if a user already owns Pack A locally and buys Pack B on another device, tapping Restore won't force a sync until `Transaction.updates` delivers it.
  3. **Product fetch errors:** `ios_bridge.gd` silently ignores the `error` field from `.iap_products_ready` and falls back to hardcoded USD strings; products are only fetched once at launch (`GameState._ready()`).
  4. **ODR in `devicectl` builds:** `AssetPackManifestTemplate.plist` points to `http://127.0.0.1/Users/omergruia/.../OnDemandResources/...`, which iOS can only reach when launched from Xcode or hosted via TestFlight/App Store.
  5. **`Release-iphoneos/Chalkin.app`:** Passed `-validate-for-store` on `4c3c57a`; re-archive fresh after any new commit before TestFlight upload.

---

## 4. Key Commands

```bash
# 1. Run Godot headless test suite (last run: 405 passed, 0 failed)
/opt/homebrew/bin/godot --headless --path client-godot --script res://tests/run_headless_tests.gd

# 2. Re-export ONLY Chalkin.pck (preserves custom Xcode ODR/orientation patches!)
/opt/homebrew/bin/godot --headless --path client-godot --export-pack "iOS" ../build-ios/Chalkin.pck

# 3. Rebuild Debug for Omer’s iPad
xcodebuild -project build-ios/Chalkin.xcodeproj -scheme Chalkin -configuration Debug \
  -destination 'id=00008122-001270D9226B801C' -derivedDataPath build-ios/DerivedData \
  -allowProvisioningUpdates build

# 4. Install & launch on Omer’s iPad
xcrun devicectl device install app --device 00008122-001270D9226B801C \
  build-ios/DerivedData/Build/Products/Debug-iphoneos/Chalkin.app
xcrun devicectl device process launch --device 00008122-001270D9226B801C com.omergruia.chalkin
```

> **Warning:** Avoid running `--export-debug "iOS"` blindly — it can overwrite custom edits in `build-ios/Chalkin.xcodeproj` (such as `ODR.xcassets`, `Chalkin.storekit` ref, and orientation patches). Use `--export-pack` for GDScript/asset updates; only re-run full project export when plugin/plist config changes, then re-apply `scripts/patch_ios_orientations.py` and verify `project.pbxproj`.

---

## 5. Next Steps (Once Apple Developer Enrollment Is Approved)

1. Activate the **Paid Applications Agreement** (tax & banking) in App Store Connect → **Business**.
2. Create all **12 Non-Consumable IAPs** under `com.omergruia.chalkin` using the exact IDs and prices in [docs/APP_STORE_LISTING.md](docs/APP_STORE_LISTING.md) (`studio_pass` = **`$9.99`**, Family Sharing ON), complete localization + review screenshots so all reach **Ready to Submit**.
3. Do a clean **Release** Archive (`xcodebuild` / Xcode Organizer) and upload to **TestFlight**.
4. Test **1 purchase + 1 restore + 1 ODR pack download** end-to-end on TestFlight (with a Sandbox account if needed).
5. Optionally refresh the older Dec 19 iPad App Store slides in `marketing/appstore_screenshots/` (`07_shop.png` is already captured at `$9.99` and ready for IAP review).
6. Submit app + all 12 IAPs together for App Review.
