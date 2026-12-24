# Audio findings (round cut short by quota; fixes committed as bf8b068, client-godot/autoload/audio_manager.gd only, 739/739 tests pass)

## Fixed
### AUDIO-1: Muting logs an engine error every frame; pause does not clear the buffer (medium, reproduced)
- `Condition "active" is true` at clear_buffer: Godot's AudioStreamGeneratorPlayback.clear_buffer() refuses to run while the generator plays (ERR_FAIL_COND(active)). audio_manager.gd:151 (pause) and :240 (every _process frame while muted) both called it. Probe: muted for 1 s = 118 errors over 118 frames; after the fix 0 (work/audio/probe1.log vs probe1_after.log). Mute is saved, so this ran for the whole session for anyone who muted. Harmless to sound, but it was log and CPU spam.
- Fix: pause stops the generator player (resume already calls play() and fetches the playback again); mute just sets voice count to 0.
### AUDIO-2: Ambience stuck almost silent after a pause during a world switch (low, reproduced)
- Pausing within 0.35 s of opening another world killed the crossfade tween before its callback ran. _ambience_crossfading stayed true, the ambience stayed at -44.9 dB on the old stream, and every later sync returned early. The stinger duck expiring mid-crossfade did the same. Probe: before = stuck, after = new stream at -14 dB.
- Fix: the pause branch finishes the swap; the duck expiry skips while a crossfade runs.
### AUDIO-3: Error tap ends with a click (low, offline synthesis)
- Synth voices were cut off at `dur`. The error tap (165 Hz, 100 ms) ended at 39% of its level, a -33.7 dBFS step after player gain. Fill notes ended at -45 dBFS. Fix: a 10 ms release on marimba voices.
### AUDIO-4: Button taps can play twice (medium, by reading; the harness taps did not reach buttons)
- UITheme.attach_button_feedback (also run by apply_pill_button) plays the tap on button_down. About 25 pressed handlers in main.gd and canvas_controller.gd call play_button_tap again (Restore, Choose from Photos, Take a Photo, delete, cancel...). Fix: 120 ms debounce in play_button_tap.
### AUDIO-5: 4 packs play the wrong ambience (low, by reading plus a manifest scan)
- The ambience map is keyed by hard-coded pack ids, and the manifest field biome_theme was never read. cloudbound_isles, grand_alpine_hotel and starlight_express (observatory) and coral_kingdom (archipelago) got the conservatory ambience; the 20 world-packs would all get it too. Fix: fall back to the manifest's biome_theme (cached).

## Confirmed, not fixed
- AUDIO-6 (medium, measured, owner taste): the ambience is effectively inaudible. The files are -30 LUFS and play at -14 dB, so about -44 LUFS. Painting notes are about -21/-17 LUFS (synthesised), zen phrases -34, stinger -24. Suggest raising AMBIENCE_TARGET_DB to about -4 or normalising the files.
- AUDIO-7 (low, measured): the ambience loops are only 8 s long, and each has a seam jump 2 to 6 times the 99.9th-percentile sample step (archipelago 0.030 vs 0.0048). That means a faint click and obvious repetition every 8 s. Needs new or crossfaded loop assets.
- AUDIO-8 (medium, by reading): the profile "Sound Effects" switch sets GameState.muted, which also silences the ambience and zen phrases. The canvas menu calls the same flag "Mute Audio: On/Off". Rename it, or make muted cover SFX only (main.gd:5684, owner decision).
- AUDIO-9 (low, by reading): zen phrases are not ducked or skipped while the completion stinger plays, so they can clash. The error tap's 165 Hz fundamental barely plays on phone speakers.
- AUDIO-10 (low, by reading, owner decision): cancel/close buttons in the photo flow, lightbox and delete confirm play taps even though navigation is meant to be silent.

