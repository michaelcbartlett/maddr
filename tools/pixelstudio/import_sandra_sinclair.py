"""Install Sandra Sinclair (Mirage, kind hero_psychic) from her reviewed takes and exact cached MoGe frames.

Never generates or estimates normals. Later MoGe runs win for a clip number, so each state uses the
latest approved take: walk/reveal/blast/frozen redo-02, flee/launch redo-03, melt redo-04.
Rejected takes are replaced by reviewed frames of other clips (see NOTES).
"""
import argparse,json
from pathlib import Path
import import_ready_roster as ready
import import_h3_enemies as core
ROOT=Path(__file__).resolve().parents[2]
KIND='hero_psychic'
R=lambda a,b,s=1:list(range(a,b,s))
DIRECTORIES=['h3-sandra-moge-reviewed','h3-sandra-moge-retakes','h3-sandra-moge-pass2','h3-sandra-moge-pass3','h3-sandra-moge-melt4']
def death(n):return (str(n),R(8,122,3),14,False,500)
CLIPS={
 'idle':('880',R(41,90,2),12,True,500),            # 49-frame seamless cycle
 'walk':('881',R(42,80),24,True,500),              # 38-frame seamless stride
 'backpedal':('881',R(79,41,-1),24,True,500),      # the walk reversed
 'flee':('883',R(63,110),24,True,500),             # 47-frame seamless run
 'cornered':('884',R(16,88,2),24,False,500),
 'vanish':('885',R(16,88,2),24,False,500),
 'reveal':('886',R(30,102,3),48,False,500),        # static crouch trimmed; ~0.5 s cloak exit
 'cast':('887',R(16,88,2),24,False,500),
 'windup':('888',R(6,58,2),30,False,500),          # gather into the crouch, ~0.87 s
 'blast':('889',R(22,58,2),40,False,500),          # palm push and hold, ~0.45 s
 'recover':('889',R(34,-1,-2),40,False,500),       # the push reversed back to standing
 'hurt':('891',R(4,46,2),30,False,500),            # first flinch only
 'stagger':('892',R(16,88,2),24,False,500),
 'stunned':('893',R(60,104,2),12,True,500),
 'frozen':('894',[60],1,False,500),
 'death':death(896),
 'death_poison':death(896),
 'death_melt':death(897),
 'death_burnt':death(898),
}
NOTES={
 'backpedal':'Every backpedal take walked forward; the reviewed walk plays in reverse.',
 'recover':'Recovery take starts in the wrong pose; the reviewed blast push plays in reverse.',
 'death':'Side-death takes go on all fours and turn her hair silver; the reviewed poison collapse is reused.',
 'death_melt':'Redo-04 follows the approved witch melt timing; turns green like the illustrated roster.',
}
LAUNCH=('899',R(8,44,4)+[50]+R(72,122,3),24,False,500)

def build(states):
    ready.SPECS[KIND]={'indexes':DIRECTORIES,'height':130,'source_height':500,'auto_scale':True,'clips':states,'notes':NOTES,'scale_frames':{'reveal':90}}
    core.CELL=(240,164);core.ORIGIN=(120,150);core.WIDE=((320,220),(160,198))
    ready.build(KIND)

def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('states',nargs='*');args=parser.parse_args(argv)
    chosen=args.states or list(CLIPS)+['death_launch']
    regular={s:CLIPS[s] for s in chosen if s in CLIPS}
    if regular:build(regular)
    if 'death_launch' in chosen:
        NOTES['death_launch']='Body-only recoil; runtime supplies flight and waits for ground contact before landing frames.'
        build({'death_launch':LAUNCH})
        path=ROOT/'godot/art/enemies'/KIND/(KIND+'_death_launch.json');meta=json.loads(path.read_text())
        meta.update(launch_air_frame=9,launch_land_frame=10,launch_recoil_fps=60,launch_land_fps=30)
        path.write_text(json.dumps(meta,indent=2))
if __name__=='__main__':main()
