"""Renders from the exported .glb. blender -b --python shot.py -- lumi hero|front|side|back|game OUT.png [samples] [scale%]"""
import bpy, sys, math, os, random
from mathutils import Vector, Matrix, Euler
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import use_gpu, OUT
a = sys.argv[sys.argv.index("--") + 1:]
who, view, out = a[0], a[1], a[2]
spp = int(a[3]) if len(a) > 3 else 200
pct = int(a[4]) if len(a) > 4 else 100
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
use_gpu(sc)
sc.cycles.samples = spp
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 1920, 1080, pct
sc.view_settings.view_transform = 'AgX'
sc.view_settings.look = 'AgX - Medium High Contrast'
def load(n):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
    new = [o for o in bpy.data.objects if o not in old]
    for m in bpy.data.materials:
        if m.name.startswith(n + "_glass"):
            m.surface_render_method = 'BLENDED'
    return {o.name.split(".")[0]: o for o in new}
def light(kind, loc, tgt, e, col, size=1.0):
    l = bpy.data.lights.new("l", kind)
    l.energy, l.color = e, col
    if kind == 'AREA': l.size = size
    if kind == 'SUN': l.angle = size
    o = bpy.data.objects.new("l", l)
    o.location = loc
    o.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(o)
    return o
def camera(loc, tgt, lens=None, vfov=None, fstop=None, focus=None):
    c = bpy.data.cameras.new("c")
    if lens: c.lens = lens
    if vfov:
        c.sensor_fit = 'VERTICAL'; c.angle = math.radians(vfov)
    o = bpy.data.objects.new("c", c)
    o.location = loc
    o.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    if fstop:
        c.dof.use_dof = True; c.dof.aperture_fstop = fstop; c.dof.focus_distance = (Vector(focus or tgt) - Vector(loc)).length
    sc.collection.objects.link(o); sc.camera = o
    return o
def world(cols, strength=1.0):
    """A sky that runs from the ground colour through the horizon to the top."""
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    nt = w.node_tree; bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); r = nt.nodes.new("ShaderNodeValToRGB"); mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs[1].default_value = -0.3; mr.inputs[2].default_value = 0.8
    nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[2], mr.inputs[0]); nt.links.new(mr.outputs[0], r.inputs[0]); nt.links.new(r.outputs[0], bg.inputs[0])
    e = r.color_ramp.elements
    e[0].position, e[0].color = cols[0][0], (*cols[0][1], 1)
    e[1].position, e[1].color = cols[-1][0], (*cols[-1][1], 1)
    for p, c in cols[1:-1]:
        q = e.new(p); q.color = (*c, 1)
    bg.inputs[1].default_value = strength
TEXD = os.path.join(OUT, "..", "..", "..", "art", "vendor", "polyhaven")
def teximg(nt, tex, key, colour, vec):
    d = os.path.join(TEXD, "textures", tex)
    f = [x for x in sorted(os.listdir(d)) if key in x.lower() and x.lower().endswith((".jpg", ".png", ".webp"))][0]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(d, f), check_existing=True)
    t.image.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    nt.links.new(vec, t.inputs[0]); return t.outputs[0]
def ground(pud_scale=0.8, dry=0.0):
    """The game's own worn asphalt with standing water in the low spots."""
    bpy.ops.mesh.primitive_plane_add(size=160)
    g = bpy.context.object
    m = bpy.data.materials.new("road"); m.use_nodes = True; g.data.materials.append(m)
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]; N = nt.nodes.new; L = nt.links.new
    tc = N("ShaderNodeTexCoord"); mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.42, 0.42, 0.42); L(tc.outputs["Object"], mp.inputs[0])
    col = teximg(nt, "worn_asphalt", "diff", True, mp.outputs[0]); nor = teximg(nt, "worn_asphalt", "nor", False, mp.outputs[0])
    n1 = N("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = pud_scale; n1.inputs["Detail"].default_value = 6; n1.inputs["Roughness"].default_value = 0.6; L(tc.outputs["Object"], n1.inputs["Vector"])
    pud = N("ShaderNodeValToRGB"); pud.color_ramp.elements[0].position = 0.53 + dry; pud.color_ramp.elements[1].position = 0.57 + dry; L(n1.outputs[0], pud.inputs[0])
    dk = N("ShaderNodeMixRGB"); dk.blend_type = 'MULTIPLY'; dk.inputs[0].default_value = 1; L(col, dk.inputs[1])
    wet = N("ShaderNodeMapRange"); wet.inputs[3].default_value = 0.42; wet.inputs[4].default_value = 0.16; L(pud.outputs[0], wet.inputs[0]); L(wet.outputs[0], dk.inputs[2]); L(dk.outputs[0], b.inputs["Base Color"])
    ro = N("ShaderNodeMapRange"); ro.inputs[3].default_value = 0.50; ro.inputs[4].default_value = 0.03; L(pud.outputs[0], ro.inputs[0]); L(ro.outputs[0], b.inputs["Roughness"])
    nm = N("ShaderNodeNormalMap"); L(nor, nm.inputs["Color"])
    st = N("ShaderNodeMapRange"); st.inputs[3].default_value = 1.0; st.inputs[4].default_value = 0.03; L(pud.outputs[0], st.inputs[0]); L(st.outputs[0], nm.inputs["Strength"]); L(nm.outputs[0], b.inputs["Normal"])
def street():
    """A run of brick blocks far behind him, only there to be out of focus."""
    m = bpy.data.materials.new("brick"); m.use_nodes = True; nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.5, 0.5, 0.5); nt.links.new(tc.outputs["Object"], mp.inputs[0])
    o = teximg(nt, "red_brick", "diff", True, mp.outputs[0]); nt.nodes[-1].projection = 'BOX'
    b = nt.nodes["Principled BSDF"]; nt.links.new(o, b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.9
    w = bpy.data.materials.new("win"); w.use_nodes = True; q = w.node_tree.nodes["Principled BSDF"]; q.inputs["Base Color"].default_value = (0.02, 0.022, 0.025, 1); q.inputs["Roughness"].default_value = 0.12
    rnd = random.Random(4)
    def slab(x, y, z, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z)); c = bpy.context.object; c.scale = (sx, sy, sz); bpy.ops.object.transform_apply(location=False, scale=True); c.data.materials.append(mat)
    x = -30
    while x < 24:
        wd, h, y = rnd.uniform(6, 10), rnd.uniform(5.5, 11), rnd.uniform(-23, -18)
        if not (-13.5 < x + wd / 2 < -4.5):   # a gap for the sun
            slab(x + wd / 2, y - 3, h / 2, wd, 6, h, m)
            for i in range(int(wd / 1.8)):
                for k in range(int(h / 2.6)):
                    slab(x + 1.1 + i * 1.8, y + 0.02, 1.7 + k * 2.6, 0.95, 0.1, 1.5, w)
        x += wd + rnd.uniform(0, 1.2)
