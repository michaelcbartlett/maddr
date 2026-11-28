"""Inspect/repair the supplied Tripo sedan without changing the source file."""
import argparse
import json
import math
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
parser = argparse.ArgumentParser()
parser.add_argument('--source', default='C:/Users/micha/Downloads/8c73d458-7080-42a5-b8b7-ff3e053837d5.glb')
parser.add_argument('--repair', action='store_true')
options = parser.parse_args(args)
OUT = ROOT / '.local/noir-car-repair'
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=options.source)
objects = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
for obj in objects:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.select_set(False)
report = []
for obj in objects:
    vertices = [obj.matrix_world @ v.co for v in obj.data.vertices]
    row = {'name': obj.name, 'vertices': len(vertices), 'bounds': [[min(v[i] for v in vertices) for i in range(3)], [max(v[i] for v in vertices) for i in range(3)]], 'slices': {}}
    for z in [.20, .24, .26, .28, .30, .31, .32, .33, .34]:
        section = [v for v in vertices if v.z > z]
        if section:
            row['slices'][str(z)] = {'n': len(section), 'bounds': [[min(v[i] for v in section) for i in range(3)], [max(v[i] for v in section) for i in range(3)]]}
    report.append(row)
    row['side_protrusion'] = [[round(c, 5) for c in v] for v in vertices if v.x > .19 and v.z > .21]
(OUT / 'mesh-report.json').write_text(json.dumps(report, indent=2))

if options.repair:
    obj = objects[0]
    mesh = obj.data
    # Include the lower lens corners as well as the tops, avoiding a sheared
    # lightbar. The narrow roof-center window excludes the cabin edges.
    bar = [v for v in mesh.vertices if v.co.z > .332 and -.115 < v.co.x < .13 and -.075 < v.co.y < .065]
    center = Vector((.0093, -.00645, 0))
    angle = math.radians(-14)
    for vertex in bar:
        point = vertex.co - center
        vertex.co.x = center.x + math.cos(angle) * point.x - math.sin(angle) * point.y
        vertex.co.y = center.y + math.sin(angle) * point.x + math.cos(angle) * point.y
    # Mirror geometry is the protrusion at the front right A-pillar. Copy
    # complete UV-bearing faces; the original stays attached and untouched.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    faces = [face for face in bm.faces if all(v.co.x > .16 and -.19 < v.co.y < -.11 and .215 < v.co.z < .265 for v in face.verts)]
    if len(faces) < 10:
        raise RuntimeError('Mirror selection empty; refuse an unverified repair')
    result = bmesh.ops.duplicate(bm, geom=faces)
    new_vertices = [item for item in result['geom'] if isinstance(item, bmesh.types.BMVert)]
    new_faces = [item for item in result['geom'] if isinstance(item, bmesh.types.BMFace)]
    for vertex in new_vertices:
        vertex.co.x = -vertex.co.x
    bmesh.ops.reverse_faces(bm, faces=new_faces)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    target = ROOT / 'export/tripo/noir-police-sedan-repaired-v1.glb'
    target.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(target), export_format='GLB', use_selection=True)
    (OUT / 'repair-report.json').write_text(json.dumps({'source': options.source, 'target': str(target), 'bar_vertices': len(bar), 'bar_rotation_degrees': -14, 'mirror_faces': len(new_faces), 'mirror_vertices': len(new_vertices)}, indent=2))

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.render.resolution_x = 800
scene.render.resolution_y = 640
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.film_transparent = False
scene.world.color = (.18, .18, .18)
scene.view_settings.view_transform = 'Standard'
for position, energy, size in [((1, -1, 2), 130, 3), ((-1, 1, 1), 90, 2)]:
    bpy.ops.object.light_add(type='AREA', location=position)
    light = bpy.context.object
    light.data.energy = energy
    light.data.shape = 'DISK'
    light.data.size = size
    light.rotation_euler = (Vector((0, 0, .15)) - light.location).to_track_quat('-Z', 'Y').to_euler()
bpy.ops.object.camera_add()
camera = bpy.context.object
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 1.35
scene.camera = camera
for name, location in [('front-left', (1.1, -1.5, .95)), ('front-right', (-1.1, -1.5, .95)), ('rear', (1.1, 1.5, .9)), ('top', (0, 0, 2))]:
    camera.location = location
    camera.rotation_euler = (Vector((0, 0, .16)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = str(OUT / (('fixed-' if options.repair else '') + name + '.png'))
    bpy.ops.render.render(write_still=True)
print(json.dumps(report), flush=True)
