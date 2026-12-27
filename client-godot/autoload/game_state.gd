extends Node

signal theme_changed(is_night: bool)
signal settings_changed
## Emitted when the grant ledger changes or its first native read finishes.
## `ownership_changed` is true when settings_changed was emitted as well.
signal grants_changed(ownership_changed: bool)
## A ledger merge replaced this device's welcome gift with an earlier claim
## from another device. `old_lost` is true when the old pack is no longer owned.
signal welcome_gift_replaced(old_pack_id: String, new_pack_id: String, old_lost: bool)
## Same for a launch-promo bonus pick (keyed by the SKU that earned it).
signal bonus_pick_replaced(source_sku: String, old_pack_id: String, new_pack_id: String, old_lost: bool)
## StoreKit delivered ownership with no purchase result to go with it: a
## purchase that finished after the bridge timed out, an Ask to Buy approval,
## or a purchase from another device. Never emitted for the first entitlement
## snapshot after launch / reinstall or while a restore runs.
signal store_unlocked_late(skus: Array)

const GRANTS_DIR := "user://grants/"
const GRANT_LEDGER_PATH := "user://grants/ledger.json"
const GRANT_STATE_PATH := "user://grants/state.json"
## On iOS the gift is not offered until the Keychain/iCloud copy has been read,
## or this many seconds have passed, so a reinstall never flashes the offer.
const GRANT_NATIVE_READ_TIMEOUT_SEC := 4.0
## On a new device iCloud may not have delivered the ledger yet when the first
## native read answers ("kvs_pending"). The gift then waits for the first
## external iCloud update or this many seconds from launch. Once either has
## happened it is remembered, so later launches never wait (this also bounds
## the wait to one launch when the iCloud entitlement is missing).
const GRANT_ICLOUD_SYNC_TIMEOUT_SEC := 12.0

