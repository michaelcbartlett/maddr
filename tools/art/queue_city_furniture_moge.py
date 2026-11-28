"""Queue six real MoGe maps, then install normals aligned to the native sprites."""
import sys,time,hashlib,argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'tools/pixelstudio'))
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
import queue_h3_moge as m
NAMES=['dumpster','bus_shelter','bench','payphone','newspaper','planter']
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--front',action='store_true');parser.add_argument('--names',nargs='+',default=NAMES);parser.add_argument('--state-dir',type=Path,default=ROOT/'.local/city-furniture-moge');args=parser.parse_args()
    state=args.state_dir;state.mkdir(exist_ok=True)
    art=ROOT/'godot/art/street/furniture';client=q.connect();jobs=[];clips=[];assets=[]
    if args.front:
        original_post=client.post
        def prioritized_post(path,value):
            return original_post(path,{**value,'front':True} if path=='/prompt' else value)
        client.post=prioritized_post
    for name in args.names:
        source=art/(name+'.png');sprite=Image.open(source).convert('RGBA');scale=max(1,int(min(600/sprite.width,600/sprite.height)))
        sized=sprite.resize((sprite.width*scale,sprite.height*scale),Image.Resampling.NEAREST)
        origin=((768-sized.width)//2,(768-sized.height)//2);canvas=Image.new('RGBA',(768,768),(22,29,40,255));canvas.alpha_composite(sized,origin);rgb=canvas.convert('RGB')
        key=hashlib.sha256(np.asarray(rgb).tobytes()).hexdigest()[:24];frame=state/(key+'.png');rgb.save(frame)
        server='MadVillain_Normals/'+key+'.png';api=m.graph(key,server)
        if not m.cached(key,(768,768)):jobs.append({'id':'moge-'+key,'key':q.digest({'api':api,'rgb':key}),'api':api,'workflow':{},'assets':{'frame':{'source':str(frame),'server_path':server}}})
        clips.append({'id':name,'frames':[{'key':key,'size':[768,768]}]})
        assets.append({'id':name,'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'key':key,'rect':[origin[0],origin[1],origin[0]+sized.width,origin[1]+sized.height],'size':sprite.size})
    index={'clips':clips};q.atomic_json(state/'normal-frame-index.json',index);q.atomic_json(state/'assets.json',assets)
    with q.submission_lock(state):
        m.preflight(client,jobs or [{'api':m.graph('preflight','MadVillain_Normals/preflight.png')}])
        accepted=q.submit_jobs(client,jobs,state,False) if jobs else 0
    print('CITY PROP MOGE SUBMITTED',len(assets),'assets;',accepted,'new jobs',flush=True)
    while True:
        with q.submission_lock(state):ready,pending=m.collect(client,state,index)
        print('City props cached',ready,'pending',pending,flush=True)
        if not pending:break
        time.sleep(5 if args.front else 30)
    for asset in assets:
        source=art/(asset['id']+'.png')
        if hashlib.sha256(source.read_bytes()).hexdigest()!=asset['source_sha256']:raise RuntimeError('Art changed; refusing misaligned normals: '+asset['id'])
        image=Image.open(source).convert('RGBA')
        normal=Image.open(m.CACHE/(asset['key']+'.png')).crop(asset['rect']).resize(tuple(asset['size']),Image.Resampling.NEAREST).convert('RGBA')
        normal.putalpha(image.getchannel('A'));normal.save(art/(asset['id']+'_n.png'))
    provenance=art/'moge-provenance.json'
    previous=json.loads(provenance.read_text()) if provenance.exists() else {}
    combined={a['id']:a for a in previous.get('assets',[])};combined.update({a['id']:a for a in assets})
    q.atomic_json(provenance,{'model':m.MODEL,'assets':list(combined.values())})
    print('CITY PROP NORMALS INSTALLED',len(assets),flush=True)
if __name__=='__main__':main()
