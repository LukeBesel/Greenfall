"""Modelling, baking and texture tools shared by lumi.py and juno.py (Blender 5.3).
Blender space: Z up, the robot faces +Y, metres. glTF export turns that into Y up, facing -Z.
Textures are composed in numpy from baked position / normal / AO / edge maps, so all wear follows the shape."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.dirname(HERE)
# material ids
CREAM, GRAPH, RUBBER, STEEL, ORANGE, CYAN, DARK, AMBER, LEAF, SOIL, RED, PATCH = range(12)
VISOR, GLASS = 20, 21


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def sup(t, p):
    """Point on a unit superellipse at angle t."""
    c, s = math.cos(t), math.sin(t)
    k = (abs(c) ** p + abs(s) ** p) ** (-1.0 / p)
    return c * k, s * k


class Part:
    def __init__(self, name, pivot=(0, 0, 0), angle=38):
        self.name, self.pivot, self.angle = name, Vector(pivot), angle
        self.bm = bmesh.new()
        self.lay = self.bm.faces.layers.int.new("mid")

    def grid(self, P, mids, ref=None, close=True, flip=False):
        """P: rows of points. mids: one id or one per strip. ref: a point (or callable) the faces look away from."""
        rows, cols = len(P), len(P[0])
        V = [[self.bm.verts.new(Vector(p)) for p in r] for r in P]
        F = []
        for i in range(rows - 1):
            m = mids if isinstance(mids, int) else mids[i]
            for j in range(cols if close else cols - 1):
                k = (j + 1) % cols
                f = self.bm.faces.new((V[i][j], V[i][k], V[i + 1][k], V[i + 1][j]))
                f[self.lay] = m
                F.append(f)
        self.bm.normal_update()
        if ref is not None:
            s = sum(f.normal.dot(f.calc_center_median() - Vector(ref)) * f.calc_area() for f in F)
            flip = flip != (s < 0)
        if flip:
            bmesh.ops.reverse_faces(self.bm, faces=F)
        vs = list({v for r in V for v in r})
        bmesh.ops.remove_doubles(self.bm, verts=vs, dist=1e-6)

    def lathe(self, prof, mids, o=(0, 0, 0), axis=(0, 0, 1), segs=40, phase=0.0):
        """prof: (radius, height) pairs, listed so the surface is outside when walking up the axis... orientation is fixed by winding."""
        o, ax = Vector(o), Vector(axis).normalized()
        q = Vector((0, 0, 1)).rotation_difference(ax)
        rows = []
        for r, h in prof:
            rows.append([o + q @ Vector((r * math.cos(a), r * math.sin(a), h)) for a in
                         (phase + 2 * math.pi * j / segs for j in range(segs))])
        # signed profile area decides the outside
        a = sum(prof[i][0] * prof[i + 1][1] - prof[i + 1][0] * prof[i][1] for i in range(len(prof) - 1))
        a += prof[-1][0] * prof[0][1] - prof[0][0] * prof[-1][1]
        self.grid(rows, mids, flip=(a < 0))

    def patch(self, S, c, half, lift, mid, p=5.0, bevel=0.004, skirt=0.006, rings=4, segs=36, side=None, dish=0.0):
        """A raised plate on the surface S(u, v) -> point, with a rounded edge and a skirt that sinks into the surface."""
        u0, v0 = c
        e = 1e-3

        def at(u, v, h):
            a = Vector(S(u, v))
            n = (Vector(S(u + e, v)) - Vector(S(u - e, v))).cross(Vector(S(u, v + e)) - Vector(S(u, v - e))).normalized()
            return a, n
        ctr = Vector(S(u0, v0))
        sgn = 1.0
        a, n = at(u0, v0, 0)
        if side is not None and n.dot(Vector(side)) < 0:
            sgn = -1.0
        rows = []
        m = min(half)
        specs = [(k / rings * (1 - bevel / m), lift - dish * (1 - (k / rings) ** 2)) for k in range(rings + 1)]
        specs += [(1 - 0.3 * bevel / m, lift - 0.3 * bevel), (1.0, lift - bevel), (1.0, -skirt)]
        for k, h in specs:
            row = []
            for j in range(segs):
                x, y = sup(2 * math.pi * j / segs, p)
                # keep the bevel an even width on long plates
                uu = u0 + x * (half[0] - m * (1 - k)) if k > 1 - 1.2 * bevel / m else u0 + x * half[0] * k
                vv = v0 + y * (half[1] - m * (1 - k)) if k > 1 - 1.2 * bevel / m else v0 + y * half[1] * k
                a, n = at(uu, vv, h)
                row.append(a + n * (sgn * h))
            rows.append(row)
        mids = [mid] * (len(rows) - 1)
        inner = ctr - at(u0, v0, 0)[1] * (sgn * 0.5)
        self.grid(rows, mids, ref=inner)

    def tube(self, pts, r, mid, sides=10, closed=False, caps=True):
        P = [Vector(p) for p in pts]
        n = len(P)
        R = r if hasattr(r, "__len__") else [r] * n
        rows, prev = [], None
        for i in range(n):
            a, b = (P[i - 1], P[(i + 1) % n]) if closed else (P[max(i - 1, 0)], P[min(i + 1, n - 1)])
            d = (b - a).normalized()
            up = prev if prev else (Vector((1, 0, 0)) if abs(d.x) < 0.8 else Vector((0, 1, 0)))
            nn = (up - d * up.dot(d)).normalized()
            prev = nn
            bb = d.cross(nn)
            rows.append([P[i] + (nn * math.cos(t) + bb * math.sin(t)) * R[i] for t in (2 * math.pi * k / sides for k in range(sides))])
        if closed:
            # line the last ring up with the first
            f = rows[0]
            best = min(range(sides), key=lambda s: sum((rows[-1][(k + s) % sides] - f[k]).length for k in range(sides)))
            rows.append([f[(k - best) % sides] for k in range(sides)])
        elif caps:
            rows = [[P[0]] * sides] + rows + [[P[-1]] * sides]
        bm0 = len(self.bm.faces)
        self.grid(rows, mid)
        F = list(self.bm.faces)[bm0:]
        self.bm.normal_update()
        s = 0
        for f in F:
            c = f.calc_center_median()
            q = min(P, key=lambda p: (p - c).length)
            s += f.normal.dot(c - q)
        if s < 0:
            bmesh.ops.reverse_faces(self.bm, faces=F)

    def box(self, size, mat, mid, bevel=0.006, segs=2, taper=1.0):
        """A bevelled box; mat places it, taper narrows the +Z end."""
        g = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = g["verts"]
        for v in vs:
            k = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        fs = {f for v in vs for f in v.link_faces}
        for f in fs:
            f[self.lay] = mid
        es = list({e for v in vs for e in v.link_edges})
        r = bmesh.ops.bevel(self.bm, geom=es, offset=min(bevel, min(size) * 0.45), segments=segs, affect='EDGES', profile=0.5)
        allv = set(v for v in vs if v.is_valid) | {v for f in r["faces"] for v in f.verts} | {v for f in fs if f.is_valid for v in f.verts}
        for f in r["faces"]:
            f[self.lay] = mid
        for v in allv:
            v.co = mat @ v.co

    def done(self, parent=None, triangulate=False):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-7, edges=self.bm.edges)
        for v in self.bm.verts:
            v.co -= self.pivot
        self.bm.to_mesh(me)
        self.bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        o.location = self.pivot
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(self.angle))
        if parent:
            bpy.context.view_layer.update()
            o.parent = parent
            o.matrix_parent_inverse = parent.matrix_world.inverted()
        return o


def frame(o, z, x=(1, 0, 0)):
    """A matrix at o whose Z axis is z and X axis is as near x as it can be."""
    z = Vector(z).normalized()
    x = Vector(x)
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(o)
    return m


def tris(objs):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == 'MESH')


# ---------------------------------------------------------------- helmet

class Helmet:
    """A closed shell with a visor opening, laid out in polar rows round the opening so the mesh stays clean."""
    def __init__(s, C, abc, p, vis, vis_c, vis_p, segs=72):
        s.C, s.abc, s.p, s.vis, s.vc, s.vp, s.segs = Vector(C), abc, p, vis, vis_c, vis_p, segs
        s.th = [2 * math.pi * j / segs for j in range(segs)]
        s.ph0 = [s._edge(t) for t in s.th]

    def S(s, th, ph):
        d = (math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th))
        r = sum(abs(d[i] / s.abc[i]) ** s.p for i in range(3)) ** (-1.0 / s.p)
        return s.C + Vector(d) * r

    def N(s, pt):
        q = Vector(pt) - s.C
        return Vector([math.copysign(abs(q[i] / s.abc[i]) ** (s.p - 1) / s.abc[i], q[i]) for i in range(3)]).normalized()

    def _edge(s, th):
        lo, hi = 0.01, 1.5
        for _ in range(40):
            m = (lo + hi) / 2
            q = s.S(th, m) - s.C
            v = abs(q.x / s.vis[0]) ** s.vp + abs((q.z - s.vc) / s.vis[1]) ** s.vp
            lo, hi = (m, hi) if v < 1 else (lo, m)
        return lo

    def fb(s, sign):
        """The front (+1) or back (-1) of the shell as S(x, z), relative to the centre."""
        def f(x, z):
            k = max(1 - abs(x / s.abc[0]) ** s.p - abs(z / s.abc[2]) ** s.p, 1e-4)
            return s.C + Vector((x, sign * s.abc[1] * k ** (1 / s.p), z))
        return f

    def shell(s, part, groove_ph, n1=6, n2=16, lip=0.009, depth=0.034, gw=0.004, gd=0.007, mid=CREAM):
        rows, mids = [], []
        E = [s.S(t, a) for t, a in zip(s.th, s.ph0)]
        NN = [s.N(e) for e in E]
        inw = [(Vector((0, s.C.y, s.C.z + s.vc)) + Vector((0, 0.2, 0)) - e) for e in E]
        inw = [(v - n * v.dot(n)).normalized() for v, n in zip(inw, NN)]
        rows.append([e - n * depth + i * lip for e, n, i in zip(E, NN, inw)]); mids.append(DARK)
        rows.append([e - n * lip + i * lip for e, n, i in zip(E, NN, inw)]); mids.append(mid)
        for k in (30, 60):
            a = math.radians(k)
            rows.append([e - n * lip * (1 - math.sin(a)) + i * lip * math.cos(a) for e, n, i in zip(E, NN, inw)]); mids.append(mid)
        for k in range(n1):
            f = k / n1
            rows.append([s.S(t, a + (groove_ph - gw * 4 - a) * f) for t, a in zip(s.th, s.ph0)]); mids.append(mid)
        def ring(ph, d):
            r = [s.S(t, ph) for t in s.th]
            return [q - s.N(q) * d for q in r]
        g = groove_ph
        rows.append(ring(g - gw * 4, 0)); mids.append(mid)
        rows.append(ring(g - gw * 2.6, 0.0015)); mids.append(DARK)
        rows.append(ring(g - gw * 2.2, gd)); mids.append(DARK)
        rows.append(ring(g + gw * 2.2, gd)); mids.append(DARK)
        rows.append(ring(g + gw * 2.6, 0.0015)); mids.append(mid)
        for k in range(n2 + 1):
            f = k / n2
            rows.append(ring(g + gw * 4 + (math.pi - g - gw * 4) * f, 0)); mids.append(mid)
        part.grid(rows, mids[:-1], ref=s.C)
        s.E, s.NN, s.inw = E, NN, inw

    def gasket(s, part, r=0.010, back=0.017, inset=0.012, mid=RUBBER, sides=8):
        part.tube([e - n * back + i * inset for e, n, i in zip(s.E, s.NN, s.inw)], r, mid, sides=sides, closed=True)

    def glass(s, name, back=0.016, bulge=0.012, inset=0.012, rings=9, pivot=None):
        """The visor: one smooth convex pane with flat x/z UVs for the face display."""
        part = Part(name, pivot or s.C, angle=180)
        F = s.fb(1)
        rows = []
        for k in range(rings + 1):
            f = k / rings
            row = []
            for j, e in enumerate(s.E):
                q = e + s.inw[j] * inset - s.C
                x, z = q.x * f, s.vc + (q.z - s.vc) * f
                y = F(x, z).y - s.C.y
                row.append(s.C + Vector((x, y - back + bulge * (1 - f ** 4), z)))
            rows.append(row)
        part.grid(rows, VISOR, ref=s.C)
        return part


# ---------------------------------------------------------------- UVs and baking

def unwrap(objs, size=2048, margin=0.003):
    for o in bpy.context.view_layer.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=0.6, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=margin, rotate=True)
    bpy.ops.object.mode_set(mode='OBJECT')


def use_gpu(scene):
    scene.render.engine = 'CYCLES'
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences
        pr.compute_device_type = 'METAL'
        pr.get_devices()
        for d in pr.devices:
            d.use = d.type == 'METAL'
        scene.cycles.device = 'GPU'
    except Exception as ex:
        print("GPU off:", ex)


def bake_maps(objs, size, edge_r=0.011, ao_d=0.08):
    """World position, normal, AO, edge and id for every texel of the shared atlas."""
    sc = bpy.context.scene
    use_gpu(sc)
    sc.render.bake.margin = 6
    sc.render.bake.use_clear = True
    for o in objs:
        a = o.data.attributes.get("midf") or o.data.attributes.new("midf", 'FLOAT', 'FACE')
        src = o.data.attributes["mid"].data
        a.data.foreach_set("value", [float(d.value) + 1.0 for d in src])
        o.data.materials.clear()
    # bake one joined copy: far fewer scene syncs than one bake per part
    dup = []
    for o in objs:
        d = o.copy(); d.data = o.data.copy(); d.parent = None; d.matrix_world = o.matrix_world.copy()
        sc.collection.objects.link(d); dup.append(d)
    hidden = [o for o in sc.collection.objects if o.type == 'MESH' and o not in dup]
    for o in hidden: o.hide_render = True
    for o in bpy.context.view_layer.objects: o.select_set(o in dup)
    bpy.context.view_layer.objects.active = dup[0]
    bpy.ops.object.join()
    objs = [bpy.context.view_layer.objects.active]
    res = {}
    for kind in ("pos", "nrm", "aoedge", "id"):
        m = bpy.data.materials.new("bk_" + kind)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(em.outputs[0], out.inputs[0])
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        if kind == "pos":
            nt.links.new(geo.outputs["Position"], em.inputs[0])
        elif kind == "nrm":
            nt.links.new(geo.outputs["Normal"], em.inputs[0])
        elif kind == "id":
            at = nt.nodes.new("ShaderNodeAttribute")
            at.attribute_name = "midf"
            nt.links.new(at.outputs["Fac"], em.inputs[0])
        else:
            ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
            ao.samples = 32
            ao.inputs["Distance"].default_value = ao_d
            bv = nt.nodes.new("ShaderNodeBevel")
            bv.samples = 16
            bv.inputs["Radius"].default_value = edge_r
            dot = nt.nodes.new("ShaderNodeVectorMath")
            dot.operation = 'DOT_PRODUCT'
            nt.links.new(bv.outputs[0], dot.inputs[0])
            nt.links.new(geo.outputs["Normal"], dot.inputs[1])
            cb = nt.nodes.new("ShaderNodeCombineXYZ")
            nt.links.new(ao.outputs["AO"], cb.inputs[0])
            nt.links.new(dot.outputs["Value"], cb.inputs[1])
            nt.links.new(cb.outputs[0], em.inputs[0])
        img = bpy.data.images.new("bk_" + kind, size, size, float_buffer=True, alpha=True)
        img.colorspace_settings.name = 'Non-Color'
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = img
        nt.nodes.active = tx
        for o in objs:
            o.data.materials.clear()
            o.data.materials.append(m)
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        sc.cycles.samples = 24 if kind == "aoedge" else 1
        sc.cycles.use_denoising = False
        sc.render.bake.margin = 0 if kind == "id" else 6
        bpy.ops.object.bake(type='EMIT')
        px = np.empty(size * size * 4, np.float32)
        img.pixels.foreach_get(px)
        res[kind] = px.reshape(size, size, 4)
    bpy.data.objects.remove(objs[0])
    for o in hidden: o.hide_render = False
    return res


# ---------------------------------------------------------------- numpy texture tools

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.uint32) * np.uint32(374761393) + iy.astype(np.uint32) * np.uint32(668265263)
         + iz.astype(np.uint32) * np.uint32(2147483647) + np.uint32(seed * 7919 + 13))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = (h ^ (h >> np.uint32(16))) * np.uint32(2246822519)
    return ((h >> np.uint32(8)) & np.uint32(0xFFFF)).astype(np.float32) / 65535.0


def noise(P, freq, seed=0, octaves=4, gain=0.5):
    """Fractal value noise in 3D, 0..1."""
    tot, amp, out = 0.0, 1.0, np.zeros(len(P), np.float32)
    fr = np.asarray(freq, np.float32)
    for o in range(octaves):
        q = P * fr * (2.03 ** o) + 57.3 + o * 11.7
        i = np.floor(q).astype(np.int64)
        f = (q - i).astype(np.float32)
        f = f * f * (3 - 2 * f)
        v = 0
        for dx in (0, 1):
            wx = f[:, 0] if dx else 1 - f[:, 0]
            for dy in (0, 1):
                wy = f[:, 1] if dy else 1 - f[:, 1]
                for dz in (0, 1):
                    wz = f[:, 2] if dz else 1 - f[:, 2]
                    v = v + wx * wy * wz * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed + o)
        out += v * amp
        tot += amp
        amp *= gain
    return out / tot


def lin(hexs):
    c = np.array([int(hexs[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def text_mask(text, w=1024, h=256, stencil=True):
    """Render text with Blender's own font into a mask."""
    sc = bpy.data.scenes.new("txt")
    cu = bpy.data.curves.new("t", 'FONT')
    cu.body = text
    cu.align_x, cu.align_y = 'CENTER', 'CENTER'
    f = os.path.join(OUT, '..', '..', '..', 'ui/fonts/barlow/Barlow-Bold.ttf')
    if os.path.exists(f):
        cu.font = bpy.data.fonts.load(f)
    o = bpy.data.objects.new("t", cu)
    sc.collection.objects.link(o)
    m = bpy.data.materials.new("t")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (1, 1, 1, 1)
    nt.links.new(e.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    cu.materials.append(m)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.type = 'ORTHO'
    cam.location = (0, 0, 5)
    sc.collection.objects.link(cam)
    sc.camera = cam
    with bpy.context.temp_override(scene=sc, view_layer=sc.view_layers[0]):
        sc.view_layers[0].update()
        cam.data.ortho_scale = max(o.dimensions.x * 1.16, o.dimensions.y * 1.12 * w / h)
        sc.render.engine = 'CYCLES'
        sc.cycles.samples = 16
        sc.view_settings.view_transform = 'Raw'
        sc.render.resolution_x, sc.render.resolution_y = w, h
        sc.render.image_settings.file_format = 'PNG'
        p = os.path.join(bpy.app.tempdir, "txt.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True, scene=sc.name)
    im = bpy.data.images.load(p)
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(h, w, 4)[:, :, 0].copy()
    bpy.data.images.remove(im)
    bpy.data.scenes.remove(sc)
    return a


def stamp(mask, u, v):
    """Sample a mask at u, v in 0..1 (0 outside)."""
    h, w = mask.shape
    ok = (u > 0) & (u < 1) & (v > 0) & (v < 1)
    x = np.clip(u, 0, 1) * (w - 1.001)
    y = np.clip(v, 0, 1) * (h - 1.001)
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    a = mask[j, i] * (1 - fx) * (1 - fy) + mask[j, i + 1] * fx * (1 - fy) + mask[j + 1, i] * (1 - fx) * fy + mask[j + 1, i + 1] * fx * fy
    return a * ok


def recycle_sdf(x, y, r):
    """Three chasing bent arrows (the generic recycling mark), about 0..1 inside. Original drawing."""
    out = np.zeros_like(x)
    for k in range(3):
        a = 2 * math.pi * k / 3
        X = (x * math.cos(a) + y * math.sin(a)) / r
        Y = (-x * math.sin(a) + y * math.cos(a)) / r
        # a bar along the bottom side of the triangle, then an arrow head
        # each arrow starts on one side, bends round the corner and points along the next side
        bar = (np.abs(Y + 0.52) < 0.165) & (X > -0.62 - (Y + 0.52) * 0.58) & (X < 0.16)
        head = (X >= 0.16) & (X < 0.60) & (np.abs(Y + 0.52) < 0.33 * (0.60 - X) / 0.44)
        out = np.maximum(out, (bar | head).astype(np.float32))
    return out


PALETTE = {CREAM: "#d9d2c4", GRAPH: "#2f3134", RUBBER: "#1d1e20", STEEL: "#8d8a84", ORANGE: "#cf6f26", CYAN: "#3fd6e6",
           DARK: "#141517", AMBER: "#ffab3d", LEAF: "#5c7a3a", SOIL: "#3a2c20", RED: "#c8321f", PATCH: "#a7a9a8"}
ROUGH = {CREAM: 0.42, GRAPH: 0.5, RUBBER: 0.78, STEEL: 0.34, ORANGE: 0.45, CYAN: 0.3, DARK: 0.7, AMBER: 0.25, LEAF: 0.55, SOIL: 0.95, RED: 0.25, PATCH: 0.38}
METAL = {STEEL: 1.0, PATCH: 1.0}


def compose(maps, size, detail, z0, z1, wear=1.0, grime=1.0, seed=1, scuff=None, cyan=(0.03, 0.50, 0.66)):
    """Build base colour, ORM, normal and emission for the atlas. `detail(P, N, mid)` returns a dict of extras:
    height (m), groove 0..1, paint [(mask, hex)], bolts 0..1, emit [(mask, rgb)]."""
    idm = maps["id"][:, :, 0]
    ok = idm > 0.5
    # spread ids outward a few texels so the margin gets a material too
    ids = np.where(ok, np.round(idm) - 1, -1).astype(np.int32)
    for _ in range(6):
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(ids, sh, ax)
            ids = np.where((ids < 0) & (r >= 0), r, ids)
    sel = ids >= 0
    P = maps["pos"][sel][:, :3].astype(np.float32)
    N = maps["nrm"][sel][:, :3].astype(np.float32)
    ln = np.linalg.norm(N, axis=1, keepdims=True)
    N = N / np.maximum(ln, 1e-5)
    ao = np.clip(maps["aoedge"][sel][:, 0], 0, 1)
    edge = np.clip(1 - maps["aoedge"][sel][:, 1], 0, 1)
    mid = ids[sel]
    D = detail(P, N, mid)
    n = len(P)
    col = np.zeros((n, 3), np.float32)
    rough = np.zeros(n, np.float32)
    metal = np.zeros(n, np.float32)
    for k, hx in PALETTE.items():
        s = mid == k
        col[s] = lin(hx)
        rough[s] = ROUGH[k]
        metal[s] = METAL.get(k, 0)
    painted = np.isin(mid, (CREAM, ORANGE))
    height = D.get("height", 0) + np.zeros(n, np.float32)
    groove = D.get("groove", 0) + np.zeros(n, np.float32)
    for m, hx in D.get("paint", []):
        m = m * painted
        col = col * (1 - m[:, None]) + lin(hx) * m[:, None]
    big = noise(P, 5, seed, 3)
    midn = noise(P, 24, seed + 5, 4)
    fine = noise(P, 130, seed + 9, 3)
    grit = noise(P, 520, seed + 14, 2)
    # sun-fade on top, slight hand-mixed unevenness everywhere
    top = np.clip(N[:, 2], 0, 1)
    f = painted * (0.10 * top + 0.10 * (big - 0.5))
    col = col * (1 + f[:, None]) + painted[:, None] * top[:, None] * 0.015
    rough += painted * (0.10 * top + 0.22 * (midn - 0.5))
    rough += (~painted) * 0.16 * (midn - 0.5)
    # orange-peel in the paint, moulded grain in the rubber
    height += painted * (fine - 0.5) * 0.00010 + np.isin(mid, (GRAPH, RUBBER, DARK)) * (grit - 0.5) * 0.00012
    # chips: on edges first, a few in the open; primer ring, then metal, with a little rust in the wet ones
    convex = smooth(0.004, 0.075, edge) * smooth(0.35, 0.7, ao)
    low = 1 - smooth(z0, z1, P[:, 2])
    region = smooth(0.56, 0.72, noise(P, 3.6, seed + 60, 3))
    drive = convex * 0.46 + 0.10 * low + 0.13 * region + (scuff(P, N) if scuff else 0)
    chipn = 0.55 * noise(P, 60, seed + 21, 4, 0.6) + 0.45 * fine
    c = drive * wear + chipn * 0.62
    prim = smooth(0.655, 0.675, c) * painted
    bare = smooth(0.70, 0.72, c) * painted
    col = col * (1 - prim[:, None]) + lin("#7d766c") * prim[:, None]
    mcol = lin("#6d6862") * (0.7 + 0.6 * fine[:, None])
    col = col * (1 - bare[:, None]) + mcol * bare[:, None]
    rust = bare * smooth(0.52, 0.62, noise(P, 34, seed + 33, 3))
    col = col * (1 - rust[:, None]) + lin("#6b3a20") * (0.6 + 0.8 * fine[:, None]) * rust[:, None]
    metal = np.maximum(metal, bare * (1 - rust) * 0.9)
    rough = rough * (1 - prim) + (0.55 + 0.25 * rust) * prim
    height -= prim * 0.00012 + bare * 0.00010
    # worn dark parts polish to a lighter grey on their edges
    dk = np.isin(mid, (GRAPH,)) * smooth(0.52, 0.8, convex * 0.8 + fine * 0.35) * wear
    col = col * (1 - dk[:, None]) + lin("#6a6967") * dk[:, None]
    rough -= dk * 0.12
    # panel grooves
    col *= (1 - 0.86 * groove)[:, None]
    rough = rough * (1 - groove) + 0.85 * groove
    metal *= 1 - groove
    height -= groove * 0.0014
    # bolts
    b = D.get("bolts")
    if b is not None:
        ring, head = b
        col = col * (1 - 0.7 * ring[:, None])
        col = col * (1 - head[:, None]) + lin("#77736c") * (0.75 + 0.5 * fine[:, None]) * head[:, None]
        metal = np.maximum(metal * (1 - ring), head * 0.95)
        rough = rough * (1 - head) + 0.42 * head
        height += head * 0.0007 - ring * 0.0006
    # grime: seams, undersides, rising from the ground, and rain streaks under the wide part
    lit = np.isin(mid, (CYAN, AMBER, RED))
    cav = 1 - smooth(0.30, 0.95, ao)
    streak = smooth(0.52, 0.80, noise(P, (70, 70, 5), seed + 41, 3)) * (1 - np.abs(N[:, 2])) * smooth(0.35, 0.65, noise(P, 7, seed + 47, 2))
    g = np.clip(cav * (0.55 + 0.6 * midn) + 0.75 * low ** 1.6 * smooth(0.30, 0.75, midn + 0.25 * low) + 0.75 * streak
                + 0.30 * smooth(0.55, 0.8, big) * smooth(0.45, 0.7, midn), 0, 0.92) * grime * (~lit)
    gc = lin("#5b4a38") * (0.45 + 0.7 * midn[:, None])
    k = (g * 0.85)[:, None]
    col = col * (1 - k) + gc * k
    rough = rough * (1 - g * 0.7) + 0.88 * g * 0.7
    metal *= 1 - g * 0.6
    # dust film where it can settle
    du = top ** 3 * smooth(0.45, 0.75, midn) * 0.16 * (~lit) * grime
    col = col * (1 - du[:, None]) + lin("#a08d73") * du[:, None]
    # light
    emi = np.zeros((n, 3), np.float32)
    var = 0.85 + 0.3 * (fine - 0.5)
    for k, rgb in ((CYAN, cyan), (AMBER, (0.75, 0.24, 0.03)), (RED, (0.55, 0.03, 0.012)), (LEAF, (0.012, 0.028, 0.005))):
        s = mid == k
        emi[s] = np.array(rgb, np.float32) * var[s, None]
    for m, rgb in D.get("emit", []):
        emi = np.maximum(emi, m[:, None] * np.array(rgb, np.float32))
        col = col * (1 - 0.6 * m[:, None]) + lin("#3fd6e6") * 0.6 * m[:, None]
    # normal map from the height field, in texture space
    H = np.zeros((size, size), np.float32)
    H[sel] = height
    Px = np.zeros((size, size, 3), np.float32)
    Px[sel] = P
    def grad(ax):
        a, b2 = np.roll(H, -1, ax), np.roll(H, 1, ax)
        pa, pb = np.roll(Px, -1, ax), np.roll(Px, 1, ax)
        sa, sb = np.roll(sel, -1, ax), np.roll(sel, 1, ax)
        d = np.linalg.norm(pa - pb, axis=2)
        good = sa & sb & sel & (d > 1e-7) & (d < 0.02)
        return np.where(good, (a - b2) / np.maximum(d, 1e-5), 0)
    gx, gy = np.clip(grad(1), -1.6, 1.6), np.clip(grad(0), -1.6, 1.6)
    nz = 1 / np.sqrt(gx * gx + gy * gy + 1)
    nor = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, nz * 0.5 + 0.5], 2)
    def full(v, bg):
        a = np.empty((size, size, 3), np.float32)
        a[:] = bg
        a[sel] = v
        return a
    aoo = np.clip(ao * (1 - 0.6 * groove), 0, 1)
    orm = np.stack([aoo, np.clip(rough, 0.05, 1), np.clip(metal, 0, 1)], 1)
    return {"base": full(srgb(col), 0.5), "orm": full(orm, (1, 0.6, 0)), "normal": nor, "emit": full(srgb(emi), 0)}


