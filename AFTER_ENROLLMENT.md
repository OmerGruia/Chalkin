# Chalkin: setup and test guide

Do part A now. Parts B to E need your Apple Developer enrollment to be active.

## A. Test purchases now, without enrollment

Xcode can fake the App Store using the project's own price list. No real money is involved.

1. In `client-godot/autoload/launch_promo.gd`, set `LAUNCH_PROMO_START_UTC` to today, for example `"2026-12-24"`. Without a date the promo stays hidden on a device.
2. From the repo root, update the game data:
   ```bash
   scripts/export_ios_data.sh
   ```
3. Open `build-ios/Chalkin.xcodeproj` in Xcode.
4. **Product > Scheme > Edit Scheme > Run > Options > StoreKit Configuration**: choose `Chalkin.storekit`.
5. Connect your iPhone or iPad, select it at the top, and press **Run**. Start the app from Xcode every time, or the fake store is not used.
6. Check the following:

| Do this | You should see |
|---|---|
| Open the Shop for the first time | "Welcome to Chalkin" popup |
| Tap Later | Gift card at the top of the Shop |
| Choose a pack | Paintings unlock one by one |
| Look at the Shop again | "Buy 1 pack, get 1 free" banner and "+1 free" tags |
| Buy a pack | Celebration, then "Choose Your Free Pack" |
| Buy another and tap Later | "You have 1 free pack to choose" card, still there after a restart |
| Settings > Reset Progress | All packs still owned, no second gift |
| Delete the app and run it again | Gift pack still owned, no second gift |
| Switch tabs, open packs and paintings, go back | No sound |

To undo test purchases: **Debug > StoreKit > Manage Transactions** in Xcode while the app runs. You can also approve Ask to Buy and refund there.

The welcome gift can only be claimed once per device, even after deleting the app. To see the popup again, use another device.

**When finished:** set StoreKit Configuration back to **None**, and change the promo date to your release day before submitting (part E).

## B. Turn on iCloud (one gift per Apple ID)

1. developer.apple.com > Account > **Certificates, IDs & Profiles > Identifiers** > `com.omergruia.chalkin`. Tick **iCloud** and save.
2. Xcode > target **Chalkin > Signing & Capabilities**. Check that Team is your paid team.
3. **+ Capability > iCloud**, and tick only **Key-value storage**.
4. Open `build-ios/Chalkin/Chalkin.entitlements` and check that it contains `com.apple.developer.ubiquity-kvstore-identifier`.
5. Build to your device. If the team ID is no longer `V8K325A2N2`, tell the agent, because the Keychain and iCloud records belong to the team.

A full Godot re-export can remove this setting, so check step 4 again after one.

## C. Set up the store

1. App Store Connect > **Business**: accept the **Paid Applications Agreement** and fill in tax and banking.
2. Create the app with bundle ID `com.omergruia.chalkin`, then every in-app purchase listed in `docs/APP_STORE_LISTING.md`. The IDs must match exactly.
3. **Users and Access > Sandbox**: create a test account.
4. On the device: **Settings > Developer > Sandbox Apple Account**, and sign in with it.
5. In Xcode, make sure StoreKit Configuration is **None**, then Archive. Run `scripts/check_archive.sh` (it checks that no unreleased album is inside), and upload to **TestFlight** only if it reports no problem. TestFlight purchases are free.

Repeat the checklist from part A using the TestFlight app. Also test **Restore** and opening a pack that has to download.

## D. Two-device gift test

Use two devices on the same Apple ID with iCloud on. They must not have had Chalkin on them before, because an earlier claim stays in the Keychain.

1. Device A: open the Shop, claim a gift, then wait a minute.
2. Device B: install, wait about 15 seconds after opening, then open the Shop. The same pack should be owned, with no gift offer.
3. Buy a pack on A and pick its free pack. On B, that free pack should appear and not be offered again.

If B offers a gift, iCloud was slow. Close and reopen the app. The earlier claim should win, with a short notice.

## E. Just before submitting

- [ ] `LAUNCH_PROMO_START_UTC` is the release day, and the game data is exported again (part A, step 2). The 30 days start on that date, so choose manual release and allow time for review.
- [ ] StoreKit Configuration is **None**.
- [ ] Promo text and review note from `docs/APP_STORE_LISTING.md` are added.
- [ ] iCloud is still in the entitlements file (part B, step 4).
- [ ] Every step of `docs/RELEASE_CHECKLIST.md` is done; it is mandatory for the first release too.
- [ ] A new Release archive passes `scripts/check_archive.sh` and is uploaded.
