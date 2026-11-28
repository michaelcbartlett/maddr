"""Prepare the female Brute Cop's matching 21-shot pack from her corrected visor art."""
import argparse
import copy
import re
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'export/comfyui/brute-cop'
OUT=ROOT/'export/comfyui/female-brute-cop'
APPEARANCE=('original broad armored female proportions, oversized head, navy riot helmet with gold badge, '
            'closed curved transparent visor physically covering the whole face with the original reflections, '
            'recognizable face and eyes behind the glass, cheek beauty mark, auburn ponytail and curled face-framing locks, '
            'gold drop earrings, bulky navy shoulder armor with gold star patches, blank dark chest plate, '
            'gray straps and forearm guards, dark gloves, brown pouches and belt with silver buckle, gray knee pads, '
            'heavy brown boots, one straight dark baton in the far/screen-right hand, original chunky pixels and palette')


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,default=OUT/'references/source.png');args=p.parse_args()
    source=args.source.resolve()
    if not source.is_file():p.error('Missing corrected female brute reference: '+str(source))
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    if source!=(refs/'source.png').resolve():shutil.copy2(source,refs/'source.png')
    reference(source,refs/'female-brute.png',500,690);reference(source,refs/'female-brute-small.png',340,650)
    shutil.copy2(BASE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(BASE/'queue-api-template.json');queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api);shutil.copy2(BASE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    rows=copy.deepcopy(queue.read_json(BASE/'animation-queue-manifest.json'))
    for number,row in enumerate(rows,281):
        row['id']=str(number)+'-female-brute-cop-'+row['id'].split('-brute-cop-',1)[1]
        row['subject_reference']='female-brute-small.png' if 'death-' in row['id'] else 'female-brute.png'
        row['item_reference']='proxy-grip.png'
        text=row['prompt'].replace('large armored Brute Cop','large armored female Brute Cop')
        text=re.sub(r'(<Picture 1> \(character appearance\): fully_preserved - ).*',lambda m:m[1]+APPEARANCE+'.',text)
        text=text.replace('mustache flares','ponytail bounces').replace('mustache silhouette','hair silhouette')
        text=text.replace('<Picture 2> supplies only the forward lean and charging posture. Copy character appearance from Picture 1. Never copy Picture 2 dust, floor shadow or scenery.','<Picture 2> is a calibration swatch only. Never render its object.')
        text=text.replace('<Picture 2> (charge posture): partially_preserved - forward lean and planted/airborne leg positions only; no dust, floor shadow or background.','<Picture 2>: not_preserved - never render the calibration object.')
        for a,b in [(r'\bHe\b','She'),(r'\bhe\b','she'),(r'\bHis\b','Her'),(r'\bhis\b','her'),(r'\bhimself\b','herself'),(r'\bhim\b','her')]:text=re.sub(a,b,text)
        text=text.replace('overall_soundscape:','The closed visor remains IN FRONT of her face in every frame, attached to the helmet. Preserve the visible face behind the glass. Never lift the visor, turn it into a frame around an exposed face, add a mustache, or add lettering to her blank chest plate.\n\noverall_soundscape:')
        row['prompt']=text;(OUT/(row['id']+'-prompt.txt')).write_text(text+'\n',encoding='utf-8')
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    print('Prepared 21 female Brute Cop clips, 8 steps, 5s, 24fps, 768x768. No jobs submitted.')


if __name__=='__main__':main()
