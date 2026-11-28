"""Coherent MiniMax 360-degree modular views guided by the supplied 3D assets."""
from pathlib import Path
import shutil
import argparse
import av
from PIL import Image
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient

ROOT=Path(__file__).resolve().parents[2]
PACK=ROOT/'export/comfyui/noir-pipeline/turntables'
STATE=ROOT/'.local/noir-turntables'
PARTS={
 'full-body':('984-noir-full-turntable',ROOT/'export/comfyui/noir-pipeline/references/scientist-gray-v1.png','one complete mad scientist, with head coat legs boots, right hand gripping the green calibration pistol and left hand empty'),
 'torso':('980-noir-torso-turntable',ROOT/'export/comfyui/noir-pipeline/layered-body/references/upper-body-master.png','head hair neck black goggles and entire armless white coat body, no arms or legs'),
 'legs':('981-noir-legs-turntable',ROOT/'export/comfyui/noir-pipeline/layered-body/references/lower-body-master.png','pelvis trousers both legs and both boots only; no upper body'),
 'grip':('982-noir-grip-turntable',ROOT/'export/comfyui/noir-pipeline/isolated-arms/references/grip-master.png','one isolated illustrated white sleeve and gray hand holding the SAME rigid green calibration pistol'),
 'offhand':('983-noir-offhand-turntable',ROOT/'export/comfyui/noir-pipeline/isolated-arms/references/offhand-master.png','one isolated illustrated white sleeve and gray empty open hand; no held object')}


class PriorityClient(PersistentClient):
    def post(self,path,value):return super().post(path,{**value,'front':True} if path=='/prompt' else value)


def main():
    p=argparse.ArgumentParser();p.add_argument('--parts',nargs='+',default=list(PARTS));p.add_argument('--submit',action='store_true');p.add_argument('--appearance-only',action='store_true');p.add_argument('--flat-guide',action='store_true');args=p.parse_args()
    refs=PACK/'references';refs.mkdir(parents=True,exist_ok=True);STATE.mkdir(parents=True,exist_ok=True)
    for file in ['queue-api-template.json','queue-workflow-template.json']:
        shutil.copy2(ROOT/'export/comfyui/noir-pipeline/isolated-arms'/file,PACK/file)
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for name in args.parts:
        ident,source,scope=PARTS[name]
        image=Image.open(source).convert('RGBA').resize((768,768),Image.Resampling.LANCZOS)
        bg=Image.new('RGBA',image.size,(22,29,40,255));bg.alpha_composite(image);bg.convert('RGB').save(refs/(name+'.png'))
        motion=refs/(name+('-360-flat-guide-v2.mp4' if args.flat_guide else '-360-guide.mp4'))
        if not args.appearance_only:
          with av.open(str(motion),'w') as output:
            stream=output.add_stream('libx264',rate=24);stream.width=stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
            for frame in sorted((STATE/name/('flat-guide-frames' if args.flat_guide else 'guide-frames')).glob('*.png'))[:120]:
                with Image.open(frame) as im:
                    for packet in stream.encode(av.VideoFrame.from_image(im.convert('RGB'))):output.mux(packet)
            for packet in stream.encode():output.mux(packet)
        palette={
            'full-body':'White hair and coat, black shirt and round black goggles, pale-gray skin, charcoal trousers, black boots. Only the calibration pistol is green. The character keeps a steady waist-level ready pose throughout.',
            'torso':'White hair and white coat, black shirt and black goggle lenses, pale-gray face. Keep the lenses opaque and free of drawn reflections.',
            'legs':'Charcoal trousers and black boots, with only broad neutral-gray highlight planes.',
            'grip':'White cloth sleeve, neutral-gray fingers, black outlines. Only the held calibration pistol remains solid green. The cuff is plain white cloth with no accessories.',
            'offhand':'White cloth sleeve, neutral-gray human fingers, black outlines. Plain white cloth cuff, uninterrupted sleeve, bare wrist and empty palm. The complete image is strictly grayscale. No accessories or additions.'}[name]
        prompt=f'''subject_definitions:
<Subject 1> is the exact illustrated modular scientist part in <Picture 1>: {scope}. <Video 1> is a rigid 3D turntable reference of the same part. <Picture 2> is a neutral calibration swatch.

summary:
[reference generation] A single complete 360-degree character-part turntable, five seconds, fixed camera.

retention_analysis:
<Picture 1>: fully_preserved - exact graphic noir identity, proportions, silhouette, clothing and grayscale palette.
<Video 1>: partially_preserved - only the uninterrupted rotation, viewing direction, occlusion, depth and constant rigid proportions. Do NOT copy 3D mesh artifacts, texture stretch, gray side walls, poor reconstruction or extra detail.

detailed_description:
Rotate the entire isolated part smoothly through EXACTLY ONE complete 360-degree revolution around its upright vertical axis. Follow the direction and uniform speed of Video 1 from the first frame to the last. Show genuine side and back views, not a face following the camera. Complete a full revolution and return to the exact starting view at the end. No pose changes or independent limb movement: this is a RIGID model-sheet turntable, not walking. Camera fixed, no zoom, pan or orbit; the object itself turns. Keep constant size, identity, shape and center position. Everything stays inside canvas throughout. No new parts appear. The subject contains ONLY {scope}.
Exact flat graphic illustration matching Picture 1: large near-black ink shadow planes, clean bold outlines, minimal interior lines. {palette} Flat broad shapes. No texture, gradients, realistic shading, baked lighting, text or effects. Empty uniform dark blue-gray background.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        if args.appearance_only:
            if name!='full-body':raise ValueError('Appearance-only turntable currently scopes the approved complete scientist.')
            prompt='''subject_definitions:
