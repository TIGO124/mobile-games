"""Minimal binary FBX (7.x) reader: meshes with per-polygon materials, model transforms, diffuse colours."""
import struct, zlib
import numpy as np


def _read_prop(d, o):
    t = chr(d[o]); o += 1
    if t == 'Y': return struct.unpack_from('<h', d, o)[0], o + 2
    if t == 'C': return bool(d[o]), o + 1
    if t == 'I': return struct.unpack_from('<i', d, o)[0], o + 4
    if t == 'F': return struct.unpack_from('<f', d, o)[0], o + 4
    if t == 'D': return struct.unpack_from('<d', d, o)[0], o + 8
    if t == 'L': return struct.unpack_from('<q', d, o)[0], o + 8
    if t in 'SR':
        n = struct.unpack_from('<I', d, o)[0]; o += 4
        b = d[o:o + n]
        return (b.decode('utf8', 'replace') if t == 'S' else b), o + n
    if t in 'fdlib':
        n, enc, cl = struct.unpack_from('<III', d, o); o += 12
        raw = d[o:o + cl]; o += cl
        if enc == 1: raw = zlib.decompress(raw)
        dt = {'f': '<f4', 'd': '<f8', 'l': '<i8', 'i': '<i4', 'b': 'u1'}[t]
        return np.frombuffer(raw, dt, n), o
    raise ValueError(t)


class Node:
    __slots__ = ('name', 'props', 'children')

    def __init__(s, name, props, children):
        s.name, s.props, s.children = name, props, children

    def get(s, name):
        for c in s.children:
            if c.name == name: return c
        return None

    def all(s, name):
        return [c for c in s.children if c.name == name]


def _read_node(d, o, wide):
    if wide:
        end, np_, pl = struct.unpack_from('<QQQ', d, o); o += 24
    else:
        end, np_, pl = struct.unpack_from('<III', d, o); o += 12
    nl = d[o]; o += 1
    if end == 0: return None, o + 0
    name = d[o:o + nl].decode('ascii', 'replace'); o += nl
    props = []
    for _ in range(np_):
        v, o = _read_prop(d, o)
        props.append(v)
    ch = []
    nullsz = 25 if wide else 13
    while o < end:
        if end - o == nullsz and d[o:o + nullsz] == b'\0' * nullsz:
            o += nullsz; break
        c, o = _read_node(d, o, wide)
        if c is None: break
        ch.append(c)
    return Node(name, props, ch), end


def load(path):
    d = open(path, 'rb').read()
    assert d[:18] == b'Kaydara FBX Binary', path
    ver = struct.unpack_from('<I', d, 23)[0]
    wide = ver >= 7500
    o = 27
    top = []
    while o < len(d) - 200:
        n, o2 = _read_node(d, o, wide)
        if n is None: break
        top.append(n); o = o2
    return Node('root', [], top), ver


def props70(n):
    out = {}
    p = n.get('Properties70')
    if p:
        for c in p.children:
            out[c.props[0]] = c.props[4:]
    return out


def euler_xyz(r):
    x, y, z = np.radians(r)
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Rz @ Ry @ Rx


class Scene:
    def __init__(self, path):
        self.root, self.ver = load(path)
        obj = self.root.get('Objects')
        self.objs = {}
        for c in obj.children:
            self.objs[c.props[0]] = c
        self.parent = {}
        self.links = {}
        for c in self.root.get('Connections').children:
            if c.props[0] == 'OO':
                a, b = c.props[1], c.props[2]
                self.links.setdefault(b, []).append(a)
                if a in self.objs and self.objs[a].name == 'Model':
                    self.parent[a] = b
        gs = props70(self.root.get('GlobalSettings')) if self.root.get('GlobalSettings') else {}
        self.unit = gs.get('UnitScaleFactor', [1.0])[0]
        self.up = gs.get('UpAxis', [1])[0]

    def local(self, mid):
        p = props70(self.objs[mid])
        t = np.array(p.get('Lcl Translation', [0, 0, 0]), float)
        r = np.array(p.get('Lcl Rotation', [0, 0, 0]), float)
        s = np.array(p.get('Lcl Scaling', [1, 1, 1]), float)
        pre = np.array(p.get('PreRotation', [0, 0, 0]), float)
        m = np.eye(4)
        m[:3, :3] = euler_xyz(pre) @ euler_xyz(r) @ np.diag(s)
        m[:3, 3] = t
        return m

    def world(self, mid):
        m = self.local(mid)
        p = self.parent.get(mid, 0)
        while p and p in self.objs:
            m = self.local(p) @ m
            p = self.parent.get(p, 0)
        return m

    def name(self, oid):
        return self.objs[oid].props[1].split('\x00')[0]

    def meshes(self):
        """yield (model_name, P[N,3] world tris, material colour per tri [T,3] sRGB, material name per tri)"""
        for mid, m in self.objs.items():
            if m.name != 'Model': continue
            kids = self.links.get(mid, [])
            geo = [k for k in kids if k in self.objs and self.objs[k].name == 'Geometry']
            mats = [k for k in kids if k in self.objs and self.objs[k].name == 'Material']
            if not geo: continue
            g = self.objs[geo[0]]
            V = g.get('Vertices').props[0].reshape(-1, 3)
            PI = g.get('PolygonVertexIndex').props[0]
            pm = None
            lm = g.get('LayerElementMaterial')
            if lm is not None:
                mm = lm.get('Materials').props[0]
                pm = mm if lm.get('MappingInformationType').props[0] == 'ByPolygon' else None
                if pm is None: pm = np.zeros(1, int) + mm[0]
            cols, names = [], []
            for k in mats:
                p = props70(self.objs[k])
                c = p.get('DiffuseColor', p.get('Diffuse', [0.8, 0.8, 0.8]))
                cols.append(np.array(c[:3], float)); names.append(self.name(k))
            W = self.world(mid)
            Vw = (W[:3, :3] @ V.T).T + W[:3, 3]
            tris, tc, tn = [], [], []
            poly, pi = [], 0
            for v in PI:
                if v < 0:
                    poly.append(-v - 1)
                    mi = int(pm[pi] if pm is not None and pi < len(pm) else (pm[0] if pm is not None else 0))
                    for k in range(1, len(poly) - 1):
                        tris.append((poly[0], poly[k], poly[k + 1]))
                        tc.append(cols[mi] if mi < len(cols) else np.array([.8, .8, .8]))
                        tn.append(names[mi] if mi < len(names) else '')
                    poly = []; pi += 1
                else:
                    poly.append(v)
            if not tris: continue
            T = np.array(tris)
            yield self.name(mid), Vw[T].reshape(-1, 3), np.array(tc), tn
