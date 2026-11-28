"""Align five authored views, build MoGe derivatives and mirror three symmetric views."""
import hashlib
import io
import time
import urllib.parse
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageOps
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
from queue_h3_moge import graph
from moge_normals import CACHE
from noir_normal_filter import smooth_regions

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/directions'
OUT=ROOT/'godot/art/noir-directions'
STATE=ROOT/'.local/noir-directions'
VIEWS=['east','southeast','south','northeast','north']
LENSES={'southeast':[(699,350,43,45),(806,327,32,38)],
        'south':[(567,354,41,43),(679,354,41,43)],'east':[(755,357,34,41)]}
CUTS={
 'southeast':[[(245,790),(370,770),(411,866),(378,947),(291,951),(240,876)],[(881,774),(966,758),(1003,854),(981,922),(907,929),(872,868)]],
 'south':[[(244,792),(372,775),(405,869),(371,945),(291,947),(242,880)],[(861,775),(979,791),(1001,876),(954,945),(882,943),(847,862)]],
 'east':[[(468,792),(575,777),(608,871),(582,940),(494,942),(466,876)]],
 'north':[[(273,790),(395,780),(418,872),(372,943),(290,940),(269,873)],[(855,780),(967,793),(982,875),(941,941),(861,941),(837,868)]],
 'northeast':[[(261,782),(373,775),(397,870),(354,939),(280,927),(260,865)],[(798,789),(906,787),(937,875),(897,945),(820,939),(794,873)]]}
ELBOWS={
 'southeast':[(317,780,0.12),(931,776,-0.02)],
 'south':[(322,780,0.12),(925,780,0.10)],
 'east':[(528,782,0.13),(675,745,-0.18)],
 'northeast':[(864,795,-0.10),(325,780,0.12)],
 'north':[(911,790,-0.10),(339,790,-0.10)]}


def fit(source, box, size):
    scale=680.0/box[3]
    figure=source.crop((box[0],box[1],box[0]+box[2],box[1]+box[3]))
    figure=figure.resize((round(box[2]*scale),680),Image.Resampling.LANCZOS)
    canvas=Image.new(source.mode,(768,768),0)
    canvas.paste(figure,((768-figure.width)//2,730-680))
    return canvas


def prepare():
    OUT.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    records={}
    for name in VIEWS:
        source_path=PACK/'references'/(name+'-master.png')
        if name=='southeast':source_path=ROOT/'export/comfyui/noir-pipeline/references/scientist-gray-v1.png'
        source=Image.open(source_path).convert('RGBA')
        bounds=source.getchannel('A').point(lambda x:255 if x>64 else 0).getbbox()
        if not bounds:raise ValueError('No alpha silhouette: '+name)
        box=(bounds[0],bounds[1],bounds[2]-bounds[0],bounds[3]-bounds[1])
        fitted=fit(source,box,source.size)
        fitted.save(OUT/(name+'.png'))
        matte=Image.new('RGBA',fitted.size,(22,29,40,255));matte.alpha_composite(fitted)
        matte.convert('RGB').save(STATE/(name+'-conditioning.png'))
        mask=Image.new('L',source.size);draw=ImageDraw.Draw(mask)
        yy,xx=np.mgrid[:source.height,:source.width]
        lens_normals=np.zeros((source.height,source.width,3),np.float32);lens_normals[:]=(0,0,1)
        for cx,cy,rx,ry in LENSES.get(name,[]):
            # Coordinates are authored on the 1280-square source pose, not guessed from black pixels.
            sx=source.width/1280;sy=source.height/1280
            cx*=sx;rx*=sx;cy*=sy;ry*=sy
            draw.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),fill=255)
            x=(xx-cx)/rx;y=(yy-cy)/ry;inside=x*x+y*y<=1
            vector=np.stack((x*.84,-y*.84,np.sqrt(np.maximum(.01,1-.70*(x*x+y*y)))),axis=-1)
            vector/=np.maximum(np.linalg.norm(vector,axis=-1,keepdims=True),1e-6)
            lens_normals[inside]=vector[inside]
        fit(mask,box,source.size).save(OUT/(name+'_lenses.png'))
        lens_image=Image.fromarray(np.uint8(np.clip((lens_normals+1)*127.5,0,255)))
        fit(lens_image,box,source.size).save(OUT/(name+'_lens_normals.png'))
        cuts=Image.new('L',source.size);draw=ImageDraw.Draw(cuts)
        for points in CUTS[name]:draw.polygon([(x*source.width/1280,y*source.height/1280) for x,y in points],fill=255)
        fit(cuts,box,source.size).save(OUT/(name+'_arms.png'))
        elbows=[]
        for x,y,depth in ELBOWS[name]:
            scale=680.0/box[3]
            fitted_x=(x*source.width/1280-box[0])*scale+(768-box[2]*scale)*0.5
            fitted_y=(y*source.height/1280-box[1])*scale+50
            elbows.append([fitted_x/768,fitted_y/768,depth])
        records[name]={'source':str(source_path),'source_sha256':hashlib.sha256(source_path.read_bytes()).hexdigest(),
                       'source_bounds':list(box),'canvas':[768,768],'origin':[384,730],
                       'body_height':680,'lens_mask':'authored for this pose','forearm_mask':'prototype pose-specific cutout',
                       'primary_elbow':elbows[0],'off_elbow':elbows[1]}
    for name,original in {'west':'east','southwest':'southeast','northwest':'northeast'}.items():
        original_record=records[original]
        # Mirroring changes which anatomical arm is nearest the camera.
        primary=original_record['off_elbow'];off=original_record['primary_elbow']
        records[name]={'mirrored_from':original,'primary_elbow':[1-primary[0],primary[1],primary[2]],
                       'off_elbow':[1-off[0],off[1],off[2]]}
    q.atomic_json(OUT/'directions.json',{'version':1,'views':records,'mirrors':{'west':'east','southwest':'southeast','northwest':'northeast'}})


