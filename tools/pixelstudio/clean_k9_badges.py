"""Track and replace the MTA badge in K9 videos using the approved blank-badge artwork. Keeps originals."""
from pathlib import Path
import json,sys,os,argparse,hashlib
import av,cv2,numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/pixelstudio'))
from review_h3_modular_batch import DEFAULT_BATCH

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--batch',type=Path,default=DEFAULT_BATCH)
parser.add_argument('--output',type=Path,default=ROOT/'export/comfyui/attack-dog/cleaned')
parser.add_argument('--shots')
args=parser.parse_args()
if args.output.resolve()==args.batch.resolve():parser.error('Choose a separate output directory to preserve original videos')
import queue_h3_animations as queue
rows=queue.select_rows(queue.read_json(ROOT/'export/comfyui/attack-dog/animation-queue-manifest.json'),args.shots,None)
ref=cv2.imread(str(ROOT/'export/comfyui/attack-dog/references/dog-before-unbranding.png'))
clean=cv2.imread(str(ROOT/'export/comfyui/attack-dog/references/dog.png'))
x0,y0,x1,y1=404,474,458,528
template=ref[y0:y1,x0:x1];replacement=clean[y0:y1,x0:x1]
mask=np.zeros(template.shape[:2],np.uint8);cv2.ellipse(mask,(26,26),(17,16),0,0,360,255,-1)
def variant(scale,angle):
 h,w=template.shape[:2];nw=round(w*scale);nh=round(h*scale)
 old=cv2.resize(template,(nw,nh),interpolation=cv2.INTER_NEAREST)
 new=cv2.resize(replacement,(nw,nh),interpolation=cv2.INTER_NEAREST)
 alpha=cv2.resize(mask,(nw,nh),interpolation=cv2.INTER_NEAREST)
 matrix=cv2.getRotationMatrix2D((nw/2,nh/2),angle,1.0)
 return cv2.warpAffine(old,matrix,(nw,nh),flags=cv2.INTER_NEAREST,borderMode=cv2.BORDER_REPLICATE),cv2.warpAffine(new,matrix,(nw,nh),flags=cv2.INTER_NEAREST,borderMode=cv2.BORDER_REPLICATE),cv2.warpAffine(alpha,matrix,(nw,nh),flags=cv2.INTER_NEAREST)

for row in rows:
 ident=row['id']
 folder=args.batch/ident;source=max(folder.glob('*_audio.mp4'),key=lambda p:p.stat().st_mtime_ns)
 dest=args.output/ident;dest.mkdir(parents=True,exist_ok=True)
 with av.open(str(source)) as vid:frames=[f.to_ndarray(format='bgr24') for f in vid.decode(video=0)]
 output=[];tracking=[];last=None
 for i,frame in enumerate(frames):
  gray=cv2.cvtColor(frame,cv2.COLOR_BGR2GRAY);height,width=gray.shape
  if last is None:
   region=(0,0,width,height);scales=np.arange(.6,1.31,.1);angles=[-10,0,10]
  else:
   px,py,pw,ph,scale,angle=last
   region=(max(0,px-55),max(0,py-55),min(width,px+pw+55),min(height,py+ph+55))
   scales=[max(.4,min(1.5,scale*s)) for s in [.96,1,1.04]];angles=[angle-8,angle,angle+8]
  sx,sy,ex,ey=region;search=gray[sy:ey,sx:ex];best=None
  for scale in scales:
   for angle in angles:
    old,new,alpha=variant(scale,angle);h,w=old.shape[:2]
    if h>search.shape[0] or w>search.shape[1]:continue
    scores=cv2.matchTemplate(search,cv2.cvtColor(old,cv2.COLOR_BGR2GRAY),cv2.TM_CCOEFF_NORMED)
    _,value,_,pos=cv2.minMaxLoc(scores)
    if best is None or value>best[0]:best=(value,pos[0]+sx,pos[1]+sy,w,h,scale,angle,new,alpha)
  score,x,y,w,h,scale,angle,new,alpha=best
  result=frame.copy()
  if score>=.60:
   patch=result[y:y+h,x:x+w]
   target=np.percentile(patch[alpha>0],75,axis=0)
   base=np.maximum(1,np.median(new[alpha>0],axis=0))
   shaded=np.clip(new.astype(np.float32)*(target/base),0,255).astype(np.uint8)
   patch[alpha>0]=shaded[alpha>0];last=(x,y,w,h,scale,angle)
  else:last=None
  tracking.append({'frame':i,'score':round(score,3),'box':[x,y,w,h],'angle':angle,'applied':score>=.60});output.append(result)
 path=dest/'cleaned_audio.mp4'
 with av.open(str(path),'w') as container:
  audio_input=av.open(str(source));audio_source=audio_input.streams.audio[0] if audio_input.streams.audio else None
  audio_out=container.add_stream_from_template(audio_source) if audio_source else None
  stream=container.add_stream('libx264',rate=24);stream.width=width;stream.height=height;stream.pix_fmt='yuv420p';stream.options={'crf':'15','preset':'fast'}
  for bgr in output:
   for packet in stream.encode(av.VideoFrame.from_ndarray(bgr,format='bgr24')):container.mux(packet)
  for packet in stream.encode():container.mux(packet)
  if audio_out:
   for packet in audio_input.demux(audio_source):
    if packet.dts is None:continue
    packet.stream=audio_out;container.mux(packet)
  audio_input.close()
 (dest/'tracking.json').write_text(json.dumps(tracking,indent=2))
 (dest/'provenance.json').write_text(json.dumps({'source':str(source),'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'frames':len(frames),'fps':24,'audio_preserved':bool(audio_source),'method':'AI-cleaned blank badge composited with per-frame template tracking, scale, rotation and local shading; original videos retained','unpatched_frames':[r['frame'] for r in tracking if not r['applied']]},indent=2))
 sheet=Image.new('RGB',(1152,432),'#24303b');d=ImageDraw.Draw(sheet)
 for j in range(6):
  i=round(j*(len(frames)-1)/5);x=j*192
  for row,seq in enumerate([frames,output]):
   sheet.paste(Image.fromarray(cv2.cvtColor(seq[i],cv2.COLOR_BGR2RGB)).resize((192,192)),(x,row*216+24));d.text((x+2,row*216+2),f'{"original" if row==0 else "clean"} {i}',fill='white')
 sheet.save(dest/'comparison.jpg')
 print(ident,'applied',sum(r['applied'] for r in tracking),'/',len(tracking),'min score',min(r['score'] for r in tracking),flush=True)
