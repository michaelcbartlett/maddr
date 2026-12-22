# Replace game sounds

Replace a recording with a file of the same name and format, run `tools/audio/level_recordings.py <cue>` so it sits in the mix, then relaunch the game from this project. The project reads the source recording on playback. For a packaged game, reimport the changed files in Godot and export a new build.

| Location | What you hear |
| --- | --- |
| `effects/` | WAV cues for attacks, abilities, pickups, menus, bosses and transitions. `boom.wav` can have extra takes named `boom_2.wav` to `boom_8.wav`; the game rotates through whatever is there. |
| `weapons/` | Numbered variations for each gun frame, impacts, ricochets and blades. Each shot selects a variation. To replace a whole family, replace each numbered file in that family. |
| `weather/rain_loop.ogg` | Looping rain in the lab and on the street. Keep the loop seam smooth. |
| `weather/thunder.ogg` | Thunder following a lightning flash. |
| `doctor_diabolical_scratch.mp3` | Looping wave and depot music. |

Hits on enemies use numbered families in `weapons/`: `laser_hit`, `bullet_hit` (bullets and blades), `metal_hit` (shields and robots) and `crit_hit`. Bullets that hit walls use `ricochet`. Robot deaths share `prop_break`.

## How the sounds are made

Most cues were generated on this PC with MiniMax H3 in ComfyUI, then cut and leveled. To redo one, start ComfyUI and run these with its Python:

1. `tools/audio/make_recipes.py > recipes.json` holds the description of each sound. Edit it to change a cue.
2. `tools/audio/generate_sfx.py recipes.json <raw folder> <cue>` makes the raw takes, about 30 seconds each.
3. `tools/audio/master_sfx.py <raw folder> <cue>` cuts them for review. Add `--install` to put them in the game.

The older `build_*` and `install_*` scripts made the previous sounds. Do not rerun them.

## Mix

`LEVELS` in `tools/audio/master_sfx.py` sets how loud each cue should be in play. `GROUPS` in `fx/sfx.gd` holds the matching gain for the `weapons/` families; cues in `effects/` have their level in the file. If you change a gain in `GROUPS`, change `LEVELS` too, or the tools will cancel it out.

## Effect filename guide

| Use | WAV filenames (without extension) |
| --- | --- |
| Weapons and impacts | las (laser), bul (bullet), raz (razor), ebul (enemy bullet), hum, boom, thud, zap, capshot (charged laser), capclick (timing cue) |
| Movement and abilities | arrival, disguise_poof, throw, shrink, squish, kick, frz (freeze), mind, melt |
| Enemy and boss cues | hurt, kill, bosskill, slam, charge, leap, blink, shard, nova, eyelaser, moon, siren |
| Pickups and objectives | break, pick, cash, crate, key, gotkey, vault |
| Menus and transitions | ui, select, reroll, buy1, buy2, clear1, clear2, win, lose, logo, logo2 |
| Sustained beam touching an enemy | beam_contact (seamless loop) |
| Ordinary enemy deaths | enemy_death_1 to enemy_death_10 (random variation) |
| Melee and fallback recordings | punch, stab, slash, whip. Recorded knife and sword variants take precedence over stab and slash when used. |

The effect, numbered weapon and weather recordings include original source credits in their folders. `clear2` and `logo2` are intentionally silent because `clear1` and `logo` carry the full sting. Godot manages the adjacent `.import` metadata.
