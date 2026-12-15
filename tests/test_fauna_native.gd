extends GutTest
## [wildlife] Verdance's own animals and the sea (fauna/fauna_sea.gd, fauna/fauna_rules.gd,
## fauna/fauna.gd): the sea / lake flood fill on a small fake field, who suits which cell (sea vs
## lake, open sea, a coast hub's sea shore, hex levels), the plan's caps, and a few behaviours.

class FakeWorld:
	extends Node3D
	var field: HexField
	var hub_index: int = 0


## A fake field: a W x H grid, 4 neighbours a cell. Water: the sea west of x = 12 (12 x 30 cells)
## and a 3 x 3 lake at x 20..22, y 5..7; land elsewhere.
const W: int = 30
const H: int = 30


func _cell(x: int, y: int) -> int:
	return y * W + x


func _water(c: int) -> bool:
	var x: int = c % W
	var y: int = c / W
	return x < 12 or (x >= 20 and x <= 22 and y >= 5 and y <= 7)


func _nbrs(c: int) -> PackedInt32Array:
	var x: int = c % W
	var y: int = c / W
	var out := PackedInt32Array()
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and nx < W and ny >= 0 and ny < H:
			out.append(_cell(nx, ny))
	return out


func _sea() -> FaunaSea:
	var s := FaunaSea.new()
	s.limit = 100  # the fake sea has 360 cells, the lake 9
	return s


func _ctx(level: int, extra: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"hex": 7, "level": level, "hub": false, "water": false, "shore": false, "clean": level >= 1,
		"removed": 1.0 if level >= 1 else 0.3, "locked": false, "edge": false, "near_level": level}
	c.merge(extra, true)
	return c


func _sea_ctx(extra: Dictionary = {}) -> Dictionary:
	return _ctx(-1, {"water": true, "sea": true, "clean": false, "sea_clean": true, "sea_far": false, "near_level": 1}.merged(extra, true))


func test_flood_fill_tells_the_sea_from_a_lake() -> void:
	var s := _sea()
	var wf: Callable = _water
	var nf: Callable = _nbrs
	assert_true(s.is_sea(_cell(11, 15), wf, nf), "the big body is the sea")
	assert_eq(s.fills, 1)
	assert_true(s.is_sea(_cell(11, 15), wf, nf), "asked again")
	assert_eq(s.fills, 1, "cached: no second fill")
	assert_false(s.is_sea(_cell(21, 6), wf, nf), "the 3 x 3 lake")
	assert_false(s.is_sea(_cell(22, 7), wf, nf), "every cell of the lake")
	assert_eq(s.fills, 2, "the lake was filled once, whole")
	assert_false(s.is_sea(_cell(15, 15), wf, nf), "land is no sea")
	assert_true(s.is_sea(_cell(0, 29), wf, nf), "a far corner of the sea")
	var before: int = s.filled
	assert_true(s.is_sea(_cell(5, 14), wf, nf))
	assert_lt(s.filled - before, 100, "joins water already known to be sea instead of filling it again")
	# A hub region with only the lake and land is no coast; one sea cell makes it one.
	var lake_region := PackedInt32Array([_cell(21, 6), _cell(15, 15), _cell(25, 25)])
	assert_false(s.any_sea(lake_region, wf, nf))
	lake_region.append(_cell(3, 3))
	assert_true(s.any_sea(lake_region, wf, nf))
	# The threshold: a body smaller than SEA_CELLS is a lake.
	var big := FaunaSea.new()
	big.limit = 400
	assert_false(big.is_sea(_cell(11, 15), wf, nf), "360 cells under a limit of 400: a lake")


