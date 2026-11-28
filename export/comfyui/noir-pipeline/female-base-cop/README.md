# Female base cop — illustrated street playtest

The complete set is installed under `godot/art/noir-female-base-cop`: eight static
views with MoGe maps and 64 animation clips, each with 12 reviewed frames and
matching exact-frame MoGe maps.

Directions: east, southeast, south, southwest, west, northwest, north, northeast.
Actions: walk, baton hit, backward blaster death, collapse, poison death,
green radiation melt, charred fire death, electric death.

Run `Open Female Cop Preview.bat` at the repository root. The normal base-cop
combat test also includes her alongside the male officer. Both use the same
opening combat tuning, collision, AI, damage routing and procedural effects.
This is the illustrated 3D playtest integration, separate from the older game.

The reference sheet is `references/turnaround-v2.png`. Queue manifests for
combat and shot deaths are in the adjacent `female-base-cop-combat` and
`female-base-cop-shot-deaths` folders. The pipeline uses
`NOIR_COP_VARIANT=female`; leaving that variable unset selects the male set.

Frozen source videos, review notes, selected-frame lists and cleaned proofs
are retained under `.local/noir-female-base-cop*`. Installation requires visual
source review, separate clean-frame review, and exact-frame MoGe generation.
`Queue Female Base Cop.bat` can resume missing jobs without duplicating completed
ones; it collects review sheets rather than automatically approving artwork.

Validation completed:

- Art provenance audit: 64/64 clips, 768 frames, zero errors.
- Female runtime checks: 137 passed.
- Shared combat checks: 94 passed.
- GPU review of all eight walking views, live mixed-cop battle, and real blaster
  knockback through landing.
