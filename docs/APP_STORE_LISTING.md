# Chalkin — App Store Listing & Launch Metadata

Ready-to-paste copy for **App Store Connect** (`com.omergruia.chalkin`, Universal iPhone & iPad).

---

## Core Listing Fields

| Field | Limit | Value |
|---|---:|---|
| **App Name** | 30 | `Chalkin: Cozy Paint by Number` *(29 chars)* |
| **Subtitle** | 30 | `No Ads · Calm Watercolor Art` *(28 chars)* |
| **Primary Category** | — | `Games` → `Casual` (or `Puzzle`) |
| **Secondary Category** | — | `Entertainment` (or `Lifestyle`) |
| **Age Rating** | — | `4+` (No violence, gambling, profanity, ads, or user-generated sharing) |
| **Price** | — | Free (with optional one-time In-App Purchases) |
| **Support URL** | — | `https://omergruia.github.io/Chalkin/` |
| **Privacy Policy URL** | — | `https://omergruia.github.io/Chalkin/privacy.html` |
| **Contact Email** | — | `theinformationaction@gmail.com` |

---

## Promotional Text *(170 chars max — editable anytime without a new build)*

> 31 free watercolor paintings, zero ads, and works 100% offline. Turn your own photos into private cozy paintings — or unlock all 345 artworks forever with Studio Pass.

*(169 chars)*

---

## Keywords *(100 chars max — comma-separated, no spaces)*

```
coloring,watercolor,cozy,relaxing,no ads,offline,photo,mindful,gouache,zen,ipad,adult,painting,calm
```

*(99 chars — avoids repeating "paint", "by", "number" already in App Name)*

---

## Description

```
Unwind with Chalkin — a calm, ad-free watercolor paint-by-number studio designed for iPhone and iPad.

No flashing banners, no timers, no interruptions. Just warm cotton paper textures, rich illustrated worlds, soothing acoustic soundscapes, and the quiet joy of watching your finished painting bloom to life.

• 100% AD-FREE & OFFLINE
Color anywhere — on a plane, in bed, or curled up on the couch. No account required, no tracking, and zero ads ever.

• AUTHENTIC WATERCOLOR REVEALS
Every painting begins as a handcrafted watercolor or gouache illustration. Tap numbered regions to fill them with soft washes, then stamp your wax seal to watch your work dissolve into the finished full-color artwork.

• TURN YOUR PHOTOS INTO PAINTINGS (100% PRIVATE)
Choose any photo from your library or snap one with your camera and turn it into a custom paint-by-number canvas in seconds. All image processing happens strictly on your device — your photos are never uploaded anywhere.

• 31 FREE STARTER PAINTINGS + 37 THEMED PACKS
Start right away with 31 free illustrations across Botanical, Cozy Spaces, Celestial, Portraits, Wildlife, and Travel. Want more? Pick individual themed packs ($0.99 each) or unlock everything forever with the one-time Chalkin Studio Pass ($9.99, no subscription, Family Sharing supported):
  - All 37 painting packages (314 additional paintings)
  - Unlimited Create from Photo
  - 6 daily free hints (up from 3)

• DESIGNED FOR QUIET FOCUS
  - Day & cozy Night Mode palettes
  - Gentle CoreHaptics tactile feedback
  - Optional magnifying loupe for tiny details
  - Wax-seal gallery framing
  - Save finished art or share smooth timelapse videos
```

---

## What's New (v1.0.0)

```
Welcome to Chalkin v1.0.0!
• 31 free illustrated watercolor paintings to start right away
• 37 themed add-on packs & one-time $9.99 Lifetime Studio Pass (no subscription)
• Universal iPhone (Portrait) and iPad (Landscape) layouts
• Private on-device Create from Photo studio
• CoreHaptics feedback, Night Mode, and timelapse video export
• 100% ad-free and offline
```

---

## In-App Purchases (`Chalkin.storekit` Reference)

Create all **38 Non-Consumable** products in App Store Connect with the exact IDs below:

