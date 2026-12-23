class_name NanScan
extends RefCounted
## Looks through every MultiMesh under a node for what a vertex shader must never be fed: values
## that are not finite, absurdly far origins, and instances hidden with no size (a zero basis) under
## a shader that is not known to survive one. `--nan-probe` prints it; tests/test_nan_corners.gd uses it.
## A hidden instance is fine as long as its shader collapses it to a point with finite numbers:
## SAFE_ZERO lists our own shaders that were checked for that, built-in materials always do.

const FAR := 1.0e6
## Our shaders whose vertex() was read with a zero basis in mind: nothing that is not finite leaves them
## (no normalize(), inverse() or division of what the instance's basis gives, or a guard on it).
## A shader made in a script is named "inline@" plus that script. Read a shader's vertex() before adding it.
const SAFE_ZERO: PackedStringArray = [
	"flora.gdshader", "junk_piece.gdshader", "junk_far.gdshader", "salvage_models.gdshader", "quay_props.gdshader",
	"litter_item.gdshader", "litter_carpet.gdshader", "light_seam.gdshader", "snow_flake.gdshader", "fauna.gdshader",
	"meadow.gdshader", "vapour_puff.gdshader", "planet_motes.gdshader", "planet_shard.gdshader", "holo_sign.gdshader",
	"anvil_grass.gdshader", "ochre_foliage.gdshader", "fabric.gdshader", "vision_frond.gdshader", "vision_puff.gdshader",
	"inline@water_life.gd", "inline@flutter.gd", "inline@garden_marks.gd", "inline@glim_scan.gd",
]


