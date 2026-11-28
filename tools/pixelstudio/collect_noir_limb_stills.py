"""Collect only the two reviewed opening poses; never approve whole contaminated clips."""
from pathlib import Path
import hashlib
import shutil
import av
import cv2
import numpy as np
from PIL import Image
import queue_h3_animations as q
import queue_h3_moge as maps
from review_h3_modular_batch import DEFAULT_BATCH, matte
from noir_normal_filter import smooth_regions
from import_h3_scientist import grip_geometry

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/isolated-arms'
STATE=ROOT/'.local/noir-limb-stills'
OUT=ROOT/'export/comfyui/noir-pipeline/limb-stills'

def main():
    STATE.mkdir(parents=True,exist_ok=True);OUT.mkdir(parents=True,exist_ok=True)
    selected={};reviewed={}
    decisions=q.read_json(PACK/'review.json')['clips']
    for decision in decisions:
        if decision['status']!='approved_still_only':continue
        ident=decision['id'];source=Path(decision['source'])
        if hashlib.sha256(source.read_bytes()).hexdigest()!=decision['source_sha256']:raise ValueError('Reviewed source changed')
        if decision.get('selected_frames')!=[0]:raise ValueError('This collector handles explicitly reviewed opening poses only.')
        frozen=STATE/'reviewed-batch'/ident/'reviewed-source.mp4';frozen.parent.mkdir(parents=True,exist_ok=True)
        if frozen.exists() and hashlib.sha256(frozen.read_bytes()).hexdigest()!=decision['source_sha256']:raise ValueError('Existing reviewed copy differs; use versioned state.')
        if not frozen.exists():shutil.copy2(source,frozen)
        reviewed[ident]=decision
        selected[ident]={'source_sha256':decision['source_sha256'],'selected_frames':[0],
            'allowed_frames':[],'reason':'Only opening still reviewed clean. Later frames contain unwanted flash or green object and are rejected.'}
    if not selected:raise ValueError('No explicitly reviewed limb stills. Review first; never choose a new render automatically.')
    review=STATE/'framing-review.json';q.atomic_json(review,{'version':1,'clips':selected})
    result=maps.main(['--pack',str(PACK),'--state-dir',str(STATE),'--batch',str(STATE/'reviewed-batch'),'--shots',','.join(selected),
        '--framing-review',str(review),'--submit','--wait'])
    if result:return result
    index=q.read_json(STATE/'normal-frame-index.json')
    for clip in index['clips']:
        name='grip' if clip['id'].endswith('-grip') else 'offhand'
        with av.open(clip['source']) as video:frame=next(video.decode(video=0)).to_image().convert('RGB')
        raw=np.asarray(frame);alpha=np.asarray(matte(frame)).copy()
        green=(raw[:,:,1].astype(float)>raw[:,:,0]*1.6)&(raw[:,:,1].astype(float)>raw[:,:,2]*1.4)&(raw[:,:,1]>100)
        anchor=None
        if name=='grip':
            point,angle=grip_geometry(frame)
            anchor={'grip':point.tolist(),'angle_radians':angle,'shoulder_guide_candidate':[180,240]}
            grown=cv2.dilate(green.astype(np.uint8),np.ones((5,5),np.uint8))>0
            alpha[green|(grown&(raw.max(axis=2)<55))]=0
        image=frame.convert('RGBA');image.putalpha(Image.fromarray(alpha));image.save(OUT/(name+'.png'))
        frame.save(OUT/(name+'-source-with-proxy.png'))
        normal=smooth_regions(Image.open(clip['frames'][0]['normal']),image).convert('RGBA')
        normal.putalpha(image.getchannel('A'));normal.save(OUT/(name+'_n.png'))
        q.atomic_json(OUT/(name+'.json'),{'source':clip['source'],'source_sha256':clip['source_sha256'],
            'source_frame':0,'source_rgb_key':clip['frames'][0]['key'],'normal_mode':'exact-frame MoGe with ink-region smoothing',
            'calibration':anchor,'status':'still layer candidate, not installed',
            'full_animation_approved':False,'needs':['pose alignment and shoulder seam review','matching torso and leg layers']})
        print('Staged illustrated limb still:',name,flush=True)
    return 0

if __name__=='__main__':raise SystemExit(main())