func test_rings_to_land_and_the_shore() -> void:
	var s := _sea()
	var wf: Callable = _water
	var nf: Callable = _nbrs
	assert_eq(s.land_rings(_cell(11, 15), wf, nf), 1, "next to the shore")
	assert_eq(s.land_rings(_cell(10, 15), wf, nf), 2)
	assert_eq(s.land_rings(_cell(9, 15), wf, nf), 3)
	assert_eq(s.land_rings(_cell(4, 15), wf, nf), FaunaSea.SHORE_RINGS + 1, "nothing that close")
	assert_true(s.land_rings(_cell(10, 15), wf, nf) >= FaunaSea.FAR_RINGS, "two rings out is open sea")
	var none: Callable = func(_c: int) -> bool: return false
	var all: Callable = func(_c: int) -> bool: return true
	var north_half: Callable = func(c: int) -> bool: return c / W < 15
	assert_false(s.shore_clean(_cell(11, 15), wf, nf, none), "a junk shore")
	assert_true(s.shore_clean(_cell(11, 15), wf, nf, all), "a clean shore")
	assert_false(s.shore_clean(_cell(11, 15), wf, nf, north_half), "under half of it clean")
	assert_false(s.shore_clean(_cell(4, 15), wf, nf, all), "far out only the cell's own junk counts")
	for c: int in s.shore(_cell(10, 15), wf, nf):
		assert_false(_water(c), "the shore list is land")


func test_field_keeps_its_labeller() -> void:
	var f := HexField.new(1, 10.0, 3)
	assert_eq(FaunaSea.of(f), FaunaSea.of(f), "one per field")
	assert_ne(FaunaSea.of(f), FaunaSea.of(HexField.new(1, 10.0, 3)))


func test_sea_species_want_the_sea() -> void:
	var coast: Array = ["city", "coast"]
	var drift: Dictionary = FaunaRules.def("driftbell")
	var longback: Dictionary = FaunaRules.def("longback")
	var lake: Dictionary = _ctx(-1, {"water": true, "clean": true, "near_level": 2})
	assert_false(FaunaRules.suits(drift, lake, coast, false), "no driftbells in a lake")
	assert_true(FaunaRules.suits(drift, _sea_ctx(), coast, false), "driftbells in the sea off a clean shore")
	assert_false(FaunaRules.suits(drift, _sea_ctx(), ["city"], false), "only in a coast hub")
	assert_false(FaunaRules.suits(drift, _sea_ctx({"sea_clean": false}), coast, false), "not off a junk shore")
	assert_true(FaunaRules.suits(drift, _sea_ctx({"sea_clean": false, "clean": true}), coast, false), "nor where the floating junk is gone")
	assert_true(FaunaRules.suits(drift, _sea_ctx(), coast, true), "day and night")
	assert_false(FaunaRules.suits(drift, _ctx(3, {"sea_shore": true, "shore": true}), coast, false), "not on land")
	assert_false(FaunaRules.suits(longback, _sea_ctx(), coast, false), "the longback keeps to the open sea")
	assert_true(FaunaRules.suits(longback, _sea_ctx({"sea_far": true}), coast, false))
	assert_false(FaunaRules.suits(longback, _sea_ctx({"sea_far": true, "sea_clean": false}), coast, false))
	assert_true(FaunaRules.suits(longback, _sea_ctx({"sea_far": true}), coast, true))
	# The lake's animals keep to lakes.
	assert_true(FaunaRules.suits(FaunaRules.def("fish"), lake, coast, false))
	assert_false(FaunaRules.suits(FaunaRules.def("fish"), _sea_ctx({"clean": true}), coast, false), "lake fish stay out of the sea")
	assert_false(FaunaRules.suits(FaunaRules.def("duck"), _sea_ctx({"clean": true}), coast, false))


