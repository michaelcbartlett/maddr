# Pursuer drone

**Queue Pursuer Drone.bat** queues eight clips at **8 steps**, five seconds,
24fps, 768x768. **Preview Pursuer Drone Queue.bat** prints the plan without
queueing. Test hover and fast chase with `--shots '341,344'`.

The set covers hover, slow chase, acceleration, fast chase, braking, hurt,
shutdown and death. Four rotor guards remain fixed; blades rotate inside them.
World motion and speed buildup belong to the game, with a finite speed cap.
The supplied original faces screen-left, so the prompts retain that view.

`references/source.png` has the side-panel NYPD lettering removed. The original
is preserved as `source-before-unbranding.png`. All panels remain blank.
The new drone is planned as the wave-11 pursuer, with speed increasing every
second alive. `behavior-plan.json` records that intent; it is not activated in
the current roster until animation review, matched MoGe maps and sprite import.

Output IDs are `341-pursuer-hover` through `348-pursuer-death`.
Submission ledger: `.local/h3-pursuer-drone-queue`.
**Remake Animation.bat** can retake one bad clip with a fresh seed.