const SAVES_DIR := "user://saves/"
const SETTINGS_PATH := "user://settings.json"
const TIER1_CANVAS_IDS := ["ftue_sunlit_fern", "demo_conservatory_60"]
const DAILY_FREE_HINTS := 3
const STUDIO_PASS_DAILY_HINTS := 6
const STUDIO_PASS_SKU := "com.omergruia.chalkin.studio_pass"
const STUDIO_PASS_PRICE_USD := "$9.99"
const HINT_BUNDLES: Array[Dictionary] = [
	{"id": "hint_1", "count": 1, "price": 5, "title": "1 Hint", "tagline": "Quick refill"},
	{"id": "hint_5", "count": 5, "price": 20, "title": "5 Hints", "tagline": "Save 20%"},
	{"id": "hint_15", "count": 15, "price": 50, "title": "15 Hints", "tagline": "Best value · Save 33%"},
]
## Coins for finishing a pack's Grand Canvas.
const BOSS_REWARD := 150
## Sounds of a filled shape. Files: assets/audio/fill_<id>/, made by scripts/build_sounds.py.
const SOUND_SET_PRICE := 500
const SOUND_SETS: Array[Dictionary] = [
	{"id": "classic", "title": "Classic", "tagline": "Velvety marimba"},
	{"id": "kalimba", "title": "Kalimba", "tagline": "Warm metal tines"},
	{"id": "music_box", "title": "Music Box", "tagline": "Tiny and sparkling"},
	{"id": "soft_piano", "title": "Soft Piano", "tagline": "Felt on strings"},
	{"id": "rain_drops", "title": "Rain Drops", "tagline": "Drops in still water"},
]
const FREE_AD_PACK_LIMIT := 0
## 100% ad-free monetization model: priced packs + $9.99 Lifetime Studio Pass.
const MONETIZATION_ENABLED := true
const COMING_SOON_TEXT := "Coming Soon"
const FREE_CUSTOM_PHOTO_LIMIT := 1
const STORE_PAINTING_PACKS: Array[Dictionary] = [
	{
		"id": "pack_botanical_gardens",
		"title": "Secret Gardens",
		"subtitle": "14 botanical & conservatory paintings",
		"category": "Botanical",
		"style_tag": "Botanical Watercolor",
		"accent_hex": "#5A8A68",
		"iap_sku": "com.omergruia.chalkin.pack.botanical_gardens",
		"price_usd": "$0.99",
		"expected_count": 14,
	},
	{
		"id": "pack_cozy_retreats",
		"title": "Cozy Retreats",
		"subtitle": "17 sunlit rooms, cafés & quiet hideaways",
		"category": "Cozy Spaces",
		"style_tag": "Warm Studio Gouache",
		"accent_hex": "#B87A52",
		"iap_sku": "com.omergruia.chalkin.pack.cozy_retreats",
		"price_usd": "$0.99",
		"expected_count": 17,
	},
	{
		"id": "pack_wild_wander",
		"title": "Wildlife & Wanderlust",
		"subtitle": "13 woodland wildlife & iconic travel scenes",
		"category": "Wildlife",
		"style_tag": "Fieldbook Watercolor",
		"accent_hex": "#4B7A8C",
		"iap_sku": "com.omergruia.chalkin.pack.wild_wander",
		"price_usd": "$0.99",
		"expected_count": 13,
	},
	{
		"id": "pack_starlight_reverie",
		"title": "Starlight & Reverie",
		"subtitle": "12 celestial nights, portraits & courtyards",
		"category": "Portraits",
		"style_tag": "Luminous Ink & Wash",
		"accent_hex": "#6A5B8E",
		"iap_sku": "com.omergruia.chalkin.pack.starlight_reverie",
		"price_usd": "$0.99",
		"expected_count": 12,
	},
	{
		"id": "pack_pets",
		"title": "Paws & Mischief",
		"subtitle": "6 playful storybook pet paintings",
		"category": "Pets",
		"style_tag": "Storybook Gouache",
		"accent_hex": "#D97B54",
		"iap_sku": "com.omergruia.chalkin.pack.pets",
		"price_usd": "$0.99",
		"expected_count": 6,
	},
	{
		"id": "pack_marine",
		"title": "Deep Blue Sanctuary",
		"subtitle": "8 sunlit underwater marine paintings",
		"category": "Marine",
		"style_tag": "Sea-Glass Watercolor",
		"accent_hex": "#2D7A8C",
		"iap_sku": "com.omergruia.chalkin.pack.marine",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_fantasy",
		"title": "Mythic Realms",
		"subtitle": "6 gilded-frame fantasy & dreamscape paintings",
		"category": "Fantasy",
		"style_tag": "Gilded Storybook",
		"accent_hex": "#6D5B97",
		"iap_sku": "com.omergruia.chalkin.pack.fantasy",
		"price_usd": "$0.99",
		"expected_count": 6,
	},
	{
		"id": "pack_clockwork",
		"title": "Brass & Clockwork",
		"subtitle": "11 luminous steampunk observatory paintings",
		"category": "Clockwork",
		"style_tag": "Brass Watercolor",
		"accent_hex": "#B8843E",
		"iap_sku": "com.omergruia.chalkin.pack.clockwork",
		"price_usd": "$0.99",
		"expected_count": 11,
	},
	{
		"id": "pack_desert_modern",
		"title": "Desert Modern",
		"subtitle": "6 sunlit mid-century desert paintings",
		"category": "Desert Modern",
		"style_tag": "Sun-Bleached Gouache",
		"accent_hex": "#C9784E",
		"iap_sku": "com.omergruia.chalkin.pack.desert_modern",
		"price_usd": "$0.99",
		"expected_count": 6,
	},
	{
		"id": "pack_winter_wonder",
		"title": "Winter Hearth",
		"subtitle": "9 cozy holiday & snowy wonder paintings",
		"category": "Winter",
		"style_tag": "Fireside Watercolor",
		"accent_hex": "#3E6B5C",
		"iap_sku": "com.omergruia.chalkin.pack.winter_wonder",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_twilight_academia",
		"title": "Twilight & Lanterns",
		"subtitle": "16 moody nocturnal & lantern-lit paintings",
		"category": "Twilight",
		"style_tag": "Nocturnal Watercolor",
		"accent_hex": "#3B4A5E",
		"iap_sku": "com.omergruia.chalkin.pack.twilight_academia",
		"price_usd": "$0.99",
		"expected_count": 16,
	},
	{
		"id": "pack_sunlit_hilltowns",
		"title": "Sunlit Hilltowns",
		"subtitle": "9 breezy coastal & hillside watercolor paintings",
		"category": "Hilltowns",
		"style_tag": "Pastoral Watercolor",
		"accent_hex": "#4F8EB8",
		"iap_sku": "com.omergruia.chalkin.pack.sunlit_hilltowns",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_grand_alpine_hotel",
		"title": "Grand Alpine Hotel",
		"subtitle": "9 symmetrical pastel storybook paintings",
		"category": "Alpine Hotel",
		"style_tag": "Pastel Storybook",
		"accent_hex": "#C98C9B",
		"iap_sku": "com.omergruia.chalkin.pack.grand_alpine_hotel",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_cloudbound_isles",
		"title": "Cloudbound Isles",
		"subtitle": "8 floating sky-island fantasy paintings",
		"category": "Sky Isles",
		"style_tag": "Fantasy Gouache",
		"accent_hex": "#6699B8",
		"iap_sku": "com.omergruia.chalkin.pack.cloudbound_isles",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_hollow_creek",
		"title": "Hollow Creek Village",
		"subtitle": "8 cozy miniature woodland storybook paintings",
		"category": "Woodland",
		"style_tag": "Cozy Storybook",
		"accent_hex": "#B87846",
		"iap_sku": "com.omergruia.chalkin.pack.hollow_creek",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_coral_kingdom",
		"title": "Coral Tea Kingdom",
		"subtitle": "8 bright undersea fairytale paintings",
		"category": "Undersea",
		"style_tag": "Fairytale Reef",
		"accent_hex": "#45A1A8",
		"iap_sku": "com.omergruia.chalkin.pack.coral_kingdom",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_starlight_express",
		"title": "Starlight Railway",
		"subtitle": "8 dreamy night-sky railway paintings",
		"category": "Starlight",
		"style_tag": "Celestial Gouache",
		"accent_hex": "#4B4E82",
		"iap_sku": "com.omergruia.chalkin.pack.starlight_express",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_apollo_splashdown",
		"title": "Apollo & Splashdown",
		"subtitle": "7 vintage space-race paintings",
		"category": "Space Race",
		"style_tag": "Mission Watercolor",
		"accent_hex": "#C4643C",
		"iap_sku": "com.omergruia.chalkin.pack.apollo_splashdown",
		"price_usd": "$0.99",
		"expected_count": 7,
	},
	{
		"id": "pack_abyssal_dome",
		"title": "Abyssal Dome",
		"subtitle": "9 vintage deep-sea research paintings",
		"category": "Deep Sea",
		"style_tag": "Expedition Watercolor",
		"accent_hex": "#1F6F8B",
		"iap_sku": "com.omergruia.chalkin.pack.abyssal_dome",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_sand_sarcophagus",
		"title": "Sand & Sarcophagus",
		"subtitle": "8 vintage archaeological expedition paintings",
		"category": "Expedition",
		"style_tag": "Field-Journal Watercolor",
		"accent_hex": "#C08A45",
		"iap_sku": "com.omergruia.chalkin.pack.sand_sarcophagus",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_concrete_ivy",
		"title": "Concrete & Ivy",
		"subtitle": "8 peaceful reclaimed-by-nature paintings",
		"category": "Overgrown",
		"style_tag": "Overgrown Watercolor",
		"accent_hex": "#5F8557",
		"iap_sku": "com.omergruia.chalkin.pack.concrete_ivy",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_sunbridge_terraces",
		"title": "Sunbridge Terraces",
		"subtitle": "9 sunlit solarpunk city paintings",
		"category": "Solarpunk",
		"style_tag": "Solarpunk Watercolor",
		"accent_hex": "#D99A4E",
		"iap_sku": "com.omergruia.chalkin.pack.sunbridge_terraces",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_canyon_trestle",
		"title": "Canyon & Trestle",
		"subtitle": "7 wide-open western frontier paintings",
		"category": "Frontier",
		"style_tag": "Frontier Ink & Wash",
		"accent_hex": "#B4532F",
		"iap_sku": "com.omergruia.chalkin.pack.canyon_trestle",
		"price_usd": "$0.99",
		"expected_count": 7,
	},
	{
		"id": "pack_backlot_mirage",
		"title": "Backlot & Mirage",
		"subtitle": "8 golden-age film studio paintings",
		"category": "Film Backlot",
		"style_tag": "Silver-Screen Watercolor",
		"accent_hex": "#A8693F",
		"iap_sku": "com.omergruia.chalkin.pack.backlot_mirage",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_marble_trireme",
		"title": "Marble & Trireme",
		"subtitle": "9 classical Roman antiquity paintings",
		"category": "Antiquity",
		"style_tag": "Classical Watercolor",
		"accent_hex": "#A34A3A",
		"iap_sku": "com.omergruia.chalkin.pack.marble_trireme",
		"price_usd": "$0.99",
		"expected_count": 9,
	},
	{
		"id": "pack_bastion_sail",
		"title": "Bastion & Sail",
		"subtitle": "8 tall-ship and sea-fort paintings",
		"category": "Age of Sail",
		"style_tag": "Maritime Ink & Wash",
		"accent_hex": "#2F5D73",
		"iap_sku": "com.omergruia.chalkin.pack.bastion_sail",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_rivet_span",
		"title": "Rivet & Span",
		"subtitle": "6 Art Deco bridge and dam paintings",
		"category": "Engineering",
		"style_tag": "Blueprint Watercolor",
		"accent_hex": "#B5432F",
		"iap_sku": "com.omergruia.chalkin.pack.rivet_span",
		"price_usd": "$0.99",
		"expected_count": 6,
	},
	{
		"id": "pack_icebreaker_aurora",
		"title": "Icebreaker & Aurora",
		"subtitle": "8 polar research expedition paintings",
		"category": "Polar",
		"style_tag": "Polar Watercolor",
		"accent_hex": "#D2603A",
		"iap_sku": "com.omergruia.chalkin.pack.icebreaker_aurora",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_funnel_promenade",
		"title": "Funnel & Promenade",
		"subtitle": "8 grand ocean-liner paintings",
		"category": "Ocean Liner",
		"style_tag": "Voyage Watercolor",
		"accent_hex": "#9C3B32",
		"iap_sku": "com.omergruia.chalkin.pack.funnel_promenade",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_terrazzo_palm",
		"title": "Terrazzo & Palm",
		"subtitle": "8 pastel modernist architecture paintings",
		"category": "Modernist",
		"style_tag": "Pastel Gouache",
		"accent_hex": "#E08A6B",
		"iap_sku": "com.omergruia.chalkin.pack.terrazzo_palm",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_indigo_tide",
		"title": "Indigo & Tide",
		"subtitle": "7 Japanese woodblock-style water paintings",
		"category": "Woodblock",
		"style_tag": "Woodblock Indigo",
		"accent_hex": "#2F4F7A",
		"iap_sku": "com.omergruia.chalkin.pack.indigo_tide",
		"price_usd": "$0.99",
		"expected_count": 7,
	},
	{
		"id": "pack_canvas_calliope",
		"title": "Canvas & Calliope",
		"subtitle": "7 vintage traveling-circus paintings",
		"category": "Circus",
		"style_tag": "Big-Top Watercolor",
		"accent_hex": "#B84A4F",
		"iap_sku": "com.omergruia.chalkin.pack.canvas_calliope",
		"price_usd": "$0.99",
		"expected_count": 7,
	},
	{
		"id": "pack_neon_noir",
		"title": "Neon & Noir",
		"subtitle": "8 rainy jazz-age city paintings",
		"category": "Noir",
		"style_tag": "Midnight Ink & Wash",
		"accent_hex": "#8A5A2B",
		"iap_sku": "com.omergruia.chalkin.pack.neon_noir",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_riviera_grand_prix",
		"title": "Riviera Grand Prix",
		"subtitle": "8 vintage coastal racing paintings",
		"category": "Motor Racing",
		"style_tag": "Riviera Watercolor",
		"accent_hex": "#C8372D",
		"iap_sku": "com.omergruia.chalkin.pack.riviera_grand_prix",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
	{
		"id": "pack_propeller_harbor",
		"title": "Propeller & Harbor",
		"subtitle": "7 golden-age aviation paintings",
		"category": "Aviation",
		"style_tag": "Aviator Watercolor",
		"accent_hex": "#5B7F95",
		"iap_sku": "com.omergruia.chalkin.pack.propeller_harbor",
		"price_usd": "$0.99",
		"expected_count": 7,
	},
	{
		"id": "pack_surf_starburst",
		"title": "Surf & Starburst",
		"subtitle": "8 retro beach-town paintings",
		"category": "Surf Coast",
		"style_tag": "Seaside Watercolor",
		"accent_hex": "#4FA7A0",
		"iap_sku": "com.omergruia.chalkin.pack.surf_starburst",
		"price_usd": "$0.99",
		"expected_count": 8,
	},
]

const LIGHT_TOKENS := {
	"bg": Color("#F5F0E6"),
	"surface": Color("#FAF7F2"),
	"surface_alt": Color("#EFE8DA"),
	"paper_rgb": Vector3(0.988, 0.980, 0.969),
	"text": Color("#241F1A"),
	"text_muted": Color("#6E655B"),
	"accent": Color("#3D5A80"),
	"border": Color("#D9CEBE"),
	"ink": Color("#2B2521"),
}

const NIGHT_TOKENS := {
	"bg": Color("#1E1B18"),
	"surface": Color("#2A2521"),
	"surface_alt": Color("#36302B"),
	"paper_rgb": Vector3(0.918, 0.894, 0.855),
	"text": Color("#F4EFE6"),
	"text_muted": Color("#B8AEA2"),
	"accent": Color("#6B9AC4"),
	"border": Color("#463E37"),
	"ink": Color("#2B2521"),
}

var night_mode: bool = false:
	set(v):
		if night_mode != v:
			night_mode = v
			# Silent while loading or resetting; reset_all_progress emits once at the end.
			if not _is_loading_settings:
				theme_changed.emit(night_mode)
				settings_changed.emit()
			save_settings()

var reduced_motion: bool = false:
	set(v):
		if reduced_motion != v:
			reduced_motion = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

## Until the player uses the switch, Night Mode and Gentle Motion follow the device.
var night_mode_from_ios: bool = true
var reduced_motion_from_ios: bool = true

## Everything about an eighth larger: text, buttons and pictures alike.
var larger_text: bool = false:
	set(v):
		if larger_text != v:
			larger_text = v
			if is_inside_tree():
				UITheme.apply_text_size(get_tree(), v)
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var colorblind_symbols: bool = false:
	set(v):
		if colorblind_symbols != v:
			colorblind_symbols = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var palette_on_right: bool = true:
	set(v):
		if palette_on_right != v:
			palette_on_right = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

const UNMUTE_FALLBACK_VOLUME := 50

var muted: bool = false:
	set(v):
		if muted != v:
			muted = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var ambient_enabled: bool = true:
	set(v):
		if ambient_enabled != v:
			ambient_enabled = v
			if not _is_loading_settings:
				if not v and music_volume != 0:
					music_volume = 0
					return
				if v and music_volume == 0:
					music_volume = 100
					return
				settings_changed.emit()
			save_settings()

var music_volume: int = 100:
	set(v):
		var clamped := clampi(v, 0, 100)
		if music_volume != clamped:
			music_volume = clamped
			if not _is_loading_settings:
				if (clamped > 0) != ambient_enabled:
					ambient_enabled = clamped > 0
					return
				settings_changed.emit()
			save_settings()

var sound_volume: int = 100:
	set(v):
		var clamped := clampi(v, 0, 100)
		if sound_volume != clamped:
			sound_volume = clamped
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()


## Sets sound_volume (and optionally clears muted) with a single save and signal.
func set_sound_volume(v: int, unmute: bool = false) -> void:
	var clamped := clampi(v, 0, 100)
	var changed := false
	var was_loading := _is_loading_settings
	_is_loading_settings = true
	if sound_volume != clamped:
		sound_volume = clamped
		changed = true
	if unmute and muted:
		muted = false
		changed = true
	_is_loading_settings = was_loading
	if changed:
		if not _is_loading_settings:
			settings_changed.emit()
		save_settings()

var haptics_enabled: bool = true:
	set(v):
		if haptics_enabled != v:
			haptics_enabled = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var magnifying_loupe_enabled: bool = false:
	set(v):
		if magnifying_loupe_enabled != v:
			magnifying_loupe_enabled = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var fade_buttons_enabled: bool = true:
	set(v):
		if fade_buttons_enabled != v:
			fade_buttons_enabled = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var hide_completed_canvases: bool = false:
	set(v):
		if hide_completed_canvases != v:
			hide_completed_canvases = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var ftue_completed: bool = false:
	set(v):
		if ftue_completed != v:
			ftue_completed = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var ftue_seen: bool = false:
	set(v):
		if ftue_seen != v:
			ftue_seen = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

## The "Stuck? Tap the bulb" tip was shown, or the player found the bulb alone.
var bulb_tip_done: bool = false:
	set(v):
		if bulb_tip_done != v:
			bulb_tip_done = v
			save_settings()

## How often the Apple Pencil tip was shown (iPad only). At the limit it stays away; a
## player who paints with a Pencil goes straight there.
const PENCIL_TIP_TIMES := 3
var pencil_tips_shown: int = 0:
	set(v):
		if pencil_tips_shown != v:
			pencil_tips_shown = v
			save_settings()

var unlock_early: bool = false:
	set(v):
		if unlock_early != v:
			unlock_early = v
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()

var completed_canvases: Dictionary = {}
var completed_reward_claimed: Dictionary = {}
var unlocked_mixes_by_canvas: Dictionary = {}
var newly_completed_canvas_id: String = ""
var selected_canvas_dir: String = "res://assets/mock_canvases/ftue_sunlit_fern"
var last_home_pack_id: String = ""
## Session only (never saved): where Home was when a painting opened, so Back returns there.
var home_return_state: Dictionary = {}
var atlas_entered_this_session: bool = false
var last_canvas_dir: String = ""
var last_canvas_title: String = ""
var apple_signin_enabled: bool = false
var ads_enabled: bool = false
var display_name: String = "Botanist"
var palette_stamps: int = 0
var active_daily_mode: bool = false
var active_daily_date: String = ""
var active_daily_theme: String = ""
var active_daily_canvas_id: String = ""
var owned_packs: Array[String] = ["starter_conservatory"]
var ad_unlocked_pack_ids: Array[String] = []
const REVIEW_PROMPT_MILESTONES: Array[int] = [2, 5]

var studio_pass_owned: bool = false
var store_prices: Dictionary = {}
var last_restore_changed: bool = false
var custom_photos_created_count: int = 0
var last_review_prompt_count: int = 0
var reminders_enabled: bool = false
## Chalkin has asked once; after that only the switch in Settings turns reminders on.
var reminders_asked: bool = false
## Studio Pass: keep every pack on the device, and whether that was asked.
var offline_all: bool = false
var offline_all_asked: bool = false
var active_swatch_tray: String = "conservatory"
## Bought with coins; Classic is everyone's and is not listed.
var owned_sounds: Array[String] = []
var active_sound: String = "classic"
## Finished packs whose gold frame was already shown for the first time.
var framed_packs: Dictionary = {}
## Painting ids the player hearted. Unknown ids are kept for newer versions.
var favorites: Array[String] = []
var gilded_explorer: bool = false
var coins: int = 20:
	set(v):
		var clamped := maxi(0, v)
		if coins != clamped:
			coins = clamped
			if not _is_loading_settings:
				settings_changed.emit()
			save_settings()
var daily_free_hints_date: String = ""
var daily_free_hints_used: int = 0
var extra_hints: int = 0
var pending_open_shop: bool = false
## Session only (never saved): set by Next Painting when the next painting must be downloaded first.
var pending_open_canvas: Dictionary = {}
var _debug_date_override: String = ""
var unlocked_canvases: Dictionary = {}
var coin_reward_claimed: Dictionary = {}
var daily_completed_dates: Dictionary = {}
var active_daily_calendar_date: String = ""
var daily_enabled: bool = false
## The Daily tab (today's picture and calendar) is off until there is a content
## plan for it: the free paintings repeat every month.
var daily_studio_enabled: bool = false
var party_enabled: bool = false
var packs_store_enabled: bool = false
var mixing_enabled: bool = false
var all_worlds_unlocked_for_preview: bool = true
var _is_loading_settings: bool = false
var _paper_grain_texture: Texture2D = null
## Grant ledger (see grant_ledger.gd). Survives Reset Progress.
var grant_ledger: Dictionary = {"v": 1, "bonus": {}}
var _granted_set: Dictionary = {}
var _grant_ledger_ready: bool = false
var welcome_gift_popup_shown: bool = false
## Test hook: overrides the clock used for claimed_at (Unix seconds, 0 = real time).
var grant_clock_override: int = 0
## Persisted: the first iCloud sync was seen, or waiting for it timed out once.
var icloud_initial_sync_done: bool = false
var _grant_native_replied: bool = false
## Test hook: how many times the merged ledger was (or on iOS would be) sent to native.
var _grant_push_count: int = 0
## Launch promo (see launch_promo.gd): StoreKit originalPurchaseDate (Unix
## seconds) per owned single-pack SKU. Saved in user://grants/state.json so an
## earned pick survives restarts, the promo ending and being offline; StoreKit
## resends it after a reinstall. Survives Reset Progress.
var promo_purchase_dates: Dictionary = {}
## Test hooks: a fixed window ({"start", "end"}, or {"off": true}) and clock.
var promo_window_override: Dictionary = {}
var promo_clock_override: int = 0
## The first StoreKit entitlement snapshot of this launch was handled.
var _storekit_snapshot_seen: bool = false
var _next_snapshot_initial: bool = false
## SKUs in the latest StoreKit snapshot this session (plus purchases since).
## Once a snapshot was seen, a SKU missing from it (refunded while the app was
## closed) earns no pick.
var _storekit_current_skus: Dictionary = {}
## SKUs whose unlock was celebrated this session (never celebrate twice).
var celebrated_unlock_skus: Dictionary = {}
## Purchases are not progress: Reset Progress keeps them, like the grant ledger.
const _RESET_KEEP_VARS := ["owned_packs", "studio_pass_owned", "_is_loading_settings", "_paper_grain_texture", "grant_ledger", "_granted_set", "_grant_ledger_ready", "welcome_gift_popup_shown", "grant_clock_override", "icloud_initial_sync_done", "_grant_native_replied", "_grant_push_count", "promo_purchase_dates", "promo_window_override", "promo_clock_override", "_storekit_snapshot_seen", "_next_snapshot_initial", "_storekit_current_skus", "celebrated_unlock_skus", "store_prices", "offline_all", "offline_all_asked"]


func choose_night_mode(on: bool) -> void:
	night_mode_from_ios = false
	if night_mode == on:
		save_settings()
	night_mode = on


func choose_reduced_motion(on: bool) -> void:
	reduced_motion_from_ios = false
	if reduced_motion == on:
		save_settings()
	reduced_motion = on


func follow_device_look(dark: bool) -> void:
	if night_mode_from_ios:
		night_mode = dark


func follow_device_motion(reduce: bool) -> void:
	if reduced_motion_from_ios:
		reduced_motion = reduce


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_read_device_look()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not _is_loading_settings:
			save_settings()


func _ready() -> void:
	UITheme.configure_device_viewport(get_tree())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	load_settings()
	_read_device_look()
	load_grant_ledger()
	call_deferred("_connect_ios_iap")


func _read_device_look() -> void:
	if OS.get_name() == "iOS" and DisplayServer.is_dark_mode_supported():
		follow_device_look(DisplayServer.is_dark_mode())


func _connect_ios_iap() -> void:
	var bridge := get_node_or_null("/root/IOSBridge")
	if bridge == null:
		return
	if bridge.has_signal("iap_products_loaded") and not bridge.iap_products_loaded.is_connected(_on_iap_products_loaded):
		bridge.iap_products_loaded.connect(_on_iap_products_loaded)
	if bridge.has_signal("iap_entitlements_updated") and not bridge.iap_entitlements_updated.is_connected(_on_iap_entitlements_updated):
		bridge.iap_entitlements_updated.connect(_on_iap_entitlements_updated)
	if bridge.has_signal("iap_restore_result") and not bridge.iap_restore_result.is_connected(_on_iap_restore_result):
		bridge.iap_restore_result.connect(_on_iap_restore_result)
	if bridge.has_signal("iap_entitlements_info") and not bridge.iap_entitlements_info.is_connected(_on_iap_entitlements_info):
		bridge.iap_entitlements_info.connect(_on_iap_entitlements_info)
	if bridge.has_signal("iap_purchase_date") and not bridge.iap_purchase_date.is_connected(_on_iap_purchase_date):
		bridge.iap_purchase_date.connect(_on_iap_purchase_date)
	if bridge.has_signal("iap_purchase_late") and not bridge.iap_purchase_late.is_connected(_on_iap_purchase_late):
		bridge.iap_purchase_late.connect(_on_iap_purchase_late)
	if bridge.has_signal("grant_ledger_received") and not bridge.grant_ledger_received.is_connected(apply_remote_grant_ledger):
		bridge.grant_ledger_received.connect(apply_remote_grant_ledger)
	if OS.get_name() == "iOS" and bridge.has_method("request_grant_ledger_read") and not _grant_ledger_ready:
		bridge.request_grant_ledger_read()
		get_tree().create_timer(GRANT_NATIVE_READ_TIMEOUT_SEC).timeout.connect(_on_grant_native_read_timeout)
		get_tree().create_timer(GRANT_ICLOUD_SYNC_TIMEOUT_SEC).timeout.connect(_on_icloud_sync_timeout)
	if OS.get_name() == "iOS" and bridge.has_method("fetch_iap_products"):
		bridge.fetch_iap_products(get_all_iap_skus())


func _on_iap_products_loaded(prices: Dictionary) -> void:
	var changed := false
	for k in prices.keys():
		var sku := str(k)
		var val := str(prices[k])
		if not sku.is_empty() and not val.is_empty() and str(store_prices.get(sku, "")) != val:
			store_prices[sku] = val
			changed = true
	if changed:
		settings_changed.emit()


func _on_iap_entitlements_updated(owned_skus: Array, revoked_skus: Array = []) -> void:
	var before := _accessible_skus()
	_storekit_current_skus.clear()
	for raw in owned_skus:
		_storekit_current_skus[str(raw)] = true
	for raw in revoked_skus:
		_storekit_current_skus.erase(str(raw))
	apply_storekit_entitlements(owned_skus, false)
	if not revoked_skus.is_empty():
		revoke_storekit_skus(revoked_skus)
	var first := not _storekit_snapshot_seen or _next_snapshot_initial
	_storekit_snapshot_seen = true
	_next_snapshot_initial = false
	if first or _is_restore_in_flight():
		return
	var newly: Array = []
	for sku in _accessible_skus().keys():
		if not before.has(sku) and owned_skus.has(sku):
			newly.append(sku)
	if not newly.is_empty():
		newly.sort()
		store_unlocked_late.emit(newly)


## Sent by the bridge just before `iap_entitlements_updated` / a restore result.
func _on_iap_entitlements_info(purchase_dates: Dictionary, initial: bool) -> void:
	if initial:
		_next_snapshot_initial = true
	record_promo_purchase_dates(purchase_dates)


func _on_iap_purchase_date(sku: String, purchased_at: int) -> void:
	_storekit_current_skus[sku] = true
	record_promo_purchase_dates({sku: purchased_at})


## A purchase result that arrived after the bridge gave up waiting.
func _on_iap_purchase_late(sku: String) -> void:
	_storekit_current_skus[sku] = true
	var newly := false
	if sku == STUDIO_PASS_SKU:
		newly = unlock_studio_pass()
	else:
		var pid := _pack_id_for_sku(sku)
		if pid.is_empty():
			return
		var had := has_store_pack(pid)
		unlock_store_pack_with_iap(sku)
		newly = not had and has_store_pack(pid)
	if newly:
		store_unlocked_late.emit([sku])


func _is_restore_in_flight() -> bool:
	var bridge := get_node_or_null("/root/IOSBridge")
	return bridge != null and bridge.has_method("is_restore_in_flight") and bool(bridge.call("is_restore_in_flight"))


## SKUs the player can use right now (Studio Pass, and packs by their SKU).
func _accessible_skus() -> Dictionary:
	var out := {}
	if studio_pass_owned:
		out[STUDIO_PASS_SKU] = true
	for pack in get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var sku := str(pack.get("iap_sku", ""))
		if not sku.is_empty() and (owned_packs.has(pid) or _granted_set.has(pid)):
			out[sku] = true
	return out


func _on_iap_restore_result(status: String, owned_skus: Array) -> void:
	if status == "ok":
		for raw in owned_skus:
			_storekit_current_skus[str(raw)] = true
		last_restore_changed = apply_storekit_entitlements(owned_skus, false)
	else:
		last_restore_changed = false


## Erases all local progress (saves, custom photos, thumbnails, coins, unlocks, settings)
## and returns every GameState variable to its default, as on a fresh install.
## Purchases, gift and bonus packs are kept, and so are bundled/downloaded art packs.
func reset_all_progress() -> void:
	# The grant ledger is not progress: gift and bonus packs come back and the
	# gift cannot be claimed again.
	# "exports" must keep its inode: the native plugin watches that folder by fd
	# and never re-opens it, so recreating it breaks every native request.
	_wipe_user_dir("user://", ["packs", "logs", "shader_cache", "vulkan", "grants", "exports"])
	_clear_exports_private_files()
	var scr: Script = get_script()
	var fresh: Object = scr.new()
	_is_loading_settings = true
	for p in scr.get_script_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var n: String = str(p["name"])
		if _RESET_KEEP_VARS.has(n):
			continue
		var d: Variant = fresh.get(n)
		if d == null and typeof(get(n)) != TYPE_NIL and typeof(get(n)) != TYPE_OBJECT:
			continue
		if d is Array or d is Dictionary:
			d = d.duplicate(true)
		set(n, d)
	_is_loading_settings = false
	if fresh is Node:
		(fresh as Node).free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://custom_canvases/"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://exports/"))
	save_settings()
	_save_grant_files()
	var ac := get_node_or_null("/root/AssetCache")
	if ac != null and ac.has_method("invalidate_custom_cache"):
		ac.invalidate_custom_cache()
	var net := get_node_or_null("/root/NetworkClient")
	if net != null and net.has_method("reset_local_session"):
		net.reset_local_session()
	settings_changed.emit()


## Removes the player's own files from user://exports (framed pictures, videos,
## frame folders, the last photo preview) but keeps the folder itself and the
## dot-file IPC requests/replies the native plugin may still be exchanging.
func _clear_exports_private_files() -> void:
	var exports_path := "user://exports"
	var dir := DirAccess.open(exports_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		var sub_path := exports_path.path_join(sub)
		_wipe_user_dir(sub_path, [])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sub_path))
	for f in dir.get_files():
		if not f.begins_with("."):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(exports_path.path_join(f)))
	var preview := exports_path.path_join(".photo_preview.jpg")
	if FileAccess.file_exists(preview):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(preview))