def kerb():
    """A pavement across the back, so the road reads as a road."""
    m = bpy.data.materials.new("kerb"); m.use_nodes = True; nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord"); n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 3; n.inputs["Detail"].default_value = 8
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color = (0.13, 0.12, 0.11, 1); r.color_ramp.elements[1].color = (0.36, 0.34, 0.31, 1)
    b = nt.nodes["Principled BSDF"]; nt.links.new(n.outputs[0], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.85
    for i in range(-16, 14):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(i * 1.6, -6.6, 0.08)); c = bpy.context.object; c.scale = (1.585, 3.4, 0.18)
        bpy.ops.object.transform_apply(location=False, scale=True); c.data.materials.append(m)
        q = c.modifiers.new("b", 'BEVEL'); q.width = 0.025; q.segments = 2
def rot(o, x=0, y=0, z=0):
    """Turn a part about its own pivot in world axes (degrees)."""
    bpy.context.view_layer.update()
    m = o.matrix_world.copy(); t = m.translation.copy()
    R = Euler([math.radians(v) for v in (x, y, z)]).to_matrix().to_4x4()
    o.matrix_world = Matrix.Translation(t) @ R @ Matrix.Translation(-t) @ m
    bpy.context.view_layer.update()
def glow(loc, e, r=0.10, col=(0.15, 0.85, 1.0)):
    l = bpy.data.lights.new("g", 'POINT'); l.energy, l.color, l.shadow_soft_size = e, col, r
    o = bpy.data.objects.new("g", l); o.location = loc; sc.collection.objects.link(o)
def bloom():
    try:
        ng = bpy.data.node_groups.new("comp", 'CompositorNodeTree'); sc.compositing_node_group = ng
        ng.interface.new_socket("Image", in_out='OUTPUT', socket_type='NodeSocketColor')
        rl = ng.nodes.new("CompositorNodeRLayers"); gl = ng.nodes.new("CompositorNodeGlare"); go = ng.nodes.new("NodeGroupOutput")
        for k, v in (("Type", 'Bloom'), ("Threshold", 2.0), ("Strength", 0.22), ("Size", 0.45)):
            if k in gl.inputs: gl.inputs[k].default_value = v
        ng.links.new(rl.outputs[0], gl.inputs[0]); ng.links.new(gl.outputs[0], go.inputs[0])
    except Exception as ex:
        print("no bloom:", ex)
def props(places):
    """The game's own CC0 litter models, for scale and setting."""
    for name, x, y, z, rx, rz in places:
        d = os.path.join(TEXD, "models", name)
        f = [q for q in os.listdir(d) if q.endswith((".gltf", ".glb"))]
        if not f: print("no prop", name); continue
        old = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, f[0]))
        new = [o for o in bpy.data.objects if o not in old]
        tops = [o for o in new if o.parent is None]
        # keep one object when a file holds a set
        if len(tops) > 1:
            for o in tops[1:]:
                for c in list(o.children_recursive) + [o]: bpy.data.objects.remove(c)
            tops = tops[:1]; tops[0].location = (0, 0, 0)
        o = tops[0]
        o.matrix_world = Matrix.Translation((x, y, z)) @ Euler((math.radians(rx), 0, math.radians(rz))).to_matrix().to_4x4() @ o.matrix_world
        bpy.context.view_layer.update()
        ms = [c for c in [o] + list(o.children_recursive) if c.type == 'MESH']
        low = min((c.matrix_world @ Vector(v)).z for c in ms for v in c.bound_box)
        o.matrix_world = Matrix.Translation((0, 0, z - low)) @ o.matrix_world
def sunset():
    world([(0.0, (0.05, 0.045, 0.045)), (0.26, (0.16, 0.11, 0.085)), (0.285, (1.0, 0.52, 0.24)), (0.36, (0.62, 0.42, 0.33)), (0.55, (0.27, 0.31, 0.40)), (1.0, (0.12, 0.17, 0.27))], 0.75)
sys.argv = sys.argv
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "views.py")).read())
sc.render.filepath = os.path.abspath(out)
sc.render.image_settings.file_format = 'PNG'
bloom()
bpy.ops.render.render(write_still=True)
