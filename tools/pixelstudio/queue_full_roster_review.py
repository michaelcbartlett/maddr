import json,secrets,sys
from pathlib import Path
root=Path(__file__).resolve().parents[2];sys.path.insert(0,str(root/'tools/pixelstudio'));import queue_h3_animations as q
pack=root/'export/comfyui/full-roster-review';rows=q.read_json(pack/'animation-queue-manifest.json')
priority={'radiation-deaths':0,'swat-shield':1,'witch-scientist':2,'surge':3,'undercover-cop':4,'detective':5,'brute-cop':6,'female-brute-cop':7,'pursuer-drone':8,'captain-ironclad':9}
rows.sort(key=lambda r:(priority[r['source_pack']],r['id']))
q.atomic_json(pack/'animation-queue-manifest.json',rows)
seed_path=root/'.local/full-roster-review-seed.json'
seed=int(q.read_json(seed_path)['seed']) if seed_path.exists() else secrets.randbelow(2**31)
q.atomic_json(seed_path,{'seed':seed,'old_male_cop_excluded':True,'clips':len(rows)})
for steps in [16,8]:
 shots=','.join(r['id'] for r in rows if r['review_steps']==steps)
 result=q.main(['--pack',str(pack),'--state-dir',str(root/'.local/h3-full-roster-review-queue'),'--shots',shots,'--steps',str(steps),'--seed',str(seed),'--submit'])
 if result:raise SystemExit(result)
print('FULL ROSTER SUBMISSION COMPLETE:',len(rows),'clips; male base cop excluded.',flush=True)