func _wipe_user_dir(path: String, keep_top_level: Array) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if path == "user://" and keep_top_level.has(sub):
			continue
		var sub_path := path.path_join(sub)
		_wipe_user_dir(sub_path, keep_top_level)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sub_path))
	for f in dir.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(f)))


func get_tokens() -> Dictionary:
	return NIGHT_TOKENS if night_mode else LIGHT_TOKENS


func get_paper_base_rgb() -> Vector3:
	return get_tokens()["paper_rgb"]


func get_paper_grain_texture() -> Texture2D:
	if _paper_grain_texture != null:
		return _paper_grain_texture
	const PAPER_PATH := "res://assets/textures/cold_press_paper.png"
	if ResourceLoader.exists(PAPER_PATH):
		var loaded := ResourceLoader.load(PAPER_PATH) as Texture2D
		if loaded != null:
			_paper_grain_texture = loaded
			return _paper_grain_texture
	if FileAccess.file_exists(PAPER_PATH):
		var bytes := FileAccess.get_file_as_bytes(PAPER_PATH)
		if not bytes.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
				img.generate_mipmaps()
				_paper_grain_texture = ImageTexture.create_from_image(img)
				return _paper_grain_texture
	# Minimal neutral cotton fallback if asset is missing in an isolated test harness
	var fallback := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	fallback.fill(Color(0.5, 0.5, 0.5, 1.0))
	fallback.generate_mipmaps()
	_paper_grain_texture = ImageTexture.create_from_image(fallback)
	return _paper_grain_texture