<Subject 1> is the complete illustrated mad scientist in <Picture 1>. <Picture 2> is a neutral background swatch.

summary:
[reference generation] Clean full-body 360-degree character turnaround for a game model sheet.

retention_analysis:
<Picture 1>: fully_preserved - exact character, anatomy, proportions, clothing silhouette, palette and relaxed pose.

detailed_description:
The SAME scientist stands in the exact relaxed pose from Picture 1, with both arms down naturally beside his coat and both hands relaxed. The complete character rotates steadily through ONE full 360-degree revolution in five seconds. Show the front, side, back and other side, returning to the original view at the end. Entire body turns together as one rigid figure. Fixed camera, constant size and planted ground height, no walking or gestures. Draw genuine side and rear views: the face must disappear naturally when his back is toward camera.
Keep the head, coat and legs exactly proportional to Picture 1 throughout. The pelvis and upper thighs remain INSIDE the coat silhouette, behind the coat panels. The coat overlaps and covers the upper legs exactly as in Picture 1. Compact hips and stocky short legs: never widen the trousers beyond the coat. Only the lower legs and boots emerge below the existing coat hem and opening. The coat keeps its original length and broad shape throughout the rotation. Both arms are correctly attached at the shoulders; natural human wrists and five relaxed fingers. Empty hands stay relaxed at their original hip height throughout.
Preserve the exact flat graphic noir illustration: broad white hair and coat planes, pale-gray skin, charcoal trousers, black boots and shirt, opaque round black goggles. Large hard black ink shadows, bold clean contours, minimal interior detail. Uniform dark blue-gray background. Everything stays inside frame. No added accessories, objects, text, effects, camera motion, texture or realistic shading.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        row={'id':ident,'seconds':5,'fps':24,'subject_reference':name+'.png','item_reference':'calibration.png','prompt':prompt}
        if not args.appearance_only:row['motion_reference']=motion.name
        rows.append(row)
        (PACK/(ident+'-prompt.txt')).write_text(prompt,encoding='utf-8')
    existing=q.read_json(PACK/'animation-queue-manifest.json') if (PACK/'animation-queue-manifest.json').exists() else []
    requested={r['id'] for r in rows};q.atomic_json(PACK/'animation-queue-manifest.json',[r for r in existing if r['id'] not in requested]+rows)
    jobs=q.prepare_jobs(PACK,rows,q.read_json(PACK/'queue-api-template.json'),q.read_json(PACK/'queue-workflow-template.json'),12,None,None,None,None)
    client=PriorityClient('http://127.0.0.1:8188');q.check_server(client,jobs)
    if args.submit:q.submit_jobs(client,list(reversed(jobs)),STATE)
    print('Prepared',len(jobs),'coherent 360-degree layer turntables at 12 steps.',flush=True)


if __name__=='__main__':main()
