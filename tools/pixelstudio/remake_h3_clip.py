"""Retake exactly one animation with a fresh seed; dry run unless --submit is supplied."""
import argparse
import secrets
from pathlib import Path
import queue_h3_animations as queue

ROOT=Path(__file__).resolve().parents[2]
PACKS={
    'cop':('Male base cop','h3-cop-queue'),
    'female-cop':('Female base cop','h3-female-cop-queue'),
    'detective':('Detective','h3-detective-queue'),
    'swat-shield':('SWAT with shield/baton','h3-swat-shield-queue'),
    'attack-dog':('Attack dog','h3-attack-dog-queue'),
    'brute-cop':('Male brute','h3-brute-cop-queue'),
    'female-brute-cop':('Female brute','h3-female-brute-cop-queue'),
    'captain-ironclad':('Captain Ironclad','h3-captain-ironclad-queue'),
    'pursuer-drone':('Pursuer drone','h3-pursuer-drone-queue'),
    'scientist-clone-relay':('Scientist death / clone relay','h3-scientist-clone-relay-queue'),
    'doctor-neural-upload':('Doctor head-back upload death','h3-doctor-neural-upload'),
    'scientist-disguises':('Scientist disguises / trigger','h3-scientist-disguises-queue'),
    'undercover-cop':('Undercover cop','h3-undercover-cop-queue'),
    'surge':('Surge','h3-surge-queue'),
    'witch-scientist':('Poison witch scientist','h3-witch-scientist-queue'),
    'full-roster-review':('Reviewed enemy fixes / missing clips','h3-full-roster-review-queue'),
    'police-captain':('Police captain buffer','h3-police-captain-queue'),
    'fbi-agent':('Suited FBI agent','h3-fbi-agent-queue'),
    'nov25-reviewed-redos':('Latest reviewed animation fixes','h3-nov25-reviewed-redos'),
    'radiation-deaths':('Radiation deaths','h3-radiation-deaths-queue'),
    'scientist-teleporter':('Scientist teleporter','h3-scientist-teleporter-queue'),
}


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--pack',choices=PACKS);p.add_argument('--shot');p.add_argument('--seed',type=int)
    p.add_argument('--steps',type=int);p.add_argument('--submit',action='store_true')
    args=p.parse_args()
    if not args.pack:
        names=list(PACKS)
        for i,name in enumerate(names,1):print(f'{i}. {PACKS[name][0]}')
        choice=input('Character number: ').strip()
        if not choice.isdigit() or not 1<=int(choice)<=len(names):p.error('Choose one listed character number')
        args.pack=names[int(choice)-1]
    pack=ROOT/'export/comfyui'/args.pack
    hold=pack/'references/needs-visor-fix.txt'
    if hold.exists():p.error(hold.read_text().strip())
    rows=queue.read_json(pack/'animation-queue-manifest.json')
    if not args.shot:
        for row in rows:print(row['id'])
        args.shot=input('One animation number or full ID: ').strip()
    if ',' in args.shot or not args.shot:p.error('Choose exactly one animation')
    selected=queue.select_rows(rows,args.shot,None)
    if len(selected)!=1:p.error('Choose exactly one animation')
    if args.steps is None:
        default_steps=16 if args.pack in ('captain-ironclad','witch-scientist') or selected[0]['id'].startswith('427-') else 8
        args.steps=int(selected[0].get('review_steps',default_steps))
    seed=args.seed if args.seed is not None else secrets.randbelow(2**31)
    print(f'Retake: {selected[0]["id"]}; {args.steps} steps; seed {seed}. Existing clips remain on disk.')
    argv=['--pack',str(pack),'--state-dir',str(ROOT/'.local'/PACKS[args.pack][1]),'--shots',selected[0]['id'],'--seed',str(seed),'--steps',str(args.steps)]
    if args.submit:argv.append('--submit')
    return queue.main(argv)


if __name__=='__main__':
    try:raise SystemExit(main())
    except (queue.BatchError,EOFError,KeyboardInterrupt) as exc:print('Stopped:',exc);raise SystemExit(1)
