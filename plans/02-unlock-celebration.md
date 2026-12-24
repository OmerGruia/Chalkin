# Feature 1: unlock celebration

**Decision:** every bought, gift and bonus pack reveals its paintings one by one. Studio Pass reveals the 17 pack covers. Restore keeps its toast.

## Work
1. New `client-godot/scenes/shop/unlock_celebration.gd`, a full-screen `CanvasLayer` overlay independent of the shop tree. Generic input: heading, subheading, accent color, a list of `{title, thumb_path}`, primary button text, optional secondary button text. Emits `closed(action: String)` exactly once, with `"primary"`, `"secondary"` or `"dismiss"`.
2. Animation: scrim fades in, the card settles, then thumbnails unlock one at a time (veiled tile, then scale/fade reveal with a soft gold glint), with a "3 of 8" counter. Finish with a restrained burst of paper confetti or paint flecks in the pack accent. Aim for elegant, not casino.
3. Total reveal about 2.5 to 4.5 seconds whatever the count: scale the stagger. Packs have 5 to 13 or so paintings; Studio Pass has 17 covers. The grid must fit phone portrait and iPad, scrolling only if it has to, and keep the tile being revealed visible.
4. First tap finishes the reveal instantly. Buttons appear once the reveal ends. A tap must never both skip and press a button. Reduced motion: everything is shown at once with a simple fade.
5. Sound: the existing wax seal once at the start and a quiet existing chime at the end. No sound per tile. Light haptic per tile, rate-limited.
6. In `main.gd`, add one entry point, `_celebrate_pack_unlock(pack_id, source)`, with source `"purchase"`, `"gift"` or `"bonus"`, plus a Studio Pass variant. Later features call it. Primary button "Start Painting" opens that pack in the Library; secondary is "Keep Browsing".
7. Call it from `_on_ios_iap_purchase_result` in place of the success toasts. **Race:** `Transaction.updates` can apply ownership before the purchase result arrives, making `unlock_*` return false. Celebrate whenever a successful result matches the purchase in flight, not on that return value. Never celebrate twice for one purchase. Keep `_pending_iap_callback` behavior: run it after the celebration closes, and only once.
8. Studio Pass can also be bought outside the shop. Make sure the overlay works from every place that starts a purchase.
9. Missing or not-yet-downloaded art falls back to an accent-colored tile. Load thumbnails without a visible hitch.

## Tests
Entry counts, single `closed` emission, skip, reduced motion, the entitlement-first race, no double celebration, Studio Pass covers, callback runs once.
