"""Split the approved 3x2 imagegen sheet into native city scenery assets."""
import argparse,json,shutil,hashlib
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
NAMES=['dumpster','bus_shelter','bench','payphone','newspaper','planter']
WIDTHS=[96,164,98,46,46,112]
def main():
    parser=argparse.ArgumentParser();parser.add_argument('source',type=Path);args=parser.parse_args()
    out=ROOT/'godot/art/street/furniture';out.mkdir(parents=True,exist_ok=True)
    original=ROOT/'export/art/city-furniture';original.mkdir(parents=True,exist_ok=True)
    shutil.copy2(args.source,original/'approved-sheet.png')
    sheet=Image.open(args.source).convert('RGBA');records=[]
    for i,(name,width) in enumerate(zip(NAMES,WIDTHS)):
        cell=sheet.crop((i%3*sheet.width//3,i//3*sheet.height//2,(i%3+1)*sheet.width//3,(i//3+1)*sheet.height//2))
        bounds=cell.getchannel('A').point(lambda a:255 if a>128 else 0).getbbox()
        if not bounds:raise ValueError('Empty sprite '+name)
        sprite=cell.crop(bounds);sprite=sprite.resize((width,round(sprite.height*width/sprite.width)),Image.Resampling.NEAREST)
        sprite.save(out/(name+'.png'))
        records.append({'id':name,'cell':i,'crop':bounds,'size':sprite.size,'sha256':hashlib.sha256((out/(name+'.png')).read_bytes()).hexdigest()})
    (original/'asset-manifest.json').write_text(json.dumps(records,indent=2)+'\n')
    print('Imported six native city props:',', '.join(NAMES))
if __name__=='__main__':main()
