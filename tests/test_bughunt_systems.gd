extends GutTest
## Bug hunt in systems/: promises in the game's texts that the round world did not keep.
## The Settler set's perk, the turning Holo Halos, two achievements' numbers, and wildlife visits
## on the planets after the first.

const SET := {"chassis": "maker_shell", "head": "maker_optic", "mobility": "maker_glider"}

static var _g: SphereGrid
static var _t: SphereTerrain

var _flags: Dictionary
var _stats: Dictionary
var _profile: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func after_all() -> void:
	_g = null
	_t = null


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_profile = CradleMode.profile
	GameState.flags = {"locker_owned": true}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	CradleMode.profile = _profile


## A round planet's fleet with one near Scoopie (it has a body, without its model).
func _fleet() -> SphereFleet:
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(_g, SphereCells.new(_g.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	fleet.set_process(false)
	crew.spawn("scoopie", 0, 100)
	return fleet


# --- The Settler set ------------------------------------------------------------------------------

func test_the_settler_set_helps_every_robot_of_its_kind() -> void:
	var speed: float = Economy.robot_stat("scoopie", "speed")
	var work: float = Economy.robot_stat("scoopie", "scoop_rate")
	var other: float = Economy.robot_stat("haulbug", "speed")
	GameState.flags["robot_designs"] = {"scoopie": {"parts": SET.duplicate()}}
	assert_almost_eq(Economy.robot_stat("scoopie", "speed"), speed * 1.05, 0.0001, "+5% speed")
	assert_almost_eq(Economy.robot_stat("scoopie", "scoop_rate"), work * 1.06, 0.0001, "+6% work")
	assert_almost_eq(Economy.robot_stat("haulbug", "speed"), other, 0.0001, "only the kind that wears it")
	assert_eq(Designs.breakdown("scoopie.speed").size(), 1, "the tooltip says where it comes from")
	Designs.set_looks_only(true)
	assert_almost_eq(Economy.robot_stat("scoopie", "speed"), speed, 0.0001, "looks only means no bonuses")


func test_two_settler_parts_give_nothing_yet() -> void:
	var speed: float = Economy.robot_stat("scoopie", "speed")
	GameState.flags["robot_designs"] = {"scoopie": {"parts": {"chassis": "maker_shell", "head": "maker_optic"}}}
	assert_almost_eq(Economy.robot_stat("scoopie", "speed"), speed, 0.0001)


func test_a_robot_at_work_speeds_up_when_the_last_settler_part_is_fitted() -> void:
	var fleet := _fleet()
	var unit: Dictionary = fleet.crew.robots()[0]
	var bot := unit["bot"] as SphereBot
	assert_not_null(bot, "the robot is near and has a body")
	if bot == null:
		return
	var before: float = bot.speed
	for slot: String in SET:
		RobotBuilder.add_part(str(SET[slot]))
		assert_eq(RobotDesign.set_part(fleet, "scoopie", slot, str(SET[slot])), "")
	assert_almost_eq(bot.speed, before * 1.05, 0.0001, "at once, not after a reload")
	assert_eq(RobotDesign.set_part(fleet, "scoopie", "head", ""), "")
	assert_almost_eq(bot.speed, before, 0.0001, "and back when a part comes off")


func test_a_flat_robot_gets_the_perk_once() -> void:
	var r := Robot.new()
	r.type_id = "scoopie"
	r.robot_name = "Tester-01"
	add_child_autofree(r)
	var speed: float = r.stat("speed")
	GameState.flags["robot_designs"] = {"scoopie": {"parts": SET.duplicate()}}
	RobotDesign.apply(r)
	assert_almost_eq(r.stat("speed"), speed * 1.05, 0.0001)
	await get_tree().process_frame  # the old model goes before GUT counts nodes


func test_the_locker_says_what_the_set_gives() -> void:
	var kinds := {"scoopie": tr("All three Settler parts fitted: +5% speed, +6% work."),
		"haulbug": tr("All three Settler parts fitted: +%d%% speed.") % 5}  # a Haul Bug has no work stat
	for kind: String in kinds:
		var said: int = 0
		for row: Dictionary in LockerEditors.bot_rows(null, kind):
			if str(row["id"]) == "part_maker_shell":
				said += 1
				assert_string_contains(str(row["desc"]), str(kinds[kind]))
		assert_eq(said, 1, kind)


# --- Holo Halos -----------------------------------------------------------------------------------

func test_the_holo_halo_turns_on_the_round_world(whole_fleet: bool = use_parameters([true, false])) -> void:
	if whole_fleet:
		GameState.flags["livery"] = "livery_halo"
	else:
		GameState.flags["robot_designs"] = {"scoopie": {"livery": "livery_halo"}}
	var fleet := _fleet()
	var bot := fleet.crew.robots()[0]["bot"] as SphereBot
	assert_not_null(bot)
	if bot == null:
		return
	RobotDesign.dress_sphere(bot, null, "scoopie", 1)
	var halo := bot.get_node_or_null("Livery/Halo") as Node3D
	assert_not_null(halo, "the robot wears its halo")
	if halo == null:
		return
	Liveries.animate(fleet, 1.0)
	var at: float = halo.rotation.y
	Liveries.animate(fleet, 2.0)
	assert_almost_eq(wrapf(halo.rotation.y - at, -PI, PI), 1.1, 0.01, "\"A turning hologram halo on each robot.\"")


# --- Achievements ---------------------------------------------------------------------------------

## "Build 5 different kinds of robot." stood over a counter that wants all 11.
func test_an_achievement_asks_for_the_number_it_names() -> void:
	var re := RegEx.create_from_string("(\\d[\\d,]*) different")
	var texts: Array[String] = []
	for a: Dictionary in Economy.read_json("res://data/achievements.json")["achievements"]:
		var m := re.search(str(a.get("desc", "")))
		if m != null:
			assert_eq(int(m.get_string(1).replace(",", "")), int(a["cond"]["target"]), str(a["id"]))
		if str(a["id"]) in ["robot_types", "landmarks_all"]:
			texts.append(str(a["desc"]))
	assert_eq(texts, ["Build every kind of robot.", "Visit every kind of landmark."] as Array[String])
	# tools/polish_words.py writes this list's "new" texts back into data/ after a merge.
	for edit: Dictionary in Economy.read_json("res://tools/words/polish/english-collect.json").get("english", []):
		assert_false(str(edit["old"]) in texts, "the word list keeps \"%s\"" % edit["old"])


# --- Wildlife visits ------------------------------------------------------------------------------

func test_wildlife_visits_go_on_after_the_next_landing() -> void:
	var ground := {"junk_hexes": 0, "planted": 40, "robots": 6, "max_hex_level": 5}
	CradleMode.profile = {}
	GameState.flags["photo_taught"] = true
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile = JSON.parse_string(JSON.stringify(CradleMode.profile))
	GameState.flags = {}
	assert_false(WorldEvents.eligible_ids(ground.merged({"flags": GameState.flags}))["wildlife_visit"])
	CradleMode.LockerItems.restore(CradleMode.profile, GameState.flags, GameState.stats)
	assert_true(WorldEvents.eligible_ids(ground.merged({"flags": GameState.flags}))["wildlife_visit"],
		"a player who can take photos need not learn it again on every planet")
