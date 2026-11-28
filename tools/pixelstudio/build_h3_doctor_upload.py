"""Prepare the doctor's dedicated head-back neural-upload death; body motion only."""
import shutil
from pathlib import Path
import queue_h3_animations as q

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/doctor-neural-upload'
def main():
    base=ROOT/'export/comfyui/scientist-clone-relay'
    refs=OUT/'references';refs.mkdir(parents=True,exist_ok=True)
    for name in ['scientist-small.png','proxy-grip.png','source.png']:shutil.copy2(base/'references'/name,refs/name)
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(base/name,OUT/name)
    api=q.read_json(OUT/'queue-api-template.json');q.one_node(api,'BasicScheduler')[1]['inputs']['steps']=16;q.atomic_json(OUT/'queue-api-template.json',api)
    prompt='''subject_definitions:
<Subject 1> is the one original mad scientist in <Picture 1>.
<Picture 2> is calibration only.

summary:
[reference generation] One dramatic backward head tilt, kneeling hold, then final collapse.

retention_analysis:
<Picture 1>: fully_preserved - exact oversized head, bald crown, wild white side hair, white eyebrows, square black sunglasses, original face and teeth, white lab coat, burgundy shirt, dark trousers and brown shoes. Empty hands, exact original proportions, thick outlines and chunky pixel-art palette.
<Picture 2>: not_preserved.

detailed_description:
One complete scientist in the original three-quarter screen-right view. At 0.3 seconds his shoulders sag and both empty arms drop to his sides. Bend both knees and lower onto them by 0.8 seconds. Arch his upper back and throw his attached head backward, lifting his chin distinctly toward the sky and opening his mouth in a final gasp. Keep the sunglasses on his face. Hold this clear head-thrown-back kneeling pose from 1.1 to 2.6 seconds, with the top of his bald head exposed toward the sky. Then the torso goes limp, tips backward and settles onto the near side by 4.0 seconds. Hold the entire fallen body motionless from 4.2 through 5.0 seconds. The head remains attached to the neck, with two intact arms and two intact legs. Only this single body and its attached original clothing over a flat dark blue-gray backdrop; all surrounding space stays empty. Body motion only. Fixed camera, angle and scale, generous margins around the hair and complete fallen body. Crisp individual pixel-art frames.

overall_soundscape:
Silent.

non_diegetic_music:
N/A'''
    ident='561-doctor-neural-upload-death'
    (OUT/(ident+'-prompt.txt')).write_text(prompt+'\n',encoding='utf-8')
    q.atomic_json(OUT/'animation-queue-manifest.json',[{'id':ident,'seconds':5,'fps':24,'subject_reference':'scientist-small.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':prompt,'review_steps':16}])
    q.atomic_json(OUT/'sequence-plan.json',{'status':'Awaiting render review, MoGe and body import.','body':'head thrown back, kneeling upload hold, final collapse','effects':'Live neural_beam.gdshader supplies upload energy; none baked into body clip.','retiming':'Import kneel/head throw into 0.0–0.55s, hold exposed head during shader upload 0.55–1.25s, collapse into 1.25–1.65s before orbit cut.','head_tracking':'Record crown anchors per retained frame so upload follows the head instead of the old standing location.'})
    print('Prepared one doctor upload death at 16 steps.')

if __name__=='__main__':main()
