# Chalkin — Complete Game & Architecture Guide

> **Version:** `1.0.0` (build `1`) · **Bundle ID:** `com.omergruia.chalkin` · **HEAD:** `386c004`  
> **Engine:** Godot `4.7.2` (Mobile renderer, `1180×820` base viewport, `canvas_items` / `expand`)  
> **Primary Target:** iPad & iPhone (iOS `15.0+`, native Objective-C++/Swift plugin bridge)  
> **Repository:** `/Users/omergruia/.t3/projects/chalkin`

---

## Table of Contents

1. [High-Level Concept & Aesthetic](#1-high-level-concept--aesthetic)
2. [Core Gameplay Loop & Modes](#2-core-gameplay-loop--modes)
3. [Canvas & Coloring Engine](#3-canvas--coloring-engine)
4. [App Navigation & Screens](#4-app-navigation--screens)
5. [Content Catalog (132 Total Canvases)](#5-content-catalog-132-total-canvases)
6. [Economy, Hints & Monetization](#6-economy-hints--monetization)
7. [Transitions, Loading Screens & Atmosphere](#7-transitions-loading-screens--atmosphere)
8. [Audio, Typography, Icons & Accessibility](#8-audio-typography-icons--accessibility)
9. [Create From Photo (On-Device iOS Pipeline)](#9-create-from-photo-on-device-ios-pipeline)
10. [Multiplayer, Daily Battle & Backend](#10-multiplayer-daily-battle--backend)
11. [Asset Pipeline (Python)](#11-asset-pipeline-python)
12. [Persistence & Data Schemas](#12-persistence--data-schemas)
13. [Repository Map & Autoloads](#13-repository-map--autoloads)
14. [Testing, Build & iPad Deployment](#14-testing-build--ipad-deployment)
15. [Known State & Notes](#15-known-state--notes)

---

## 1. High-Level Concept & Aesthetic

**Chalkin** is a cozy, tactile **illustrated watercolor paint-by-number studio** designed for iPad and iPhone. Rather than rendering harsh flat vector coloring pages, every illustration starts as a full-color watercolor or gouache artwork that is processed into numbered, tap-friendly regions (`id_map.png` + `lineart.png` + `seeds.json`). As the player finishes a painting, a bottom-up shimmer reveal transforms the colored regions into the **authentic original full-color painting**.

- **Visual Direction:** Warm linen paper (`#F5F0E6` day / `#1E1B18` night), serif editorial titles (`Lora-Variable.ttf`), clean UI sans (`PlusJakartaSans-Variable.ttf`), frosted paper pills, botanical sway overlays, drifting dust motes, and subtle cotton paper grain modulated across every surface.
- **Tactile Rituals:** Ink-wash page transitions, wax-seal completion stamp, celebratory timelapse replay, and **Final / Painted** toggle on completed works.
- **No Ink Finishes (Removed):** Synthetic ink texture modes (Smooth, Cold-Press, Metallic Foil, Stained Glass) were completely removed from the Godot client (`7ea82d8`) in favor of a clean, authentic watercolor finish. Legacy saves with `tex` values `1–3` automatically render cleanly as smooth watercolor.

---

## 2. Core Gameplay Loop & Modes

### Paint-by-Number (Primary Mode)
1. Pick a painting from the **Library** (filtered by category, Hide Completed toggle, or **Framed** gallery), **Daily Studio**, **My Studio**, or an unlocked **Add-on Package**.
2. Select a numbered color swatch from the bottom horizontal `PaletteRail` (`84 px` tall). All unfilled shapes belonging to that swatch subtly highlight on the canvas.
3. Tap (or drag/pinch-zoom to inspect tiny shapes) any region matching the selected number to fill it with an animated pigment bloom and pentatonic foley note.
4. Use **Undo**, **Redo**, **Hint** (with remaining daily/extra count), or the zoomed-in **`More →`** directional edge cue when shapes are off-screen.
5. On completion:
   - Coins are awarded once per canvas (`15` Easy/≤48 regions, `25` Medium/≤95 regions, `40` Detailed/>95 regions).
   - A **bottom-up magic reveal** transforms the flat colored regions into the authentic original painting (`reveal_progress: 0 → 1`).
   - Celebration banner appears with **Stamp Wax Seal**, **Save** (Photos), **Video** (timelapse share), **Painted / Final** toggle, **Replay**, **Next →**, and **Library**.
   - Saved thumbnail written to `user://thumbs/<canvas_id>.png` and canvas marked completed (`>= 0.999`).

### Additional Modes
- **Free Paint / Mode Toggle:** Inside the Studio Menu (`•••`), users can toggle modes, Night Mode, Colorblind Symbols, Audio Mute, Timelapse Replay, Zoom Reset, and Clear Canvas (with `"Start Fresh?"` confirmation).
- **Daily Studio (`daily_battle.tscn`):** Daily featured painting seeded deterministically by date (`year * 372 + month * 31 + day`), a monthly calendar tracking completed days, and community pairwise voting/submission hooks backed by Supabase.
- **Create Studio (`main.gd` + `chalkin_photo_seg.mm`):** Turn any personal photo from the iPad/iPhone photo library or camera into a private paint-by-number canvas processed **100% on-device**.
- **Studio Party (`party_view.tscn` + `party-server/`):** Real-time multiplayer WebSocket rooms supporting 60/120/180/240s timed rounds, blind voting, gallery reveal, podium, and House Rules modifiers (`limited_4_palette`, `speed_60s`, `blind_theme`, `mystery_ink`, `no_undo`). *(UI for `mystery_ink` was stripped on the client alongside ink finishes; server/schemas remain intact for wire compatibility.)*

---

## 3. Canvas & Coloring Engine

Key files:
- [`client-godot/scenes/canvas/canvas_controller.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/scenes/canvas/canvas_controller.gd)
- [`client-godot/scenes/canvas/canvas_camera.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/scenes/canvas/canvas_camera.gd)
- [`client-godot/scenes/canvas/label_overlay.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/scenes/canvas/label_overlay.gd)
- [`client-godot/scenes/canvas/mixing_dish.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/scenes/canvas/mixing_dish.gd)
- [`client-godot/shaders/canvas_fill.gdshader`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/shaders/canvas_fill.gdshader)
- [`client-godot/shaders/loupe.gdshader`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/shaders/loupe.gdshader)

### GPU Shader Rendering (`canvas_fill.gdshader`)
- Encodes each pixel's region ID in `id_map.png` (`R` low byte, `G` high byte).
- Looks up committed region fill color from a tiny `lut_color_tex` updated on tap (`(rid & 0xFF, rid >> 8)`), plus region metadata from `lut_meta_tex` (`canonical_luma`).
- Supports multi-slot **animated watercolor bloom** (`BLOOM_SLOTS`) expanding from tap coordinates.
- Highlights the currently selected swatch's unfilled regions and dims locked Tier 2 mix swatches.
- Applies bottom-up **original artwork reveal** (`reveal_progress` in `[0, 1]`) with a warm golden shimmer band along the wave edge, suppressing synthetic outlines once revealed (`use_art_color_direct`).
- Supports **living breath** subtle post-completion shimmer.

### Maximized 1× Home-Zoom Camera Fit (`386c004`)
- Implemented in `_compute_home_fit_rect()` (`canvas_controller.gd`) + `configure_bounds(..., fit_padding)` (`canvas_camera.gd`).
- Evaluates two candidates and selects whichever produces the **largest zoom without overlapping any HUD control or safe area**:
  - **Candidate A (standard):** Bounded below `TopRow + 8 px`, above `PaletteRail - 8 px`, within safe-area horizontal insets.
  - **Candidate B (full-height between corner pills):** Enabled only when `CenterPill` is hidden; rises up to `safe_top + 8 px`, **symmetrically centered** on screen with `12 px` clearance from `LeftPill` and `RightPill`.
- On **iPad Air 11" landscape (`1180×820 pt`, 3:4 painting, `bottom=20 pt`)**, this grows the 1× painting from `447×596 pt` to **`516×688 pt` (+15.4% height, +33.3% area)** while leaving `176 pt` left and `82 pt` right clearance.
- **Portrait phones**, **Daily/Party** (`CenterPill` visible), and **wide canvases** automatically fall back to Candidate A.
- `_get_canvas_visible_rect()` stays anchored to `CanvasAreaSpacer` so `EdgeCueButton` (`More →`) clamps cleanly below `TopRow` and above `PaletteRail` when zoomed in.

### Controls, Gestures & Helpers
- **Pinch-to-zoom** (`0.20×` floor up to `6.0×`), **pan inertia**, **double-tap zoom** (`2.4×`), **mouse wheel zoom** on desktop.
- **Zoom Pill** (appears when zoomed in) with one-tap reset to 1× home fit.
- **Magnifying Loupe** (optional toggle in Settings; renders magnified preview offset above finger during drag on mobile).
- **Colorblind Symbols** (optional toggle overlaying distinct symbols per palette index).
- **Mixing Dish** (`mixing_dish.gd`): Popover for Tier 2 canvases where two base colors mix to unlock a new swatch; hints automatically open the dish and highlight the next locked recipe if only mix regions remain.
- **Painted / Final Toggle (`SoftenLinesButton`):** Fixed so full-color canvases smoothly toggle `reveal_progress` between **`1.0` (Final picture, button reads `"Painted"`)** and **`0.0` (Divided regions you colored with crisp outlines, button reads `"Final"`)**. Saved/exported images match the currently toggled view.

---

## 4. App Navigation & Screens

Managed inside [`client-godot/scenes/main.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/scenes/main.gd) with a floating bottom pill tab bar (`StudioTabBar`). iPhone shows icons only; iPad shows icon + label:

| Tab Index | View Mode | Label | Purpose |
|---:|---|---|---|
| `0` | `"worlds"` | **Library** | Main painting gallery (`hero_studio` + unlocked store packs), category bar, Hide Completed toggle, clickable **Framed** pill, optional Today's Picture card |
| `1` | `"daily"` | **Daily** | Daily featured painting, monthly completion calendar, Daily Battle entry |
| `2` | `"create"` | **+ Create** | Create painting from personal photo / camera + list of custom photo paintings |
| `3` | `"shop"` | **Shop** | Painting Packages (with full-pack preview modal), **Hints** coin bundles, Restore Purchases |
| `4` | `"my_art"` | **My Studio** | `Completed` and `In Progress` sub-tabs, lightbox preview, Save Picture, **Paint Again** (with `"Start Fresh?"` confirmation warning) |

### Key UX Details in `main.gd`
- **Pinned Utility Cluster (`CategoryBarRow`):**
  - Left: Horizontally scrollable `CategoryBar` (`All`, `Botanical`, `Portraits`, `Cozy Spaces`, `Celestial`, `Wildlife`, `Travel`, plus dynamically appended owned store pack categories).
  - Right (pinned, never scrolls off-screen):
    - **`HideCompletedButton`** (`"Hide ✓"` / `"Hiding ✓"` on `<720 px`; `"Hide Done"` / `"Hiding Done"` on `≥720 px`), mirrored by `HideCompletedCheck` in `ProfileDrawer`.
    - **`FramedCounterPill`** (clickable gilded `Button`, `"★ X / Y Framed"`): toggles `_showing_framed_only` showing **all** completed paintings across all categories (ignoring `hide_completed_canvases`), restores the prior category on toggle-off, and exits on any category tap or Shop `"Owned · Open in Library"`.
  - **Empty States:** `FramedEmptyState` (0 framed, CTA `"Browse Library"`) and `AllCompletedEmptyState` (category 100% done with hide ON, CTAs `"View Framed"` / `"Show Completed"`).
  - **Single-Render Grace:** Newly completed canvas (`GameState.newly_completed_canvas_id`) stays visible for one render on return to Home so its reveal animation plays before hiding.
- **Store Pack Preview Modal (`StorePackPreviewModal`):**
  - Tapping any package card in Shop opens a safe-area-aware responsive modal (`2 cols` phone / `3 cols` tablet-desktop) displaying **every** painting in that pack (`thumb.webp` preferred; first 12 sync, rest 6/frame with `is_inside_tree()` guards).
  - Uses global-position tap-vs-scroll guard (`≤ 18 px` drag threshold) so scrolling never falsely opens the modal.
  - Shared `_configure_pack_action_button()` mirrors the card action in the modal footer; `layer = 104` sits cleanly beneath `_iap_modal_layer` (`105`).
- **Paint Again Confirmation (`PaintAgainConfirm`):**
  - In My Studio lightbox, **Paint Again** warns *"This will delete your saved progress and reset this painting to start over."* (`Cancel` / `Reset & Paint`), clears `region_state` via `GameState.save_submission_state()`, resets completion to `0.0`, deletes `user://thumbs/<id>.png`, invalidates thumbnail cache, and opens the fresh canvas.
- **60fps Tab Transitions & Caching (`3577892`, `7ea82d8`):**
  - Instant tab-bar pill highlight and header update on tap.
  - Direction-aware slide using `TAB_ORDER` (`0.08 s` out / `0.18 s` in, `14 px` shift), interruptible via `_switch_gen` + `_switch_tween`.
  - Suppresses the old 69-tween double-fade stagger on tab switches (capped to first `12` cards).
  - `AssetCache` reads `region_count` directly from `pack_manifest.json` (avoiding 60 KB `meta.json` reads) and caches cloned catalog arrays with explicit invalidation helpers.
  - `main.gd` maintains a bounded LRU texture cache (`140` entries, never caching `null`, preferring `thumb.webp` / `thumb.jpg` over `art_color.webp`).
  - Frame-yielding startup warmup pre-warms Shop triptych thumbnails behind the startup progress bar.

### Profile / Settings Drawer (`ProfileDrawer`)
- Display name editor
- Night Mode (`night_mode`)
- Reduced Motion (`reduced_motion`)
- Colorblind Symbols (`colorblind_symbols`)
- Magnifying Glass / Loupe (`magnifying_loupe_enabled`)
- Hide Completed Paintings (`hide_completed_canvases`)
- Unlock Early (`unlock_early`)
- Ambient Sound (`ambient_enabled`)
- Haptics (`haptics_enabled`)
- Navigation shortcuts: Daily Battle, Studio Party
- **Reset All Progress** (two-tap confirm): wipes saves, custom photos, thumbnails, coins, unlocks, settings, and invalidates caches.

---

## 5. Content Catalog (343 Total Canvases)

### Active Library & Add-On Packages (`343` Full-Color Illustrated Canvases)

| Pack ID | Title | Access | Price | Count | Regions | Categories / Difficulty |
|---|---|---|---:|---:|---:|---|
| `hero_studio` | **Chalkin Studio** | Free | Free | **26** | 140–319 | Starter selection across Botanical, Cozy Spaces, Celestial, Portraits, Wildlife & Travel |
| `pack_botanical_gardens` | **Secret Gardens** | Store Pack | `$0.99` | **13** | 142–319 | Botanical & conservatory watercolor scenes |
| `pack_cozy_retreats` | **Cozy Retreats** | Store Pack | `$0.99` | **16** | 158–317 | Sunlit rooms, cafés & quiet hideaways |
| `pack_wild_wander` | **Wildlife & Wanderlust** | Store Pack | `$0.99` | **12** | 101–315 | Woodland wildlife & iconic travel scenes |
| `pack_starlight_reverie` | **Starlight & Reverie** | Store Pack | `$0.99` | **11** | 153–318 | Celestial nights, portraits & courtyards |
| `pack_pets` | **Paws & Mischief** | Store Pack | `$0.99` | **5** | 157–300 | Pets · Breeze, Masterpiece |
| `pack_marine` | **Deep Blue Sanctuary** | Store Pack | `$0.99` | **7** | 137–315 | Marine · Breeze, Masterpiece |
| `pack_fantasy` | **Mythic Realms** | Store Pack | `$0.99` | **5** | 233–320 | Fantasy · Masterpiece |
| `pack_clockwork` | **Brass & Clockwork** | Store Pack | `$0.99` | **10** | 229–318 | Clockwork · Masterpiece |
| `pack_desert_modern` | **Desert Modern** | Store Pack | `$0.99` | **5** | 157–230 | Desert Modern · Breeze, Masterpiece |
| `pack_winter_wonder` | **Winter Hearth** | Store Pack | `$0.99` | **8** | 234–320 | Winter · Masterpiece |
| `pack_twilight_academia` | **Twilight & Lanterns** | Store Pack | `$0.99` | **15** | 136–318 | Twilight · Breeze, Relaxing, Masterpiece |
| `pack_sunlit_hilltowns` | **Sunlit Hilltowns** | Store Pack | `$0.99` | **8** | 120–209 | Hilltowns · Breeze, Relaxing |
| `pack_grand_alpine_hotel` | **Grand Alpine Hotel** | Store Pack | `$0.99` | **8** | 173–207 | Alpine Hotel · Relaxing |
| `pack_cloudbound_isles` | **Cloudbound Isles** | Store Pack | `$0.99` | **7** | 137–207 | Sky Isles · Breeze, Relaxing |
| `pack_hollow_creek` | **Hollow Creek Village** | Store Pack | `$0.99` | **7** | 166–187 | Woodland · Breeze, Relaxing |
| `pack_coral_kingdom` | **Coral Tea Kingdom** | Store Pack | `$0.99` | **7** | 171–206 | Undersea · Relaxing |
| `pack_starlight_express` | **Starlight Railway** | Store Pack | `$0.99` | **7** | 152–193 | Starlight · Breeze, Relaxing |
| `pack_apollo_splashdown` | **Apollo & Splashdown** | Store Pack | `$0.99` | **6** | 148–206 | Space Race · Breeze, Relaxing |
| `pack_abyssal_dome` | **Abyssal Dome** | Store Pack | `$0.99` | **8** | 145–207 | Deep Sea · Breeze, Relaxing |
| `pack_sand_sarcophagus` | **Sand & Sarcophagus** | Store Pack | `$0.99` | **7** | 185–210 | Expedition · Relaxing |
| `pack_concrete_ivy` | **Concrete & Ivy** | Store Pack | `$0.99` | **7** | 187–209 | Overgrown · Relaxing |
| `pack_sunbridge_terraces` | **Sunbridge Terraces** | Store Pack | `$0.99` | **8** | 188–209 | Solarpunk · Relaxing |
| `pack_canyon_trestle` | **Canyon & Trestle** | Store Pack | `$0.99` | **6** | 121–206 | Frontier · Breeze, Relaxing |
| `pack_backlot_mirage` | **Backlot & Mirage** | Store Pack | `$0.99` | **7** | 186–210 | Film Backlot · Relaxing |
| `pack_marble_trireme` | **Marble & Trireme** | Store Pack | `$0.99` | **8** | 181–210 | Antiquity · Relaxing |
| `pack_bastion_sail` | **Bastion & Sail** | Store Pack | `$0.99` | **7** | 175–210 | Age of Sail · Relaxing |
| `pack_rivet_span` | **Rivet & Span** | Store Pack | `$0.99` | **5** | 176–209 | Engineering · Relaxing |
| `pack_icebreaker_aurora` | **Icebreaker & Aurora** | Store Pack | `$0.99` | **7** | 157–208 | Polar · Breeze, Relaxing |
| `pack_funnel_promenade` | **Funnel & Promenade** | Store Pack | `$0.99` | **7** | 178–209 | Ocean Liner · Relaxing |
| `pack_terrazzo_palm` | **Terrazzo & Palm** | Store Pack | `$0.99` | **7** | 83–178 | Modernist · Breeze, Relaxing |
| `pack_indigo_tide` | **Indigo & Tide** | Store Pack | `$0.99` | **6** | 120–198 | Woodblock · Breeze, Relaxing |
| `pack_canvas_calliope` | **Canvas & Calliope** | Store Pack | `$0.99` | **6** | 171–209 | Circus · Relaxing |
| `pack_neon_noir` | **Neon & Noir** | Store Pack | `$0.99` | **7** | 165–208 | Noir · Breeze, Relaxing |
| `pack_riviera_grand_prix` | **Riviera Grand Prix** | Store Pack | `$0.99` | **7** | 185–208 | Motor Racing · Relaxing |
| `pack_propeller_harbor` | **Propeller & Harbor** | Store Pack | `$0.99` | **6** | 149–209 | Aviation · Breeze, Relaxing |
| `pack_surf_starburst` | **Surf & Starburst** | Store Pack | `$0.99` | **7** | 134–206 | Surf Coast · Breeze, Relaxing |

**Grand Canvas:** every paid pack ends with one wide 2560x1440 painting of 500 to 1,000 parts (`is_boss` in the data, built by `pipeline-python/scripts/build_bosses.py`). An iPhone fills the height and shows a mini-map; there a drag that starts on an open shape of the chosen color paints, and a drag from anywhere else moves the picture; an iPad fits the whole picture. Finishing one pays 150 coins.

**Difficulty rule (all packs):** fewer than 171 regions is Breeze, 171–219 is Relaxing, 220 or more is Masterpiece. `scripts/apply_difficulty_labels.py` applies it. Cards show 1, 2 or 3 brushstrokes in sage, dusty blue or plum, and finished paintings get an oak, silver or gold frame (`scenes/atlas/difficulty_tier.gd`).

*(Total `meta.json` files: `343` inside `client-godot/assets/packs/` — `27` free + `316` across `36` store packs / `36` ODR datasets; plus `10` fallback assets inside `client-godot/assets/mock_canvases/`.)*

---

## 6. Economy, Hints & Monetization

### Coins
- Starting balance: **`20` coins**.
- Earned once per completed painting:
  - Easy (`≤48` regions): **`+15` coins**
  - Medium (`≤95` regions): **`+25` coins**
  - Detailed (`>95` regions): **`+40` coins**
- Spent on **Hint Bundles** and canvas unlocks.

### Hints & Zoomed-In `"More →"` Economy
- **Shared pool** between `HintButton` and zoomed-in `EdgeCueButton` (`"More →"`).
- **`DAILY_FREE_HINTS := 3`:** Resets daily by local date string (`"YYYY-MM-DD"`), **never stacks**.
- **`extra_hints`:** Non-expiring balance purchased with coins; consumed **only after** daily free hints reach `0`.
- **Shop Bundles (`HINT_BUNDLES`):**
  - `hint_1`: **1 Hint** — `5` coins (*Quick refill*)
  - `hint_5`: **5 Hints** — `20` coins (*Save 20%*)
  - `hint_15`: **15 Hints** — `50` coins (*Best value · Save 33%*)
- **HUD Behavior:**
  - `HintButton` shows `"Hint 3"` / `"Hint 0"` (muted at `0`). Free during FTUE (`ftue_sunlit_fern`).
  - Resolves hint target *before* consuming (no-op taps never burn a hint).
  - `EdgeCueButton` (bulb icon, `"1 · More →"`) consumes 1 hint on tap, shows that price, and **hides automatically when `0` hints remain**.
  - Tapping `HintButton` at `0` opens `OutOfHintsModalLayer` with quick coin-buy (`1 Hint · 5` / `5 Hints · 20`, auto-triggering the hint after purchase) and `"Visit Shop"` deep-link (`GameState.pending_open_shop`).

### Swatch Trays (Legacy Store View)
- `conservatory` (*Conservatory Botanical*, Free), `watercolor_dusk` (5 Stamps), `celestial` (*Brass Observatory*), `archipelago` (*Lantern Archipelago*), `prism_archive` (45 Stamps).

### Monetization & StoreKit 2 (`v1.0` — 100% Ad-Free)
- `GameState.MONETIZATION_ENABLED := true`, `FREE_AD_PACK_LIMIT := 0` — **zero ads**.
- **One-Time Lifetime Bundle:** **Chalkin Studio Pass** (`com.omergruia.chalkin.studio_pass`, **`$9.99`**, Family Sharing enabled; `Best Value` badge — kept simple with no multiplier) unlocks all 36 store packs (`316` paintings), unlimited Create from Photo (`FREE_CUSTOM_PHOTO_LIMIT := 1` for free users), and **`6` daily free hints** (`STUDIO_PASS_DAILY_HINTS := 6`, up from `3`).
- **Native StoreKit 2 Bridge:** [`client-godot/ios/plugins/chalkin_share/chalkin_storekit.swift`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/ios/plugins/chalkin_share/chalkin_storekit.swift) + [`client-godot/ios/Chalkin.storekit`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/ios/Chalkin.storekit) handles localized `Product.displayPrice`, JWS-verified purchases, `AppStore.sync()` restore (checking local entitlements first and surfacing cancel/error messages, guarded against concurrent calls), `Transaction.updates`, and explicit-SKU refund revocation. `GameState.last_restore_changed` ensures `main.gd` displays `"Purchases restored!"` (and plays wax-seal SFX) even though `GameState._on_iap_restore_result` applies entitlements first.
- **Native iOS Polish (Pass A):** CoreHaptics (`CHHapticEngine` + UIKit fallback), bottom edge-gesture deferral while painting (`preferredScreenEdgesDeferringSystemGestures`), and gentle `SKStoreReviewController` prompts (milestones `2` & `5`, plus **Rate Chalkin** in About & Help).

---

## 7. Transitions, Loading Screens & Atmosphere

Managed by [`client-godot/autoload/transition_manager.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/autoload/transition_manager.gd) and [`client-godot/ui/loading_canvas_anim.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/ui/loading_canvas_anim.gd):

### App Startup Loading Screen (`StartupLoadingOverlay`)
- Matches iOS static `Launch Screen.storyboard` **pixel-for-pixel** on Frame 0 (`#F5F0E6` background + dead-center `256×256` `launch_splash.png`).
- Smoothly fades in `"Chalkin"`, `"WATERCOLOR STUDIO"`, a rounded botanical sage `ProgressBar` (`SIZE_EXPAND_FILL`), and a live status label driven by real startup milestones (`0.15` → `0.45` → `0.70` → pre-warm Shop thumbs `0.70–0.96` → `1.00 Ready`).
- Wrapped in a **`CanvasGroup`** so the opaque logo and background dissolve together as a single flat sheet (no overlapping square seam).
- Tight `LAUNCH_SPLASH_SEC := 0.80` timing with `0.24 s` fade-out and Night Mode backdrop cross-tint (with quick `0.12 s` logo fade-out so no pale square lingers over dark charcoal).

### In-App Loading & Scene Transitions (`sketch_in`)
- Full-screen borderless procedural vector `_draw()` botanical sprig animation (no boxed card, no tips, razor-sharp at iPad 2×/3× Retina) over an organic ink-wash shader curtain (`ink_wash_transition.gdshader`).
- Progressive cubic-Bézier ink sketch-in with moving brass/accent nib dot, followed by layered translucent watercolor leaf/bud washes (`CYCLE_SEC := 1.8`).
- Runs on **all** scene transitions (`MIN_DISPLAY_SEC := 1.05` when opening a named painting, `0.65` for secondary views) using **threaded scene loading** (`ResourceLoader.load_threaded_request` + `change_scene_to_packed` + 2 settle frames).
- Also exposed as `show_busy_overlay(title)` / `hide_busy_overlay()` for async operations like custom photo generation (seamlessly handing off straight into `transition_to_scene`).

### Studio Atmosphere Shaders
- `studio_atmosphere.gdshader`: Shared cold-press cotton paper tooth & subtle light vignette.
- `atlas_reveal.gdshader`: Card artwork reveal shimmer.
- `ink_wash_transition.gdshader`: Radial paper-grain ink-wash curtain with wet-pigment rim edge.
- `loupe.gdshader`: Circular magnifying lens shader.

---

## 8. Audio, Typography, Icons & Accessibility

- **Audio (`audio_manager.gd`, `client-godot/assets/audio/`):**
  - C-major pentatonic fill notes (`C5–E6`) with combo streak progression (`1.8 s` reset window).
  - 3 biome ambient loops (`ambience_conservatory.ogg`, `ambience_archipelago.ogg`, `ambience_observatory.ogg`) mapped per pack: soft notes and chord swells, no constant noise layer. Rebuild with `scripts/build_ambience.py`.
  - 3 zen musical phrases (`zen_phrase_1..3.wav`).
  - Tactile foley: `foley_button_tap.wav`, `foley_wax_seal.wav`, `stinger_complete.wav`.
- **Fonts (`client-godot/assets/fonts/`):** `Lora-Variable.ttf` (serif headings) + `PlusJakartaSans-Variable.ttf` (UI body/controls).
- **Icons (`client-godot/assets/icons/`):** 17 crisp monochrome SVGs (`atlas`, `back`, `check`, `clear`, `close`, `daily`, `hint`, `ink`, `menu`, `mix`, `packs`, `party`, `profile`, `redo`, `swap`, `undo`).
- **Accessibility:**
  - `night_mode` (Day/Night palettes across every view, modal, and transition)
  - `reduced_motion` (disables bloom/transition/breath/stagger animations, freezes `LoadingCanvasAnim` on static hero frame)
  - `colorblind_symbols` (distinct symbols overlaid per swatch)
  - `palette_on_right` (handedness preference)
  - `magnifying_loupe_enabled` (precision loupe for tiny shapes)
  - `haptics_enabled` & `ambient_enabled` / `muted`

---

## 9. Create From Photo (On-Device iOS Pipeline)

- **Native Plugin:** `client-godot/ios/plugins/chalkin_share/` (`chalkin_share.m`, `chalkin_photo_seg.mm`, `chalkin_photo_seg.h`, `libchalkin_share.a`, `chalkin_share.gdip`) — handles native photo picking, camera capture, segmentation into numbered paint-by-number bundles, Photos saving, and timelapse video export/sharing.
- **Godot Bridge:** [`client-godot/autoload/ios_bridge.gd`](file:///Users/omergruia/.t3/projects/chalkin/client-godot/autoload/ios_bridge.gd) emits `photo_picked` and `photo_built`.
- **Flow in `main.gd`:** User selects photo → crops & configures difficulty/title in themed light/dark prep modal → `TransitionManager.show_busy_overlay(...)` runs while `IOSBridge.request_photo_build(params)` builds the canvas into `user://custom_canvases/custom_<ts>/` → `AssetCache.register_custom_canvas(entry)` → seamlessly opens straight into `canvas_view.tscn`.
- **Privacy:** 100% on-device photo segmentation; privacy policy hosted at `docs/privacy.html`.

---

## 10. Multiplayer, Daily Battle & Backend

### Party Server (`party-server/`)
- TypeScript WebSocket server (Fly.io ready via `Dockerfile` & `fly.toml`).
- Modules: `index.ts`, `room_manager.ts`, `state_machine.ts`, `pairwise_scheduler.ts`, `types.ts`.
- **Phases:** `LOBBY → PRELOADING → COUNTDOWN → COLORING → SUBMITTING → VOTING → GALLERY_REVEAL → PODIUM`.
- **House Rules Modifiers:** `limited_4_palette`, `speed_60s`, `blind_theme`, `mystery_ink`, `no_undo`.
- **Round Durations:** `60`, `120`, `180`, `240` seconds.

### Supabase Backend (`backend-supabase/supabase/`)
- **Migration (`0001_initial_schema.sql`):** 12 tables:
  - `profiles`, `packs`, `storekit_sku_packs`, `user_entitlements`, `single_player_saves`
  - `daily_battle_queue`, `daily_battles`, `battle_submissions`, `daily_voter_progress`, `weekly_streak_claims`, `vote_tickets`, `pairwise_votes`
- **Edge Functions:**
  - `daily-submit` — submit daily painting entry
  - `daily-vote-pair` — fetch pairwise voting match
  - `daily-cast-vote` — submit vote
  - `get-pack-urls` — signed R2 URLs (`_shared/r2_signer.ts`) for pack downloads
  - `verify-storekit` — App Store receipt/StoreKit verification
- Seed script: `backend-supabase/supabase/seed_daily_queue.sql`.

---

## 11. Asset Pipeline (Python)

Located in `pipeline-python/` (uses `.venv` with `cv2`, `numpy`, `PIL`):

- **Core Pipeline (`pipeline-python/pipeline/illustrated_pipeline.py`):**
  1. `_resize_portrait_cover()` — crops/scales raw art to `1200×1600` (3:4 portrait).
  2. `extract_ink_and_art()` — extracts crisp dark lineart alongside clean color artwork.
  3. `_extract_regions_and_palette()` + `_subdivide_large_multitone_regions()` + `_absorb_small_regions_by_color()` — quantizes into harmonious sorted palettes (`Breeze`: 18 colors / 150 max regions; `Relaxing`: 22 / 190; `Masterpiece`: 24 / 210) while enforcing minimum tap area (`300–340 px²`) and inscribed radius (`6.8–7.2 px`).
  4. Emits per-canvas bundle: `art_color.webp` (`1200×1600`), `thumb.webp` (`512×682`), `id_map.png`, `lineart.png`, `meta.json` (with `canonical_luma` & `region_count`), `seeds.json`.
  5. Writes `pack_manifest.json` with SHA-256 hashes and precomputed `region_count`.
- **Builder Scripts (`pipeline-python/scripts/`):**
  - `build_world_packs.py` — builds the World store packs listed in `world_pack_specs.py`.
  - `build_first_painting.py` — builds `hero_first_bloom`, the short first painting.
  - `generate_mock_canvases.py`, `generate_daily_queue_sql.py`, `recolor_canvases.py`.
  - Retired, and refuse to run: `build_hero_canvases.py`, `build_store_packs.py`, `build_starter_canvases.py`. Their lists no longer match the shipped paintings, so a run would bring back cut paintings, drop shipped ones or change region shapes under saved progress.
- **QA & Bundling:** `segmenter.py`, `palette_assigner.py`, `label_placer.py`, `seed_generator.py`, `qa_gate.py`, `bundler.py`, `cli.py`.

---

## 12. Persistence & Data Schemas

### Local Files (`user://`)
- **`user://settings.json`** (`GameState.save_settings()` / `load_settings()`):
  - Preferences: `night_mode`, `reduced_motion`, `colorblind_symbols`, `palette_on_right`, `muted`, `ambient_enabled`, `haptics_enabled`, `magnifying_loupe_enabled`, `hide_completed_canvases`, `unlock_early`, `display_name`, `active_swatch_tray`.
  - Progress & economy: `coins`, `palette_stamps`, `gilded_explorer`, `completed_canvases`, `completed_reward_claimed`, `coin_reward_claimed`, `unlocked_mixes_by_canvas`, `owned_packs`, `ad_unlocked_pack_ids`, `studio_pass_owned`, `last_review_prompt_count`, `unlocked_canvases`, `custom_photos_created_count`, `daily_completed_dates`, `daily_free_hints_date`, `daily_free_hints_used`, `extra_hints`, `ftue_completed`, `ftue_seen`, `last_canvas_dir`, `last_canvas_title`.
- **`user://saves/<canvas_id>__<mode>.json`:** Per-canvas region fill map (`region_state`), undo history, and timestamp (`save_submission_state` / `load_submission_state`).
- **`user://thumbs/<canvas_id>.png`:** Saved `320 px` colored thumbnails for completed/in-progress library previews.
- **`user://custom_canvases/`:** On-device photo-generated canvas folders + `index.json`.

### Shared JSON Schemas (`shared-schemas/`)
- `canvas_meta.schema.json`
- `pack_manifest.schema.json`
- `submission_state.schema.json`
- `party_ws_protocol.json`

---

## 13. Repository Map & Autoloads

```text
chalkin/
├── assets/icon.svg                 # Repo brand icon
├── backend-supabase/               # Postgres schema, seed SQL, Edge Functions
├── build-ios/                      # Generated Xcode project, Chalkin.pck, DerivedData (gitignored)
├── client-godot/
│   ├── autoload/                   # Singleton services (below)
│   ├── assets/                     # audio/, covers/, fonts/, icons/, mock_canvases/, packs/, splash/, textures/
│   ├── ios/plugins/chalkin_share/  # Native iOS share/save/photo-segmentation plugin
│   ├── ios_plugins/chalkin_ios/    # StoreKit / iOS bridge reference files
│   ├── scenes/
│   │   ├── main.gd / main.tscn     # Library, Daily, Create, Shop, My Studio, Settings Drawer
│   │   ├── atlas/atlas_card.gd     # Painting card UI + shimmer reveal
│   │   ├── canvas/                 # Coloring engine, camera, labels, mixing dish
│   │   ├── daily_battle/           # Daily Battle UI
│   │   ├── party/                  # Multiplayer Party UI & WebSocket client
│   │   └── store/                  # Legacy World Books / Swatch Trays view
│   ├── shaders/                    # 5 custom .gdshader files
│   ├── tests/run_headless_tests.gd # 353 headless assertions
│   └── ui/loading_canvas_anim.gd   # Full-screen procedural sketch_in loader
├── docs/                           # index.html, privacy.html, GAME_OVERVIEW.md
├── marketing/                      # Raw & framed App Store screenshots (untracked)
├── party-server/                   # TypeScript WebSocket multiplayer server
├── pipeline-python/                # Python art segmentation & pack builder pipeline
└── shared-schemas/                 # Cross-service JSON schemas
```

### Godot Autoloads (`client-godot/project.godot`)
1. `GameState` (`game_state.gd`) — global state, settings, economy, hints, store pack ownership, save/load, reset.
2. `AudioManager` (`audio_manager.gd`) — pentatonic notes, biome ambience, zen phrases, foley.
3. `IOSBridge` (`ios_bridge.gd`) — native iOS plugin wrapper (`photo_picked`, `photo_built`, save/share).
4. `NetworkClient` (`network_client.gd`) — Supabase HTTP/auth integration.
5. `AssetCache` (`asset_cache.gd`) — cached pack/custom canvas catalog, SHA-256 verification, path resolution.
6. `TransitionManager` (`transition_manager.gd`) — structured startup loader, full-screen `sketch_in` scene transitions (threaded loading), busy overlay.
7. `AdManager` (`ad_manager.gd`) — rewarded ad wrapper (gated by `MONETIZATION_ENABLED`).

---

## 14. Testing, Build & iPad Deployment

### Automated Tests
- **Godot Headless Suite (`434 passed, 0 failed`):**
  ```bash
  /opt/homebrew/bin/godot --headless --path client-godot --script res://tests/run_headless_tests.gd
  ```
  Covers `SaveSync`, `GameState`, `AssetCache`, mixing dish, network client, canvas view, store view, party view, typography/icons/haptics, transitions, covers/wax-seal/audio, store painting packages & preview modal, custom photo flow, hints economy & HUD, hide-completed & Framed filter, `sketch_in` & startup loading screens, tab-switch caching, maximized 1× camera fit, and full progress reset.
- **Party Server Tests:** `party-server/tests/party_server.test.ts`.
- **Pipeline & Schema Tests:** `pipeline-python/tests/test_*.py`.
- **Backend Integration:** `backend-supabase/tests/run_pg_integration_tests.sh`.

### iOS Export, Build & Device Install
1. **Export Xcode project & `.pck` from Godot:**
   ```bash
   /opt/homebrew/bin/godot --headless --path client-godot --export-debug "iOS" ../build-ios/Chalkin.ipa
   ```
   *(Uses `application/export_project_only=true`, team `V8K325A2N2`, `include_filter="*.json,*.webp,*.png"`.)*
2. **Build for physical iPad (`arm64`):**
   ```bash
   xcodebuild -project build-ios/Chalkin.xcodeproj -scheme Chalkin -configuration Debug \
     -destination 'id=<DEVICE_UDID>' -derivedDataPath build-ios/DerivedData \
     -allowProvisioningUpdates build
   ```
3. **Install & launch via `devicectl`:**
   ```bash
   xcrun devicectl device install app --device <DEVICE_UDID> build-ios/DerivedData/Build/Products/Debug-iphoneos/Chalkin.app
   xcrun devicectl device process launch --device <DEVICE_UDID> com.omergruia.chalkin
   ```

---

## 15. Known State & Notes

- **Bundle size (`build-ios/Chalkin.pck` + ODR):** **`~39 MB`** base `.pck` with `hero_studio` (27 paintings) and metadata bundled locally; the 36 store packs (`316` paintings) + 2 legacy paid packs are split into **On-Demand Resources** (`205.32 MB` across `19` ODR datasets).
- **Fast `.pck`-only re-export (preserves custom Xcode project patches like `ODR.xcassets` / orientations):**
  ```bash
  /opt/homebrew/bin/godot --headless --path client-godot --export-pack "iOS" ../build-ios/Chalkin.pck
  ```
- **v1.0 Monetization & Universal iOS:** `MONETIZATION_ENABLED := true`, 100% ad-free (`FREE_AD_PACK_LIMIT := 0`), Universal `targeted_device_family=2` (`Portrait` on iPhone / `LandscapeLeft`/`Right` on iPad via `scripts/patch_ios_orientations.py`), with StoreKit 2 + `Chalkin.storekit` local testing verified on device.
- **Raw art folders:** `pipeline-python/batch_input/` and untracked files under `pipeline-python/raw_art/` are intentionally kept out of git; processed runtime assets under `client-godot/assets/packs/` are committed.
- **Headless exit warning:** Godot prints a benign `ERROR: 1–2 resources still in use at exit` warning during headless test shutdown.
- **Wire compatibility:** `party-server/`, `shared-schemas/`, and `pipeline-python/` retain `mystery_ink` references intentionally until server/protocol cleanup is requested.
