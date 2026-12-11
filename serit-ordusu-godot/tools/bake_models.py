"""Bakes the Quaternius CC0 models into small, posed, decimated meshes for the game.

Run from serit-ordusu-godot/:  python3 tools/bake_models.py
Needs numpy and pyfqmr. Writes assets/baked/*.bin, which game.gd loads at start.
Each file: b"SOM1", u32 part count, then per part: u8 name length, name, u32 vertex count,
u32 index count, f32 positions, f32 normals, u8 rgba colours, u32 indices.
"""
import os, sys, struct, json
import numpy as np
import pyfqmr
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(__file__))
from gltf_lite import Gltf, lin_to_srgb
import fbx_lite

SRC = 'assets/models/quaternius'
OUT = 'assets/baked'
KIT = SRC + '/toon-shooter-game-kit'
ROT_Y180 = np.diag([-1.0, 1.0, -1.0])


def hexc(h):
    return np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], float) / 255.0


def weld(P, C):
    """triangle soup -> shared vertices (by position and colour)"""
    key = np.concatenate([np.round(P, 5), np.round(C, 3)], 1)
    u, inv = np.unique(key, axis=0, return_inverse=True)
    return u[:, :3], u[:, 3:6], inv.reshape(-1, 3)


def decimate(P, C, target):
    """decimate one colour group to about `target` triangles"""
    V, Cc, F = weld(P, C)
    if len(F) > target:
        s = pyfqmr.Simplify()
        s.setMesh(V.astype(np.float64), F.astype(np.int32))
        s.simplify_mesh(target_count=int(target), aggressiveness=6, preserve_border=True, verbose=False)
        V2, F2, _ = s.getMesh()
        col = np.tile(Cc.mean(0), (len(V2), 1))
        return V2, col, F2
    return V, Cc, F


def smooth_normals(V, F, flat_angle=0.6):
    """area-weighted normals, split where faces bend more than ~flat_angle so boxy shapes stay crisp"""
    t = V[F]
    fn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    fl = np.linalg.norm(fn, axis=1, keepdims=True)
    fu = fn / np.maximum(fl, 1e-12)
    vn = np.zeros_like(V)
    for k in range(3):
        np.add.at(vn, F[:, k], fn)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)
    # unweld corners whose face normal is far from the vertex normal
    outP, outN, outF = [], [], []
    PP = t.reshape(-1, 3)
    NN = vn[F].reshape(-1, 3)
    FU = np.repeat(fu, 3, 0)
    bad = (NN * FU).sum(1) < np.cos(flat_angle)
    NN[bad] = FU[bad]
    return PP, NN


class Part:
    def __init__(self):
        self.P, self.N, self.C = [], [], []

    def add(self, P, N, C):
        self.P.append(P); self.N.append(N); self.C.append(C)

    def tris(self):
        return sum(len(p) for p in self.P) // 3


