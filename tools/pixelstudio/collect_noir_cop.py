"""Freeze completed cop clips and make review sheets; never approve or install."""
import argparse
import time
from comfy_persistent_client import PersistentClient
from review_noir_motion_batches import collect

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--wait',action='store_true')
    args=parser.parse_args()
    client=PersistentClient('http://127.0.0.1:8188')
    while True:
        pending=[]
        for kind in ['base-cop','cop-combat','cop-shot-deaths']:
            pending.extend(collect(kind,client))
        if not pending or not args.wait:
            print('Pending cop clips:',len(pending),flush=True)
            break
        time.sleep(15)
