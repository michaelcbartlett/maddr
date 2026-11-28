"""Submit only the hash-bound approved Nov 25 review; collect exact-frame MoGe maps."""
import sys,time,hashlib
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor,as_completed
import numpy as np
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
import queue_h3_moge as m
from review_h3_modular_batch import DEFAULT_BATCH

ROOT=Path(__file__).resolve().parents[2]

def fast_cut_edges(frame,need=10):
    # Identical framing rule, evaluating only the relevant border strips.
    a=np.asarray(frame)
    corners=np.concatenate([a[:14,:14].reshape(-1,3),a[:14,-14:].reshape(-1,3),a[-14:,:14].reshape(-1,3),a[-14:,-14:].reshape(-1,3)])
    bg=np.median(corners,axis=0)
    strips={'left':a[:,1:4],'right':a[:,-4:-1],'top':a[1:4].transpose(1,0,2),'bottom':a[-4:-1].transpose(1,0,2)}
    return {k:int(((np.abs(v.astype(np.int16)-bg).max(axis=2)>52).all(axis=1)).sum()) for k,v in strips.items() if ((np.abs(v.astype(np.int16)-bg).max(axis=2)>52).all(axis=1)).sum()>=need}

def submit_group(number,clips,pack):
    client=q.connect()
    state=ROOT/'.local'/f'h3-nov25-completed-retakes-moge-{number:02}'
    state.mkdir(exist_ok=True)
    framing={'version':1,'clips':{c['id']:{'source_sha256':c['source_sha256'],'allowed_frames':[],'reason':c['reason']} for c in clips}}
    q.atomic_json(state/'framing-review.json',framing)
    selectors=','.join(c['id'] for c in clips)
    with q.submission_lock(state):
        index,jobs=m.prepare(pack,DEFAULT_BATCH,state,selectors,1,False,False,state/'framing-review.json')
        m.preflight(client,jobs or [{'api':m.graph('preflight','MadVillain_Normals/preflight.png')}])
        if jobs:q.submit_jobs(client,jobs,state,False)
        ledger=q.read_json(state/'queue-log.json') if (state/'queue-log.json').exists() else {'jobs':{}}
        accepted=sum(r['status']=='submitted' for r in ledger['jobs'].values())
    print('MOGE GROUP SUBMITTED',number,'clips',len(clips),'accepted maps',accepted,flush=True)
    return {'state':str(state),'clips':[c['id'] for c in clips],'new_jobs':accepted}

def main():
    review=q.read_json(ROOT/'.local/nov25-finished-retakes/decisions.json')
    approved=[c for c in review['clips'] if c['status']=='approved']
    for row in approved:
        if hashlib.sha256(Path(row['source']).read_bytes()).hexdigest()!=row['source_sha256']:raise RuntimeError('Reviewed source changed: '+row['id'])
    pack=ROOT/'export/comfyui/nov25-completed-approved'
    states=[];client=q.connect();submitted=ROOT/'.local/nov25-completed-retakes-moge-submissions.json'
    m.cut_edges=fast_cut_edges
    # Independent group ledgers/files permit parallel CPU preparation and upload;
    # ComfyUI continues to execute one queued generation at a time.
    with ThreadPoolExecutor(max_workers=4) as pool:
        futures=[pool.submit(submit_group,offset//8+1,approved[offset:offset+8],pack) for offset in range(0,len(approved),8)]
        errors=[]
        for future in as_completed(futures):
            try:
                states.append(future.result())
                q.atomic_json(submitted,states)
            except Exception as exc:
                errors.append(str(exc));print('GROUP NEEDS RESUME:',exc,flush=True)
        if errors:
            raise RuntimeError('Some groups need resume; accepted groups preserved: '+'; '.join(errors))
    print('ALL NOV25 MOGE SUBMISSIONS COMPLETE',len(approved),'clips',sum(s['new_jobs'] for s in states),'new maps',flush=True)
    pending_states=list(states)
    while pending_states:
        remaining=[]
        for row in pending_states:
            state=Path(row['state']);index=q.read_json(state/'normal-frame-index.json')
            with q.submission_lock(state):ready,pending=m.collect(client,state,index)
            if pending:remaining.append(row)
            print(state.name,'cached',ready,'pending',pending,flush=True)
        pending_states=remaining
        if pending_states:time.sleep(15)
    print('ALL COMPLETED RETAKE NORMALS COLLECTED',flush=True)
    return 0

if __name__=='__main__':raise SystemExit(main())