func test_land_natives_and_their_levels() -> void:
	var regs: Array = ["city"]
	var glass: Dictionary = FaunaRules.def("glasswing")
	assert_eq(str(glass.get("kind")), "soarer")
	assert_false(FaunaRules.suits(glass, _ctx(3), regs, false))
	assert_true(FaunaRules.suits(glass, _ctx(4), regs, false), "glasswings over Sustained ground")
	assert_true(FaunaRules.suits(glass, _ctx(5), ["wild"], false))
	assert_false(FaunaRules.suits(glass, _ctx(5), regs, true), "not at night")
	var moss: Dictionary = FaunaRules.def("mossback")
	assert_false(FaunaRules.suits(moss, _ctx(2), regs, false))
	assert_true(FaunaRules.suits(moss, _ctx(3), regs, false), "mossbacks from Growing")
	assert_true(FaunaRules.suits(moss, _ctx(5), regs, true))
	assert_false(FaunaRules.suits(moss, _ctx(0), regs, false), "never on junk")
	var skip: Dictionary = FaunaRules.def("skipper")
	assert_eq(str(skip.get("kind")), "skitter")
	assert_false(FaunaRules.suits(skip, _ctx(1), regs, false), "skippers only on shores")
	assert_true(FaunaRules.suits(skip, _ctx(1, {"shore": true}), regs, false), "a lake shore")
	assert_true(FaunaRules.suits(skip, _ctx(1, {"shore": true, "sea_shore": true}), ["city", "coast"], false), "the sea shore")
	assert_false(FaunaRules.suits(skip, _ctx(0, {"shore": true}), regs, false), "not on a junk shore")
	assert_false(FaunaRules.suits(skip, _ctx(1, {"shore": true}), regs, true), "by day")
	assert_false(FaunaRules.suits(skip, _ctx(-1, {"water": true, "clean": true}), regs, false), "not in the water")


func test_gulls_and_seals_keep_to_the_sea_shore_on_a_coast() -> void:
	var coast: Array = ["city", "coast"]
	var seal: Dictionary = FaunaRules.def("seal")
	var gull: Dictionary = FaunaRules.def("gull")
	var lake_shore: Dictionary = _ctx(2, {"shore": true})
	var sea_shore: Dictionary = _ctx(2, {"shore": true, "sea_shore": true})
	assert_false(FaunaRules.suits(seal, lake_shore, coast, false), "no seals on a lake shore in a coast hub")
	assert_true(FaunaRules.suits(seal, sea_shore, coast, false), "seals on the sea's shore")
	assert_false(FaunaRules.suits(seal, sea_shore, ["city"], false), "seals need the coast (or the frozen port)")
	assert_false(FaunaRules.suits(gull, _ctx(2), coast, false), "gulls by the sea, not inland")
	var frog: Dictionary = FaunaRules.def("frog")
	assert_false(FaunaRules.suits(frog, _ctx(2, {"shore": true, "sea_shore": true, "lake_shore": false}), coast, false), "no frogs by the salt water")
	assert_true(FaunaRules.suits(frog, _ctx(2, {"shore": true, "sea_shore": false, "lake_shore": true}), coast, false), "frogs by a lake in a coast hub")
	assert_true(FaunaRules.suits(gull, sea_shore, coast, false))
	# Elsewhere as before: the frozen port's seals and gulls on any shore / land.
	var port: Array = FaunaRules.regions("frozen_port")
	assert_true(FaunaRules.suits(seal, _ctx(1, {"shore": true, "locked": true}), port, false))
	assert_true(FaunaRules.suits(gull, _ctx(1), port, false))


