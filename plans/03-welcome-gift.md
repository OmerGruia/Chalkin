# Feature 2: free welcome pack

**Decisions:** one pack of choice per Apple ID, enforced by iCloud key-value storage plus a Keychain copy. Popup on the first store visit. If dismissed, a small card stays at the top of the store until claimed.

## Grant ledger (also used by the promo)
New autoload or helper `grant_ledger.gd`, holding:
`{"v":1, "gift":{"pack_id","claimed_at"}, "bonus":{"<source_sku>":{"pack_id","claimed_at"}}}`
- Local copy in `user://`, mirrored to native. Merge rules must be deterministic and give the same result in any order: union of bonus entries; on a conflict the earliest `claimed_at` wins, with `pack_id` as tie-break. Validate pack ids and tolerate corrupt data.
- Granted packs count as owned everywhere `has_store_pack` and `owned_packs` are used, but record them as grants, not purchases. If a merge drops a grant, the pack stops being owned unless it was also purchased. Painting progress is never deleted.
- `apply_storekit_entitlements(..., allow_revoke=true)` must not remove granted packs.
- `reset_all_progress()` must keep the ledger: gift and bonus packs come back, and the gift is not claimable again.

## Native (`client-godot/ios/plugins/chalkin_share/`)
- Follow the existing file-based IPC: atomic writes, a request file, a ready/update file, and polling in `ios_bridge.gd`.
- Store the ledger JSON in the Keychain (generic password, `kSecAttrAccessibleAfterFirstUnlock`, not device-synced) and in `NSUbiquitousKeyValueStore`. Read both at launch, listen for `didChangeExternallyNotification`, and send every change to Godot for merging. Never overwrite a remote ledger without merging it first.
- Without the iCloud entitlement or with iCloud off, everything still works from the Keychain with no crash or error shown.
- Rebuild `libchalkin_share.a` for device arm64 the way the current one was built (inspect the archive and git history; keep min iOS 15.0 and all existing exported symbols). If it cannot be rebuilt and verified, say so plainly. Never commit an archive that does not match the source.
- Do **not** add the iCloud entitlement to signing: Apple Developer enrollment is still pending and it could break current device builds. Document the exact steps in `HANDOFF.md`: enable iCloud key-value storage, the `com.apple.developer.ubiquity-kvstore-identifier` value, and a two-device test.

## UI
1. First store visit: popup "Welcome to Chalkin", "A gift for you: choose any painting pack, free." Buttons "Choose My Free Pack" and "Later". Shown automatically once only.
2. Until claimed: a slim gift card at the top of the store, "Your free pack is waiting", with "Choose".
3. New reusable `client-godot/scenes/shop/pack_picker.gd`: heading, a scrollable list of packs not yet owned (cover, title, painting count), a preview, and a confirm step ("Unlock <pack> for free?"). Dismissing it loses nothing. It emits the chosen pack id once.
4. Claim: check eligibility again, write the ledger, grant the pack, then call `_celebrate_pack_unlock(pack_id, "gift")`.
5. Not offered to Studio Pass owners or people who already own all packs. On iOS, wait for the first native ledger read (with a short timeout) before offering, so a reinstall does not flash the offer.
6. Update `docs/privacy.html` and `PrivacyInfo.xcprivacy` only if the new storage makes them inaccurate; report what you decided.

## Tests
Merge order-independence and conflicts, corrupt data, one claim only, reset, revoke, reinstall (native copy present, local copy missing), popup shown once, card until claimed, Studio Pass, late cloud update.
