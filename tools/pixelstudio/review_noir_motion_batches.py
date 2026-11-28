"""Hash-freeze finished gait/orbit clips and make review sheets, without approval."""
from pathlib import Path
import argparse
import hashlib
import shutil
import time
import av
import numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
import noir_cop_profile as profile

ROOT=Path(__file__).resolve().parents[2]
BATCH=Path.home()/'AppData/Local/Comfy-Desktop/ComfyUI-Shared/output'


def collect(kind,client):
    state=ROOT/'.local'/({'orbits':'noir-motion-orbits','fixed':'noir-fixed-walks','gaits':'noir-eight-gaits','turns':'noir-micro-turns','pushes':'noir-ready-pushes','base-cop':'noir-base-cop','cop-shot-deaths':'noir-base-cop-shot-deaths','cop-combat':'noir-base-cop-combat'}[kind])
    if kind in ['base-cop','cop-shot-deaths','cop-combat']:
        state=profile.state({'base-cop':'','cop-shot-deaths':'-shot-deaths','cop-combat':'-combat'}[kind])
    ledger=q.read_json(state/'queue-log.json');latest={r['id']:r for r in ledger['jobs'].values() if r['status']=='submitted'}
    pending=[]
    for ident,record in latest.items():
        history=client.get('/history/'+record['prompt_id']).get(record['prompt_id'])
        if not history:pending.append(ident);continue
        if history['status']['status_str']!='success':raise RuntimeError(ident+' failed: '+str(history['status'])[:400])
        items=[item for node in history['outputs'].values() for item in node.get('gifs',[]) if item.get('filename','').endswith('.mp4')]
        if not items:raise ValueError('No video for '+ident)
        item=items[0];source=BATCH/item.get('subfolder','')/item['filename']
        folder=state/'reviewed'/ident/record['prompt_id'];folder.mkdir(parents=True,exist_ok=True)
        frozen=folder/source.name;digest=hashlib.sha256(source.read_bytes()).hexdigest()
        if not frozen.exists():shutil.copy2(source,frozen)
        elif hashlib.sha256(frozen.read_bytes()).hexdigest()!=digest:raise ValueError('Frozen source changed')
        if (folder/'review.json').exists():continue
        with av.open(str(frozen)) as video:frames=[f.to_image().convert('RGB') for f in video.decode(video=0)]
        if kind=='orbits':samples=[window*30+phase for window in range(4) for phase in [0,6,12,18,23]];cols=5;rows=4
        else:samples=[round(i*(len(frames)-1)/15) for i in range(16)];cols=8;rows=2
        sheet=Image.new('RGB',(cols*256,rows*280),'#39424b');draw=ImageDraw.Draw(sheet)
        for n,index in enumerate(samples):
            index=min(index,len(frames)-1);sheet.paste(frames[index].resize((256,256)),(n%cols*256,n//cols*280));draw.text((n%cols*256+5,n//cols*280+258),f'source frame {index}',fill='white')
        sheet.save(folder/'contact.png')
        color_flags={}
        if kind=='cop-combat' and not any(name in ident for name in ['death-poison','death-radiation']):
            green_counts=[]
            for frame in frames:
                pixels=np.asarray(frame).astype(np.int16)
                green_counts.append(int(((pixels[:,:,1]>pixels[:,:,0]+25)&(pixels[:,:,1]>pixels[:,:,2]+20)).sum()))
            color_flags={'max_green_pixels':max(green_counts),'unexpected_green':max(green_counts)>64}
            if color_flags['unexpected_green']:print('REJECT COLOR CONTAMINATION:',ident,color_flags,flush=True)
        q.atomic_json(folder/'review.json',{'id':ident,'source':str(frozen),'source_sha256':digest,'decoded_frames':len(frames),
            'sampled_frames':samples,'status':'needs_visual_review','needs':['coat and pelvis overlap','natural hands and stable grip','fixed camera inside extraction windows','gait cycle and foot planting']})
        if color_flags:
            record_review=q.read_json(folder/'review.json');record_review['color_qa']=color_flags;q.atomic_json(folder/'review.json',record_review)
        print('READY FOR REVIEW:',ident,folder/'contact.png',flush=True)
    return pending


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--kind',choices=['gaits','orbits','fixed','turns','pushes','base-cop','cop-shot-deaths','cop-combat'],required=True);p.add_argument('--wait',action='store_true');a=p.parse_args();client=PersistentClient('http://127.0.0.1:8188')
    while True:
        pending=collect(a.kind,client)
        if not pending or not a.wait:print('Pending:',len(pending),flush=True);break
        time.sleep(15)