| Product ID | Reference Name | Price | Family Sharing |
|---|---|---:|---|
| `com.omergruia.chalkin.studio_pass` | Chalkin Studio Pass | `$9.99` | **ON** |
| `com.omergruia.chalkin.pack.botanical_gardens` | Secret Gardens | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.cozy_retreats` | Cozy Retreats | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.wild_wander` | Wildlife & Wanderlust | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.starlight_reverie` | Starlight & Reverie | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.twilight_academia` | Twilight & Lanterns | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.pets` | Paws & Mischief | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.marine` | Deep Blue Sanctuary | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.fantasy` | Mythic Realms | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.clockwork` | Brass & Clockwork | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.desert_modern` | Desert Modern | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.winter_wonder` | Winter Hearth | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.sunlit_hilltowns` | Sunlit Hilltowns | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.grand_alpine_hotel` | Grand Alpine Hotel | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.cloudbound_isles` | Cloudbound Isles | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.hollow_creek` | Hollow Creek Village | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.coral_kingdom` | Coral Tea Kingdom | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.starlight_express` | Starlight Express | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.apollo_splashdown` | Apollo & Splashdown | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.abyssal_dome` | Abyssal Dome | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.sand_sarcophagus` | Sand & Sarcophagus | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.concrete_ivy` | Concrete & Ivy | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.sunbridge_terraces` | Sunbridge Terraces | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.canyon_trestle` | Canyon & Trestle | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.backlot_mirage` | Backlot & Mirage | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.marble_trireme` | Marble & Trireme | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.bastion_sail` | Bastion & Sail | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.rivet_span` | Rivet & Span | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.icebreaker_aurora` | Icebreaker & Aurora | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.funnel_promenade` | Funnel & Promenade | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.terrazzo_palm` | Terrazzo & Palm | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.indigo_tide` | Indigo & Tide | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.canvas_calliope` | Canvas & Calliope | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.neon_noir` | Neon & Noir | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.riviera_grand_prix` | Riviera Grand Prix | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.propeller_harbor` | Propeller & Harbor | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.mainframe_signal` | Mainframe & Signal | `$0.99` | Optional |
| `com.omergruia.chalkin.pack.surf_starburst` | Surf & Starburst | `$0.99` | Optional |

---

## Launch Offer: Buy 1 Pack, Get 1 Free *(first 30 days only)*

Runs for 30 days from `LaunchPromo.LAUNCH_PROMO_START_UTC` (UTC). Use the same wording everywhere, and remove it from the listing when the offer ends.

- **Rule:** every single painting pack bought during the offer earns one more pack of your choice, free, picked right after buying. Studio Pass is not part of the offer, and free packs (welcome gift or bonus) do not earn another one. Ends on the date shown in the Shop.
- **Promotional Text** (swap in for the 30 days, then restore the text above):

  > Launch offer: buy any painting pack and choose a second pack free, for a limited time. 31 free watercolor paintings, zero ads, fully offline.

  *(141 chars)*
- **What's New / Description line:** `Launch offer: buy 1 painting pack, get 1 free (your choice). Limited time; the end date is shown in the Shop.`
- **In-app copy (for reference):** banner "Launch offer: buy 1 pack, get 1 free" · "Ends <date>"; "+1 free" tag on packs that qualify; confirm dialog line "Launch offer: you'll also choose 1 pack free."; celebration button "Choose Your Free Pack"; store card "You have 1 free pack to choose".
- **App Review note** (add to the notes below while the offer runs): `During the launch offer, each single-pack purchase lets the user pick one additional pack for free right after buying. The free pack is granted locally (no extra IAP). The offer is only shown when a purchase really earns a free pack.`

---

## App Privacy ("Nutrition Label") Answers

- **Data Used to Track You:** **None**
- **Data Linked to You:** **None**
- **Data Not Linked to You:** **None**
- **Third-Party Analytics / Ads:** **None** (100% offline, on-device photo segmentation)

---

## App Review Notes *(Paste into App Store Connect → App Review Information)*

```
Chalkin is a 100% ad-free, offline watercolor paint-by-number app with no account or login required.

• Free content: 31 full illustrated paintings are playable immediately, plus 1 free custom photo painting and 3 free daily hints.
• In-App Purchases: All 38 products are Non-Consumable StoreKit 2 purchases (37 themed packs + a one-time $9.99 Chalkin Studio Pass that unlocks all packs, unlimited Create from Photo, and 6 daily free hints). Restore Purchases is available in the top-right corner of the Studio Shop tab.
• Photo & Camera privacy: Create from Photo uses PHPickerViewController / UIImagePickerController strictly for the single photo selected or captured by the user. All segmentation happens locally on-device with zero network uploads.
• Export compliance: Uses standard OS encryption only (ITSAppUsesNonExemptEncryption = false).
```

---

## Screenshot Capture Guide

### Required iPhone Screenshots (Portrait, `Omer’s iPhone` 14 Pro)
Drop raw PNGs into `marketing/raw_screenshots_iphone/`:
1. `01_library.png` — **Library** showing crisp 2-col watercolor cards (Camellia, Kumquat, Conservatory, Observatory Owl).
2. `02_coloring.png` — **Coloring canvas** mid-progress (30–60% filled) with a nice warm palette selected.
3. `03_reveal.png` — **Completed painting** with the finished watercolor reveal + compact bottom celebration banner.
4. `04_create_photo.png` — **Create Studio** showing your framed custom photo painting (*My luci* black cat looks great!).
5. `05_shop.png` — **Studio Shop** showing the gilded **$9.99 Chalkin Studio Pass** hero card + top packs.

### Refreshed iPad Screenshots (Landscape, `Omer’s iPad` Air 11" M3)
Drop raw PNGs into `marketing/raw_screenshots/` (replacing old Dec 19 shots):
1. `01_reveal2.png` — Full completed watercolor reveal (maximized 1× painting view!).
2. `02_coloring.png` — Active coloring view mid-progress showing the larger 1× painting between top corner pills.
3. `03_library.png` — Library grid showing 4-col watercolor cards & categories.
4. `04_shop.png` — Studio Shop with the **$9.99 Chalkin Studio Pass** hero card + themed packs.
5. `05_create_photo.png` — Create Studio with a framed custom photo painting.
6. `06_night.png` — a **Night Mode** painting shot (Daily is off for 1.0)

*(Tip: Turn on clean status bar time or Airplane Mode if you want ultra-clean top bars; no sensitive info visible.)*
