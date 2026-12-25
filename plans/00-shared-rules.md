# Shared rules for every feature

- Godot 4.7 / GDScript. The iOS build uses a stripped 2D-only template: avoid deprecated APIs and engine modules the project does not already use.
- Main UI: `client-godot/scenes/main.gd` (6.5k lines). Put new UI in its own script; keep `main.gd` edits to thin hooks.
- Match the existing look: `GameState.get_tokens()`, `UITheme` helpers (paper card, pill button, serif title), day and night themes, phone (single column) and iPad.
- Honor `GameState.reduced_motion`, `GameState.muted`, safe areas and touch targets of at least 44pt. Scrims must block input to what is behind them.
- Free layers and tweens properly. `settings_changed` rebuilds the shop, so overlays must not live inside the rebuilt tree.
- Do not change prices or existing SKUs, or remove existing behavior the plan does not mention.
- Tests: add cases to `client-godot/tests/run_headless_tests.gd`. Baseline is 446 passed, 0 failed. Run from the repo root (about 4 seconds):
  `godot --headless --path client-godot --script res://tests/run_headless_tests.gd`
  Create worktrees with `scripts/new_worktree.sh <branch>`: it reuses the main checkout's import cache. Without it, run `godot --headless --path client-godot --import` once first (about 45 s on all cores).
- Never weaken or delete a test to get a pass, unless the plan removes the behavior it covers.
- Git: the working tree has many unrelated changes under `pipeline-python/raw_art/`. Never stage, restore, stash or clean them. Stage your own files by explicit path. Never use `git add -A`, `git add .` or `git commit -a`. Do not push.
- Do not run `--export-debug "iOS"`, install on devices, or edit `build-ios/`.
