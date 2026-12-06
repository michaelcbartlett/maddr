"""Install reviewed knockback poses with recoil, airborne hold and landing markers."""
import json
from pathlib import Path
import import_ready_roster as ready
import import_h3_enemies as core
ROOT=Path(__file__).resolve().parents[2]
KINDS={571:('cop_female',80),572:('dog',46),573:('brute',94),574:('brute_female',94),575:('drone',57),576:('swat_shield',86),577:('det',88),578:('undercover',88),579:('hero_ironclad',112),580:('hero_surge',104),581:('hero_witch',106),582:('fbi',88),583:('police_captain',90)}
KINDS.update({621:('medic',86),622:('medic_female',86)})
# Redrawn officers (illustrated-officers pack); their MoGe index also holds the other states.
KINDS.update({743:('medic_female',86),767:('police_captain',90)})
KINDS.update({722:('cop',80),818:('medic',86),841:('undercover',88)})
# Per-clip recoil frames (same count, so launch_air_frame/launch_land_frame slots still hold). 722's and 841's frames 10-12 show
# the motion reference's impact fist at the edge, so it samples 13 instead of 12.
RECOIL={722:[8,13]+list(range(16,44,4)),841:[8,13]+list(range(16,44,4))}
# Landing frames. 722's take shows the calibration swatch (proxy-grip) from source frame 119, so it stops at 117.
LAND={722:list(range(72,118,3))}
def install(state):
    state=Path(state);index=json.loads((state/'normal-frame-index.json').read_text())
    for clip in index['clips']:
        number=int(clip['id'].split('-')[0])
        if number not in KINDS or not clip['id'].endswith('death-launch'):continue
        kind,height=KINDS[number]
        frames=RECOIL.get(number,list(range(8,44,4)))+[50]+LAND.get(number,list(range(72,122,3)))
        ready.SPECS[kind]={'indexes':[state.name],'height':height,'source_height':500,'auto_scale':True,'clips':{'death_launch':(str(number),frames,24,False,500)},'notes':{'death_launch':'Body-only recoil; runtime supplies flight and waits for ground contact before landing frames.'}}
        core.CELL=(240,164);core.ORIGIN=(120,150);ready.build(kind)
        path=ROOT/'godot/art/enemies'/kind/(kind+'_death_launch.json');meta=json.loads(path.read_text());meta.update(launch_air_frame=9,launch_land_frame=10,launch_recoil_fps=60,launch_land_fps=30)
        path.write_text(json.dumps(meta,indent=2))
    print('INSTALLED REVIEWED LAUNCH DEATHS',len(index['clips']),flush=True)