def normals():
    client=PersistentClient('http://127.0.0.1:8188');pending={}
    for name in VIEWS:
        source=STATE/(name+'-conditioning.png');frame=Image.open(source).convert('RGB')
        key=hashlib.sha256(np.asarray(frame).tobytes()).hexdigest()[:24]
        cached=CACHE/(key+'.png');receipt=STATE/(name+'-moge.json')
        state=q.read_json(receipt) if receipt.exists() else {}
        if not cached.exists() and state.get('key')!=key:
            asset={'source':str(source),'server_path':'MadVillain_Normals/'+key+'.png'};client.upload(asset)
            import uuid
            state={'key':key,'prompt_id':str(uuid.uuid4())};q.atomic_json(receipt,state)
            client.post('/prompt',{'prompt_id':state['prompt_id'],'prompt':graph(key,asset['server_path'])})
            print('Queued MoGe',name,flush=True)
        pending[name]=(key,cached,state)
    deadline=time.monotonic()+900
    while pending:
        for name,(key,cached,state) in list(pending.items()):
            if not cached.exists():
                result=client.get('/history/'+state['prompt_id']).get(state['prompt_id'])
                if not result:continue
                if result['status']['status_str']!='success':raise RuntimeError(str(result['status'])[:400])
                item=result['outputs']['5']['images'][0]
                normal=Image.open(io.BytesIO(client.request('/view?'+urllib.parse.urlencode(item)))).convert('RGB')
                if normal.size!=(768,768):raise ValueError('MoGe normal dimensions mismatch')
                CACHE.mkdir(parents=True,exist_ok=True);normal.save(cached)
            albedo=Image.open(OUT/(name+'.png')).convert('RGBA')
            normal=smooth_regions(Image.open(cached),albedo).convert('RGBA');normal.putalpha(albedo.getchannel('A'))
            normal.save(OUT/(name+'_n.png'));del pending[name]
            print('Installed smoothed normals',name,flush=True)
        if time.monotonic()>deadline:raise TimeoutError('Maps remain queued; rerun to collect.')
        if pending:time.sleep(2)
    for name,original in {'west':'east','southwest':'southeast','northwest':'northeast'}.items():
        for suffix in ['','_n','_lenses','_lens_normals','_arms']:
            image=ImageOps.mirror(Image.open(OUT/(original+suffix+'.png')))
            if suffix in ('_n','_lens_normals'):
                pixels=np.asarray(image).copy();pixels[:,:,0]=255-pixels[:,:,0];image=Image.fromarray(pixels)
            image.save(OUT/(name+suffix+'.png'))
    print('Eight direction assets ready. Raw MoGe retained in external cache.',flush=True)


if __name__=='__main__':prepare();normals()
