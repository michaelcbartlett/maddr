"""One reviewed cop pipeline, separate source/queue/cache/output per variant."""
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FEMALE = os.environ.get('NOIR_COP_VARIANT', 'male') == 'female'
DETECTIVE = os.environ.get('NOIR_COP_VARIANT', 'male') == 'detective'
SLUG = 'detective' if DETECTIVE else 'female-base-cop' if FEMALE else 'base-cop'


def pack(suffix=''):
    return ROOT / 'export/comfyui/noir-pipeline' / (SLUG + suffix)


def state(suffix=''):
    return ROOT / '.local' / ('noir-' + SLUG + suffix)


def adapt_rows(rows):
    if DETECTIVE:
        for row in rows:
            number, name = row['id'].split('-', 1)
            row['id'] = str(int(number) - 460) + '-' + name.replace('noir-base-cop', 'noir-detective')
            prompt = row['prompt']
            for old,new in [('police officer','detective'),('officer','detective'),('baton','revolver'),('cap','fedora'),('shirt','trenchcoat'),('uniform','trenchcoat and tie'),('radio','collar'),('rolled sleeves','long coat sleeves'),('short stocky limbs','reference limb lengths')]:
                prompt = re.sub(r'\b'+re.escape(old)+r'\b',new,prompt)
            prompt=prompt.replace('The revolver is not a pistol, sword or flashlight.','The revolver is one rigid six-shot handgun, not a stick or sword.')
            row['prompt']=prompt+'\nIDENTITY: Preserve the exact male detective, broad angular jaw, fedora, raised trenchcoat collar, tie, gloves and revolver. Anatomical RIGHT hand retains the revolver, empty LEFT hand. No firing, flashes or smoke unless this action explicitly calls for a shot.\n'
        return rows
    if not FEMALE:
        return rows
    for row in rows:
        number, name = row['id'].split('-', 1)
        row['id'] = str(int(number) - 260) + '-' + name.replace('noir-base-cop', 'noir-female-base-cop')
        prompt = row['prompt']
        for old, new in [('stocky compact anatomy, square jaw', 'compact female anatomy, feminine face, ponytail'),
                         ('stocky angular proportions', 'reference female proportions and ponytail'),
                         ('short stocky limbs', 'reference limb lengths'),
                         ('compact stocky officer', 'compact female officer with ponytail'),
                         ('stocky', 'compact')]:
            prompt = prompt.replace(old, new)
        for old, new in [('his', 'her'), ('him', 'her'), ('he', 'she'), ('himself', 'herself')]:
            prompt = re.sub(r'\b' + old + r'\b', new, prompt)
        row['prompt'] = prompt + '\nIDENTITY: The exact female officer in Picture 1, with her original ponytail, feminine face and uniform. Keep the ponytail attached behind the head in every pose; it follows the motion without splitting or growing. The same anatomical RIGHT hand always holds the baton.\n'
    return rows
