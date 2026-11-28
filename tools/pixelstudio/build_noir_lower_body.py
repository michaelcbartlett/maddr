"""First isolated pelvis-and-legs walk pilot; keep the torso out of locomotion."""
from pathlib import Path
import math
import shutil
import av
from PIL import Image,ImageDraw
import queue_h3_animations as q

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/lower-body-pilot'


def main():
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True)
    base=ROOT/'export/comfyui/noir-pipeline/isolated-arms'
    for name in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(base/name,PACK/name)
    image=Image.open(ROOT/'godot/art/noir-layered-doctor/lower-body.png').convert('RGBA')
    bg=Image.new('RGBA',(768,768),(22,29,40,255));bg.alpha_composite(image)
    bg.convert('RGB').save(refs/'lower-body.png')
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    with av.open(str(refs/'lower-body-walk.mp4'),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p'
        for i in range(120):
            frame=Image.new('RGB',(768,768),'#161d28');d=ImageDraw.Draw(frame)
            for sign,offset,color in [(-1,math.pi,'#683d96'),(1,0,'#e45f22')]:
                phase=i/24*math.tau*1.2+offset
                hip=(384+sign*48,425)
                ankle=(384+sign*53+math.sin(phase)*48,700-max(0,math.cos(phase))*32)
                dx,dy=ankle[0]-hip[0],ankle[1]-hip[1];dist=math.hypot(dx,dy)
                bend=math.sqrt(max(0,150**2-dist**2/4))
                knee=((hip[0]+ankle[0])/2+dy/dist*bend,(hip[1]+ankle[1])/2-dx/dist*bend)
                d.line([hip,knee,ankle],fill=color,width=48)
                for x,y in [hip,knee,ankle]:d.ellipse((x-24,y-24,x+24,y+24),fill=color)
                d.line([ankle,(ankle[0]+52,ankle[1]+8)],fill=color,width=35)
            d.rounded_rectangle((310,400,460,450),radius=12,fill='#246fae')
            for packet in stream.encode(av.VideoFrame.from_image(frame)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)
    prompt='''subject_definitions:
<Subject 1> is ONLY the isolated pelvis, trousers, two legs and boots in <Picture 1>. <Video 1> is the colored joint motion reference. <Picture 2> is a neutral swatch.

summary:
[reference generation] Paired lower-body walk loop, southeast view, fixed waist socket.

retention_analysis:
<Picture 1>: fully_preserved - exact graphic grayscale trousers and boots, fixed proportions and outline.
<Video 1>: partially_preserved - leg joint motion, foot placement and timing only; ignore diagram colors.

detailed_description:
Animate ONLY the illustrated lower-body costume layer. Waist stays pinned at the same screen position. Two alternating steps walking in place, both boots lift and plant naturally, knees bend, leg lengths constant. Preserve the starting southeast camera view and same scale. Clean repeatable walk loop. Both complete boots remain inside frame. No sliding, floating, duplicated limbs or texture shimmer. Broad charcoal planes and hard black ink shadows, few large angular folds. No head, torso, coat, arms, hands, weapon or full person appears. Empty uniform dark blue-gray background. No camera movement, effects, light changes or text.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
    q.atomic_json(PACK/'animation-queue-manifest.json',[{'id':'954-noir-isolated-lower-walk','seconds':5,'fps':24,
        'subject_reference':'lower-body.png','item_reference':'calibration.png','motion_reference':'lower-body-walk.mp4','prompt':prompt}])
    print('Prepared one 12-step isolated-leg pilot; no jobs submitted.')


if __name__=='__main__':main()