func get_save_path(canvas_id: String, mode: String = "paint_by_number") -> String:
	var safe_id := canvas_id.validate_filename()
	var safe_mode := mode.validate_filename()
	return "%s%s__%s.json" % [SAVES_DIR, safe_id, safe_mode]


func _write_json_atomic(path: String, json_str: String) -> Error:
	var tmp_path := path + ".tmp"
	var bak_path := path + ".bak"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(json_str)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return write_err
	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := ProjectSettings.globalize_path(bak_path)
	if FileAccess.file_exists(path):
		# Keep last known-good file as .bak before replacing
		DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_path, abs_bak)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if rename_err != OK:
		# Best-effort restore if rename failed
		if FileAccess.file_exists(bak_path) and not FileAccess.file_exists(path):
			DirAccess.rename_absolute(abs_bak, abs_path)
		return rename_err
	return OK


func _read_json_dict_with_backup(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var text := file.get_as_text()
		file.close()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			return parsed
	return {}


func save_submission_state(canvas_id: String, state: Dictionary, mode: String = "") -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVES_DIR))
	var resolved_mode := mode if not mode.is_empty() else str(state.get("mode", "paint_by_number"))
	var path := get_save_path(canvas_id, resolved_mode)
	return _write_json_atomic(path, JSON.stringify(state))


func load_submission_state(canvas_id: String, mode: String = "paint_by_number") -> Dictionary:
	var path := get_save_path(canvas_id, mode)
	return _read_json_dict_with_backup(path)


func merge_remote_state(canvas_id: String, mode: String, remote_state: Dictionary) -> Dictionary:
	var local_state := load_submission_state(canvas_id, mode)
	var merged := SaveSync.merge_states(local_state, remote_state, mode)
	save_submission_state(canvas_id, merged, mode)
	return merged


func set_canvas_completion(canvas_id: String, percent: float) -> void:
	var clamped := clampf(percent, 0.0, 1.0)
	var prev := float(completed_canvases.get(canvas_id, 0.0))
	if absf(clamped - prev) > 0.0005 or not completed_canvases.has(canvas_id):
		completed_canvases[canvas_id] = clamped
		settings_changed.emit()
		save_settings()


func get_canvas_completion(canvas_id: String) -> float:
	return clampf(float(completed_canvases.get(canvas_id, 0.0)), 0.0, 1.0)


func get_tier1_completion_count() -> int:
	var count := 0
	for cid in TIER1_CANVAS_IDS:
		if get_canvas_completion(cid) >= 0.999:
			count += 1
	return count


func is_tier2_recommended_unlocked() -> bool:
	return unlock_early or get_tier1_completion_count() >= 2


func unlock_canvas_mix(canvas_id: String, palette_idx: int) -> void:
	var arr: Array = unlocked_mixes_by_canvas.get(canvas_id, [])
	if not arr.has(palette_idx):
		arr.append(palette_idx)
		unlocked_mixes_by_canvas[canvas_id] = arr
		save_settings()


func is_canvas_mix_unlocked(canvas_id: String, palette_idx: int) -> bool:
	var arr: Array = unlocked_mixes_by_canvas.get(canvas_id, [])
	return arr.has(palette_idx)


func add_palette_stamps(delta: int) -> void:
	if delta == 0:
		return
	palette_stamps = maxi(0, palette_stamps + delta)
	settings_changed.emit()
	save_settings()


func set_display_name(new_name: String) -> void:
	var cleaned := new_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Botanist"
	if display_name != cleaned:
		display_name = cleaned
		settings_changed.emit()
		save_settings()


func has_pack(pack_id: String) -> bool:
	return owned_packs.has(pack_id) or _granted_set.has(pack_id)


