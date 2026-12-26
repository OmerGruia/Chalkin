# Smaller game, faster downloads

Decided with Omer on 26 December 2026. Research by Gemini Neon, checked against Apple's pages and measured on the real art.

## Why
Apple stops accepting On-Demand Resources from new apps in "early 2027" ([Apple](https://developer.apple.com/help/app-store-connect/reference/on-demand-resources-size-limits)). Chalkin is not submitted yet. Apple's replacement needs iOS 26.

## Decisions
| Question | Answer |
|---|---|
| Host | Cloudflare Workers static files: completely free, no request or bandwidth charge. Not R2 (paid past a limit), not GitHub Pages (no business use) |
| Address | the free `workers.dev` one. Changing hosts later needs an app update |
| Oldest iOS | 17 |
| Protection | file names cannot be guessed; no list on the web |
| Art | "small": colour art WebP quality 80, line art 16 shades. **Omer judges Neon & Noir on the iPad first** |
| Tapped painting | it comes first (about 0.7 MB), then the rest of its pack |
| Mobile data | a tapped pack always; background packs and Download All wait for Wi-Fi, with a "Use Mobile Data" button |
| Thumbnails | "slightly lower" was not needed: 64 were stored without loss by mistake. Fixing those saved 14 MB, the other 307 are unchanged |

## How it works
- `scripts/build_downloads.py` makes one file per painting from the untouched masters in `assets/packs`, named after its contents, and writes `assets/packs/<pack>/downloads.json` for the app.
- `autoload/painting_fetch.gd` downloads and installs one painting; `autoload/pack_downloads.gd` decides which and when.
- `scripts/upload_downloads.sh` uploads. `scripts/upload_downloads.sh --release` after every App Store submission: those files then stay on the host for good.
- `scripts/patch_ios_downloads.py` sets up `build-ios/` (no On-Demand Resources, iOS 17). `scripts/check_archive.sh` checks the archive and that every painting is on the host.

## Left to do
1. Omer: sign in once, `cd downloads-host && npx wrangler@4.177.0 login`. Then put the real address in `BASE_URL` (`painting_fetch.gd`), upload, and try a download on the iPhone (Wi-Fi and mobile data).
2. Omer: is Neon & Noir good enough on the iPad? Yes: `ALL_SMALL = True` in `build_downloads.py`, rebuild, export, upload. No: raise `SMALL` (quality 85, 32 shades is the careful version).
3. After merging: run `scripts/patch_ios_downloads.py` on the main `build-ios/` and copy `libchalkin_share.a` there.
4. Not done: a smaller engine (36 MB). Risky, gain not measured.
