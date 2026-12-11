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


def build_part(tris_by_color, budget):
    """tris_by_color: list of (P[N,3] soup, C[N,3]); returns (P, N, C, idx) decimated to ~budget triangles.
    The whole part is decimated as one welded surface, then each new triangle takes the colour of the
    nearest source triangle, so colour borders don't block the decimation."""
    P0 = np.concatenate([p for p, c in tris_by_color]); C0 = np.concatenate([c for p, c in tris_by_color])
    key = np.round(P0, 5)
    V, inv = np.unique(key, axis=0, return_inverse=True)
    F = inv.reshape(-1, 3)
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    if len(F) > budget:
        s = pyfqmr.Simplify()
        s.setMesh(V.astype(np.float64), F.astype(np.int32))
        s.simplify_mesh(target_count=int(budget), aggressiveness=5, preserve_border=False, verbose=False)
        V, F, _ = s.getMesh()
    src_c = P0.reshape(-1, 3, 3).mean(1)
    src_n = np.cross(P0.reshape(-1, 3, 3)[:, 1] - P0.reshape(-1, 3, 3)[:, 0], P0.reshape(-1, 3, 3)[:, 2] - P0.reshape(-1, 3, 3)[:, 0])
    src_n /= np.maximum(np.linalg.norm(src_n, axis=1, keepdims=True), 1e-12)
    tc = C0.reshape(-1, 3, 3)[:, 0]
    nc = V[F].mean(1)
    nn = np.cross(V[F][:, 1] - V[F][:, 0], V[F][:, 2] - V[F][:, 0])
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
    tree = cKDTree(src_c)
    # vote: the triangle's centre and points a bit toward each corner each pick the nearest source triangle
    # that faces the same way; the colour with most votes wins
    T = V[F]
    samples = [nc] + [nc * 0.4 + T[:, k] * 0.6 for k in range(3)]
    votes = []
    for sp in samples:
        _, cand = tree.query(sp, k=min(12, len(src_c)))
        cand = cand.reshape(len(sp), -1)
        d = np.linalg.norm(src_c[cand] - sp[:, None, :], axis=2) * (2.2 - 1.2 * (src_n[cand] * nn[:, None, :]).sum(2))
        votes.append(cand[np.arange(len(sp)), d.argmin(1)])
    votes = np.stack(votes, 1)
    vc = np.round(tc[votes] * 255).astype(int)
    vk = vc[:, :, 0] * 65536 + vc[:, :, 1] * 256 + vc[:, :, 2]
    best = votes[:, 0].copy()
    for i in range(len(vk)):
        u, cnt = np.unique(vk[i], return_counts=True)
        if cnt.max() > 1 and vk[i, 0] != u[cnt.argmax()]:
            best[i] = votes[i, list(vk[i]).index(u[cnt.argmax()])]
    fcol = tc[best]
    PP, NN = smooth_normals(V, F)
    C = np.repeat(fcol, 3, 0)
    key = np.concatenate([np.round(PP, 5), np.round(NN, 3), np.round(C, 3)], 1)
    u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return PP[first], NN[first], C[first], inv.reshape(-1).astype(np.uint32)


def group_by_color(P, C):
    t = P.reshape(-1, 3, 3)
    tc = C.reshape(-1, 3, 3)[:, 0, :]
    keys = np.round(tc, 3)
    u, inv = np.unique(keys, axis=0, return_inverse=True)
    out = []
    for k in range(len(u)):
        m = inv.reshape(-1) == k
        out.append((t[m].reshape(-1, 3), np.repeat(tc[m], 3, 0)))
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


def character(file, variants, anim='Idle_Shoot', t=0.0, budget=600, leg_budget=48):
    g = Gltf(f'{KIT}/Characters/{file}.gltf')
    g.pose(anim, t)
    nm = g.names()
    hips = g.world(g.find('Hips')[0])[:3, 3]
    ul = g.world(g.find('UpperLeg.L')[0])[:3, 3]
    out = {}
    for vname, recolor in variants.items():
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
                dst.append((P[3 * k:3 * k + 3], C[3 * k:3 * k + 3]))
        allP = np.concatenate([np.concatenate([p for p, c in L]) for L in (body, legl, legr)])
        h = allP[:, 1].max() - ymin
        sc = HEIGHT / h

        def norm(p):
            q = (p - np.array([hips[0], ymin, hips[2]])) * sc
            return q @ ROT_Y180.T

        parts = {}
        for pn, L, b in (('body', body, budget), ('leg_a', legl, leg_budget), ('leg_b', legr, leg_budget)):
            P = norm(np.concatenate([p for p, c in L])); C = np.concatenate([c for p, c in L])
            parts[pn] = build_part(group_by_color(P, C), b)
        # after the 180 degree turn the model's left leg sits at +x; name legs by side: leg_a at -x
        if parts['leg_a'][0][:, 0].mean() > 0:
            parts['leg_a'], parts['leg_b'] = parts['leg_b'], parts['leg_a']
        write(f'{file.lower()}_{vname}', parts)
        out = dict(scale=sc, hip=float((ul[1] - ymin) * sc), norm=norm)
    return g, out


