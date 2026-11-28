"""Find jobs lost on a ComfyUI restart, retaining finished frozen reviews.

--recover changes only the local submission ledger. The normal queue builder
then resubmits the confirmed missing jobs, keeping its duplicate protection.
"""
import argparse
import noir_cop_profile as profile
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--recover',action='store_true')
    args=parser.parse_args()
    client=PersistentClient('http://127.0.0.1:8188')
    queue=client.get('/queue')
    active={row[1] for group in ['queue_running','queue_pending'] for row in queue[group]}
    lost=[]
    for suffix in ['', '-combat', '-shot-deaths']:
        path=profile.state(suffix)/'queue-log.json'
        if not path.exists():continue
        ledger=q.read_json(path);changed=False
        for record in ledger['jobs'].values():
            if record['status']!='submitted' or record['prompt_id'] in active:continue
            review=profile.state(suffix)/'reviewed'/record['id']/record['prompt_id']/'review.json'
            if review.exists():continue
            if client.get('/history/'+record['prompt_id']).get(record['prompt_id']):continue
            # Recheck the live queue so an intervening manual resubmission
            # cannot be mistaken for a missing job.
            current=client.get('/queue')
            if any(row[1]==record['prompt_id'] for group in ['queue_running','queue_pending'] for row in current[group]):continue
            lost.append(record['id'])
            if args.recover:
                record['status']='queue_lost';changed=True
        if changed:q.atomic_json(path,ledger)
    print('Confirmed missing cop jobs:',len(lost))
    for ident in lost:print(ident)
