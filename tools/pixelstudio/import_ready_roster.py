"""Import reviewed female-cop and dog clips using only exact cached MoGe frames.

No generation, network requests or guessed normals. Pending optional retakes are
not used. Existing enemy files are backed up before replacement.
"""
import argparse,hashlib,json,shutil,time
from pathlib import Path
import cv2
import numpy as np
from PIL import Image
from review_h3_modular_batch import ROOT,load
import import_h3_enemies as core
import moge_normals
import queue_h3_animations as queue

def register_clips(kind,states):
    # Independent normal batches can finish together; merge their states atomically.
    for attempt in range(100):
        try:
            with queue.submission_lock(ROOT/'.local/edited-manifest-update'):
                path=ROOT/'godot/art/enemies/edited.json';data=json.loads(path.read_text())
                data[kind]=list(dict.fromkeys(data.get(kind,[])+list(states)));queue.atomic_json(path,data)
            return
        except queue.BatchError:
            if attempt==99:raise
            time.sleep(0.05)

R=lambda start,count,step=1:list(range(start,start+count,step))
SPECS={
 'cop_female':{'index':'h3-female-cop-moge','height':80,'source_height':500,'clips':{
  'idle':('231',R(30,32,2),12,True,500),
  'walk':('232',R(33,24),24,True,500),'run':('233',R(34,24),24,True,500),
  'attack':('237',R(8,36),30,False,500),'hurt':('238',[12,14,16,18,20],20,False,500),
  'stagger':('239',R(12,36,2),12,False,500),'frozen':('243',[80],1,False,500),
  'stunned':('242',R(35,32,2),12,True,500),'sick':('244',R(35,40,2),12,True,500),
  'hypnotized':('245',R(40,24),24,True,500),'burning':('247',R(35,24,2),12,True,500),
  'death':('241',R(10,84,2),16,False,340),
  'death_poison':('240',R(10,84,2),16,False,340),
  'death_melt':('241',R(10,84,2),16,False,340),
  'death_burnt':('240',R(10,84,2),16,False,340)},
  'notes':{'attack':'Authored two-contact combo; same cop class and damage budget.',
           'death_poison':'Reviewed female collapse with runtime status tint; no dedicated poison/melt/ash source supplied.',
           'death_melt':'Reviewed female collapse, reused for this status.',
           'death_burnt':'Reviewed female collapse, reused for this status.'}},
 'dog':{'index':'h3-attack-dog-moge','height':46,'pockets':True,'source_height':400,'clips':{
  'idle':('201',R(30,32,2),12,True,400),
  'walk':('202',R(36,24),24,True,400),'run':('204',R(40,24),24,True,400),
  'attack':('207',R(10,24),32,False,400),
  'hurt':('210',[12,14,16,18,20],20,False,400),'stagger':('210',R(10,38,2),12,False,400),
  'frozen':('212',[80],1,False,400),'stunned':('211',R(35,32,2),12,True,400),
  'sick':('213',R(35,40,2),12,True,400),'hypnotized':('214',R(40,24),24,True,400),
  'burning':('216',R(35,24,2),12,True,400),
  'death':('220',R(10,84,2),16,False,288),'death_poison':('221',R(10,84,2),16,False,288),
  'death_melt':('220',R(10,84,2),16,False,288),'death_burnt':('222',R(8,104,3),12,False,288)},
  'notes':{'hurt':'Short section of the accepted stagger; rejected projectile-bearing hurt clips are never imported.',
           'attack':'Approved contact bite. Optional pounce remains pending MoGe; no unreviewed pounce fallback.',
           'death_melt':'Accepted side-collapse reused; no dedicated dog melt clip supplied.'}}
}
SPECS['swat_shield']={'indexes':['h3-swat-moge','h3-swat-retakes-v2-moge'],'height':86,'source_height':480,'clips':{
 'idle':('171',R(30,32,2),12,True,480),
 'walk':('189',R(34,24),24,True,480),'run':('189',R(34,24),30,True,480),
 'attack':('179',R(15,36),30,False,480),
 'windup':('182',R(30,14),24,False,480),'charge':('182',[80],1,True,480),
 'recover':('182',R(88,24),24,False,480),
 'hurt':('184',[12,14,16,18,20],20,False,480),'stagger':('184',R(10,28,2),12,False,480),
 'frozen':('171',[45],1,False,480),'stunned':('184',R(12,20,2),12,True,480),
 'sick':('188',R(35,32,2),12,True,480),'hypnotized':('189',R(34,24),24,True,480),
 'burning':('189',R(34,24),24,True,480),
 'death':('195',R(10,84,2),16,False,320),
 'death_poison':('196',R(10,84,2),16,False,320),
 'death_melt':('197',R(10,96,3),12,False,320),
 'death_burnt':('198',R(8,104,3),12,False,320)},
 'notes':{'walk':'Equipment-preserving reviewed walk reused for guarded pursuit; no projectile or gear-loss take imported.',
 'run':'Reviewed guarded walk retimed for charge approach. Game supplies rush displacement.',
 'frozen':'Clean held idle with runtime frost tint.',
 'stunned':'Clean equipment-preserving flinch; rejected skeleton/gear-loss tazed footage excluded.',
 'burning':'Clean guarded gait with runtime fire effects; no extra generated flames.',
 'charge':'Reviewed braced shield pose; game supplies the locked-direction dash.'}}

