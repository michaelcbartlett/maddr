"""Install reviewed exact-frame MoGe clips. Never estimates or generates normals."""
import argparse,json,hashlib
from pathlib import Path
import import_ready_roster as ready
import import_h3_enemies as core
ROOT=Path(__file__).resolve().parents[2]
R=lambda a,b,s=1:list(range(a,b,s))
def loop(n):return (str(n),R(30,62,2),12,True,500)
def action(n):return (str(n),R(16,88,2),24,False,500)
def death(n):return (str(n),R(8,122,3),14,False,500)
def still(n,frame=50):return (str(n),[frame],1,False,500)
SPECS={}
def spec(kind,height,clips,ranged=False):SPECS[kind]={'height':height,'source_height':500,'auto_scale':True,'clips':clips,'notes':{},'ranged':ranged}
for kind,start,poison,ash in [('brute',251,481,482),('brute_female',281,483,484)]:
    spec(kind,94,{'idle':loop(start),'walk':loop(start+1),'run':loop(start+2),'attack':action(start+6),'hurt':action(start+7),'stagger':action(start+8),'death':death(start+9),'stunned':loop(start+11),'frozen':still(start),'sick':loop(start+13),'hypnotized':loop(start+14),'burning':loop(start+16),'windup':action(start+18),'charge':loop(start+19),'recover':action(start+20),'death_poison':death(poison),'death_burnt':death(ash)})
    SPECS[kind]['hit_frames']=[8,23]
    SPECS[kind]['clips']['death_melt']=death(423 if kind=='brute' else 424)
spec('drone',57,{'idle':loop(341),'walk':loop(342),'run':loop(344),'attack':loop(343),'hurt':action(346),'death':death(348),'frozen':still(341),'stunned':action(347),'death_burnt':death(485)})
spec('undercover',88,{'idle':loop(381),'walk':loop(382),'run':loop(383),'attack':still(385),'shoot':('386',R(20,51),32,False,500),'backpedal':loop(387),'flee':loop(388),'cornered':action(389),'kick':('391',R(16,66,2),40,False,500),'hurt':action(393),'stagger':action(394),'stunned':loop(395),'frozen':still(381),'sick':loop(397),'hypnotized':loop(398),'burning':loop(399),'death':death(402),'death_poison':death(403),'death_melt':death(425),'death_burnt':death(404)},True)
SPECS['undercover']['clips'].update({'idle':('381',R(112,124),24,True,500),'walk':('382',R(80,96),24,True,500),'frozen':still(381,115)})
SPECS['undercover']['clips']['death_melt']=death(425)
for kind,start in [('police_captain',501),('fbi',531)]:
    spec(kind,90 if kind=='police_captain' else 88,{'idle':loop(start),'walk':loop(start+1),'run':loop(start+2),'backpedal':loop(start+3),'flee':loop(start+4),'hurt':action(start+5),'stagger':action(start+6),'stunned':loop(start+7),'frozen':still(start),'sick':loop(start+9),'hypnotized':loop(start+10),'burning':loop(start+12),'death':death(start+14),'death_poison':death(start+16),'death_melt':death(start+17),'death_burnt':death(start+18)},kind=='fbi')
SPECS['police_captain']['clips']['command']=action(521)
SPECS['fbi']['clips'].update({'attack':still(550),'shoot':('551',R(22,46),30,False,500)})
spec('hero_ironclad',112,{'idle':loop(321),'walk':loop(322),'hurt':action(333),'death':death(335),'stunned':loop(334),'frozen':still(321),'windup':action(324),'charge':loop(325),'air':still(328),'slam':('329',R(22,42),32,False,500),'punch':('331',R(18,56,2),30,False,500),'death_poison':death(486),'death_burnt':death(487)})
SPECS['hero_ironclad']['clips']['death_melt']=death(427)
spec('hero_surge',104,{'idle':loop(431),'walk':loop(432),'run':loop(433),'hurt':action(440),'death':death(442),'stunned':loop(441),'frozen':still(431),'blink':action(437),'cast':action(439),'brake':action(436),'death_poison':death(443),'death_melt':death(444),'death_burnt':death(445)})
spec('hero_witch',106,{'idle':loop(451),'walk':loop(452),'backpedal':loop(453),'flee':loop(454),'cornered':action(455),'throw_windup':action(456),'throw':action(457),'cast':action(460),'channel':still(460,45),'hurt':action(462),'stagger':action(463),'stunned':loop(464),'frozen':still(451),'death':death(467),'death_poison':death(468),'death_melt':death(469),'death_burnt':death(470)})
# Reviewed against the held channel pose; retain these through future reimports.
SPECS['hero_witch']['anchor_overrides']={'channel':{'hand_n':[29.0,-65.0],'hand_f':[-20.0,-51.0]}}

def main(argv=None):
    parser=argparse.ArgumentParser();parser.add_argument('kinds',nargs='*');args=parser.parse_args(argv)
    # Latest accepted review sources take precedence. Stale/bad renders never replace them.
    directories=['h3-undercover-clean-loops-moge','h3-full-review-moge-captain-ironclad','h3-full-review-moge-surge','h3-full-review-moge-witch-scientist','h3-full-review-moge-radiation-deaths']
    directories += [f'h3-nov25-reviewed-moge-{i:02}' for i in range(1,19)]
    directories += [f'h3-nov25-completed-retakes-moge-{i:02}' for i in range(1,5)]
    directories += ['h3-nov25-final-female-combo-moge']
    if (ROOT/'.local/h3-paramedics-moge/normal-frame-index.json').exists():
        directories += sorted(p.parent.name for p in (ROOT/'.local').glob('h3-paramedics-moge*/normal-frame-index.json'))
        for kind,start in [('medic',601),('medic_female',611)]:
            spec(kind,86,{'idle':loop(start),'walk':loop(start+1),'run':loop(start+2),'heal':action(start+3),'attack':action(start+3),'hurt':action(start+4),'stagger':action(start+4),'stunned':loop(start+5),'frozen':still(start),'sick':loop(start+5),'hypnotized':loop(start+1),'burning':loop(start+2),'death':death(start+6),'death_poison':death(start+6),'death_melt':death(start+7),'death_burnt':death(start+8)})
            # Retain the standing reaction and omit padded calibration frames.
            for state in ['hurt','stagger']:SPECS[kind]['clips'][state]=(str(start+4),R(16,66,2),40,False,500)
            for state,offset in [('death',6),('death_poison',6),('death_melt',7),('death_burnt',8)]:SPECS[kind]['clips'][state]=(str(start+offset),R(8,112,3),14,False,500)
            SPECS[kind]['notes']['death_poison']='Reviewed normal collapse with poison fatality tint; radiation uses its dedicated green melt.'
    for kind in args.kinds or SPECS:
        ready.SPECS[kind]=SPECS[kind];ready.SPECS[kind]['indexes']=directories
        core.CELL=(240,164);core.ORIGIN=(120,150);core.WIDE=((320,220),(160,198))
        ready.build(kind)
if __name__=='__main__':main()
