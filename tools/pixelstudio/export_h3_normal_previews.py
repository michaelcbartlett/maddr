"""Export viewable normal-map videos from a completed exact-frame MoGe index.

These MP4s are review copies; the lossless PNG cache remains the import source.
"""
import argparse
from pathlib import Path
import av
from PIL import Image
import queue_h3_animations as queue


def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--state-dir',type=Path,required=True);p.add_argument('--output',type=Path,required=True);args=p.parse_args(argv)
    index=queue.read_json(args.state_dir/'normal-frame-index.json');args.output.mkdir(parents=True,exist_ok=True)
    for clip in index['clips']:
        paths=[Path(f['normal']) for f in clip['frames']]
        if any(not path.is_file() for path in paths):raise ValueError('Incomplete normal maps: '+clip['id'])
        path=args.output/(clip['id']+'-normals.mp4')
        with Image.open(paths[0]) as first:width,height=first.size
        with av.open(str(path),'w') as out:
            stream=out.add_stream('libx264',rate=int(clip['fps']));stream.width=width;stream.height=height;stream.pix_fmt='yuv420p';stream.options={'crf':'15','preset':'fast'}
            for source in paths:
                with Image.open(source) as image:frame=av.VideoFrame.from_image(image.convert('RGB'))
                for packet in stream.encode(frame):out.mux(packet)
            for packet in stream.encode():out.mux(packet)
        print('EXPORTED '+str(path),flush=True)
    queue.atomic_json(args.output/'frame-index.json',index)
    (args.output/'README.txt').write_text('Normal-map MP4s are review previews, not production normal textures. Use the exact lossless PNG paths in frame-index.json for sprite import. Match source/art cropping, scaling and alpha to each normal map.\n',encoding='utf-8')


if __name__=='__main__':main()
