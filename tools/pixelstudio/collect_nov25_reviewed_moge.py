"""Track submission coverage and collect the approved review maps as they finish."""
import time
from pathlib import Path
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
import queue_h3_moge as m

ROOT=Path(__file__).resolve().parents[2]
def main():
    client=q.connect();announced=False;last=None
    wanted={c['id'] for c in q.read_json(ROOT/'.local/nov25-animation-review/decisions.json')['clips'] if c['status']=='approved'}
    while True:
        states=[];covered=set();total_pending=0
        for state in sorted((ROOT/'.local').glob('h3-nov25-reviewed-moge-*')):
            path=state/'normal-frame-index.json'
            if not path.exists():continue
            index=q.read_json(path)
            try:
                with q.submission_lock(state):
                    ledger=q.read_json(state/'queue-log.json') if (state/'queue-log.json').exists() else {'jobs':{}}
                    records=[r for r in ledger['jobs'].values() if r['status']=='submitted']
                    accepted={r['id'][5:] for r in records}
                    if not all(f['key'] in accepted or m.cached(f['key'],f['size']) for c in index['clips'] for f in c['frames']):continue
                    unique={f['key']:f for c in index['clips'] for f in c['frames']}
                    ready=sum(m.cached(key,f['size']) for key,f in unique.items())
                    pending=len(unique)-ready
            except q.BatchError as exc:
                if 'Another batch launcher' in str(exc):continue
                raise
            ids=[c['id'] for c in index['clips']];covered.update(ids);total_pending+=pending
            states.append({'state':str(state),'clips':ids,'new_jobs':len(records),'cached':ready,'pending':pending})
        q.atomic_json(ROOT/'.local/nov25-moge-verified-submissions.json',states)
        signature=(len(covered),sum(s['new_jobs'] for s in states),total_pending)
        if signature!=last:print('COVERAGE',signature[0],'/',len(wanted),'clips; accepted maps',signature[1],'; pending collection',signature[2],flush=True);last=signature
        if covered==wanted:
            if not announced:
                print('ALL NOV25 MOGE SUBMISSIONS VERIFIED',len(covered),'clips',signature[1],'accepted maps',flush=True);announced=True
            if not total_pending:
                print('ALL NOV25 APPROVED NORMALS COLLECTED',flush=True);return 0
            # Verify all submissions first. Collection can wait behind the H3
            # retakes; skip per-job history requests for jobs known to be queued.
            live=client.get('/queue')
            active={i[1] for kind in ['queue_running','queue_pending'] for i in live[kind]}
            class PendingAwareClient:
                url=client.url
                def get(self,path):
                    if path.startswith('/history/') and path.rsplit('/',1)[-1] in active:return {}
                    return client.get(path)
                def request(self,*args,**kwargs):return client.request(*args,**kwargs)
            for row in states:
                if not row['pending']:continue
                state=Path(row['state'])
                with q.submission_lock(state):m.collect(PendingAwareClient(),state,q.read_json(state/'normal-frame-index.json'))
        time.sleep(15)

if __name__=='__main__':raise SystemExit(main())
