# Replace game sounds

Replace a recording with a file of the same name and format, then relaunch the game from this project. The project reads the source recording on playback. For a packaged game, reimport the changed files in Godot and export a new build.

| Location | What you hear |
| --- | --- |
| `effects/` | Individual WAV cues for attacks, abilities, pickups, menus, bosses and transitions. |
| `weapons/` | Numbered variations for each gun frame, impacts, ricochets and blades. Each shot selects a variation. To replace a whole family, replace each numbered file in that family. |
| `weather/rain_loop.ogg` | Looping rain in the lab and on the street. Keep the loop seam smooth. |
| `weather/thunder.ogg` | Thunder following a lightning flash. |
| `doctor_diabolical_scratch.mp3` | Looping wave and depot music. |

Hits on enemies use numbered families in `weapons/`: `laser_hit`, `bullet_hit` (bullets and blades), `metal_hit` (shields and robots) and `crit_hit`. Robot deaths share `prop_break`. The laser, metal and critical hits are stand-ins built by `tools/audio/build_hit_sounds.py`; do not rerun it after installing replacements.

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

The effect, numbered weapon and weather recordings include original source credits in their folders. `clear2` and `logo2` are intentionally silent because `clear1` and `logo` carry the full sting. Keep the existing mix levels in mind when auditioning replacements. Godot manages the adjacent `.import` metadata.
