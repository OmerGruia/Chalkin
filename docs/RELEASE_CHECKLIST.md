# Release checklist

For every App Store update after 1.0. The first release also needs [AFTER_ENROLLMENT.md](../AFTER_ENROLLMENT.md).

**Who:** 🤖 = the agent does it. 👤 = Omer does it. The agent never presses Submit or Release, and never ticks a 👤 step that Omer did not confirm.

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

## It is mandatory

`scripts/release_check.py` guards every release, also the first one and urgent fixes:

- **Xcode refuses to archive** until all automatic checks passed for exactly the game file, version and code that go into the app. Any later change to the game needs a new run.
- **Nothing is submitted** until `python3 scripts/release_check.py ready` says READY: every step for people in `docs/releases/<version>-<build>.md` is ticked, or marked `[-]` with a reason.

Apple's website cannot be locked, so that second rule is a promise: no READY, no Submit. Never edit `build-ios/release_ok.json` or take the "Release gate" phase out of the Xcode project to get past it. Fix what it found.

**What the automatic checks do:**

| Check | Why |
|---|---|
| Everything committed, new version number, iCloud on | The app can be rebuilt later, and Apple accepts it |
| Script tests and the full game tests | More than 1,000 checks of single parts |
| Play the game file | Plays the exported `Chalkin.pck` itself on an iPhone and an iPad screen with real taps: paint, undo, own a pack, download a painting from the real host, get killed, open again without internet, finish the painting |
| Update from older versions | Opens the save files of every released version: packs, coins, progress and colors are all still there |
| Paintings on the web | Downloads every painting of every pack and compares each byte |

Not covered by a computer: real purchases, Restore, mobile data, the feel on a device, and Apple's own services. That is what the steps for people are for.

## 1. Prepare 🤖

- [ ] Everything for this update is merged to `main`.
- [ ] **New pack only:** `pipeline-python/.venv/bin/python scripts/new_album.py <pack> --release <planned release day>`, then the version command it prints. It moves the pack to the released list and adds the product to the StoreKit file and the listing.
- [ ] Otherwise: `python3 scripts/set_version.py <version>` sets the version and raises the build number in all three places.
- [ ] A new feature or a fixed bug has a test. If it is something every player does, it is also in `client-godot/tests/e2e.gd`.
- [ ] What's New is drafted in `docs/APP_STORE_LISTING.md`.
- [ ] Changed paid paintings are uploaded first, because the art must be online before anyone has the new app: `pipeline-python/.venv/bin/python scripts/build_downloads.py && scripts/upload_downloads.sh`
- [ ] All of it is committed.

## 2. Automatic checks 🤖

- [ ] `python3 scripts/release_check.py` says PASSED. It also exports the game file for Xcode and writes the record for this release.
- [ ] `python3 scripts/release_check.py device "Omer's iPhone"` and the same for the iPad: installs the checked build and sees that it opens and stays open.

## 3. Build

- [ ] 👤 In Xcode: **Product > Archive**. An error "Not ready for the App Store" says what is missing.
- [ ] 🤖 `scripts/check_archive.sh` reports no problem. If it does, do not upload.
- [ ] 👤 In the Organizer: **Distribute App > App Store Connect**. The build goes to TestFlight.
- [ ] 🤖 `scripts/upload_downloads.sh --release`, then commit `downloads-host/released.txt`. This keeps the art for this version online for good. Do it for every uploaded version, before the art changes again.

## 4. Steps for people, 2 to 3 days with TestFlight

`release_check.py` copies this list into the record of the release. Tick it there: Omer tells the agent what worked, and the agent ticks it.

Install the TestFlight app **over** the App Store version. Do not delete the app first, because that is how players get it. Outside testers need Apple's beta review for the first build of a version, often about a day.

<!-- steps -->
- [ ] 🤖 Opened and stayed open on Omer's iPhone and iPad (`release_check.py device`).
- [ ] 🤖 `scripts/check_archive.sh` found no problem, and `released.txt` is committed.
- [ ] 👤 TestFlight on the iPhone, over the old version: it opens, Settings shows the new version, and a half-finished painting is still there and can be finished.
- [ ] 👤 The same on the iPad.
- [ ] 👤 Owned packs are still owned, and downloaded paintings open in airplane mode.
- [ ] 👤 A pack that is not on the device downloads, on Wi-Fi and on mobile data.
- [ ] 👤 Buying a pack works (free in TestFlight), and so does Restore.
- [ ] 👤 The headline thing, or the fix, works on iPhone and iPad.
- [ ] 👤 Friends tried it for 2 to 3 days, and nothing on the urgent list is open. (not for an urgent fix)
- [ ] 👤 App Store Connect: the right build, What's New, and Manually release this version are set.
- [ ] 👤 Phased release over 7 days is on. (not for an urgent fix)
- [ ] 👤 New pack: its in-app purchase has the ID and price from `docs/APP_STORE_LISTING.md`, is Ready to Submit, and goes for review with this version.
- [ ] 👤 Counts, screenshots, description and privacy answers in the App Store are still true.
<!-- /steps -->

Found a problem? Fix it, raise the build number (`set_version.py` with the same version) and start again at step 2. The boxes start empty again, because it is another app.

## 5. Submit

- [ ] 🤖 `python3 scripts/release_check.py ready` says READY.
- [ ] 👤 Press **Submit for Review** a few days before the weekend you want to release. Review usually takes about a day, sometimes longer.

Rejected? Give the agent Apple's message. Players keep the current version meanwhile.

## 6. Release

- [ ] 👤 New in-app purchases are approved too, not only the app.
- [ ] 👤 Press **Release** on the morning of your first free day of the weekend, so you are free that day and the next. Approved earlier in the week? It waits until you press.
- [ ] 🤖 `python3 scripts/release_check.py save-fixture`, so later versions are tested with this version's save files. Without it the next check fails.
- [ ] 🤖 Tag the commit the archive was built from (`commit` in `build-ios/release_ok.json`): `git tag v<version> <commit>`. Push the tag when Omer agrees.
- [ ] 🤖 Add a line to the log below, and commit it with the record and the save files.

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
4. 🤖 Raise the last version number with `set_version.py`.
5. 🤖 `python3 scripts/release_check.py --urgent`. All automatic checks still count; only the friends' test and the phased release are left out.
6. 🤖👤 Step 3, then the steps in the record, on iPhone and iPad.
7. 👤 When `ready` says READY: submit with **phased release off**, and ask Apple for an **expedited review** (developer.apple.com/contact/app-store). Use it only for real emergencies.
8. 👤 Release to everyone. 🤖 Merge the fix into `main`.

## Log

| Version (build) | Released | Headline | Commit | Problems found |
|---|---|---|---|---|
| 1.0.0 (1) | not yet | First release | | |
