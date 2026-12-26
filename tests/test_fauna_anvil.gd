extends GutTest
## Anvil's own animals (data/planets/anvil/fauna.json, fauna/planets/anvil_life.gd): where they come, that
## each finds the thing it lives by, and that nothing on legs ever stands on lava or hot metal.

const NEW: Array[String] = ["jackdaw", "lantern_moth", "works_bat", "slag_toad", "anvil_hare", "kestrel", "anvil_goat"]
const ON_FOOT: Array[String] = ["anvil_goat", "anvil_hare", "jackdaw", "slag_toad", "lizard", "pigeon"]
const DT: float = 0.05
const HOT_C: float = 0.25  # metres: how finely the lava itself is measured here

const CastProps := preload("res://planet/planets/anvil/cast_props.gd")


func _regs() -> Array[String]:
	return FaunaRules.planet_regions("anvil", 0)


func _ctx(level: int, area: float, more: Dictionary = {}) -> Dictionary:
	var c := {"hex": 5, "clean": true, "level": level, "near_level": level, "area": area}
	c.merge(more, true)
	return c


func _came(level: int, area: float, night: bool, more: Dictionary = {}) -> Array:
	return NEW.filter(func(id: String) -> bool: return FaunaRules.suits(FaunaRules.def(id), _ctx(level, area, more), _regs(), night))


func test_they_come_back_in_steps() -> void:
	var was: float = FaunaRules.planet_clean
	FaunaRules.planet_clean = 0.05
	assert_eq(_came(1, 0.3, false), ["jackdaw"], "just clean, by day")
	assert_eq(_came(1, 0.3, true), ["jackdaw", "lantern_moth"], "just clean, by night")
	assert_eq(_came(3, 0.45, true), ["jackdaw", "lantern_moth", "works_bat"], "grass, by night")
	assert_eq(_came(3, 0.65, false), ["jackdaw", "anvil_hare", "kestrel"], "grass, by day")
	assert_does_not_have(_came(5, 1.0, false), "anvil_goat", "the goats wait for the planet")
	FaunaRules.planet_clean = 0.3
	assert_has(_came(5, 1.0, false), "anvil_goat")
	assert_has(_came(2, 0.5, false, {"shore": true, "lake_shore": true}), "slag_toad")
	FaunaRules.planet_clean = was


func test_nowhere_else() -> void:
	for pid: String in ["verdance", "tidewell", "rime", "ochre"]:
		for id: String in NEW:
			assert_false(FaunaRules.in_region(FaunaRules.def(id), FaunaRules.planet_regions(pid, 0)), "%s on %s" % [id, pid])


# --- The lizard's markings ---------------------------------------------------------------------------

func test_the_lizard_wears_rust_and_slag() -> void:
	var id: String = FaunaRules.look_model("lizard", "anvil")
	assert_eq(id, "lizard_marked")
	assert_eq(FaunaRules.look_model("lizard", "ochre"), "", "on Ochre it keeps its sand colours")
	assert_true(FaunaModels.has(id))
	var m: Mesh = FaunaModels.mesh(id)
	assert_true(Fauna.is_rigged(m), "it moves like the plain one")
	var plain: AABB = FaunaModels.mesh("lizard").get_aabb()
	assert_lt((m.get_aabb().size - plain.size).length(), 0.03, "and is as big")
	var skin: Image = (load("res://art/models/fauna/lizard_marked_skin_col.png") as Texture2D).get_image()
	if skin.is_compressed():
		skin.decompress()
	var dark: int = 0
	var rust: int = 0
	var pale: int = 0
	var uvs: PackedVector2Array = m.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for uv: Vector2 in uvs:
		var c: Color = skin.get_pixelv(Vector2i((uv * Vector2(skin.get_size())).clamp(Vector2.ZERO, Vector2(skin.get_size()) - Vector2.ONE)))
		if c.v < 0.16:
			dark += 1
		elif c.r > 0.25 and c.g < 0.7 * c.r:
			rust += 1
		elif c.v > 0.42:
			pale += 1
	var all: float = uvs.size()
	assert_gt(dark / all, 0.1, "slag")
	assert_gt(rust / all, 0.02, "a rusty edge to each saddle")
	assert_gt(pale / all, 0.05, "a pale belly")
	assert_eq(_inside_out(m), 0, "no triangle shows its back")


