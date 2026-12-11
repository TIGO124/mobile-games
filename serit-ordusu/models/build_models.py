"""Şerit Ordusu low-poly models, built in Blender and exported as one GLB.
Authored in game coordinates (x right, y up, front = -z); G() maps to Blender (z up).
Material names carry colour: 'c_rrggbb' fixed colours, other names are palette slots the game fills."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else 'out/models.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)

def G(x, y, z): return Vector((x, -z, y))
MATS = {}
def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name); MATS[name] = m
    return MATS[name]

def finish(obj, m, smooth=True, angle=0.7):
    obj.data.materials.clear(); obj.data.materials.append(mat(m))
    for mod in obj.modifiers:
        bpy.context.view_layer.objects.active = obj; bpy.ops.object.modifier_apply(modifier=mod.name)
    if smooth:
        for p in obj.data.polygons: p.use_smooth = True
        bpy.context.view_layer.objects.active = obj; obj.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=angle)
        obj.select_set(False)
    return obj

def box(w, h, d, r, pos, m, seg=3, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=G(*pos))
    o = bpy.context.active_object; o.scale = (w, d, h)
    bpy.ops.object.transform_apply(scale=True)
    if r > 0:
        b = o.modifiers.new('b', 'BEVEL'); b.width = r; b.segments = seg; b.limit_method = 'NONE'
    if any(rot): o.rotation_euler = (rot[0], -rot[2], rot[1]); bpy.ops.object.transform_apply(rotation=True)
    return finish(o, m, angle=1.0)

def sphere(r, pos, m, seg=16, ring=10, scale=(1, 1, 1), half=False):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ring, radius=r, location=G(*pos))
    o = bpy.context.active_object
    if half:
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -1e-5], context='VERTS'); bm.to_mesh(o.data); bm.free()
    o.scale = (scale[0], scale[2], scale[1]); bpy.ops.object.transform_apply(scale=True)
    return finish(o, m)

def cyl(r1, r2, h, pos, m, n=16, axis='y', smooth=True):
    if r2 == 0: bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r1, radius2=0, depth=h, location=G(*pos))
    else: bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r1, radius2=r2, depth=h, location=G(*pos))
    o = bpy.context.active_object
    if axis == 'z': o.rotation_euler = (math.pi / 2, 0, 0)
    if axis == 'x': o.rotation_euler = (0, math.pi / 2, 0)
    bpy.ops.object.transform_apply(rotation=True)
    return finish(o, m, smooth=smooth, angle=0.9)

def capsule(a, b, r, m, seg=10, ring=6):
    a, b = G(*a), G(*b); d = b - a; L = d.length
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ring, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object
    for v in o.data.vertices: v.co.z += L / 2 if v.co.z > 1e-6 else (-L / 2 if v.co.z < -1e-6 else 0)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    o.matrix_world = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4()
    bpy.ops.object.transform_apply(location=True, rotation=True)
    return finish(o, m)

def join(name, parts):
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name; o.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.select_all(action='DESELECT'); return o

# ---- soldier: palette slots uni, belt, skin, ink, brow, helm, brim, pants, boot ----
join('soldier_body', [
    box(.42, .42, .3, .14, (0, .64, 0), 'uni'),
    box(.44, .07, .32, .03, (0, .47, 0), 'belt', seg=2),
    sphere(.2, (0, 1, 0), 'skin', 16, 10),
    sphere(.03, (-.072, 1, -.188), 'ink', 8, 5), sphere(.03, (.072, 1, -.188), 'ink', 8, 5),
    box(.09, .024, .03, .01, (-.075, 1.055, -.18), 'brow', seg=1, rot=(0, 0, -.4)),
    box(.09, .024, .03, .01, (.075, 1.055, -.18), 'brow', seg=1, rot=(0, 0, .4)),
    sphere(.245, (0, 1.04, .01), 'helm', 18, 8, scale=(1, .9, 1.04), half=True),
    cyl(.262, .262, .045, (0, 1.04, .01), 'brim', 18),
    capsule((.24, .76, 0), (.27, .6, -.14), .07, 'uni'), capsule((.27, .6, -.14), (.13, .6, -.3), .062, 'uni'),
    sphere(.062, (.12, .6, -.31), 'brim', 8, 6),
    capsule((-.24, .76, 0), (-.24, .62, -.2), .07, 'uni'), capsule((-.24, .62, -.2), (-.01, .63, -.46), .062, 'uni'),
    sphere(.062, (0, .63, -.47), 'brim', 8, 6)])
join('soldier_leg', [capsule((0, .2, 0), (0, .38, 0), .09, 'pants', 8, 4), box(.16, .12, .25, .05, (0, .07, -.03), 'boot', seg=2)])

# ---- enemy tank: hull and turret (turret in its own frame) ----
RD, RK, GR, WH = 'c_e5483f', 'c_b3322b', 'c_343945', 'c_5d6575'
hull = [box(2.5, .7, 4.3, .2, (0, .78, 0), RK), box(2.9, .46, 3.6, .18, (0, 1.28, -.2), RD),
        box(.5, .08, .5, .04, (-.9, 1.53, 1.1), RK, seg=1), box(.5, .08, .5, .04, (.9, 1.53, 1.1), RK, seg=1)]
for s in (-1, 1):
    hull.append(box(.78, .82, 4.7, .36, (s * 1.56, .5, 0), GR, seg=4))
    for k in range(4): hull.append(cyl(.3, .3, .2, (s * 1.98, .42, -1.5 + k), WH, 14, axis='x'))
join('tank_hull', hull)
join('tank_turret', [cyl(1.2, 1.05, .62, (0, .31, 0), RD, 18), cyl(1.05, .9, .18, (0, .7, .05), RK, 18),
    cyl(.32, .32, .12, (.38, .84, .35), RK, 12),
    cyl(.15, .15, 2.9, (0, .38, -2.4), GR, 12, axis='z'), cyl(.22, .22, .4, (0, .38, -3.85), GR, 12, axis='z')])

# ---- weapon crate: body and two bands (the tier stripe stays in the game) ----
join('crate_body', [box(1.7, 1.5, 1.7, .16, (0, .75, 0), 'c_dc9a5a')])
join('crate_bands', [box(1.76, .22, 1.76, .08, (0, 1.42, 0), 'c_b5763d', seg=2), box(1.76, .14, 1.76, .06, (0, .08, 0), 'c_b5763d', seg=2)])

# ---- mine, tree ----
join('mine', [cyl(.3, .27, .1, (0, .05, 0), 'c_4a5160', 14), cyl(.22, .2, .06, (0, .13, 0), 'c_2c313c', 14)])
join('tree', [cyl(.24, .2, 1, (0, .5, 0), 'c_7a5a42', 6, smooth=False),
    cyl(1.45, 0, 2.3, (0, 2, 0), 'c_4f8a6c', 7, smooth=False), cyl(1.05, 0, 2, (0, 3.3, 0), 'c_5b9a79', 7, smooth=False),
    cyl(.5, 0, .8, (0, 4.15, 0), 'c_f3f6f9', 7, smooth=False)])

for o in bpy.data.objects: print(o.name, len(o.data.polygons), 'faces')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_texcoords=False,
                          export_normals=True, export_materials='EXPORT', export_apply=True)
print('saved', OUT)
