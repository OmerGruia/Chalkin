# Release checklist

For every App Store update after 1.0. The first release also needs [AFTER_ENROLLMENT.md](../AFTER_ENROLLMENT.md).
Copy the checklist for the release into the log at the bottom, or tick a copy in the chat.

**Who:** 🤖 = the agent does it. 👤 = Omer does it. The agent never presses Submit or Release.

## The rules (decided 26 December 2026)

| Topic | Decision |
|---|---|
| When | No schedule. An update goes out when it has **one headline thing** players will notice, such as a new pack or feature. Small fixes wait for it. |
| Testers | Omer on iPhone and iPad, plus a few friends through TestFlight for 2 to 3 days |
| Release day | The weekend, when Omer is not working. Urgent fixes go out on any day. |
| Rollout | Omer presses Release, then Apple's 7-day phased release (1, 2, 5, 10, 20, 50, 100%) |
| Urgent fix | Crash or won't open, lost progress, purchase problems, paintings won't download. See [Urgent fix](#urgent-fix). |
| Watching | Apple's crash reports, reviews and support email on days 1, 3 and 7 |
| What's New | Two to four short, warm lines. New paintings first, then fixes in plain words. |

There is no way back to an older version. The only repair is a newer one.

**Version numbers:** a headline update raises the middle number (1.0.0 to 1.1.0), an urgent fix the last (1.1.0 to 1.1.1). The build number goes up with **every upload**, also when only the build changed.

## 1. Prepare 🤖

- [ ] Everything for this update is merged to `main`, and `git status` is clean.
- [ ] **New pack only:** `pipeline-python/.venv/bin/python scripts/new_album.py <pack> --release <planned release day>`. It moves the pack to the released list, adds the product to the StoreKit file and the listing, and raises the version in `export_presets.cfg`.
- [ ] `python3 scripts/set_version.py <version>` sets the version and raises the build number in all three places. After `new_album.py --release`, use the command it prints. Without a version it checks that they agree. The places:
  - `client-godot/export_presets.cfg`: `application/short_version` and `application/version` (build)
  - `client-godot/project.godot`: `config/version` (shown in the game)
  - Xcode project: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`, for Debug and Release
- [ ] Changes to saved data still read saves from the last released version, with a test for it.
- [ ] Full test suite passes once: command 1 in [HANDOFF.md](../HANDOFF.md) section 4.
- [ ] What's New is drafted in `docs/APP_STORE_LISTING.md`.
- [ ] Pack and painting counts, screenshots, description and privacy answers are still true.

## 2. Upload the art first 🤖

Skip if no paid painting changed. The art must be online before anyone has the new app.

- [ ] `pipeline-python/.venv/bin/python scripts/build_downloads.py && scripts/upload_downloads.sh`
- [ ] The changed `downloads.json` files are committed.

## 3. Build

- [ ] 🤖 `python3 scripts/set_version.py` says "All the same."
- [ ] 🤖 `scripts/export_ios_data.sh`, so the app holds the newest game data.
- [ ] 🤖 `build-ios/Chalkin/Chalkin.entitlements` still contains `com.apple.developer.ubiquity-kvstore-identifier` (iCloud).
- [ ] 👤 In Xcode, StoreKit Configuration is **None**, then **Product > Archive**.
- [ ] 🤖 `scripts/check_archive.sh` reports no problem. If it does, do not upload.
- [ ] 👤 In the Organizer: **Distribute App > App Store Connect**.
- [ ] 🤖 `scripts/upload_downloads.sh --release`, then commit `downloads-host/released.txt`. This keeps the art for this version online for good. Do it for every uploaded version, before the art changes again.

## 4. Test with TestFlight, 2 to 3 days 👤

Outside testers need Apple's beta review for the first build of a version, often about a day.

Install it **over** the App Store version. Do not delete the app first, because that is how players get it.

- [ ] Opens, and Settings shows the new version number.
- [ ] A half-finished painting from before the update is still there and can be finished.
- [ ] Owned packs are still owned, and downloaded paintings open in airplane mode.
- [ ] A pack that is not on the device downloads.
- [ ] Buying a pack works (free in TestFlight), and so does **Restore**.
- [ ] The headline thing works on iPhone and iPad.
- [ ] Friends have tried it, and nothing on the urgent list is open.

Found a problem? Fix it, raise the build number (`set_version.py` with the same version) and start again at step 1.

## 5. Submit 👤

- [ ] App Store Connect: new version, choose the build, paste What's New.
- [ ] **New pack only:** its in-app purchase exists with exactly the same ID and price as in `docs/APP_STORE_LISTING.md`, is **Ready to Submit**, and is sent for review with this version.
- [ ] **Manually release this version** is chosen.
- [ ] **Phased release over 7 days** is on.
- [ ] Press **Submit for Review** a few days before the weekend you want to release. Review usually takes about a day, sometimes longer.

Rejected? Give the agent Apple's message. Players keep the current version meanwhile.

## 6. Release

- [ ] 👤 New in-app purchases are approved too, not only the app.
- [ ] 👤 Press **Release** on the morning of your first free day of the weekend, so you are free that day and the next. Approved earlier in the week? It waits until you press.
- [ ] 🤖 Tag the commit the archive was built from: `git tag v<version> <commit>`. Push the tag when Omer agrees.
- [ ] 🤖 Add a line to the log below.

## 7. Watch: days 1, 3 and 7

- [ ] 👤 Crashes: Xcode > **Window > Organizer > Crashes**, and App Store Connect. Only players who share data with developers are counted.
- [ ] 👤 New reviews and support email.
- [ ] 👤 **New pack:** at least one sale, or buy it yourself, to know it works.
- [ ] 🤖 Look into anything found.

Something on the urgent list? **Pause the phased release** first (up to 30 days in total), then follow Urgent fix. A pause only stops automatic updates: anyone can still update by hand.

## Urgent fix

For crashes, lost progress, purchase problems and downloads that fail.

1. 👤 Pause the phased release if one is running.
2. 🤖 Paintings won't download? Check the host first (`scripts/check_archive.sh` tests every file). Uploading the files again may fix it **without an app update**.
3. 🤖 Branch from the released tag (`v<version>`), so no unfinished work goes along. Fix only this problem, and add a test that failed before.
4. 🤖 Raise the last version number with `set_version.py`. Run the full test suite.
5. 🤖👤 Steps 2 and 3 above.
6. 👤 No friends' test. Do the step 4 list yourself on iPhone and iPad.
7. 👤 Submit with **phased release off**, and ask Apple for an **expedited review** (developer.apple.com/contact/app-store). Use it only for real emergencies.
8. 👤 Release to everyone. 🤖 Merge the fix into `main`.

## Log

| Version (build) | Released | Headline | Commit | Problems found |
|---|---|---|---|---|
| 1.0.0 (1) | not yet | First release | | |