## Triangles whose front looks into the body (the renderer leaves those out).
func _inside_out(m: Mesh) -> int:
	var arr: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out: int = 0
	for i: int in range(0, ix.size(), 3):
		var front: Vector3 = (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]])  # clockwise is the front
		if front.length() > 1e-9 and front.normalized().dot((n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]).normalized()) < -0.05:
			out += 1
	return out


func test_a_marked_lizard_is_drawn() -> void:
	var fa := _fauna()
	var a: Fauna.Animal = _animal(fa, "lizard", Vector3(12, 0, 12))
	a.wears = FaunaRules.look_model("lizard", "anvil")
	a.fresh = true
	fa._draw_all()
	assert_eq(int(fa._counts.get("lizard_marked", 0)), 1)
	assert_eq(int(fa._counts.get("lizard", 0)), 0)


# --- A small flat field of clean ground with one of Anvil's bases on it -----------------------------

class FakeWorld:
	extends Node
	var field: HexField
	var patch: Node3D
	var hub_index: int = 0


func _fauna() -> Fauna:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(4, 10.0, 5)
	f.water_ids = {}
	f.generate(types, Vector2i(0, 0))
	for pid: int in f.piece_count():
		if f.piece_alive[pid] == 1:
			f.remove_piece(pid)
	f.hex_clean.fill(1)
	var w := FakeWorld.new()
	w.field = f
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	fa._cfg = FaunaRules.cfg()
	fa._rng.seed = 1717
	fa._lumi_pos = Vector3(500, 0, 500)
	fa.age = 10.0
	return fa


func _site(fa: Fauna, id: String, stage: int) -> Node3D:
	var root := Node3D.new()
	fa.world.add_child(root)
	AnvilSites.build(root, id, stage, (stage - 1) / 4.0)
	return root


func _animal(fa: Fauna, sp: String, pos: Vector3, k: int = 0) -> Fauna.Animal:
	var d: Dictionary = FaunaRules.def(sp)
	var a := Fauna.Animal.new()
	a.sp = sp
	a.like = str(d.get("like", sp))
	a.kind = str(d["kind"])
	a.life = d.get("life", {})
	a.size = float(d.get("scale", 1.0))
	a.hex = fa.world.field.hex_at(pos)
	a.key = "%s|%d|%d" % [sp, a.hex, k]
	a.pos = pos
	a.home = pos
	a.target = pos
	a.fade = 1.0
	a.base = 1000.0
	a.act_t = fa._rng.randf_range(2.0, 9.0)
	a.t = fa._rng.randf_range(0.5, 3.0)
	a.state = Fauna.St.IDLE
	fa.animals.append(a)
	return a


## The game's own steps (Fauna._process), without its plan.
func _run(fa: Fauna, seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / DT):
		fa.age += DT
		for a: Fauna.Animal in fa.animals.duplicate():
			a.fade = minf(a.fade + DT * 1.6, 1.0)
			a.fresh = true
			fa._update(a, DT)
		if each.is_valid():
			each.call()


## Spawns one group of a species on the first hex that has room for it (null: nowhere).
func _come(fa: Fauna, sp: String, n: int) -> Fauna.Animal:
	for h: int in fa.world.field.hex_count():
		if fa._spawn("%s|%d" % [sp, h], {"sp": sp, "hex": h, "n": n}):
			return fa.animals.back()
	return null


# --- Lava and hot metal -----------------------------------------------------------------------------

func test_molten_slag_is_no_ground() -> void:
	var s := FaunaSpace.new()
	s.reach = 100.0
	var m := PlaneMesh.new()
	m.size = Vector2(6, 3)
	AnvilFauna.stamp_flat(s, m, Transform3D(Basis.IDENTITY, Vector3(10, 0.1, 0)))
	for p: Vector3 in [Vector3(10, 0, 0), Vector3(7.4, 0, 1.2), Vector3(12.6, 0, -1.2)]:
		assert_true(s.blocked(p, 0.2), "on it: %s" % p)
	assert_false(s.blocked(Vector3(10, 0, 5), 0.2), "beside it")
	var far := FaunaSpace.new()
	far.reach = 20.0
	AnvilFauna.stamp_flat(far, m, Transform3D(Basis.IDENTITY, Vector3(60, 0.1, 0)))
	assert_eq(far.cells.size(), 0, "one far from Lumi is left out")