func test_coast_plan_caps() -> void:
	var ctxs: Array = []
	for h: int in 40:  # sea: the first 20 by the shore, the rest open sea
		ctxs.append(_sea_ctx({"hex": h, "sea_far": h >= 20}))
	for h: int in range(40, 100):  # land: Thriving, the first 20 on the sea shore
		ctxs.append(_ctx(5, {"hex": h, "shore": h < 60, "sea_shore": h < 60, "lake_shore": false, "edge": h % 3 == 0}))
	var regs: Array = ["city", "coast"]
	var a: Array = FaunaRules.plan(ctxs, regs, false, 77)
	assert_eq(JSON.stringify(a), JSON.stringify(FaunaRules.plan(ctxs, regs, false, 77)), "stable")
	var per: Dictionary = {}
	var groups: Dictionary = {}
	var total: int = 0
	for e: Dictionary in a:
		var sp: String = str(e["sp"])
		var h: int = int(e["hex"])
		per[sp] = int(per.get(sp, 0)) + int(e["n"])
		groups[sp] = int(groups.get(sp, 0)) + 1
		total += 1 if FaunaRules.is_group(str(FaunaRules.def(sp).get("kind", ""))) else int(e["n"])
		match sp:
			"driftbell":
				assert_lt(h, 40, "driftbells in the sea")
			"longback":
				assert_between(h, 20, 39, "the longback in the open sea")
			"seal", "gull", "skipper":
				assert_between(h, 40, 59, sp + " on the sea's shore")
			"glasswing":
				assert_eq(int(e["n"]), 2, "glasswings come as a pair")
			"fish", "duck", "turtle", "frog":
				assert_true(false, sp + " has no lake here")
	assert_lte(int(groups.get("driftbell", 0)), int(FaunaRules.def("driftbell")["cap"]), "driftbell groups capped")
	assert_lte(int(per.get("longback", 0)), 1, "one longback")
	assert_lte(int(per.get("glasswing", 0)), int(FaunaRules.def("glasswing")["cap"]))
	for sp: String in ["mossback", "skipper", "seal", "gull"]:
		assert_lte(int(per.get(sp, 0)), int(FaunaRules.def(sp)["cap"]), "cap for " + sp)
	assert_lte(total, int(FaunaRules.cfg().get("max_agents", 90)))
	for sp: String in ["driftbell", "mossback", "glasswing", "skipper"]:
		assert_true(per.has(sp), sp + " planned")
	# Dense: every open-sea cell would do; the longback stays one.
	var lots: Array = []
	for h: int in 200:
		lots.append(_sea_ctx({"hex": h, "sea_far": true}))
	var many: int = 0
	for e: Dictionary in FaunaRules.plan(lots, regs, false, 5):
		if e["sp"] == "longback":
			many += int(e["n"])
	assert_eq(many, 1, "one longback however much sea")
	# No coast, no sea life.
	for e: Dictionary in FaunaRules.plan(ctxs, ["city"], false, 77):
		assert_false(str(e["sp"]) in ["driftbell", "longback", "seal", "gull"], str(e["sp"]) + " needs the coast")


func _fauna() -> Fauna:
	var w := FakeWorld.new()
	w.field = HexField.new(1, 10.0, 3)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	return fa


func _animal(sp: String, kind: String, key: String) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = sp
	a.kind = kind
	a.key = key
	a.hex = -1
	return a


func test_mossback_tucks_in_instead_of_running() -> void:
	var fa := _fauna()
	var m := _animal("mossback", "quad", "mossback|0|0")
	m.pos = Vector3(2, 0, 0)
	m.home = m.pos
	m.target = m.pos
	m.state = Fauna.St.GRAZE
	m.t = 5.0
	fa.animals.append(m)
	var tick: Callable = func(dt: float) -> void:
		m.t -= dt
		m.sound_t -= dt
		fa._update_mossback(m, dt)
	fa._lumi_pos = Vector3(3.5, 0, 0)
	tick.call(0.1)
	assert_eq(m.state, Fauna.St.TUCK, "Lumi 1.5 m away: in the shell")
	assert_eq(fa._model_for(m), "mossback_tuck")
	for k: int in 30:
		tick.call(0.1)
	assert_eq(m.state, Fauna.St.TUCK, "stays in while he is there")
	assert_eq(m.pos, Vector3(2, 0, 0), "and doesn't run")
	fa._lumi_pos = Vector3(40, 0, 0)
	for k: int in 20:
		tick.call(0.1)
	assert_eq(m.state, Fauna.St.TUCK, "still in, two seconds after he has gone")
	for k: int in 60:
		tick.call(0.1)
	assert_ne(m.state, Fauna.St.TUCK, "out again a few seconds later")
	assert_eq(fa._model_for(m), "mossback")