def silhouette(frame,pockets=False):
    rgb=np.asarray(frame).astype(np.int16)
    corners=np.concatenate([rgb[:12,:12].reshape(-1,3),rgb[:12,-12:].reshape(-1,3),rgb[-12:,:12].reshape(-1,3),rgb[-12:,-12:].reshape(-1,3)])
    bg=np.median(corners,axis=0)
    # Dark navy uniforms overlap the backdrop's hue. A broad color tolerance
    # erases their outline and lets the exterior flood into the entire body.
    candidate=((np.abs(rgb-bg).max(axis=2)<=10)&(rgb[:,:,2]>rgb[:,:,1]+1)).astype(np.uint8)
    # Keep a one-source-pixel safety rim across compressed outline pinholes.
    candidate=cv2.erode(candidate,np.ones((3,3),np.uint8))
    _,regions=cv2.connectedComponents(candidate,connectivity=4)
    border=np.unique(np.concatenate([regions[0],regions[-1],regions[:,0],regions[:,-1]]));border=border[border!=0]
    fg=(~np.isin(regions,border)).astype(np.uint8)
    fg=cv2.morphologyEx(fg,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))
    count,labels,stats,_=cv2.connectedComponentsWithStats(fg,8)
    if count<2:raise ValueError('No foreground subject')
    biggest=max(range(1,count),key=lambda i:stats[i,cv2.CC_STAT_AREA])
    mask=labels==biggest
    # Charred bodies are near-black and share the backdrop/shadow colour, so the
    # pocket and shadow-line clean-up below only runs on frames with real colour.
    if pockets and (mask&(rgb.max(axis=2)>45)).sum()>=mask.sum()*0.5:
        # Backdrop walled in by legs and the contact line (floor shadow under a
        # dog's belly) is not part of the subject. Large flat pockets only.
        pocket=(mask&(np.abs(rgb-bg).max(axis=2)<=10)&(rgb[:,:,2]>rgb[:,:,1]+1)).astype(np.uint8)
        n,plab,pstats,_=cv2.connectedComponentsWithStats(pocket,4)
        my=np.where(mask.any(axis=1))[0];top,bottom=int(my.min()),int(my.max())
        for i in range(1,n):
            # Real pockets sit under the belly and reach down to the paws' contact line;
            # dark charred fur higher up in the body is never one.
            y0=pstats[i,cv2.CC_STAT_TOP];y1=y0+pstats[i,cv2.CC_STAT_HEIGHT]
            if pstats[i,cv2.CC_STAT_AREA]>=150 and y1>=bottom-40 and y0>=top+(bottom-top)*0.4:mask[plab==i]=False
        # Floor shadow line under the paws: in the bottom rows a dark pixel stays
        # only as an outline, with real colour just above it or right beside it.
        warm=mask&(rgb.max(axis=2)>45)   # any real colour: fur, ash, char; the shadow is near-black
        wy=np.where(warm.any(axis=1))[0]
        if len(wy):
            low=int(wy.max())
            mask[low+3:]=False
            for y in range(max(0,low-40),low+3):
                for x in np.where(mask[y]&~warm[y])[0]:
                    if not(warm[max(0,y-8):y,max(0,x-3):x+4].any() or warm[y,max(0,x-7):x+8].any()):mask[y,x]=False
    if mask.sum()>rgb.shape[0]*rgb.shape[1]*.7:raise ValueError('Background matte failed; refusing full-canvas sprite')
    return mask