## The ground every triangle of the molten things covers: Vector2i(cell of HOT_C) -> true.
func _hot_ground() -> Dictionary:
	var out: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group("anvil_hot"):
		var mi := n as MeshInstance3D
		var f: PackedVector3Array = mi.mesh.get_faces()
		for i: int in range(0, f.size() - 2, 3):
			var q := PackedVector2Array()
			for k: int in 3:
				var p: Vector3 = mi.global_transform * f[i + k]
				q.append(Vector2(p.x, p.z))
			var box: Rect2 = Rect2(q[0], Vector2.ZERO).expand(q[1]).expand(q[2])
			for x: int in range(floori(box.position.x / HOT_C), floori(box.end.x / HOT_C) + 1):
				for z: int in range(floori(box.position.y / HOT_C), floori(box.end.y / HOT_C) + 1):
					if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, z + 0.5) * HOT_C, q[0], q[1], q[2]):
						out[Vector2i(x, z)] = true
	return out


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / HOT_C), floori(p.z / HOT_C))


## A free place for sp within 2.5 m of the lava (INF: none).
func _beside(fa: Fauna, sp: String, hot: Array) -> Vector3:
	var d: Dictionary = FaunaRules.def(sp)
	for tries: int in 200:
		var c: Vector2i = hot[fa._rng.randi() % hot.size()]
		var p: Vector3 = Vector3(c.x + 0.5, 0, c.y + 0.5) * HOT_C + Vector3.FORWARD.rotated(Vector3.UP, fa._rng.randf() * TAU) * fa._rng.randf_range(0.6, 2.5)
		if FaunaRules.spot_ok(fa.world.field, p, 0.35) and fa.spot_free(p, sp, str(d["kind"]), null, float(d.get("scale", 1.0))):
			return p
	return Vector3.INF


## Four of each kind live right beside a base's lava for 45 seconds, the last ten of them at night, while
## Lumi runs at one after the other. How often did one stand on the lava? {"on": {species: times}, "n", "hot"}
func _beside_the_lava(site: String, stage: int, guarded: bool = true) -> Dictionary:
	var fa := _fauna()
	_site(fa, site, stage)
	var hot: Dictionary = _hot_ground()
	if hot.is_empty():
		return {"on": {}, "n": 0, "hot": 0}
	fa._ensure_space()
	var cells: Array = hot.keys()
	for sp: String in ON_FOOT:
		for k: int in 4:
			var p: Vector3 = _beside(fa, sp, cells)
			if p != Vector3.INF:
				_animal(fa, sp, p, k)
	if not guarded:
		for n: Node in get_tree().get_nodes_in_group("anvil_hot"):
			n.remove_from_group("anvil_hot")
		fa._space_t = 0.0
		fa._ensure_space()
	var came: int = fa.animals.size()
	var on: Dictionary = {}
	fa._lumi_pos = Vector3(0, 0, 20)
	fa._lumi_speed = 4.5
	_run(fa, 45.0, func() -> void:
		fa._night = 1.0 if fa.age > 45.0 else 0.0
		if not fa.animals.is_empty():
			var to: Vector3 = fa.animals[int(fa.age / 2.5) % fa.animals.size()].pos
			fa._lumi_pos = fa._lumi_pos.move_toward(Vector3(to.x, 0, to.z), 4.5 * DT)
		for a: Fauna.Animal in fa.animals:
			if not a.state in [Fauna.St.FLY, Fauna.St.SOAR, Fauna.St.PERCH, Fauna.St.LEAVE] and hot.has(_cell(a.pos)):
				on[a.sp] = int(on.get(a.sp, 0)) + 1)
	return {"on": on, "n": came, "hot": hot.size()}


func test_nothing_on_legs_stands_on_the_lava() -> void:
	for one: Array in [["lava_forge", 1], ["slag_quarry", 1], ["blackglass_cut", 3]]:
		var r: Dictionary = _beside_the_lava(one[0], one[1])
		assert_gt(int(r["hot"]), 100, "%s has lava" % one[0])
		assert_gt(int(r["n"]), 18, "%s: animals right beside it" % one[0])
		assert_eq(r["on"], {}, "%s: nobody on the lava" % one[0])


