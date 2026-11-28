"""Claymation style pilot: base cop, detective and Doctor in the clay look. Never queues.

The cop and detective are keyed off a chroma-green backdrop (navy uniforms collide with the old
dark blue-gray key). The Doctor stays on the established dark blue-gray backdrop, because his arm
studies locate the grip from the green calibration pistol, and a green backdrop would hide it.
His sweeps keep the validated straight-arm instructions word for word (only the style lines change)
but use guides refitted to his own shoulder pivots and shorter arms.

Build with ComfyUI's Python: python tools/pixelstudio/build_h3_clay_pilot.py
"""
from pathlib import Path
import json
import shutil
import numpy as np
from PIL import Image
from build_h3_sprite_pack import PACK
import build_h3_straight_arm_studies as straight
import queue_h3_animations as queue

OUT=PACK.parent/'clay-pilot'
REFS=OUT/'references'
SOURCES=OUT/'sources'
DOCTOR_BACKDROP=(20,32,43)        # the guide videos' #14202b, also what review_h3_modular_batch.matte keys
CLEAN=('No sparks, stars, smoke, dust, speed lines, glow, flashes, muzzle flash, bullets, impact marks or particles '
       'of any kind; the game adds effects. Any weapon is an inert prop that never emits anything.')
SOLID='He stays exactly in place horizontally; the game moves him. '
CLAY_FRAMES=('Claymation stop-motion puppet in every frame: matte plasticine with the same sculpt, fingerprints and '
             'tool marks as <Picture 1>. The clay texture stays fixed to the surfaces; it never crawls, boils, '
             're-sculpts or changes between frames. Soft even neutral studio light as in <Picture 1>, no rim light, '
             'no coloured light, no depth of field.')
GREEN_SCREEN=('Flat uniform pure chroma-key green background, exactly the green of <Picture 1>, perfectly even with '
              'no gradient, vignette, floor or shadow. No green light spill or green reflections on the character.')


def green_key(path):
    """Alpha from green dominance, with despill, so a uniform backdrop can be re-laid exactly."""
    rgb=np.asarray(Image.open(path).convert('RGB')).astype(float)
    r,g,b=rgb[...,0],rgb[...,1],rgb[...,2];excess=g-np.maximum(r,b)
    alpha=np.clip(1-(excess-25)/60,0,1)
    rgb[...,1]=np.where(g>np.maximum(r,b),np.maximum(r,b),g)
    backdrop=tuple(int(v) for v in np.median(np.asarray(Image.open(path).convert('RGB'))[:40,:40].reshape(-1,3),axis=0))
    figure=Image.fromarray(np.dstack([rgb,alpha*255]).astype(np.uint8),'RGBA')
    return figure.crop(figure.getbbox()),backdrop


