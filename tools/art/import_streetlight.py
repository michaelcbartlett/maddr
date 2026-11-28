"""Package matching lamp art/MoGe normals. --submit --wait runs one local normal job."""
import argparse
import hashlib
import io
import sys
import time
import urllib.parse
from pathlib import Path
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/pixelstudio'))
import queue_h3_animations as queue
import queue_h3_moge as moge

EXPORT=ROOT/'export/props/streetlight/replacement'
ART=ROOT/'godot/art/street'
STATE=ROOT/'.local/streetlight-moge'


def package():
    cutout=Image.open(EXPORT/'cutout.png').convert('RGBA')
    normal=Image.open(EXPORT/'normal-full.png').convert('RGB')
    if normal.size!=cutout.size:raise ValueError('Normal/art dimensions differ')
    # Identical crop, nearest-neighbor scaling and alpha preserve correspondence.
    alpha=np.asarray(cutout.getchannel('A'))
    box=Image.fromarray((alpha>128).astype(np.uint8)*255).getbbox()
    height=144; width=round((box[2]-box[0])*height/(box[3]-box[1]));left=(80-width)//2
    tile=Image.new('RGBA',(80,160));n=Image.new('RGBA',(80,160),(128,128,255,0))
    small=cutout.crop(box).resize((width,height),Image.Resampling.NEAREST)
    small_normal=normal.crop(box).resize((width,height),Image.Resampling.NEAREST).convert('RGBA')
    small_normal.putalpha(small.getchannel('A'))
    tile.paste(small,(left,8));n.paste(small_normal,(left,8))
    ART.mkdir(parents=True,exist_ok=True);tile.save(ART/'streetlight.png');n.save(ART/'streetlight_n.png')
    scale=70.0/height
    def point(x,y):return [left+(x-box[0])*width/(box[2]-box[0]),8+(y-box[1])*height/(box[3]-box[1])]
    base=point(372,box[3]);bulb=point(695,375)
    queue.atomic_json(EXPORT/'metadata.json',{'crop':list(box),'size':[80,160],'world_scale':scale,'base_anchor':base,'bulb_anchor':bulb,'bulb_offset':[(bulb[i]-base[i])*scale for i in range(2)],'footprint':[-6,-5,12,5]})
    print('Packaged matching lamp art and OpenGL normal map.',flush=True)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--submit',action='store_true');p.add_argument('--wait',action='store_true');args=p.parse_args()
    if args.submit:
        image=Image.open(EXPORT/'cutout.png').convert('RGBA')
        rgb=Image.new('RGBA',image.size,(128,128,128,255));rgb.alpha_composite(image);rgb=rgb.convert('RGB')
        path=EXPORT/'moge-input.png';rgb.save(path)
        key=hashlib.sha256(np.asarray(rgb).tobytes()).hexdigest()[:24];client=queue.connect();graph=moge.graph('streetlight-'+key,'MadVillain_Normals/'+key+'.png')
        moge.preflight(client,[{'api':graph}]);STATE.mkdir(parents=True,exist_ok=True)
        ledger_path=STATE/'job.json'
        if ledger_path.exists():
            job=queue.read_json(ledger_path)
            if job['key']!=key:raise ValueError('Different source already submitted; use a separate state for another revision')
        else:
            import uuid
            job={'key':key,'server':client.url,'prompt_id':str(uuid.uuid4()),'status':'submitting'}
            client.upload({'source':str(path),'server_path':'MadVillain_Normals/'+key+'.png'})
            queue.atomic_json(ledger_path,job)
            # One quick asset task follows the current running clip; existing jobs retain their relative order.
            result=client.post('/prompt',{'prompt_id':job['prompt_id'],'prompt':graph,'front':True})
            job.update(prompt_id=result['prompt_id'],status='submitted');queue.atomic_json(ledger_path,job)
        print('Streetlight MoGe job: '+job['prompt_id'],flush=True)
        while True:
            history=client.get('/history/'+job['prompt_id'])
            if job['prompt_id'] in history:
                result=history[job['prompt_id']]
                if result.get('status',{}).get('status_str')!='success':raise ValueError('MoGe failed: '+str(result.get('status')))
                item=result['outputs']['5']['images'][0]
                query=urllib.parse.urlencode({'filename':item['filename'],'subfolder':item.get('subfolder',''),'type':item.get('type','output')})
                Image.open(io.BytesIO(client.request('/view?'+query))).convert('RGB').save(EXPORT/'normal-full.png')
                break
            if not args.wait:print('Still queued; rerun --submit --wait to collect.');return
            time.sleep(2)
    package()


if __name__=='__main__':main()
