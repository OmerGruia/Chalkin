# Playtest features

Written 25 December 2026 against `main` @ `6261bede`. Source: owner's notes from watching a playtest.
Follow [00-shared-rules.md](00-shared-rules.md). Boss art prompts: [06-boss-art-prompts.md](06-boss-art-prompts.md).

> **Status (25 December 2026):** steps 1 to 4 are built, and so is the app side of step 5 (tall view, mini-map, wide cards, frame and video).
> All 36 bosses are built (500-1,000 parts each). Next: the owner's playtest on iPhone and iPad (step 6). The trial boss art (Hollow Creek) passed the builder check:
> 855 parts and 32 colors with `min_region_area=450`, `min_inscribed_radius=8`, `max_regions=1000`, `target_colors=32`.
> Next: step 5. **Only a person can check:** the four sounds and the seal's sound and haptics on a real iPhone.

## Decisions (owner, 25 December 2026)

| Topic | Decision |
|---|---|
| Release | All six features ship in 1.0 |
| Weekly album | One app update a week, each with a new album and its own $0.99 product |
| Boss rollout | One trial boss first, then all 36 paid packs. Free packs have none |
| Boss access | Open from the start for pack owners |
| Launch gate | 1.0 waits for all 36 bosses and for 4 finished weekly albums |
| Boss name in the app | "Grand Canvas". Code and files say `boss` |
| Store text | "New albums added regularly", never "weekly" |
| Reset Progress | Removes bought sounds |
| Seal skip | A second tap, on the button or the picture, skips to the end |
| Boss counts | Required for "8 of 8 Done" and for the pack's gold frame |
| Boss on iPhone | Picture fills the height, pan sideways, draggable mini-map |
| Boss reward | 150 coins |
| Sounds | 4 new ones, 500 coins each, free preview |
| Wax seal | One tap, then a sequence of about 2 seconds |
| Pack border | The same ornate gold frame on every finished pack, free packs included |
| Studio Pass | Stays $9.99 and includes every future album and boss |
| Art | Agent writes prompts, owner supplies raw art |

## Order

| Step | Work | Size | Waits for |
|---|---|---|---|
| 1 | Color on re-entry | S | - |
| 2 | Finished pack border | S | - |
| 3 | Wax seal | M | - |
| 4 | Coloring sounds | M | - |
| 5 | Landscape and boss support, with one trial boss | L | Trial art |
| 6 | **Gate:** owner playtests the trial boss on iPhone and iPad | - | Step 5 |
| 7 | The other 35 bosses | L | Gate (art can start now) |
| 8 | Weekly album tooling and "New" badge | M | - |

Steps 1 to 4 and 8 do not depend on the boss. The other 35 artworks can be made now: the trial art passed the
builder check, so size, detail and style are settled. The gate decides only how the canvas behaves.

---

## 1. Color on re-entry (S)

**Cause:** `_load_canvas_bundle` in `canvas_controller.gd` always sets `_active_palette_idx` to the first palette
entry. If that color is already finished, no shape is highlighted.

- After the saved state loads, select the first color in rail order that is unlocked and still has unfilled shapes.
- Scroll the palette to it, without animation.
- Leave first-painting guidance, free tray mode, party mode and finished paintings as they are.

**Done when:** tests cover nothing filled, first color finished, only the last color left, and all finished.

## 2. Finished pack border (S)

**Before:** `_make_library_package_card` in `main.gd` showed only "7 / 7 painted".

- New `client-godot/ui/pack_frame.gd`: gold border, corner ornaments and a small wax seal. Use the gold in
  `DifficultyTier.FRAMES`, so it matches gold-framed paintings.
- It frames the Library pack card. The opened pack has no frame.
- The first time the player returns after finishing the pack, the frame fades in with one gold glint, like
  `play_framed_moment`. Save that it played so it never repeats. Gentle Motion shows the frame at once.
- Finished means every painting in the pack is complete, boss included. A pack that is not downloaded is never
  shown as finished by mistake.

**Done when:** tests cover one short, exactly complete, and the glint playing once. Check day, night, iPhone and iPad.

