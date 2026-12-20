extends GutTest
## O154 regression on the real Bellford ground (tools/opus/o154/bank_fixture.gd, from O043/F110/F036):
## no home robot can be part-way through a detour that the repaired bridge would shorten.
## - While the bridge is down, route() refuses every pair across Bellford's banks: no long way round.
## - After the repair those routes go over the deck, about as short as home -> ramp -> deck -> ramp -> cell.
## - East-side cells outside the surveyed banks go the long way round whether the bridge is up or
##   down. With the game's real hub list (every site, as SphereCrewDev.install) none of them is in
##   the home crew's zone, so no home robot is ever sent there.

const Fixture := preload("res://tools/opus/o154/bank_fixture.gd")

var fx: Fixture
var crew: SphereCrew
var _flags: Dictionary


func before_all() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	fx = Fixture.new()
	fx.build(self)
	crew = fx.crew(self)
	crew.hubs = PackedInt32Array(fx.globe.planet.hubs)


func after_all() -> void:
	GameState.flags = _flags
	crew.free()
	fx.free_all()


static func plen(g: SphereGrid, p: PackedInt32Array, from: int) -> float:
	var m := 0.0
	var prev := from
	for c: int in p:
		m += g.distance_m(prev, c)
		prev = c
	return m


func _via_bridge(c: int) -> float:
	var g := fx.globe.grid
	var a := crew._land_route(fx.home, crew.crossing.west_end, "clean")
	var b := crew._land_route(crew.crossing.east_end, c, "clean")
	if a.is_empty() or b.is_empty():
		return INF
	return plen(g, a, fx.home) + g.distance_m(crew.crossing.west_end, crew.crossing.east_end) + plen(g, b, crew.crossing.east_end)


func test_east_bank_has_no_detour_while_down_and_the_deck_after() -> void:
	var g := fx.globe.grid
	var east := fx.bank_cells(true)
	var n := 0
	for i: int in range(0, east.size(), maxi(1, east.size() / 24)):
		var c: int = east[i]
		GameState.flags = {}
		assert_true(crew.route(fx.home, c).is_empty(), "no way round to east cell %d while down" % c)
		GameState.flags = {Bellford.FLAG_FIXED: true}
		var up := crew.route(fx.home, c)
		assert_false(up.is_empty(), "east cell %d routable after the repair" % c)
		assert_lt(plen(g, up, fx.home), _via_bridge(c) * 1.1 + 40.0, "over the deck, not round")
		n += 1
	GameState.flags = {}
	assert_gt(n, 20)


func test_long_way_cells_are_never_in_the_home_zone() -> void:
	var g := fx.globe.grid
	var geo: Dictionary = fx.town.geo
	var long_way := 0
	var k := 0
	GameState.flags = {}
	for c: int in g.cells_within(g.centers[fx.home], 1300.0):
		k += 1
		if k % 23 != 0 or fx.globe.cells.state[c] == 5 or crew.crossing.includes(c):
			continue
		if BellfordRiver.west(geo, BellfordRiver.to_site(geo, g.centers[c])):
			continue
		if crew.route(fx.home, c).is_empty():
			continue
		long_way += 1
		assert_false(crew._zone_reaches(fx.home, c), "home zone never reaches long-way cell %d" % c)
		assert_ne(crew.nearest_hub(g.centers[c]), fx.home, "an east hub owns long-way cell %d" % c)
	assert_gt(long_way, 5, "the survey found long-way cells to check")
