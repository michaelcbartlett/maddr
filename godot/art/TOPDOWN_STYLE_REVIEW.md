# Top-down character style review

The older 2D game remains the main game. Color is restored through the original
albedos, a restrained color finish and brighter blue night lighting. The illustrated
3D scenes and their assets are preserved as a separate experiment.

## Target style

Use the Doctor as the anchor: expressive anatomy, compact bodies, ink contours,
visible pixel detail and shaded materials. The detective, female patrol, brutes,
shield officer, medics, dog, drone and witch provide useful supporting references.
Keep role silhouettes distinct while matching their contour weight, shading and
pixel density. Compare at actual game size, in both idle and locomotion.

## Isolated candidates

These are visual judgments for a redraw pass, rather than automatic asset-quality
scores. Open `Review Top Down Art.bat` to compare them beside the Doctor.

| Character | Mismatch | Direction |
| --- | --- | --- |
| Male patrol | Square oversized head and very short limbs | Match the female patrol's head/body balance and Doctor's detail density |
| Undercover | Large head and toy proportions | Use detective proportions, keeping jacket and cap |
| FBI | Small head, long narrow anatomy | Broaden the silhouette and bring head/body balance toward detective |
| Legacy SWAT | Tiny low-resolution idle with mixed authored clips | Rebuild the complete state set at the shield officer's drawing scale |
| Ironclad | Toy proportions and broad flat surfaces | Keep the heavy silhouette; match the brutes' textured armor treatment |
| Surge | Graphic flat suit and a different proportion system | Match the witch/Doctor contour and material shading |
| Police captain | Borderline: narrow head and elongated torso | Review in motion before committing to a redraw |

The gallery's Legacy tab separately identifies procedural civilians, guards,
plainclothes variants, robot dog and remaining bosses that still use the coarser
original pixel grid. Vehicles and deployable gadgets are separate prop families.

## Isolation and preservation

`topdown_style_review.json` records the groups and reasons. The review scene loads
the actual game sheets and animation rates, with a common ground line and no
per-character resizing. It supports idle and walk, plus paged groups.

No source art was deleted, no enemy roles were removed, and no collision sizes
were changed for this pass. The isolated candidates remain playable until their
replacement animation sets are ready; the gallery makes those candidates concrete
and reviewable without silently substituting another enemy's appearance.

## Verification

`game/tests/topdown_refresh_test.gd` covers normal full-color startup, reduced pill
prices and purchases across waves, duplicate ammo filtering (including stale shop
cards), Thermite stacking, storm timing, audio cleanup and all review groups.
`game/tests/topdown_refresh_preview.gd` captures the real game scene, the grayscale
comparison, two rain frames, a lightning flash and the three gallery groups into
`.local/topdown-review/` at the repository root.