## The hot ground is worked out from what the builders leave on their nodes (reading a mesh back from the
## graphics card stops the picture): it has to cover the slag as it is drawn.
func test_all_of_the_slag_is_kept_free() -> void:
	for one: Array in [["lava_forge", 1], ["slag_quarry", 1], ["blackglass_cut", 3]]:
		var fa := _fauna()
		var root: Node3D = _site(fa, one[0], one[1])
		for n: Node in get_tree().get_nodes_in_group("anvil_hot"):
			assert_true(n.has_meta("line") or n.has_meta("round"), "%s: %s says where it is" % [one[0], n.name])
		var space := FaunaSpace.new()
		AnvilFauna.add_hot(fa, space)
		var open: int = 0
		for c: Vector2i in _hot_ground():
			if not space.blocked(Vector3(c.x + 0.5, 0, c.y + 0.5) * HOT_C, 0.02):
				open += 1
		assert_eq(open, 0, "%s: pieces of %.2f m of open slag" % [one[0], HOT_C])
		root.free()


func test_without_the_rule_they_would() -> void:
	var r: Dictionary = _beside_the_lava("lava_forge", 1, false)
	assert_gt((r["on"] as Dictionary).size(), 0, "the check above does see an animal on lava: %s" % r)


func test_the_big_moulds_are_hot_metal() -> void:
	var fa := _fauna()
	var m: Node3D = CastProps.mould("turning")
	fa.world.add_child(m)
	m.position = Vector3(5, 0, 0)
	fa._ensure_space()
	var r: float = float(m.get_meta("r"))
	for k: int in 8:
		var p: Vector3 = Vector3(5, 0, 0) + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * r
		assert_true(fa.space.blocked(p, 0.1), "in the ring of metal at %d/8" % k)
	assert_false(fa.space.blocked(Vector3(5.0 + r + 2.0, 0, 0), 0.1), "beside the mould")


# --- Bats -------------------------------------------------------------------------------------------

func _colony(n: int) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = "works_bat"
	a.home = Vector3(0, 7, 0)
	a.target = Vector3(30, 38, 0)
	for i: int in n:
		a.members.append([Vector3.ZERO, i * 1.1])
	return a


func test_bats_leave_the_chimney_and_go_back() -> void:
	var a: Fauna.Animal = _colony(12)
	assert_eq(AnvilFauna.bat_at(a, 0, 0.0), Vector3.INF, "still inside")
	assert_lt(AnvilFauna.bat_at(a, 0, 0.1).distance_to(a.target), 2.0, "the first one comes out of the mouth")
	assert_eq(AnvilFauna.bat_at(a, 11, 1.0), Vector3.INF, "they come one by one")
	a.set_meta("went", 100.0)  # (a.base is 0: the colony's clock is Fauna's)
	for i: int in 12:
		var last: Vector3 = AnvilFauna.bat_at(a, i, 60.0)
		for k: int in 1200:
			var t: float = 60.0 + k * 0.05
			var p: Vector3 = AnvilFauna.bat_at(a, i, t)
			if p == Vector3.INF:
				assert_gt(t, 100.0 + AnvilFauna._way_s(a), "bat %d is home, not gone" % i)
				assert_lt(last.distance_to(a.target), 2.0, "bat %d went in at the mouth" % i)
				break
			if t < 100.0 and (p.distance_to(a.home) >= 11.0 or p.y <= 3.0):
				fail_test("bat %d leaves its air: %s" % [i, p])
			if p.distance_to(last) >= 1.2:
				fail_test("bat %d jumps %.1f m at %.1f s" % [i, p.distance_to(last), t])
			last = p
	assert_eq(AnvilFauna.bat_at(a, 11, 118.0), Vector3.INF, "all back inside")