func test_glasswings_circle_as_a_pair() -> void:
	var fa := _fauna()
	var a := _animal("glasswing", "soarer", "glasswing|-1|0")
	var b := _animal("glasswing", "soarer", "glasswing|-1|1")
	fa._glasswing_pair(a)
	fa._glasswing_pair(b)
	assert_almost_eq(a.target.z, b.target.z, 0.0001, "the same turn")
	assert_eq(a.base, b.base, "the same circle")
	for t: float in [5.0, 40.0, 130.0]:
		fa.age = t
		var pa: Vector3 = a.pos
		fa._update_glide(a, 0.1)
		fa._update_glide(b, 0.1)
		assert_lt(a.pos.distance_to(b.pos), 9.0, "together at %d s" % int(t))
		assert_between(a.pos.y, 16.0, 32.0, "high up")
		assert_lt(absf(angle_difference(a.yaw, b.yaw)), 0.5, "the same way round")
		fa.age = t + 1.0
		pa = a.pos
		fa._update_glide(a, 1.0)
		assert_lt(a.pos.distance_to(pa), 1.6, "very slow")
	assert_eq(fa._model_for(a), "glasswing_fly")


## An actual tangent frame, one earned block and no load of the play scene.
## The site starts dirty, including the strips it shares with its neighbours.
func _street() -> Fauna:
	var grid := SphereGrid.for_freq(16)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	var w: FakeWorld = add_child_autofree(FakeWorld.new())
	var frame := HubFrame.new()
	w.add_child(frame)
	frame.set_process(false)
	frame.hub = 0
	frame.transform = terrain.reserve_site(0, 100.0)["transform"]
	frame.so = autofree(SliceOrbit.new())
	frame.so.globe = autofree(OrbitPlanet.new())
	var sm: SiteManager = autofree(SiteManager.new())
	frame.so.globe.site_manager = sm
	var prefab := SitePrefab.new()
	frame.add_child(prefab)
	sm.prefabs.append(prefab)
	prefab.content = Node3D.new()
	prefab.add_child(prefab.content)
	var site := VerdanceSite.new()
	site.town_r = 100.0
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	prefab.content.add_child(site)
	var life := TownLife.attach(site, grid, cells, 0)
	for i: int in 3:
		life._process(1.0)
	life.set_process(false)
	w.field = SphereField.new(grid, terrain, cells)
	var fa := Fauna.new()
	frame.add_child(fa)
	fa.set_process(false)
	fa.world = w
	fa.frame_cells = grid.cells_around(0, 6)
	fa._globe = true
	fa._cfg = FaunaRules.cfg()
	fa.regs = FaunaRules.regions("")
	fa._lumi_pos = Vector3(-31, 0, 0)
	assert_eq(fa._family_homes().size(), 0, "no free family on junk")
	assert_same(fa._town, life, "found the frame's own streamed town")
	return fa


func _place_families(fa: Fauna) -> void:
	fa._rp_contexts()
	fa._rp_make_plan()
	fa._rp_apply()
	# Only bring the two native models into this fixture.
	for key: String in fa._rp_keys:
		if key.begins_with("family|"):
			fa._spawn(key, fa._desired[key])


