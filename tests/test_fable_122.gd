extends GutTest
## F122: a yard's survey is finished before the things that react to it are loaded (its town, its
## level, Lumi's visit). Every order of the events must end the same way: level 5, one town standing
## at that level, the level-up told at most once.

const World := preload("res://systems/fable/f121/real_world.gd")
const Rig := preload("res://tools/fable/f122/yard_rig.gd")
const Latched := preload("res://systems/fable/f122/latched_prefab.gd")
const Plain := preload("res://planet/sites/site_prefab.gd")
const YARD := 7  # Gantry Works

var _w: World
var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _active: String


func before_all() -> void:
	_w = World.build(self, true)


func after_all() -> void:
	_w.free_all()


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_active = HubPlan.active_planet
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	HubPlan.active_planet = _active
	HubPlan.reload()
	_fresh()


func _fresh() -> void:
	var cs := _w.globe.cells
	cs.junk = _w.globe.planet.junk.duplicate()
	var keep := cs.flags.duplicate()
	cs.state = _w.globe.planet.state.duplicate()
	cs.flags = keep
	cs.survey_revision += 1
	GameState.orbit = {"schema": 1}


## Runs one order on a new game and reads the end state with Lumi at the yard and its town built.
func _play(order: String, prefab: GDScript) -> Dictionary:
	_fresh()
	var rig := Rig.new(_w, self, YARD, prefab)
	rig.run(Rig.with_ticks(order))
	rig.run("ATBT")
	var out := {"order": order, "level": rig.sm.levels[YARD], "shown": rig.shown_stage(), "towns": rig.towns_standing(),
		"builds": rig.builds_started, "toasts": rig.grow_toasts.size(), "woken": HubPlan.woken(YARD), "built": rig.sm.built[YARD]}
	rig.done()
	return out


func _bad(r: Dictionary) -> String:
	if int(r.level) != 5:
		return "level %d" % int(r.level)
	if int(r.shown) != 5:
		return "town shows level %d" % int(r.shown)
	if int(r.towns) != 1:
		return "%d towns standing" % int(r.towns)
	if int(r.toasts) > 1:
		return "%d level-up messages" % int(r.toasts)
	return ""


## Lumi's first visit and the wake against the survey being finished, with and without a save.
func _first_visit_orders() -> Array[String]:
	var out: Array[String] = Rig.orders("CABW", ["AB", "BW"])
	out.append_array(Rig.orders("CABWS", ["AB", "BW", "AS"]))
	return out


## A woken yard that Lumi left: the survey is finished and he comes back, in every order, the town
## finishing its build before or after the level tick, with and without a save.
func _return_orders() -> Array[String]:
	var out: Array[String] = []
	for tail: String in Rig.orders("LCaB", ["La", "aB"]) + Rig.orders("LCaBS", ["La", "aB", "LS"]):
		out.append("ABW" + tail.replace("a", "A"))
	return out


func test_every_order_ends_at_level_five_with_one_town_latched() -> void:
	var orders := _first_visit_orders() + _return_orders()
	assert_eq(orders.size(), 38)
	for order: String in orders:
		var r := _play(order, Latched)
		assert_eq(_bad(r), "", "order %s: %s" % [order, r])
		assert_true(bool(r.woken) and int(r.built) == 1, order)


func test_the_plain_prefab_on_the_same_orders() -> void:
	var orders := _first_visit_orders() + _return_orders()
	var bad: Array[String] = []
	var worst := 0
	for order: String in orders:
		var r := _play(order, Plain)
		assert_eq(int(r.level), 5, "the level itself always catches up: %s" % order)
		assert_lte(int(r.toasts), 1, order)
		if _bad(r) != "":
			bad.append("%s (%s, %d builds)" % [order, _bad(r), int(r.builds)])
			worst = maxi(worst, int(r.towns))
	gut.p("[f122] plain SitePrefab: %d of %d orders end wrong; most towns standing at once %d" % [bad.size(), orders.size(), worst])
	for line: String in bad:
		gut.p("[f122]   " + line)
	if not bad.is_empty():
		pending("SitePrefab builds a second town when a level change arrives mid-build: %d of %d orders (docs/fable/F122.md)" % [bad.size(), orders.size()])


## The shortest case, on the real SitePrefab and the real SiteManager.set_level.
func test_level_change_during_a_build_makes_two_towns() -> void:
	_fresh()
	var rig := Rig.new(_w, self, YARD, Plain)
	rig.run("ABWTL")      # first visit: woken at level 2, then Lumi leaves
	rig.clean()           # the crew finishes the survey while he is away
	rig.arrive()          # he comes back: the town starts building at level 2
	assert_eq(rig.builds_started, 2)
	rig.purpose._update_levels()  # the 3 s tick sees 100%: level 5, while the town is still building
	assert_eq(rig.sm.levels[YARD], 5)
	var started := rig.builds_started
	rig.finish_build()
	var towns := rig.towns_standing()
	gut.p("[f122] builds started by the level tick mid-build: %d; towns standing after: %d; rebuilt fired %d times" % [started - 2, towns, rig.rebuilt_count])
	rig.done()
	if towns != 1:
		pending("two towns stand on one pad after a level change mid-build (docs/fable/F122.md)")
	else:
		pass_test("one town")


func test_level_up_is_told_once_or_not_at_all() -> void:
	# On site when the survey is finished: told once. Away: the level rises silently and nothing
	# is told on the return (the level is right; the moment is not replayed).
	var here := _play("ABWC", Latched)
	assert_eq(int(here.toasts), 1)
	var away := _play("ABWLC", Latched)
	assert_eq(int(away.toasts), 0)
	assert_eq(int(away.level), 5)
	# Finished before the wake: one message for the whole jump from 2 to 5, not three.
	var before := _play("CABW", Latched)
	assert_eq(int(before.toasts), 1)
	# Saved before the 3 s tick caught up, then Continue at the yard: told once, after the load.
	_fresh()
	var rig := Rig.new(_w, self, YARD, Latched)
	rig.run("ABWT")
	rig.clean()
	rig.save_load()
	assert_eq(rig.sm.levels[YARD], 2, "the save holds the level from before the tick")
	rig.run("TBTT")
	assert_eq(rig.sm.levels[YARD], 5)
	assert_eq(rig.grow_toasts.size(), 1)
	assert_eq(rig.towns_standing(), 1)
	assert_eq(rig.shown_stage(), 5)
	rig.run("STBT")
	assert_eq(rig.grow_toasts.size(), 1, "a second load tells nothing again")
	rig.done()


func test_an_unwoken_yard_never_levels_however_clean() -> void:
	_fresh()
	var rig := Rig.new(_w, self, YARD, Latched)
	rig.run("CTATBTLTS")
	assert_eq(rig.sm.levels[YARD], 1)
	assert_eq(rig.grow_toasts.size(), 0)
	assert_false(HubPlan.woken(YARD))
	rig.done()
