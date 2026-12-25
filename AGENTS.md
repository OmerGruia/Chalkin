# Agent rules: spend less compute

Project state and commands: `HANDOFF.md`. Feature rules: `plans/00-shared-rules.md`. Read the section you need, not the whole file.

**Machine:** one 10-core, 16 GB Mac, shared by every agent, Godot and Xcode.

- **Worktrees:** after `git worktree add`, clone the main checkout's import cache before running Godot: `cp -cR <main checkout>/client-godot/.godot <worktree>/client-godot/.godot`. Without it Godot re-imports every texture (about 290 CPU-seconds). Remove a worktree when its branch is merged.
- **Tests:** run the full suite once before handing over, and again only if the code changed since. When several agents run it at once, give each its own `HOME`, because tests write to `user://`.
- **iOS builds:** use `scripts/build_ios.sh`, never bare `xcodebuild` (a relink without its cache takes 37 s on all cores). One build at a time. Only build when the change must be seen on a device.
- **Heavy jobs** (cold import, iOS link, painting rebuilds): one at a time across all agents. Check with `pgrep -fl 'godot|xcodebuild|build_.*packs'`.
- **Waiting:** never `sleep` for a fixed time to wait for work. Run it in the background and wait for its completion notice.
- **Cleanup:** stop every Godot process you start. Delete project copies, captures and traces from your scratchpad when done; copy the project with `cp -cR` (no extra disk), never `cp -R`.

**Usage limits:** on 24 December 2026, 11 parallel reviewers hit the 5-hour limit and six stopped mid-review.

- Run at most 4 agents at once. Give each a separate area and write findings to a file as they go, so a stopped agent loses nothing.
- Do small tasks yourself. Do not start an agent to check a change one test can check.
- `scenes/main.gd` and `scenes/canvas/canvas_controller.gd` are about 5,000 lines each: `grep -n` first, then read the range you need. Send long command output to a file and print only the summary.
