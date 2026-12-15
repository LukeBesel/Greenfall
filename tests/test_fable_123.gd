extends GutTest
## F123: wildlife habitat when a strip one hex wide joins two clean patches. Real ground, the game's
## SphereField, FaunaRules.area_share / contexts / plan and data/fauna.json.

const World := preload("res://systems/fable/f121/real_world.gd")
const Rig := preload("res://tools/fable/f123/patch_rig.gd")
const Habitat := preload("res://systems/fable/f123/habitat.gd")
const YARD := 4  # Stack Works: a survey with no water

var _w: World


func before_each() -> void:
	_w = World.build(self, true)  # a new field each time: force_clean cannot be undone


func after_each() -> void:
	_w.free_all()


func _rig() -> Rig:
	var r := Rig.new(_w, YARD)
	assert_gt(r.a, -1, "found two open spots nine hexes apart")
	assert_eq(r.strip.size(), 4)
	return r


func _census(r: Rig) -> Dictionary:
	return Habitat.census(r.region, r.nbrs, r.counted, r.clean)


func _on(list: PackedInt32Array, of: PackedInt32Array) -> int:
	var n := 0
	for c: int in list:
		if c in of:
			n += 1
	return n


func test_strip_between_two_patches() -> void:
	var r := _rig()
	r.clean_cells(r.patch(r.a))
	r.clean_cells(r.patch(r.b))
	var before := _census(r)
	assert_eq(before.clean, 38)
	assert_eq((before.thin[0.3] as PackedInt32Array).size(), 0, "two round patches have no thin hex")
	assert_eq(before.game[0.3], before.roomy[0.3])
	assert_eq(before.game[0.7], 14, "the centre and first ring of each patch reach 70%")
	var parts: Dictionary = Habitat.patches(r.region, r.nbrs, r.counted, r.clean)
	assert_eq((parts.sizes as Dictionary).size(), 2)
	r.clean_cells(r.strip)
	var after := _census(r)
	parts = Habitat.patches(r.region, r.nbrs, r.counted, r.clean)
	assert_eq((parts.sizes as Dictionary).size(), 1, "the strip makes one patch of 42")
	assert_eq(after.clean, 42)
	var thin: PackedInt32Array = after.thin[0.3]
	gut.p("[f123] before the strip: game 30/50/70%% = %d/%d/%d hexes. After: %d/%d/%d, of them on the strip %d; roomy rule %d/%d/%d" % [
		before.game[0.3], before.game[0.5], before.game[0.7], after.game[0.3], after.game[0.5], after.game[0.7],
		_on(r.strip, thin), after.roomy[0.3], after.roomy[0.5], after.roomy[0.7]])
	assert_eq(after.roomy[0.3], before.roomy[0.3], "the roomy rule admits the two patches and nothing on the strip")
	for c: int in r.strip:
		assert_eq(Habitat.share(c, r.nbrs, r.counted, r.clean), 0.0)
	for c: int in r.patch(r.a, 1):
		assert_gt(Habitat.share(c, r.nbrs, r.counted, r.clean), 0.69, "the heart of a patch keeps its share")
	if _on(r.strip, thin) > 0:
		pending("the game admits %d of the strip's 4 single-tile hexes at min_area 0.3 (docs/fable/F123.md)" % _on(r.strip, thin))