def place(figure,backdrop,path,height,ground,center=384):
    """Figure on one exact backdrop colour; hard alpha so no fringe tint survives."""
    figure=figure.resize((round(figure.width*height/figure.height),height),Image.Resampling.LANCZOS)
    a=np.asarray(figure).copy();a[...,3]=np.where(a[...,3]>=128,255,0);figure=Image.fromarray(a)
    canvas=Image.new('RGBA',(768,768),backdrop+(255,))
    canvas.alpha_composite(figure,(center-figure.width//2,ground-height))
    canvas.convert('RGB').save(path)
    return {'height':height,'ground':ground,'size':figure.size}


def enemy_prompt(who,retained,hold,summary,action,extra=CLEAN):
    return f'''subject_definitions:
<Subject 1> is the claymation {who} puppet in <Picture 1>, exactly as sculpted there.
<Picture 2> is a color swatch only. Its object must NOT appear.

summary:
[reference generation] {summary}

retention_analysis:
<Picture 1> (character appearance): fully_preserved - {retained}, matte plasticine material, fingerprints and sculpt detail, palette, proportions and scale.
<Picture 2> (swatch): not_preserved - never show it.

detailed_description:
One {who}, full body, three-quarter SCREEN-RIGHT-facing view in every frame, seen from the slightly elevated game camera of <Picture 1>. {hold}

{action}

{extra}

Keep the same face, expression style, costume details, prop size, limb lengths, head size and body scale in every frame. No extra limbs, fingers or objects. No turning to face the camera.

Locked orthographic-style camera, identical position, zoom and framing. Full body always inside the frame with margin. No pan, orbit, cuts, crossfades or reframing. {GREEN_SCREEN} {CLAY_FRAMES} Sharp individual frames, no motion blur, ghost trails, frame blending, text or logos.

overall_soundscape:
Silent. No speech, sound effects or music.

non_diegetic_music:
N/A'''


COP=('stocky ordinary build, navy peaked cap with a gold shield cap badge and gold button, heavy brown eyebrows, '
     'thick brown moustache, stubble, navy short-sleeved uniform shirt with gold buttons, gold shield badge and round '
     'star shoulder patch, brown duty belt with two pouches and a silver buckle, black gloves, navy trousers, '
     'brown lace-up boots, one dark wooden nightstick')
COP_HOLD='He holds the one wooden nightstick in his near hand, on the screen-left side, for the whole shot; the far hand stays an empty gloved fist.'
DET=('brown fedora with a black band, messy brown hair, X-shaped cheek scar, thick scowling eyebrows, stubble, tan '
     'double-breasted trench coat with turned-up collar, cuff straps and buttons, white shirt, dark red tie, gold '
     'badge on a neck chain, brown belt with a silver buckle, dark trousers, brown shoes, one blue-steel revolver')
DET_HOLD='He holds the one revolver in his far hand, on the screen-right side, for the whole shot; the near hand stays empty.'
SMALL='He is drawn small with wide empty space around him and stays that size; every piece stays fully inside the frame. '
GORE=('Cartoon claymation gore only: every wound, tear and drip is thick sticky dark-red PLASTICINE, the same matte '
      'modelling clay as his body - stretchy red clay strands and a few fat red clay lumps that stay attached to him or '
      'drop straight down and stay still. NO liquid of any kind: no blood, no droplets, no spray, no splashes, no mist, '
      'nothing flying away through the air. No organs or realistic bones. No sparks, smoke, dust or flashes; the game '
      'adds its own splatter.')
AIM='He aims the revolver straight ahead toward screen-right with his far arm extended and level, eyes along the barrel. '

SHOTS=[
 ('701-clay-cop-idle','cop','A seamless looping idle.',SOLID+'He stands guard, breathing slowly. Shoulders rise and fall, the nightstick bobs slightly, one eyebrow twitches, the moustache twitches once. Feet planted. First and last frames match.'),
 ('702-clay-cop-walk','cop','A seamless looping walk cycle in place.',SOLID+'A heavy, grumpy patrol walk at an even pace, about one full stride per second. Clear alternating planted boots, knees bending, the free arm swinging opposite the legs, the nightstick bobbing at his side. Head stays level.'),
 ('703-clay-cop-strike','cop','A single powerful nightstick strike, repeated three times.',SOLID+'At 0.40, 2.00 and 3.60 seconds: raise the nightstick high behind his head in 0.20 seconds and hold the wind-up for 0.15; swing it down hard toward screen-right in 0.10, stepping forward on the front boot; hold the follow-through low and forward for 0.15; recover to neutral in 0.45. The nightstick stays rigid and full length.'),
] + [
 # Claymation deaths: the clay itself squashes, tears, melts and bakes. The game still adds its own
 # splatter, stains and pools, so the clips keep every piece attached or resting inside the frame.
 (ident,'cop-small',summary,SMALL+action,GORE) for ident,summary,action in [
 ('704-clay-cop-death-squish','A single claymation defeat falling backward.','Neutral until 0.4. A hard hit lands on his chest from screen-right: a deep thumb-print dent squashes into the clay there and a thick lump of red clay bulges out of it, staying attached. He tips stiffly backward toward screen-left and lands flat on his back by 1.2; on impact his soft clay body squishes flatter and spreads, the head dents, one boot wobbles. The cap and nightstick land beside him. From 2.0 he lies completely still.'),
 ('705-clay-cop-death-pop','A single claymation defeat coming apart.','Neutral until 0.4. A heavy blow from screen-right: at 0.6 he pops apart at the joints into a few big chunky clay pieces - head with cap and moustache, both arms, torso and legs - with stretchy strands of red clay goo between them. The pieces tumble a short way toward screen-left, bounce once, and settle on the floor by 2.2, each still recognisable, red clay goo at every torn edge. From 2.4 nothing moves.'),
 ('706-clay-cop-death-melt','A single claymation meltdown.','Neutral until 0.4. Poisoned: he clutches his belly, his face sags, and from 1.0 he slumps and melts from the top down, the clay softening and running, uniform colours swirling into a lumpy navy, tan and red clay puddle. By 3.5 only a flat clay puddle remains with his cap, badge, moustache and nightstick half sunk on top. From 3.8 it is completely still.'),
 ('707-clay-cop-death-pancake','A single claymation flattening.','Neutral until 0.4. An enormous impact from directly above: at 0.6 he is squashed flat into a round clay pancake in one frame. The pancake is NO WIDER than one and a half times his shoulders and stays in the middle of the frame, his face, moustache, boots, hands and cap brim pressed flat into it like a cookie. A thin rim of red clay squeezes out around the edge and stays attached. The pancake wobbles twice like jelly and is completely still from 1.6. Nothing flies off.'),
 ('708-clay-cop-death-baked','A single claymation burn-out.','Neutral until 0.4. Small flames catch on his cap, shoulders and boots and he flails on the spot. From 1.2 the heat bakes his clay: it darkens to charred brown-black, stiffens and cracks like fired pottery while the flames shrink and go out by 2.4. At 2.8 he freezes rigid, then crumbles into a pile of charred clay chunks with the cap on top by 3.6. From 3.8 nothing moves.'),
 ('710-clay-cop-death-radiation','A single claymation radiation meltdown down to the skeleton.','Neutral until 0.4. Irradiated: his clay skin and uniform blister into bubbling sickly-yellow lumps and from 1.0 the outer clay softens, sags and slides off him in heavy drooping sheets, pooling around his boots as a lumpy tan, navy and red clay puddle. By 2.6 a complete cartoon skeleton sculpted from smooth bone-white plasticine stands where he was, still wearing the cap, the moustache stuck to its skull. It looks down at itself, its jaw drops, and at 3.4 it collapses into a neat pile of white clay bones on top of the puddle with the cap on top. From 4.0 nothing moves. No green anywhere: no green glow, slime or tint.'),
 ('709-clay-cop-death-headpop','A single claymation head pop.','Neutral until 0.4. A shot hits his head from screen-right: at 0.5 the clay head pops off with a stretchy red clay strand, flies up and lands upright on the floor beside him with a squish by 1.3, still wearing the cap, eyes blinking once. The headless body wobbles, sits down hard, and topples sideways by 2.2, red clay goo at the neck. From 2.6 nothing moves.'),
 ]] + [
 ('711-clay-det-idle','det','A seamless looping relaxed idle.',SOLID+'He stands with the revolver held low beside his leg, breathing slowly, coat hem swaying slightly, glancing sideways once under the hat brim. Feet planted. First and last frames match.'),
 ('712-clay-det-aim-walk','det','A seamless looping walk in place while aiming.',SOLID+AIM+'He advances with careful short steps, about one stride per second, knees bent, the aiming arm and revolver perfectly level and steady, coat swaying. Head and gun stay at the same height.'),
 ('714-clay-det-aim-sweep','det','A slow full aiming sweep.',SOLID+'Feet and hips stay planted. His far arm stays fully extended and straight, the revolver gripped firmly at the end of it, and only the shoulder rotates; his head tilts with it so his eyes always look along the barrel. 0.0-0.5 hold pointing steeply DOWN toward screen-right and the floor. 0.5-4.3 sweep slowly and evenly up through level to pointing steeply UP toward the upper right. 4.3-5.0 hold. The elbow never bends and the revolver never comes back toward his face.'),
 ('713-clay-det-shoot','det','A level revolver recoil, repeated three times.',SOLID+AIM+'At 0.75, 2.25 and 3.75 seconds a quick kick: the barrel jumps up about twenty degrees, the elbow bends, the shoulder rocks back, hat brim and coat hem jolt; everything settles to exactly the same level aim within 0.45 seconds.'),
]


FLAMES='Flames stay small and attached to him. NO smoke clouds, loose embers or separate floating flames.'
def _status_rows(n,who,hat,prop):
    """Shared hurt and status set for a foot officer; adapted from the approved pixel prompts."""
    rows=[
     ('hurt','A quick cartoon flinch, three times.',SOLID+f'At 0.40, 1.95 and 3.50 seconds: his head jerks back, eyes squeeze shut, teeth clench, chest caves, shoulders jump and the front boot lifts; he holds it briefly and settles back to neutral. He is alone; nothing touches him. He keeps hold of the {prop} and his {hat}.'),
     ('stunned','A seamless looping dazed stun.',SOLID+f'Dizzy on his feet: head rolling in slow circles, eyes crossed and half closed, {hat} tilted, knees loose, body swaying left and right, {prop} hanging limp by his leg. Feet planted. First and last frames match.'),
     ('frozen','Being frozen stiff.',SOLID+'Neutral until 0.4. He shivers violently, hugging himself with the near arm, teeth clenched, until 1.2, then snaps rigid with wide eyes. From 1.4 to 5.0 he does not move at all.'),
     ('sick','A seamless looping sickness.',SOLID+f'Poisoned: hunched over holding his belly with the near hand, cheeks puffed, skin slightly yellow, swaying and gagging in slow waves, {prop} drooping. Feet planted. First and last frames match.'),
     ('hypnotized','A seamless looping mind-controlled walk in place.',SOLID+f'A stiff zombie-like walk in place: wide blank staring eyes, mouth slack, near arm stretched straight out toward screen-right, {prop} lowered, slow even steps. Head level.'),
     ('burning','A seamless looping panic while on fire.',SOLID+f'In every frame after 0.3 small orange clay flames burn on his {hat}, shoulders and boots. He flails both arms, mouth open shouting, hopping from foot to foot on the spot, {prop} still in one hand. The flames flicker but stay the same size and attached to the same places; his face stays visible.'),
    ]
    out=[]
    for k,(state,summary,action) in enumerate(rows):
        row=(f'{n+k}-clay-{who}-{state}',who,summary,action)
        out.append(row+((FLAMES,) if state=='burning' else ()))
    return out
def _death_rows(n,who,hat):
    """The clay death set, as approved on the cop (704, 706, 708, 710)."""
    rows=[
     ('death-squish','A single claymation defeat falling backward.',f'Neutral until 0.4. A hard hit lands on his chest from screen-right: a deep thumb-print dent squashes into the clay there and a thick lump of red clay bulges out of it, staying attached. He tips stiffly backward toward screen-left and lands flat on his back by 1.2; on impact his soft clay body squishes flatter and spreads, the head dents, one boot wobbles. His {hat} lands beside him. From 2.0 he lies completely still.'),
     ('death-melt','A single claymation meltdown.',f'Neutral until 0.4. Poisoned: he clutches his belly, his face sags, and from 1.0 he slumps and melts from the top down, the clay softening and running, his colours swirling into one lumpy clay puddle. By 3.5 only a flat clay puddle remains with his {hat} half sunk on top. From 3.8 it is completely still.'),
     ('death-baked','A single claymation burn-out.',f'Neutral until 0.4. Small flames catch on his {hat}, shoulders and boots and he flails on the spot. From 1.2 the heat bakes his clay: it darkens to charred brown-black, stiffens and cracks like fired pottery while the flames shrink and go out by 2.4. At 2.8 he freezes rigid, then crumbles into a pile of charred clay chunks with the {hat} on top by 3.6. From 3.8 nothing moves.'),
     ('death-radiation','A single claymation radiation meltdown down to the skeleton.',f'Neutral until 0.4. Irradiated: his clay skin and clothes blister into bubbling sickly-yellow lumps and from 1.0 the outer clay softens, sags and slides off him in heavy drooping sheets, pooling around his feet as a lumpy clay puddle. By 2.6 a complete cartoon skeleton sculpted from smooth bone-white plasticine stands where he was, still wearing the {hat}. It looks down at itself, its jaw drops, and at 3.4 it collapses into a neat pile of white clay bones on the puddle with the {hat} on top. From 4.0 nothing moves. No green anywhere.'),
    ]
    return [(f'{n+k}-clay-{who}-{state}',who+'-small',summary,SMALL+action,GORE) for k,(state,summary,action) in enumerate(rows)]
SHOTS+=[
 ('731-clay-cop-run','cop','A seamless looping run cycle in place.',SOLID+'An angry chase run leaning well forward, about two full strides per second. Knees high, boots kicking up behind, the free arm pumping, the nightstick raised by his shoulder ready to swing. The cap stays on.'),
 ('732-clay-cop-stagger','cop','A cartoon stagger to one knee and recovery, twice.',SOLID+'At 0.40 and 2.75 seconds: he doubles over at the waist, makes a tiny backward hop with both boots, drops onto one knee with the near hand on the floor, shakes his head slowly, then stands back up to neutral. Cap and nightstick stay with him. He is alone; nothing touches him.'),
]+_status_rows(733,'cop','cap','nightstick')+[
 ('741-clay-det-flee','det','A seamless looping panicked run in place.',SOLID+'A frightened all-out run toward screen-right, about two and a half strides per second, leaning far forward, the near hand clamping the fedora on his head, the revolver waving in the far hand, mouth open, coat streaming toward screen-left. Twice he glances back toward screen-left by turning only his head for a moment.'),
 ('742-clay-det-backpedal','det','A seamless looping backward walk in place while aiming.',SOLID+AIM+'He backs away from what he aims at: careful reversed steps, about one stride per second, knees bent, weight leaning back toward screen-left, the revolver level and steady toward screen-right, a worried scowl.'),
 ('743-clay-det-cornered','det','A cornered last-ditch shot, performed twice.',SOLID+'At 0.4 and 2.8 seconds: he skids to a stop, swings his shoulders toward screen-right, throws up the near arm to shield his face, squeezes his eyes shut and thrusts the revolver out; a small recoil kick 1.0 after the start; he flinches, then settles into a level aim.'),
]+_status_rows(744,'det','fedora','revolver')+_death_rows(751,'det','fedora')

DOCTOR_STYLE=[   # (pixel-art wording in the validated sweep prompt, clay replacement)
 ('<Picture 1> defines the scientist appearance and pixel-art style.','<Picture 1> defines the scientist appearance and claymation puppet style.'),
 ('identical scientist identity, face, hair, glasses, coat, burgundy shirt, trousers, shoes, colors and pixel style.',
  'identical scientist identity, face, swirling clay hair, black goggles, coat, burgundy shirt, trousers, shoes, colors and matte plasticine sculpt.'),
 ('Flat dark blue-gray background. Crisp individual pixel-art frames: no motion blur, interpolation ghosts, crosshatching or texture overlays.',
  'Flat uniform dark blue-gray background exactly as in <Picture 1>. '+CLAY_FRAMES+' Sharp individual frames: no motion blur, interpolation ghosts or texture overlays.'),
]


NEAR_OCCLUSION=('Respect head/hair occlusion where the rising arm passes behind them.',
    'The rising near arm stays IN FRONT of his face, goggles and hair the whole way up: as it passes the head it '
    'covers part of the face, still perfectly straight. Never bend the elbow or pull the hand toward the face to get '
    'around the head.')


def doctor_prompt(text,side='far'):
    for old,new in DOCTOR_STYLE:   # approved takes 723/724 use the 37/38 occlusion wording unchanged
        assert old in text,old
        text=text.replace(old,new)
    return text


def doctor_body_prompt(summary,action,motion):
    video=('<Video 1> is a colored mannequin motion guide; transfer its leg motion and timing only.\n' if motion else '')
    keep='<Video 1> (motion): partially_preserved - leg motion, timing and fixed camera only. Ignore mannequin appearance and colors.\n' if motion else ''
    return f'''subject_definitions:
<Subject 1> is the claymation mad scientist puppet in <Picture 1>.
<Picture 1> defines the scientist appearance and claymation puppet style.
<Picture 2> is a color swatch only. Its object must NOT appear.
{video}
summary:
[reference generation] {summary}

retention_analysis:
<Picture 1> (appearance): fully_preserved - bald dome, swirling grey clay hair, bushy white brows, black square goggles, big ears and nose, toothy smirk, cream lab coat with grey buttons and pockets, burgundy shirt, dark trousers, glossy brown boots, matte plasticine sculpt, proportions and scale.
<Picture 2> (swatch): not_preserved - never show it.
{keep}
detailed_description:
The same three-quarter SCREEN-RIGHT-facing scientist throughout, from the slightly elevated game camera of <Picture 1>. He stays exactly in place horizontally; the game moves him. Both hands stay empty and open, arms hanging relaxed at his sides with natural elbows; no gestures, pointing or props.

{action}

No duplicated limbs, detached hands or extra props. No flashes, smoke, light effects, speech or text.

Camera locked: no cuts, orbit, tracking, zoom, pan, roll or reframing. Same body size and same right-facing view in every frame. Full body inside the frame with margin. Flat uniform dark blue-gray background exactly as in <Picture 1>. {CLAY_FRAMES} Sharp individual frames: no motion blur, interpolation ghosts or texture overlays.

overall_soundscape:
Silent. No dialogue, music or sound effects.

non_diegetic_music:
N/A'''


# The clay Doctor is a chunky puppet: shoulders wider and lower than the pixel scientist's and arms
# about a quarter shorter. A guide with the old mannequin's pivots and lengths would ask H3 to pivot
# from the wrong place or stretch his arms, so the sweep guides are refitted to his measured body
# (pixels on the 768 reference canvas). Same straight-elbow motion, timing and proxy as 37/38.
FIT={'near_shoulder':(300,355),'far_shoulder':(495,350),'upper':60,'fore':60,
     'near_rest':108,'far_rest':69,'head':(320,105,525,300),'torso':[(305,325),(500,325),(470,480),(335,480)],
     'pelvis':[(335,470),(470,470),(470,522),(335,522)],
     'legs':{'far':((440,515),(468,655)),'near':((360,515),(345,660))}}


def sweep_angle(t):
    """Degrees, screen space: 90 points down, -90 points up. Matches arm_pose('straight-sweep')."""
    return 90-180*max(0,min(1,(t-.5)/3.75))


def fitted_guide(side,path):
    import math
    import av
    from PIL import ImageDraw
    from build_h3_sprite_pack import PALETTE,endpoint
    records=[]
    with av.open(str(path),'w') as output:
        stream=output.add_stream('libx264',rate=24);stream.width=768;stream.height=768;stream.pix_fmt='yuv420p';stream.options={'crf':'12'}
        for index in range(120):
            t=index/24;im=Image.new('RGB',(768,768),DOCTOR_BACKDROP);d=ImageDraw.Draw(im);joints={}
            def capsule(name,a,b,width):
                d.line([a,b],fill=PALETTE[name],width=width);r=width/2
                for x,y in (a,b):d.ellipse((x-r,y-r,x+r,y+r),fill=PALETTE[name])
            def arm(which,angle,prop):
                shoulder=FIT[which+'_shoulder'];elbow=endpoint(shoulder,angle,FIT['upper']);wrist=endpoint(elbow,angle,FIT['fore'])
                capsule(which+'_upper_arm',shoulder,elbow,34);capsule(which+'_forearm',elbow,wrist,30)
                if prop:
                    a=math.radians(angle)
                    pts=[(wrist[0]+x*.9*math.cos(a)-y*.9*math.sin(a),wrist[1]+x*.9*math.sin(a)+y*.9*math.cos(a))
                         for x,y in [(-9,-36),(82,-36),(82,-10),(10,-10),(10,20),(-9,20)]]
                    d.polygon(pts,fill='#00ff00')
                d.ellipse((wrist[0]-17,wrist[1]-18,wrist[0]+17,wrist[1]+18),fill=PALETTE[which+'_hand'])
                d.ellipse((shoulder[0]-19,shoulder[1]-19,shoulder[0]+19,shoulder[1]+19),fill=PALETTE[which+'_shoulder'])
                joints[which]={'shoulder':list(shoulder),'elbow':list(elbow),'wrist':list(wrist)}
            angle=sweep_angle(t)
            arm('far',angle if side=='far' else FIT['far_rest'],side=='far')   # far arm behind everything
            for leg,(hip,ankle) in FIT['legs'].items():
                knee=((hip[0]+ankle[0])/2,(hip[1]+ankle[1])/2)
                capsule(leg+'_thigh',hip,knee,52);capsule(leg+'_shin',knee,ankle,44)
                d.rounded_rectangle((ankle[0]-28,ankle[1]-6,ankle[0]+52,ankle[1]+30),radius=10,fill=PALETTE[leg+'_foot'])
            d.polygon(FIT['pelvis'],fill=PALETTE['pelvis']);d.polygon(FIT['torso'],fill=PALETTE['torso'])
            d.rectangle((395,288,440,330),fill=PALETTE['neck'])
            arm('near',angle if side=='near' else FIT['near_rest'],side=='near')
            d.ellipse(FIT['head'],fill=PALETTE['head'])   # skull and hair occlude an overhead arm, as in 37/38
            s,e,w=[joints[side][k] for k in ['shoulder','elbow','wrist']]
            assert abs(math.dist(s,e)-FIT['upper'])<1e-6 and abs(math.dist(e,w)-FIT['fore'])<1e-6
            assert all(20<v<748 for v in w)
            records.append({'frame':index,'time':t,'elbow_degrees':180.0,'angle':angle,'joints':joints})
            if index==0:im.save(path.with_suffix('.png'))
            for packet in stream.encode(av.VideoFrame.from_image(im)):output.mux(packet)
        for packet in stream.encode():output.mux(packet)
    path.with_name(path.stem+'-joints.json').write_text(json.dumps(records,indent=1),encoding='utf-8')
    return {'side':side,'frames':len(records),'pivot':FIT[side+'_shoulder'],'arm_length':FIT['upper']+FIT['fore']}


def main():
    REFS.mkdir(parents=True,exist_ok=True)
    for name in ['queue-api-template.json','queue-workflow-template.json']:shutil.copy2(PACK/name,OUT/name)
    shutil.copy2(PACK/'references/proxy-grip.png',REFS/'proxy-grip.png')
    for stale in REFS.glob('puppet-walk*'):stale.unlink()
    guides=[fitted_guide(side,REFS/f'clay-doctor-{side}-sweep.mp4') for side in ['near','far']]
    report={}
    cop,green=green_key(SOURCES/'cop-clay-green.webp');report['cop']=place(cop,green,REFS/'clay-cop.png',500,690)
    det,green=green_key(SOURCES/'det-clay-green.webp');report['det']=place(det,green,REFS/'clay-det.png',500,690)
    # FIT was measured on this exact placement; keep height and ground in step with it.
    doctor,_=green_key(SOURCES/'doctor-clay-green.webp')
    report['doctor']=place(doctor,DOCTOR_BACKDROP,REFS/'clay-doctor.png',620,691)
    rows=[]
    report['cop_small']=place(cop,green,REFS/'clay-cop-small.png',330,640)
    report['det_small']=place(det,green,REFS/'clay-det-small.png',330,640)
    for ident,who,summary,action,*extra in SHOTS:
        text=(enemy_prompt('police officer',COP,COP_HOLD,summary,action,*extra) if who.startswith('cop')
              else enemy_prompt('detective',DET,DET_HOLD,summary,action,*extra))
        rows.append({'id':ident,'seconds':5,'fps':24,'subject_reference':f'clay-{who}.png','item_reference':'proxy-grip.png','motion_reference':None,'prompt':text})
    rows.append({'id':'721-clay-doctor-idle','seconds':5,'fps':24,'subject_reference':'clay-doctor.png','item_reference':'proxy-grip.png','motion_reference':None,
        'prompt':doctor_body_prompt('A seamless looping idle.','He breathes slowly, rocking very slightly on his heels, the clay hair swaying, a gleeful twitch of the smirk once. Arms stay relaxed at his sides. Feet planted. First and last frames match.',False)})
    rows.append({'id':'722-clay-doctor-walk','seconds':5,'fps':24,'subject_reference':'clay-doctor.png','item_reference':'proxy-grip.png','motion_reference':None,
        'prompt':doctor_body_prompt('A seamless looping walk cycle in place.','A brisk, self-important walk at about one full stride per second: clear alternating planted boots, short knees bending, coat tails swinging, arms swinging gently and naturally opposite the legs. Head level.',False)})
    # Lighting test: how does H3 itself handle a moving light and a cast shadow on a floor?
    rows.append({'id':'725-clay-doctor-light-orbit','seconds':5,'fps':24,'subject_reference':'clay-doctor.png','item_reference':'proxy-grip.png','motion_reference':None,
        'prompt':doctor_body_prompt('Lighting test: a single small warm lamp circles him once.','He stands still in his neutral pose, breathing gently, feet planted on a flat matte dark-grey studio floor that is visible under and around him. The only light is one small bright warm bulb that travels one complete slow circle around him at waist height over the 5 seconds: starting at screen-right, passing in front of him toward the camera, round to screen-left, behind him, and back to screen-right. His clay is lit from the bulb side and falls into shadow on the far side, the highlights moving smoothly across his coat, face and hair as it circles. He casts one soft dark shadow on the floor, attached at his boots, always pointing directly away from the bulb, so it sweeps around his feet like a clock hand and grows longer when the bulb is low and close. No other lights, no rim light.',False).replace('Flat uniform dark blue-gray background exactly as in <Picture 1>.','Dark studio: the matte floor fades to dark blue-gray behind him.')})
    for number,side in [(723,'near'),(724,'far')]:
        rows.append({'id':f'{number}-clay-doctor-{side}-sweep','seconds':5,'fps':24,'subject_reference':'clay-doctor.png','item_reference':'proxy-grip.png',
            'motion_reference':f'clay-doctor-{side}-sweep.mp4','prompt':doctor_prompt(straight.prompt(side),side)})
    for row in rows:(OUT/(row['id']+'-prompt.txt')).write_text(row['prompt'],encoding='utf-8')
    queue.atomic_json(OUT/'animation-queue-manifest.json',rows)
    jobs=queue.prepare_jobs(OUT,rows,queue.read_json(OUT/'queue-api-template.json'),queue.read_json(OUT/'queue-workflow-template.json'))
    for job in jobs:
        queue.atomic_json(OUT/(job['id']+'-workflow.json'),job['workflow']);queue.atomic_json(OUT/(job['id']+'-api.json'),job['api'])
    queue.atomic_json(OUT/'validation.json',{'references':report,'doctor_guides':guides,'jobs':[j['id'] for j in jobs],'steps':jobs[0]['steps']})
    print(json.dumps({'pack':str(OUT),'jobs':[j['id'] for j in jobs],'references':report}))


if __name__=='__main__':main()