func get_canvas_completion_reward(region_count: int, is_boss: bool = false) -> int:
	if is_boss:
		return BOSS_REWARD
	if region_count <= 48:
		return 15
	if region_count <= 95:
		return 25
	return 40


func is_canvas_locked(canvas_id: String, order_index: int) -> bool:
	if order_index < 6:
		return false
	if bool(unlocked_canvases.get(canvas_id, false)):
		return false
	if bool(completed_reward_claimed.get(canvas_id, false)) or bool(coin_reward_claimed.get(canvas_id, false)):
		return false
	if get_canvas_completion(canvas_id) > 0.0:
		return false
	return true


func get_canvas_unlock_cost(region_count: int) -> int:
	return 25 if region_count <= 95 else 35


func award_completion_coins(canvas_id: String, region_count: int, is_boss: bool = false) -> int:
	if canvas_id.is_empty():
		return 0
	if bool(coin_reward_claimed.get(canvas_id, false)):
		return 0
	coin_reward_claimed[canvas_id] = true
	var reward := get_canvas_completion_reward(region_count, is_boss)
	coins += reward
	return reward


func get_local_date_string() -> String:
	if not _debug_date_override.is_empty():
		return _debug_date_override
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.get("year", 1970)), int(d.get("month", 1)), int(d.get("day", 1))]


func _ensure_daily_hints_current() -> void:
	var today := get_local_date_string()
	if daily_free_hints_date != today:
		daily_free_hints_date = today
		daily_free_hints_used = 0


func get_daily_free_hints_limit() -> int:
	return STUDIO_PASS_DAILY_HINTS if studio_pass_owned else DAILY_FREE_HINTS


func get_free_hints_remaining() -> int:
	_ensure_daily_hints_current()
	return maxi(0, get_daily_free_hints_limit() - daily_free_hints_used)


func get_total_hints_remaining() -> int:
	return get_free_hints_remaining() + maxi(0, extra_hints)


func get_hint_bundle(bundle_id: String) -> Dictionary:
	for b in HINT_BUNDLES:
		if str(b.get("id", "")) == bundle_id:
			return b
	return {}


func consume_hint() -> bool:
	_ensure_daily_hints_current()
	if daily_free_hints_used < get_daily_free_hints_limit():
		daily_free_hints_used += 1
		settings_changed.emit()
		save_settings()
		return true
	if extra_hints > 0:
		extra_hints -= 1
		settings_changed.emit()
		save_settings()
		return true
	return false


func buy_hint_bundle(bundle_id: String) -> bool:
	var bundle := get_hint_bundle(bundle_id)
	if bundle.is_empty():
		return false
	var price := int(bundle.get("price", 0))
	var count := int(bundle.get("count", 0))
	if price <= 0 or count <= 0 or coins < price:
		return false
	extra_hints += count
	coins -= price
	return true


func has_sound(sound_id: String) -> bool:
	return sound_id == "classic" or owned_sounds.has(sound_id)


func _is_sound(sound_id: String) -> bool:
	return SOUND_SETS.any(func(d: Dictionary) -> bool: return d["id"] == sound_id)


## Buys a coloring sound and switches to it.
func buy_sound(sound_id: String) -> bool:
	if not _is_sound(sound_id) or has_sound(sound_id) or coins < SOUND_SET_PRICE:
		return false
	owned_sounds.append(sound_id)
	active_sound = sound_id
	coins -= SOUND_SET_PRICE # saves and tells everyone
	return true


func set_active_sound(sound_id: String) -> bool:
	if not _is_sound(sound_id) or not has_sound(sound_id):
		return false
	if active_sound != sound_id:
		active_sound = sound_id
		settings_changed.emit()
		save_settings()
	return true


func mark_pack_framed(pack_id: String) -> void:
	framed_packs[pack_id] = true
	save_settings()


func is_favorite(canvas_id: String) -> bool:
	return not canvas_id.is_empty() and favorites.has(canvas_id)


func set_favorite(canvas_id: String, on: bool) -> bool:
	if canvas_id.is_empty():
		return false
	var changed := false
	if on:
		if not favorites.has(canvas_id):
			favorites.append(canvas_id)
			changed = true
	else:
		var idx := favorites.find(canvas_id)
		if idx >= 0:
			favorites.remove_at(idx)
			changed = true
	if changed:
		if not _is_loading_settings:
			settings_changed.emit()
		save_settings()
	return changed


func toggle_favorite(canvas_id: String) -> bool:
	var next := not is_favorite(canvas_id)
	set_favorite(canvas_id, next)
	return next


func unlock_canvas_with_coins(canvas_id: String, region_count: int) -> bool:
	if canvas_id.is_empty() or unlocked_canvases.has(canvas_id):
		return false
	var cost := get_canvas_unlock_cost(region_count)
	if coins < cost:
		return false
	unlocked_canvases[canvas_id] = true
	coins -= cost
	return true


func unlock_canvas_with_ad(canvas_id: String) -> void:
	if canvas_id.is_empty():
		return
	unlocked_canvases[canvas_id] = true
	settings_changed.emit()
	save_settings()


func get_available_swatch_trays() -> Array[Dictionary]:
	return [
		{
			"id": "conservatory",
			"name": "Conservatory Botanical",
			"unlocked": true,
			"unlock_hint": "Free · Always Unlocked",
			"swatches": ["#E07A5F", "#81B29A", "#F2CC8F", "#577590"],
		},
		{
			"id": "watercolor_dusk",
			"name": "Watercolor Dusk",
			"unlocked": palette_stamps >= 5,
			"unlock_hint": "Unlocked" if palette_stamps >= 5 else "Unlock at 5 Stamps",
			"swatches": ["#C97B84", "#8F6D8E", "#D8A48F", "#4A5878"],
		},
		{
			"id": "celestial",
			"name": "Celestial Brass",
			"unlocked": has_pack("paid_brass_observatory"),
			"unlock_hint": "Unlocked" if has_pack("paid_brass_observatory") else "Requires Brass Observatory",
			"swatches": ["#D4AF37", "#3D5A80", "#8D99AE", "#1D2D44"],
		},
		{
			"id": "archipelago",
			"name": "Lantern Archipelago",
			"unlocked": has_pack("paid_lantern_archipelago"),
			"unlock_hint": "Unlocked" if has_pack("paid_lantern_archipelago") else "Requires Lantern Archipelago",
			"swatches": ["#E76F51", "#2A9D8F", "#E9C46A", "#264653"],
		},
		{
			"id": "prism_archive",
			"name": "Prism Archive",
			"unlocked": palette_stamps >= 45,
			"unlock_hint": "Unlocked" if palette_stamps >= 45 else "Unlock at 45 Stamps",
			"swatches": ["#D64550", "#3D8B7A", "#E2B144", "#4A6FA5"],
		},
	]


func set_active_swatch_tray(tray_id: String) -> bool:
	for tray in get_available_swatch_trays():
		if str(tray.get("id", "")) == tray_id and bool(tray.get("unlocked", false)):
			if active_swatch_tray != tray_id:
				active_swatch_tray = tray_id
				settings_changed.emit()
				save_settings()
			return true
	return false


func grant_local_dev_sku(sku: String) -> bool:
	var changed := false
	match sku:
		"paid_brass_observatory":
			if not owned_packs.has("paid_brass_observatory"):
				owned_packs.append("paid_brass_observatory")
				changed = true
		"paid_lantern_archipelago":
			if not owned_packs.has("paid_lantern_archipelago"):
				owned_packs.append("paid_lantern_archipelago")
				changed = true
		"bundle_launch_01":
			if not owned_packs.has("paid_brass_observatory"):
				owned_packs.append("paid_brass_observatory")
				changed = true
			if not owned_packs.has("paid_lantern_archipelago"):
				owned_packs.append("paid_lantern_archipelago")
				changed = true
			if not gilded_explorer:
				gilded_explorer = true
				changed = true
		_:
			return false

	if changed:
		settings_changed.emit()
		save_settings()
	return true


## Every pack the Shop sells: new albums first, then the launch packs.
func get_store_painting_packs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(AlbumCatalog.visible())
	out.append_array(STORE_PAINTING_PACKS)
	return out


func get_all_iap_skus() -> Array[String]:
	var skus: Array[String] = [STUDIO_PASS_SKU]
	for pack in get_store_painting_packs():
		var sku := str(pack.get("iap_sku", ""))
		if not sku.is_empty():
			skus.append(sku)
	return skus


func get_display_price(sku: String, fallback: String) -> String:
	var cached := str(store_prices.get(sku, ""))
	return cached if not cached.is_empty() else fallback


func _parse_usd_price(price_str: String) -> float:
	var cleaned := price_str.replace("$", "").replace(",", "").strip_edges()
	return maxf(0.0, cleaned.to_float())


func get_studio_pass_total_pack_value() -> float:
	var total := 0.0
	for pack in get_store_painting_packs():
		total += _parse_usd_price(str(pack.get("price_usd", "0")))
	return total


func get_studio_pass_value_multiplier() -> float:
	var pass_val := _parse_usd_price(STUDIO_PASS_PRICE_USD)
	if pass_val <= 0.01:
		return 1.0
	var raw := get_studio_pass_total_pack_value() / pass_val
	# Floor to nearest 0.5x so the badge never overstates the value.
	return floor(raw * 2.0) / 2.0


func get_studio_pass_value_label() -> String:
	return "Best Value"


func revoke_storekit_skus(revoked_skus: Array) -> bool:
	var revoked_set := {}
	for raw in revoked_skus:
		var s := str(raw).strip_edges()
		if not s.is_empty():
			revoked_set[s] = true
	if revoked_set.is_empty():
		return false
	var changed := false
	if revoked_set.has(STUDIO_PASS_SKU) and studio_pass_owned:
		studio_pass_owned = false
		changed = true
	for pack in get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var sku := str(pack.get("iap_sku", ""))
		if not pid.is_empty() and not sku.is_empty() and revoked_set.has(sku) and owned_packs.has(pid):
			owned_packs.erase(pid)
			changed = true
	if changed:
		settings_changed.emit()
		save_settings()
	return changed


