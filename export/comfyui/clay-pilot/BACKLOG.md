# Clay rollout backlog

Requests collected while piloting the claymation style (2026-11-27). Pilot clips live in
`export/comfyui/clay-pilot/` (701–724). Import standard: 2 texels per world pixel, soft edges,
linear filtering (`tools/pixelstudio/import_h3_clay_pilot.py`).

## The Doctor

- **Keep the movement lean.** He currently tilts procedurally into his movement, and that must
  survive on the clay rig. Clay walk/run prompts should lean into the stride so the art supports it.
  There must be a strong sense of motion whenever he moves.
- **Arm motion matters most.** Sweep guides must be fitted to his own shoulder pivots and arm lengths
  (done for 723/724). Review elbow straightness and pivot before importing.
- **Both facing sides.** In the 3/4 view, facing left puts his off hand nearest the camera. Mirroring
  the right-facing art would put the wrong hand in front, so every gun action (sweeps, recoil, dual fire,
  charge release, grapple) needs a left-facing set with near/far arms swapped.
- **Turning micro-animations.** Short transitions rotating from facing right to facing left and back.
- **Running and dash.** Run cycle, dash start/hold/stop, sprint.
- **Respawn sequence.** The neural-link satellite beams down into a vat containing only his brain; his
  clay body is sculpted up around it, stop-motion style, until he steps out dressed. Replaces or extends
  the current clone-vat return.

## Enemies

- **Cop:** idle (done, imported as `cop_clay`), walk, strike, and deaths 704–710 queued. Needs the rest of
  the state set (hurt, stagger, stunned, frozen, sick, hypnotized, tazed, burning, fooled).
- **Detective:** idle, aim-walk and shoot queued. Needs **flee / running for safety** (the pixel version
  was clip 143) plus backpedal, cornered, reload and the death set.
- **Gore:** the clay death set (squish, pop apart, melt, pancake, kiln-baked, head pop, radiation melt to
  a clay skeleton) should be repeated per enemy type. In-game splatter, stains and gibs need a clay
  restyle (clay blobs, flattened smears, chunks) to match.
- **Dog:** clay reference approved (green screen, elevated 3/4).

## Props and weapons

- **Police car:** eight-view clay sheet is good except the two straight side views (camera too low,
  lit from the front). Regenerate the side view to match the diagonals and mirror it.
- **Guns:** the ray and repeater sets share one body. Cut into a body plus barrel parts with
  `tools/pixelstudio/cut_clay_guns.py` once the sheets are saved to `sources/`. The first purple
  pistol needs a flat side-on redo. A flared "sonic horn" barrel is wanted (prompt as a toy prop).

## Parked, not deleted

- Melee and size pills are hidden from play. Possible later idea: when the right trigger is not firing,
  the off hand swings a melee weapon; firing switches to gun only. Test only after clay is fully in.
- The negative-space 3D walker (noir) style is kept for a possible bonus dream sequence.

## Handoff (2026-11-28): next steps to wire the clay characters in

State: `cop_clay` (idle, walk, attack, death_melt) and `det_clay` (idle, walk at 18 fps, shoot, 31-frame aim bank)
are imported, graded, 2x soft, and listed in art/enemies/edited.json as sprite variants. They are not spawned yet.
`doctor_clay` (idle only, 92 px) is a lighting-demo stage, not the layered rig.

1. Import the approved deaths: 704 squish (retake) as `death`, 706 melt as `death_poison`, 708 baked as
   `death_burnt` (cop). Then queue the remaining cop states (run, hurt, stagger, stunned, frozen, sick,
   hypnotized, burning) and the detective's (flee, backpedal, cornered, hurt, stunned, frozen, sick, hypnotized,
   burning, deaths) from the pixel prompts in build_h3_cop.py / build_h3_detective.py, reworded for clay.
2. Add a project setting (e.g. art/clay_ready) and spawn cop/det as cop_clay/det_clay when it's on; preload
   their sheets on the loading screen. Female cop needs a clay set before wave 1 can switch.
3. Grounding (approved look): per-boot contact slivers plus a soft cast shadow pivoting on the stance midpoint,
   blurred more toward the tip (fx/soft_shadow.gdshader). Prototype lives in game/tests/clay_light_orbit.gd;
   move it into enemy drawing, with boot positions stored per frame at import.
4. Doctor: layered rig import for clay (body + arm/gun layers from 723/724 first takes, user-approved).
