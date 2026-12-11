"""Small glTF reader for the Quaternius packs: node transforms, a pose from an animation,
skinning, and material colours baked into vertex colours."""
import json, base64, struct, os
import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def trs(t, r, s):
    m = np.eye(4)
    m[:3, :3] = quat_mat(r) * np.array(s)[None, :]
    m[:3, 3] = t
    return m


def lin_to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


class Gltf:
    def __init__(self, path):
        self.g = json.load(open(path))
        self.dir = os.path.dirname(path)
        self.bufs = []
        for b in self.g["buffers"]:
            u = b["uri"]
            if u.startswith("data:"):
                self.bufs.append(base64.b64decode(u.split(",", 1)[1]))
            else:
                self.bufs.append(open(os.path.join(self.dir, u), "rb").read())
        n = len(self.g["nodes"])
        self.parent = [-1] * n
        for i, nd in enumerate(self.g["nodes"]):
            for c in nd.get("children", []):
                self.parent[c] = i
        self.local = {}
        for i, nd in enumerate(self.g["nodes"]):
            self.local[i] = [np.array(nd.get("translation", [0, 0, 0]), float),
                             np.array(nd.get("rotation", [0, 0, 0, 1]), float),
                             np.array(nd.get("scale", [1, 1, 1]), float)]

    def acc(self, i):
        a = self.g["accessors"][i]
        bv = self.g["bufferViews"][a["bufferView"]]
        dt = CT[a["componentType"]]
        nc = NC[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        isz = np.dtype(dt).itemsize * nc
        buf = self.bufs[bv["buffer"]]
        if stride and stride != isz:
            out = np.empty((a["count"], nc), dt)
            for k in range(a["count"]):
                out[k] = np.frombuffer(buf, dt, nc, off + k * stride)
        else:
            out = np.frombuffer(buf, dt, a["count"] * nc, off).reshape(a["count"], nc)
        if a.get("normalized"):
            out = out.astype(float) / np.iinfo(dt).max
        return out

    def names(self):
        return [n.get("name") for n in self.g["nodes"]]

    def find(self, name):
        return [i for i, n in enumerate(self.g["nodes"]) if n.get("name") == name]

    def pose(self, anim_name, t):
        """set local transforms from an animation sampled at time t (seconds, clamped)"""
        for a in self.g["animations"]:
            if a["name"] != anim_name:
                continue
            for ch in a["channels"]:
                s = a["samplers"][ch["sampler"]]
                tin = self.acc(s["input"])[:, 0]
                vout = self.acc(s["output"])
                tt = min(max(t, tin[0]), tin[-1])
                k = int(np.searchsorted(tin, tt, side="right") - 1)
                k = min(max(k, 0), len(tin) - 1)
                k2 = min(k + 1, len(tin) - 1)
                f = 0.0 if k2 == k else (tt - tin[k]) / (tin[k2] - tin[k])
                v = vout[k] * (1 - f) + vout[k2] * f
                path = ch["target"]["path"]
                node = ch["target"]["node"]
                if path == "translation":
                    self.local[node][0] = v.astype(float)
                elif path == "rotation":
                    v = v / np.linalg.norm(v)
                    self.local[node][1] = v.astype(float)
                elif path == "scale":
                    self.local[node][2] = v.astype(float)
            return True
        raise KeyError(anim_name)

    def world(self, i):
        m = trs(*self.local[i])
        p = self.parent[i]
        while p >= 0:
            m = trs(*self.local[p]) @ m
            p = self.parent[p]
        return m

    def mat_color(self, mi):
        if mi is None:
            return np.array([0.8, 0.8, 0.8])
        m = self.g["materials"][mi]
        c = m.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.8, 0.8, 0.8, 1])
        return np.array(c[:3], float)

    def mat_name(self, mi):
        return None if mi is None else self.g["materials"][mi].get("name")

    def mesh_nodes(self):
        return [i for i, n in enumerate(self.g["nodes"]) if "mesh" in n]

    def node_geometry(self, ni, recolor=None, skip_mats=()):
        """posed world-space triangles of one node: (pos[N,3], nrm[N,3], col[N,3] sRGB, dominant joint name per vertex)"""
        nd = self.g["nodes"][ni]
        mesh = self.g["meshes"][nd["mesh"]]
        skin = self.g["skins"][nd["skin"]] if "skin" in nd else None
        if skin:
            joints = skin["joints"]
            ibm = self.acc(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            jm = np.array([self.world(j) @ ibm[k] for k, j in enumerate(joints)])
        W = self.world(ni)
        P, N, C, J = [], [], [], []
        for pr in mesh["primitives"]:
            mn = self.mat_name(pr.get("material"))
            if mn in skip_mats:
                continue
            at = pr["attributes"]
            pos = self.acc(at["POSITION"]).astype(float)
            nrm = self.acc(at["NORMAL"]).astype(float)
            idx = self.acc(pr["indices"])[:, 0] if "indices" in pr else np.arange(len(pos))
            if skin:
                jo = self.acc(at["JOINTS_0"]).astype(int)
                we = self.acc(at["WEIGHTS_0"]).astype(float)
                M = np.einsum("vk,vkij->vij", we, jm[jo])
                ph = np.concatenate([pos, np.ones((len(pos), 1))], 1)
                pw = np.einsum("vij,vj->vi", M, ph)[:, :3]
                nw = np.einsum("vij,vj->vi", M[:, :3, :3], nrm)
                dom = [self.g["nodes"][joints[jo[v, np.argmax(we[v])]]].get("name") for v in range(len(pos))]
            else:
                ph = np.concatenate([pos, np.ones((len(pos), 1))], 1)
                pw = (W @ ph.T).T[:, :3]
                nw = (W[:3, :3] @ nrm.T).T
                pn = self.parent[ni]
                dom = [self.g["nodes"][pn].get("name") if pn >= 0 else None] * len(pos)
            nw = nw / np.maximum(np.linalg.norm(nw, axis=1, keepdims=True), 1e-9)
            base = self.mat_color(pr.get("material"))
            if recolor and mn in recolor:
                col = np.tile(np.array(recolor[mn], float), (len(pos), 1))
            else:
                col = np.tile(lin_to_srgb(base), (len(pos), 1))
                if "COLOR_0" in at:
                    vc = self.acc(at["COLOR_0"]).astype(float)[:, :3]
                    col = col * lin_to_srgb(vc)
            P.append(pw[idx]); N.append(nw[idx]); C.append(col[idx]); J += [dom[k] for k in idx]
        if not P:
            return None
        return np.concatenate(P), np.concatenate(N), np.concatenate(C), J

    def is_hidden_chain(self, ni):
        return False