def build_part(groups, budget):
    """groups: list of (P soup [N,3], C [N,3], N [N,3] or None), one per colour.
    budget None keeps every triangle and the model's own normals.
    Otherwise each colour group is decimated on its own with its borders kept, so colours stay clean
    and no holes open between them; normals are then rebuilt, split at sharp bends."""
    total = sum(len(g[0]) // 3 for g in groups)
    P_, N_, C_ = [], [], []
    for p, c, n in groups:
        if budget is None and n is not None:
            P_.append(p); N_.append(n); C_.append(c)
            continue
        V, Cc, F = weld(p, c)
        F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
        if len(F) == 0:
            continue
        if budget is not None:
            tgt = max(8, int(round(budget * len(F) / max(total, 1))))
            if len(F) > tgt:
                sm = pyfqmr.Simplify()
                sm.setMesh(V.astype(np.float64), F.astype(np.int32))
                sm.simplify_mesh(target_count=tgt, aggressiveness=5, preserve_border=True, verbose=False)
                V, F, _ = sm.getMesh()
        PP, NN = smooth_normals(V, F)
        P_.append(PP); N_.append(NN); C_.append(np.tile(c[0], (len(PP), 1)))
    P = np.concatenate(P_); N = np.concatenate(N_); C = np.concatenate(C_)
    key = np.concatenate([np.round(P, 5), np.round(N, 3), np.round(C, 3)], 1)
    u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return P[first], N[first], C[first], inv.reshape(-1).astype(np.uint32)


def group_by_color(P, C, N=None):
    t = P.reshape(-1, 3, 3)
    tc = C.reshape(-1, 3, 3)[:, 0, :]
    u, inv = np.unique(np.round(tc, 3), axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    out = []
    for k in range(len(u)):
        m = inv == k
        out.append((t[m].reshape(-1, 3), np.repeat(tc[m], 3, 0), None if N is None else N.reshape(-1, 3, 3)[m].reshape(-1, 3)))
    return out


def write(name, parts):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + '.bin')
    with open(path, 'wb') as f:
        f.write(b'SOM1'); f.write(struct.pack('<I', len(parts)))
        for pn, (P, N, C, I) in parts.items():
            b = pn.encode()
            f.write(struct.pack('<B', len(b))); f.write(b)
            f.write(struct.pack('<II', len(P), len(I)))
            f.write(P.astype('<f4').tobytes()); f.write(N.astype('<f4').tobytes())
            rgba = np.concatenate([np.clip(np.round(C * 255), 0, 255), np.full((len(C), 1), 255)], 1).astype(np.uint8)
            # source models wind front faces counter-clockwise; Godot's front faces are clockwise
            f.write(rgba.tobytes()); f.write(I.reshape(-1, 3)[:, [0, 2, 1]].astype('<u4').tobytes())
    tri = sum(len(p[3]) // 3 for p in parts.values())
    print(f'{path}: {os.path.getsize(path)} bytes, {tri} tris', {k: len(v[3]) // 3 for k, v in parts.items()})


LEG_L = {'UpperLeg.L', 'LowerLeg.L', 'Foot.L', 'PoleTarget.L'}
LEG_R = {'UpperLeg.R', 'LowerLeg.R', 'Foot.R', 'PoleTarget.R'}
WEAPONS = ['AK', 'GrenadeLauncher', 'Knife_1', 'Knife_2', 'Pistol', 'Revolver', 'Revolver_Small', 'RocketLauncher',
           'ShortCannon', 'Shotgun', 'Shovel', 'SMG', 'Sniper', 'Sniper_2']
HEIGHT = 1.2
meta = {}


def character(file, variants, anim='Idle_Shoot', t=0.0):
    """variants: name -> (recolour dict, body budget, leg budget); budget None keeps the full model"""
    g = Gltf(f'{KIT}/Characters/{file}.gltf')
    g.pose(anim, t)
    nm = g.names()
    hips = g.world(g.find('Hips')[0])[:3, 3]
    ul = g.world(g.find('UpperLeg.L')[0])[:3, 3]
    out = {}
    for vname, (recolor, budget, leg_budget) in variants.items():
        body, legl, legr = [], [], []
        ymin = None
        for i in g.mesh_nodes():
            if nm[i] in WEAPONS:
                continue
            r = g.node_geometry(i, recolor=recolor)
            if r is None:
                continue
            P, N, C, J = r
            ymin = P[:, 1].min() if ymin is None else min(ymin, P[:, 1].min())
            jt = np.array(J, object).reshape(-1, 3)
            for k in range(len(jt)):
                tl = sum(j in LEG_L for j in jt[k]); tr = sum(j in LEG_R for j in jt[k])
                dst = legl if tl >= 2 else legr if tr >= 2 else body
                dst.append((P[3 * k:3 * k + 3], C[3 * k:3 * k + 3], N[3 * k:3 * k + 3]))
        allP = np.concatenate([x[0] for L in (body, legl, legr) for x in L])
        h = allP[:, 1].max() - ymin
        sc = HEIGHT / h

        def norm(p):
            q = (p - np.array([hips[0], ymin, hips[2]])) * sc
            return q @ ROT_Y180.T

        parts = {}
        for pn, L, b in (('body', body, budget), ('leg_a', legl, leg_budget), ('leg_b', legr, leg_budget)):
            P = norm(np.concatenate([x[0] for x in L])); C = np.concatenate([x[1] for x in L])
            N = np.concatenate([x[2] for x in L]) @ ROT_Y180.T
            parts[pn] = build_part(group_by_color(P, C, N), b)
        if parts['leg_a'][0][:, 0].mean() > 0:
            parts['leg_a'], parts['leg_b'] = parts['leg_b'], parts['leg_a']
        write(f'{file.lower()}_{vname}', parts)
        out = dict(scale=sc, hip=float((ul[1] - ymin) * sc), norm=norm)
    return g, out


def guns(g, norm, mapping, budget=560, gun_scale=0.46):
    ak = g.find('AK')[0]
    O = norm(g.world(ak)[:3, 3][None, :])[0]
    parts = {}
    for game_id, (node, recolor) in mapping.items():
        i = g.find(node)[0]
        P, N, C, J = g.node_geometry(i, recolor=recolor)
        P = (norm(P) - O) / gun_scale
        parts[game_id] = build_part(group_by_color(P, C, N @ ROT_Y180.T), budget)
    write('guns', parts)
    return O


TANK_YCUT = 1.22


def tank():
    g = Gltf(f'{KIT}/Environment/Tank.gltf')
    out = {}
    for team, rec in (('blue', {'Tank_Main': hexc(0x3478f6), 'Tank_Main2': hexc(0x2459c4)}),
                      ('red', {'Tank_Main': hexc(0xe5483f), 'Tank_Main2': hexc(0xa8302a)})):
        P, N, C, J = g.node_geometry(0, recolor=rec)
        # the barrel points to +z in the source: turn it to -z; sized so the turret pivot sits at y 1.5,
        # where game.gd has always put the turret node
        P = P @ ROT_Y180.T
        N = N @ ROT_Y180.T
        sc = 1.5 / TANK_YCUT
        P = P * sc
        t = P.reshape(-1, 3, 3); c = C.reshape(-1, 3, 3); n = N.reshape(-1, 3, 3)
        ycut = TANK_YCUT * sc
        tur = t[:, :, 1].mean(1) > ycut
        piv = np.array([0, ycut, -0.25])
        parts = {'hull': build_part(group_by_color(t[~tur].reshape(-1, 3), c[~tur].reshape(-1, 3), n[~tur].reshape(-1, 3)), None),
                 'turret': build_part(group_by_color((t[tur] - piv).reshape(-1, 3), c[tur].reshape(-1, 3), n[tur].reshape(-1, 3)), None)}
        write(f'tank_{team}', parts)
        out = dict(scale=sc, pivot_y=float(ycut))
    return out


def ship():
    s = fbx_lite.Scene(f'{SRC}/ships/Sail ship.fbx')
    tris, cols = [], []
    for n, P, C, N in s.meshes():
        tris.append(P); cols.append(np.repeat(lin_to_srgb(C), 3, 0))
    P = np.concatenate(tris) @ ROT_Y180.T
    C = np.concatenate(cols)
    sc = 13.0 / (P[:, 2].max() - P[:, 2].min())
    P = P * sc
    P[:, 2] -= (P[:, 2].max() + P[:, 2].min()) / 2
    # every triangle kept; the FBX has no normals we read, so they are rebuilt
    parts = {'hull': build_part(group_by_color(P, C), None)}
    write('ship', parts)
    return dict(scale=sc, ymax=float(P[:, 1].max()), zmin=float(P[:, 2].min()), xmax=float(P[:, 0].max()))


if __name__ == '__main__':
    BLUE = hexc(0x3478f6); NAVY = hexc(0x2c3e70)
    CROWD, LEG = 1500, 150
    var = {}
    for k, sk in {'a': None, 'b': hexc(0xd9a272), 'c': hexc(0xa86d48)}.items():
        # the grey shoulder pads and helmet band in gold, so nothing on the squad is plain grey
        rc = {'Character_Main': BLUE, 'Pants': NAVY, 'Grey': hexc(0xf6b81c)}
        if sk is not None:
            rc['Skin'] = sk
        var[k] = (rc, CROWD, LEG)
    # the bought super soldier is big on screen: keep the whole model
    var['gold'] = ({'Character_Main': hexc(0xf6b81c), 'Pants': NAVY, 'Grey': BLUE}, None, None)
    g, sm = character('Character_Soldier', var)
    EG = hexc(0x8e2a25)
    ev = {'a': ({'Enemy_Red': hexc(0xe5483f), 'Grey': EG}, CROWD, LEG),
          'b': ({'Enemy_Red': hexc(0xd43c34), 'Skin': hexc(0xd9a272), 'Grey': EG}, CROWD, LEG),
          'boss': ({'Enemy_Red': hexc(0xe5483f), 'Grey': EG}, None, None)}
    ge, em = character('Character_Enemy', ev)
    # toy colours like the game's weapon icons: blue body, navy details, yellow trim, red grip
    TOY = {'Grey': hexc(0x2f6fe8), 'Grey2': hexc(0x2459c4), 'DarkGrey': hexc(0x1d2b4f), 'Black': hexc(0x1d2b4f),
           'LightGrey': hexc(0xf6b81c), 'Wood': hexc(0xe5483f), 'DarkWood': hexc(0xb8322b), 'Red': hexc(0xe5483f)}
    O = guns(g, sm['norm'], {
        'pistol': ('Pistol', TOY), 'smg': ('SMG', TOY), 'shotgun': ('Shotgun', TOY), 'rifle': ('AK', TOY),
        'sniper': ('Sniper', TOY), 'rocket': ('RocketLauncher', TOY),
        'plasma': ('Sniper_2', {'Black': hexc(0x2a3a52), 'Grey': hexc(0x35d0ff), 'DarkGrey': hexc(0xe9edf2), 'Grey2': hexc(0x9be8ff), 'LightGrey': hexc(0xffffff)})})
    tk = tank()
    sh = ship()
    info = {'soldier_hip': sm['hip'], 'enemy_hip': em['hip'], 'gun_offset': [float(x) for x in O], 'tank': tk, 'ship': sh}
    print(json.dumps(info, indent=1))
