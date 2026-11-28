"""Resolve explicit job numbers to frozen reviews; all approvals stay manual."""
import argparse,subprocess,sys
import noir_cop_profile as profile
import queue_h3_animations as q

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--ids',nargs='+',type=int,required=True)
    p.add_argument('--stage',action='store_true');p.add_argument('--approve-clean',action='store_true');p.add_argument('--install',action='store_true')
    p.add_argument('--frames',default='0,14,19,24,29,34,38,41,43,48,58,72');p.add_argument('--impact-frame',type=int,default=-1)
    p.add_argument('--note',required=True);a=p.parse_args();paths=[]
    for number in a.ids:
        matches=[]
        for suffix in ['','-combat','-shot-deaths']:
            state=profile.state(suffix);ledger=state/'queue-log.json'
            if not ledger.exists():continue
            rows=[r for r in q.read_json(ledger)['jobs'].values() if r['status']=='submitted' and int(r['id'].split('-',1)[0])==number]
            if rows:
                row=rows[-1];path=state/'reviewed'/row['id']/row['prompt_id']/'review.json'
                if path.exists():matches.append(path)
        if len(matches)!=1:raise ValueError(f'Job {number}: expected exactly one frozen review, found {len(matches)}')
        paths.extend(matches)
    command=[sys.executable,str(profile.ROOT/'tools/pixelstudio/review_noir_cop_clip.py'),'--review',*map(str,paths),'--note',a.note]
    if a.stage:command+=['--stage','--normalize','--frames',a.frames,'--impact-frame',str(a.impact_frame)]
    if a.approve_clean:command+=['--approve-clean']
    if a.install:command+=['--install']
    raise SystemExit(subprocess.call(command))
if __name__=='__main__':main()