func test_a_colony_comes_out_of_a_chimney_of_the_base() -> void:
	var fa := _fauna()
	_site(fa, "foundry_yard", 3)
	fa._night = 0.9  # dusk
	fa._lumi_pos = Vector3(0, 0, 10)
	var a: Fauna.Animal = _come(fa, "works_bat", 12)
	assert_not_null(a, "there is air to hunt in")
	if a == null:
		return
	assert_gt(a.target.y, 5.0, "they sleep in a chimney")
	assert_almost_eq(a.target.distance_to(AnvilFauna.chimneys(fa, a.home, 75.0)[0]), 0.0, 0.01, "the nearest one")
	_run(fa, 0.5)
	fa._draw_all()
	assert_eq(int(fa._counts.get("works_bat", 0)), 0, "still inside")
	_run(fa, 10.0)
	fa._draw_all()
	assert_eq(int(fa._counts.get("works_bat", 0)), 12, "all twelve are about")
	fa._leave(a)
	_run(fa, 3.0)
	assert_has(fa.animals, a, "on their way home")
	_run(fa, 25.0)
	assert_does_not_have(fa.animals, a, "home")


# --- Moths ------------------------------------------------------------------------------------------

func test_moths_come_to_a_lit_lamp_and_can_be_seen() -> void:
	var fa := _fauna()
	fa._night = 1.0
	fa._lumi_pos = Vector3(0, 0, 10)
	var ruin: Node3D = _site(fa, "foundry_yard", 1)
	assert_null(_come(fa, "lantern_moth", 8), "no lamp is lit at a ruined base")
	ruin.free()
	fa._space_t = 0.0
	_site(fa, "foundry_yard", 3)
	var a: Fauna.Animal = _come(fa, "lantern_moth", 8)
	assert_not_null(a, "a repaired base has a lamp for them")
	if a == null:
		return
	var lamps: Array = get_tree().get_nodes_in_group("anvil_lamps").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(a.home) < 0.05)
	assert_eq(lamps.size(), 1, "round a lamp that is really there")
	var low: Array = [INF]
	_run(fa, 40.0, func() -> void:
		for i: int in a.members.size():
			var p: Vector3 = AnvilFauna.moth_at(a, i, fa.age)
			low[0] = minf(low[0], p.y)
			if p.distance_to(a.home) > 3.0 or p.y < 1.0:
				fail_test("moth %d is at %s, its lamp at %s" % [i, p, a.home]))
	assert_lt(float(low[0]), a.home.y - 0.8, "now and then one swings down through the light")
	fa._draw_all()
	assert_eq(int(fa._counts.get("lantern_moth", 0)), 8, "all eight are drawn")
	assert_gt(FaunaModels.mesh("lantern_moth").get_aabb().size.x * a.size * a.fade, 0.15, "and wide enough to see")
	fa._leave(a)
	_run(fa, 3.0)
	assert_does_not_have(fa.animals, a, "gone by morning")


# --- Kestrels and jackdaws --------------------------------------------------------------------------

func test_a_kestrel_hangs_in_the_air() -> void:
	var fa := _fauna()
	_site(fa, "foundry_yard", 3)
	fa._lumi_pos = Vector3(0, 0, 10)
	var a: Fauna.Animal = _come(fa, "kestrel", 2)
	assert_not_null(a)
	if a == null:
		return
	var seen: Dictionary = {}
	var still: Array = [0.0]
	var last: Array = [a.pos]
	_run(fa, 120.0, func() -> void:
		seen[a.act] = true
		if a.act == "hover" and a.pos.distance_to(last[0]) < 0.03:
			still[0] += DT
		last[0] = a.pos
		if not a.perch and a.pos.y < 2.5:
			fail_test("%s at %.1f m up" % [a.act, a.pos.y]))
	assert_has(seen, "hover")
	assert_has(seen, "glide")
	assert_gt(float(still[0]), 10.0, "in one spot")
	assert_has(fa.animals, a)


func test_the_jackdaws_tumble_and_come_down_again() -> void:
	var fa := _fauna()
	var flock: Array = []
	for k: int in 4:
		flock.append(_animal(fa, "jackdaw", Vector3(14 + k, 0, 14), k))
	var first: Fauna.Animal = flock[0]
	first.base = 0.0
	_run(fa, 2.0)
	for a: Fauna.Animal in flock:
		assert_eq(a.act, "tumble")
	_run(fa, 3.0)
	for a: Fauna.Animal in flock:
		assert_gt(a.pos.y, 3.0, "up in the air")
	_run(fa, 30.0)
	for a: Fauna.Animal in flock:
		assert_ne(a.act, "tumble")
		assert_false(a.state in [Fauna.St.FLY, Fauna.St.SOAR], "down again: %s" % Fauna.St.keys()[a.state])
		assert_eq(a.pitch, 0.0, "and the right way up")


