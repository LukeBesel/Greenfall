extends GutTest
## F061: quest states from a fresh crash through the first rocket at Garden Row, asked of the
## game's own goal code (systems/fable/f061/story_rig.gd) and searched for dead ends, cards that
## cannot be moved by their own job, Continue stepping back, and trips back over the river
## (tools/fable/f061/quest_search.gd). The wide runs are in tools/fable/f061/run.tscn.

const Rig := preload("res://systems/fable/f061/story_rig.gd")
const Search := preload("res://tools/fable/f061/quest_search.gd")
const Starts := preload("res://tools/fable/f061/starts.gd")
const Ground := preload("res://systems/fable/f061/real_ground.gd")

var rig: Rig


func before_each() -> void:
	rig = Rig.new()
	rig.open()


func after_each() -> void:
	rig.close()
	rig = null


func _search(budget: int) -> Search:
	var s := Search.new(rig)
	s.explore(true, budget)
	return s


func test_a_new_landing_follows_one_card_at_a_time_to_the_rocket() -> void:
	rig.fresh(true, true)
	var s := _search(0)
	var route := s.card_route()
	assert_eq(route.stuck_at, "", "the card can always be moved by its own job")
	assert_eq(route.cards, ["dump3", "compartment", "baler", "power", "tower", "glim", "hex", "bench2", "robot", "hex3", "robot2",
		"hex10", "haul", "base2", "wend_approach", "wend_repair", "wend_east", "hub_fly_2", "hub_wake_2", "shuttle"] as Array[String])
	assert_eq(route.sides, ["west", "east", "west"] as Array[String], "over the river for the east bank and back once for Garden Row")
	assert_eq(s.dead_ends().size(), 0)
	assert_eq(s.misdirected().size(), 0)
	assert_eq(s.steps_back().size(), 0, "Continue never lands on an earlier step")
	assert_gt(s.order.size(), 200, "the search covered every save point on the route")


func test_one_thing_done_out_of_order_anywhere_never_strands_a_new_landing() -> void:
	rig.fresh(true, true)
	var s := _search(1)
	assert_false(s.truncated)
	assert_gt(s.order.size(), 1500)
	assert_eq(s.dead_ends().size(), 0, "no state without a way to the rocket")
	assert_eq(s.misdirected().size(), 0, "no card that its own job cannot move")
	assert_eq(s.steps_back().size(), 0)


func test_a_globe_from_before_the_river_has_no_river_cards() -> void:
	rig.fresh(false, false)
	var s := _search(0)
	var route := s.card_route()
	assert_eq(route.stuck_at, "")
	for id: String in route.cards:
		assert_false(id.begins_with("wend_"), id)
	assert_eq(s.dead_ends().size(), 0)


## A river profile made before the "finish the home side first" route (no flags.wend_local_route)
## repairs at 1% of the home bank and owes the rest of the 2% after the east bank. Garden Row is
## on the home side, so that job lies on the way back: the same two crossings as a new landing.
func test_an_older_river_profile_takes_no_extra_trip() -> void:
	rig.fresh(true, false)
	var s := _search(0)
	var route := s.card_route()
	assert_eq(route.stuck_at, "")
	var east_at: int = route.cards.find("wend_east")
	var west_at: int = route.cards.find("wend_west")
	assert_gt(east_at, 0)
	assert_gt(west_at, east_at, "the rest of the home bank comes after the east bank")
	assert_eq(route.sides, ["west", "east", "west"] as Array[String], "out and back once, like a new landing")
	assert_eq(s.dead_ends().size(), 0)


