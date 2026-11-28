"""Resume the latest reviewed retakes without changing seeds or duplicating jobs."""
import sys
from pathlib import Path
import queue_h3_animations as q

ROOT=Path(__file__).resolve().parents[2]
pack=ROOT/'export/comfyui/nov25-reviewed-redos'
seed=q.read_json(pack/'retake-seed.json')['seed']
if __name__=='__main__':
    raise SystemExit(q.main(['--pack',str(pack),'--state-dir',str(ROOT/'.local/h3-nov25-reviewed-redos'),'--steps','16','--seed',str(seed),'--submit',*sys.argv[1:]]))
