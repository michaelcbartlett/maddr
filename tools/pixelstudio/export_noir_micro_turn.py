"""Stage or install hash-reviewed micro-turn drawings with per-pose goggles."""
from pathlib import Path
import argparse
import queue_h3_animations as q
from export_noir_ready_walk import stage,install
from build_noir_ready_poses import OUT,ROOT

def main():
    p=argparse.ArgumentParser();p.add_argument('--review',type=Path,required=True);p.add_argument('--install',action='store_true');a=p.parse_args();review=q.read_json(a.review)
    if review.get('status')!='approved_micro_turn':raise ValueError('Review exact turn frames first')
    if not a.install:stage(a.review);return
    install(review['view'],review['gait'])
    clip=q.read_json(OUT/review['view']/(review['gait']+'.json'))
    if any('angle_radians' not in frame for frame in clip['frames']):raise ValueError('Each turning drawing needs its reviewed facing angle')
    clip.update(from_view=review['view'],to_view=review['to_view'],folder=review['view'],
        from_pose_sha256=clip.get('pose_sha256'),to_pose_sha256=q.read_json(OUT/review['to_view']/'view.json')['source_sha256'])
    path=OUT/'turns.json'
    with q.submission_lock(ROOT/'.local/noir-turn-index'):
        index=q.read_json(path) if path.exists() else {'version':1,'clips':[]}
        index['clips']=[c for c in index['clips'] if (c['from_view'],c['to_view'])!=(clip['from_view'],clip['to_view'])]+[clip]
        q.atomic_json(path,index)
    print('Installed bidirectional micro-turn:',clip['from_view'],clip['to_view'],flush=True)

if __name__=='__main__':main()