## 3. Wax seal (M)

**Now:** `wax_seal.gd` drops a 76 pt (iPhone) or 104 pt (iPad) seal in 0.16 s and settles in 0.18 s.

| Time | What happens | Sound and haptic |
|---|---|---|
| 0.00-0.75 s | Red wax pours into a pool | Soft pour, light haptics |
| 0.62-0.98 s | A brass stamp comes in, hangs and rises a little | - |
| 0.98-1.12 s | It slams down. The picture dips and wax bulges at the rim | Deep thud, heavy haptic |
| 1.12-1.45 s | It holds still | - |
| 1.45-1.62 s | The stamp lifts off the camellia | - |
| 1.62-2.45 s | Light crosses the wax, gold ring and dust spread, the finish buttons appear | Chime, success haptic |

- The seal is larger: 104 pt on iPhone and 140 pt on iPad (was 76 and 104).
- `wax_seal.gdshader` gains `pour` (0 to 1) and `sheen`. The stamp is a new small asset or drawn in code.
- New sounds come from `scripts/build_sounds.py`, tuned to D major pentatonic like the rest.
- Later, with step 5: bosses use the same sequence with a gold seal.
- Gentle Motion: the seal fades in with one haptic. Muted: haptics only.

**Done when:** tests cover stamp, skip, leaving early, Gentle Motion and replay, and the owner has felt it on an iPhone.

## 4. Coloring sounds (M)

**Now:** `AudioManager.NOTE_PATHS` holds 8 notes plus `note_dab.wav`. Coins only buy hints.

- Four sets, same 8 pitches, so finish music and chords still fit: **Kalimba, Music Box, Soft Piano, Rain Drops**.
  Each is 8 notes plus a dab, rendered by `scripts/build_sounds.py`.
- `GameState`: `SOUND_PACKS`, `owned_sounds`, `active_sound`, `buy_sound(id)`, `set_active_sound(id)`. Saved with
  settings. An unknown id falls back to Classic.
- `AudioManager` loads the notes of the active set and swaps them when it changes.
- Shop: "Coloring Sounds" section below hints. Each card has a preview (5 rising notes), the price, then "Use" and
  "In use". Too few coins shows how many are missing. Classic is always listed as owned.
- Buying switches to the new sound at once. Preview says so if the game is muted.
- Coin pill text changes from "Coins buy hints" to "Coins buy hints and sounds".
- Reset Progress removes bought sounds, because it also resets coins.

**Coins:** a free player can earn 1,085 in total (20 at the start, 1,065 from 27 free paintings), so two sounds and
a few hints. Today's paid paintings add 11,185 and 36 bosses add 5,400.

**Done when:** tests cover buying, too few coins, buying twice, saving, unknown ids and reset. The owner approves all
four sounds on a phone speaker.

## 5. Boss paintings (L)

**Format:** 2560x1440, 500-1000 parts, target about 800, up to 32 colors. `meta.json` gets `"is_boss": true`.
Raw art goes in `pipeline-python/raw_art/<pack_id>/<pack_id>_boss.png`.

### Pipeline
- `pipeline-python/scripts/build_bosses.py [--check] <pack_id>` builds a boss for any paid pack, adds it to the pack
  and updates the Shop count. Settings that worked on the trial: 32 colors, `min_region_area=450`, radius 8.
- The build fails if a boss is outside 500-1000 parts or not 16:9.

### Canvas
- **iPad** is landscape only: fit the whole picture.
- **iPhone** is portrait only: fill the height between the top bar and the palette. The picture is then about 2.5
  screens wide.
- New `scenes/canvas/boss_minimap.gd`, iPhone only: a slim strip above the palette showing the picture, a window for
  the current view, and dots for unfilled shapes of the selected color. Drag or tap to jump. At least 44 pt to touch.
- At the fitted zoom a drag from an open shape of the chosen color paints; from anywhere else it pans. Painting by dragging must not pan. Keep today's gesture rules: check one-finger drag on filled and empty areas.
- `MAX_ZOOM` is an absolute 3.0 chosen for 1200x1600. Check it against the smallest boss shape.
- **Save size:** `MAX_SAVE_BYTES` is 64,000. A boss with 1,000 filled parts uses about 55,000 before any history, so
  replay and video would lose most of their history. Raise it for bosses and store history more compactly.
