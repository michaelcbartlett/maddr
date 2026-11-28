"""Record an explicit visual review, stage frames, then separately approve clean art.

This tool does not inspect or approve artwork automatically. Call --stage only
after viewing the frozen contact/video, and --approve-clean only after viewing
the generated clean-proof.png. Installation always uses exact-frame MoGe.
"""
import argparse
import hashlib
from pathlib import Path
import av
import queue_h3_animations as q
from build_noir_base_cop import ROOT, STATE, VIEWS
from export_noir_base_cop import stage, install
from review_h3_modular_batch import matte
import noir_cop_profile as profile


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--review',nargs='+',type=Path,required=True)
    parser.add_argument('--stage',action='store_true')
    parser.add_argument('--frames',default='0,14,19,24,29,34,38,41,43,48,58,72')
    parser.add_argument('--impact-frame',type=int,default=-1)
    parser.add_argument('--normalize',action='store_true')
    parser.add_argument('--approve-clean',action='store_true')
    parser.add_argument('--install',action='store_true')
    parser.add_argument('--note',required=True)
    args=parser.parse_args()
    if args.stage and args.approve_clean:parser.error('View the staged proof before a separate clean approval')
    if not args.stage and not args.approve_clean:parser.error('Choose an explicit review stage')
    selected=[int(frame) for frame in args.frames.split(',')]
    if selected!=sorted(set(selected)) or not selected:parser.error('Frames must be distinct, ascending indices')
    manifests=[]
    for suffix in ['-combat','-shot-deaths','']:
        path=profile.pack(suffix)/'animation-queue-manifest.json'
        if path.exists():manifests.extend(q.read_json(path))
    groups={}
    for path in args.review:
        review=q.read_json(path)
        row=next(row for row in manifests if row['id']==review['id'])
        view,action=row['view'],row['gait']
        if view not in VIEWS:raise ValueError('Unknown view')
        source=Path(review['source'])
        if hashlib.sha256(source.read_bytes()).hexdigest()!=review['source_sha256']:raise ValueError('Frozen source changed')
        if args.stage:
            if selected[-1]>=review['decoded_frames']:raise ValueError('Selected frame outside clip')
            review.update(status='approved_base_cop_action',view=view,action=action,selected_frames=selected,
                          delivery_fps=12 if action in ['walk','run','backpedal'] else 15,reference_height=row.get('reference_height',680),ground=row.get('ground',730),
                          impact_frame=args.impact_frame,stabilize_root=action=='death-shot',stabilize_ground=action not in ['walk','run','backpedal'],visual_review_note=args.note)
            if args.normalize:
                first=next(av.open(str(source)).decode(video=0)).to_image().convert('RGB')
                bounds=matte(first).getbbox()
                review['normalization']={'scale':row.get('reference_height',680)/(bounds[3]-bounds[1]),'source_ground':bounds[3],'target_ground':row.get('ground',730)}
            q.atomic_json(path,review);stage(path)
        if args.approve_clean:
            clean_path=STATE/view/action/'review.json';clean=q.read_json(clean_path)
            if clean['source_sha256']!=review['source_sha256']:raise ValueError('Clean proof belongs to a different video')
            clean.update(frames_reviewed=True,clean_review_note=args.note);q.atomic_json(clean_path,clean)
            groups.setdefault(action,[]).append(view)
    if args.install:
        if not args.approve_clean:raise ValueError('Installation follows explicit clean-frame approval')
        for action,views in groups.items():install(views,False,action)


if __name__=='__main__':main()
