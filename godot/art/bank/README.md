# Northstar Bank art

Created with the built-in ImageGen tool for the existing 2D top-down game.
Original generated images are copied here as `furniture-source-v1.png` and
`facade-source-v1.png`. Nothing depends on files in the generator's output folder.

Runtime assets: `teller.png`, `couch.png`, `coffee_table.png`, `water_cooler.png`,
`oak_panel.png`, `column.png`, and `facade.png`, with aligned `_n.png` relief maps.
`manifest.json` records source cells, crop bounds and native world-pixel sizes.
The importer is `tools/art/import_bank_art.py` at the repository root. It preserves
the generated alpha, crops each cell and downsamples to game scale. Normals are
restrained luminance-derived relief maps, not estimated 3D geometry or MoGe maps.

The furniture and facade use the same south-facing 3/4 orthographic convention as
the existing street props. Floors, reflections, contact shadows, lights and
collision are authored in Godot rather than painted into a static room image.

## Final prompts

Furniture atlas: Use case: game sprite atlas for an existing 2D top-down action
game. Create ONE clean production furniture sprite atlas, transparent background,
1536 x 1024 landscape, 3 columns by 2 rows of equal cells, with generous transparent
gutters and no labels. Camera: the same straight-on elevated 3/4 orthographic view
used by classic top-down beat-em-up sprites: vertical front face and visible top
surface, horizontal edges exactly horizontal, no isometric diagonal rotation.
Render richly detailed crisp pixel illustration with dark ink outlines, shaded
materials, brass hardware, warm oak grain, high fidelity comparable to a polished
illustrated pixel-art city street. One object centered and fully contained per
cell; all objects face SOUTH toward viewer. Top left: large solid dark honey-oak
bank teller counter, polished oak top, carved recessed front panels, brass foot
rail, small green glass banker lamp, brass service grille rising behind counter,
ledger and papers. Top middle: oxblood burgundy tufted leather three-seat
Chesterfield couch, rolled arms, oak feet and brass tacks. Top right: elegant low
oval coffee table, polished solid oak top with bevel and cabriole oak legs, a small
magazine and white coffee cup. Bottom left: office water cooler, translucent blue
water bottle with waterline and a white and dark blue dispenser, red and blue taps
and drip tray. Bottom middle: one broad decorative bank oak wainscot wall section,
rectangular carved oak panels, cream stone cap moulding, tiny brass sconce mounted
at center; no writing. Bottom right: tall bank pilaster/column in warm ivory marble
with subtle gray veins, brass trim, squared capital and broad pedestal. Color
palette warm ivory, aged brass, deep oak brown, oxblood leather, small cool blue
accents. Isolated sprites only, no floor, no cast shadows outside the objects, no
backdrop, no people, no text, no logos, no watermark. Maintain actual alpha
transparency.

Facade: Use case: production environment sprite for a 2D top-down action game.
Create a single complete bank building FACADE cutout on true transparent alpha,
very wide horizontal format, width about 1536 height about 700. Match richly
detailed crisp illustrated pixel game art: dark ink contours, textured shaded ivory
limestone, honey oak and aged brass, comparable to a high-fidelity city street
sprite. Camera straight-on slightly elevated orthographic three-quarter game view,
all horizontal cornices horizontal, no diagonal isometric angle. A grand 1930s bank
frontage, visible front wall only: broad symmetrical ivory stone facade, heavy
carved cornice, six tall pilasters, central double dark oak entrance doors with
glass fanlight, warm glowing windows, brass lamps, shallow wide marble entrance
steps, low stone plinth. Clearly readable dark carved lettering 'NORTHSTAR BANK'
centered above the entrance. Plenty of detailed texture and crisp highlights,
restrained warm interior window light, neutral unlit albedo so game lighting can
shade it. Whole front face and entire steps visible, generous transparent gutters
all sides. No street, no floor extending beyond the shallow steps, no sky, no
people, no cars, no cast ground shadow, no perspective vanishing point, no
watermark. The sprite will sit across the NORTH edge of a playable arena with
characters approximately 90 px tall against a facade displayed 900 px wide.
Preserve genuine alpha transparency.

### Vault wall

Built-in ImageGen prompt for `vault-source-v1.png` (imported as `vault.png` and `vault_n.png`).

Transparent isolated game scenery sprite, landscape canvas. A single 1930s bank vault doorway in a rectangular low, wide paneled dark oak and limestone surround, a heavy closed circular brushed-steel vault door with a brass wheel, rivets and side hinges. Two narrow banks of safe deposit drawers flank the door. Front faces parallel to screen, slight elevated orthographic view, modest visible top ledge, horizontal baseline. Detailed hand-painted realistic 2.5D top-down action RPG environment art, ivory stone and walnut with warm brass glints and cool steel shadows. Width approximately 2.4 times height. Full object cut out on transparent background, no room, floor, ground shadow, text, characters or lettering.