## One row per MultiMesh: {path, shader, count, zero, singular, bad, far, visible, unread}.
static func scan(root: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mi: MultiMeshInstance3D = n as MultiMeshInstance3D
		var mm: MultiMesh = mi.multimesh
		if mm == null or mm.instance_count == 0:
			continue
		rows.append(_row(mi, mm))
	return rows


static func _row(mi: MultiMeshInstance3D, mm: MultiMesh) -> Dictionary:
	var buf: PackedFloat32Array = mm.buffer
	var stride: int = (12 if mm.transform_format == MultiMesh.TRANSFORM_3D else 8) + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var drawn: int = mm.instance_count if mm.visible_instance_count < 0 else mini(mm.visible_instance_count, mm.instance_count)
	var row: Dictionary = judge(buf, stride, drawn) if mm.transform_format == MultiMesh.TRANSFORM_3D else {"zero": 0, "singular": 0, "bad": 0, "far": 0}
	row.merge({"path": str(mi.get_path()), "shader": shader_of(mi), "count": drawn, "visible": mi.is_visible_in_tree(),
		"unread": buf.size() < drawn * stride})
	return row


## Counts over the first `drawn` instances of a 3D instance buffer (12 floats of transform, then colour
## and custom data): `bad` holds a value that is not finite, `far` lies or reaches past FAR metres,
## `zero` has no size at all, `singular` has no size along one or two of its axes.
static func judge(buf: PackedFloat32Array, stride: int, drawn: int) -> Dictionary:
	var row: Dictionary = {"zero": 0, "singular": 0, "bad": 0, "far": 0}
	for i: int in mini(drawn, buf.size() / stride):
		var o: int = i * stride
		var fine: bool = true
		for k: int in stride:
			if not is_finite(buf[o + k]):
				fine = false
				break
		if not fine:
			row["bad"] += 1
			continue
		# three rows of four: the basis columns are (o, o+4, o+8), (o+1, ..), (o+2, ..); the origin is o+3, o+7, o+11
		var sx: float = Vector3(buf[o], buf[o + 4], buf[o + 8]).length_squared()
		var sy: float = Vector3(buf[o + 1], buf[o + 5], buf[o + 9]).length_squared()
		var sz: float = Vector3(buf[o + 2], buf[o + 6], buf[o + 10]).length_squared()
		if absf(buf[o + 3]) > FAR or absf(buf[o + 7]) > FAR or absf(buf[o + 11]) > FAR or maxf(sx, maxf(sy, sz)) > FAR * FAR:
			row["far"] += 1
		if sx < 1e-12 and sy < 1e-12 and sz < 1e-12:
			row["zero"] += 1
		elif sx < 1e-12 or sy < 1e-12 or sz < 1e-12:
			row["singular"] += 1
	return row


## The shader file every surface is drawn with ("builtin" for StandardMaterial3D and friends), comma separated.
static func shader_of(mi: MultiMeshInstance3D) -> String:
	var names: PackedStringArray = []
	var mats: Array[Material] = []
	if mi.material_override:
		mats.append(mi.material_override)
	elif mi.multimesh and mi.multimesh.mesh:
		for s: int in mi.multimesh.mesh.get_surface_count():
			mats.append(mi.multimesh.mesh.surface_get_material(s))
	if mi.material_overlay:
		mats.append(mi.material_overlay)
	for m: Material in mats:
		var name: String = "builtin"
		while m:
			if m is ShaderMaterial:
				var sh: Shader = (m as ShaderMaterial).shader
				name = "none" if sh == null else (sh.resource_path.get_file() if sh.resource_path != "" and not sh.resource_path.contains("::") else "inline@" + _owner_script(mi))
			if not names.has(name):
				names.append(name)
			m = m.next_pass
			name = "builtin"
	return ",".join(names)


## How many of the MultiMeshes could be read in full. The headless renderer keeps only buffers that were
## written whole (`multimesh.buffer = ...`), none that were filled instance by instance: those are not judged.
static func readable(root: Node) -> int:
	var n: int = 0
	for r: Dictionary in scan(root):
		if not bool(r["unread"]):
			n += 1
	return n


static func _owner_script(n: Node) -> String:
	while n:
		if n.get_script():
			return (n.get_script() as Script).resource_path.get_file()
		n = n.get_parent()
	return "?"


## What is wrong, one line per MultiMesh; empty when all is well.
static func problems(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for r: Dictionary in scan(root):
		var risky: bool = false
		if int(r["zero"]) + int(r["singular"]) > 0:
			for s: String in str(r["shader"]).split(","):
				if s != "builtin" and not SAFE_ZERO.has(s):
					risky = true
		if int(r["bad"]) > 0 or int(r["far"]) > 0 or risky:
			out.append("%s shader=%s drawn=%d not_finite=%d far=%d no_size=%d flat=%d" % [r["path"], r["shader"], r["count"], r["bad"], r["far"], r["zero"], r["singular"]])
	return out


## Meshes in use whose bounds are not finite or absurdly large (a NaN or runaway corner baked into them).
static func mesh_problems(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	var seen: Dictionary = {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh else null)
		if mesh == null or seen.has(mesh.get_rid()):
			continue
		seen[mesh.get_rid()] = true
		var box: AABB = mesh.get_aabb()
		if not box.is_finite() or box.get_longest_axis_size() > FAR or box.position.length() > FAR:
			out.append("%s mesh bounds %s" % [n.get_path(), str(box)])
	return out


static func print_report(root: Node) -> void:
	var by: Dictionary = {}
	for r: Dictionary in scan(root):
		var k: String = str(r["shader"])
		var a: Array = by.get(k, [0, 0, 0, 0, 0, 0])
		a[0] += 1
		a[1] += int(r["count"])
		a[2] += int(r["zero"])
		a[3] += int(r["singular"])
		a[4] += int(r["bad"])
		a[5] += int(r["far"])
		by[k] = a
	for k: String in by:
		var a: Array = by[k]
		print("[nanscan] %-40s multimeshes=%d drawn=%d no_size=%d flat=%d not_finite=%d far=%d" % [k, a[0], a[1], a[2], a[3], a[4], a[5]])
	for p: String in problems(root):
		print("[nanscan] PROBLEM ", p)
	if OS.get_environment("NANSCAN_ROWS") != "":  # every MultiMesh that draws an instance with no size
		for r: Dictionary in scan(root):
			if int(r["zero"]) + int(r["singular"]) > 0:
				print("[nanscan] row %s shader=%s drawn=%d no_size=%d flat=%d" % [r["path"], r["shader"], r["count"], r["zero"], r["singular"]])
	print("[nanscan] read %d of %d MultiMeshes in full (headless keeps only buffers written whole: run it rendered)" % [readable(root), scan(root).size()])
	for p: String in flat_nodes(root):
		print("[nanscan] NO SIZE ", p)
	for p: String in mesh_problems(root):
		print("[nanscan] MESH ", p)


## Visible meshes, particles and labels whose own transform has no volume (a scale of 0 on some axis).
static func flat_nodes(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if not g.is_visible_in_tree() or not g.global_transform.is_finite():
			continue
		if absf(g.global_transform.basis.determinant()) < 1e-12:
			var what: String = g.get_class()
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				var names: PackedStringArray = []
				for s: int in (g as MeshInstance3D).mesh.get_surface_count():
					var m: Material = (g as MeshInstance3D).get_active_material(s)
					var nm: String = ((m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial and (m as ShaderMaterial).shader else "builtin")
					if m is BaseMaterial3D and (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
						nm = "builtin-billboard"
					if not names.has(nm):
						names.append(nm)
				what += " " + ",".join(names)
			out.append("%s (%s) scale %s" % [g.get_path(), what, str(g.global_transform.basis.get_scale())])
	return out
