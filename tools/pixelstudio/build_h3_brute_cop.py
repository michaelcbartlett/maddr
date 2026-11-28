"""Prepare a Brute Cop animation pack from the supplied neutral art. Never queues."""
import argparse
import copy
import re
import shutil
from pathlib import Path
from build_h3_female_cop import reference
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
MALE=ROOT/'export/comfyui/cop'
OUT=ROOT/'export/comfyui/brute-cop'
APPEARANCE=('large broad muscular proportions, oversized head, navy riot helmet with gold badge and closed curved transparent visor physically covering the entire face, '
            'thick brown mustache and eyebrows, stern face, bulky navy shoulder armor with existing gold star patches, '
            'blank dark chest plate with no lettering, gray straps and forearm guards, dark gloves, brown utility pouches and belt with silver buckle, '
            'gray knee pads, heavy brown boots, one short dark straight baton in the far/screen-right hand, '
            'original palette, thick black outlines and chunky pixel-art style')
CLEAN='No dust, smoke, debris, particles, sparks, speed lines, ground shadow, scenery, other character or target. The game supplies external effects and horizontal movement.'


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',type=Path,default=OUT/'references/source.png')
    p.add_argument('--charge-reference',type=Path)
    args=p.parse_args();source=args.source.resolve()
    if not source.is_file():p.error('Missing neutral Brute Cop source: '+str(source))
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    if source!=(refs/'source.png').resolve():shutil.copy2(source,refs/'source.png')
    reference(source,refs/'brute-cop.png',500,690)
    reference(source,refs/'brute-cop-small.png',340,650)
    if args.charge_reference:
        shutil.copy2(args.charge_reference,refs/'charge-action-source.png')
    if (refs/'charge-action-source.png').exists():reference(refs/'charge-action-source.png',refs/'charge-pose.png',500,690)
    shutil.copy2(MALE/'references/proxy-grip.png',refs/'proxy-grip.png')
    api=queue.read_json(MALE/'queue-api-template.json')
    queue.one_node(api,'BasicScheduler')[1]['inputs']['steps']=8
    queue.atomic_json(OUT/'queue-api-template.json',api)
    shutil.copy2(MALE/'queue-workflow-template.json',OUT/'queue-workflow-template.json')
    rows=copy.deepcopy(queue.read_json(MALE/'animation-queue-manifest.json'))
    for number,row in enumerate(rows,251):
        old=row['id'];row['id']=str(number)+'-brute-cop-'+old.split('-cop-',1)[1]
        row['subject_reference']='brute-cop-small.png' if 'death-' in old else 'brute-cop.png'
        text=row['prompt'].replace('cartoon police officer','large armored Brute Cop')
        lines=text.splitlines()
        lines=[('<Picture 1> (character appearance): fully_preserved - '+APPEARANCE+'.') if line.startswith('<Picture 1> (character appearance):') else line for line in lines]
        text=re.sub(r'\bcap\b','helmet','\n'.join(lines),flags=re.IGNORECASE)
        text=text.replace('No gun, radio or extra objects.','No shield, gun, radio or extra objects.')
        text=text.replace('helmet beside his head','helmet still secured on his head')
        text=text.replace('overall_soundscape:','The visor glass stays closed IN FRONT of his face and attached to the helmet throughout. Keep the face visible behind the glass; do not lift the visor or expose his face through an empty frame. Keep the helmet on his head even during falls.\n\noverall_soundscape:')
        if old.endswith('-tazed'):
            text=text.replace('In every frame he stays in this exact splayed X-ray pose,','From the normal supplied appearance, transition by 0.4s into a splayed cyan body-only X-ray pose,')
            text=text.replace('Bones, helmet, mustache, belt, boots and baton stay drawn exactly as in <Picture 1>.','Reveal a cartoon skeleton only inside his body. Helmet, visor, mustache silhouette, armor, belt, boots and baton keep the original design and remain opaque.')
        row['prompt']=text
    template=rows[0]['prompt']
    start=template.index('He stays exactly in place horizontally;')
    end=template.index('\n\nNo sparks',start)
    actions=[
        ('269-brute-cop-brace','A clear charging-attack wind-up.',
         'Root stays fixed. Stand neutral until 0.4s, plant both boots, lower the shoulders and lean into a compact forward brace by 1.0s. Draw the baton back in its original far/screen-right hand. Hold the readable brace until 2.0s, relax to neutral by 2.8s and hold. Do not charge yet.'),
        ('270-brute-cop-charge','A powerful committed charging rush, in place.',
         'Root stays fixed; the game supplies the rush displacement. Neutral to 0.4s, lower the shoulders and brace until 1.0s. From 1.0 to 2.5s perform a forceful forward-driving sprint IN PLACE, leading with the armored shoulder, baton secured in its original hand. Keep the same screen-right heading throughout the rush; no steering, target tracking or camera travel. Plant the leading boot, brake by 3.1s, return to neutral by 4.0s and hold.'),
        ('271-brute-cop-recovery','A punishable recovery after a missed rush.',
         'Root stays fixed. Begin in a low forward braced stance. At 0.4s plant the leading boot and recoil from a missed rush without hitting any visible object. Lean forward, briefly off balance, baton held low, both boots planted. Remain visibly vulnerable and motionless from 1.0 to 2.0s, then straighten slowly to neutral by 3.2s and hold. No renewed attack.')]
    for ident,summary,action in actions:
        row=copy.deepcopy(rows[0]);row['id']=ident
        text=template[:start]+action+template[end:]
        text=text.replace('[reference generation] A seamless looping idle.','[reference generation] '+summary)
        text=text.replace('overall_soundscape:',CLEAN+'\n\noverall_soundscape:')
        # The earlier charging picture remains an artist reference; it has obsolete agency lettering.
        text=text.replace('overall_soundscape:','Keep the chest plate blank. No NYPD, MTA, agency names or invented lettering.\n\noverall_soundscape:')
        row['prompt']=text;rows.append(row)
    for row in rows:(OUT/(row['id']+'-prompt.txt')).write_text(row['prompt']+'\n',encoding='utf-8')
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    print(f'Prepared {len(rows)} Brute Cop clips at 8 steps, 5s, 24fps, 768x768. No jobs submitted.')


if __name__=='__main__':main()