func test_the_last_cell_brings_a_resident_pair_back_even_before_planting() -> void:
	var fa := _street()
	var life := fa._town
	var field: SphereField = fa.world.field
	var owned: Array[int] = []
	for h: int in life._cells_of[Vector2i.LEFT]:
		if life._owner[h] == Vector2i.LEFT:
			owned.append(h)
	assert_gt(owned.size(), 1)
	for h: int in owned.slice(1):
		life.cells.set_junk(h, 0.0)
	life.evaluate()
	assert_eq(fa._family_homes().size(), 0, "one real job remains")
	fa._plan_t = 2.5
	life.cells.set_junk(owned[0], 0.0)
	life.evaluate()
	assert_lte(fa._plan_t, 0.25, "a nearby repair requests an early plan")
	fa.world.field = SphereField.new(field.grid, field.terrain, life.cells)
	_place_families(fa)
	assert_eq(fa.animals.size(), 2)
	if fa.animals.size() != 2:
		return
	var adult := fa.animals[0]
	var young := fa.animals[1]
	assert_eq(adult.state, Fauna.St.WALK)
	assert_gt(young.t, adult.t, "the smaller one follows")
	assert_lt(young.size, adult.size)
	assert_between(young.home.distance_to(adult.home), 0.75, 2.0)
	assert_lt(adult.home.distance_to(fa._lumi_pos), 8.0)
	for a in fa.animals:
		assert_eq(a.sp, "mossback")
		assert_eq(a.block, Vector2i.LEFT)
		assert_true(a.hex in owned)
		assert_true(fa._family_ground(a, a.pos))
		assert_true(fa._family_ground(a, a.home))
	for step: int in 300:
		for a in fa.animals:
			fa._update(a, 0.1)
	assert_true(fa._family_ground(adult, adult.pos))
	assert_true(fa._family_ground(young, young.pos))
	_place_families(fa)
	assert_same(fa.animals[0], adult, "resting in place across replans")
	assert_eq(fa.animals.size(), 2)
	var saved := life.cells.to_dict()
	var cells := SphereCells.new(field.grid.cell_count())
	assert_true(cells.apply_dict(saved))
	var site := life.site
	fa.animals.clear()
	var resumed := TownLife.attach(site, field.grid, cells, 0)
	for i: int in 3:
		resumed._process(1.0)
	fa.world.field = SphereField.new(field.grid, field.terrain, cells)
	_place_families(fa)
	assert_eq(fa.animals.size(), 2)
	for a in fa.animals:
		assert_eq(a.state, Fauna.St.IDLE if a.key == adult.key else Fauna.St.GRAZE, "Continue does not replay the arrival")
		assert_eq(a.coat, adult.coat if a.key == adult.key else young.coat)
	assert_true(fa._toast_q.is_empty())


func test_repaired_homes_respect_the_shore_props_and_both_animal_caps() -> void:
	var fa := _street()
	var life := fa._town
	var field: SphereField = fa.world.field
	for h: int in fa.frame_cells:
		life.cells.set_junk(h, 0.0)
	life.evaluate()
	fa.world.field = SphereField.new(field.grid, field.terrain, life.cells)
	fa._lumi_pos = Vector3(-18, 0, 18)
	var homes := fa._family_homes()
	assert_eq(homes.size(), 2, "only two nearby homes even at a four-way corner")
	var mature: Array = []
	for h: int in fa.frame_cells:
		mature.append(_ctx(5, {"hex": h, "edge": true}))
	var n := 0
	var moss := 0
	for e: Dictionary in FaunaRules.plan(mature, fa.regs, false, 7, {}, 0.0, homes):
		n += 1 if FaunaRules.is_group(FaunaRules.def(e.sp).kind) else e.n
		if e.sp == "mossback":
			moss += int(e.n)
	assert_between(moss, 4, int(FaunaRules.def("mossback").cap))
	assert_lte(n, int(FaunaRules.cfg().max_agents))
	fa._ensure_space()
	fa.space.add_disc(Vector2(-18, 18), 35.0)
	_place_families(fa)
	assert_true(fa.animals.is_empty(), "a blocked street is never a fallback")
	var m := _animal("mossback", "quad", "family")
	m.block = Vector2i.LEFT
	var land := Vector3(-36, 0, 0)
	assert_true(fa._family_ground(m, land))
	life.site._lots.append({"c": Vector2(-36, 0), "kind": "landfill"})
	assert_eq(fa._family_floor(m.block, land, true), Garden.PLATE_TOP)
	assert_false(fa._family_ground(m, land + Vector3.RIGHT * 8.5), "the high plate kerb")
	fa.world.field.hex_water[fa._hex_at(land)] = 1
	assert_false(fa._family_ground(m, land))
	m.block = Vector2i.ZERO
	assert_false(fa._family_ground(m, Vector3.ZERO), "the workshop yard stays clear")
	fa._lumi_pos = Vector3(175, 0, 0)
	assert_true(fa._family_homes().is_empty(), "do not populate distant streets")


