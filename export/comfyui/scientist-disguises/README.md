# Scientist disguises

- `Queue Disguise Walks.bat`: four standard walk loops, IDs 371–374 (police, bowler/cane, plant, crossing guard).
- `Queue Disguise Trigger.bat`: normal scientist's single activation gesture, ID 375.

All clips use 8 steps, 5 seconds, 24fps and a locked 768-square canvas. Existing source images are preserved under `references/*-source.png`. The launchers share an isolated submission ledger and skip identical jobs. Use `Remake Animation.bat` to retry a bad seed. No jobs are submitted by the builder.

The game supplies a comic smoke puff with a soft noise cue, chooses a random outfit (avoiding immediate repeats), and restores the normal scientist on any deliberate combat action or another consumable. Walking and aiming alone preserve the disguise. Existing four-second duration is retained. Only a walk loop is needed per costume; a held frame supplies its idle. Cane, plant and STOP sign are accessories, not weapons.

The four transparent cutouts under `godot/art/disguises` are live still-art stand-ins. Animated walks and the activation gesture still require generation, review, MoGe and import. The smoke is drawn separately so it covers the swap and never contaminates body normal maps.
