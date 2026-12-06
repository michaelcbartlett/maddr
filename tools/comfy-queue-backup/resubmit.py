"""Re-queue a saved ComfyUI queue snapshot (made with GET /queue) in its original order.

Usage:
  python tools/comfy-queue-backup/resubmit.py tools/comfy-queue-backup/queue-YYYYMMDD-HHMMSS.json
  python ... --skip-running      # don't re-run the job that was mid-render when the snapshot was taken
  python ... --dry-run           # list what would be queued
  python ... --from 745          # start at the first job whose output folder number is >= 745
  python ... --url http://127.0.0.1:8188
"""
import argparse, json, re, sys, urllib.request

ap = argparse.ArgumentParser()
ap.add_argument("snapshot")
ap.add_argument("--url", default="http://127.0.0.1:8188")
ap.add_argument("--skip-running", action="store_true")
ap.add_argument("--dry-run", action="store_true")
ap.add_argument("--from", dest="start", type=int, default=None)
a = ap.parse_args()

q = json.load(open(a.snapshot, encoding="utf-8"))
jobs = ([] if a.skip_running else q.get("queue_running", [])) + q.get("queue_pending", [])
jobs.sort(key=lambda e: e[0])

def label(prompt):
    for n in prompt.values():
        p = (n.get("inputs") or {}).get("filename_prefix")
        if isinstance(p, str): return p
    return "?"

def number(prompt):
    m = re.search(r"/(\d+)-", label(prompt))
    return int(m.group(1)) if m else None

sent = 0
for e in jobs:
    prompt, extra = e[2], (e[3] if len(e) > 3 else {}) or {}
    n = number(prompt)
    if a.start is not None and n is not None and n < a.start: continue
    print(("would queue " if a.dry_run else "queue ") + label(prompt))
    if a.dry_run: continue
    body = {"prompt": prompt, "extra_data": extra}
    if extra.get("client_id"): body["client_id"] = extra["client_id"]
    req = urllib.request.Request(a.url.rstrip("/") + "/prompt", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r: print("   ->", json.loads(r.read()).get("prompt_id"))
        sent += 1
    except urllib.error.HTTPError as err:
        print("   !! rejected:", err.read().decode()[:500], file=sys.stderr)
print(f"{sent} job(s) queued." if not a.dry_run else f"{len(jobs)} job(s) in snapshot.")
