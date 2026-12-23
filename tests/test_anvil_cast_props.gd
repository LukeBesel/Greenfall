extends GutTest
## The models of the casting yard (planet/planets/anvil/cast_props.gd and what it gathers): every maker
## builds, the parts the machines move are there and where the design has them
## (docs/planets/ANVIL_CHAPTERS.md, "The home light"), and none of it costs too much to draw.

const Props := preload("res://planet/planets/anvil/cast_props.gd")
const Rings := preload("res://planet/planets/anvil/cast_ring_props.gd")
const METALS: Array[String] = ["copper", "glass", "tin", "bronze", "cold", "steel"]
const KINDS: Array[String] = ["ring", "glass", "two_gates", "cool", "turning"]
const CRANE_TRIS: int = 40000
const FURNACE_TRIS: int = 30000
const YARD_TRIS: int = 220000


static func _tris(root: Node) -> int:
	var n: int = 0
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(i)
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			@warning_ignore("integer_division")
			n += ((idx as PackedInt32Array).size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## Where `n` stands in the frame of `root` (nothing here is in the tree).
static func _in(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at: Node = n
	while at != root and at != null:
		t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


static func _box(root: Node3D) -> AABB:
	var out := AABB()
	if root is MeshInstance3D:
		out = (root as MeshInstance3D).mesh.get_aabb()
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var one: AABB = _in(root, m) * (m as MeshInstance3D).mesh.get_aabb()
		out = one if out.size == Vector3.ZERO else out.merge(one)
	return out


func _has(root: Node3D, paths: Array[String]) -> void:
	for p: String in paths:
		assert_true(root.get_node_or_null(p) is Node3D, "%s has %s" % [root.name, p])


## Everything has a mesh, a material on each surface and stands on the ground (never deeper than `sunk`).
func _sound(root: Node3D, sunk: float = 0.15) -> void:
	assert_gt(_tris(root), 0, root.name + " is there")
	assert_gt(_box(root).position.y, -sunk, root.name + " is not sunk")
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		for i: int in mi.mesh.get_surface_count():
			assert_not_null(mi.get_active_material(i), "%s/%s surface %d has a material" % [root.name, mi.name, i])


func test_the_slab_is_the_yard() -> void:
	var slab: Node3D = autofree(Props.yard_slab())
	var b: AABB = _box(slab)
	assert_almost_eq(b.size.x, 44.0, 0.01)
	assert_almost_eq(b.size.z, 30.0, 0.01)
	assert_almost_eq(b.end.y, 0.0, 0.001, "its top is the ground")
	assert_almost_eq(b.get_center().x, 0.0, 0.01)
	var things: Node3D = autofree(Props.clutter())
	_sound(things)
	assert_true(b.grow(0.05).encloses(AABB(_box(things).position * Vector3(1, 0, 1), _box(things).size * Vector3(1, 0, 1))), "nothing lies outside it")


func test_the_crane_runs_on_its_rails_and_hangs_its_hook() -> void:
	var crane: Node3D = autofree(Props.crane())
	_sound(crane)
	_has(crane, ["Bridge", "Bridge/Seat", "Bridge/Trolley", "Bridge/Trolley/Hook", "Bridge/Trolley/Rope", "Rails"])
	assert_lt(_tris(crane), CRANE_TRIS)
	var rails: AABB = _box(crane.get_node("Rails"))
	assert_almost_eq(rails.end.z, Props.RAIL_Z, 0.35)
	assert_almost_eq(rails.position.z, -Props.RAIL_Z, 0.35)
	var frame: AABB = _box(crane.get_node("Bridge"))
	assert_gt(Props.BRIDGE_X.x + frame.position.x, rails.position.x - 0.3, "it stops on the rails")
	assert_lt(Props.BRIDGE_X.y + frame.end.x, rails.end.x + 0.3)
	assert_lt(Props.BRIDGE_X.y + 1.6, 17.0 - 0.4, "its girders stop before the mast")
	# The hook's point is where it was asked to be, the rope reaches from the drum to the block.
	for y: float in [0.6, 3.0, 8.0]:
		Props.hang(crane, y)
		var hook: Node3D = crane.get_node("Bridge/Trolley/Hook")
		var rope: Node3D = crane.get_node("Bridge/Trolley/Rope")
		assert_almost_eq(hook.position.y - Props.BLOCK_H, y, 0.001)
		assert_almost_eq((rope.transform * Vector3(0, -1, 0)).distance_to(hook.position), 0.0, 0.001)
	Props.hang(crane, 3.0, Vector2(0.1, -0.05))
	var swung: Node3D = crane.get_node("Bridge/Trolley/Hook")
	assert_ne(swung.position.x, 0.0)
	assert_almost_eq(((crane.get_node("Bridge/Trolley/Rope") as Node3D).transform * Vector3(0, -1, 0)).distance_to(swung.position), 0.0, 0.001, "swinging too")


func test_a_crate_goes_over_the_furnace_and_into_it() -> void:
	var magnet: Node3D = autofree(Props.magnet())
	var face: float = _box(magnet).position.y
	assert_almost_eq(face, -Props.BLOCK_H - Props.MAGNET_H, 0.01)
	var crate: Node3D = autofree(Props.crate("copper"))
	assert_almost_eq(_box(crate).end.y, Props.CRATE_TOP, 0.03, "the plate is the highest thing on it")
	var furnace: Node3D = autofree(Props.furnace())
	var highest: float = Props.HOOK_Y.y - Props.MAGNET_H - Props.CRATE_TOP
	assert_gt(highest, _box(furnace.get_node("Body")).end.y, "it clears the hood")
	assert_gt(_box((autofree(Props.crane()) as Node3D).get_node("Bridge/Frame")).size.y, highest)


func test_crates_and_signs_tell_the_metals_apart() -> void:
	var seen: Dictionary = {}
	for metal: String in METALS:
		var c: Node3D = autofree(Props.crate(metal))
		_sound(c)
		var b: AABB = _box(c)
		assert_almost_eq(b.size.x, 1.55, 0.1, metal)
		assert_almost_eq(b.size.z, 1.3, 0.15, metal)
		assert_lt(_tris(c), 14000, metal)
		assert_same((c.get_child(0) as MeshInstance3D).mesh, ((autofree(Props.crate(metal)) as Node3D).get_child(0) as MeshInstance3D).mesh, "two of them share a mesh")
		var s: Node3D = autofree(Props.sign(metal))
		var mesh: ArrayMesh = (s.get_child(0) as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_name(i) == "cast:sign":
				seen[snappedf((mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[0].x, 0.5)] = metal
	assert_eq(seen.size(), METALS.size(), "each has a picture of its own")
	assert_ne((autofree(Props.crate("tin", "copper")) as Node3D).get_child(0).get("mesh"), (autofree(Props.crate("tin")) as Node3D).get_child(0).get("mesh"), "a crate can wear another's sign")
	var rack: Node3D = autofree(Props.rack())
	_sound(rack)
	_has(rack, ["Slot0", "Slot1", "Slot2", "Slot3"])


func test_the_furnace_has_its_parts() -> void:
	var f: Node3D = autofree(Props.furnace())
	_sound(f, 1.3)   # the flue goes down into the ground
	_has(f, ["Mouth", "Melt", "Flame", "Seat", "Gauge", "Gauge/Needle", "Gauge/Band", "Valve", "Spout"])
	assert_lt(_tris(f), FURNACE_TRIS)
	var needle: Node3D = f.get_node("Gauge/Needle")
	Props.set_gauge(f, 0.0, 0.4, 0.6)
	var low: Vector3 = needle.basis * Vector3.UP
	Props.set_gauge(f, 1.0, 0.4, 0.6)
	var high: Vector3 = needle.basis * Vector3.UP
	assert_true(low.x < 0.0 and high.x > 0.0, "it swings from left to right")
	Props.set_gauge(f, 0.5, 0.4, 0.6)
	assert_almost_eq((needle.basis * Vector3.UP).y, 1.0, 0.001)
	assert_eq(_heat(f, "Melt"), 0.0)
	Props.set_heat(f, 0.7)
	assert_almost_eq(_heat(f, "Melt"), 0.7, 0.001)
	assert_gt((f.get_node("HotLight") as OmniLight3D).light_energy, 0.0)


static func _heat(root: Node3D, path: String) -> float:
	return float(((root.get_node(path) as MeshInstance3D).get_active_material(0) as ShaderMaterial).get_shader_parameter("heat"))


func test_the_ladle_stands_under_the_spout_and_over_every_gate() -> void:
	var l: Node3D = autofree(Props.ladle())
	_sound(l)
	_has(l, ["Bowl", "Bowl/Melt", "Bowl/Lip", "Seat"])
	_sound(autofree(Props.ladle_track()))
	var spout: Vector3 = Props.FURNACE_AT + (autofree(Props.furnace()) as Node3D).get_node("Spout").get("position")
	l.position = Vector3(Props.LADLE_X.x, 0, Props.LADLE_Z)
	assert_lt(Vector2(spout.x - l.position.x, spout.z - l.position.z).length(), 0.5, "the spout is over the bowl")
	assert_gt(spout.y, _box(l.get_node("Bowl")).end.y + Props.TRUNNION_Y - 0.05)
	Props.tilt(l, Props.TILT_MAX)
	var lip: Vector3 = _in(l, l.get_node("Bowl/Lip")).origin
	for kind: String in KINDS:
		var m: Node3D = autofree(Props.mould(kind))
		for i: int in (2 if kind == "two_gates" else 1):
			var gate: Vector3 = Props.MOULD_AT + (m.get_node("Gate%d" % i) as Node3D).position
			assert_almost_eq(gate.z, Props.LADLE_Z + lip.z, 0.25, kind + ": the lip is over the cup")
			assert_gt(lip.y, gate.y + 0.1, kind)
			assert_between(gate.x, Props.LADLE_X.x, Props.LADLE_X.y, kind)
	# The bath stays level and inside the bowl however far it is tipped.
	for a: float in [0.0, 0.3, 0.6, Props.TILT_MAX]:
		Props.tilt(l, a)
		var bath: Transform3D = _in(l, l.get_node("Bowl/Melt"))
		assert_almost_eq(bath.basis.y.normalized().y, 1.0, 0.001)
		var far: Vector3 = (l.get_node("Bowl/Melt") as Node3D).transform * Vector3(0, 0, -1)
		assert_between(far.y, -0.62, 0.4, "at %.1f" % a)


func test_every_mould_has_its_bed_lid_and_gates() -> void:
	for kind: String in KINDS:
		var m: Node3D = autofree(Props.mould(kind))
		_sound(m)
		_has(m, ["Turn", "Turn/Fill", "Lid", "Gate0"])
		assert_eq(m.get_node_or_null("Gate1") != null, kind == "two_gates", kind)
		assert_eq(m.get_node_or_null("Vent3") != null, kind == "cool", kind)
		var fill: MeshInstance3D = m.get_node("Turn/Fill")
		assert_almost_eq(fill.mesh.get_aabb().size.x * 0.5, float(Props.MOULD_R[kind]) + 0.12, 0.02, kind)
		Props.set_fill(m, 0.5)
		var half: float = fill.scale.y
		Props.set_fill(m, 1.0)
		assert_gt(fill.scale.y, half, "the metal rises")
		assert_true(fill.visible)
		Props.set_fill(m, 0.0)
		assert_false(fill.visible)
		Props.set_heat(m, 1.0)
		Props.set_quarters(m, Vector4(1, 0.5, 0.2, 0.1))
	assert_almost_eq(((autofree(Props.mould("ring", "cold")) as Node3D).get_node("Turn/Fill") as MeshInstance3D).mesh.get_aabb().size.x * 0.5, 2.42, 0.02, "a plain mould for ring 4")
	var v: Node3D = autofree(Props.vent())
	_sound(v)
	_has(v, ["Flap"])


func test_the_stream_runs_from_lip_to_cup() -> void:
	var s: Node3D = autofree(Props.stream())
	assert_false(s.visible)
	Props.set_stream(s, Vector3(1, 2, 0), Vector3(1, 0.7, 0.3), 0.5)
	assert_true(s.visible)
	assert_almost_eq((s.transform * Vector3(0, -1, 0)).distance_to(Vector3(1, 0.7, 0.3)), 0.0, 0.001)
	Props.set_stream(s, Vector3.ZERO, Vector3.ONE, 0.0)
	assert_false(s.visible)


func test_five_rings_fit_the_mast_and_pass_over_each_other() -> void:
	var mast: Node3D = autofree(Props.mast())
	_sound(mast)
	_has(mast, ["LampSeat", "Switch"])
	assert_almost_eq((mast.get_node("LampSeat") as Node3D).position.y, 15.0, 0.01)
	var last: float = 0.0
	var above: float = 15.0
	for i: int in 5:
		var ring: Node3D = autofree(Props.ring(Rings.RING_METALS[i], i + 1))
		assert_gt(_tris(ring), 0)
		assert_lt(_tris(ring), 16000, Rings.RING_METALS[i])
		var b: AABB = _box(ring)
		var r: float = b.size.x * 0.5
		assert_almost_eq(r, [1.5, 1.75, 2.0, 2.3, 2.8][i], 0.17, Rings.RING_METALS[i])
		assert_almost_eq(b.get_center().x, 0.0, 0.03)
		assert_lt(b.size.y, 0.6)
		assert_gt(Rings.RING_R[i] - Rings.HALF_W, last, "it passes over the one before")
		last = Rings.RING_R[i] + Rings.HALF_W
		var seat: Node3D = mast.get_node("Ring%d" % i)
		assert_lt(seat.position.y, above, "each hangs under the last")
		above = seat.position.y
		Props.light_ring(ring, 1.0, 0.5)
		assert_eq((ring.get_meta("metal") as ShaderMaterial).get_shader_parameter("lit"), 1.0)
	Props.set_switch(mast, 1.0)
	assert_almost_eq((mast.get_node("Switch") as Node3D).rotation.x, 0.0, 0.001)


func test_the_lamp_lights() -> void:
	var lamp: Node3D = autofree(Props.lamp())
	_sound(lamp)
	assert_true(lamp.get_node("Glass") is MeshInstance3D)
	var light: OmniLight3D = lamp.get_node("Light")
	assert_eq(light.light_energy, 0.0, "it is dark until the switch is thrown")
	Props.light_lamp(lamp, 1.0)
	assert_gt(light.light_energy, 0.0)


func test_covers_hide_the_machines_and_come_off() -> void:
	for kind: String in ["crane", "furnace", "mould"]:
		var c: Node3D = autofree(Props.cover(kind))
		_sound(c)
		Props.set_slip(c, 1.0)
		for n: Node in c.get_children():
			if n.name.begins_with("Ties"):
				assert_false((n as Node3D).visible, "the ropes are off")
	var tall: AABB = _box(autofree(Props.cover("furnace")))
	assert_gt(tall.end.y, Props.MOUTH_Y)
	assert_gt(_box(autofree(Props.cover("mould"))).size.x * 0.5, 1.5 + 0.44)
	_sound(autofree(Props.land_mark()))


func test_the_whole_yard_is_cheap_enough() -> void:
	var all: int = 0
	var costs: Dictionary = {}
	var parts: Array = [[Props.yard_slab, 1], [Props.clutter, 1], [Props.crane, 1], [Props.magnet, 1], [Props.rack, 4], [Props.furnace, 1],
		[Props.ladle, 1], [Props.ladle_track, 1], [Props.stream, 1], [Props.vent, 4], [Props.mast, 1], [Props.lamp, 1],
		[Props.mould.bind("turning"), 1], [Props.cover.bind("furnace"), 1], [Props.cover.bind("crane"), 1], [Props.cover.bind("mould"), 1]]
	for metal: String in METALS:
		parts.append([Props.crate.bind(metal), 1])
	for i: int in 5:
		parts.append([Props.ring.bind(Rings.RING_METALS[i], i + 1), 1])
	for p: Array in parts:
		var made: Node3D = autofree((p[0] as Callable).call())
		var n: int = _tris(made) * int(p[1])
		costs[made.name] = n
		all += n
	gut.p("the yard draws %d triangles: %s" % [all, costs])
	assert_lt(all, YARD_TRIS)