func apply_storekit_entitlements(owned_skus: Array, allow_revoke: bool = false) -> bool:
	var owned_set := {}
	for raw in owned_skus:
		var s := str(raw).strip_edges()
		if not s.is_empty():
			owned_set[s] = true

	var changed := false
	var can_revoke := allow_revoke and OS.get_name() == "iOS" and not store_prices.is_empty()
	var should_own_pass := owned_set.has(STUDIO_PASS_SKU)
	if should_own_pass and not studio_pass_owned:
		studio_pass_owned = true
		changed = true
	elif can_revoke and not should_own_pass and studio_pass_owned:
		studio_pass_owned = false
		changed = true

	for pack in get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var sku := str(pack.get("iap_sku", ""))
		if pid.is_empty() or sku.is_empty():
			continue
		if owned_set.has(sku):
			if not owned_packs.has(pid):
				owned_packs.append(pid)
				changed = true
		elif can_revoke and owned_packs.has(pid) and not AlbumCatalog.is_upcoming(pid):
			owned_packs.erase(pid)
			changed = true

	if changed:
		settings_changed.emit()
		save_settings()
	return changed


func get_store_pack_meta(pack_id: String) -> Dictionary:
	for pack in get_store_painting_packs():
		if str(pack.get("id", "")) == pack_id:
			return pack
	return {}


func has_studio_pass() -> bool:
	return studio_pass_owned


func unlock_studio_pass() -> bool:
	if studio_pass_owned:
		return false
	studio_pass_owned = true
	settings_changed.emit()
	save_settings()
	return true


func has_store_pack(pack_id: String) -> bool:
	return not pack_id.is_empty() and (studio_pass_owned or owned_packs.has(pack_id) or _granted_set.has(pack_id))


func get_ad_unlocked_pack_count() -> int:
	return ad_unlocked_pack_ids.size()


func get_remaining_free_ad_packs() -> int:
	return maxi(0, FREE_AD_PACK_LIMIT - ad_unlocked_pack_ids.size())


func can_unlock_pack_with_ad(pack_id: String) -> bool:
	return not pack_id.is_empty() and not has_store_pack(pack_id) and ad_unlocked_pack_ids.size() < FREE_AD_PACK_LIMIT


func unlock_store_pack_with_ad(pack_id: String) -> bool:
	if not can_unlock_pack_with_ad(pack_id):
		return false
	if get_store_pack_meta(pack_id).is_empty():
		return false
	if not owned_packs.has(pack_id):
		owned_packs.append(pack_id)
	if not ad_unlocked_pack_ids.has(pack_id):
		ad_unlocked_pack_ids.append(pack_id)
	settings_changed.emit()
	save_settings()
	return true


func unlock_store_pack_with_iap(pack_id: String) -> bool:
	var resolved_id := ""
	for pack in get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		var sku := str(pack.get("iap_sku", ""))
		if pack_id == pid or (not sku.is_empty() and pack_id == sku):
			resolved_id = pid
			break
	if resolved_id.is_empty() or studio_pass_owned or owned_packs.has(resolved_id):
		return false
	# A granted pack that is also bought is recorded as a purchase, so it stays
	# owned if a ledger merge later drops the grant.
	var was_granted := _granted_set.has(resolved_id)
	owned_packs.append(resolved_id)
	_storekit_current_skus[str(get_store_pack_meta(resolved_id).get("iap_sku", ""))] = true
	# Off iOS there is no StoreKit date: the purchase happens now.
	if OS.get_name() != "iOS":
		var rsku := str(get_store_pack_meta(resolved_id).get("iap_sku", ""))
		if not rsku.is_empty() and not promo_purchase_dates.has(rsku):
			promo_purchase_dates[rsku] = _promo_now()
			_save_grant_files()
	settings_changed.emit()
	save_settings()
	return not was_granted


func restore_store_packs(pack_ids: Array[String]) -> int:
	var restored := 0
	for raw_id in pack_ids:
		var pid := str(raw_id)
		if get_store_pack_meta(pid).is_empty():
			continue
		if not owned_packs.has(pid):
			owned_packs.append(pid)
			restored += 1
	if restored > 0:
		settings_changed.emit()
		save_settings()
	return restored


func set_last_canvas(canvas_dir: String, title: String = "") -> void:
	if canvas_dir.is_empty():
		return
	var changed := (last_canvas_dir != canvas_dir) or (not title.is_empty() and last_canvas_title != title)
	last_canvas_dir = canvas_dir
	if not title.is_empty():
		last_canvas_title = title
	if changed:
		save_settings()


func mark_daily_date_completed(date_key: String, canvas_id: String) -> void:
	if date_key.is_empty() or canvas_id.is_empty():
		return
	daily_completed_dates[date_key] = canvas_id
	settings_changed.emit()
	save_settings()


func is_next_custom_photo_free() -> bool:
	return studio_pass_owned or custom_photos_created_count < FREE_CUSTOM_PHOTO_LIMIT


func record_custom_photo_created() -> void:
	custom_photos_created_count += 1
	settings_changed.emit()
	save_settings()


func _count_completed_canvases() -> int:
	var count := 0
	for v in completed_canvases.values():
		if float(v) >= 0.999:
			count += 1
	return count


func should_prompt_review() -> bool:
	var count := _count_completed_canvases()
	return count > last_review_prompt_count and REVIEW_PROMPT_MILESTONES.has(count)


func mark_review_prompted() -> void:
	last_review_prompt_count = _count_completed_canvases()
	save_settings()


func save_settings() -> void:
	if _is_loading_settings:
		return
	var data := {
		"schema_version": 1,
		"night_mode": night_mode,
		"reduced_motion": reduced_motion,
		"night_mode_from_ios": night_mode_from_ios,
		"reduced_motion_from_ios": reduced_motion_from_ios,
		"larger_text": larger_text,
		"colorblind_symbols": colorblind_symbols,
		"palette_on_right": palette_on_right,
		"muted": muted,
		"ambient_enabled": ambient_enabled,
		"music_volume": music_volume,
		"sound_volume": sound_volume,
		"music_split": true,
		"volume_sliders": true,
		"haptics_enabled": haptics_enabled,
		"magnifying_loupe_enabled": magnifying_loupe_enabled,
		"fade_buttons_enabled": fade_buttons_enabled,
		"hide_completed_canvases": hide_completed_canvases,
		"ftue_completed": ftue_completed,
		"ftue_seen": ftue_seen,
		"bulb_tip_done": bulb_tip_done,
		"pencil_tips_shown": pencil_tips_shown,
		"unlock_early": unlock_early,
		"display_name": display_name,
		"palette_stamps": palette_stamps,
		"completed_canvases": completed_canvases,
		"completed_reward_claimed": completed_reward_claimed,
		"unlocked_mixes_by_canvas": unlocked_mixes_by_canvas,
		"owned_packs": owned_packs,
		"ad_unlocked_pack_ids": ad_unlocked_pack_ids,
		"studio_pass_owned": studio_pass_owned,
		"custom_photos_created_count": custom_photos_created_count,
		"last_review_prompt_count": last_review_prompt_count,
		"reminders_enabled": reminders_enabled,
		"reminders_asked": reminders_asked,
		"offline_all": offline_all,
		"offline_all_asked": offline_all_asked,
		"active_swatch_tray": active_swatch_tray,
		"owned_sounds": owned_sounds,
		"active_sound": active_sound,
		"framed_packs": framed_packs,
		"favorites": favorites,
		"gilded_explorer": gilded_explorer,
		"coins": coins,
		"daily_free_hints_date": daily_free_hints_date,
		"daily_free_hints_used": daily_free_hints_used,
		"extra_hints": extra_hints,
		"unlocked_canvases": unlocked_canvases,
		"coin_reward_claimed": coin_reward_claimed,
		"daily_completed_dates": daily_completed_dates,
		"last_canvas_dir": last_canvas_dir,
		"last_canvas_title": last_canvas_title,
	}
	_write_json_atomic(SETTINGS_PATH, JSON.stringify(data))


