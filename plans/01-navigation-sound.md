# Feature 4: remove the navigation sound

**Finding:** switching tabs, opening a pack, opening a painting and pressing back all play `foley_page_turn.wav` (0.28s, hiss-like) through `AudioManager.play_page_turn()`. Callers: `scenes/main.gd` (5) and `scenes/atlas/atlas_card.gd` `_trigger_open` (1).

**Decision:** silence. No replacement sound.

## Work
1. Remove every `play_page_turn()` call, the function, its path constant, `foley_page_turn.wav` and its `.import`. Check for other references across the repo, including docs and export config.
2. Trace those four actions end to end, including the painting screen's back button and scene transitions, and confirm no other sound plays from them. Remove one if it does.
3. Keep the haptics. Keep `play_button_tap`, the wax seal, fill notes, ambience and the completion stinger for everything else.
4. Replace the test that requires `play_page_turn` with one asserting that these navigation actions start no foley player.

## Done when
Tabs, pack open, painting open and back are silent; other sounds are unchanged; tests pass.
