# Round 3, the landing (shots 13-21): the driver that art/ext/start/build_start_scene.py runs (--driver) once the
# start yard stands. It builds the crash (story/crash_site.gd: the furrow, the ring of thrown dirt, the pod sunk in and
# leaning back, the torn panel), sets the shot cameras and renders plates, Lumi layers and full frames.
#
#   python3 art/ext/start/build_start_scene.py --look dusk --res 960x540 --samples 16 \
#       --driver art/ext/opening/source/landing3/land.py --dargs "mode=plate shot=dust state=after out=/tmp/gf3/landing/p_dust.png"
#
# dargs: mode=probe|plate|lumi|full  shot=<id>  state=before|after  hatch=0..1  lumi=0|1  u=0..1 (camera time)
#        frames=a-b  dir=DIR  out=FILE  over=1.25 (plate oversize)  guide=0..1
# This file runs inside build_start_scene.py's namespace (its helpers box(), prop(), M, P, LK, S ... are globals here).
import json
import time
from mathutils import noise as mnoise

DA = dict(kv.split("=", 1) for kv in A.dargs.split() if "=" in kv)
MODE = DA.get("mode", "plate")
SHOT = DA.get("shot", "dust")
STATE = DA.get("state", "after")
RC = random.Random(4040)          # the crash's own random stream
LUMI_SCALE = 0.88                 # Lumi against the pod (ground/gset.py LUMI_SCALE): she passes the 1.18 m door

# ---------------------------------------------------------------------------------------------------------------
# Where things are. One line across the pad: pod -> door spot -> end spot -> workbench (the game's layout: the bench
# stands about 9 m out of the door, Lumi stops outside the door, then floats on toward the bench).
# ---------------------------------------------------------------------------------------------------------------
PSI = math.radians(7.0)                                   # the line's heading, right of +Y
F2 = Vector((math.sin(PSI), math.cos(PSI), 0))            # out of the door, toward the bench
R2 = Vector((F2.y, -F2.x, 0))                             # right of the door
BENCH = Vector((BENCH_AT[0], BENCH_AT[1], 0))
END = BENCH - F2 * 5.4                                    # where the game starts
DOOR = END - F2 * 3.4                                     # where Lumi stops outside the door
POD = DOOR - F2 * 2.8                                     # the pod's centre
BACK = Vector((-0.992, -0.125, 0)).normalized()           # where it came from: the furrow runs back this way
SIDE = Vector((-BACK.y, BACK.x, 0))
SINK = 0.14
LEAN = (0.2, 0.11)
END_YAW = -PSI                                            # build_start_scene's yaw convention (fwd = (-sin, cos))
FPS = 24


def ground_z(x, y):
    return PAD_Z if on_pad(x, y, 0.27) else 0.0


def pod_matrix(bounce=0.0, rock=0.0):
    yaw = Matrix.Rotation(math.pi - PSI, 4, "Z")                       # the door (-Y of the pod) looks along F2
    lean = Matrix.Rotation(LEAN[0] + rock, 4, Vector((0, 0, 1)).cross(BACK))   # the top tips back along the furrow
    side = Matrix.Rotation(LEAN[1], 4, BACK)
    return Matrix.Translation((POD.x, POD.y, PAD_Z - SINK + bounce)) @ lean @ side @ yaw


CR = {}


def soot_pod():
    """Scorched and sooty: the shell's paint with soot high up the sides and more chips; the orange band dulled."""
    sys.path.insert(0, os.path.join(REPO, "art", "ext", "opening", "source", "shared"))
    import pod as PODM
    shell = PODM.mat_paint("pod_shell_burnt", tuple(c * 0.86 for c in PODM.SHELL[:3]) + (1,), soot_top=1.55, chip=2.6, rough=0.55)
    orange = PODM.mat_paint("pod_orange_burnt", tuple(c * 0.7 for c in PODM.ORANGE[:3]) + (1,), soot_top=1.3, chip=2.6, rough=0.6)
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for sl in o.material_slots:
            if sl.material and sl.material.name == "pod_shell":
                sl.material = shell
            elif sl.material and sl.material.name == "pod_orange":
                sl.material = orange


def build_crash_pod(hatch=0.0):
    sys.path.insert(0, os.path.join(REPO, "art", "ext", "opening", "source", "shared"))
    import pod as PODM
    root = PODM.build_pod(COL, hatch_open=hatch, legs=0.0)
    root.matrix_world = pod_matrix()
    soot_pod()
    light = bpy.data.objects.get(root.get("cabin_light", ""))
    if light is not None:
        light.data.energy = float(DA.get("cabin", 1.2))      # low battery: the cabin is nearly dark
    lm = bpy.data.materials.get("pod_lamp")
    if lm:
        for n in lm.node_tree.nodes:
            if n.type == "EMISSION":
                n.inputs["Strength"].default_value = float(DA.get("lampstrip", 0.9))
            elif n.type == "BSDF_PRINCIPLED":
                n.inputs["Emission Strength"].default_value = float(DA.get("lampstrip", 0.9))
    CR.update(pod=root, podm=PODM)
    # The torn panel: a hull plate hanging by one edge on the furrow side, its bay dark, a wire hanging out.
    j = 3
    fr = PODM.facet_frame(j, 1.12, 0.0)
    bm = bmesh.new()
    PODM._box(bm, (0.36, 0.30, 0.012), fr @ Matrix.Translation((0, 0, 0.012)), 0, 0.0)       # the dark bay
    hang = fr @ Matrix.Translation((0.02, -0.17, 0.02)) @ Matrix.Rotation(math.radians(58), 4, "X") @ Matrix.Rotation(math.radians(9), 4, "Z") @ Matrix.Translation((0, -0.16, 0))
    PODM._box(bm, (0.37, 0.31, 0.014), hang, 1, 0.003)                                    # the plate, swung down
    a = (fr @ Matrix.Translation((0.1, 0.05, 0.03))).translation
    b = a + Vector((0.05, 0.0, -0.42)) + (fr.to_3x3() @ Vector((0, 0, 0.12)))
    PODM._pipe(bm, a, (a + b) / 2 + (fr.to_3x3() @ Vector((0, 0, 0.1))), 0.009, 2, 8)
    PODM._pipe(bm, (a + b) / 2 + (fr.to_3x3() @ Vector((0, 0, 0.1))), b, 0.009, 2, 8)
    me = bpy.data.meshes.new("torn")
    bm.to_mesh(me)
    bm.free()
    torn = bpy.data.objects.new("TornPanel", me)
    for m in (plain("torn_bay", "#0c0b0b", 0.9), bpy.data.materials["pod_shell_burnt"], M["cable"]):
        me.materials.append(m)
    COL.objects.link(torn)
    torn.parent = root
    CR["spark_local"] = (fr @ Matrix.Translation((0.1, 0.05, 0.05))).translation
    CR["top_local"] = Vector((0, 0, 2.2))
    return root


