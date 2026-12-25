# Notifications

Owner decisions, 2026-12-26.

## Painting reminders (in 1.0, built)
- Only about an unfinished painting. No streaks, no hints reminders, no "almost finished pack".
- After 2, 7 and 21 days away, then silence until the player comes back. 19:30 in the player's own time.
- Calm and specific: "Koi Pond is 72% painted" / "Pick up where you left off." Banner with the half-painted picture, no sound, no badge.
- A painting made from the player's own photo is called "Your painting" and has no picture: a lock screen is not private.
- Chalkin asks once, on Home, after the player leaves a painting halfway and has finished at least one. iOS asks only after a yes. Later: Settings > Painting Reminders.
- Local notifications, no server. Code: `autoload/reminders.gd`, `ui/reminder_card.gd`, `ios/plugins/chalkin_share/chalkin_notify.h`.
- In an install from Xcode's Run the first reminder comes about two minutes after leaving the app.

## New album news (after launch, not built)
- Real push through CloudKit, with the first album update, once the developer account is approved.
- It promotes something for sale, so it needs its own yes and its own switch (App Review Guideline 4.5.4), and the privacy policy and review note must change with it.
