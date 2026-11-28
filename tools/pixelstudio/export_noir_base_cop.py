"""Review-gated whole-sprite cop animation exporter with exact-source MoGe."""
from pathlib import Path
import argparse,hashlib,shutil,uuid
import av
import numpy as np
from PIL import Image,ImageDraw,ImageChops
import queue_h3_animations as q
from build_noir_base_cop import ROOT,STATE,VIEWS
from build_noir_directional_kits import StaticMapClient
from review_h3_modular_batch import matte
import build_noir_light_lab as lab
import noir_cop_profile as profile

OUT=ROOT/'godot/art'/('noir-'+profile.SLUG)
ACTIONS=['walk','baton-hit','death-shot','death-collapse','death-poison','death-radiation','death-fire','death-electric']
if profile.DETECTIVE:ACTIONS += ['run','backpedal','shoot']

def stage(path):
    review=q.read_json(path);source=Path(review['source']);view=review['view']
    if review.get('status') not in ['approved_base_cop_walk','approved_base_cop_action']:raise ValueError('Review the exact clip before staging')
    action=review.get('action','walk')
    if action not in ACTIONS:raise ValueError('Unknown cop action: '+action)
    if hashlib.sha256(source.read_bytes()).hexdigest()!=review['source_sha256']:raise ValueError('Reviewed video changed')
    with av.open(str(source)) as video:frames=[f.to_image().convert('RGB') for f in video.decode(video=0)]
    folder=STATE/view/action;folder.mkdir(parents=True,exist_ok=True);records=[]
    selected=review['selected_frames'];board=Image.new('RGB',(256*5,280*((len(selected)+4)//5)),'#39424b');draw=ImageDraw.Draw(board)
    for i,index in enumerate(selected):
        rgb=frames[index]
        if rgb.size!=(768,768):raise ValueError('Unexpected animation dimensions')
        body=rgb.convert('RGBA') if action in ['death-poison','death-radiation'] else rgb.convert('L').convert('RGBA')
        alpha=matte(rgb)
        # Reviewed exclusions only remove background artifacts outside the
        # character; the frozen source and exact rectangles remain auditable.
        for rectangle in review.get('alpha_exclusions',{}).get(str(index),[]):
            ImageDraw.Draw(alpha).rectangle(rectangle,fill=0)
        body.putalpha(alpha)
        normalization=review.get('normalization')
        if normalization:
            scale=float(normalization['scale'])
            scaled=body.resize((round(768*scale),round(768*scale)),Image.Resampling.LANCZOS)
            normalized=Image.new('RGBA',(768,768))
            normalized.alpha_composite(scaled,(round(384-384*scale),round(normalization['target_ground']-normalization['source_ground']*scale)))
            body=normalized
        root_translation=None
        if review.get('stabilize_root',False) or review.get('stabilize_ground',action!='walk'):
            bounds=body.getbbox()
            if not bounds:raise ValueError('Empty shot-death frame')
            root_translation=[round(384-(bounds[0]+bounds[2])/2) if review.get('stabilize_root',False) else 0,review.get('ground',650)-bounds[3]]
            fixed=Image.new('RGBA',(768,768));fixed.alpha_composite(body,tuple(root_translation));body=fixed
        target=folder/f'{i:03}';target.mkdir(exist_ok=True)
        # A rigid extraction translation does not change surface directions.
        # Reuse only THIS exact frame's existing MoGe vectors, translated by
        # the identical integer offset, with the original inference hash kept.
        old_review=q.read_json(folder/'review.json') if (folder/'review.json').exists() else {}
        old_row=next((row for row in old_review.get('frames',[]) if row['folder']==str(target)),{})
        old_translation=old_row.get('root_translation') or [0,0]
        delta=[(root_translation or [0,0])[axis]-old_translation[axis] for axis in range(2)]
        registered_normal=None;normal_metadata=None
        if all((target/name).exists() for name in ['doctor.png','doctor_n.png','doctor.json','doctor-conditioning.png']):
            old_body=Image.open(target/'doctor.png').convert('RGBA');shifted=Image.new('RGBA',(768,768));shifted.alpha_composite(old_body,tuple(delta))
            old_metadata=q.read_json(target/'doctor.json')
            if shifted.tobytes()==body.tobytes() and old_metadata.get('conditioning_sha256')==hashlib.sha256((target/'doctor-conditioning.png').read_bytes()).hexdigest():
                registered_normal=Image.new('RGBA',(768,768));registered_normal.alpha_composite(Image.open(target/'doctor_n.png').convert('RGBA'),tuple(delta))
                registered_normal.putalpha(body.getchannel('A'));normal_metadata=old_metadata
        body.save(target/'doctor.png')
        bg=Image.new('RGBA',body.size,(22,29,40,255));bg.alpha_composite(body);bg.convert('RGB').save(target/'doctor-conditioning.png')
        if registered_normal is not None:
            registered_normal.save(target/'doctor_n.png')
            if delta!=[0,0]:normal_metadata['normal_transform']={'type':'integer-translation','pixels':delta,'original_conditioning_sha256':normal_metadata['conditioning_sha256']}
            normal_metadata['conditioning_sha256']=hashlib.sha256((target/'doctor-conditioning.png').read_bytes()).hexdigest()
            normal_metadata['normal_sha256']=hashlib.sha256((target/'doctor_n.png').read_bytes()).hexdigest()
            q.atomic_json(target/'doctor.json',normal_metadata)
        board.paste(bg.convert('RGB').resize((256,256)),(i%5*256,i//5*280));draw.text((i%5*256+4,i//5*280+258),str(index),fill='white')
        records.append({'source_frame':index,'folder':str(target),'alpha_exclusions':review.get('alpha_exclusions',{}).get(str(index),[]),'root_translation':root_translation})
    board.save(folder/'clean-proof.png')
    q.atomic_json(folder/'review.json',{'view':view,'action':action,'fps':review.get('delivery_fps',12 if action=='walk' else 15),'source_sha256':review['source_sha256'],'frames_reviewed':False,'frames':records,
        'reference_height':review.get('reference_height',680),'ground':review.get('ground',730),'impact_frame':review.get('impact_frame',-1),'normalization':review.get('normalization'),'stabilize_root':review.get('stabilize_root',False),'stabilize_ground':review.get('stabilize_ground',action!='walk')})
    print('Staged reviewed gait:',folder/'clean-proof.png',flush=True)

def maps(folders):
    client=StaticMapClient('http://127.0.0.1:8188')
    pending=[]
    for folder in folders:
        if (folder/'doctor_n.png').exists() and (folder/'doctor.json').exists():
            metadata=q.read_json(folder/'doctor.json')
            if metadata.get('normal_mode')=='moge-2' and metadata.get('conditioning_sha256')==hashlib.sha256((folder/'doctor-conditioning.png').read_bytes()).hexdigest():
                if not metadata.get('normal_sha256') or metadata['normal_sha256']==hashlib.sha256((folder/'doctor_n.png').read_bytes()).hexdigest():continue
        pending.append(folder)
    folders=pending
    # Submit together, then collect; requests persist before POST for safe resume.
    for folder in folders:
        source=folder/'doctor-conditioning.png';key=hashlib.sha256(np.asarray(Image.open(source).convert('RGB')).tobytes()).hexdigest()[:24]
        path=folder/'doctor-moge.json';state=q.read_json(path) if path.exists() else {}
        if not (lab.CACHE/(key+'.png')).exists() and state.get('key')!=key:
            asset={'source':str(source),'server_path':'MadVillain_Normals/'+key+'.png'};client.upload(asset)
            state={'key':key,'source':str(source),'prompt_id':str(uuid.uuid4())};q.atomic_json(path,state)
            client.post('/prompt',{'prompt_id':state['prompt_id'],'prompt':lab.graph(key,asset['server_path'])})
    for folder in folders:
        lab.OUT=folder;lab.STATE=folder;lab.normals('doctor',client)

def install(views,poses_only=False,action='walk'):
    metadata=q.read_json(STATE/'directions.json');folders=[STATE/view/'pose' for view in views];reviews={}
    if not poses_only:
        for view in views:
            review=q.read_json(STATE/view/action/'review.json')
            if not review.get('frames_reviewed'):raise ValueError('Inspect clean frames before MoGe/install: '+view)
            if action in ['baton-hit','shoot'] and not 0<=review.get('impact_frame',-1)<len(review['frames']):
                raise ValueError('A reviewed strike needs its actual contact frame: '+view)
            reviews[view]=review;folders.extend(Path(row['folder']) for row in review['frames'])
    maps(folders)
    for view in views:
        target=OUT/view;target.mkdir(parents=True,exist_ok=True);pose=STATE/view/'pose'
        for a,b in [('doctor.png','body.png'),('doctor_n.png','body_n.png'),('doctor.json','body.moge.json')]:shutil.copy2(pose/a,target/b)
        if view in reviews:
            review=reviews[view];destination=target/action;destination.mkdir(exist_ok=True);records=[]
            for i,row in enumerate(review['frames']):
                folder=Path(row['folder']);record={'source_frame':row['source_frame']}
                for key,filename in [('body','doctor.png'),('normal','doctor_n.png')]:
                    name=f'{i:03}-'+key+'.png';shutil.copy2(folder/filename,destination/name);record[key]=action+'/'+name
                    record[key+'_sha256']=hashlib.sha256((destination/name).read_bytes()).hexdigest()
                record['normal_provenance']=q.read_json(folder/'doctor.json')
                record['alpha_exclusions']=row.get('alpha_exclusions',[])
                record['root_translation']=row.get('root_translation')
                records.append(record)
            pose_hash=next(v['source_sha256'] for v in metadata['views'] if v['name']==view)
            size=4.6*680/review.get('reference_height',680)
            center_y=(review.get('ground',730)/768-.5)*size-(730/768-.5)*4.6+2.07
            q.atomic_json(target/(action+'.json'),{'action':action,'fps':review['fps'],'loop':action in ['walk','run','backpedal'],'source_sha256':review['source_sha256'],'pose_sha256':pose_hash,'frames':records,
                'sprite_size':size,'center_y':center_y,'impact_frame':review.get('impact_frame',-1),'normalization':review.get('normalization'),'stabilize_root':review.get('stabilize_root',False),'stabilize_ground':review.get('stabilize_ground',action!='walk')})
        print('Installed exact-source cop:',view,'pose' if poses_only else action,flush=True)
    if all((OUT/view/'body_n.png').exists() for view in VIEWS):q.atomic_json(OUT/'directions.json',metadata)

def main():
    p=argparse.ArgumentParser();p.add_argument('--review',type=Path);p.add_argument('--install',action='store_true');p.add_argument('--poses-only',action='store_true');p.add_argument('--views',nargs='+',choices=VIEWS,default=VIEWS);p.add_argument('--action',choices=ACTIONS,default='walk');a=p.parse_args()
    if a.review:stage(a.review)
    if a.install:install(a.views,a.poses_only,a.action)

if __name__=='__main__':main()
