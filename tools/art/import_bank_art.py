"""Import the generated bank atlas into native-size game sprites and gentle relief normals."""
from pathlib import Path
import json
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'godot/art/bank'
SPECS = {'teller': (0, 0, 224), 'couch': (1, 0, 210), 'coffee_table': (2, 0, 144),
         'water_cooler': (0, 1, 54), 'oak_panel': (1, 1, 180), 'column': (2, 1, 66)}

def normal(image):
    # Technical import map: restrained luminance relief; alpha stays aligned to albedo.
    gray = image.convert('L').filter(ImageFilter.GaussianBlur(1.1))
    result = Image.new('RGBA', image.size)
    pixels, lum, alpha = result.load(), gray.load(), image.getchannel('A').load()
    for y in range(image.height):
        for x in range(image.width):
            dx = (lum[max(0,x-1),y] - lum[min(image.width-1,x+1),y]) / 850.0
            dy = (lum[x,min(image.height-1,y+1)] - lum[x,max(0,y-1)]) / 850.0
            norm = (dx*dx + dy*dy + 1.0)**0.5
            pixels[x,y] = (round((dx/norm*0.5+0.5)*255), round((dy/norm*0.5+0.5)*255), round((1/norm*0.5+0.5)*255), alpha[x,y])
    return result

OUT.mkdir(parents=True, exist_ok=True)
atlas = Image.open(OUT/'furniture-source-v1.png').convert('RGBA')
manifest = {}
for name, (col,row,width) in SPECS.items():
    cell = atlas.crop((col*512,row*512,(col+1)*512,(row+1)*512))
    bounds = cell.getchannel('A').point(lambda a: 255 if a>16 else 0).getbbox()
    sprite = cell.crop(bounds)
    sprite = sprite.resize((width,round(sprite.height*width/sprite.width)),Image.Resampling.LANCZOS)
    sprite.save(OUT/f'{name}.png')
    normal(sprite).save(OUT/f'{name}_n.png')
    manifest[name] = {'source_cell':[col,row], 'source_bounds':list(bounds), 'size':list(sprite.size)}
facade = Image.open(OUT/'facade-source-v1.png').convert('RGBA')
facade = facade.crop(facade.getchannel('A').point(lambda a: 255 if a>16 else 0).getbbox())
facade = facade.resize((1000,round(facade.height*1000/facade.width)),Image.Resampling.LANCZOS)
facade.save(OUT/'facade.png')
normal(facade).save(OUT/'facade_n.png')
manifest['facade']={'size':list(facade.size)}
vault = Image.open(OUT/'vault-source-v1.png').convert('RGBA')
vault = vault.crop(vault.getchannel('A').getbbox())
vault = vault.resize((540,round(vault.height*540/vault.width)),Image.Resampling.LANCZOS)
vault.save(OUT/'vault.png')
normal(vault).save(OUT/'vault_n.png')
manifest['vault']={'size':list(vault.size)}
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest))
