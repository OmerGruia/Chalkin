# Launch polish plan

Written 24 December 2026 against `main` @ `dbf023d`.

**Sources:** three audits that rendered the real game frame by frame on a Mac (iPhone, small iPhone and iPad sizes, day and night), plus a 2-minute performance recording on the owner's iPhone 14 Pro.
IDs starting `C` (canvas), `H` (home, shop) and `A` (audio, app) come from the audits, `F` is frame rate, `L` is store listing.

**Size:** S = small and contained, M = several places or a new asset, L = a feature of its own. **Impact** is 1 to 5 for the player.
**◆ D#** = depends on a decision in the table below. The owner answered the main ones on 24 December 2026; the rest use the recommendation until the owner says otherwise.

> **Status (25 December 2026):** phases 1 to 6 are built, 1.0 and 1.1 lists alike. Phase 7 is left for a person.
> **Changes from the plan:** fill droplets are 3.5-6.5 pt; a reopened finished painting keeps its menu button; card art
> is 480 px, not 560 (+10 MB); the first painting is "First Bloom", 58 shapes and 8 colours, a close-up made by
> `pipeline-python/scripts/build_first_painting.py`; iPad windows that are narrow or upright get their own layout.
> **Only a person can check:** haptics and music level on a phone speaker (A-26), 120 Hz (F-2, F-6), line edges at full
> zoom (C-37), the shared video on a real device, purchases, iPadOS 27 windows (A-21).
> **Still needed:** the App Store number in `ios_bridge.gd` (`APP_STORE_ID`, A-17) and the real release day in
> `LAUNCH_PROMO_START_UTC`. Store screenshots were retaken on 25 December 2026. A full Xcode export was compared with
> `build-ios/` the same day: launch image, icons and plugin are identical, so the customised project stays.

## Contents