func test_a_kestrel_whose_post_is_gone_stays_in_the_air() -> void:
	var fa := _fauna()
	fa._lumi_pos = Vector3(0, 0, 10)
	var a: Fauna.Animal = _come(fa, "kestrel", 2)
	assert_not_null(a)
	if a == null:
		return
	fa._ensure_space()
	var post := Vector3(a.home.x, 6.0, a.home.z)
	a.act = "perch"
	a.act_t = 99.0
	a.perch = true
	a.state = Fauna.St.PERCH
	a.pos = post
	a.target = post
	var old := FaunaSpace.new()
	old.perches.append(post)
	fa._leave_lost_perches(old)  # the street was repaired
	_run(fa, 25.0, func() -> void:
		if a.pos.y < 2.5 and not a.perch:
			fail_test("%s at %.1f m up" % [a.act, a.pos.y]))
	assert_true(a.act in ["glide", "hover", "perch"], "it hunts on: %s" % a.act)


func test_jackdaws_sleep_up_high() -> void:
	var fa := _fauna()
	_site(fa, "foundry_yard", 3)
	fa._ensure_space()
	for h: int in fa.world.field.hex_count():  # a girder over every bit of ground
		for k: int in 3:
			fa.space.perches.append(fa._hex_c(h) + Vector3(k - 1, 5.0, 0))
	fa._night = 1.0
	var a: Fauna.Animal = _come(fa, "jackdaw", 4)
	assert_not_null(a, "they are there at night too")
	if a == null:
		return
	assert_true(a.perch, "up on a perch")
	assert_gt(a.pos.y, 2.0)
	assert_eq(a.act, "sleep")
	_run(fa, 5.0)
	assert_eq(a.act, "sleep", "and stay there")
	fa._night = 0.0
	_run(fa, 40.0)
	assert_ne(a.act, "sleep", "up in the morning")


# --- Room to sleep ----------------------------------------------------------------------------------

## How near two lying animals come, less what their bodies take up (metres; below 0: one lies in the other).
func _between(a: Fauna.Animal, b: Fauna.Animal, half: float, wide: float) -> float:
	var ends: Array = []
	for o: Fauna.Animal in [a, b]:
		var nose := Vector2(-sin(o.yaw), -cos(o.yaw)) * (half - wide) * o.size
		ends.append(Vector2(o.pos.x, o.pos.z) + nose)
		ends.append(Vector2(o.pos.x, o.pos.z) - nose)
	var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(ends[0], ends[1], ends[2], ends[3])
	return near[0].distance_to(near[1]) - wide * (a.size + b.size)


func test_sleeping_animals_have_room_between_them() -> void:
	# [species, how many, night, half its length, half its width] as built (art/models/fauna)
	for one: Array in [["anvil_goat", 5, 1.0, 0.53, 0.16], ["anvil_hare", 6, 0.0, 0.25, 0.1]]:
		var fa := _fauna()
		fa._night = one[2]
		var h: int = fa.world.field.hex_at(Vector3(14, 0, 14))
		for k: int in int(one[1]):
			assert_true(fa._spawn("%s|%d|%d" % [one[0], h, k], {"sp": one[0], "hex": h, "n": one[1]}), "%s %d" % [one[0], k])
		_run(fa, 90.0)
		for a: Fauna.Animal in fa.animals:
			assert_eq(a.act, "sleep", a.key)
			for b: Fauna.Animal in fa.animals:
				if a.key < b.key:
					assert_gt(_between(a, b, one[3], one[4]), 0.02, "room between %s and %s" % [a.key, b.key])
		fa.world.free()


# --- Goats ------------------------------------------------------------------------------------------

