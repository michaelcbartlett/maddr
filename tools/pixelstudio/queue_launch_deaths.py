"""Resume the 16-step knockback death pack without duplicating accepted jobs."""
import secrets,sys
from pathlib import Path
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
ROOT=Path(__file__).resolve().parents[2]
if __name__=='__main__':
    pack=ROOT/'export/comfyui/launch-deaths'
    if (ROOT/'export/comfyui/launch-deaths-clean/animation-queue-manifest.json').exists():pack=ROOT/'export/comfyui/launch-deaths-clean'
    if not (pack/'animation-queue-manifest.json').exists():
        from build_h3_launch_deaths import main
        main()
    seed_file=pack/'retake-seed.json'
    if not seed_file.exists():q.atomic_json(seed_file,{'seed':secrets.randbelow(2**31)})
    seed=q.read_json(seed_file)['seed']
    state='h3-launch-deaths-clean' if pack.name.endswith('-clean') else 'h3-launch-deaths'
    raise SystemExit(q.main(['--pack',str(pack),'--state-dir',str(ROOT/'.local'/state),'--steps','16','--seed',str(seed),'--submit',*sys.argv[1:]]))