def halve(a):
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4


def to_image(name, a, path, colour):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    im.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    px = np.ones((h, w, 4), np.float32)
    px[:, :, :3] = np.clip(a, 0, 1)
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = path
    im.file_format = 'PNG'
    im.save()
    im2 = bpy.data.images.load(path)
    im2.name = name
    im2.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    return im2


def gltf_occlusion_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if not g:
        g = bpy.data.node_groups.new("glTF Material Output", 'ShaderNodeTree')
        g.interface.new_socket("Occlusion", in_out='INPUT', socket_type='NodeSocketFloat')
    return g


def pbr(name, ims, emit=6.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes.get("Principled BSDF")
    def tex(im):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = im
        return t
    nt.links.new(tex(ims["base"]).outputs[0], bs.inputs["Base Color"])
    if "orm" in ims:
        sp = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex(ims["orm"]).outputs[0], sp.inputs[0])
        nt.links.new(sp.outputs[1], bs.inputs["Roughness"])
        nt.links.new(sp.outputs[2], bs.inputs["Metallic"])
        gr = nt.nodes.new("ShaderNodeGroup")
        gr.node_tree = gltf_occlusion_group()
        nt.links.new(sp.outputs[0], gr.inputs["Occlusion"])
    if "normal" in ims:
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex(ims["normal"]).outputs[0], nm.inputs["Color"])
        nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    if "emit" in ims:
        nt.links.new(tex(ims["emit"]).outputs[0], bs.inputs["Emission Color"])
        bs.inputs["Emission Strength"].default_value = emit
    if coat:
        bs.inputs["Coat Weight"].default_value = coat
        bs.inputs["Coat Roughness"].default_value = 0.04
    return m