func test_goats_live_on_the_slag_terraces() -> void:
	var fa := _fauna()
	_site(fa, "slag_quarry", 5)
	var tip := get_tree().get_first_node_in_group("anvil_terraces") as MeshInstance3D
	tip.create_trimesh_collision()  # (in the game the base's colliders are made as it is built)
	await get_tree().physics_frame
	await get_tree().physics_frame
	fa._lumi_pos = Vector3(0, 0, 4)
	var at: Dictionary = AnvilFauna.tip_map(fa, tip)["at"]
	assert_gt(at.size(), 40, "places to stand along the benches")
	var h: int = fa.world.field.hex_at(Vector3(20, 0, 10))
	for k: int in 4:
		assert_true(fa._spawn("anvil_goat|%d|%d" % [h, k], {"sp": "anvil_goat", "hex": h, "n": 4}), "goat %d" % k)
	if fa.animals.is_empty():
		return
	var high: Array = fa.animals.filter(func(a: Fauna.Animal) -> bool: return a.has_meta("tip"))
	assert_eq(high.size(), fa.animals.size(), "the whole herd is up there")
	assert_lt(fa.animals.back().size, fa.animals[0].size * 0.8, "the last ones are kids")
	var places: Array = at.values()
	var on: Dictionary = {}
	var tick: Array = [0]
	_run(fa, 150.0, func() -> void:
		tick[0] += 1
		if tick[0] % 10 != 0:
			return
		for a: Fauna.Animal in fa.animals:
			var c: Vector2i = a.get_meta("tip")["cell"]
			var benches: Dictionary = on.get_or_add(a.key, {})
			benches[c.x] = true
			if a.state == Fauna.St.FLEE:
				continue  # in the middle of a jump
			var here: Vector3 = tip.global_transform.affine_inverse() * a.pos
			if not places.any(func(p: Vector3) -> bool: return p.distance_to(here) < 0.7):
				fail_test("%s stands beside the bench at %s" % [a.key, here]))
	assert_true(on.values().any(func(been: Dictionary) -> bool: return been.size() > 1), "one jumped to another bench")
	fa._night = 1.0
	_run(fa, 80.0)
	for a: Fauna.Animal in fa.animals:
		assert_eq(a.act, "sleep", "they lie down for the night")
	for a: Fauna.Animal in fa.animals.duplicate():
		fa._leave(a)
	_run(fa, 3.0)
	assert_eq(fa.animals.size(), 0, "and leave without a walk through the air")


func test_a_slag_tip_calls_its_own_herd() -> void:
	var fa := _fauna()
	_site(fa, "slag_quarry", 5)
	var tip := get_tree().get_first_node_in_group("anvil_terraces") as MeshInstance3D
	fa.regs = ["foundry"]
	fa._lumi_pos = Vector3(0, 0, 4)
	FaunaRules.planet_clean = 1.0
	# As at Slagback: near Lumi there is only yard, with good land beside it.
	var yard: Array = [{"hex": 1, "water": false, "hub": true, "level": -1, "near_level": 5, "area": 1.0}]
	var bare: Array = [{"hex": 1, "water": false, "hub": true, "level": -1, "near_level": 2, "area": 0.3}]
	var plan: Array = [{"sp": "jackdaw", "hex": 1, "n": 4}, {"sp": "anvil_goat", "hex": 2, "n": 3}]
	assert_eq(AnvilFauna.with_tip_herd(fa, plan, bare), plan, "not before the land is good")
	var got: Array = AnvilFauna.with_tip_herd(fa, plan, yard).filter(func(e: Dictionary) -> bool: return e["sp"] == "anvil_goat")
	assert_eq(got.size(), 1, "one herd")
	assert_true(got[0].has("tip"))
	FaunaRules.planet_clean = 0.1
	assert_eq(AnvilFauna.with_tip_herd(fa, plan, yard), plan, "nor before a fifth of the planet is clean")
	FaunaRules.planet_clean = 1.0
	assert_false(fa._spawn("anvil_goat|1|0", got[0]), "and never down in the yard: these terraces can't be stood on yet")
	assert_eq(fa.animals.size(), 0)
	tip.create_trimesh_collision()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(fa._spawn("anvil_goat|1|0", got[0]))
	assert_true(fa.animals[0].has_meta("tip"), "up on a bench")


func test_chimneys_are_marked() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	AnvilSites.build(root, "foundry_yard", 5, 1.0)
	var lips: int = 0
	for n: Node in get_tree().get_nodes_in_group("anvil_chimneys"):
		for p: Vector3 in n.get_meta("lips"):
			lips += 1
			assert_gt(p.y, 5.0, "a chimney's mouth is high up")
	assert_gt(lips, 0, "the home base's stacks")
	assert_gt(get_tree().get_nodes_in_group("anvil_lamps").size(), 0, "a repaired base has lamps")