## Removes values of the wrong type so their defaults apply. A failed conversion
## would abort load_settings() halfway and block every save this session.
func _drop_mistyped_settings(parsed: Dictionary) -> void:
	for key in ["night_mode", "reduced_motion", "night_mode_from_ios", "reduced_motion_from_ios", "larger_text", "colorblind_symbols", "palette_on_right", "muted", "ambient_enabled", "haptics_enabled", "magnifying_loupe_enabled", "fade_buttons_enabled", "hide_completed_canvases", "ftue_completed", "ftue_seen", "bulb_tip_done", "unlock_early", "studio_pass_owned", "gilded_explorer"]:
		if parsed.has(key) and not typeof(parsed[key]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
			parsed.erase(key)
	for key in ["palette_stamps", "custom_photos_created_count", "last_review_prompt_count", "coins", "daily_free_hints_used", "extra_hints", "pencil_tips_shown"]:
		if parsed.has(key) and (not typeof(parsed[key]) in [TYPE_INT, TYPE_FLOAT] or absf(float(parsed[key])) > 1.0e9):
			parsed.erase(key)
	for key in ["music_volume", "sound_volume"]:
		if parsed.has(key):
			var raw_vol: Variant = parsed[key]
			if not typeof(raw_vol) in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(raw_vol)):
				parsed.erase(key)
	if parsed.has("volume_sliders") and typeof(parsed["volume_sliders"]) != TYPE_BOOL:
		parsed.erase("volume_sliders")
	if parsed.has("favorites") and typeof(parsed["favorites"]) != TYPE_ARRAY:
		parsed.erase("favorites")
	var done: Variant = parsed.get("completed_canvases")
	if typeof(done) == TYPE_DICTIONARY:
		for cid in (done as Dictionary).keys():
			if not typeof(done[cid]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
				(done as Dictionary).erase(cid)


func load_settings() -> void:
	var parsed := _read_json_dict_with_backup(SETTINGS_PATH)
	if parsed.is_empty():
		return
	_drop_mistyped_settings(parsed)
	_is_loading_settings = true
	night_mode = bool(parsed.get("night_mode", false))
	reduced_motion = bool(parsed.get("reduced_motion", false))
	# A save from before these keys: a switch that is on was turned on by the player.
	night_mode_from_ios = bool(parsed.get("night_mode_from_ios", not night_mode))
	reduced_motion_from_ios = bool(parsed.get("reduced_motion_from_ios", not reduced_motion))
	larger_text = bool(parsed.get("larger_text", false))
	colorblind_symbols = bool(parsed.get("colorblind_symbols", false))
	palette_on_right = bool(parsed.get("palette_on_right", true))
	muted = bool(parsed.get("muted", false))
	ambient_enabled = bool(parsed.get("ambient_enabled", true))
	# "Sound" used to silence the music as well: whoever had it off keeps a silent app.
	if muted and not parsed.has("music_split"):
		ambient_enabled = false
	var has_sliders := bool(parsed.get("volume_sliders", false))
	var fallback_music := 100 if ambient_enabled else 0
	if has_sliders and parsed.has("music_volume"):
		music_volume = _clean_volume(parsed["music_volume"])
		ambient_enabled = music_volume > 0
	else:
		music_volume = fallback_music
	if has_sliders and parsed.has("sound_volume"):
		sound_volume = _clean_volume(parsed["sound_volume"])
	else:
		sound_volume = 100
	haptics_enabled = bool(parsed.get("haptics_enabled", true))
	magnifying_loupe_enabled = bool(parsed.get("magnifying_loupe_enabled", false))
	fade_buttons_enabled = bool(parsed.get("fade_buttons_enabled", true))
	hide_completed_canvases = bool(parsed.get("hide_completed_canvases", false))
	ftue_completed = bool(parsed.get("ftue_completed", false))
	ftue_seen = bool(parsed.get("ftue_seen", false))
	bulb_tip_done = bool(parsed.get("bulb_tip_done", false))
	pencil_tips_shown = int(parsed.get("pencil_tips_shown", 0))
	unlock_early = bool(parsed.get("unlock_early", false))
	display_name = str(parsed.get("display_name", "Botanist"))
	palette_stamps = maxi(0, int(parsed.get("palette_stamps", 0)))
	var cc: Variant = parsed.get("completed_canvases", {})
	if typeof(cc) == TYPE_DICTIONARY:
		completed_canvases = cc
	var crc: Variant = parsed.get("completed_reward_claimed", {})
	if typeof(crc) == TYPE_DICTIONARY:
		completed_reward_claimed = crc
	var um: Variant = parsed.get("unlocked_mixes_by_canvas", {})
	if typeof(um) == TYPE_DICTIONARY:
		# JSON numbers load as floats; [2.0].has(2) is false, so convert back to int.
		var mixes := {}
		for mix_cid in (um as Dictionary).keys():
			var raw: Variant = um[mix_cid]
			if typeof(raw) != TYPE_ARRAY:
				continue
			var idxs: Array = []
			for v in (raw as Array):
				if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
					idxs.append(int(v))
			mixes[str(mix_cid)] = idxs
		unlocked_mixes_by_canvas = mixes
	var op: Variant = parsed.get("owned_packs", ["starter_conservatory"])
	if typeof(op) == TYPE_ARRAY:
		owned_packs = []
		for p in op:
			var ps := str(p)
			if not ps.is_empty() and not owned_packs.has(ps):
				owned_packs.append(ps)
		if not owned_packs.has("starter_conservatory"):
			owned_packs.insert(0, "starter_conservatory")
	var aup: Variant = parsed.get("ad_unlocked_pack_ids", [])
	if typeof(aup) == TYPE_ARRAY:
		ad_unlocked_pack_ids = []
		for p in aup:
			var ps := str(p)
			if not ps.is_empty() and not ad_unlocked_pack_ids.has(ps):
				ad_unlocked_pack_ids.append(ps)
	custom_photos_created_count = maxi(0, int(parsed.get("custom_photos_created_count", 0)))
	last_review_prompt_count = maxi(0, int(parsed.get("last_review_prompt_count", 0)))
	reminders_enabled = bool(parsed.get("reminders_enabled", false))
	reminders_asked = bool(parsed.get("reminders_asked", false))
	offline_all = bool(parsed.get("offline_all", false))
	offline_all_asked = bool(parsed.get("offline_all_asked", false))
	studio_pass_owned = bool(parsed.get("studio_pass_owned", false))
	active_swatch_tray = str(parsed.get("active_swatch_tray", "conservatory"))
	owned_sounds = []
	var snd: Variant = parsed.get("owned_sounds", [])
	if typeof(snd) == TYPE_ARRAY:
		for sid in snd:
			# Unknown ones may come from a newer version: keep them.
			if typeof(sid) == TYPE_STRING and not owned_sounds.has(sid):
				owned_sounds.append(sid)
	active_sound = str(parsed.get("active_sound", "classic"))
	if not _is_sound(active_sound) or not has_sound(active_sound):
		active_sound = "classic"
	var fp: Variant = parsed.get("framed_packs", {})
	framed_packs = fp if typeof(fp) == TYPE_DICTIONARY else {}
	favorites = []
	var favs: Variant = parsed.get("favorites", [])
	if typeof(favs) == TYPE_ARRAY:
		for fid in favs:
			# Unknown ones may come from a newer version or unowned pack: keep them.
			if typeof(fid) == TYPE_STRING and not (fid as String).is_empty() and not favorites.has(fid):
				favorites.append(fid)
	gilded_explorer = bool(parsed.get("gilded_explorer", false))
	coins = int(parsed.get("coins", 20))
	daily_free_hints_date = str(parsed.get("daily_free_hints_date", ""))
	daily_free_hints_used = maxi(0, int(parsed.get("daily_free_hints_used", 0)))
	extra_hints = maxi(0, int(parsed.get("extra_hints", 0)))
	var ucanv: Variant = parsed.get("unlocked_canvases", {})
	if typeof(ucanv) == TYPE_DICTIONARY:
		unlocked_canvases = ucanv
	for cid in completed_canvases.keys():
		if float(completed_canvases.get(cid, 0.0)) > 0.0:
			unlocked_canvases[str(cid)] = true
	var creward: Variant = parsed.get("coin_reward_claimed", {})
	if typeof(creward) == TYPE_DICTIONARY:
		coin_reward_claimed = creward
	var dcd: Variant = parsed.get("daily_completed_dates", {})
	if typeof(dcd) == TYPE_DICTIONARY:
		daily_completed_dates = dcd
	last_canvas_dir = str(parsed.get("last_canvas_dir", ""))
	last_canvas_title = str(parsed.get("last_canvas_title", ""))
	_is_loading_settings = false
	if not has_sliders:
		save_settings()


static func _clean_volume(raw: Variant) -> int:
	return clampi(int(roundf(clampf(float(raw), 0.0, 100.0))), 0, 100)


# ---------------------------------------------------------------- grants

func _grant_now() -> int:
	return grant_clock_override if grant_clock_override > 0 else int(Time.get_unix_time_from_system())


func load_grant_ledger() -> void:
	var parsed := _read_json_dict_with_backup(GRANT_LEDGER_PATH)
	_set_grant_ledger(GrantLedger.normalize(parsed))
	var st := _read_json_dict_with_backup(GRANT_STATE_PATH)
	welcome_gift_popup_shown = bool(st.get("welcome_popup_shown", false))
	icloud_initial_sync_done = bool(st.get("icloud_initial_sync_done", false))
	promo_purchase_dates = {}
	var ppd: Variant = st.get("promo_purchase_dates", {})
	if typeof(ppd) == TYPE_DICTIONARY:
		for k in (ppd as Dictionary).keys():
			var at := _as_unix(ppd[k])
			if typeof(k) == TYPE_STRING and at > 0:
				promo_purchase_dates[str(k)] = at
	if OS.get_name() != "iOS":
		_grant_ledger_ready = true


func _set_grant_ledger(ledger: Dictionary) -> void:
	grant_ledger = ledger
	_granted_set.clear()
	for pid in GrantLedger.granted_pack_ids(ledger):
		_granted_set[pid] = true


func _save_grant_files() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GRANTS_DIR))
	_write_json_atomic(GRANT_LEDGER_PATH, GrantLedger.to_json(grant_ledger))
	_write_json_atomic(GRANT_STATE_PATH, JSON.stringify({
		"welcome_popup_shown": welcome_gift_popup_shown,
		"icloud_initial_sync_done": icloud_initial_sync_done,
		"promo_purchase_dates": promo_purchase_dates,
	}))


func _push_grant_ledger_to_native() -> void:
	_grant_push_count += 1
	if OS.get_name() != "iOS":
		return
	var bridge := get_node_or_null("/root/IOSBridge")
	if bridge != null and bridge.has_method("write_grant_ledger"):
		bridge.write_grant_ledger(GrantLedger.to_json(grant_ledger))


## Merges a copy of the ledger from the Keychain / iCloud (or a test) into the
## local one. Called for the first native read, every external iCloud change
## and every native write confirmation. `kvs_pending` means iCloud is signed in
## but has not delivered anything yet on this device. Returns true if the local
## ledger changed.
func apply_remote_grant_ledger(remote: Variant, reason: String = "", kvs_pending: bool = false) -> bool:
	var remote_norm := GrantLedger.normalize(remote)
	var merged := GrantLedger.merge(grant_ledger, remote_norm)
	var changed := not GrantLedger.equals(merged, grant_ledger)
	var was_ready := _grant_ledger_ready
	var old_gift := GrantLedger.gift_pack_id(grant_ledger)
	var old_bonus: Dictionary = (grant_ledger.get("bonus", {}) as Dictionary).duplicate(true)
	_grant_native_replied = true
	var state_dirty := false
	if reason == "external" and not icloud_initial_sync_done:
		icloud_initial_sync_done = true
		state_dirty = true
	if not _grant_ledger_ready and (not kvs_pending or icloud_initial_sync_done):
		_grant_ledger_ready = true
	if changed:
		_set_grant_ledger(merged)
	if changed or state_dirty:
		_save_grant_files()
	# The native copy is missing something we have: send the merged ledger back.
	if not GrantLedger.equals(merged, remote_norm):
		_push_grant_ledger_to_native()
	if changed:
		# Ownership may have changed (a grant arrived, or a merge dropped one).
		settings_changed.emit()
		var new_gift := GrantLedger.gift_pack_id(merged)
		if not old_gift.is_empty() and new_gift != old_gift:
			welcome_gift_replaced.emit(old_gift, new_gift, not has_store_pack(old_gift))
		var new_bonus: Dictionary = merged.get("bonus", {})
		for sku in old_bonus.keys():
			var old_pid := str((old_bonus[sku] as Dictionary).get("pack_id", ""))
			var new_pid := str((new_bonus.get(sku, {}) as Dictionary).get("pack_id", ""))
			if new_pid != old_pid:
				bonus_pick_replaced.emit(str(sku), old_pid, new_pid, not has_store_pack(old_pid))
	if changed or was_ready != _grant_ledger_ready:
		grants_changed.emit(changed)
	return changed


