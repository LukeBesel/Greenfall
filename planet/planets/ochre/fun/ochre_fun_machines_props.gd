extends RefCounted
## The small things that come out of Ochre's machines when they answer Lumi (ochre_fun_machines.gd).
## +Y up, front +Z.

static var _kept: Dictionary = {}
static var _ring_mesh: TorusMesh


## "duster" (an arm along +Z, the feathers' end at 0, its foot at -2.6), "spanner" (hangs from the origin
## on its wire), "flag" (a post 0.75 m high with a board), "pebble".
static func make(what: String) -> MeshInstance3D:
	if not _kept.has(what):
		var b := KitMesh.Builder.new(5300 + hash(what) % 90, OchreSites.KIT_PALETTE, "restored")
		match what:
			"duster": _duster(b)
			"spanner": _spanner(b)
			"flag": _flag(b)
			"pebble": b.add("rock", OchreHinterProps._rock_prim(4), Transform3D(Basis.from_scale(Vector3(0.2, 0.15, 0.17)), Vector3(0, 0.05, 0)), 0.5, 0.0)
		_kept[what] = KitMesh.instance(b, "restored", false)
	return (_kept[what] as MeshInstance3D).duplicate() as MeshInstance3D


static func warm() -> bool:
	for what: String in ["duster", "spanner", "flag", "pebble"]:
		if not _kept.has(what):
			make(what).free()
			return true
	return false


static func drop() -> void:
	for what: String in _kept:
		(_kept[what] as Node).free()
	_kept.clear()


## A lazy-tongs arm with a feather duster: somebody in the workshop once had time.
static func _duster(b: KitMesh.Builder) -> void:
	var n: int = 7
	var step: float = 2.0 / n
	for k: int in n:
		var z: float = -2.5 + k * step
		for s: float in [-1.0, 1.0]:
			b.rod("paint:#d99a1c", Vector3(0.012 * s, -0.11 * s, z), Vector3(0.012 * s, 0.11 * s, z + step), 0.014, 6)
		b.rod("dark_steel", Vector3(-0.03, 0, z + step * 0.5), Vector3(0.03, 0, z + step * 0.5), 0.018, 6)
	b.rod("wood:#7a5636", Vector3(0, 0, -0.55), Vector3(0, 0, -0.2), 0.022, 8)
	b.cyl("paint:#a8372a", 0.035, 0.05, KitMesh.xf(Vector3(0, 0, -0.24), Vector3(90, 0, 0)), 0.01, 10)
	# The feathers: three rings of soft leaves round the stick, dark at the root and pale outside.
	for ring: int in 3:
		var many: int = 7 + ring * 2
		for k: int in many:
			var a: float = TAU * (k + 0.5 * ring) / many
			var lean: float = 16.0 + 22.0 * ring
			var leaf := PackedVector3Array([Vector3(0.0, 0, 1), Vector3(0.04, 0.07, 1), Vector3(0.048, 0.15, 1), Vector3(0.028, 0.25, 1), Vector3(0, 0.3, 1)])
			var t := Transform3D(Basis(Vector3.BACK, a), Vector3(0, 0, -0.2 + 0.02 * (2 - ring))) * KitMesh.xf(Vector3(0, 0.015, 0), Vector3(90.0 - lean, 0, 0)) * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.35)), Vector3.ZERO)
			b.add(["paint:#5f4d47", "paint:#94806f", "paint:#c9b69a"][ring], KitMesh.lathe(leaf, 6), t, 0.5, 0.0)


static func _spanner(b: KitMesh.Builder) -> void:
	var pts := PackedVector3Array()
	for k: int in 25:
		var a: float = TAU * k / 6.0
		pts.append(Vector3(cos(a) * 0.022, -0.55 * k / 24.0, sin(a) * 0.022))
	b.tube("dark_steel", pts, 0.006, 5)
	var t := Vector3(0, -0.57, 0)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.028, -0.012, 1), Vector3(0.05, -0.012, 1), Vector3(0.05, 0.012, 1), Vector3(0.028, 0.012, 1), Vector3(0.028, -0.012, 1)]), 14), KitMesh.xf(t + Vector3(0, -0.03, 0), Vector3(90, 0, 0)))
	b.box("paint:#d8632a", Vector3(0.038, 0.3, 0.018), KitMesh.xf(t + Vector3(0, -0.22, 0)), 0.005)
	b.cyl("paint:#d8632a", 0.055, 0.022, KitMesh.xf(t + Vector3(0, -0.4, -0.011), Vector3(90, 0, 0)), 0.004, 14)
	for sx: float in [-0.036, 0.036]:
		b.box("paint:#d8632a", Vector3(0.028, 0.085, 0.022), KitMesh.xf(t + Vector3(sx, -0.455, 0), Vector3(0, 0, sx * -300.0)), 0.004)


static func _flag(b: KitMesh.Builder) -> void:
	var pts := PackedVector3Array()
	for k: int in 33:
		var a: float = TAU * k / 6.0
		pts.append(Vector3(cos(a) * 0.035, 0.3 * k / 32.0, sin(a) * 0.035))
	b.tube("steel", pts, 0.007, 5)
	b.rod("steel", Vector3(0, 0.28, 0), Vector3(0, 0.44, 0), 0.012, 6)
	b.box("paint:#2f6f6c", Vector3(0.5, 0.3, 0.02), KitMesh.xf(Vector3(0, 0.58, 0)), 0.006)
	b.box("paint:#e4dcc6", Vector3(0.45, 0.25, 0.008), KitMesh.xf(Vector3(0, 0.58, 0.011)), 0.003)


## A ring of smoke of radius 1; scale it. `soft`: its own material to fade.
static func ring(col: Color) -> MeshInstance3D:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.72
		_ring_mesh.outer_radius = 1.12
		_ring_mesh.rings = 28
		_ring_mesh.ring_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/ochre/fun/ochre_fun_machines_ring.gdshader")
	m.set_shader_parameter("smoke", col)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
