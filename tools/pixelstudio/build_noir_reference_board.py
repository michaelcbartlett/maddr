"""Freeze the clean whole-body turntable's eight appearance reference views."""
from pathlib import Path
import hashlib
import av
from PIL import Image,ImageDraw
import queue_h3_animations as q
from review_h3_modular_batch import matte

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'export/comfyui/noir-pipeline/turntables/whole-body-reference'


def main():
    review=q.read_json(ROOT/'.local/noir-turntables/reviewed/full/244fe27a-2a4c-4dab-998e-d5bd49a3a665/review.json')
    source=Path(review['source'])
    if hashlib.sha256(source.read_bytes()).hexdigest()!=review['source_sha256']:raise ValueError('Appearance source changed')
    poses={'east':112,'southeast':0,'south':22,'southwest':32,'west':43,'northwest':60,'north':80,'northeast':101}
    OUT.mkdir(parents=True,exist_ok=True);images={}
    with av.open(str(source)) as video:
        for i,f in enumerate(video.decode(video=0)):
            for name,index in poses.items():
                if i==index:
                    rgb=f.to_image().convert('RGB');image=rgb.convert('RGBA');image.putalpha(matte(rgb));image.save(OUT/(name+'.png'));images[name]=image
    sheet=Image.new('RGBA',(2048,1024),(49,52,58,255));draw=ImageDraw.Draw(sheet)
    for i,name in enumerate(poses):
        image=images[name];crop=image.crop(image.getbbox());scale=450/crop.height;crop=crop.resize((round(crop.width*scale),450),Image.Resampling.LANCZOS)
        cell=(i%4*512,i//4*512);sheet.alpha_composite(crop,(cell[0]+(512-crop.width)//2,cell[1]+35));draw.text((cell[0]+16,cell[1]+10),name.upper(),fill='white')
    sheet.convert('RGB').save(OUT/'eight-view-reference.png')
    q.atomic_json(OUT/'reference.json',{'source':str(source),'source_sha256':review['source_sha256'],'frames':poses,
        'purpose':'Whole-character appearance and anatomy reference, not production animation approval',
        'requirements':['hips and upper thighs remain inside coat panels','natural relaxed hands','check coat hem consistency when creating game-ready loops']})
    print(OUT/'eight-view-reference.png')


if __name__=='__main__':main()
