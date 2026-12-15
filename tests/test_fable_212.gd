extends GutTest
## F212: wildlife habitat as whole components read from the saved cell numbers, so ground that
## is not laid out counts like ground that is. Real Verdance ground, the game's FaunaRules.
## See docs/fable/F212.md.

const World := preload("res://systems/fable/f121/real_world.gd")
const Map := preload("res://systems/fable/f212/habitat_map.gd")
const Measure := preload("res://tools/fable/f212/measure.gd")

var _w: World
var _f: SphereField
var _m: Map
var _scope: PackedInt32Array


func before_each() -> void:
	_w = World.build(self, true)
	_f = _w.globe.field
	_m = Map.new(_f)
	_scope = Measure.scope_of(_w)


func after_each() -> void:
	_w.free_all()


## Animals of the species that need the most room (min_area 0.7), planned by the game's own
## FaunaRules.plan on `hexes`, over 10 seeds, day and night.
func _big_room_animals(ctxs: Array, hexes: Dictionary) -> int:
	var n := 0
	for night: bool in [false, true]:
		for seed_v: int in 10:
			for e: Dictionary in FaunaRules.plan(ctxs, ["city"], night, 2120 + seed_v):
				if hexes.has(int(e.hex)) and float(FaunaRules.def(str(e.sp)).get("min_area", 0.0)) >= 0.7:
					n += int(e.n)
	return n


func test_a_small_shore_patch_gets_the_animals_that_need_the_most_room() -> void:
	var spots := Measure.shore_spots(_m, _scope)
	assert_gt(spots.size(), 20)
	var region := PackedInt32Array()
	for h: int in spots:
		var win := _f.grid.cells_around(h, FaunaRules.AREA_RINGS)
		Measure.clean_all(_f, win)
		region.append_array(win)
	_m.build(Measure.with_windows(_m, _scope, spots))
	var spot_set := {}
	var biggest := 0
	for h: int in spots:
		spot_set[h] = true
		biggest = maxi(biggest, _m.size_at(h))
	assert_lte(biggest, 13, "every one of these clean patches is smaller than the 14 hexes deer need inland")
	var ctxs: Array = FaunaRules.contexts(_f, func(h: int) -> int: return 4 if _f.is_clean(h) else 0, region)
	var game_admits := 0
	for c: Dictionary in ctxs:
		if spot_set.has(int(c.hex)) and float(c.area) >= 0.7:
			game_admits += 1
	var animals := _big_room_animals(ctxs, spot_set)
	var gated: Array = []
	for c: Dictionary in ctxs:
		var d := c.duplicate()
		d.area = _m.gated_share(int(c.hex))
		gated.append(d)
	var gated_animals := _big_room_animals(gated, spot_set)
	gut.p("[f212] %d shore spots, patches of at most %d hexes: the game admits deer-class on %d and plans %d such animals over 20 plans; with the gate %d" % [spots.size(), biggest, game_admits, animals, gated_animals])
	assert_eq(gated_animals, 0, "the gate keeps big-room animals off small patches")
	if game_admits > 0:
		pending("The game admits deer-class animals on %d of %d shore patches of 7 to 13 hexes (%d animals over 20 plans). Goes green with the gate in docs/fable/F212.md." % [game_admits, spots.size(), animals])


func test_established_habitat_keeps_every_share() -> void:
	# A crew's disc round the pad (the far crew's own nearest-first order) plus scattered single
	# tiles, all cleaned without being laid out.
	var pad: int = int(_w.sm.sites[0]["cell"])
	var crews := OrbitCrews.new()
	add_child_autofree(crews)
	crews.setup(_w.globe)
	crews.add_far_crew(pad, 60.0)
	crews.tick(crews.crews, 400.0 * 60.0 / 60.0)  # 400 hexes
	var rng := RandomNumberGenerator.new()
	rng.seed = 212
	for i: int in 150:
		Measure.clean_all(_f, PackedInt32Array([_scope[rng.randi_range(0, _scope.size() - 1)]]))
	_m.build(_scope)
	var inland := 0
	var changed_inland := 0
	var big := 0
	var changed_big := 0
	var raised := 0
	for c: int in _scope:
		if not _m.counted(c) or not _m.clean(c):
			continue
		var s := _m.share(c)
		var g := _m.gated_share(c)
		if g > s:
			raised += 1
		if _m.window_land(c) == Map.WINDOW:
			inland += 1
			if not is_equal_approx(s, g):
				changed_inland += 1
		if _m.size_at(c) >= Map.WINDOW:
			big += 1
			if not is_equal_approx(s, g):
				changed_big += 1
	gut.p("[f212] crew disc of 400 plus 150 scattered tiles: %d inland clean hexes, %d in components of 19 or more; shares changed by the gate: %d and %d" % [inland, big, changed_inland, changed_big])
	assert_gt(inland, 200)
	assert_gt(big, 300)
	assert_eq(changed_inland, 0, "inland the gate changes nothing")
	assert_eq(changed_big, 0, "an established component keeps every share")
	assert_eq(raised, 0, "the gate never admits more than the game")


func test_the_map_sees_ground_the_ledger_has_not_caught_up_with() -> void:
	# Ground restored through the cell numbers alone (SiteManager.grow and the event paths do
	# this, docs/fable/F124.md): clean on the map and in the save, dirty in SphereField.hex_clean.
	var pad: int = int(_w.sm.sites[0]["cell"])
	var patch := _f.grid.cells_around(_w.town.west_cells[_w.town.west_cells.size() / 2], 3)
	var n := 0
	for c: int in patch:
		if not _f.is_water(c) and _f.cells.is_dirty(c) and _f.hex_hub[c] == 0:
			_f.cells.set_junk(c, 0.0)
			_f.cells.set_state(c, SiteManager.RESTORED)
			n += 1
	assert_gt(n, 20)
	_m.build(patch)
	var ledger_sees := 0
	var map_sees := 0
	for c: int in patch:
		if _m.counted(c):
			if FaunaRules.area_share(c, _f.grid.neighbors, _m.counted, _f.is_clean) > 0.0:
				ledger_sees += 1
			if _m.gated_share(c) > 0.0:
				map_sees += 1
	gut.p("[f212] %d hexes restored through the cell numbers only: habitat on %d by the game's ledger, on %d by the map" % [n, ledger_sees, map_sees])
	assert_eq(ledger_sees, 0, "the game's window reads the stale ledger")
	assert_gt(map_sees, 20)
	# Adding hexes one by one gives the same components as building them at once.
	var whole := _m.size.duplicate()
	var m2 := Map.new(_f)
	for c: int in patch:
		m2.add(c)
	var a: Array = whole.values()
	var b: Array = m2.size.values()
	a.sort()
	b.sort()
	assert_eq(a, b)
	assert_gt(pad, -1)