## Measurements (ffmpeg plus a stdlib script, work/audio/measure.py)
| file | codec | rate | ch | dur s | LUFS-I | true peak dBTP | sample peak dBFS | RMS dBFS | DC | clipped samples | lead silence s | trail silence s | seam jump | 99.9% step | first 10ms dB | last 10ms dB | |x0| | |xN| |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ambience_archipelago.ogg | vorbis | 44100 | 2 | 8.00 | -29.9 | -18.7 | -18.7 | -31.6 | 0.0002 | 0 | 0.000 | 0.000 | 0.0299 | 0.0048 | -35.7 | -35.2 | 0.0001 | 0.0005 |
| ambience_conservatory.ogg | vorbis | 44100 | 2 | 8.00 | -30.4 | -18.9 | -18.9 | -32.1 | 0.0001 | 0 | 0.000 | 0.000 | 0.0215 | 0.0051 | -31.6 | -30.4 | 0.0218 | 0.0003 |
| ambience_observatory.ogg | vorbis | 44100 | 2 | 8.00 | -31.1 | -20.7 | -20.7 | -32.9 | 0.0000 | 0 | 0.000 | 0.000 | 0.0083 | 0.0040 | -35.9 | -32.0 | 0.0023 | 0.0003 |
| stinger_complete.ogg | vorbis | 44100 | 2 | 4.20 | -19.6 | -6.1 | -6.1 | -23.6 | 0.0000 | 0 | 0.000 | 0.887 | 0.0010 | 0.0371 | -27.6 | -180.0 | 0.0010 | 0.0000 |
| zen_phrase_1.ogg | vorbis | 44100 | 2 | 9.50 | -24.1 | -14.3 | -14.3 | -28.6 | 0.0000 | 0 | 0.200 | 1.617 | 0.0000 | 0.0158 | -180.0 | -180.0 | 0.0000 | 0.0000 |
| zen_phrase_2.ogg | vorbis | 44100 | 2 | 9.50 | -23.9 | -14.1 | -14.1 | -27.9 | 0.0000 | 0 | 0.199 | 1.648 | 0.0000 | 0.0184 | -180.0 | -180.0 | 0.0000 | 0.0000 |
| zen_phrase_3.ogg | vorbis | 44100 | 2 | 9.50 | -24.4 | -14.1 | -14.1 | -29.4 | 0.0000 | 0 | 0.199 | 2.192 | 0.0000 | 0.0158 | -180.0 | -180.0 | 0.0000 | 0.0000 |
| foley_button_tap.wav | pcm_s16le | 44100 | 2 | 0.06 | -inf | -16.1 | -16.1 | -30.1 | 0.0010 | 0 | 0.000 | 0.007 | 0.0005 | 0.0144 | -23.1 | -64.5 | 0.0000 | 0.0005 |
| foley_wax_seal.wav | pcm_s16le | 44100 | 2 | 0.35 | -inf | -5.8 | -5.9 | -19.3 | 0.0013 | 0 | 0.000 | 0.000 | 0.0152 | 0.0172 | -9.3 | -57.0 | 0.0168 | 0.0017 |

## Generated notes, offline port of _process (work/audio/synth.py; WAVs in work/audio)
| scenario | fill notes played | max voices | pre-clamp peak | samples clamped at 0.85 | voices evicted | loudest evicted voice at cut (after -6 dB) | largest end-of-note step (after -6 dB) |
|---|---|---|---|---|---|---|---|
| single_fill | 1 | 2 | 0.296 (-10.6 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0089 (-47.0 dBFS) |
| error_tap | 0 | 1 | 0.149 (-16.6 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0410 (-33.7 dBFS) |
| swatch_complete | 0 | 2 | 0.401 (-7.9 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0012 (-64.5 dBFS) |
| fast_sweep_3s | 60 | 8 | 0.602 (-4.4 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0111 (-45.1 dBFS) |
| fast_sweep_plus_swatch | 60 | 10 | 0.665 (-3.5 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0111 (-45.1 dBFS) |
| steady_tapping_8_per_s | 25 | 4 | 0.407 (-7.8 dBFS) | 0 (0.00%) | 0 | 0.000 (-999.0 dBFS) | 0.0111 (-45.1 dBFS) |

No clipping: the worst realistic case (a fast drag sweep plus two swatch chords) peaks at -3.5 dBFS before the 0.85 clamp, then gets -6 dB player gain and the -1 dB master limiter. The 10-voice cap was reached but no voice was evicted.

## Checked and fine
- Sample rates are all 44.1 kHz. No clipped samples, no DC offset, and no leading silence on foley or stinger (zen phrases have 0.2 s by design).
- Buses are made at runtime with a -1 dB HardLimiter on Master. Foley uses 3 round-robin players.
- iOS: session_category=0 (Ambient) respects the silent switch and mixes with the user's music, which is right for a cozy game. Godot's iOS layer maps audio interruptions to focus out/in. The native plugin was not checked (round cut short).
- The pause/resume path resumes ambience and generator (probe).
