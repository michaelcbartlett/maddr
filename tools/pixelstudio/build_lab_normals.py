"""Generate one exact-source MoGe normal map for the supplied gothic lab painting.

Appends one resumable local Comfy job; never clears or reprioritizes the queue.
"""
import hashlib
import io
import json
import time
import sys
from pathlib import Path
from PIL import Image
import numpy as np
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
from queue_h3_moge import graph
from moge_normals import CACHE, MODEL

ROOT=Path(__file__).resolve().parents[2]
ASSETS=ROOT/'godot/art/lab'
def install(name):
    source=ASSETS/name
    state_path=ROOT/'.local'/('lab-moge-'+source.stem+'.json')
    frame=Image.open(source).convert('RGB')
    key=hashlib.sha256(np.asarray(frame).tobytes()).hexdigest()[:24]
    cached=CACHE/(key+'.png')
    client=PersistentClient('http://127.0.0.1:8188')
    if not cached.exists():
        state=q.read_json(state_path) if state_path.exists() else {}
        if state.get('key')!=key or not state.get('prompt_id'):
            asset={'source':str(source),'server_path':f'MadVillain_Normals/{key}.png'}
            client.upload(asset)
            result=client.post('/prompt',{'prompt':graph(key,asset['server_path'])})
            state={'key':key,'prompt_id':result['prompt_id'],'source':str(source)}
            q.atomic_json(state_path,state)
            print('QUEUED LAB MOGE',state['prompt_id'],flush=True)
        for attempt in range(240):
            history=client.get('/history/'+state['prompt_id'])
            if state['prompt_id'] in history:
                result=history[state['prompt_id']]
                if result['status']['status_str']!='success':raise RuntimeError(str(result['status']))
                output=result['outputs']['5']['images'][0]
                import urllib.parse
                raw=client.request('/view?'+urllib.parse.urlencode(output))
                normal=Image.open(io.BytesIO(raw)).convert('RGB')
                if normal.size!=frame.size:raise RuntimeError('Normal size differs from exact source')
                CACHE.mkdir(parents=True,exist_ok=True);normal.save(cached)
                break
            time.sleep(3)
        else:raise TimeoutError('Lab normal map remains queued; rerun to collect')
    normal=Image.open(cached).convert('RGB')
    if normal.size!=frame.size:raise RuntimeError('Cached normals have wrong dimensions')
    if Image.open(source).mode=='RGBA':
        normal=normal.convert('RGBA');normal.putalpha(Image.open(source).getchannel('A'))
    normal.save(source.with_name(source.stem+'_n.png'))
    metadata={'source':'User supplied gothic lab reference, or explicitly requested imagegen edit','source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'normal_mode':'moge-2','model':MODEL,'cache_key':key,'size':list(frame.size)}
    original=Image.open(source)
    if original.mode=='RGBA':
        ys,xs=np.where(np.asarray(original.getchannel('A'))>127)
        metadata['opaque_bounds']=[int(xs.min()),int(ys.min()),int(xs.max()-xs.min()+1),int(ys.max()-ys.min()+1)]
    q.atomic_json(source.with_suffix('.json'),metadata)
    print('INSTALLED EXACT-SOURCE LAB NORMALS',normal.size,flush=True)

if __name__=='__main__':
    for name in sys.argv[1:] or ['gothic-lab-scientist-v1.png','gothic-lab-empty-v1.png','scientist-clone-v1.png']:install(name)
