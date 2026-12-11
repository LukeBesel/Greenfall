"""Round 3, shot 12: the bpy side of the re-entry. The heat on THE pod's shield (a glowing skin), the shock layer that
wraps its rim (after round 2's source/space/s4_pod.py) and the light they throw on the shell. The plasma wake is drawn
in comp3.py (fx3.py)."""
import math
import bpy, bmesh
from mathutils import Vector


def _N(nt, kind, **kw):
	n = nt.nodes.new(kind)
	for k, v in kw.items():
		if k == 'op': n.operation = v
		elif k == 'blend': n.data_type = 'RGBA'; n.blend_type = v
		elif k == 'interp': n.interpolation_type = v
		elif k.startswith('i') and k[1:].isdigit(): n.inputs[int(k[1:])].default_value = v
		else: setattr(n, k, v)
	return n


def lathe(sc, name, prof, seg=48, mat=None, parent=None):
	bm = bmesh.new(); rings = []
	for (r, z) in prof:
		rings.append([bm.verts.new((r * math.cos(2 * math.pi * j / seg), r * math.sin(2 * math.pi * j / seg), z)) for j in range(seg)] if r > 1e-6 else [bm.verts.new((0, 0, z))])
	for a, b in zip(rings[:-1], rings[1:]):
		for j in range(seg):
			if len(a) == 1: bm.faces.new((a[0], b[(j + 1) % seg], b[j]))
			elif len(b) == 1: bm.faces.new((a[j], a[(j + 1) % seg], b[0]))
			else: bm.faces.new((a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]))
	me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me)
	for p in me.polygons: p.use_smooth = True
	if mat: me.materials.append(mat)
	o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.parent = parent
	return o


def glow_mat(name, z0, z1, col_hot, col_cool, streak, facing_pow):
	"""Light only (added): falls from z0 to z1 along the pod's axis, streaked along it, soft at the silhouette."""
	m = bpy.data.materials.new(name); m.use_nodes = True
	nt = m.node_tree; L = nt.links.new
	for n in list(nt.nodes): nt.nodes.remove(n)
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	co = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
	sp = nt.nodes.new("ShaderNodeSeparateXYZ"); L(co, sp.inputs[0])
	fall = _N(nt, "ShaderNodeMapRange", interp='SMOOTHERSTEP', i1=z0, i2=z1, i3=1.0, i4=0.0); L(sp.outputs["Z"], fall.inputs[0])
	mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (streak[0], streak[0], streak[1]); L(co, mp.inputs["Vector"])
	nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 1.0; nz.inputs["Detail"].default_value = 3.0; nz.inputs["Roughness"].default_value = 0.6
	L(mp.outputs[0], nz.inputs["Vector"])
	nm = _N(nt, "ShaderNodeMapRange", i1=0.36, i2=0.62, i3=0.35, i4=1.0); L(nz.outputs["Fac"], nm.inputs[0])
	lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.5
	fi = _N(nt, "ShaderNodeMath", op='SUBTRACT', i0=1.0); L(lw.outputs["Facing"], fi.inputs[1])
	fc = _N(nt, "ShaderNodeMath", op='POWER', i1=facing_pow); L(fi.outputs[0], fc.inputs[0])
	a1 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(fall.outputs[0], a1.inputs[0]); L(nm.outputs[0], a1.inputs[1])
	a2 = _N(nt, "ShaderNodeMath", op='MULTIPLY'); L(a1.outputs[0], a2.inputs[0]); L(fc.outputs[0], a2.inputs[1])
	st = _N(nt, "ShaderNodeMath", op='MULTIPLY', i1=1.0); L(a2.outputs[0], st.inputs[0])
	cm = _N(nt, "ShaderNodeMix", blend='MIX'); cm.inputs[6].default_value = col_cool + (1,); cm.inputs[7].default_value = col_hot + (1,); L(fall.outputs[0], cm.inputs[0])
	em = nt.nodes.new("ShaderNodeEmission"); L(cm.outputs[2], em.inputs[0]); L(st.outputs[0], em.inputs[1])
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	ad = nt.nodes.new("ShaderNodeAddShader"); L(tr.outputs[0], ad.inputs[0]); L(em.outputs[0], ad.inputs[1])
	L(ad.outputs[0], out.inputs[0])
	return m, st.inputs[1], mp.inputs["Location"]


def build(sc, pod):
	skin_m, skin_s, _ = glow_mat("heat_skin", -0.2, 0.5, (1.0, 0.52, 0.16), (1.0, 0.30, 0.05), (2.0, 2.0), 0.0)
	skin = lathe(sc, "heat_skin", [(0.0, 0.035), (0.45, 0.045), (0.75, 0.095), (0.93, 0.175), (0.995, 0.265), (0.995, 0.335)], mat=skin_m, parent=pod)
	shock_m, shock_s, shock_loc = glow_mat("heat_shock", -0.05, 1.5, (1.0, 0.46, 0.13), (1.0, 0.22, 0.04), (2.4, 0.7), 1.3)
	shock = lathe(sc, "heat_shock", [(0.0, -0.10), (0.5, -0.085), (0.85, -0.03), (1.05, 0.09), (1.13, 0.30), (1.16, 0.7), (1.17, 1.5)], mat=shock_m, parent=pod)
	for o in (skin, shock): o.visible_shadow = False
	ld = bpy.data.lights.new("heat_lamp", 'POINT'); ld.energy = 0.0; ld.color = (1.0, 0.45, 0.14); ld.shadow_soft_size = 0.9
	lo = bpy.data.objects.new("heat_lamp", ld); sc.collection.objects.link(lo); lo.parent = pod; lo.location = (0, 0, -1.3)
	ld2 = bpy.data.lights.new("heat_lamp2", 'POINT'); ld2.energy = 0.0; ld2.color = (1.0, 0.40, 0.12); ld2.shadow_soft_size = 1.5
	lo2 = bpy.data.objects.new("heat_lamp2", ld2); sc.collection.objects.link(lo2); lo2.parent = pod; lo2.location = (1.6, -1.6, 0.6)
	return dict(skin_s=skin_s, shock_s=shock_s, shock_loc=shock_loc, lamp=ld, lamp2=ld2)


def animate(h, heat, t):
	h["skin_s"].default_value = 4.6 * heat ** 1.5
	h["shock_s"].default_value = 0.75 * heat ** 1.3
	h["shock_loc"].default_value = (0, 0, -t * 2.5)
	h["lamp"].energy = 380.0 * heat ** 1.3
	h["lamp2"].energy = 90.0 * heat ** 1.3