def glass_mat(name="glass"):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.75, 0.9, 0.9, 1)
    b.inputs["Roughness"].default_value = 0.05
    b.inputs["Alpha"].default_value = 0.07
    m.surface_render_method = 'BLENDED'
    return m


def planar_uv(o, C, w, h):
    """x/z planar UVs for the visor; u runs so the face reads the right way round from the front (+Y)."""
    uv = o.data.uv_layers.new(name="UVMap") if not o.data.uv_layers else o.data.uv_layers[0]
    for l in o.data.loops:
        p = o.matrix_world @ o.data.vertices[l.vertex_index].co
        uv.data[l.index].uv = (0.5 - (p.x - C[0]) / w, 0.5 + (p.z - C[2]) / h)


def visor_maps(w_m, h_m, face, size=(2048, 1024), pitch=0.0042, seed=3, dust=1.0):
    """The face display: `face(x, y)` gives brightness 0..1 at metres from the centre (x to the viewer's right).
    Drawn on a fine lamp grid under smoked glass, with dust in the corners, wipe marks and hairline scratches."""
    W, H = size
    x = ((np.arange(W) + 0.5) / W - 0.5) * w_m
    y = ((np.arange(H) + 0.5) / H - 0.5) * h_m
    X, Y = np.meshgrid(x, y)
    f = 0
    for ox in (-0.25, 0.25):
        for oy in (-0.25, 0.25):
            f = f + face(X + ox * w_m / W, Y + oy * h_m / H) / 4
    cx = (X / pitch) % 1 - 0.5
    cy = (Y / pitch) % 1 - 0.5
    dot = 1 - smooth(0.34, 0.50, np.maximum(np.abs(cx), np.abs(cy)))
    lamp = f * (0.50 + 0.62 * dot)
    P = np.stack([X.ravel(), Y.ravel(), np.zeros(W * H)], 1).astype(np.float32)
    sm = noise(P, 9, seed, 4).reshape(H, W)
    fn = noise(P, 90, seed + 3, 3).reshape(H, W)
    rng = np.random.default_rng(seed)
    scr = np.zeros((H, W), np.float32)
    for _ in range(46):
        a = rng.uniform(-0.6, 0.6) + (math.pi / 2 if rng.random() < 0.2 else 0)
        x0, y0, L = rng.uniform(-w_m / 2, w_m / 2), rng.uniform(-h_m / 2, h_m / 2), rng.uniform(0.02, 0.11)
        t = (X - x0) * math.cos(a) + (Y - y0) * math.sin(a)
        d = np.abs(-(X - x0) * math.sin(a) + (Y - y0) * math.cos(a) + 0.8 * t * t)
        scr = np.maximum(scr, (1 - smooth(0.0002, 0.00055, d)) * (np.abs(t) < L / 2) * rng.uniform(0.2, 0.8))
    edge = np.maximum(np.abs(X) / (w_m / 2), np.abs(Y) / (h_m / 2))
    du = np.clip(smooth(0.62, 1.0, edge + 0.25 * (sm - 0.5)) * (0.4 + 0.8 * fn) + 0.30 * smooth(0.5, 0.8, sm) * smooth(0.4, 0.7, fn), 0, 1) * dust
    du *= 0.55 + 0.45 * smooth(h_m / 2, -h_m / 2, Y)
    base = np.array([0.010, 0.012, 0.014], np.float32) * (1 - 0.20 * du[..., None]) + lin("#8a7860") * 0.20 * du[..., None] + scr[..., None] * 0.035
    rough = 0.055 + 0.34 * du + 0.07 * sm + 0.3 * scr
    orm = np.stack([np.ones_like(rough), np.clip(rough, 0.04, 1), np.zeros_like(rough)], 2)
    em = lamp[..., None] * np.array([0.03, 0.52, 0.68], np.float32) + (f ** 3 * dot)[..., None] * np.array([0.06, 0.16, 0.16], np.float32)
    return {"base": srgb(base), "orm": orm, "emit": srgb(em * (1 - 0.35 * du[..., None]))}


def sort_materials(objs, mats):
    """One material per surface kind: id 20 the visor, 21 clear glass, everything else the atlas."""
    for o in objs:
        ids = [d.value for d in o.data.attributes["mid"].data]
        o.data.materials.clear()
        keys = []
        for v in ids:
            k = v if v in (VISOR, GLASS) else 0
            if k not in keys:
                keys.append(k)
        for k in keys:
            o.data.materials.append(mats[k])
        for p, v in zip(o.data.polygons, ids):
            p.material_index = keys.index(v if v in (VISOR, GLASS) else 0)
        for a in ("mid", "midf"):
            if a in o.data.attributes:
                o.data.attributes.remove(o.data.attributes[a])


def export(path, objs):
    for o in bpy.context.view_layer.objects:
        o.select_set(o in objs or o.type == 'EMPTY')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                              export_image_format='AUTO', export_tangents=False, export_animations=False)