func test_dead_end_strip_and_small_island() -> void:
	var r := _rig()
	r.clean_cells(r.patch(r.a))
	# A dead end: the strip alone, joined to one patch.
	r.clean_cells(r.strip)
	var tip: int = r.strip[r.strip.size() - 1]
	var first: int = r.strip[0]
	gut.p("[f123] dead-end strip: game share at the hex next to the patch %.2f, at the tip %.2f" % [
		FaunaRules.area_share(first, r.nbrs, r.counted, r.clean), FaunaRules.area_share(tip, r.nbrs, r.counted, r.clean)])
	assert_eq(Habitat.share(first, r.nbrs, r.counted, r.clean), 0.0)
	assert_eq(Habitat.share(tip, r.nbrs, r.counted, r.clean), 0.0)
	# A small island at the far end, joined by the strip: how small can it be and still count?
	r.clean_cells(r.path)  # the whole walk, b included
	var line := ""
	var admitted_at := -1
	var size := 1
	for j: int in r.grid.neighbors(r.b):
		if j in r.path:
			continue
		r.clean_cells(PackedInt32Array([j]))
		size += 1
		var g: float = FaunaRules.area_share(r.b, r.nbrs, r.counted, r.clean)
		var h: float = Habitat.share(r.b, r.nbrs, r.counted, r.clean)
		line += " %d hexes: game %.2f, roomy %.2f;" % [size, g, h]
		if g >= 0.3 and admitted_at < 0:
			admitted_at = size
		assert_true(h == 0.0 or h == g)
	gut.p("[f123] island at the end of the strip, share at its centre:" + line)
	assert_gt(admitted_at, 0, "an island under 7 hexes is admitted once the strip touches it")
	assert_lt(admitted_at, 7)


## The game's own plan on the game's own contexts: how many animals are sent to strip hexes.
func test_animals_planned_on_the_strip() -> void:
	var r := _rig()
	r.clean_cells(r.patch(r.a))
	r.clean_cells(r.patch(r.b))
	r.clean_cells(r.strip)
	var on_strip := 0
	var total := 0
	var fixed_strip := 0
	var fixed_total := 0
	for level: int in [1, 3, 5]:
		var ctxs: Array = r.contexts(level)
		var fixed: Array = []
		for ctx: Dictionary in ctxs:
			var copy: Dictionary = ctx.duplicate()
			if not bool(copy.water):
				copy["area"] = Habitat.share(int(copy.hex), r.nbrs, r.counted, r.clean)
			fixed.append(copy)
		for seed_v: int in 40:
			for night: bool in [false, true]:
				for e: Dictionary in FaunaRules.plan(ctxs, ["city"], night, seed_v):
					if int(e.hex) >= 0 and not bool(FaunaRules.def(str(e.sp)).get("junk", false)):
						total += 1
						if int(e.hex) in r.strip:
							on_strip += 1
				for e: Dictionary in FaunaRules.plan(fixed, ["city"], night, seed_v):
					if int(e.hex) >= 0 and not bool(FaunaRules.def(str(e.sp)).get("junk", false)):
						fixed_total += 1
						if int(e.hex) in r.strip:
							fixed_strip += 1
	gut.p("[f123] 240 plans (3 hex levels x 40 seeds x day and night): %d clean-ground groups placed, %d on the strip; with the roomy share %d placed, %d on the strip" % [total, on_strip, fixed_total, fixed_strip])
	assert_eq(fixed_strip, 0)
	assert_gt(fixed_total, 0)
	assert_gte(fixed_total, total - on_strip - 240, "the patches keep their animals")
	if on_strip > 0:
		pending("FaunaRules.plan places %d of %d groups on single-tile strip hexes (docs/fable/F123.md)" % [on_strip, total])


func test_roomy_rule_never_admits_more_and_never_loses_ground_when_cleaning() -> void:
	var r := _rig()
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var pool: PackedInt32Array = r.grid.cells_around(r.a, 4)
	var was: Dictionary = {}
	for step: int in 61:
		r.clean_cells(PackedInt32Array([pool[rng.randi_range(0, pool.size() - 1)]]))
		for c: int in pool:
			var g: float = FaunaRules.area_share(c, r.nbrs, r.counted, r.clean)
			var h: float = Habitat.share(c, r.nbrs, r.counted, r.clean)
			assert_true(h == 0.0 or h == g, "the roomy share is the game's share or nothing")
			assert_gte(h, float(was.get(c, 0.0)), "cleaning more never takes habitat away")
			was[c] = h
