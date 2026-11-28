"""Collect completed turntables into hash-frozen review material, never auto-approve."""
from pathlib import Path
import argparse
import hashlib
import shutil
import time
import av
from PIL import Image,ImageDraw
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
STATE=ROOT/'.local/noir-turntables'
BATCH=Path.home()/'AppData/Local/Comfy-Desktop/ComfyUI-Shared/output'


def collect(client):
    ledger=q.read_json(STATE/'queue-log.json');ready=[];pending=[]
    latest={record['id']:record for record in ledger['jobs'].values() if record['status']=='submitted'}
    for record in latest.values():
        ident=record['id'];part=ident.split('-')[2]
        history=client.get('/history/'+record['prompt_id']).get(record['prompt_id'])
        if not history:pending.append(ident);continue
        if history['status']['status_str']!='success':raise RuntimeError(ident+' failed: '+str(history['status'])[:400])
        outputs=[item for node in history['outputs'].values() for key in ['gifs','videos'] for item in node.get(key,[]) if item.get('filename','').endswith('.mp4')]
        if not outputs:raise ValueError('No output video '+ident)
        item=outputs[0];source=BATCH/item.get('subfolder','')/item['filename']
        frozen=STATE/'reviewed'/part/record['prompt_id']/source.name;frozen.parent.mkdir(parents=True,exist_ok=True)
        digest=hashlib.sha256(source.read_bytes()).hexdigest()
        if frozen.exists() and hashlib.sha256(frozen.read_bytes()).hexdigest()!=digest:raise ValueError('Frozen review copy changed')
        if not frozen.exists():shutil.copy2(source,frozen)
        review=frozen.parent/'review.json'
        if not review.exists():
            frames=[]
            with av.open(str(frozen)) as video:
                for f in video.decode(video=0):frames.append(f.to_image().convert('RGB'))
            sheet=Image.new('RGB',(1536,832),'#39424b');draw=ImageDraw.Draw(sheet)
            samples=[round(i*120/16) for i in range(16)]
            for n,index in enumerate(samples):
                frame=frames[min(index,len(frames)-1)];sheet.paste(frame.resize((192,192)),(n%8*192,n//8*416))
                draw.text((n%8*192+5,n//8*416+194),f'{part} frame {index} / nominal {n*22.5:g} deg',fill='white')
                frame.save(frozen.parent/f'sample-{n:02}.png')
            sheet.save(frozen.parent/'contact.png')
            q.atomic_json(review,{'id':ident,'source':str(frozen),'source_sha256':digest,'decoded_frames':len(frames),
                'nominal_samples':samples,'status':'needs_visual_pose_review','warning':'Nominal guide angles are not proof that H3 followed constant speed. Verify actual views and phase before assigning directions.'})
            print('READY FOR REVIEW:',part,review.parent/'contact.png',flush=True)
        ready.append(ident)
    return ready,pending


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--wait',action='store_true');args=p.parse_args();client=PersistentClient('http://127.0.0.1:8188')
    while True:
        ready,pending=collect(client)
        if not pending or not args.wait:print('Ready:',len(ready),'Pending:',len(pending),flush=True);break
        time.sleep(15)
