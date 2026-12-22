"""Build the scenery pack (export/comfyui/scenery): one short render per street-corner and finale prop.
Each borrows an existing game sprite as its art-style reference. Queue with tools/pixelstudio/queue_h3_animations.py
--pack export/comfyui/scenery --state-dir .local/scenery, then run tools/scenery/import_scenery.py."""
import json
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]; PACK = ROOT / 'export/comfyui/scenery'; ART = ROOT / 'godot/art'
BG = (30, 44, 58)
STYLES = {'building': ('bank/facade.png', 700), 'street': ('street/furniture/bus_shelter.png', 480), 'wood': ('bank/teller.png', 480), 'metal': ('bank/vault.png', 640)}
FRONT = 'seen straight from the front and very slightly from above, so a thin strip of its top is visible'
P = {
 101: ('shop_diner', 'building', 'a wide single-storey 1950s DINER building: chrome and teal panels, a long row of warm lit windows with red booths inside, a glass double door in the middle, a striped red awning and a flat roof. A plain blank neon-edged sign board above the door'),
 102: ('shop_pawn', 'building', 'a wide two-storey brick PAWN SHOP building: dark red brick, green-painted wooden shopfront, two display windows with guitars and clocks behind a folding steel grille, three hanging gold balls, upstairs sash windows, one lit, and a flat parapet roof'),
 103: ('shop_laundromat', 'building', 'a wide single-storey LAUNDROMAT building: cream and pale blue tiles, one large lit window showing a row of round washing machines, a glass door, a faded blue awning and a flat roof with a small vent'),
 126: ('shop_grocer', 'building', 'a very wide low single-storey GROCER shop building, a perfectly flat front elevation with NO side wall visible: tan brick, a green-and-cream striped awning over crates of oranges, apples and cabbages, a warm lit shop window, a wooden door and a flat parapet roof'),
 105: ('tree', 'street', 'ONE leafy city street tree: a thick brown trunk and a full round dark-green crown, standing in a square iron grate'),
 106: ('fountain', 'street', 'ONE round stone park fountain: a wide low basin of water with a two-tier stone centrepiece and small falling streams'),
 107: ('market_stall', 'street', 'ONE closed wooden street-market stall: a counter with empty crates under a red-and-white striped canvas canopy on four posts'),
 108: ('hedge', 'street', 'ONE long low clipped rectangular garden hedge, dark green, about five times wider than tall'),
 109: ('stairwell', 'building', 'ONE rooftop stairwell hut: a small square gray-brick cabin with a flat metal roof, a single heavy steel door and a caged lamp above it'),
 110: ('water_tower', 'street', 'ONE old New York rooftop water tower: a round wooden barrel tank with iron hoops and a conical roof on four crossed steel legs'),
 111: ('helicopter', 'metal', 'ONE small dark navy civilian helicopter parked on its skids, seen exactly from its left side facing right: round glass cockpit, thin tail boom, tail rotor and a two-blade main rotor lying level'),
 127: ('skylight', 'street', 'ONE wide low raised rooftop skylight: a rectangular steel-framed glass box with many panes glowing soft blue, sitting directly on a low steel kerb as wide as itself'),
 128: ('ducts', 'street', 'ONE long low straight horizontal rooftop ventilation duct: galvanised square steel sections lying flat, with two round spinning-vent caps standing on top and short feet along its whole length'),
 114: ('strongbox', 'metal', 'ONE heavy steel strongbox crate on a low wheeled cargo trolley, with brass corners and a round combination dial on its front'),
 130: ('reception', 'wood', 'ONE wide office reception desk: a long plain dark-blue and oak counter, its front panels completely blank, with a glass screen, a telephone, a desk lamp and paper trays'),
 116: ('cell', 'metal', 'ONE wide holding cell: a concrete-walled bay behind a full front of vertical steel bars with a barred door, a bench and a bunk inside'),
 117: ('lockers', 'metal', 'ONE row of six tall blue-gray steel police lockers with vents, one door slightly open'),
 118: ('evidence_shelf', 'metal', 'ONE wide steel warehouse shelf unit packed with brown cardboard evidence boxes, tagged bags and a few sealed crates'),
 119: ('detective_desk', 'wood', 'ONE detective office desk: a wooden desk with a bulky old computer monitor, a green banker lamp, stacked folders and a coffee mug, with a swivel chair behind it'),
 120: ('filing', 'metal', 'ONE group of three tall olive metal filing cabinets side by side with papers stacked on top'),
 121: ('server_rack', 'metal', 'ONE bank of three tall black computer server racks side by side with rows of small cyan and violet lights'),
 122: ('holo_table', 'metal', 'ONE large oval high-tech briefing table of black metal with a glowing cyan holographic map of a city floating just above its surface'),
 138: ('spy_console', 'wood', 'ONE wide secret-agent command console: a solid gray steel desk cabinet reaching the ground along its whole width, with three glowing cyan screens and rows of buttons on top'),
 139: ('gadget_case', 'wood', 'ONE wide glass display case on a solid gray steel cabinet reaching the ground along its whole width, softly lit inside, holding secret-agent gadgets: a wristwatch, a pen, a briefcase and goggles'),
 125: ('data_core', 'metal', 'ONE tall cylindrical data core: a black steel pedestal and cap with a glass tube between them, holding a bright violet glowing crystal drive'),
}
def main():
    for name, (src, width) in STYLES.items():
        im = Image.open(ART / src).convert('RGBA'); im = im.resize((width, round(im.height * width / im.width)), Image.NEAREST)
        out = Image.new('RGBA', (768, 768), BG + (255,)); out.alpha_composite(im, ((768 - im.width) // 2, 640 - im.height)); out.convert('RGB').save(PACK / 'references' / f'style-{name}.png')
    rows = []
    for n, (name, style, what) in P.items():
        prompt = f"""subject_definitions:
<Subject 1> is a NEW object: {what}.
<Picture 1> shows a DIFFERENT object and is an art-style reference only. <Picture 2> is a calibration swatch only; never render its object.

summary:
[reference generation] A motionless game scenery sprite of <Subject 1>, drawn in the art style of <Picture 1>.

retention_analysis:
<Picture 1>: partially preserved - ONLY its rendering style: detailed crisp pixel art, dark outline, hard-stepped shading, soft light from above, and its frontal camera angle. NOT preserved: its design, shape, colors, lettering and emblem.
<Picture 2>: not preserved.

detailed_description:
Exactly one object, <Subject 1>, from the very first frame, {FRONT}, centred, whole and upright, filling about 85 percent of the frame width or height with a clear margin on every side. Absolutely static still image: nothing moves.
Crisp pixel art with a dark outline. Fixed orthographic camera. Flat solid dark blue-gray background, the same in every frame, never black. No people, letters, words, logos, ground, street, floor, cast shadow, smoke, rain or camera movement.

overall_soundscape:
Silent.

non_diegetic_music:
N/A"""
        # From 127 on, a second style picture replaces the calibration swatch, whose bar-and-leg shape leaked into wide objects.
        second = 'style-building.png' if n >= 127 else 'proxy-grip.png'
        if n >= 127: prompt = prompt.replace('<Picture 2> is a calibration swatch only; never render its object.', '<Picture 2> shows another DIFFERENT object, also an art-style reference only.')
        rows.append(dict(id=f'{n}-{name.replace("_", "-")}', state='still', kind=name, seconds=1, fps=24, subject_reference=f'style-{style}.png', item_reference=second, motion_reference=None, prompt=prompt))
    (PACK / 'animation-queue-manifest.json').write_text(json.dumps(rows, indent=2), encoding='utf-8'); print(len(rows), 'rows')
main()
