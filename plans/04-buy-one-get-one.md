# Feature 3: buy 1, get 1 free launch promotion

**Decisions:** every single-pack purchase during the promotion earns one free pack, picked right after buying. Lasts 30 days from release, with a real end date shown. The promo is advertised only after the welcome gift is claimed, but purchases before that still earn their free pack.

## Work
1. One constant, `LAUNCH_PROMO_START_UTC` (`YYYY-MM-DD`), plus a 30-day length. The release date is not known yet, so leave it empty. Empty means **off in release builds** and on in debug builds. Document in `HANDOFF.md` that it must be set before submission. Allow a clock override in tests.
2. **Credits come from purchases, not a counter.** Each owned single-pack SKU whose StoreKit purchase date falls in the promo window earns one bonus, keyed by that SKU in the ledger's `bonus` map. An unused pick is an eligible SKU with no entry. This makes credits survive reinstalls and prevents double use.
3. The native side must therefore send purchase dates with entitlements (`Transaction.originalPurchaseDate`; skip family-shared transactions). Extend the current payloads without breaking the `skus` field. Save eligibility locally so an earned pick survives the promo ending, restarts and being offline. Off iOS, use the current time.
4. Studio Pass purchases earn nothing, and gift or bonus packs never earn another bonus. Use StoreKit's date for eligibility, not the device clock.
5. Refund: if a source SKU is revoked, remove its unused pick or the bonus pack it granted, unless that pack is owned another way.
6. Flow: purchase, celebration, primary button "Choose Your Free Pack", then the picker from feature 2, then `_celebrate_pack_unlock(id, "bonus")`. If closed early, the store shows a slim "You have 1 free pack to choose" card until used. Support several unused picks, and purchases approved later (Ask to Buy).
7. If no unowned packs remain, do not promise a free one. With exactly one unowned pack left, buying it earns nothing, so hide the offer.
8. Advertising: one slim banner above the pack grid, "Launch offer: buy 1 pack, get 1 free", "Ends <date>", plus a small "+1 free" tag on eligible buy buttons or cards, and one line in the purchase confirm dialog. Paper style and muted accent. No blinking, countdown or popup. Hidden for Studio Pass owners, before the gift is claimed, and outside the window.
9. The offer must be described consistently and truthfully everywhere. Add listing copy to `docs/APP_STORE_LISTING.md`.

## Tests
Window edges in UTC, empty date in release and debug, one bonus per SKU, unused pick after promo end, refund before and after picking, gift not claimed, Studio Pass, last packs, several picks, Ask to Buy, reinstall.

## Added after the celebration review
- A purchase can succeed after the bridge's 180s timeout, or after Ask to Buy approval. Ownership then arrives only through `iap_entitlements_updated`, with nothing in flight. Celebrate and offer the free pick from the newly owned SKUs in that update. Exclude restores and the first sync after launch or reinstall, and never celebrate the same unlock twice.
- After that timeout the Swift side may still have `purchaseInFlight == true`, and it silently ignores new requests. Return a clear error instead.
- Do not store the picker in `_iap_modal_layer`; showing a celebration frees that layer.
- `closed` does not fire if the overlay is freed by scene teardown. Save the unused pick before opening the celebration.

## Added after the welcome gift review
- **Refund rule:** the ledger merge never deletes, so removing a bonus entry would bring it back from the Keychain or iCloud. Keep the entry, and count a bonus pack as owned only while its source SKU is owned through StoreKit. That needs a persisted set of purchased SKUs, separate from `owned_packs` (which also holds ad unlocks). Recompute granted ownership whenever entitlements change.
- The entry staying in place also stops the same purchase from earning a second pick after a refund and rebuy.
- After a reinstall or while offline, do not treat "StoreKit has not answered yet" as "refunded". Only a verified revocation, or a complete entitlement list that lacks the SKU, removes a bonus.