1. [Decisions](#1-decisions)
2. [Order of work](#2-order-of-work)
3. [Phase 1: broken things](#phase-1-broken-things)
4. [Phase 2: smoothness](#phase-2-smoothness)
5. [Phase 3: painting and the finish](#phase-3-painting-and-the-finish)
6. [Phase 4: sound and haptics](#phase-4-sound-and-haptics)
7. [Phase 5: Home, Shop, My Studio, Create, Settings](#phase-5-home-shop-my-studio-create-settings)
8. [Phase 6: loading, first run, app level](#phase-6-loading-first-run-app-level)
9. [Phase 7: device check and release](#phase-7-device-check-and-release)
10. [After launch](#after-launch)
11. [Do not touch](#do-not-touch)
12. [Not checked](#not-checked)

---

## 1. Decisions

| # | Question | Recommended | Owner's answer |
|---|---|---|---|
| D1 | How much ships in 1.0? | Phases 1 to 4 plus all P1 items; the rest in 1.1 | **Core first. The release date can move** (see the 1.0 and 1.1 split) |
| D2 | After the last tap: straight into the finished art, or replay the painting first? | Straight into the art; replay stays on its button | **Keep the replay**, with a soft fade instead of the wipe |
| D3 | Reopening a finished painting | Shows the finished art with Save, Video, Compare, Replay | Not asked; using the recommendation |
| D4 | Colour of the shapes you can paint now (blue-grey today) | Tinted with the selected colour | **The selected colour** |
| D5 | Wax seal | Big seal dropped onto the picture's corner; left out of saved pictures | **Big seal on the picture, in the app only** |
| D6 | "+1 Stamp" reward | Remove it; stamps buy nothing a player can see | **Remove** |
| D7 | Finish card (seven buttons) | One big Next, then four icons: Save, Video, Compare, Replay | Not asked; using the recommendation |
| D8 | Where the free pack is offered | On Home after the first finished painting | **Shop only, with a dot on the tab** |
| D9 | First painting | A new short one: 40 to 60 shapes, 6 to 8 colours | **A new short one** |
| D10 | Tab bar | Text labels and clearer icons (bag for Shop, frame for My Studio) | **Labels and new icons** |
| D11 | Shop order | Pass, hints, then packs two per row; owned packs last | **Hints up, two columns** |
| D12 | My Studio | Two-column wall of framed paintings | **Gallery wall in 1.0** |
| D13 | "Chalkin" on shared work | End card on videos; small optional mark on saved pictures | **Videos and pictures** |
| D14 | Night Mode and Gentle Motion follow the iPhone's settings by default | Yes | Not asked; using the recommendation |
| D15 | Separate "Music" and "Sound Effects" switches | Yes | Not asked; using the recommendation |
| D16 | "More →" spends a hint | Show the cost clearly; free for the last 5 shapes | Not asked; using the recommendation |
| D17 | Tab bar inside a pack | Keep it visible | Not asked; using the recommendation |
| D18 | Quiet shimmer at 25, 50 and 75% | Yes, no popup | Not asked; using the recommendation |
| D19 | One word for each thing | "Packs" and "Finished"; "Framed" only for the frame reward | Not asked; using the recommendation |
| D20 | Library filters (Hide ✓ and ★ Framed) | One control: All, Unfinished, Framed | Not asked; using the recommendation |
| D21 | Moving background and time-of-day greeting (built, but hidden or barely visible) | Show the greeting; keep a few faint motes; delete the leaf overlay | Not asked; using the recommendation |
| D22 | Settings icon (a person today) | Gear | Not asked; using the recommendation |
| D23 | Should Next be silent, like other navigation? | Yes | Not asked; using the recommendation |

---

## 2. Order of work

### What ships in 1.0 and what waits

**1.0:** all of phases 1 to 4 and 7, plus from phases 5 and 6:
- Library: H-22, H-23, H-24, H-25, H-26, H-27, H-52, HOME-9
- Shop: H-17, H-31, H-32, H-33, H-34, H-35
- My Studio, Create, Settings: H-36, H-38, H-39, H-41, H-43, H-45, H-46, A-38
- Loading, first run, app: A-5, A-10 to A-21, A-33 to A-35, L-1, L-2, and the video end card from A-40

**1.1:** H-11, H-12, H-14, H-15, H-28, H-29, H-30, H-40, H-42, H-49, H-51, H-53 to H-58, A-43, A-44, and the rest of A-40 (bigger, smoother video with music).

If the date gets tight, cut from phase 3 first: C-31, C-34, C-35, C-39.

### Phases

| Phase | What | Why here |
|---|---|---|
| 1 | Broken things | New players miss the tutorial; several screens look faulty |
| 2 | Smoothness and shared motion helpers | Later phases reuse the modal, press and toast helpers |
| 3 | Painting and the finish | Where players spend their time, and the main payoff |
| 4 | Sound and haptics | Timing depends on the phase 3 finish sequence |
| 5 | Home, Shop, My Studio, Create, Settings | Mostly independent items |
| 6 | Loading, first run, app level | Includes the one native plugin rebuild |
| 7 | Device check and release | Everything above needs a real phone and iPad |

Rules for all of it: [00-shared-rules.md](00-shared-rules.md) still applies. New UI goes in its own script with thin hooks in `main.gd`. Every animation needs a Gentle Motion version (a fade of 120 ms or less). Each phase ends with the headless tests, a frame-by-frame capture of what changed, and a fresh `.pck`.

**Another session is changing the same files.** Pull `main` before each phase.

**Already done on `main` during the audit, so not listed below:** iPhone-style glide, one-pixel scrolling, lists opening at the top after a mode or category change (H-19), bounce (H-21), smaller card-building stalls, two-column packs in the Library.

---

## Phase 1: broken things

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **A-1** | **New players never get the guided first painting.** The splash holds a lock, and the request to open the painting is dropped without a warning. They land on the Library with no guidance. Tests miss it because they skip the splash | Go from the splash straight to the painting, so Home never flashes. Set `ftue_seen` only once the canvas has loaded. `transition_to_scene` queues a request instead of dropping it. Add a check that runs with the splash on | S | 5 |
| **C-1** | The last tap wipes the coloured picture to blank line art in one frame; the last shape never blooms | See [the new finish](#the-new-finish) ◆ D2 | M | 5 |
| **C-2** | Fill sparkles and confetti are hard square pixels | Soft round droplets, 6 per fill, 2 to 4.5 pt, shrinking to nothing. Confetti gets 3 petal and paint-fleck shapes with spin and drag | S | 5 |
| **C-3** | After stamping, the card flickers about 40 pt too tall and the picture stays 25 pt too high until the next button press | Refit once, after the card height settles. Tween the height over 240 ms | S | 4 |
| **C-4** | A finished painting reopens as flat colours with a dead palette. Save, Video and Compare are gone | Flat for 0.4 s, reveal the art over 0.8 s, then the finish card. No coins or confetti again ◆ D3 | M | 5 |
| **C-5** | Gentle Motion: the finished art appears with a grey hatched hole where the last shape was | Commit the last fill and clear the selection before the reveal | S | 3 |
| **C-6** | A wrong tap scrolls your own colour off the palette | If the right swatch is visible, just nudge it. Otherwise peek for 0.7 s and scroll back. Cancel if the player touches the palette | S | 4 |
| **H-1** | Finished cards flash dark brown whenever a grid fades | Paper background on the card; draw the dark mat only as a border | S | 5 |
| **H-2** | Painting names are missing in every pack preview (the label is 1 px high) | One line with ellipsis, 12 to 13 pt, 18 pt minimum height | S | 5 |
| **H-3** | Toasts appear underneath open windows, so purchase errors can go unseen | Give toasts their own layer above everything | S | 5 |
| **H-7** | Celebration buttons fade in beige, then snap to blue | Block taps with `mouse_filter` instead of `disabled` | S | 4 |
| **H-20** | Back from a pack returns to the top of the list, and to the Library even if you came from the Shop | Remember scroll per view; return where the player came from | S | 5 |
| **H-37** | With an empty My Studio, a used free photo and no Pass, a long badge pushes the page off screen. The Create card also fires on touch-down, so a scroll can open it | One short badge text that never widens the page. Fire on release through TapGuard | S | 4 |
| **A-22** | The Video button looks finished while encoding continues, and most failures say nothing | "Making video…" until native replies; "Couldn't make the video. Try again." on failure. Plugin | M | 3 |

---

## Phase 2: smoothness

### Frame rate: what the iPhone 14 Pro showed

The phone is not the limit, and neither is the test build: Debug and Release use the same optimised engine, and 120 Hz is enabled.

| Measured on the phone | Value |
|---|---|
| Longest stretch on the card screens | locked at 60 fps for about 16 s, though the screen can do 120 |
| Another stretch | about 80 fps, frames alternating between 8.3 and 16.7 ms. This uneven rhythm reads as stutter |
| Short stretches | a full 120 fps |
| Graphics time per frame | 6 to 7 ms. At 120 fps the whole frame has 8.3 ms |
| Render passes per frame on card screens | 13 to 17; about 1 when no cards are showing |

| ID | Work | Size | Impact |
|---|---|---|---|
| **F-1** | **One render pass instead of 13 to 17.** Every card rounds its corners with `clip_children`, which costs an extra pass each. Round them in a small shader on the picture instead. Places: `atlas_card.gd`, five in `main.gd`, two in `pack_picker.gd`, one in `unlock_celebration.gd` | M | 5 |
| **F-2** | **Ask iOS for 120 Hz properly.** The engine uses the older `preferredFramesPerSecond`, and iOS often settles on 60. Set `preferredFrameRateRange` (80 to 120, prefer 120) from the plugin while the list moves or a finger is down. This is the likely cause of the 60 fps lock, not yet proven: test it on the phone first. Plugin | S | 5 |
| **F-3** | First Shop opening drops one 52 to 60 ms frame on an M4 Mac, and Paintings one of 34 ms; expect worse on a phone. Build the first 4 cards, then 1 or 2 per frame | M | 4 |
| **F-4** | Fast scrolling in Paintings still has 14 to 16 ms frames on the Mac. Load thumbnails off the main thread | M | 3 |
| **F-5** (A-42) | Home redraws at full rate forever and the screen never sleeps. Drop to 30 fps after 5 s untouched, back to full on touch. Let the phone sleep after 3 minutes idle. Less heat also means less throttling | M | 4 |
| **F-6** | Record on the phone again after F-1 and F-2. **Target:** at least 110 fps while scrolling, under 1% of frames over 12.5 ms | S | 5 |

### Shared motion helpers

| ID | Problem now | Build | Size | Impact |
|---|---|---|---|---|
| **H-5, C-18** | Most windows vanish in one frame, some also appear in one, and each opens differently | One `present_modal` and `dismiss_modal` in `UITheme`. **Open:** background fades 180 ms; card fades, scales .96 to 1 and rises 12 pt, 240 ms ease-out. **Close:** card to .98 and out in 150 ms, background 160 ms, taps blocked from the first frame. Studio Menu grows from its button in 160 ms. Use it for all 12 windows and the three on the painting screen | M | 5 |
| **H-6, H-18** | The screen flashes bright between chained windows, or goes almost black when two stack | Keep one background through the chain and crossfade only the cards: out 120 ms, in 220 ms. A second background is .30 to .35 | M | 4 |
| **H-9, H-50** | Most cards don't react to touch; painting cards pulse even when a scroll starts | Shared press: after 60 ms scale to .98 and hold; cancel on scroll; release 160 ms. Offer and Pass cards become tappable everywhere | M | 4 |
| **H-16, C-32** | Toasts and coach chips pop in, linger, and cover the button just pressed | Rise 12 pt and fade in 180 ms, out 220 ms, width fits the text. Move to the top if the pressed button is low. Tap to dismiss; clear on tab change | S | 4 |
| **H-4, H-47** | A tab switch happens in three pieces: title jumps, old chips stay over a blank page, then the list fades | Move the whole page together: out 90 ms, in 220 ms, 20 pt toward the tab. Crossfade the title. Coin pill uses the same direction logic | M | 5 |
| **H-10** | The active tab jumps | One indicator that slides in 240 ms with a slight overshoot | M | 3 |
| **H-8** | Lists are cut with hard straight edges, and shadows are sliced at the sides | Full-width list with inner padding, 16 pt fade at the top, content running under the tab bar. Same fade on the chip row and palette (**C-24**) | M | 4 |
| **H-13, C-36** | Night Mode flips in one frame | Fade out a snapshot of the old look over 300 ms | S | 3 |

---

## Phase 3: painting and the finish

### The new finish

The replay stays (D2), so the finish is about 0.9 s longer than today. A tap skips to the end at any point.

| Time | Now | Planned |
|---|---|---|
| 0 s | Picture wiped blank, confetti fires over line art | Last shape blooms, note and haptic, controls fade |
| 0.35 to 0.6 s | Replay already running | Hold on the complete picture; camera settles |
| 0.6 to 0.95 s | | Colours fade softly back to line art |
| 0.95 to 2.45 s | Replay ends at 1.6 s | Replay from the bottom up, with a soft rising sound |
| 2.45 to 3.65 s | Art reveals from 1.6 to 2.8 s | Finished art washes in; the finish music starts here |
| 3.45 s | Confetti long gone | Petals and paint flecks from both lower corners |
| 3.7 s | Card fades in at 2.8 s | Card slides up; coins count up with soft plinks |
| Stamp tap | Sound first; a small red circle appears among the buttons | Seal drops onto the picture; sound, haptic and a tiny dip of the picture on contact (160 ms) |
| Later | Review prompt can cover the stamp | Review prompt waits until Home is calm |

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **C-8** | Confetti ends before the art appears | Fire at 85% of the reveal, inward from the lower corners, flecks falling for 2.2 s | S | 4 |
| **C-9, C-10** | The seal looks like one more button, and its sound plays before it lands | 72 pt irregular seal with an embossed mark, lower right of the picture, rotated 8°. Scale 1.8 to .94 in 160 ms, then to 1 in 180 ms. Keep the title. Sound and haptic on contact ◆ D5 | M | 5 |
| **C-11, A-37** | The reward is one line of small text, and "+1 Stamp" means nothing | Title on its own line; coin chip pops in and counts up over 0.6 s ◆ D6 | M | 4 |
| **C-27** | Seven equal controls crowd the card | Full-width "Next painting", then four captioned 44 pt icons. Back arrow replaces Library ◆ D7 | M | 4 |
| **C-26, A-39** | Save sticks on "Ready"; Video shows no progress; Compare is unclear | "Saved" only when really saved, then back to Save. Progress ring on Video. Press and hold to compare. Plugin | M | 3 |

### While painting

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **C-13** | The watercolour bloom is over in about 110 ms on ordinary shapes, so fills look instant | Scale the bloom to each shape; 340 ms ease-out for every size. First pixel still appears on the release frame | M | 5 |
| **C-14** | Pale fills show grey speckled spots during replay | No dark wet ring in replays; in normal painting, tint it with the fill colour | S | 4 |
| **C-15, C-16** | Shapes to paint are cold blue-grey whatever the colour. In the tutorial they are khaki, then snap to blue | Hatch in the selected colour at 35 to 45% with a minimum darkness for pale colours; try on 5 pictures. Tutorial uses the same with a gentle pulse ◆ D4 | M | 4 |
| **C-7** | Finishing a colour just fades its swatch | Ring closes (180 ms), check pops in, swatch bounces to 1.14 with 6 droplets, then settles at 70% | M | 4 |
| **C-22, C-23** | Selected swatch is weak; progress rings jump | Scale 1.16, lift 3 pt, halo in its own colour, ring outside it. Rings animate over 220 ms | M | 4 |
| **C-17** | A hint moves the camera well but doesn't point clearly at the shape | On landing, two expanding rings sized to the shape, a soft outline until painted, and the hint count pops down | M | 4 |
| **C-29, C-33** | The last few shapes are hard to find; "1 · ← More" is cryptic and see-through | With 5 or fewer left, pulse their numbers every 4 s idle. Redraw the cue: arrow, colour dot, hint bulb with its cost, opaque ◆ D16 | M | 4 |
| **C-28** | Undo removes colour in one frame, sometimes off screen | Fade out over 200 ms, select that colour, glide there if off screen | S | 3 |
| **C-25** | Studio Menu icons don't match: Sound shows people, Night Mode a bulb, Reset Zoom a map | New speaker, moon, fit and play icons; real switches; opaque background | S | 4 |
| **C-20** | Buttons keep a dark outline after a tap | Remove the focus style in `apply_pill_button` | S | 3 |
| **C-19** | Clear dialog leaves the controls bright for one frame | Covered by the shared window helper | S | 2 |
| **C-30** | Nothing happens between single colours and the end | At 25, 50 and 75%: 0.6 s warm shimmer over painted areas, counter pop, one soft chord ◆ D18 | M | 3 |
| **C-31** | The canvas arrives fully in place | Palette rises 24 pt, buttons drop 12 pt, first swatches follow 25 ms apart | M | 3 |
| **C-35** | Fast streaks have sound but nothing to see | From the 4th fill, slightly richer droplets and a warmer ring. No combo counter | M | 3 |
| **C-34** | Clear is an instant wipe | Colours wash out over 450 ms, then an Undo toast for 5 s | M | 2 |
| **C-38** | Color Symbols look like stray ink | Same tone as the number, beside it, hidden when the shape is too small | S | 3 |
| **C-39** | Free Expression leaves room for 1.5 colours on a phone | Tray and Eraser become icon buttons | S | 3 |
| **C-37** | Lines show steps at full zoom | Check on the phone first; if visible, cap zoom at 2.2x | S | 2 |

---

## Phase 4: sound and haptics

Tabs, opening packs, opening paintings and Back **stay silent**, as already decided. Sounds are generated by a Python script like `scripts/build_ambience.py`. Paper rustle and wipe may need a licensed recording.

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **A-2** | The wax seal is nearly silent on a phone: 99.6% of its energy is below 150 Hz | Keep the thump, add a wax press (500 to 1800 Hz) and a wooden knock (620 and 1240 Hz), 0.45 s total | S | 4 |
| **A-3** | Notes arrive about 70 ms late while an earlier one still rings | Pre-render notes and play them with `AudioStreamPolyphonic`, 12 voices. Under 20 ms added delay | M | 4 |
| **A-4, C-21** | Choosing a colour does nothing you can hear or feel on iPhone | `selection` haptic and a very quiet ceramic tick | S | 4 |
| **A-6** | Notes are in C, the music in D, so they clash, worst at the finish | Move notes to D major pentatonic; detune no more than 4 cents | S | 4 |
| **A-7** | After 8 quick fills every note is the same high E | Climb, then wander within the top five notes. Get quieter as voices overlap | S | 4 |
| **A-8** | The art reveal and coins are silent; the music peaks before the art appears | Rising wash, music on the reveal, coin plinks on the card. Skipping jumps to the music | M | 4 |
| **A-9** | Chalkin's music plays over the player's own music or podcast | Follow iOS's "other audio playing" hint: mute music, keep effects. Plugin | M | 4 |
| **A-27** | "Sound" also mutes the music | Two switches ◆ D15 | S | 3 |
| **A-24, A-25** | Three music phrases repeat about 42 times in 10 minutes and can play over the finish music | 8 to 10 phrases, no repeat within 3, gaps of 20 to 45 s, silent during the finish | M | 4 |
| **A-26** | Background music is faint on a phone | Add soft notes at 600 to 1200 Hz and raise 3 to 4 dB, after listening on the phone | S | 3 |
| **A-23** | The wrong-tap sound can't be heard on a phone | Muted wooden tock, 440 to 392 Hz, 80 ms | S | 3 |
| **A-28, A-29** | Settings switches and pack picker rows give no feedback | `selection` haptic; soft click on switches | S | 3 |
| **A-31, A-32** | A finished painting feels the same as a finished colour; the unlock finale has no haptic | New `canvas_complete` pattern (0.4, 0.6, 0.9, then a fading swell); `success` at the unlock finale. Plugin | S | 3 |
| **A-30** | Undo, redo, hint and clear share one generic tap | The set below | M | 3 |

**New sounds:** undo (two falling notes), redo (rising), clear (paper wipe), hint (glass shimmer with the camera glide), out of hints (soft tock), coin gain, coin spend, switch on and off, unlock (seal, then a D arpeggio), gift (paper rustle, then the arpeggio), confetti puff, save or video ready (two-note chime).

---

## Phase 5: Home, Shop, My Studio, Create, Settings

### Library and header

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **H-27** | Phone tabs are unlabelled: a map, a palette, four squares, a drop | Labels under the icons; bag for Shop, frame for My Studio. iPad: icon and text centred together ◆ D10 | M | 4 |
| **H-25** | The title sits 4 to 10 pt higher than the buttons beside it | Centre it with the pills at every size | S | 4 |
| **H-26** | The coin icon has jagged edges | Smooth coin drawn once and used everywhere | S | 4 |
| **H-24** | Inside a pack, art stops 24 pt above the screen's bottom and the tab bar vanishes | Keep the tab bar ◆ D17 | S | 4 |
| **H-52** | Unfinished paintings look finished: full-colour art and a tiny "37%" | Progress bar along the art's lower edge | M | 4 |
| **HOME-9** | Nothing marks a just-finished painting back on Home | Scroll to the card, fade its frame in over 400 ms, one gold glint | S | 4 |
| **H-14** | Packages/Paintings shoves the page down 52 pt in one frame | Row height grows over 200 ms while grids crossfade | M | 3 |
| **H-22** | Tapping the active tab does nothing | Scroll to top; inside a pack, go back to the list | S | 3 |
| **H-23** | The selected category chip can be off screen | Bring it into view; centre it on tap | S | 3 |
| **H-28** | "Hide ✓" and "★ 17/67" are cryptic and can contradict each other | One filter ◆ D20 | M | 3 |
| **H-29** | Continue card: edge 2 pt off, square progress end, pinned so small phones lose space | Align, round, and let it scroll with the list | S | 3 |
| **H-30** | Phones without a notch lose about 93 pt to a forced safe area | Use real insets, minimum 20 and 12 | S | 3 |
| **H-57** | Uneven white edges inside pack covers | Crop 3 to 4% inward; even 2 pt gaps | S | 2 |
| **H-58** | Greeting and leaf overlay are built but hidden; motes barely show | ◆ D21 | S | 3 |
| **H-56** | Card art is soft on 3x phones (320 px shown at about 550) | 560 px thumbnails, after checking the added app size | M | 3 |

### Shop

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **H-31** | About 15 screens long, with hints at the very bottom. The coin pill, whose only use is hints, opens the top | Reorder; coin pill scrolls to hints and highlights them for 400 ms ◆ D11 | M | 5 |
| **H-17** | After confirming a purchase nothing shows until Apple answers | Dialog stays with a spinner and "Contacting the App Store…" | S | 4 |
| **H-32** | Thick grey scrollbar overlaps the pack preview | Slim bar in its own gutter | S | 4 |
| **H-33** | Purchase dialogs are plain text | Pack cover, "Unlock 13 paintings", "Yours forever. One-time purchase.", "Unlock · $0.99". Tap outside cancels | M | 3 |
| **H-35** | Hint buttons turn grey without saying why; price has no coin | Coin and price; "Need 13 more coins"; count rolls after buying | S | 3 |
| **H-15** | The free-pack picker's two steps swap in one frame, with three ways out | Slide 24 pt with crossfade; title "Take this pack?"; back arrow and X only | S | 3 |
| **H-34** | "Owned" check sits far from its text; an owned Pass looks washed out | Centre them together; owned becomes a tag | S | 3 |
| **H-49** | Preview tiles can't be opened | Tap to enlarge | M | 3 |
| **H-53** | Unlock confetti is small and crosses the title | Burst from behind the card, 90 to 120 petals, behind the text | S | 3 |
| **H-51** | Every card repeats its painting count | Say it once | S | 2 |

### My Studio, Create, Settings

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **H-36** | The enlarged painting is a small blurry thumbnail; only Close closes it; it slowly pulses in brightness | Full art at 92% width, growing from the card in 300 ms. Tap outside or swipe down to close, pinch to 3x, no pulse | M | 5 |
| **H-38** | My Studio isn't a gallery: one per row, no earned frames, two buttons each | Framed two-column wall; tap opens the large view with Save and Paint Again ◆ D12 | L | 4 |
| **H-39, A-41** | The saved picture is a small art print on a cream square | 3:4, at least 2048 px, with frame, mat, title and a small "Chalkin" ◆ D13 | M | 4 |
| **H-41** | Create doesn't show what it does | Photo, numbered, painted: a looping before and after. Fix the night badge contrast | M | 4 |
| **H-42** | Photo setup zooms in jumps with no pinch; presets unexplained; "My Photo" must be deleted by hand | Pinch and drag, one line per preset, a Recommended tag, name as placeholder | M | 3 |
| **H-40** | Empty pages are plain boxes | One small watercolour, one line, one button | M | 3 |
| **H-43** | Delete and Reset look like normal buttons | Terracotta. Reset gets a real dialog: "Your painted progress will be erased. Purchases stay yours." | S | 3 |
| **H-11, H-12** | Settings darkens instantly, then ghosts in; switches snap and look soft | Slide up in 280 ms, solid from the first frame. Drawn switch with a 170 ms knob | M | 3 |
| **H-45, H-46, A-38** | Names differ between screens ("Gentle Motion" and "Reduced Motion"), and help uses jargon | One name each ◆ D19. How to Play in 4 steps with pictures | S | 3 |
| **H-54, H-55** | Person icon for settings; faint group lines; Rate alone in a two-column row | ◆ D22; stronger lines, group headers, full-width Rate | S | 2 |

---

## Phase 6: loading, first run, app level

| ID | Problem now | Fix | Size | Impact |
|---|---|---|---|---|
| **A-5** | Opening a painting takes 1.76 s and going back 1.33 s on a Mac, mostly a fixed wait | Minimum 0.25 s in, none going back; plant only if loading passes 0.35 s. Target under 0.8 s and 0.6 s | S | 5 |
| **A-10, A-11, A-35** | Loading text draws over the page before the paper covers it; the ink wash reads as a burst of static; the plant is cut off on Back | Text only once 90% covered. Even-speed edge with less grain, 0.30 s in and 0.36 s out. Plain paper wash going back | S | 4 |
| **A-12** | A finished download shows the Library, then a second loading screen. Errors are raw system text with no retry | Go straight to the canvas. "Getting your paintings". Offline message with Try Again and Close | M | 4 |
| **A-13, A-33, A-34** | The launch logo jumps about 94 pt; Night Mode starts with a cream flash; "Ready" waits on screen | Start centred, then glide up in 0.35 s. Dark splash at night. No progress bar unless loading passes 1 s | S | 3 |
| **A-14** | The free pack is hidden until the player opens the Shop | Keep the offer in the Shop; add a dot on the Shop tab until it is claimed ◆ D8 | S | 5 |
| **A-15** | The first painting has 155 shapes and 18 colours; hints are never introduced | ◆ D9, plus "Stuck? Tap the bulb" after 20 s idle | M | 4 |
| **A-16** | On iPad the tutorial text covers the shapes it points to | Put it above the palette | S | 3 |
| **A-17, H-44** | "Rate Chalkin" may do nothing, then thanks you anyway | Open the App Store review page, no toast. Needs the App Store ID | S | 3 |
| **A-18, C-12** | The review prompt can cover the stamp | Ask 1.5 s after Home settles, never over a gift or shop window | S | 3 |
| **A-19** | iOS Reduce Motion and Dark Mode are ignored | ◆ D14. Plugin for Reduce Motion | M | 4 |
| **A-20** | The licence text in Credits is cut short | Full Licences page from the engine, plus the font licence | S | 3 |
| **A-21** | Apple is retiring the iPad full-screen lock the app relies on; sources disagree on when it stops working | Test on iPadOS 27 in a narrow window and portrait before submitting | M | 4 |
| **A-43, A-44** | No larger-text option; splash small text is low contrast | "Larger Text" switch; darker splash text | M | 3 |
| **A-40** | The timelapse video is small, silent and has no ending | 1080x1440, 30 fps, finish music, 1.2 s end card "Painted in Chalkin" ◆ D13. The end card is extra frames and ships in 1.0; the rest needs the plugin | L | 4 |
| **L-1** | The listing says "works 100% offline", but paid packs need one download | "Works offline once a pack is downloaded" | S | 3 |
| **L-2** | The listing says stamping the seal reveals the art; the art comes first | Rewrite to match: replay, finished art, then the seal | S | 2 |

**One plugin rebuild covers:** A-9, A-19, A-22, A-31, C-26/A-39, A-40, F-2.

---

## Phase 7: device check and release

1. Rebuild the plugin, packs and `.pck`. Install on the iPhone 14 Pro and the iPad.
2. Fresh install: splash, first painting, finish, gift, Shop, all without help.
3. Listen on the phone speaker and on headphones. Feel every haptic.
4. Record performance again (F-6) on Home, Paintings, Shop and a painting.
5. Repeat with Night Mode, Gentle Motion, and at the smallest supported size.
6. Interruptions: phone call, other music, background and return, no connection, Low Power Mode.
7. Retake the store screenshots that show changed screens.
8. Finish [AFTER_ENROLLMENT.md](../AFTER_ENROLLMENT.md). The release date can move, so set `LAUNCH_PROMO_START_UTC` to the real release day. It is empty (offer off) since 25 December 2026; set it once Apple approves the enrollment.

---

## After launch

| ID | Idea |
|---|---|
| A-36, H-59 | The card grows into the canvas instead of a curtain; the pack cover grows into its header |
| C-40 | iPad: palette in two columns at the side, so the picture is about 12% larger |
| H-48 | Swipe from the edge to go back |
| A-45 | Dark and tinted app icons |
| A-46 | Other languages: store listing first |
| A-48 | "Continue painting" widget; one opt-in reminder; painting of the week. No streaks or badges |
| A-43 | VoiceOver support |
| A-47, H-60 | Remove leftover Daily, Party, trays, mixing and old photo code |

---

## Do not touch

- The finished art washing in from the bottom. It is the best moment in the app.
- Silent navigation with light haptics.
- Paper texture, warm palette, Lora and Jakarta type.
- Oak, silver and gold frames; difficulty brush strokes.
- Camera glides, double-tap zoom, wrong-tap ring and its delay, moving on to the next colour.
- The finished-colour chord, the finish music itself, the 64 s ambience loops.
- Unlock reveal pacing, coin roll, button press, the new scrolling.

## Not checked

- Haptic strength and real speaker sound.
- Which screen was showing at each moment of the phone recording. It is inferred from the graphics load.
- Real purchases, Restore, pack downloads, the photo picker and the finished video file.
- iPad window resizing, calls, and Apple Pencil.
