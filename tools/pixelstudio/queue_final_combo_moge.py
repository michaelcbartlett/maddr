"""Exact-frame normals for the reviewed compact female-brute combo."""
from pathlib import Path
import hashlib,json
import queue_h3_animations as q
from comfy_persistent_client import PersistentClient
q.Client=PersistentClient
import queue_h3_moge as m
root=Path(__file__).resolve().parents[2]
if __name__=='__main__':
 d=json.loads((root/'.local/nov25-finished-retakes/nov25-final-female-combo-redo/decision.json').read_text())
 if hashlib.sha256(Path(d['source']).read_bytes()).hexdigest()!=d['source_sha256']:raise RuntimeError('Reviewed source changed')
 raise SystemExit(m.main(['--pack',str(root/'export/comfyui/nov25-final-female-combo-redo'),'--state-dir',str(root/'.local/h3-nov25-final-female-combo-moge'),'--submit','--wait']))