def ground(mask,frame):
    rgb=np.asarray(frame).astype(np.int16);ys,xs=np.where(mask)
    warm=mask&(rgb[:,:,0]>rgb[:,:,1]+9)&(rgb[:,:,0]>rgb[:,:,2]+12)&(rgb[:,:,0]>55)
    wy,wx=np.where(warm)
    y=int(wy.max())+2 if len(wy) and wy.max()>ys.max()-35 else int(ys.max())
    row=xs[(ys>=y-18)&(ys<=y)]
    return ((float(row.min())+float(row.max()))/2.0,y) if len(row) else core.feet(mask)

def build(kind):
    spec=SPECS[kind];sources={}
    for state_dir in spec.get('indexes',[spec.get('index')]):
        index=json.loads((ROOT/'.local'/state_dir/'normal-frame-index.json').read_text())
        sources.update({clip['id'].split('-')[0]:clip for clip in index['clips']})
    # Check every selected frame up front. This importer never submits missing normals.
    for state,(number,indices,*_) in spec['clips'].items():
        clip=sources[number];lookup={row['frame']:row for row in clip['frames']}
        for i in indices:
            if i not in lookup or not Path(lookup[i]['normal']).is_file():raise ValueError(f'{kind}/{state}: uncached normal at source frame {i}')
    stage=ROOT/'.local/ready-roster-import'/kind;stage.mkdir(parents=True,exist_ok=True)
    decoded={};provenance=[];base_scale=None
    normal_cell=(core.CELL,core.ORIGIN)
    for state,(number,indices,fps,loop,source_height) in spec['clips'].items():
        clip=sources[number];path=Path(clip['source'])
        if number not in decoded:
            if hashlib.sha256(path.read_bytes()).hexdigest()!=clip['source_sha256']:raise ValueError('Source video changed: '+str(path))
            decoded[number]=load(path)
        video=decoded[number];lookup={row['frame']:row for row in clip['frames']}
        # Size and ground from a standing frame; clips that open crouched name one in scale_frames.
        ref=spec.get('scale_frames',{}).get(state,0)
        first=silhouette(video[ref],spec.get('pockets',False));foot=ground(first,video[ref])
        if base_scale is None:
            y,x=np.where(first);base_scale=spec['height']/float(foot[1]-y.min())
        scale=base_scale*spec['source_height']/source_height
        if spec.get('auto_scale'):
            yy,xx=np.where(first);scale=spec['height']/max(1.0,float(foot[1]-yy.min()))
        core.CELL,core.ORIGIN=core.WIDE if state.startswith('death') or state=='burning' else normal_cell
        masks={}
        if spec.get('auto_scale'):
            bounds=[]
            for i in indices:
                masks[i]=silhouette(video[i],spec.get('pockets',False))
                if state in spec.get('mask_edits',{}):masks[i]=spec['mask_edits'][state](video[i],masks[i])
                yy,xx=np.where(masks[i])
                bounds.append(((xx.min()-foot[0])*scale,(yy.min()-foot[1])*scale,(xx.max()-foot[0])*scale,(yy.max()-foot[1])*scale))
            left=min(b[0] for b in bounds);top=min(b[1] for b in bounds);right=max(b[2] for b in bounds);bottom=max(b[3] for b in bounds)
            core.ORIGIN=(int(np.ceil(-left))+8,int(np.ceil(-top))+8)
            core.CELL=(int(np.ceil(right-left))+18,int(np.ceil(bottom-top))+18)
        art=Image.new('RGBA',(core.CELL[0]*len(indices),core.CELL[1]));normal=Image.new('RGBA',art.size)
        anchors=[];clipped=0
        for slot,i in enumerate(indices):
            frame=video[i];rgb=np.asarray(frame)
            key=hashlib.sha256(rgb.tobytes()).hexdigest()[:24]
            if key!=lookup[i]['key']:raise ValueError(f'Frame/normal mismatch: {kind}/{state}/{i}')
            # H3 pads clip ends with the calibration swatch (a large pure-green T from proxy-grip.png); never ship it.
            if int(((rgb[:,:,1]>200)&(rgb[:,:,0]<60)&(rgb[:,:,2]<60)).sum())>2000:raise ValueError(f'Calibration swatch in selected frame: {kind}/{state}/{i}')
            alpha=masks[i] if i in masks else silhouette(frame,spec.get('pockets',False))
            # Optional per-state cleanup (spec['mask_edits'][state](frame, mask) -> mask), e.g. edge-clipped hair.
            if i not in masks and state in spec.get('mask_edits',{}):alpha=spec['mask_edits'][state](frame,alpha)
            # Floor shadow pixels below the standing contact plane never become part of the actor.
            if not spec.get('auto_scale'):alpha[max(0,int(foot[1])+2):]=False
            if not alpha.any():raise ValueError(f'Empty subject: {kind}/{state}/{i}')
            n=np.asarray(Image.open(lookup[i]['normal']).convert('RGB')).astype(np.float32)/127.5-1
            n=core.extend(moge_normals.unit(n),alpha)
            tile,m=core.place(rgb,alpha,scale,foot);solid=tile[:,:,3]>0
            if kind in ['cop_female','swat_shield']:
                yy,xx=np.where(solid)
                if not state.startswith('death') and state!='burning' and yy.max()-yy.min()<spec['height']*.65:
                    raise ValueError(f'{kind}/{state}/{i}: missing body; standing silhouette is too short')
                if state!='burning' and alpha.sum()<first.sum()*.32:
                    raise ValueError(f'{kind}/{state}/{i}: missing body; foreground area collapsed')
            if solid[0].any() or solid[-1].any() or solid[:,0].any() or solid[:,-1].any():clipped+=1
            art.paste(Image.fromarray(tile),(slot*core.CELL[0],0));normal.paste(Image.fromarray(core.encode(n,m,solid)),(slot*core.CELL[0],0))
            h=spec['height'];anchors.append({'head':[h*.16,-h*.8],'eye':[h*.22,-h*.72],'eye_far':[h*.12,-h*.72],
                'chest':[0,-h*.42],'hand_n':[h*.25,-h*.4],'hand_f':[-h*.2,-h*.35],'muzzle':[h*.42,-h*.55]})
            if spec.get('ranged') and state in ['attack','shoot','aim']:
                yy,xx=np.where(solid);region=(yy>core.ORIGIN[1]-h*.8)&(yy<core.ORIGIN[1]-h*.25)
                if region.any():
                    right=xx[region].max();edge_y=yy[region&(xx>=right-2)]
                    anchors[-1]['muzzle']=[int(right-core.ORIGIN[0]),float(np.median(edge_y)-core.ORIGIN[1])]
            anchors[-1].update(spec.get('anchor_overrides',{}).get(state,{}))
        if clipped:raise ValueError(f'{kind}/{state}: {clipped} output tiles clipped; enlarge cell before import')
        art.save(stage/f'{kind}_{state}.png');normal.save(stage/f'{kind}_{state}_n.png')
        meta={'format':'enemy-edited-clip-v1','native':True,'kind':kind,'animation':state,'frame_width':core.CELL[0],'frame_height':core.CELL[1],
            'frame_count':len(indices),'fps':fps,'holds':[1]*len(indices),'origin':list(core.ORIGIN),'anchors':anchors,'loop':loop,'normal_mode':'moge-2',
            'source_clip':clip['id'],'source_video':str(path),'source_sha256':clip['source_sha256'],'source_frames':indices,
            'normal_frame_keys':[lookup[i]['key'] for i in indices]}
        if kind=='cop_female' and state=='attack':meta['hit_frames']=[9,24]
        if state=='attack' and spec.get('hit_frames'):meta['hit_frames']=spec['hit_frames']
        if state in spec['notes']:meta['import_note']=spec['notes'][state]
        (stage/f'{kind}_{state}.json').write_text(json.dumps(meta,indent=2))
        provenance.append({'state':state,'source':clip['id'],'frames':len(indices),'note':spec['notes'].get(state,'')})
        print(kind,state,len(indices),'matched MoGe frames',flush=True)
    core.CELL,core.ORIGIN=normal_cell
    target=ROOT/'godot/art/enemies'/kind;backup=ROOT/'.local/art-backups'/('before-ready-roster-'+kind)
    if target.exists() and not backup.exists():shutil.copytree(target,backup)
    target.mkdir(parents=True,exist_ok=True)
    for state in spec['clips']:
        for suffix in ['.png','_n.png','.json']:
            name=f'{kind}_{state}{suffix}';shutil.copy2(stage/name,target/name)
    register_clips(kind,spec['clips'])
    (stage/'import-report.json').write_text(json.dumps(provenance,indent=2))
    print('INSTALLED',kind,flush=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('kinds',nargs='*',choices=list(SPECS));args=parser.parse_args()
    for kind in args.kinds or SPECS:build(kind)
