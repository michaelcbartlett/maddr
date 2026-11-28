"""Resume the paramedic pack with its recorded seed and submission ledger."""
from pathlib import Path
import sys
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
ROOT=Path(__file__).resolve().parents[2]
if __name__=='__main__':
    pack=ROOT/'export/comfyui/paramedics';seed=q.read_json(pack/'retake-seed.json')['seed']
    raise SystemExit(q.main(['--pack',str(pack),'--state-dir',str(ROOT/'.local/h3-paramedics'),'--steps','16','--seed',str(seed),'--submit',*sys.argv[1:]]))
