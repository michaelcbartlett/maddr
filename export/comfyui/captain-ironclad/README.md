# Captain Ironclad

**Queue Captain Ironclad.bat** prepares the new design's 15 animation clips at
16 steps, five seconds, 24fps and 768x768. **Preview Captain Ironclad Queue.bat**
prints the queue plan without submitting. Test the core actions with
`--shots '325,329,331,335'`. **Remake Animation.bat** retakes one selected clip
with a fresh seed; Captain Ironclad retakes also default to 16 steps.

The set covers idle, approach, taunt, flying-rush wind-up/loop/recovery,
rocket takeoff/air/landing/recovery, punch/recovery, hurt, stagger and death.
Death explicitly reaches both knees, holds briefly, then collapses and holds
the corpse. The game controls movement, targeting, area damage and effects;
clips contain no target, dust, shockwave or explosion. The cape stays attached.

`action-timing.json` records the intended gameplay phases separately from the
five-second generation clips. Identify and retime those phases during import.
The preserved gameplay boss has a locked-direction rush and a telegraphed
landing at the player's sampled position. The new proximity punch includes
a wind-up, one strike and recovery; sidestepping avoids it. Flying rush
presentation has a small visual lift. These hooks do not install the new art
or enable an unreviewed boss in the current-style arena roster.

The supplied artwork remains unchanged in `references/source.png`. Review
generated clips, remove background/ground shadows and generate matched MoGe
maps before importing or enabling this new boss design.
