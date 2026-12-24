# App review, 24 December 2026: status

All 11 reviews are finished. Fixes are on `main` except the items below.

- PERF-2 fixed differently than proposed: Paintings builds 24 cards and adds more while scrolling.
- HOME-3 (b) not done: a setting change still rebuilds the current view, now much cheaper after PERF-2.
- HOME-9 and FEEL-13 are ideas, not bugs. Not done.
- CONTENT-5 not done: stale `meta_sha256` values. Nothing reads them.
- Daily hints can be reset by moving the device clock. Left on purpose.
- Studio Party (client and server) was not reviewed. It is switched off (`party_enabled = false`).
- App Store screenshots were retaken on 2026-12-24 with the new cards (rendered on a Mac, not captured on a device).
- Nothing here was tested on a real device.