def guns(g, norm, mapping, budget=130, gun_scale=0.46):
    nm = g.names()
    ak = g.find('AK')[0]
    O = norm(g.world(ak)[:3, 3][None, :])[0]
    parts = {}
    for game_id, (node, recolor) in mapping.items():
        i = g.find(node)[0]
        P, N, C, J = g.node_geometry(i, recolor=recolor)
        P = (norm(P) - O) / gun_scale
        parts[game_id] = build_part(group_by_color(P, C), budget)
    write('guns', parts)
    return O


def tank():
    g = Gltf(f'{KIT}/Environment/Tank.gltf')
    out = {}
    for team, rec in (('blue', {'Tank_Main': hexc(0x3478f6), 'Tank_Main2': hexc(0x2459c4)}),
                      ('red', {'Tank_Main': hexc(0xe5483f), 'Tank_Main2': hexc(0xa8302a)})):
        P, N, C, J = g.node_geometry(0, recolor=rec)
        # facing: the barrel sticks out toward +z in the source; turn it to -z and size it like the old tank (~4.7 long)
        P = P @ ROT_Y180.T
        # sized so the turret pivot sits at y 1.5, where game.gd has always put the turret node
        sc = 1.5 / TANK_YCUT
        P = P * sc
        t = P.reshape(-1, 3, 3); c = C.reshape(-1, 3, 3)
        cy = t[:, :, 1].mean(1)
        ycut = TANK_YCUT * sc
        tur = cy > ycut
        piv = np.array([0, ycut, 0.0])
        piv = np.array([0, ycut, -0.25])
        Pt = t[tur].reshape(-1, 3) - piv
        parts = {'hull': build_part(group_by_color(t[~tur].reshape(-1, 3), c[~tur].reshape(-1, 3)), 900),
                 'turret': build_part(group_by_color(Pt, c[tur].reshape(-1, 3)), 500)}
        write(f'tank_{team}', parts)
        out = dict(scale=sc, pivot_y=float(ycut), zmin=float(P[:, 2].min()))
    return out


TANK_YCUT = 1.22


def ship():
    s = fbx_lite.Scene(f'{SRC}/ships/Sail ship.fbx')
    tris, cols = [], []
    for n, P, C, N in s.meshes():
        tris.append(P); cols.append(np.repeat(lin_to_srgb(C), 3, 0))
    P = np.concatenate(tris) @ ROT_Y180.T
    C = np.concatenate(cols)
    ln = P[:, 2].max() - P[:, 2].min()
    sc = 13.0 / ln
    P = P * sc
    P[:, 1] -= 0.0
    P[:, 2] -= (P[:, 2].max() + P[:, 2].min()) / 2
    parts = {'hull': build_part(group_by_color(P, C), 1800)}
    write('ship', parts)
    return dict(scale=sc, ymax=float(P[:, 1].max()), zmin=float(P[:, 2].min()), zmax=float(P[:, 2].max()), xmax=float(P[:, 0].max()))


if __name__ == '__main__':
    BLUE = hexc(0x3478f6); NAVY = hexc(0x2c3e70)
    skins = {'a': None, 'b': hexc(0xd9a272), 'c': hexc(0xa86d48)}
    var = {}
    for k, sk in skins.items():
        rc = {'Character_Main': BLUE, 'Pants': NAVY}
        if sk is not None:
            rc['Skin'] = sk
        var[k] = rc
    var['gold'] = {'Character_Main': hexc(0xf6b81c), 'Pants': NAVY}
    g, sm = character('Character_Soldier', var)
    ev = {'a': {'Enemy_Red': hexc(0xe5483f)}, 'b': {'Enemy_Red': hexc(0xd43c34), 'Skin': hexc(0xd9a272)}}
    ge, em = character('Character_Enemy', ev)
    O = guns(g, sm['norm'], {
        'pistol': ('Pistol', None), 'smg': ('SMG', None), 'shotgun': ('Shotgun', None), 'rifle': ('AK', None),
        'sniper': ('Sniper', None), 'rocket': ('RocketLauncher', None),
        'plasma': ('Sniper_2', {'Black': hexc(0x2a3a52), 'Grey': hexc(0x35d0ff), 'DarkGrey': hexc(0xe9edf2), 'Grey2': hexc(0x9be8ff), 'LightGrey': hexc(0xffffff)})})
    tk = tank()
    sh = ship()
    info = {'soldier_hip': sm['hip'], 'enemy_hip': em['hip'], 'gun_offset': [float(x) for x in O], 'tank': tk, 'ship': sh}
    print(json.dumps(info, indent=1))
