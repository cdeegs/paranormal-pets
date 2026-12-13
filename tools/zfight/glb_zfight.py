"""Find z-fighting inside a .glb: triangles in the same plane, facing the same way, overlapping, with a different look.

Usage: python -I glb_zfight.py file.glb [--fix out.glb] [--json report.json]
A triangle's look is its material plus its UV centre (these voxel meshes colour faces through a palette texture) and vertex colour.
--fix moves the smaller of each fighting pair along its normal by NUDGE (0.02 studs, about 1/50 of a voxel), so the surface in
front wins and nothing visible changes shape. Works on the plain GLBs our Blender scripts export (no Draco, no sparse accessors).
"""
import json, struct, sys
import numpy as np

NUDGE = 0.02
PLANE_Q = 0.004  # plane distance bucket (studs)
MIN_AREA = 0.01  # overlap area that counts (square studs)

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def load(path):
    data = open(path, "rb").read()
    magic, ver, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "not a glb"
    off = 12
    js = None
    binc = None
    while off < length:
        clen, ctype = struct.unpack_from("<II", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(chunk)
        elif ctype == 0x004E4942:
            binc = bytearray(chunk)
        off += 8 + clen
    return js, binc


def accessor(js, binc, i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    dt = np.dtype(COMP[a["componentType"]])
    n = NCOMP[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0) or dt.itemsize * n
    count = a["count"]
    out = np.empty((count, n), dtype=dt)
    raw = np.frombuffer(binc, dtype=np.uint8, count=stride * (count - 1) + dt.itemsize * n, offset=start)
    for c in range(n):
        idx = np.arange(count) * stride + c * dt.itemsize
        out[:, c] = np.frombuffer(raw[np.add.outer(idx, np.arange(dt.itemsize)).ravel()].tobytes(), dtype=dt)
    if a.get("normalized") and dt != np.float32:
        out = out.astype(np.float64) / np.iinfo(dt).max
    return out, start, stride, dt, n


def node_mats(js):
    mats = {}

    def walk(i, parent):
        nd = js["nodes"][i]
        m = np.eye(4)
        if "matrix" in nd:
            m = np.array(nd["matrix"]).reshape(4, 4).T
        else:
            t = np.array(nd.get("translation", [0, 0, 0]))
            q = nd.get("rotation", [0, 0, 0, 1])
            s = np.array(nd.get("scale", [1, 1, 1]))
            x, y, z, w = q
            r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            m[:3, :3] = r * s
            m[:3, 3] = t
        mats[i] = parent @ m
        for c in nd.get("children", []):
            walk(c, mats[i])

    for s in js.get("scenes", [{"nodes": list(range(len(js["nodes"])))}]):
        for i in s["nodes"]:
            walk(i, np.eye(4))
    return mats


def tri_overlap_area(a, b):
    """Overlap area of two convex 2D polygons (Sutherland-Hodgman)."""
    def clip(poly, p1, p2):
        out = []
        n = len(poly)
        for i in range(n):
            cur, prev = poly[i], poly[i - 1]
            def inside(p):
                return (p2[0] - p1[0]) * (p[1] - p1[1]) - (p2[1] - p1[1]) * (p[0] - p1[0]) >= -1e-9
            def inter(p, q):
                dx, dy = q[0] - p[0], q[1] - p[1]
                ex, ey = p2[0] - p1[0], p2[1] - p1[1]
                den = dx * ey - dy * ex
                if abs(den) < 1e-12:
                    return p
                t = ((p1[0] - p[0]) * ey - (p1[1] - p[1]) * ex) / den
                return (p[0] + t * dx, p[1] + t * dy)
            if inside(cur):
                if not inside(prev):
                    out.append(inter(prev, cur))
                out.append(cur)
            elif inside(prev):
                out.append(inter(prev, cur))
        return out

    def ccw(p):
        s = sum((p[(i + 1) % len(p)][0] - p[i][0]) * (p[(i + 1) % len(p)][1] + p[i][1]) for i in range(len(p)))
        return p if s < 0 else p[::-1]

    poly = ccw([tuple(x) for x in a])
    clipper = ccw([tuple(x) for x in b])
    for i in range(len(clipper)):
        if not poly:
            return 0.0
        poly = clip(poly, clipper[i - 1], clipper[i])
    if len(poly) < 3:
        return 0.0
    s = 0.0
    for i in range(len(poly)):
        s += poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1]
    return abs(s) / 2


def analyse(js, binc):
    mats = node_mats(js)
    tris = []  # (world verts 3x3, normal, key, prim ref, local index triple)
    for ni, nd in enumerate(js["nodes"]):
        if "mesh" not in nd:
            continue
        M = mats.get(ni, np.eye(4))
        for pi, prim in enumerate(js["meshes"][nd["mesh"]]["primitives"]):
            attrs = prim["attributes"]
            pos, *_ = accessor(js, binc, attrs["POSITION"])
            pos = pos.astype(np.float64)
            uv = accessor(js, binc, attrs["TEXCOORD_0"])[0].astype(np.float64) if "TEXCOORD_0" in attrs else None
            col = accessor(js, binc, attrs["COLOR_0"])[0].astype(np.float64) if "COLOR_0" in attrs else None
            idx = accessor(js, binc, prim["indices"])[0].ravel().astype(np.int64) if "indices" in prim else np.arange(len(pos))
            wpos = (np.c_[pos, np.ones(len(pos))] @ M.T)[:, :3]
            for t in range(0, len(idx) - 2, 3):
                i0, i1, i2 = idx[t:t + 3]
                v = wpos[[i0, i1, i2]]
                n = np.cross(v[1] - v[0], v[2] - v[0])
                ln = np.linalg.norm(n)
                if ln < 1e-9:
                    continue
                n = n / ln
                key = [prim.get("material", -1)]
                if uv is not None:
                    key += list(np.round(uv[[i0, i1, i2]].mean(0), 3))
                if col is not None:
                    key += list(np.round(col[[i0, i1, i2]].mean(0), 2))
                tris.append((v, n, tuple(key), (ni, pi), (i0, i1, i2), ln / 2))
    buckets = {}
    for k, (v, n, key, ref, ii, area) in enumerate(tris):
        nq = tuple(np.round(n, 2))
        d = float(np.dot(n, v[0]))
        buckets.setdefault((nq, int(round(d / PLANE_Q))), []).append(k)
    fights = []
    for (nq, dq), ks in buckets.items():
        cand = ks + buckets.get((nq, dq + 1), [])
        if len(cand) < 2:
            continue
        n = np.array(nq)
        a = np.argmax(np.abs(n))
        axes = [i for i in range(3) if i != a]
        for x in range(len(ks)):
            tx = tris[ks[x]]
            bx = tx[0][:, axes]
            for y in range(x + 1, len(cand)):
                ty = tris[cand[y]]
                if ty[2] == tx[2]:
                    continue
                by = ty[0][:, axes]
                if bx[:, 0].max() <= by[:, 0].min() or by[:, 0].max() <= bx[:, 0].min() or bx[:, 1].max() <= by[:, 1].min() or by[:, 1].max() <= bx[:, 1].min():
                    continue
                ov = tri_overlap_area(bx, by)
                if ov >= MIN_AREA:
                    fights.append((ks[x], cand[y], ov))
    return tris, fights


def main():
    path = sys.argv[1]
    js, binc = load(path)
    tris, fights = analyse(js, binc)
    total = sum(f[2] for f in fights)
    names = {}
    for a, b, ov in fights:
        for k in (a, b):
            ni = tris[k][3][0]
            nm = js["nodes"][ni].get("name", str(ni))
            names[nm] = names.get(nm, 0) + 1
    print(f"{path}: {len(tris)} tris, {len(fights)} fighting pairs, {total:.1f} sq studs")
    for nm, c in sorted(names.items(), key=lambda x: -x[1])[:15]:
        print(f"   {nm}: {c}")
    if "--fix" in sys.argv:
        out = sys.argv[sys.argv.index("--fix") + 1]
        # move the smaller triangle of each pair (and every vertex it uses) along its normal in local space
        moved = set()
        for a, b, ov in fights:
            small = a if tris[a][5] <= tris[b][5] else b
            moved.add(small)
        by_prim = {}
        for k in moved:
            v, n, key, ref, ii, area = tris[k]
            by_prim.setdefault(ref, []).append(k)
        for (ni, pi), ks in by_prim.items():
            prim = js["meshes"][js["nodes"][ni]["mesh"]]["primitives"][pi]
            pos, start, stride, dt, nc = accessor(js, binc, prim["attributes"]["POSITION"])
            M = node_mats(js)[ni]
            inv = np.linalg.inv(M[:3, :3])
            shift = {}
            for k in ks:
                v, n, key, ref, ii, area = tris[k]
                ln = inv @ (n * NUDGE)
                for vi in ii:
                    shift[vi] = ln
            for vi, d in shift.items():
                p = pos[vi].astype(np.float64) + d
                struct.pack_into("<3f", binc, start + vi * stride, *p)
            acc = js["accessors"][prim["attributes"]["POSITION"]]
            allp = accessor(js, binc, prim["attributes"]["POSITION"])[0]
            acc["min"] = [float(x) for x in allp.min(0)]
            acc["max"] = [float(x) for x in allp.max(0)]
        jb = json.dumps(js, separators=(",", ":")).encode()
        jb += b" " * ((4 - len(jb) % 4) % 4)
        bb = bytes(binc) + b"\0" * ((4 - len(binc) % 4) % 4)
        total_len = 12 + 8 + len(jb) + 8 + len(bb)
        with open(out, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(jb), 0x4E4F534A) + jb)
            f.write(struct.pack("<II", len(bb), 0x004E4942) + bb)
        print(f"   fixed {len(moved)} triangles -> {out}")


if __name__ == "__main__":
    main()
