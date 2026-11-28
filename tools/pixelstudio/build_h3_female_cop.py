"""Prepare the female base-cop variant using the male cop's 18-shot set. Never queues."""
import argparse
import copy
import re
import shutil
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
import queue_h3_animations as queue

ROOT = Path(__file__).resolve().parents[2]
MALE = ROOT / 'export/comfyui/cop'
OUT = ROOT / 'export/comfyui/female-cop'
APPEARANCE = ('original female proportions and oversized head, navy peaked cap with gold badge, '
              'auburn curled ponytail and face-framing locks, dark eyebrows and eyes, cheek beauty mark, '
              'gold earrings, navy short-sleeved uniform, existing shoulder patch and badges, shoulder radio, '
              'fingerless gloves, brown utility belt and pouches with silver buckle, brown lace-up boots, '
              'one brown baton, original palette, thick black outlines and chunky pixel-art style')


def reference(source, path, height, ground):
    """Condition the supplied art without redrawing it; retain the untouched source separately."""
    rgb = np.asarray(Image.open(source).convert('RGB'))
    r, g, b = rgb.astype(np.int16).transpose(2, 0, 1)
    background = ((b > r + 3) & (b > g) & (r < 65)).astype(np.uint8)
    _, labels = cv2.connectedComponents(background, connectivity=4)
    border = np.unique(np.concatenate((labels[0], labels[-1], labels[:, 0], labels[:, -1])))
    exterior = np.isin(labels, border[border != 0])
    y, x = np.where(~exterior)
    if not len(x): raise ValueError('No character found in source image')
    pixels = rgb.copy(); pixels[exterior] = (22, 29, 40)
    figure = Image.fromarray(pixels).crop((int(x.min()), int(y.min()), int(x.max()) + 1, int(y.max()) + 1))
    figure = figure.resize((round(figure.width * height / figure.height), height), Image.Resampling.NEAREST)
    canvas = Image.new('RGB', (768, 768), (22, 29, 40))
    canvas.paste(figure, ((768 - figure.width) // 2, ground - height)); canvas.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=OUT / 'references/source.png')
    args = parser.parse_args()
    source = args.source.resolve()
    if not source.is_file(): parser.error('Missing female cop reference: ' + str(source))
    refs = OUT / 'references'; refs.mkdir(parents=True, exist_ok=True)
    if source != (refs / 'source.png').resolve(): shutil.copy2(source, refs / 'source.png')
    reference(source, refs / 'female-cop.png', 500, 690)
    reference(source, refs / 'female-cop-small.png', 340, 650)
    shutil.copy2(MALE / 'references/proxy-grip.png', refs / 'proxy-grip.png')
    api = queue.read_json(MALE / 'queue-api-template.json')
    queue.one_node(api, 'BasicScheduler')[1]['inputs']['steps'] = 8
    queue.atomic_json(OUT / 'queue-api-template.json', api)
    # patch_ui applies the API step count to the workflow when preparing each job.
    shutil.copy2(MALE / 'queue-workflow-template.json', OUT / 'queue-workflow-template.json')
    rows = copy.deepcopy(queue.read_json(MALE / 'animation-queue-manifest.json'))
    for number, row in enumerate(rows, 231):
        male_id = row['id']
        row['id'] = str(number) + '-female-cop-' + male_id.split('-cop-', 1)[1]
        row['subject_reference'] = 'female-cop-small.png' if 'death-' in male_id else 'female-cop.png'
        prompt = row['prompt'].replace('cartoon police officer', 'cartoon female police officer')
        prompt = re.sub(r'(<Picture 1> \(character appearance\): fully_preserved - ).*', lambda m: m[1] + APPEARANCE + '.', prompt)
        prompt = prompt.replace('He holds the one wooden baton in the same hand for the whole shot: his far hand, on the right side of the screen. The near hand stays an empty fist.',
                                'She holds the one brown baton in the near hand, originating on SCREEN-LEFT of her torso, exactly as in Picture 1. The far hand on SCREEN-RIGHT stays empty. Keep the baton in that same physical hand; never mirror her or swap hands.')
        prompt = prompt.replace('mustache flares', 'ponytail bounces').replace('cap, mustache, belt', 'cap, hair, earrings, belt')
        # Her supplied baton hand is opposite the male reference's baton hand.
        for a, b in [('the near fist flies up', 'the far fist flies up'),
                     ('with the near hand', 'with the far hand'),
                     ('with the near arm', 'with the far arm'),
                     ('near arm stretched', 'far arm stretched'),
                     ('near hand on the floor', 'far hand on the floor')]:
            prompt = prompt.replace(a, b)
        for a, b in [(r'\bHe\b', 'She'), (r'\bhe\b', 'she'), (r'\bHis\b', 'Her'), (r'\bhis\b', 'her'), (r'\bhimself\b', 'herself'), (r'\bhim\b', 'her')]:
            prompt = re.sub(a, b, prompt)
        prompt = prompt.replace('No gun, radio or extra objects.', 'Keep her existing shoulder radio attached and unchanged. No gun, handheld radio or extra objects.')
        if male_id.endswith('-tazed'):
            prompt = prompt.replace('In every frame she stays in this exact splayed X-ray pose,', 'From the supplied normal appearance, transition by 0.4 seconds into a splayed cyan body-only X-ray pose,')
            prompt = prompt.replace('Bones, cap, hair, earrings, belt, boots and baton stay drawn exactly as in <Picture 1>.',
                                    'Only the body reveals a cartoon skeleton. Cap, hair silhouette, earrings, radio, belt, boots and baton retain the original design and remain opaque. Keep her recognizable.')
        row['prompt'] = prompt
        (OUT / (row['id'] + '-prompt.txt')).write_text(prompt + '\n', encoding='utf-8')
    queue.atomic_json(OUT / 'animation-queue-manifest.json', rows)
    print(f'Prepared {len(rows)} female base-cop clips: 5 seconds, 24 fps, 768x768, 8 steps. No jobs submitted.')


if __name__ == '__main__': main()