func _mark_grant_ledger_ready() -> void:
	if _grant_ledger_ready:
		return
	_grant_ledger_ready = true
	grants_changed.emit(false)


## No answer from native at all (no plugin, or it failed): offer from the local copy.
func _on_grant_native_read_timeout() -> void:
	if not _grant_native_replied:
		_mark_grant_ledger_ready()


## Native answered "kvs_pending" and iCloud never delivered: stop waiting and
## remember it so the next launches do not wait again.
func _on_icloud_sync_timeout() -> void:
	if _grant_ledger_ready:
		return
	icloud_initial_sync_done = true
	_save_grant_files()
	_mark_grant_ledger_ready()


func is_grant_ledger_ready() -> bool:
	return _grant_ledger_ready


func get_granted_pack_ids() -> Array[String]:
	return GrantLedger.granted_pack_ids(grant_ledger)


func is_pack_granted(pack_id: String) -> bool:
	return _granted_set.has(pack_id)


## Purchased, ad-unlocked and granted packs (use this instead of owned_packs
## when you need everything the player can open).
func get_owned_pack_ids() -> Array[String]:
	var out: Array[String] = owned_packs.duplicate()
	for pid in get_granted_pack_ids():
		if not out.has(pid):
			out.append(pid)
	return out


## Store packs the player does not own and that have paintings to show.
func get_unowned_store_packs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if studio_pass_owned:
		return out
	var ac := get_node_or_null("/root/AssetCache")
	for pack in get_store_painting_packs():
		var pid := str(pack.get("id", ""))
		if pid.is_empty() or has_store_pack(pid) or AlbumCatalog.is_upcoming(pid):
			continue
		if ac != null and ac.has_method("list_store_pack_canvases") and (ac.list_store_pack_canvases(pid) as Array).is_empty():
			continue
		out.append(pack)
	return out


func is_welcome_gift_claimed() -> bool:
	return GrantLedger.has_gift(grant_ledger)


## True when the welcome gift should be offered right now.
func can_claim_welcome_gift() -> bool:
	if not _grant_ledger_ready or studio_pass_owned or is_welcome_gift_claimed():
		return false
	return not get_unowned_store_packs().is_empty()


func should_auto_show_welcome_gift() -> bool:
	return can_claim_welcome_gift() and not welcome_gift_popup_shown


func mark_welcome_gift_popup_shown() -> void:
	if welcome_gift_popup_shown:
		return
	welcome_gift_popup_shown = true
	_save_grant_files()


## Claims the one welcome gift. Re-checks eligibility, writes the ledger
## (locally and to the Keychain / iCloud), then grants the pack.
func claim_welcome_gift(pack_id: String) -> bool:
	if not can_claim_welcome_gift():
		return false
	var valid := false
	for pack in get_unowned_store_packs():
		if str(pack.get("id", "")) == pack_id:
			valid = true
			break
	if not valid:
		return false
	_set_grant_ledger(GrantLedger.with_gift(grant_ledger, pack_id, _grant_now()))
	welcome_gift_popup_shown = true
	_save_grant_files()
	_push_grant_ledger_to_native()
	settings_changed.emit()
	grants_changed.emit(true)
	return true


# ---------------------------------------------------------------- launch promo
# Buy 1 pack, get 1 free (plan 04). Credits come from purchases, not a counter:
# each owned single-pack SKU whose StoreKit purchase date is inside the window
# earns one pick, keyed by that SKU in the ledger's `bonus` map. An unused pick
# is an eligible SKU with no ledger entry, so a pick made on another device
# (merged in through the ledger) closes the pick here, and a reinstall
# recomputes everything from StoreKit + the Keychain copy of the ledger.

func _as_unix(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		return int(v)
	if typeof(v) == TYPE_FLOAT and is_finite(float(v)) and float(v) > 0.0 and float(v) < 1.0e12:
		return int(floor(float(v)))
	return -1


func _promo_now() -> int:
	return promo_clock_override if promo_clock_override > 0 else int(Time.get_unix_time_from_system())


func _pack_id_for_sku(sku: String) -> String:
	if sku.is_empty():
		return ""
	for pack in get_store_painting_packs():
		if str(pack.get("iap_sku", "")) == sku:
			return str(pack.get("id", ""))
	return ""


## {"start", "end"} in UTC, or {} when the promotion is off.
func get_promo_window() -> Dictionary:
	if not promo_window_override.is_empty():
		return {} if promo_window_override.get("off", false) else promo_window_override
	return LaunchPromo.window(LaunchPromo.LAUNCH_PROMO_START_UTC, OS.has_feature("editor"), _promo_now())


## By the device clock; only used to decide whether to advertise.
func is_promo_active_now() -> bool:
	var win := get_promo_window()
	return LaunchPromo.contains(win, _promo_now()) and _promo_now() < LaunchPromo.advertise_end(win, _local_bias_minutes())


func get_promo_end_label() -> String:
	return LaunchPromo.end_label(get_promo_window(), _local_bias_minutes())


func _local_bias_minutes() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0))


## Stores StoreKit purchase dates ({sku: unix seconds}). StoreKit is the
## authority, so a newer date (refund, then bought again) replaces the old one.
func record_promo_purchase_dates(dates: Dictionary) -> bool:
	var changed := false
	for k in dates.keys():
		var sku := str(k).strip_edges()
		var at := _as_unix(dates[k])
		if at <= 0 or _pack_id_for_sku(sku).is_empty():
			continue
		if int(promo_purchase_dates.get(sku, 0)) != at:
			promo_purchase_dates[sku] = at
			changed = true
	if changed:
		_save_grant_files()
		grants_changed.emit(false)
	return changed


func _ledger_bonus() -> Dictionary:
	var b: Variant = grant_ledger.get("bonus", {})
	return b if typeof(b) == TYPE_DICTIONARY else {}


## True if `sku` was bought during the promo and can earn a bonus: a single
## pack that is still owned as a purchase, and not a pack that is (also) a
## gift or bonus pick, which never earns another bonus.
func is_promo_eligible_sku(sku: String) -> bool:
	var pid := _pack_id_for_sku(sku)
	if pid.is_empty() or not owned_packs.has(pid) or _granted_set.has(pid):
		return false
	if _storekit_snapshot_seen and not _storekit_current_skus.has(sku):
		return false
	return LaunchPromo.purchase_counts(get_promo_window(), int(promo_purchase_dates.get(sku, 0)))


## Source SKUs with an earned but unused pick, oldest purchase first. Empty
## until the ledger's first native read, so a reinstall never offers a pick
## that was already used.
func get_unused_promo_picks() -> Array[String]:
	var out: Array[String] = []
	if not _grant_ledger_ready:
		return out
	var bonus := _ledger_bonus()
	var skus: Array = promo_purchase_dates.keys()
	skus.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ta := int(promo_purchase_dates[a])
		var tb := int(promo_purchase_dates[b])
		return ta < tb if ta != tb else str(a) < str(b)
	)
	for sku in skus:
		if not bonus.has(sku) and is_promo_eligible_sku(str(sku)):
			out.append(str(sku))
	return out


func has_promo_pick_for(sku: String) -> bool:
	return get_unused_promo_picks().has(sku)


## An unused pick exists and there is a pack left to choose.
func can_choose_promo_pick() -> bool:
	return not get_unused_promo_picks().is_empty() and not get_unowned_store_packs().is_empty()


## Writes the bonus pick for `source_sku`, then grants the pack.
func claim_promo_bonus(source_sku: String, pack_id: String) -> bool:
	if not has_promo_pick_for(source_sku):
		return false
	var valid := false
	for pack in get_unowned_store_packs():
		if str(pack.get("id", "")) == pack_id:
			valid = true
			break
	if not valid:
		return false
	_set_grant_ledger(GrantLedger.with_bonus(grant_ledger, source_sku, pack_id, _grant_now()))
	_save_grant_files()
	_push_grant_ledger_to_native()
	settings_changed.emit()
	grants_changed.emit(true)
	return true


## Base conditions to advertise the offer at all.
func _promo_can_advertise() -> bool:
	if not MONETIZATION_ENABLED or studio_pass_owned or not _grant_ledger_ready:
		return false
	if not is_welcome_gift_claimed() or not is_promo_active_now():
		return false
	return true


## True only if buying `sku` now would really earn a free pack: the pack is
## for sale, this SKU has never earned a pick before (the ledger entry stays
## after a refund), and after the purchase enough unowned packs remain for
## every waiting pick plus this one.
func promo_sku_earns_bonus(sku: String) -> bool:
	if not _promo_can_advertise():
		return false
	return _promo_sku_earns(sku, _promo_capacity())


## Unowned pack ids with art (what the picker offers) and waiting picks.
func _promo_capacity() -> Dictionary:
	var ids := {}
	for pack in get_unowned_store_packs():
		ids[str(pack.get("id", ""))] = true
	return {"unowned": ids, "picks": get_unused_promo_picks().size()}


func _promo_sku_earns(sku: String, cap: Dictionary) -> bool:
	var pid := _pack_id_for_sku(sku)
	if pid.is_empty() or has_store_pack(pid) or AlbumCatalog.is_upcoming(pid) or _ledger_bonus().has(sku):
		return false
	var unowned: Dictionary = cap["unowned"]
	var left := unowned.size() - (1 if unowned.has(pid) else 0)
	return left >= int(cap["picks"]) + 1


## Pack SKUs whose purchase would earn a free pack right now.
func get_promo_offer_skus() -> Array[String]:
	var out: Array[String] = []
	if not _promo_can_advertise():
		return out
	var cap := _promo_capacity()
	for pack in get_store_painting_packs():
		var sku := str(pack.get("iap_sku", ""))
		if _promo_sku_earns(sku, cap):
			out.append(sku)
	return out


func is_promo_offer_visible() -> bool:
	return not get_promo_offer_skus().is_empty()
