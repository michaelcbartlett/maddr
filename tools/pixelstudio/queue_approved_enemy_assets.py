"""Queue only hash-bound reviewed renders; optionally install reviewed launch clips."""
import argparse,hashlib,json
from pathlib import Path
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
import queue_h3_moge as m
ROOT=Path(__file__).resolve().parents[2]
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--pack',type=Path,required=True);p.add_argument('--review',type=Path,required=True);p.add_argument('--state-dir',type=Path,required=True);p.add_argument('--import-launch',action='store_true');p.add_argument('--import-roster',nargs='+');p.add_argument('--retry-failed',action='store_true');args=p.parse_args()
    review=q.read_json(args.review);clips=[c for c in review['clips'] if c['status']=='approved']
    if not clips:raise RuntimeError('No approved clips')
    for clip in clips:
        if hashlib.sha256(Path(clip['source']).read_bytes()).hexdigest()!=clip['source_sha256']:raise RuntimeError('Reviewed source changed: '+clip['id'])
    framing={'version':1,'clips':{c['id']:{'source_sha256':c['source_sha256'],'allowed_frames':[],'reason':c['reason'],**({'selected_frames':c['selected_frames']} if 'selected_frames' in c else {})} for c in clips}}
    args.state_dir.mkdir(parents=True,exist_ok=True);q.atomic_json(args.state_dir/'framing-review.json',framing)
    if args.retry_failed:
        # A retry is explicit and allowed only after proving every selected uncached
        # job failed. Never duplicate a running, pending, successful or uncertain job.
        _,jobs=m.prepare(args.pack,m.DEFAULT_BATCH,args.state_dir,','.join(c['id'] for c in clips),1,False,False,args.state_dir/'framing-review.json')
        ledger=q.read_json(args.state_dir/'queue-log.json');client=q.connect()
        for job in jobs:
            old=ledger['jobs'].get(q.digest({'server':client.url,'job':job['key']}))
            if not old:raise RuntimeError('Retry has no previous job: '+job['id'])
            history=client.get('/history/'+old['prompt_id']).get(old['prompt_id'],{})
            if history.get('status',{}).get('status_str')!='error':raise RuntimeError('Retry requires a confirmed failed job: '+job['id'])
    result=m.main(['--pack',str(args.pack),'--state-dir',str(args.state_dir),'--shots',','.join(c['id'] for c in clips),'--framing-review',str(args.state_dir/'framing-review.json'),'--submit','--wait',*(['--force'] if args.retry_failed else [])])
    if result:raise SystemExit(result)
    if args.import_launch:
        from import_launch_deaths import install
        install(args.state_dir)
    if args.import_roster:
        from import_expanded_roster import main
        main(args.import_roster)
