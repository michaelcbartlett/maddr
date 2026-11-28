"""Stage a visually reviewed fixed-view clip, then export exact MoGe frames.

No clip is installed without an explicit hash-bound review and a second review
of grip/lens overlays. Source clips and existing static poses are preserved.
"""
from pathlib import Path
import argparse,hashlib,shutil,uuid
import av,cv2,numpy as np
from PIL import Image,ImageDraw
import queue_h3_animations as q
from review_h3_modular_batch import matte
from build_noir_ready_poses import OUT,STATE,grip_marker,lens_maps,StaticMapClient
from build_noir_layered_doctor import remove_proxy
import build_noir_light_lab as lab

ROOT=Path(__file__).resolve().parents[2]

def stage(review_path):
    review=q.read_json(review_path);source=Path(review['source'])
    if review.get('status') not in ['approved_fixed_ready_loop','approved_micro_turn']:raise ValueError('Visual review is required')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=review['source_sha256']:raise ValueError('Reviewed video changed')
    view=review['view'];gait=review.get('gait','walk');meta=q.read_json(OUT/view/'view.json');folder=STATE/view/gait;folder.mkdir(parents=True,exist_ok=True)
    reference=np.asarray(Image.open(OUT/view/'with-proxy.png').convert('RGB'))
    refgray=cv2.cvtColor(reference,cv2.COLOR_RGB2GRAY);headmask=np.zeros(refgray.shape,np.uint8);headmask[50:330,170:575]=255
    features=cv2.goodFeaturesToTrack(refgray,150,.02,8,mask=headmask)
    with av.open(str(source)) as video:decoded=[f.to_image().convert('RGB') for f in video.decode(video=0)]
    board=Image.new('RGB',(384*5,410*((len(review['selected_frames'])+4)//5)),'#3e4248');clean_board=board.copy();records=[]
    for n,index in enumerate(review['selected_frames']):
        rgb=decoded[index];a=np.asarray(rgb);alpha=np.asarray(matte(rgb)).copy();rgba=rgb.convert('RGBA');rgba.putalpha(Image.fromarray(alpha))
        point,box,handmask=grip_marker(rgba,view)
        occluded=index in review.get('occluded_frames',[]) or (review.get('status')!='approved_micro_turn' and meta.get('occluded_weapon',False))
        if box is None and not occluded:raise ValueError('Missing calibration prop at frame '+str(index))
        if occluded:point=meta['grip_hand'];handmask=np.zeros_like(handmask)
        if str(index) in review.get('grip_by_frame',{}):point=review['grip_by_frame'][str(index)]
        clean_alpha=remove_proxy(rgb,alpha) if box is not None else alpha.copy();removed=(alpha>100)&(clean_alpha==0)
        # The reviewed static body supplies only coverage, never copied folds.
        static_alpha=np.asarray(Image.open(OUT/view/'body.png'))[:,:,3];fill=removed&(static_alpha>100)
        paint=a.copy();repaired=cv2.inpaint(paint,removed.astype(np.uint8)*255,5,cv2.INPAINT_TELEA);paint[fill]=repaired[fill];clean_alpha[fill]=255
        body=Image.fromarray(paint).convert('L').convert('RGBA');body.putalpha(Image.fromarray(clean_alpha))
        # Removing the proxy disconnects any invented muzzle flash from the
        # actor. Discard only small detached components beside the weapon;
        # retain all leg/boot components regardless of their connectivity.
        count,labels,stats,centers=cv2.connectedComponentsWithStats((clean_alpha>0).astype(np.uint8),8)
        for component in range(1,count):
            cx,cy=centers[component]
            if box is not None and stats[component,cv2.CC_STAT_AREA]<5000 and box[1]-40<cy<box[3]+40 and (cx<box[0]-5 or cx>box[2]+5):
                clean_alpha[labels==component]=0
        body.putalpha(Image.fromarray(clean_alpha))
        hand=rgba.copy();hand.putalpha(Image.fromarray(handmask))
        if review.get('restore_weapon_region') and meta['proxy_box'] is not None:
            # Some H3 clips invent a flash even in an aiming-only prompt.
            # Restore the reviewed, held forearm/weapon region; locomotion and
            # off-hand remain animated. Runtime supplies the real muzzle flash.
            static=Image.open(OUT/view/'body.png').convert('RGBA');bounds=meta['proxy_box']
            area=(max(0,bounds[0]-25),max(0,bounds[1]-35),min(768,bounds[2]+85),min(768,bounds[3]+35))
            body.paste(static.crop(area),area[:2])
            hand=Image.open(OUT/view/'hand.png').convert('RGBA');point=meta['grip_hand']
        if review.get('restore_occluded_weapon_region') and occluded and box is not None:
            # A far weapon arm may be fully hidden in the approved pose. H3
            # sometimes invents a visible raised pistol anyway. Preserve the
            # approved upper-body coverage in that local region, and keep the
            # useful leg and empty-arm gait rather than baking the invention.
            static=Image.open(OUT/view/'body.png').convert('RGBA')
            area=(max(0,box[0]-35),max(0,box[1]-40),min(768,box[2]+45),min(768,box[3]+85))
            body.paste(static.crop(area),area[:2])
        if review.get('stable_grip_overlay'):
            # A passing off-hand can become the nearest gray component to the
            # green prop. For a reviewed stationary weapon arm, keep its exact
            # authored finger overlay and socket rather than tracking that palm.
            hand=Image.open(OUT/view/'hand.png').convert('RGBA')
            point=meta['grip_hand']
        foreground=Image.new('L',(768,768),0)
        arm=review.get('foreground_arm_by_frame',{}).get(str(index))
        if arm:
            pen=ImageDraw.Draw(foreground);joints=[tuple(p) for p in arm['joints']]
            width=arm.get('width',78);pen.line(joints,fill=255,width=width)
            for x,y in joints:pen.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=255)
            x,y=arm['palm'];radius=arm.get('palm_radius',48)
            pen.ellipse((x-radius,y-radius,x+radius,y+radius),fill=255)
        foreground_layer=body.copy();foreground_layer.putalpha(Image.fromarray(np.minimum(np.asarray(foreground),np.asarray(body)[:,:,3])))
        if str(index) in review.get('lenses_by_frame',{}):
            lenses=review['lenses_by_frame'][str(index)]
        else:
            if review.get('status')=='approved_micro_turn':raise ValueError('Author goggles on each turning pose: '+str(index))
            gray=cv2.cvtColor(a,cv2.COLOR_RGB2GRAY);tracked,ok,_=cv2.calcOpticalFlowPyrLK(refgray,gray,features,None,winSize=(31,31),maxLevel=3)
            valid=ok.ravel()>0;matrix,inliers=cv2.estimateAffinePartial2D(features[valid],tracked[valid],method=cv2.RANSAC,ransacReprojThreshold=3)
            if matrix is None or inliers.sum()<8:raise ValueError('Head tracking needs manual review at '+str(index))
            scale=float(np.linalg.norm(matrix[:,0]))
            if not .92<scale<1.08:raise ValueError('Head scale drift at '+str(index))
            lenses=[]
            for cx,cy,rx,ry in meta['lenses']:
                center=matrix@np.array([cx,cy,1]);lenses.append([float(center[0]),float(center[1]),rx*scale,ry*scale])
        target=folder/f'{n:03}';target.mkdir(exist_ok=True);body.save(target/'doctor.png');hand.save(target/'hand.png');foreground_layer.save(target/'offhand.png')
        conditioning=Image.new('RGBA',(768,768),(22,29,40,255));conditioning.alpha_composite(body);conditioning.convert('RGB').save(target/'doctor-conditioning.png')
        preview=Image.new('RGBA',(768,768),(62,66,72,255));preview.alpha_composite(rgba);draw=ImageDraw.Draw(preview)
        for cx,cy,rx,ry in lenses:draw.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),outline='red',width=2)
        x,y=point;draw.ellipse((x-5,y-5,x+5,y+5),fill='red')
        board.paste(preview.resize((384,384)),(n%5*384,n//5*410));ImageDraw.Draw(board).text((n%5*384+5,n//5*410+388),str(index),fill='white')
        clean_preview=Image.new('RGBA',(768,768),(62,66,72,255));clean_preview.alpha_composite(body)
        clean_board.paste(clean_preview.resize((384,384)),(n%5*384,n//5*410));ImageDraw.Draw(clean_board).text((n%5*384+5,n//5*410+388),str(index),fill='white')
        record={'source_frame':index,'folder':str(target),'grip':point,'lenses':lenses}
        if arm:record['foreground_arm']=True
        if str(index) in review.get('pose_by_frame',{}):record.update(review['pose_by_frame'][str(index)])
        records.append(record)
    board.save(folder/'tracking-proof.png');clean_board.save(folder/'clean-proof.png');q.atomic_json(folder/'review.json',{'view':view,'gait':gait,'source_sha256':review['source_sha256'],'pose_sha256':meta['source_sha256'],'fps':review.get('delivery_fps',12),'impact_frame':review.get('impact_frame',0),'tracking_reviewed':False,'frames':records})
    print('Staged loop; review tracking:',folder/'tracking-proof.png',flush=True)

def install(view,gait='walk'):
    folder=STATE/view/gait;review=q.read_json(folder/'review.json')
    if not review.get('tracking_reviewed'):raise ValueError('Review grip and goggles tracking before MoGe/export')
    target=OUT/view/gait;target.mkdir(exist_ok=True);records=[];client=StaticMapClient('http://127.0.0.1:8188')
    for row in review['frames']:
        source=Path(row['folder'])/'doctor-conditioning.png';key=hashlib.sha256(np.asarray(Image.open(source).convert('RGB')).tobytes()).hexdigest()[:24]
        path=source.parent/'doctor-moge.json';state=q.read_json(path) if path.exists() else {}
        if not (lab.CACHE/(key+'.png')).exists() and state.get('key')!=key:
            asset={'source':str(source),'server_path':'MadVillain_Normals/'+key+'.png'};client.upload(asset)
            state={'key':key,'source':str(source),'prompt_id':str(uuid.uuid4())};q.atomic_json(path,state)
            client.post('/prompt',{'prompt_id':state['prompt_id'],'prompt':lab.graph(key,asset['server_path'])})
    for i,row in enumerate(review['frames']):
        source=Path(row['folder']);lab.OUT=source;lab.STATE=source;lab.normals('doctor',client)
        # Lens helper is bounded to this exact frame's black lens albedo.
        shutil.copy2(source/'doctor.png',source/'body.png');lens_maps(source,row['lenses'])
        stem=f'{i:03}';record={'grip':row['grip'],'source_frame':row['source_frame']}
        for key in ['angle_radians','socket_offset']:
            if key in row:record[key]=row[key]
        for key,filename in [('body','doctor.png'),('normal','doctor_n.png'),('hand','hand.png'),('lenses','lenses.png'),('lens_normals','lens_normals.png')]:
            name=stem+'-'+key+'.png';shutil.copy2(source/filename,target/name);record[key]=gait+'/'+name
        if row.get('foreground_arm'):
            name=stem+'-offhand.png';shutil.copy2(source/'offhand.png',target/name);record['offhand']=gait+'/'+name
        records.append(record)
    q.atomic_json(OUT/view/(gait+'.json'),{'fps':review['fps'],'source_sha256':review['source_sha256'],'pose_sha256':review.get('pose_sha256'),'impact_frame':review.get('impact_frame',0),'frames':records})
    print('Installed reviewed clip:',view,gait,len(records),'exact-source MoGe frames',flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--review',type=Path);p.add_argument('--install-view');p.add_argument('--gait',choices=['walk','run','push'],default='walk');a=p.parse_args()
    if a.review:stage(a.review)
    if a.install_view:install(a.install_view,a.gait)
