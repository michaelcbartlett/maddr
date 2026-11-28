"""Commission illustrated holding and off-arm motion from colored joint videos."""
import shutil
from pathlib import Path
from PIL import Image
import queue_h3_animations as q
from noir_motion_guides import video
from noir_pipeline import STYLE, DEFAULT_ANIMATION_STEPS

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/noir-pipeline/guided-arms'

def main():
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    base=ROOT/'export/comfyui/scientist-modular'
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(base/name,OUT/name)
    template=q.read_json(OUT/'queue-api-template.json')
    q.one_node(template,'BasicScheduler')[1]['inputs']['steps']=DEFAULT_ANIMATION_STEPS
    q.atomic_json(OUT/'queue-api-template.json',template)
    shutil.copy2(ROOT/'.local/noir-directions/southeast-conditioning.png',refs/'scientist.png')
    shutil.copy2(base/'references/proxy-grip.png',refs/'proxy-grip.png')
    Image.new('RGB',(64,64),(22,29,40)).save(refs/'calibration.png')
    rows=[]
    for number,study in [(950,'hold-micro'),(951,'palm-push')]:
        motion='puppet-'+study+'.mp4';video(refs/motion,'southeast',study)
        prop=study=='hold-micro'
        action=('Raise the near foreground forearm from rest into the comfortable waist-to-chest-height pistol hold shown by the guide. Keep upper arm naturally attached. The illustrated hand wraps the green proxy handle: palm behind grip, fingers visibly curling around its front, thumb on its side. From 1.5 seconds onward hold this pose with only the tiny guide wrist variations. No large arm sweep.' if prop else 'Only the far empty off arm makes the guided short open-palm force-push gesture and recovers. Keep all five fingers attached, one palm, one forearm, natural elbow bending. The near arm stays at rest and empty.')
        prompt=f'''subject_definitions:
<Subject 1> is the scientist in <Picture 1>. <Picture 2> {'defines the rigid green calibration pistol' if prop else 'is an empty calibration swatch, never an object'}. <Video 1> is the colored stick-figure joint-motion reference, not final artwork.

summary:
[reference generation] Illustrated modular scientist {'holding and micro-aiming' if prop else 'off-arm palm push'}, following the exact guide.

retention_analysis:
<Picture 1>: fully_preserved - exact scientist identity, proportions, clean grayscale ink artwork and fixed three-quarter view. {STYLE}
<Picture 2>: {'fully_preserved - rigid proxy shape, scale and grip relation' if prop else 'not_preserved - empty calibration only'}.
<Video 1>: partially_preserved - transfer shoulder, elbow, wrist and finger movement and timing only. Do not render mannequin shapes or colors.

detailed_description:
{action}
Draw the character sleeves, skin, hands and fingers in the SAME illustrated style as Picture 1. Never substitute 3D cylinders, geometric hands, mannequin pieces or mechanical arms. Maintain clean sleeve-to-arm joins and visible grip contact. Hand, wrist and proxy move together without sliding or detached parts.
Body, head, hips, legs, feet and nonacting arm stay still. Fixed source camera, zoom, scale and framing. Full hair, boots, fingers and prop remain inside generous canvas margins. Flat dark blue-gray backdrop. Only the proxy may be green; no colored skin or clothing. No firing effects, rays, flashes, particles, lighting reflections, text, blur or ghosting. The game supplies the modular weapon separately after calibration-prop removal and exact MoGe processing.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
        ident=f'{number}-noir-guided-{study}'
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':'scientist.png',
                     'item_reference':'proxy-grip.png' if prop else 'calibration.png','motion_reference':motion,'prompt':prompt})
        (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
    q.atomic_json(OUT/'animation-queue-manifest.json',rows)
    q.atomic_json(OUT/'pipeline-contract.json',{'visible_character':'H3 illustrated body and limbs',
        'guide':'colored stick figure with joint coordinates','normals':'exact reviewed H3 frames through MoGe',
        'weapon':'3D ink-shaded components aligned to extracted proxy grip',
        'procedural_geometry_arms':'rejected; not the production approach','queue_next':'review holding first, then reference its accepted ready pose for recoil'})
    print('Prepared two guided illustrated-arm tests. No jobs queued.')

if __name__=='__main__':main()