func test_a_repaired_workshop_block_is_visible_from_the_pad_but_keeps_the_machines_clear() -> void:
	var fa := _street()
	var life := fa._town
	var field: SphereField = fa.world.field
	life.cells.set_flag(0, SphereCells.F_HUB)
	for h: int in life._cells_of[Vector2i.ZERO]:
		life.cells.set_junk(h, 0.0)
	life.evaluate()
	fa.world.field = SphereField.new(field.grid, field.terrain, life.cells)
	fa._lumi_pos = Vector3.ZERO
	_place_families(fa)
	assert_eq(fa.animals.size(), 2)
	for a in fa.animals:
		assert_eq(a.block, Vector2i.ZERO)
		assert_gt(maxf(absf(a.pos.x), absf(a.pos.z)), YardKeepOut.PAD_HALF_M)
		assert_gt(maxf(absf(a.home.x), absf(a.home.z)), YardKeepOut.PAD_HALF_M)
	fa.regs = FaunaRules.regions("dust_dunes")
	assert_true(fa._family_homes().is_empty())


func test_skipper_runs_to_the_waters_edge_not_into_it() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var w := FakeWorld.new()
	var f := HexField.new(2, 10.0, 5)
	f.water_ids = {18: true}  # a ring-2 hex (ring 0 and 1 are the hub)
	f.generate(types, Vector2i(0, 0))
	for pid: int in f.piece_count():
		if f.piece_alive[pid] == 1:
			f.remove_piece(pid)
	for h: int in f.hex_count():
		f.hex_clean[h] = 1
	w.field = f
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	var wh: int = 18
	assert_true(f.is_water(wh))
	# A land hex next to the water hex, and the border between them.
	var land: int = -1
	for h: int in f.hex_count():
		if not f.is_water(h) and f.hex_center(h).distance_to(f.hex_center(wh)) < 18.0:
			land = h
			break
	assert_gt(land, -1)
	var out: Vector3 = (f.hex_center(land) - f.hex_center(wh)).normalized()
	var edge: Vector3 = (f.hex_center(land) + f.hex_center(wh)) * 0.5
	var s := _animal("skipper", "skitter", "skipper|%d|0" % land)
	s.hex = land
	s.pos = edge + out * 2.2
	s.home = s.pos
	s.target = s.pos
	s.state = Fauna.St.IDLE
	s.t = 3.0
	fa.animals.append(s)
	fa._lumi_pos = s.pos + out * 2.0
	var start_gap: float = (s.pos - edge).dot(out)
	var fled: bool = false
	for k: int in 40:
		s.t -= 0.05
		s.sound_t -= 0.05
		fa._update_skitter(s, 0.05)
		fled = fled or s.state == Fauna.St.FLEE
		assert_false(f.is_water(f.hex_at(s.pos)), "never in the water")
		assert_false(f.is_water(f.hex_at(s.target)), "never heading into it")
	assert_true(fled, "Lumi within 3 m: it scuttled off")
	assert_lt((s.pos - edge).dot(out), start_gap, "toward the water's edge")
	assert_ne(s.state, Fauna.St.FLEE, "and stopped there")
	# Sideways: its side, not its head, points where it went.
	var dir: Vector3 = (s.pos - (edge + out * 2.2)).normalized()
	var fwd := Vector3(-sin(s.yaw), 0, -cos(s.yaw))
	assert_lt(absf(fwd.dot(dir)), 0.5, "a sideways scuttle")
