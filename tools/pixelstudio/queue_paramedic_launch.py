"""Prepare and resume the two missing paramedic knockback deaths at 16 steps."""
import copy,secrets,shutil,sys
from pathlib import Path
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
ROOT=Path(__file__).resolve().parents[2]

def prepare():
    out=ROOT/'export/comfyui/paramedic-launch-deaths';source=ROOT/'export/comfyui/paramedics'
    if not (out/'animation-queue-manifest.json').exists():
        refs=out/'references';refs.mkdir(parents=True,exist_ok=True)
        clean=ROOT/'export/comfyui/launch-deaths-clean'
        for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(clean/name,out/name)
        template=q.read_json(clean/'animation-queue-manifest.json')[-1]
        originals={r['id'][:3]:r for r in q.read_json(source/'animation-queue-manifest.json')};rows=[]
        for number,start,sex in [(621,'601','male'),(622,'611','female')]:
            row=copy.deepcopy(template);original=originals[start]
            parts=q.prompt_fields(template['prompt']);parts['retention_analysis']=q.prompt_fields(original['prompt'])['retention_analysis']
            row.update(id=f'{number}-paramedic-{sex}-death-launch',source_pack='paramedics',review_steps=16,
                       prompt='\n\n'.join(name+':\n'+parts[name] for name in q.HEADINGS))
            for field in ['subject_reference','item_reference']:
                row[field]=original[field];shutil.copy2(source/'references'/original[field],refs/row[field])
            rows.append(row);(out/(row['id']+'-prompt.txt')).write_text(row['prompt']+'\n',encoding='utf-8')
        q.atomic_json(out/'animation-queue-manifest.json',rows)
    seed_path=out/'retake-seed.json'
    if not seed_path.exists():q.atomic_json(seed_path,{'seed':secrets.randbelow(2**31)})
    return out,q.read_json(seed_path)['seed']

if __name__=='__main__':
    pack,seed=prepare()
    raise SystemExit(q.main(['--pack',str(pack),'--state-dir',str(ROOT/'.local/h3-paramedic-launch-deaths'),
                            '--steps','16','--seed',str(seed),'--submit',*sys.argv[1:]]))
