extends GutTest
## F124: the shore oracle on the real start town (seed 4471): tiles by kind, floating trash against
## Lumi's reach, and green tiles that still hold trash after each way a tile can turn green.

const World := preload("res://systems/fable/f121/real_world.gd")
const Oracle := preload("res://systems/fable/f124/shore_oracle.gd")
const Scene := preload("res://tools/fable/f124/town_scene.gd")

var _w: World
var _s: Scene


func before_each() -> void:
	_w = World.build(self, true)
	_s = Scene.new(_w)


func after_each() -> void:
	_w.free_all()


func test_kinds_cover_every_tile_once() -> void:
	var c := Oracle.census(_s.field, _s.tiles)
	assert_eq(c.dry + c.green + c.aquatic + c.water + c.decor, _s.tiles.size())
	assert_eq(c.dry, 2050, "both banks: 1,605 + 445")
	assert_eq(c.green, 0)
	assert_eq(c.false_green, 0)
	assert_gt(c.aquatic, 200, "the Wend starts under floating trash")
	# No recovery count sees a water tile, with or without trash.
	var planet := _w.sm.planet_counts()
	for t: int in _s.tiles:
		if Oracle.kind(_s.field, t) == Oracle.AQUATIC:
			_s.field.cells.set_junk(t, 0.0)
	assert_eq(_w.sm.planet_counts(), planet)


func test_floating_trash_is_out_of_reach_from_the_bank() -> void:
	var pad: int = int(_w.sm.sites[0]["cell"])
	assert_true(Oracle.reachable_from_land(_s.field, _s.field.grid.centers[pad], 2.4), "a point on land")
	var sh := Oracle.shore(_s.field, _s.tiles)
	assert_gt((sh.water as PackedInt32Array).size(), 100)
	var fr := _s.floating(2.4)
	gut.p("[f124] reach 2.4 m: %d floating pieces on %d water tiles, %d out of reach from land; tiles that cannot be finished from land: %d" % [fr.pieces, fr.tiles, fr.far, fr.stuck])
	assert_gt(fr.pieces, 0)
	assert_gt(float(fr.far) / float(fr.pieces), 0.8, "most of the river's trash needs a Skimmer")
	assert_eq(fr.stuck, fr.tiles, "no water tile can be finished from the bank alone")


func test_a_crew_leaves_no_false_green() -> void:
	_s.crew_cleans_home()
	var c := Oracle.census(_s.field, _s.tiles)
	assert_eq(c.green, 952)
	assert_eq(c.false_green, 0)


func test_outward_greening_leaves_the_field_behind() -> void:
	_s.crew_cleans_home()
	var n := _s.greening(40.0)
	assert_gt(n, 0)
	assert_eq(_s.restored.size(), n)
	var c := Oracle.census(_s.field, _s.restored)
	gut.p("[f124] 40 min of outward greening: %d tiles restored, false green %d (ledger %d)" % [n, c.false_green, c.ledger])
	# What a consumer of the field sees on such a tile: still a dirty hex.
	var ctxs: Array = FaunaRules.contexts(_s.field, func(_h: int) -> int: return 4, _s.restored)
	var seen_clean := 0
	for ctx: Dictionary in ctxs:
		if bool(ctx.clean):
			seen_clean += 1
	gut.p("[f124] of those, the wildlife rules see %d as clean" % seen_clean)
	# The repair: tell the field, as every other cleaning path does.
	for t: int in _s.restored:
		_s.field.settle(t)
	assert_eq(Oracle.census(_s.field, _s.restored).false_green, 0, "settle() is the whole repair for a tile that is not laid out")
	if c.false_green > 0:
		pending("SiteManager.grow() turns tiles green without telling SphereField: %d of %d (docs/fable/F124.md)" % [c.false_green, n])


func test_greening_a_tile_lumi_stands_near_leaves_its_trash_on_a_green_tile() -> void:
	# Which tiles the reach restores is fixed by the seed: find them on a first world.
	_s.crew_cleans_home()
	_s.greening(40.0)
	var will: PackedInt32Array = _s.restored.slice(0, 5)
	assert_eq(will.size(), 5)
	# The same game again, with Lumi near those tiles so their trash is laid out.
	_w.free_all()
	_w = World.build(self, true)
	_s = Scene.new(_w)
	_s.crew_cleans_home()
	var laid := 0
	for t: int in will:
		_s.field.materialize(t)
		laid += Oracle.alive_pieces(_s.field, t)
	assert_gt(laid, 0)
	_s.greening(40.0)
	var c := Oracle.census(_s.field, will)
	var still := 0
	for t: int in will:
		still += Oracle.alive_pieces(_s.field, t)
	gut.p("[f124] 5 laid-out tiles greened: %d of %d pieces still lying on green tiles (false green: pieces %d)" % [still, laid, c.pieces])
	# Scooping one piece there writes the tile's junk back while it stays green and counted clean.
	var t0: int = will[0]
	for pid: int in _s.field.pieces_in(t0):
		if _s.field.piece_alive[pid] == 1:
			_s.field.remove_piece(pid)
			break
	_w.globe.write_cell(t0)
	gut.p("[f124] after one scoop on a greened tile: junk left %.2f, shown dirty %s" % [_s.field.cells.junk[t0], _s.field.cells.is_dirty(t0)])
	if c.pieces > 0:
		assert_gt(_s.field.cells.junk[t0], SphereCells.CLEAN_LEFT)
		assert_false(_s.field.cells.is_dirty(t0), "the tile holds most of its trash and still counts as clean")
		pending("a tile greened while laid out keeps %d pieces on green ground (docs/fable/F124.md)" % still)
	else:
		pass_test("no pieces left on green tiles")