def furrow_h(u, v):
    """Height of the thrown-up dirt over the ground, in the furrow's frame (u back along the furrow, v across)."""
    r = math.hypot(u, v)
    w = 1.02 * (1.0 - 0.30 * min(1.0, max(0.0, u) / 9.5))               # half width of the trench
    lip_h = 0.40 * math.exp(-max(0.0, u) / 7.5) * (1.0 - min(1.0, max(0.0, u - 8.3) / 1.5))
    lip = lip_h * math.exp(-((abs(v) - (w + 0.30)) / 0.34) ** 2) if u > -0.3 else 0.0
    ring = 0.46 * math.exp(-((r - 1.42) / 0.40) ** 2) * (1.0 if u < 0.6 else max(0.0, 1.0 - (u - 0.6) / 0.9) * (1.0 if abs(v) > 0.8 else 0.0))
    floor = 0.035 * (1.0 if abs(v) < w and u > 0 else 0.0)
    h = max(lip, ring) + floor
    # fades out at the far end and outside
    edge = min(1.0, max(0.0, (2.55 - abs(v)) / 0.9)) if u > 0 else min(1.0, max(0.0, (2.6 - r) / 0.8))
    n = mnoise.fractal(Vector((u * 2.3, v * 2.3, 0.3)), 1.0, 2.0, 4) * 0.5
    h = h * (0.82 + 0.5 * n) + 0.02 * n
    return h * edge - 0.035 * (1.0 - edge)


def build_furrow():
    """The scorched furrow ploughed in from BACK, its lips of thrown-up dirt, and the ring banked round the pod."""
    soil = M["soil"]
    scorch = tex_mat("scorch", "brown_mud_dry", 0.5, "#17120f", 0.92, 1.0)
    burnt = tex_mat("soil_burnt", "brown_mud_dry", 0.5, "#2c2119", 0.85, 1.0)
    add_haze_to([scorch, burnt])
    bm = bmesh.new()
    du = 0.07
    nu, nv = int(12.6 / du), int(5.6 / du)
    grid = {}
    for i in range(nu + 1):
        u = -2.8 + i * du
        for k in range(nv + 1):
            v = -2.8 + k * du
            p = POD + BACK * u + SIDE * v
            h = furrow_h(u, v)
            grid[(i, k)] = bm.verts.new((p.x, p.y, ground_z(p.x, p.y) + h))
    for i in range(nu):
        u = -2.8 + (i + 0.5) * du
        for k in range(nv):
            v = -2.8 + (k + 0.5) * du
            fc = bm.faces.new((grid[(i, k)], grid[(i + 1, k)], grid[(i + 1, k + 1)], grid[(i, k + 1)]))
            w = 1.02 * (1.0 - 0.30 * min(1.0, max(0.0, u) / 9.5))
            nn = mnoise.noise(Vector((u * 1.7, v * 1.7, 5.0)))
            inside = (abs(v) < w + 0.12 + 0.22 * nn and 0 < u < 9.4 + nn) or math.hypot(u, v) < 1.25 + 0.2 * nn
            near = abs(v) < w + 0.75 + 0.3 * nn and u < 9.9
            fc.material_index = 1 if inside else (2 if near and nn > -0.25 else 0)
            fc.smooth = True
    me = bpy.data.meshes.new("furrow")
    bm.to_mesh(me)
    bm.free()
    for m in (soil, scorch, burnt):
        me.materials.append(m)
    o = bpy.data.objects.new("furrow", me)
    COL.objects.link(o)
    CR["furrow"] = o
    # clods on the lips and the ring, slab shards where it broke the pad, asphalt lumps on the street
    g = globals()
    keep = g["R"]
    g["R"] = RC
    for i in range(150):
        u = RC.uniform(-1.9, 9.6)
        if u > 0.3:
            w = 1.02 * (1.0 - 0.30 * min(1.0, u / 9.5))
            v = RC.choice((-1, 1)) * (w + 0.3 + abs(RC.gauss(0, 0.36)))
        else:
            a = RC.uniform(0, math.tau)
            rr = 1.4 + abs(RC.gauss(0, 0.42))
            u, v = math.cos(a) * rr * (1 if math.cos(a) < 0.3 else 0.4), math.sin(a) * rr
        p = POD + BACK * u + SIDE * v
        s = RC.uniform(0.07, 0.24) * (1.25 - 0.05 * max(0.0, u))
        clod(Vector((p.x, p.y, 0)), s)
        c = bpy.data.objects[-1] if False else None
    for o2 in [o2 for o2 in bpy.data.objects if o2.name.startswith("clod")]:
        if o2.get("crash") is None:
            x, y = o2.location.x, o2.location.y
            q = Vector((x, y, 0)) - POD
            if q.length < 14 and abs(o2.location.z) < 0.1:
                o2.location.z = ground_z(x, y) + furrow_h(q.dot(BACK), q.dot(SIDE)) - 0.02
                o2["crash"] = 1
                if o2.data.materials and RC.random() < 0.4:
                    o2.data.materials[0] = burnt
    g["R"] = keep
    # shards of the pad's slabs: thrown out and tilted, thick as paving
    for i in range(34):
        u = RC.uniform(-1.6, 7.6)
        w = 1.02 * (1.0 - 0.30 * min(1.0, max(0, u) / 9.5))
        v = RC.choice((-1, 1)) * (w + 0.25 + abs(RC.gauss(0, 0.55))) if u > 0.4 else RC.uniform(-2.0, 2.0)
        if u <= 0.4 and math.hypot(u, v) < 1.25:
            u = -1.3 - RC.random() * 0.6
        p = POD + BACK * u + SIDE * v
        if not on_pad(p.x, p.y, 0.6):
            continue
        sx, sy = RC.uniform(0.22, 0.75), RC.uniform(0.18, 0.5)
        z = ground_z(p.x, p.y) + furrow_h(u, v) + 0.03
        box("shard", (sx, sy, 0.085), (p.x, p.y, z), 0.006, M["slab"], rot=(RC.uniform(-0.55, 0.55), RC.uniform(-0.4, 0.4), RC.uniform(0, 6)), segs=1)
    for i in range(16):
        u = RC.uniform(6.2, 10.5)
        v = RC.choice((-1, 1)) * (0.9 + abs(RC.gauss(0, 0.6)))
        p = POD + BACK * u + SIDE * v
        if on_pad(p.x, p.y, 0.3):
            continue
        box("lump", (RC.uniform(0.15, 0.5), RC.uniform(0.12, 0.35), 0.06), (p.x, p.y, 0.03 + max(0, furrow_h(u, v))), 0.004, M["asphalt"],
            rot=(RC.uniform(-0.5, 0.5), RC.uniform(-0.4, 0.4), RC.uniform(0, 6)), segs=1)
    # two hull shards that broke off (crash_site.gd)
    for k in range(2):
        p = POD + BACK * (2.9 + k * 1.9) + SIDE * (1.75 - k * 3.4)
        box("hull_shard", (0.36, 0.24, 0.02), (p.x, p.y, ground_z(p.x, p.y) + 0.1 + furrow_h(2.9 + k * 1.9, 1.75 - k * 3.4)), 0.004,
            bpy.data.materials["pod_shell_burnt"], rot=(0.3, 0.2, RC.uniform(0, 6)), segs=1)
    # what stood in its way: junk thrown aside, the kerb stones it broke through, the barrier knocked over
    for o2 in list(bpy.data.objects):
        if o2.parent is not None or o2 is o:
            continue
        q = Vector((o2.location.x, o2.location.y, 0)) - POD
        u, v = q.dot(BACK), q.dot(SIDE)
        if o2.name.startswith("kerb") and 5.5 < u < 9.5 and abs(v) < 1.15:
            o2.location += SIDE * (1.3 if v > 0 else -1.3) * RC.uniform(0.7, 1.2) + BACK * RC.uniform(-1.4, -0.4)
            o2.location.z = 0.2 + RC.uniform(0, 0.12)
            o2.rotation_euler = (RC.uniform(-0.5, 0.5), RC.uniform(-0.6, 0.6), RC.uniform(0, 3))
        elif o2.name.startswith("concrete_road_barrier") and 6.0 < u < 13 and abs(v) < 2.6:
            o2.location += SIDE * (1.0 if v > 0 else -1.0) * 0.9
            o2.rotation_euler = (math.radians(86), 0.12, o2.rotation_euler.z + 0.5)
            o2.location.z = 0.22
        elif o2.type == "MESH" and (math.hypot(u, v) < 2.2 or (0 < u < 10 and abs(v) < 1.25)) and not o2.name.startswith(("slab", "ground", "furrow", "clod", "shard", "lump", "hull", "kerb", "pavement")) and o2.dimensions.length < 3.0:
            # small things in the way are thrown to the lips
            o2.location += SIDE * ((1.9 - abs(v)) * (1 if v > 0 else -1)) + Vector((0, 0, 0.12))
            o2.rotation_euler.x += RC.uniform(-0.8, 0.8)


