"""Show coordinate grids for manually authoring goggles on selected turn poses."""
from pathlib import Path
import argparse,av
from PIL import Image,ImageDraw
import queue_h3_animations as q

def main():
    p=argparse.ArgumentParser();p.add_argument('--review',type=Path,required=True);p.add_argument('--frames',type=int,nargs='+',required=True);a=p.parse_args();r=q.read_json(a.review)
    with av.open(r['source']) as video:frames=[f.to_image().convert('RGB') for f in video.decode(video=0)]
    board=Image.new('RGB',(390*len(a.frames),290),'#3e4248');draw=ImageDraw.Draw(board)
    for n,index in enumerate(a.frames):
        frames[index].save(a.review.parent/f'source-frame-{index:03}.png');crop=frames[index].crop((180,80,570,330));d=ImageDraw.Draw(crop)
        for x in range(200,570,40):d.line((x-180,0,x-180,250),fill='#46515b');d.text((x-178,1),str(x),fill='red')
        for y in range(100,330,40):d.line((0,y-80,390,y-80),fill='#46515b');d.text((1,y-79),str(y),fill='red')
        board.paste(crop,(n*390,20));draw.text((n*390+5,2),str(index),fill='white')
    board.save(a.review.parent/'head-authoring.png');print(a.review.parent/'head-authoring.png')

if __name__=='__main__':main()
