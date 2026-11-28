# Scientist death and clone relay

Run `Queue Scientist Clone Relay.bat` from the repository root to submit three 5-second, 24fps body clips at 8 sampling steps. `Preview Scientist Clone Relay Queue.bat` validates without submitting. Both use an isolated queue ledger and accept the normal queue script arguments (such as `--shots 361`). Use `Remake Animation.bat` for a fresh seed on one bad clip.

- 361: death, head readable for upload, knees buckle, collapse, corpse hold.
- 362: dormant upright clone receives memories.
- 363: clone wakes and regains its confident stance.

The game draws the brainwave signal, satellite relay, tank, injector and teleporter independently, so these effects do not need to be regenerated with each character clip. Original scientist reference is retained in `references/source.png`. Both hands stay empty. No gore or detached brain.

The starter walkable lab and neural relay are wired into the game using the existing rig as placeholder body art. These new generated body clips are not imported yet. New Game skips the lab and teleports directly into world one. The lab appears after death and is the departure point for the next run. Lab art/layout remain provisional for later dedicated sessions.
