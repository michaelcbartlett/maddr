"""Conservative repo housekeeping. Plan by default; --apply removes verified disposable files.

Retains normal caches, source movies/art, review decisions, queue ledgers and backups.
Only extracts with an exact cached normal and existing source video can be removed.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image
import moge_normals

ROOT=Path(__file__).resolve().parents[2]
LOCAL=(ROOT/'.local').resolve()

def contained(path,root):
    path=path.resolve()
    if not path.is_relative_to(root) or path==root:raise ValueError('Unsafe cleanup target: '+str(path))
    return path

def plan():
    candidates={}
    verified_sources={}
    for index_path in LOCAL.glob('h3-*/normal-frame-index.json'):
        index=json.loads(index_path.read_text(encoding='utf-8-sig'))
        frame_dir=index_path.parent/'frames'
        if not frame_dir.is_dir() or frame_dir.is_symlink():continue
        frames={f['key']:(f,c) for c in index.get('clips',[]) for f in c.get('frames',[])}
        for path in frame_dir.glob('*.png'):
            if path.is_symlink() or path.stem not in frames:continue
            row,clip=frames[path.stem]
            source=Path(clip.get('source',''))
            if not source.is_file() or not clip.get('source_sha256'):continue
            if str(source) not in verified_sources:
                verified_sources[str(source)]=hashlib.sha256(source.read_bytes()).hexdigest()
            if verified_sources[str(source)]!=clip['source_sha256']:continue
            normal=moge_normals.CACHE/(path.stem+'.png')
            if not normal.is_file():continue
            with Image.open(normal) as image:
                if image.size!=tuple(row['size']):continue
            with Image.open(path) as image:
                if image.size!=tuple(row['size']):continue
            safe=contained(path,LOCAL)
            candidates[str(safe)]={'path':str(safe),'bytes':safe.stat().st_size,'reason':'Re-extractable input frame; source video and exact MoGe map retained'}
    # Generated scratch trailer, never source footage or the release cover artwork.
    trailer=ROOT/'godot/build/trailer/TheDiabolicalDoctor-trailer.avi'
    if trailer.is_file():
        safe=contained(trailer,(ROOT/'godot/build').resolve())
        candidates[str(safe)]={'path':str(safe),'bytes':safe.stat().st_size,'reason':'Disposable generated trailer recording'}
    return list(candidates.values())

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--apply',action='store_true');args=parser.parse_args()
    rows=plan();report={'mode':'apply' if args.apply else 'plan','files':rows,'bytes':sum(r['bytes'] for r in rows)}
    (LOCAL/'housekeeping-plan.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    if args.apply:
        for row in rows:
            path=Path(row['path'])
            if path.stat().st_size!=row['bytes']:raise RuntimeError('Target changed during cleanup: '+str(path))
            path.unlink()
        (LOCAL/'housekeeping-completed.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps({'mode':report['mode'],'files':len(rows),'GiB':round(report['bytes']/2**30,3)}))

if __name__=='__main__':main()