## FINDING (reproduction, older saves only). A save already past "Walk to Garden Row" whose river
## jobs were never recorded: the card says "Build the rocket", the pad at Garden Row stays closed
## (FarYard.rocket_wanted waits for the crossing) and no card names the river.
func test_a_save_past_the_walk_with_the_river_undone_shows_a_card_its_job_cannot_move() -> void:
	rig.fresh(true, true)
	var s := _search(0)
	var saves := Starts.honest(s)
	assert_true(saves.has("shuttle"))
	rig.restore(saves["shuttle"], true)
	GameState.flags.erase(Bellford.FLAG_FIXED)
	GameState.flags.erase(Bellford.FLAG_BANKS)
	rig.load_story()
	assert_eq(rig.card_id(), "shuttle")
	assert_true(Bellford.crossing_due())
	rig.at = "garden"
	assert_false(rig.can("rocket"), "the pad is closed while the crossing is due")
	var narrow := Search.new(rig)
	narrow.explore(true, 0)
	assert_true(bool(narrow.follow(narrow.start).stuck), "nothing the card names can move it")
	var wide := Search.new(rig)
	wide.max_nodes = 12000
	wide.explore(false, 4)
	assert_eq(wide.dead_ends().size(), 0, "the river jobs, done unasked, open the pad again")


func test_older_facts_under_an_honest_save_never_step_back_on_continue() -> void:
	rig.fresh(true, true)
	var s := _search(0)
	var saves := Starts.honest(s)
	var tweaks := Starts.tweaks()
	var tried := 0
	for card: String in ["glim", "robot2", "haul", "base2", "wend_approach", "hub_fly_2", "hub_wake_2"]:
		for name: String in ["rocket built at home by an older build", "step counter from the order before the walk",
				"Juno found before her repair step", "bridge already repaired, banks never counted"]:
			rig.restore(saves[card], true)
			var before := rig.o.step
			if not bool((tweaks[name] as Callable).call(rig)):
				continue
			rig.load_story()
			var first := rig.o.step
			rig.load_story()
			tried += 1
			assert_eq(rig.o.step, first, "%s | %s: a second Continue agrees with the first" % [card, name])
			if name != "step counter from the order before the walk":
				assert_gte(first, before, "%s | %s" % [card, name])
	assert_gt(tried, 15)


func test_the_real_ground_puts_garden_row_on_the_home_side_with_a_dry_walk() -> void:
	var g := Ground.new()
	g.build()
	var garden := g.hubs[FarYard.rocket_base("verdance")]
	assert_true(bool(g.globe.stats.get("river_side_flipped", false)), "seed 4471 carves the Wend on the other side to keep the walk dry")
	assert_false(g.east(garden), "Garden Row stands on the home side of the Wend")
	assert_false(g.east(g.home))
	var walk := g.path_m(g.dry_path(g.home, garden))
	assert_between(walk, 1800.0, 2400.0, "a dry walk of about 2.1 km")
	assert_gt(g.town.west_cells.size(), 1000)
	assert_gt(g.town.east_cells.size(), 300)
	g.free_all()


## FINDING (reproduction, very old saves only). A Bot Bay inferred by BenchTiers.legacy_tier (robots
## built before the tiers existed) with no Salvage Logic on record: "Build a second robot" names a
## Bay that cannot hire. The way out is real but unprompted: base level 2, the Research Desk, then
## Salvage Logic as a project.
func test_a_bay_from_before_the_tiers_without_salvage_logic_cannot_hire_until_it_is_researched() -> void:
	rig.fresh(true, true)
	var s := _search(0)
	var saves := Starts.honest(s)
	rig.restore(saves["robot2"], true)
	assert_true(bool((Starts.tweaks()["Bot Bay from before workbench tiers (no Salvage Logic)"] as Callable).call(rig)))
	rig.load_story()
	assert_eq(rig.card_id(), "robot2")
	assert_true(BotBay.built(), "the old save's robots count as a built Bay")
	assert_false(rig.can("hire"), "but nothing can be hired there")
	assert_false(rig.can("hire_haul"))
	assert_false(Research.can_start("salvage_logic"), "and the project is not on offer at base level 1")
	GameState.world["hub_level"] = 2
	GameState.flags["bench_tier"] = 3
	assert_true(Research.can_start("salvage_logic"), "base level 2 and the Research Desk put it on offer")
	Research.grant("salvage_logic")
	assert_true(rig.can("hire"))