- Finishing on iPhone first eases out to show the whole picture, then reveals it. The seal lands on that view.

### Landscape everywhere else
Every place that assumes 3:4: painting card, Library "Continue" card, Shop covers, pack preview, My Studio wall
and lightbox, framed export (`2048x2731`), video (`1080` wide), thumbnail build and unlock celebration. Bosses need a
landscape frame and export. They get a wide card across the full row, last in the pack, with a "Grand Canvas" label.

### Packs
- Add 1 to `expected_count` and to the painting count in every paid pack's subtitle, StoreKit text, store listing and
  tests. Total becomes 343 paintings: 316 paid and 27 free.
- `get_canvas_completion_reward` returns 150 for bosses.
- Rebuild the downloads with `scripts/build_downloads.py` and record the size change.

**Gate, on the owner's iPhone 14 Pro and iPad:**
1. A new player understands how to move around without being told.
2. Smallest shapes can be tapped after one double-tap zoom.
3. Panning and filling stay smooth, and memory stays safe.
4. Total painting time feels like a big project, not a chore.
5. Closing at 50% and reopening keeps every fill. Replay and video are complete.

## 6. Weekly albums (M, then weekly work)

### Code
- `client-godot/assets/albums.json` lists released albums, `albums_unreleased.json` the others; `ui/album_catalog.gd` reads both. The newest is first in the Shop,
  with a "New this week" badge for 7 days, then "New" up to 28 days. Launch packs have no badge.
- Unreleased albums are only in installs made with Xcode's Run, and there Unlock is free. They live in
  `build-ios/Unreleased.pck` and `ODRUnreleased.xcassets`, which an archive (App Store, TestFlight) leaves out.
- `scripts/new_album.py <id>` builds paintings and Grand Canvas from `pipeline-python/albums/<id>.json` and the raw art.
  Then run `scripts/build_downloads.py` and `scripts/export_ios_data.sh` (also after a release).
- `scripts/new_album.py <id> --release YYYY-MM-DD` sets the date, adds the StoreKit product and listing row, updates the
  counts and raises the version. It stops without writing anything if something is missing.
- Test group `new_albums`; the StoreKit test checks that every released album has its product.

### Each week
1. Agent sends 5-8 painting prompts and 1 boss prompt.
2. Owner supplies raw art. Agent builds and checks it.
3. Owner creates the $0.99 product in App Store Connect and submits it with the update.
4. Submit a week ahead and schedule the release date.

**Player side:** only players who update the app see the new album.

---

## Risks

| Risk | Effect | Answer |
|---|---|---|
| 36 bosses before 1.0 | Art decides the launch date | Accepted by the owner |
| 6-9 new artworks every week | One missed week breaks the promise | Have 4 albums ready before launch. Never promise "weekly" in store text |
| App Review delay or rejection | Album is late | Submit a week ahead |
| App and download size grow every week | Slower updates | Record size with each release |
| Studio Pass is permanent at $9.99 | Biggest fans pay once while content keeps growing | Accepted by the owner. Review the price for new buyers after 3 months |

---

## 7. Launch decisions (owner, 2026-12-25)

| Topic | Decision |
|---|---|
| Apple Developer account | Applied, waiting for approval |
| Launch date | None: when it is ready |
| Album order | Pocket Dragons, Dinosaur Valley, Lantern Night Market, Sweetheart Lane |
| First album | Submitted as an update as soon as 1.0 is approved |
| More albums | Made after launch |
| Buy 1, get 1 free | On from launch day, for 30 days: set `LAUNCH_PROMO_START_UTC` when the day is known |
| TestFlight | Friends and family, 5 to 15 people, about a week |
| Screenshots | A Grand Canvas slide second on iPhone and iPad; fix old numbers. Agent proposes three, owner picks |
| Playtest of the new features | Done on iPhone and iPad (2026-12-26). Left for TestFlight: real purchase, restore, pack download from Apple |
