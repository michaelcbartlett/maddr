"""Update existing enemy special deaths without replacing approved locomotion."""
import import_ready_roster as ready
import import_h3_enemies as core
from import_expanded_roster import death
import argparse
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('kinds',nargs='*');args=parser.parse_args()
    indexes=['h3-full-review-moge-radiation-deaths']+[f'h3-nov25-reviewed-moge-{i:02}' for i in range(1,19)]
    for kind,height,clips in [('cop_female',80,{'death_melt':death(421)}),('swat_shield',86,{'death':death(195),'death_poison':death(196),'death_melt':death(197),'death_burnt':death(198)}),('dog',46,{'death_melt':death(422)}),('brute',94,{'death_melt':death(423)}),('brute_female',94,{'death_melt':death(424)}),('undercover',88,{'death_melt':death(425)}),('hero_ironclad',112,{'death_melt':death(427)})]:
        if args.kinds and kind not in args.kinds:continue
        ready.SPECS[kind]={'height':height,'source_height':500,'auto_scale':True,'clips':clips,'indexes':indexes,'notes':{}}
        core.CELL=(240,164);core.ORIGIN=(120,150)
        ready.build(kind)