def add_haze_to(mats):
    """Same distance haze as add_shader_haze() gave every material that existed before the driver ran."""
    hex_a, lev_a, hex_s, lev_s, kmul = FOG[A.look]
    col_a = tuple(c * lev_a for c in srgb(hex_a)[:3]) + (1,)
    col_s = tuple(c * lev_s for c in srgb(hex_s)[:3]) + (1,)
    sd = sun_dir()
    k = LK["haze"] * kmul
    for m in mats:
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        src = out.inputs["Surface"].links[0].from_socket
        cd = node(nt, "ShaderNodeCameraData")
        fac = math_n(nt, "SUBTRACT", 1.0, math_n(nt, "POWER", math.e, math_n(nt, "MULTIPLY", cd.outputs["View Distance"], -k)), clamp=True)
        geo = node(nt, "ShaderNodeNewGeometry")
        dt = node(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
        nt.links.new(geo.outputs["Incoming"], dt.inputs[0])
        dt.inputs[1].default_value = -sd
        toward = math_n(nt, "POWER", math_n(nt, "MAXIMUM", dt.outputs["Value"], 0.0), 4.0)
        em = node(nt, "ShaderNodeEmission", inputs={"Strength": 1.0})
        nt.links.new(mix_col(nt, toward, col_a, col_s), em.inputs["Color"])
        mx = node(nt, "ShaderNodeMixShader")
        nt.links.new(fac, mx.inputs[0])
        nt.links.new(src, mx.inputs[1])
        nt.links.new(em.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], out.inputs["Surface"])


# ---------------------------------------------------------------------------------------------------------------
# Lumi
# ---------------------------------------------------------------------------------------------------------------
def lumi_setup():
    root = LUMI["root"]
    root.scale = (LUMI_SCALE,) * 3
    # eyes: the picture times a level (so they can be shut, dim, flicker), and a blink that presses it flat
    fm = bpy.data.materials["face"]
    nt = fm.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    ec = b.inputs["Emission Color"]
    esrc = ec.links[0].from_socket
    lvl = nt.nodes.new("ShaderNodeMix")
    lvl.data_type = "RGBA"
    lvl.blend_type = "MULTIPLY"
    lvl.inputs[0].default_value = 1.0
    nt.links.new(esrc, lvl.inputs[6])
    val = nt.nodes.new("ShaderNodeValue")
    val.outputs[0].default_value = 1.0
    nt.links.new(val.outputs[0], lvl.inputs[7])
    nt.links.new(lvl.outputs[2], ec)
    div = next(n for n in nt.nodes if n.type == "MATH" and n.operation == "DIVIDE" and abs(n.inputs[1].default_value - 2 * BL.EYE_HALF_H) < 1e-5)
    src = div.inputs[0].links[0].from_socket
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 1.0
    nt.links.new(src, mul.inputs[0])
    nt.links.new(mul.outputs[0], div.inputs[0])
    LUMI.update(eye_level=val.outputs[0], eye_squash=mul.inputs[1])
    LUMI["glow0"] = {}
    for name in ("glow", "glow_soft", "thruster", "thruster_core", "lamp_accent", "latch", "paddle_edge"):
        m = bpy.data.materials.get(name)
        if m:
            s = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Emission Strength"]
            LUMI["glow0"][name] = (s, s.default_value)
    LUMI["hover0"] = LUMI["light"].data.energy


def lumi_pose(pos, yaw, head_yaw=0.0, head_pitch=0.0, eyes=1.0, lid=1.0, glow=1.0, tilt=(0.0, 0.0), z=0.0, arms=None, ant=1.0):
    """pos: ground point (x, y); yaw: heading right of +Y (radians); head_pitch > 0 looks up; lid 1 open .. 0.07 shut."""
    root = LUMI["root"]
    root.location = (pos[0], pos[1], ground_z(pos[0], pos[1]) + LUMI_HOVER * LUMI_SCALE + z)
    root.rotation_euler = (tilt[0], tilt[1], -yaw + LUMI_FRONT)
    LUMI["rig"]["head"].rotation_euler = (head_pitch, 0, -head_yaw)
    LUMI["eye_level"].default_value = eyes
    LUMI["eye_squash"].default_value = 1.0 / max(0.05, lid)
    for name, (s, v0) in LUMI["glow0"].items():
        s.default_value = v0 * glow * (ant if name == "paddle_edge" else 1.0)
    LUMI["light"].data.energy = LUMI["hover0"] * glow


