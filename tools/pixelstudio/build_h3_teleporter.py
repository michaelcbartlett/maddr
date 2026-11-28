"""Prepare one two-reference scientist/chamber transition test."""
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'export/comfyui/scientist-teleporter'
BASE = ROOT / 'export/comfyui/scientist-modular'


def main():
    refs = OUT / 'references'
    refs.mkdir(parents=True, exist_ok=True)
    source = refs / 'chamber-source.png'
    if not source.is_file():
        raise SystemExit('Missing chamber-source.png')
    shutil.copy2(BASE / 'references/scientist.png', refs / 'scientist-source.png')
    reference(refs / 'scientist-source.png', refs / 'scientist.png', 460, 670)
    reference(source, refs / 'chamber.png', 620, 700)
    api = queue.read_json(BASE / 'queue-api-template.json')
    queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 8
    queue.atomic_json(OUT / 'queue-api-template.json', api)
    shutil.copy2(BASE / 'queue-workflow-template.json', OUT / 'queue-workflow-template.json')
    prompt = '''subject_definitions:
<Subject 1> is the ONE mad scientist in <Picture 1>.
<Subject 2> is the ONE teleportation chamber in <Picture 2>.

summary:
[reference generation] A single continuous fixed-camera pixel-art scene: scientist enters the chamber and teleports away.

retention_analysis:
<Picture 1>: fully_preserved - scientist's bald crown, wild white hair, white eyebrows, black square glasses, grin, white lab coat, burgundy shirt, dark trousers, belt and brown shoes. Exactly two arms and two legs, empty hands, no mustache or weapon.
<Picture 2>: fully_preserved - chamber's round base, metal arch, central glass cylinder, cyan rings, gold trim, two coils, top glass orb, side tubes and right-hand control console. Keep its silhouette, proportions and chunky pixel-art outlines unchanged.

detailed_description:
Compose BOTH references together, not two panels. Show the entire chamber near center-right and the full scientist immediately left of its front opening. The scientist is scaled to fit upright inside the cylinder with headroom. All hair, chamber coils, console and base remain visible within generous canvas margins.
0.0-0.5s: chamber stationary, scientist waits just outside the open front entrance, facing three-quarter screen-right.
0.5-2.0s: scientist takes two short steps diagonally screen-right through the open front entrance onto the center of the circular platform. He walks through the doorway, never through a metal side wall. Chamber never moves or changes scale.
2.0-2.7s: scientist stops completely upright inside, empty arms relaxed, feet on platform. Transparent glass allows the whole body to remain readable.
2.7-3.5s: existing cyan rings brighten and sweep vertically over his body. One brief cyan-white pulse confined INSIDE the cylinder hides him; he disappears completely. No duplicate scientist, collapse, melting or body fragments.
3.5-5.0s: hold the exact same EMPTY chamber and background, rings return to their original cyan glow. Scientist stays absent, no reappearance.
Locked camera, no pan, zoom, orbit, cuts, scene changes or captions. One scientist and one machine only. Uniform flat dark blue-gray background without floor shadow or scenery. Crisp chunky pixel art matching both references, no smooth 3D rendering, blur or ghosting. Effects remain inside the chamber; no full-screen whiteout, explosion or flying debris.

overall_soundscape:
Silent. No voice, music or sound effects.

non_diegetic_music:
N/A'''
    ident = '411-scientist-enter-teleporter'
    (OUT / (ident + '-prompt.txt')).write_text(prompt + '\n', encoding='utf-8')
    queue.atomic_json(OUT / 'animation-queue-manifest.json', [{
        'id': ident, 'seconds': 5, 'fps': 24,
        'subject_reference': 'scientist.png', 'item_reference': 'chamber.png',
        'motion_reference': None, 'prompt': prompt}])
    queue.atomic_json(OUT / 'sequence-plan.json', {
        'purpose': 'Experimental combined scene transition, not a replacement walking sprite.',
        'steps': 8, 'seconds': 5, 'references': ['scientist.png', 'chamber.png'],
        'beats_seconds': {'entry': [0.5, 2.0], 'inside_hold': [2.0, 2.7],
                          'teleport': [2.7, 3.5], 'empty_hold': [3.5, 5.0]},
        'review': ['Recognizable scientist, no duplicates or weapons',
                   'Fixed chamber geometry and camera', 'Feet land on platform',
                   'Scientist fully disappears and stays absent', 'No clipped machinery'],
        'integration': 'Review first. Keep interactive lab movement separate; trigger transition at chamber entry. New Game still starts directly with teleport to world one, without lab exploration.',
        'fallback': 'If generated machinery morphs, retain static chamber art and animate scientist plus cyan ring effects separately in Godot.',
        'ready': False})
    print('Prepared one two-reference teleporter test at 8 steps. No jobs submitted.')


if __name__ == '__main__':
    main()