def ease(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def bob(t):
    return 0.022 * math.sin(2.4 * t)


def blink(t, at, dur=0.32):
    """Lid height (1 open) for a soft blink that starts at `at`."""
    u = (t - at) / dur
    if u <= 0 or u >= 1:
        return 1.0
    return 1.0 - 0.93 * math.sin(math.pi * u) ** 1.5


def radio(t, t0=0.3, t1=99.0):
    """The antenna dish while WREN's broken voice comes through: it flickers with the signal (1 = at rest)."""
    if t < t0 or t > t1:
        return 1.0
    return 1.0 + 3.2 * max(0.0, 0.25 + math.sin(t * 21.0) * math.sin(t * 6.7 + 1.0)) * (0.6 + 0.4 * math.sin(t * 2.1))


def lumi_state(shot, fr):
    """Lumi at frame fr of a shot: dict for lumi_pose()."""
    t = fr / FPS
    if shot == "voice":
        # outside the door, looking at the yard; at 0.3 s the static: a start, the head comes up to the sky it fell from,
        # and she rises a little toward the voice
        k = ease((t - 0.6) / 2.2)
        hear = ease_back((t - 0.35) / 1.1, 0.9)
        shud = math.exp(-max(0.0, t - 0.3) * 5.0) * math.sin((t - 0.3) * 38.0) * 0.012 if t > 0.3 else 0.0
        sink = -0.10 * ease((t - 4.9) / 1.2)          # the voice thins: the head sinks a little at the end
        return dict(pos=(DOOR.x, DOOR.y), yaw=PSI + math.radians(-8) * (1 - hear) + math.radians(6) * hear,
                    head_yaw=math.radians(-14) * (1 - hear) + math.radians(14) * hear, ant=radio(t),
                    head_pitch=math.radians(-4) + math.radians(27) * hear + sink * 0.6,
                    z=bob(t) + 0.14 * k + shud, lid=min(blink(t, 0.3, 0.22), blink(t, 3.4), blink(t, 5.5)),
                    glow=1.0 + 0.35 * math.exp(-max(0.0, t - 0.32) * 3.0) * (1 if t > 0.32 else 0), tilt=(-0.05 * hear, 0.0))
    if shot == "bench":
        go_at, go_dur = 2.6, 3.4
        k = ease_cubic((t - go_at) / go_dur)
        look = ease_back((t - 0.6) / 1.0, 0.7)        # the head finds the bench first
        turn = ease_back((t - 1.1) / 1.5, 0.75)       # the body follows
        yaw0 = PSI + math.radians(6)
        yaw = yaw0 + (PSI - yaw0) * turn
        p = DOOR.lerp(END, k)
        vel = math.sin(math.pi * min(1.0, max(0.0, (t - go_at) / go_dur)))     # lean into the glide, settle back
        gone = t - 6.3                                 # the voice is cut off: the head sinks, then comes up to the bench
        droop = math.sin(math.pi * min(1.0, max(0.0, gone / 1.5))) ** 2 if gone > 0 else 0.0
        return dict(pos=(p.x, p.y), yaw=yaw, head_yaw=math.radians(14) * (1 - look) - math.radians(7) * math.sin(math.pi * min(1.0, max(0.0, look))) * (1 - turn),
                    ant=radio(t, 0.0, 6.3),
                    head_pitch=math.radians(23) * (1 - look) + math.radians(2) - math.radians(20) * droop,
                    z=bob(t + 6.3) + 0.14 * (1 - ease((t - 1.0) / 2.0)) + 0.035 * math.sin(math.pi * k), lid=min(blink(t, 0.55, 0.26), blink(t, 4.2), blink(t, 6.5, 0.5)),
                    tilt=(0.10 * vel * (1 if (t - go_at) / go_dur < 0.5 else -0.45), 0.0))
    if shot == "alone":
        return dict(pos=(END.x, END.y), yaw=PSI, z=bob(t + 14.3))
    if shot == "handoff":
        return dict(pos=(END.x, END.y), yaw=PSI, z=bob(t + 16.9),
                    head_yaw=math.radians(-10) * (1 - ease((t - 0.3) / 1.2)), lid=blink(t, 0.5))
    return dict(pos=(END.x, END.y), yaw=PSI)


# ---------------------------------------------------------------------------------------------------------------
# Cameras: (pos, look, fov_vertical) at u 0..1
# ---------------------------------------------------------------------------------------------------------------
def P3(a_f, a_r, z, base=None):
    b = POD if base is None else base
    return Vector((b.x + F2.x * a_f + R2.x * a_r, b.y + F2.y * a_f + R2.y * a_r, z))


def cam_pose(shot, u):
    if shot == "sky":
        # low over the roofs west-south-west of the yard, looking toward it: the pod passes overhead and falls away
        return Vector((-84, -40, 31)), Vector((4, 4, 14.0)), 50
    if shot == "sky2":
        return Vector((-70, -58, 27)), Vector((2, 10, 12.0)), 50
    if shot == "impact":
        # on the kerb east of the pad, low, looking back up the line of its fall: it comes straight at us
        return P3(1.3, 7.3, 0.8), P3(0.3, 0.0, 2.7), 50
    if shot == "dust":
        return P3(6.6, -3.2, 1.35), P3(0.0, 0.2, 1.1), 40
    if shot == "look":
        # Lumi's own eyes, in the cradle, looking out of the door
        return P3(-0.05, 0.0, 1.24), P3(6.0, -0.35, 0.95), 56
    if shot == "voice":
        return P3(4.95, 1.35, 0.6), P3(2.45, 0.0, 1.1), 34
    if shot == "bench":
        # beside her path, low: the plate is wide, the film camera pans in it from the pod to the bench
        return P3(4.3, -5.0, 1.05), P3(4.3 + 5.0 * math.tan(math.radians(11.0)), 0.0, 1.0), 40
    if shot == "alone":
        return P3(-5.9, 6.5, 4.6), P3(8.0, -1.0, 1.75), 46
    if shot == "alone1":
        return P3(-7.0, 4.6, 6.2), P3(8.0, -0.6, 1.2), 44
    if shot == "alone2":
        return P3(-9.5, 2.0, 8.5), P3(9.0, -0.4, 2.0), 40
    if shot == "alone3":
        return P3(-5.5, 6.5, 4.6), P3(8.0, -1.0, 1.6), 48
    if shot == "handoff":
        pos, look = game_cam_pose((END.x, END.y), END_YAW)
        return pos, look, CAM_FOV
    if shot == "handoff0":
        return handoff_cam(0)
    if shot == "wide":
        # the dressed yard from high over its south-east corner (renders/v3/yard_trash_wide.jpg)
        return P3(-8.8, 10.0, 7.4), P3(8.5, -1.2, 0.6), 54
    if shot == "wide2":
        return P3(-6.0, -12.0, 8.0), P3(9.0, 2.5, 0.0), 50
    raise SystemExit("no camera for " + shot)


def set_cam(cam, pos, look, fov):
    cam.location = pos
    cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24
    cam.data.lens = 12.0 / math.tan(math.radians(fov) / 2)
    cam.data.dof.use_dof = False
    cam.data.clip_start = 0.05


def cam_json(cam, path, extra=None):
    """What the 2D effects need: world point -> pixel."""
    bpy.context.view_layer.update()
    d = dict(pos=list(cam.matrix_world.translation), inv=[list(r) for r in cam.matrix_world.inverted()],
             tan=math.tan(cam.data.angle_y / 2) if cam.data.sensor_fit == "VERTICAL" else None,
             pod=list(POD), door=list(DOOR), end=list(END), bench=list(BENCH), f=list(F2), r=list(R2), back=list(BACK), side=list(SIDE),
             pad_z=PAD_Z, sun=list(sun_dir()))
    if "pod" in CR:
        mw = CR["pod"].matrix_world
        d["spark"] = list(mw @ CR["spark_local"])
        d["top"] = list(mw @ CR["top_local"])
    d.update(extra or {})
    json.dump(d, open(path, "w"))


# ---------------------------------------------------------------------------------------------------------------
def render(path):
    t1 = time.time()
    S.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return time.time() - t1


def png_out(rgba=False):
    S.render.image_settings.file_format = "PNG"
    S.render.image_settings.color_mode = "RGBA" if rgba else "RGB"
    S.render.image_settings.compression = 15


def frames_arg():
    out = []
    for part in DA.get("frames", "0-0").split(","):
        if "-" in part:
            a, b = part.split("-")
            out += list(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    return out


def valid(path):
    return os.path.exists(path) and os.path.getsize(path) > 2000


JOBS = {
    # state=before
    "sky": dict(shot="sky", res=(1536, 864), over=1.5, spp=20, lumi=0),
    "impact_a": dict(shot="impact", res=(1152, 648), over=1.2, spp=20, lumi=0),
    # state=after
    "impact_b": dict(shot="impact", res=(1152, 648), over=1.2, spp=20, lumi=0, hatch=0.0),
    "dust": dict(shot="dust", res=(1248, 702), over=1.3, spp=20, lumi=0, hatch=0.0),
    "look_bg": dict(shot="look", res=(1248, 702), over=1.3, spp=20, lumi=0, podhide=1),
    "voice": dict(shot="voice", res=(1152, 648), over=1.2, spp=20, lumi=0, hatch=1.0),
    "bench": dict(shot="bench", res=(2200, 966), fov=66.1, over=1.0, spp=16, lumi=0, hatch=1.0),
    "alone": dict(shot="alone", res=(1152, 648), over=1.2, spp=20, lumi=1, hatch=1.0),
    "wide": dict(shot="wide", res=(1920, 1080), over=1.0, spp=24, lumi=1, hatch=1.0),
}


def setup_job(cam, j):
    pos, look, fov = cam_pose(j["shot"], 1.0)
    fov = j.get("fov", fov)
    set_cam(cam, pos, look, math.degrees(2 * math.atan(math.tan(math.radians(fov) / 2) * j.get("over", 1.0))))
    S.render.resolution_x, S.render.resolution_y = j["res"]
    S.cycles.samples = j.get("spp", 16)
    if "pod" in CR:
        CR["podm"].set_hatch(CR["pod"], j.get("hatch", 1.0))
        for o in [CR["pod"]] + list(CR["pod"].children_recursive):
            o.hide_render = bool(j.get("podhide", 0))
    lumi_pose(**lumi_state(j["shot"], 0))
    if not j.get("lumi", 0):
        LUMI["root"].location.z = -60.0


def filler_town():
    """For the sky shot only: the town goes on past the blocks the yard needs (plain brick boxes in the haze)."""
    rf = random.Random(99)
    mats = [M["brick_a"], M["brick_b"], M["brick_c"], M["stone"]]
    placed = []
    for i in range(400):
        x, y = rf.uniform(-150, 420), rf.uniform(-230, 330)
        if abs(x) < 82 and -58 < y < 135:
            continue
        w, dd, h = rf.uniform(12, 22), rf.uniform(11, 18), rf.choice((2, 3, 3, 4, 4, 5)) * 3.3
        if any(abs(x - px) < (w + pw) / 2 + 7 and abs(y - py) < (dd + pd) / 2 + 7 for px, py, pw, pd in placed):
            continue
        placed.append((x, y, w, dd))
        box("fill", (w, dd, h), (x, y, h / 2), 0.0, rf.choice(mats), rot=(0, 0, rf.uniform(-0.05, 0.05)), segs=1)
        box("fill_roof", (w + 0.5, dd + 0.5, 0.35), (x, y, h + 0.1), 0.0, M["roof"], segs=1)
        if rf.random() < 0.5:
            cyl("fill_tank", 1.3, 2.2, (x + rf.uniform(-3, 3), y + rf.uniform(-3, 3), h + 1.4), M["wood"], segs=12)


def drv_main():
    lumi_setup()
    hatch = float(DA.get("hatch", 0.0))
    if STATE == "after":
        build_crash_pod(hatch)
        build_furrow()
    set_guide(float(DA.get("guide", 0.0)))
    if "sky" in DA.get("jobs", "").split(","):
        filler_town()
    if DA.get("trash", "1") == "1":
        # the polish pass: the yard and the town buried in trash (trash.py)
        exec(compile(open(os.path.join(os.path.dirname(A.driver), "trash.py")).read(), "trash.py", "exec"), globals())
        dress_trash(STATE, "sky" if "sky" in DA.get("jobs", "").split(",") else "yard")
    cam = CAM
    lumi_on = DA.get("lumi", "1") == "1" and STATE == "after"
    if not lumi_on:
        for o in [LUMI["root"]] + list(LUMI["root"].children_recursive):
            o.hide_render = True
    print("[land] build %.0f s  mode %s shot %s" % (time.time() - BUILD_T0, MODE, SHOT), flush=True)

    if MODE == "probe":
        # where the low sun reaches the pad: a map, and Lumi's line
        dg = bpy.context.evaluated_depsgraph_get()
        sd = sun_dir()
        for y in range(9, -10, -1):
            row = ""
            for x in range(-8, 9):
                hit = S.ray_cast(dg, Vector((x, y, 1.0)), sd, distance=600)[0]
                row += "." if hit else "#"
            print("[probe] y %3d %s" % (y, row), flush=True)
        for nm, p in (("pod", POD), ("door", DOOR), ("end", END), ("bench", BENCH)):
            for z in (0.3, 1.0, 2.0):
                print("[probe] %s z %.1f sun %s" % (nm, z, not S.ray_cast(dg, Vector((p.x, p.y, z)), sd, distance=600)[0]), flush=True)
        return

    if MODE == "plate":
        # one or more plates in one run: shots=a,b,c (files <dir>/plate_<shot><tag>.png + .json)
        over = float(DA.get("over", 1.0))
        png_out()
        S.render.use_persistent_data = True
        for shot in DA.get("shots", SHOT).split(","):
            u = float(DA.get("u", 1.0))
            pos, look, fov = cam_pose(shot, u)
            fov2 = math.degrees(2 * math.atan(math.tan(math.radians(fov) / 2) * over))
            set_cam(cam, pos, look, fov2)
            st = lumi_state(DA.get("lumi_shot", shot.rstrip("0123456789")), int(DA.get("lumi_frame", 0)))
            if DA.get("podhide") == "1" or shot == "look":
                for o in [CR["pod"]] + list(CR["pod"].children_recursive):
                    o.hide_render = True
            lumi_pose(**st)
            if shot.rstrip("0123456789") in ("sky", "impact", "dust", "look") or DA.get("lumi", "1") == "0":
                LUMI["root"].location.z = -60.0
            out = os.path.join(DA.get("dir", "/tmp/gf3/landing/t"), "plate_%s%s.png" % (shot, DA.get("tag", "")))
            if valid(out) and DA.get("force", "0") != "1":
                continue
            cam_json(cam, out.rsplit(".", 1)[0] + ".json", dict(fov=fov, over=over))
            dt = render(out)
            print("[land] plate %s %.0f s -> %s" % (shot, dt, out), flush=True)
        return

    if MODE == "jobs":
        # the plates, several in one run (the yard takes 90 s to build): jobs=a,b,c from JOBS
        png_out()
        S.render.use_persistent_data = True
        d = DA.get("dir", "/tmp/gf3/landing/plates")
        os.makedirs(d, exist_ok=True)
        for name in DA["jobs"].split(","):
            j = JOBS[name]
            out = os.path.join(d, name + ".png")
            if valid(out) and DA.get("force", "0") != "1":
                continue
            setup_job(cam, j)
            cam_json(cam, os.path.join(d, name + ".json"), dict(fov=j.get("fov", cam_pose(j["shot"], 1.0)[2]), over=j.get("over", 1.0)))
            dt = render(out + ".tmp.png")
            os.replace(out + ".tmp.png", out)
            print("[land] job %s %.0f s -> %s" % (name, dt, out), flush=True)
        return

    if MODE == "full":
        # every frame its own render of the whole yard (the hand-off's glide)
        d = DA.get("dir", "/tmp/gf3/landing/%s" % SHOT)
        os.makedirs(d, exist_ok=True)
        S.render.use_persistent_data = True
        png_out()
        for fr in frames_arg():
            out = os.path.join(d, "f_%04d.png" % fr)
            if valid(out):
                continue
            pos, look, fov = handoff_cam(fr)
            set_cam(cam, pos, look, fov)
            lumi_pose(**lumi_state(SHOT, fr))
            set_guide(ease((fr / FPS - 2.45) / 0.75))
            cam_json(cam, os.path.join(d, "cam_%04d.json" % fr), dict(fov=fov, over=1.0))
            dt = render(out + ".tmp.png")
            os.replace(out + ".tmp.png", out)
            print("[land] %s frame %d  %.1f s" % (SHOT, fr, dt), flush=True)
        return

    if MODE == "fg":
        (mode_fg_look if SHOT == "look" else mode_fg_hatch)(cam)
        return

    if MODE == "lumi":
        # Lumi alone in a plate's camera (job=<plate job>): the rest of the yard leaves the picture; the ground stays as a
        # shadow catcher, the pod as a holdout, the town as shade and reflections
        job = DA.get("job", SHOT)
        d = DA.get("dir", "/tmp/gf3/landing/%s_lumi" % job)
        os.makedirs(d, exist_ok=True)
        setup_job(cam, JOBS[job])
        S.cycles.samples = int(DA.get("spp", 16))
        keep = set([LUMI["root"]] + list(LUMI["root"].children_recursive) + [LUMI["light"], cam])
        pod_objs = set([CR["pod"]] + list(CR["pod"].children_recursive))
        for o in bpy.data.objects:
            if o in keep or o.type == "LIGHT":
                continue
            if o.name.startswith(("slab", "ground")):
                # (a shadow catcher here also caught the town's and the pod's shade and blacked the ground out)
                o.visible_camera = False
                continue
            if o in pod_objs:
                o.is_holdout = True
                continue
            if o.name.startswith("furrow") or (o.type == "MESH" and max(o.dimensions) > 9.0):
                o.visible_camera = False
                continue
            o.hide_render = True
        S.render.film_transparent = True
        S.render.use_persistent_data = True
        png_out(True)
        bd = DA.get("border") or LAYER_BORDER.get(job)
        if bd:
            x0, y0, x1, y1 = (float(v) for v in bd.split(",")) if isinstance(bd, str) else bd
            S.render.use_border = True
            S.render.use_crop_to_border = False
            S.render.border_min_x, S.render.border_min_y, S.render.border_max_x, S.render.border_max_y = x0, y0, x1, y1
        for fr in frames_arg():
            out = os.path.join(d, "l_%04d.png" % fr)
            if valid(out):
                continue
            lumi_pose(**lumi_state(JOBS[job]["shot"], fr))
            dt = render(out + ".tmp.png")
            os.replace(out + ".tmp.png", out)
            print("[land] %s lumi %d  %.1f s" % (job, fr, dt), flush=True)
        return


LAYER_BORDER = {"bench": (0.34, 0.26, 0.74, 0.64), "voice": (0.40, 0.10, 0.72, 0.86)}


# ---------------------------------------------------------------------------------------------------------------
# 17 LOOK: Lumi's own eyes. The hatch jams, then gives and falls open into a ramp.
# ---------------------------------------------------------------------------------------------------------------
LOOK_FG_LAST = 76


def hatch_t(t):
    if t < 0.55:
        return 0.0
    if t < 1.95:
        h = 0.075 * (1 - math.exp(-(t - 0.55) * 22.0) * math.cos((t - 0.55) * 30.0))          # clunk: a hand's width, and stuck
        for at, amp in ((1.15, 0.022), (1.52, 0.034), (1.78, 0.02)):                           # it works at the jam
            if t > at:
                h += amp * math.exp(-(t - at) * 9.0) * abs(math.sin((t - at) * 26.0)) + amp * 0.35 * (1 - math.exp(-(t - at) * 14.0))
        return h
    h0 = hatch_t(1.9499)
    u = (t - 1.95) / 0.78
    if u < 1.0:
        return h0 + (1.0 - h0) * u ** 2.3                                                         # it falls: slow, then all at once
    b = t - 2.73
    return 1.0 - 0.065 * math.exp(-b * 9.0) * abs(math.sin(b * 15.0))                              # one bounce on the dirt, and still


def mode_fg_look(cam):
    d = DA.get("dir", "/tmp/gf3/landing/look_fg")
    os.makedirs(d, exist_ok=True)
    setup_job(cam, JOBS["look_bg"])
    pod_objs = set([CR["pod"]] + list(CR["pod"].children_recursive))
    for o in bpy.data.objects:
        if o in pod_objs:
            o.hide_render = False
        elif o.type == "LIGHT" or o is cam:
            continue
        elif o.name.startswith("furrow") or (o.name.startswith(("clod", "shard", "lump", "hull")) and (Vector((o.location.x, o.location.y, 0)) - POD).length < 5.0):
            continue                             # the thrown dirt the ramp falls into: in this layer, or the buried ramp tip shows black
        elif o.name.startswith(("slab", "ground", "furrow", "kerb")) or (o.type == "MESH" and max(o.dimensions) > 9.0):
            o.visible_camera = False             # still there to shade and to bounce
        else:
            o.hide_render = True
    S.render.film_transparent = True
    S.render.use_persistent_data = True
    png_out(True)
    S.cycles.samples = int(DA.get("spp", 16))
    S.render.resolution_percentage = int(DA.get("scale", 100))
    light = bpy.data.objects.get(CR["pod"].get("cabin_light", ""))
    if DA.get("probe"):                       # what is in a pixel (probe=x,y in 0..1 from the top left): the chain of hits
        CR["podm"].set_hatch(CR["pod"], 1.0)
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        px, py = (float(v) for v in DA["probe"].split(","))
        th = math.tan(cam.data.angle_y / 2)
        asp = S.render.resolution_x / S.render.resolution_y
        dirv = (cam.matrix_world.to_3x3() @ Vector(((px * 2 - 1) * th * asp, (1 - py * 2) * th, -1))).normalized()
        o0 = cam.matrix_world.translation.copy()
        for i in range(10):
            hit, loc, nor, idx, ob, mw = S.ray_cast(dg, o0, dirv, distance=50)
            if not hit:
                break
            print("[probe] %d %s at %.2f %.2f %.2f hide %s cam %s mat %s" % (i, ob.name, loc.x, loc.y, loc.z, ob.hide_render, ob.visible_camera,
                  ob.material_slots[ob.data.polygons[idx].material_index].material.name if ob.type == "MESH" and ob.material_slots else "-"), flush=True)
            o0 = loc + dirv * 0.002
        return
    for fr in frames_arg():
        out = os.path.join(d, "g_%04d.png" % fr)
        if valid(out):
            continue
        t = fr / FPS
        CR["podm"].set_hatch(CR["pod"], hatch_t(t))
        if light is not None:
            light.data.energy = 0.9
        dt = render(out + ".tmp.png")
        os.replace(out + ".tmp.png", out)
        print("[land] look fg %d  hatch %.3f  %.1f s" % (fr, hatch_t(t), dt), flush=True)


# ---------------------------------------------------------------------------------------------------------------
# 16 HATCH: the dark cabin, tilted; Lumi strapped in the cradle, the tray of seedlings beside her; her eyes open.
# After round 2's s07_eyes.py (same cut-away shell, same lights), in the crashed pod.
# ---------------------------------------------------------------------------------------------------------------
def eyes_state(fr):
    t = fr / FPS
    # eyes: a flutter at 1.5 s (open, shut, open a little longer, shut), then awake
    lvl, lid = 0.0, 0.07
    for a, b, v in ((1.50, 1.58, 0.35), (1.75, 1.87, 0.6)):
        if a <= t < b:
            lvl, lid = v, 0.5 if v < 0.5 else 0.8
    if t >= 2.02:
        k = ease((t - 2.02) / 0.55)
        lvl, lid = 0.45 + 0.55 * k, 0.55 + 0.45 * ease((t - 2.02) / 0.3)
    lid = min(lid, blink(t, 3.55, 0.34)) if t > 3.0 else lid
    body = ease((t - 2.2) / 0.9)                                   # her other lights follow the eyes
    wake = ease((t - 2.15) / 1.3)                                  # the head comes up off the strap
    to_tray = ease_back((t - 4.0) / 0.75, 0.6) - ease_back((t - 5.0) / 0.55, 0.6)   # a look down at the tray, and back to the door
    pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.25 - 1.2)     # the low-battery lamp, slow
    return dict(lvl=lvl, lid=lid, body=body, head_pitch=math.radians(-13) * (1 - wake) - math.radians(11) * to_tray,
                head_roll=math.radians(9) * (1 - wake), head_yaw=math.radians(24) * to_tray, pulse=pulse ** 2)


def build_tray(parent_matrix):
    """The tray of seedlings Lumi carried down (story/crash_site.gd _build_tray): a shallow graphite tray, dark soil,
    two rows of seedlings, strapped to the cabin wall beside the cradle."""
    tray = empty("SeedTray")
    tray.matrix_world = parent_matrix
    box("tray", (0.40, 0.25, 0.07), (0, 0, 0.035), 0.012, M["graphite"], parent=tray, segs=1)
    box("tray_soil", (0.37, 0.22, 0.02), (0, 0, 0.066), 0.004, M["soil"], parent=tray, segs=1)
    box("tray_strap", (0.05, 0.27, 0.008), (-0.1, 0, 0.074), 0.002, M["cloth"], parent=tray, segs=1)
    leaf = plain("seedling", P["leaf_mid"], 0.5)
    leaf.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = srgb("#8fd06a")
    leaf.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.05
    stem = plain("seedling_stem", "#7f9a52", 0.6)
    rt = random.Random(12)
    for ix in range(5):
        for iy in range(2):
            x, y = -0.15 + ix * 0.075 + rt.uniform(-0.01, 0.01), -0.055 + iy * 0.11 + rt.uniform(-0.01, 0.01)
            if abs(x + 0.1) < 0.03:
                continue
            hgt = rt.uniform(0.05, 0.10)
            cyl("stem", 0.004, hgt, (x, y, 0.07 + hgt / 2), stem, segs=6, parent=tray, rot=(rt.uniform(-0.15, 0.15), rt.uniform(-0.15, 0.15), 0))
            for sgn in (-1, 1):
                a = rt.uniform(0, 3.14)
                o = box("leaf", (0.042, 0.02, 0.003), (x + math.cos(a) * 0.017 * sgn, y + math.sin(a) * 0.017 * sgn, 0.07 + hgt), 0.001, leaf,
                        rot=(0, -0.45 * sgn, a), parent=tray, segs=1)
    return tray


def mode_fg_hatch(cam):
    d = DA.get("dir", "/tmp/gf3/landing/hatch")
    os.makedirs(d, exist_ok=True)
    PODM = CR["podm"]
    pod = CR["pod"]
    PODM.set_hatch(pod, 0.0)
    PM = pod.matrix_world.copy()
    pod_objs = set([pod] + list(pod.children_recursive))
    lumi_objs = set([LUMI["root"]] + list(LUMI["root"].children_recursive))
    for o in bpy.data.objects:
        if o in pod_objs or o in lumi_objs or o is cam:
            continue
        o.hide_render = True
    # no yard light in here: the cabin's own little lights
    S.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    w = bpy.data.worlds.new("dark")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.020, 0.018, 0.018, 1)
    S.world = w
    light = bpy.data.objects.get(pod.get("cabin_light", ""))
    light.data.energy = 0.0
    light.hide_render = True
    body = bpy.data.objects[pod["body"]]
    seen = body.copy()
    seen.data = body.data.copy()
    COL.objects.link(seen)
    bm = bmesh.new()
    bm.from_mesh(seen.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.38], context="FACES")
    bm.to_mesh(seen.data)
    bm.free()
    for o in pod_objs:
        if o.name.startswith(("Body", "Hatch", "HatchTrim", "Details", "TornPanel")) and o is not seen:
            o.visible_camera = False
            o.visible_shadow = False
    # Lumi in the cradle, facing the door
    root = LUMI["root"]
    BL.set_pose(LUMI["rig"], BL.POSES["sheet"])
    L0 = Matrix.Translation((0.0, 0.2, 0.74)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(LUMI_SCALE, 4)
    root.matrix_world = PM @ L0
    eye_z = 0.74 + 0.866 * LUMI_SCALE
    LUMI["light"].data.energy = 0.0
    # the harness (two belts to a buckle) and the tray
    web = plain("s7_web", "#b8a98c", 0.85)
    steel = M["steel"]
    bmh = bmesh.new()
    buckle = Vector((0.0, -0.105, 0.99))
    for sx in (-1, 1):
        pts = [Vector((sx * 0.16, 0.50, 1.50)), Vector((sx * 0.30, 0.16, 1.30)), Vector((sx * 0.25, -0.06, 1.17)), buckle + Vector((sx * 0.03, 0, 0.02))]
        for a_, b_ in zip(pts, pts[1:]):
            m_, ln = PODM._between(a_, b_)
            PODM._box(bmh, (0.05, 0.012, ln), m_, 0, 0.003)
    PODM._box(bmh, (0.09, 0.03, 0.07), Matrix.Translation(buckle), 1, 0.008)
    me = bpy.data.meshes.new("harness")
    bmh.to_mesh(me)
    bmh.free()
    me.materials.append(web)
    me.materials.append(steel)
    ho = bpy.data.objects.new("harness", me)
    COL.objects.link(ho)
    ho.matrix_world = PM
    tray = build_tray(PM @ Matrix.Translation((-0.47, 0.10, 0.80)) @ Matrix.Rotation(math.radians(74), 4, "Z") @ Matrix.Rotation(math.radians(-10), 4, "Y"))
    tl = bpy.data.lights.new("TrayGlow", "POINT")
    tl.color = (0.55, 1.0, 0.6)
    tl.energy = 0.06
    tl.shadow_soft_size = 0.1
    tlo = bpy.data.objects.new("TrayGlow", tl)
    COL.objects.link(tlo)
    tlo.matrix_world = PM @ Matrix.Translation((-0.42, 0.02, 1.02))

    def area(name, loc, target, sx, sy, power, col):
        dd = bpy.data.lights.new(name, "AREA")
        dd.shape = "RECTANGLE"
        dd.size, dd.size_y = sx, sy
        dd.energy = power
        dd.color = col
        o = bpy.data.objects.new(name, dd)
        COL.objects.link(o)
        loc, target = Vector(loc), Vector(target)
        o.matrix_world = PM @ (Matrix.Translation(loc) @ (target - loc).to_track_quat("-Z", "Y").to_matrix().to_4x4())
        return o
    area("Seam", (0.47, -0.60, 1.05), (-0.25, 0.45, 1.25), 0.012, 1.0, 0.50, srgb("#ffb070")[:3])
    area("Windows", (0.0, -0.42, 1.82), (0.0, 0.25, 1.35), 0.7, 0.14, 0.85, srgb("#7f8ea6")[:3])
    area("Floor", (0.0, -0.3, 0.5), (0.0, 0.3, 1.3), 0.8, 0.5, 0.55, srgb("#cda287")[:3])
    area("Fill", (0.0, -2.3, eye_z + 0.5), (0.0, 0.2, eye_z - 0.2), 1.6, 1.0, 1.25, (0.55, 0.60, 0.70))
    # the low-battery lamp: one small red tell-tale on the side panel, and its light on her
    fr9 = PODM.facet_frame(9, 1.2, -PODM.WALL - 0.07)
    bat_m = plain("battery_red", "#3a0d08", 0.4, emit=P["red"], strength=1.0)
    bo = box("battery", (0.05, 0.02, 0.012), (0, 0, 0), 0.003, bat_m, segs=1)
    bo.matrix_world = PM @ fr9 @ Matrix.Translation((0.07, 0.06, 0.0))
    bl = bpy.data.lights.new("BatteryGlow", "POINT")
    bl.color = srgb(P["red"])[:3]
    bl.shadow_soft_size = 0.05
    blo = bpy.data.objects.new("BatteryGlow", bl)
    COL.objects.link(blo)
    blo.matrix_world = PM @ fr9 @ Matrix.Translation((0.07, 0.06, 0.06))
    bat_s = bat_m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    eg = bpy.data.lights.new("EyeGlow", "POINT")
    eg.color = BL.CYAN[:3]
    eg.shadow_soft_size = 0.2
    ego = bpy.data.objects.new("EyeGlow", eg)
    COL.objects.link(ego)
    ego.matrix_world = PM @ Matrix.Translation((0.0, -0.30, eye_z - 0.05))
    # camera: 65 mm, from the door side, a little off her axis; the world's level, so the cabin hangs tilted
    cl = Vector((0.10, -2.72, eye_z - 0.02))
    ct = Vector((-0.07, 0.2, eye_z - 0.11))
    cmw = PM @ (Matrix.Translation(cl) @ (ct - cl).to_track_quat("-Z", "Y").to_matrix().to_4x4())
    look = (PM @ ct) - cmw.translation
    cam.matrix_world = Matrix.Translation(cmw.translation) @ look.to_track_quat("-Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(math.radians(float(DA.get("roll", 3.0))), 4, "Z")
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.sensor_width = 36
    cam.data.lens = 65.0 / float(DA.get("over", 1.08))
    cam.data.dof.use_dof = False
    cam.data.clip_start = 0.1
    S.render.film_transparent = False
    S.render.use_persistent_data = True
    S.cycles.samples = int(DA.get("spp", 12))
    S.cycles.max_bounces = 3
    S.view_settings.look = "AgX - Base Contrast"
    S.view_settings.exposure = 0.7
    png_out()
    for fr in frames_arg():
        out = os.path.join(d, "f_%04d.png" % fr)
        if valid(out):
            continue
        st = eyes_state(fr)
        LUMI["eye_level"].default_value = st["lvl"]
        LUMI["eye_squash"].default_value = 1.0 / max(0.05, st["lid"])
        for name, (sck, v0) in LUMI["glow0"].items():
            sck.default_value = v0 * (0.0 + st["body"] * (0.55 if name.startswith("thruster") else 0.8))
        eg.energy = 0.42 * st["lvl"] * min(1.0, st["lid"] * 1.3)
        LUMI["rig"]["head"].rotation_euler = (st["head_pitch"], st["head_roll"], -st["head_yaw"])
        pulse = float(DA.get("pulse", 0.0))        # the lamp's slow pulse is mixed in afterwards (comp.py) from two renders
        bat_s.default_value = 0.25 + 5.0 * pulse
        bl.energy = 0.012 + 0.11 * pulse
        dt = render(out + ".tmp.png")
        os.replace(out + ".tmp.png", out)
        print("[land] hatch %d  %.1f s" % (fr, dt), flush=True)


# The hand-off (3.4 s, 82 frames): low at Lumi's left, the crashed pod behind her; the camera swings behind her and
# rises into the game camera (sphere_cam.gd: fov 70, 6.2 m, pitch -0.32 rad) over 2.2 s, ease in-out cubic.
HO_GLIDE = (0.15, 2.35)
HO_START = dict(angle=math.radians(118), dist=3.4, height=0.84, look_h=0.84, fov=44.0)


def handoff_cam(fr):
    t = fr / FPS
    e = ease_cubic((t - HO_GLIDE[0]) / (HO_GLIDE[1] - HO_GLIDE[0]))
    end = dict(angle=math.pi, dist=CAM_DIST * math.cos(CAM_PITCH), height=CAM_FOCUS_H + CAM_DIST * math.sin(-CAM_PITCH), look_h=CAM_FOCUS_H, fov=CAM_FOV)
    k = {n: HO_START[n] + (end[n] - HO_START[n]) * e for n in end}
    e_h = ease_cubic((t - HO_GLIDE[0] - 0.12) / (HO_GLIDE[1] - HO_GLIDE[0] - 0.12))
    k["height"] = HO_START["height"] + (end["height"] - HO_START["height"]) * e_h
    feet = Vector((END.x, END.y, PAD_Z))
    off = F2 * math.cos(k["angle"]) + R2 * math.sin(k["angle"])   # angle pi = straight behind her
    pos = feet + off * k["dist"] + Vector((0, 0, k["height"]))
    look = feet + Vector((0, 0, k["look_h"]))
    return pos, look, k["fov"]


drv_main()
