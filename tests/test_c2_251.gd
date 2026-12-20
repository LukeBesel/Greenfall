extends GutTest
## C251-C255 (Claude 2, Fable lane): campaign dependency proof. See docs/claude2/C251.md.

const Dep := preload("res://tools/claude2/c251/campaign_dep.gd")

var _profile: Dictionary
var _flags: Dictionary
var _cur: Dictionary
var _orbit: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _upg: Dictionary
var _persist: bool
var _cfg: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_orbit = GameState.orbit
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world.duplicate(true)
	_upg = GameState.upgrades.duplicate(true)
	_persist = CradleMode.persist
	_cfg = Homeward.cfg().duplicate(true)
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.currencies = _cur
	GameState.orbit = _orbit
	GameState.stats = _stats
	GameState.world = _world
	GameState.upgrades = _upg
	CradleMode.persist = _persist
	Homeward._cfg = _cfg
	Homeward.hud_override = -1.0


func _graph(opts: Dictionary = {}) -> RefCounted:
	var g := Dep.new()
	g.build(opts)
	return g


# --- C251 ---------------------------------------------------------------------------------------

func test_c251_graph_builds_and_reaches_the_ending() -> void:
	var g := _graph()
	var c: Dictionary = g.closure()
	print("[c251] rules=%d atoms=%d derived=%d rounds=%d" % [g.rules.size(), g.by_give.size(), c["have"].size(), int(c["have"].get("done", -1))])
	print("[c251] assumptions: %s" % str(g.assumptions()))
	if OS.get_environment("C251_DUMP") != "":
		for l: String in g.dump():
			print("[c251-rule] " + l)
	assert_true(c["have"].has("done"), "the ending is derivable from a fresh save")
	for r: Dictionary in g.rules:
		assert_true(c["fired"].has(r["id"]), "every rule can fire: %s" % r["id"])


## Every rule that every proof of `goal` needs: without it the goal is lost.
func _mandatory(g: RefCounted, goal: String, off: Array) -> Array:
	var out: Array = []
	var fired: Dictionary = g.closure(off)["fired"]
	for r: Dictionary in g.rules:
		if not fired.has(r["id"]) or (r["gives"] as Array).is_empty():
			continue
		if not g.closure(off + [r["id"]])["have"].has(goal):
			out.append(r["id"])
	return out


func test_c251_the_card_order_is_a_hard_gate_for_the_first_rocket() -> void:
	var g := _graph()
	var must: Array = _mandatory(g, "done", [])
	print("[c251] mandatory rules for the ending (%d): %s" % [must.size(), str(must)])
	# The Shuttle is listed only by the card step's sets_flag, and the card is one step at a time:
	# every tutorial step before "shuttle" is a prerequisite of leaving Verdance.
	for id: String in ["step:dump3", "step:compartment", "step:baler", "step:power", "step:tower", "step:glim", "step:hex", "step:bench2",
			"step:robot", "step:hex3", "step:robot2", "step:hex10", "step:haul", "step:base2", "step:hub_fly_2", "step:hub_wake_2",
			"flag:shuttle_plans<-step:shuttle", "build:shuttle", "build:glim", "drive>=5", "drive>=6", "drive>=7"]:
		assert_has(must, id)
	# Later card steps are guidance only.
	for id: String in ["step:tower2", "step:research1", "step:hex20", "step:base3"]:
		assert_does_not_have(must, id)
	# Production: the far pad's rocket spot reads the flag alone.
	var base: int = FarYard.rocket_base("verdance")
	GameState.flags = {"verdance_repair_route": true}
	HubPlan.state(base)["woken"] = true
	GameState.flags["rocket_piece_repair"] = true
	assert_false(FarYard.rocket_wanted("verdance", base), "Garden Row awake with its coil: still no rocket spot without the card step")
	GameState.flags["shuttle_plans"] = true
	assert_true(FarYard.rocket_wanted("verdance", base))


## Who writes a flag in the game's own code (not tests, tools or addons): "file:line" list.
func _writers(flag: String) -> Array:
	var out: Array = []
	var dirs: Array = ["res://autoload", "res://automation", "res://core", "res://planet", "res://player", "res://robots", "res://scenes", "res://story", "res://systems", "res://ui", "res://fauna", "res://plants"]
	var pats: Array = ["flags[\"%s\"] = " % flag, "flags.%s = " % flag]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		var da := DirAccess.open(d)
		if da == null:
			continue
		for sub: String in da.get_directories():
			dirs.append(d + "/" + sub)
		for f: String in da.get_files():
			if not f.ends_with(".gd"):
				continue
			var lines: PackedStringArray = FileAccess.get_file_as_string(d + "/" + f).split("\n")
			for i: int in lines.size():
				for p: String in pats:
					if lines[i].contains(p):
						out.append("%s/%s:%d" % [d.trim_prefix("res://"), f, i + 1])
	out.sort()
	return out


func test_c251_gating_flags_have_the_writers_the_graph_assumes() -> void:
	# Flags only the card writes (data sets_flag -> story/objectives.gd _refresh): no literal writer.
	assert_eq(_writers("shuttle_plans"), [], "only the card's sets_flag lists the Shuttle")
	assert_eq(_writers("haul_requested"), [])
	var src: String = FileAccess.get_file_as_string("res://story/objectives.gd")
	assert_true(src.contains("GameState.flags[sf] = true"), "the sets_flag writer is still there")
	for w: String in _writers("glim_ready"):
		assert_true(w.begins_with("systems/glim/glim_director.gd"), w)
	assert_eq(_writers("verdance_repair_route").size(), 1, "one writer: a fresh Verdance globe (scenes/slice_orbit.gd)")
	for w: String in _writers("rocket_frame_bent"):
		assert_true(w.begins_with("planet/sites/hub_hop.gd"), w)
	for w: String in _writers("home_last_seed"):
		assert_true(w.begins_with("systems/homeward_director.gd"), w)
	print("[c251] writers glim_ready=%s repair_route=%s bent=%s last_seed=%s first_sprout=%s" % [str(_writers("glim_ready")),
		str(_writers("verdance_repair_route")), str(_writers("rocket_frame_bent")), str(_writers("home_last_seed")), str(_writers("first_sprout"))])


# --- C252 ---------------------------------------------------------------------------------------

func test_c252_no_cycle_opens_when_optional_dialogue_is_skipped() -> void:
	var g := _graph()
	var cyc: Array = g.cycles()
	print("[c252] cycles in the prerequisite graph: %d" % cyc.size())
	for c: Array in cyc:
		print("[c252]   cycle(%d): %s" % [c.size(), str(c)])
	var talk: Array = g.tagged("talk")
	print("[c252] talk rules (%d): %s" % [talk.size(), str(talk)])
	var all_have: Dictionary = g.closure()["have"]
	var quiet: Dictionary = g.closure(["tag:talk"])["have"]
	var lost: Array = []
	for a: String in all_have:
		if not quiet.has(a):
			lost.append(a)
	print("[c252] atoms lost with every talk rule skipped: %s" % str(lost))
	assert_eq(lost, [], "nothing depends on a line, film or card moment alone")
	for t: String in talk:
		assert_true(g.closure([t])["have"].has("done"), "ending reachable with %s skipped" % t)
	# Every cycle has a way in that is not a line: all its atoms stay derivable without talk.
	for c: Array in cyc:
		for a: String in c:
			assert_true(quiet.has(a), "cycle atom %s is entered without dialogue" % a)
	# The oracle has teeth: leave the Haul Bug plans only their "already owns one" door and the
	# cycle haulbug -> plans -> haulbug is reported, with the ending lost.
	var only_owned: Array = []
	for r: Dictionary in g.rules:
		if str(r["id"]).begins_with("research:haul_rig<-") and not ("robot:haulbug>=1" in r["needs"]):
			only_owned.append(r["id"])
	assert_false(g.closure(only_owned)["have"].has("done"))
	var why: Dictionary = g.explain("done", only_owned)
	print("[c252] injected: dry=%s ring(%d) has haul_rig=%s" % [str(why["dry"]), why["ring"].size(), str("research:haul_rig" in why["ring"])])
	assert_has(why["ring"], "research:haul_rig")
	assert_has(why["ring"], "robot:haulbug>=1")
	assert_eq(why["dry"], [], "a pure cycle: nothing is simply missing")


func test_c252_production_doors_that_break_each_cycle_need_no_dialogue() -> void:
	# Haul Bug plans: time and hexes alone, no step flag, no robot owned, WREN never heard.
	GameState.flags = {"first_robot_t": 0.0}
	Research.grant("salvage_logic")
	GameState.stats["time_played"] = 420.0
	GameState.stats["hexes_cleaned"] = 4.0
	assert_true(Research.story_ready("haul_rig", null), "the `when` door")
	GameState.stats["time_played"] = 419.0
	assert_false(Research.story_ready("haul_rig", null))
	GameState.flags["haul_requested"] = true
	assert_true(Research.story_ready("haul_rig", null), "the card step's door")
	assert_has(Research.check_story(null), "haul_rig")
	assert_true(Research.robot_unlocked("haulbug") and bool(GameState.flags.get("haul_rig", false)), "granted with no line spoken")
	# The card: with no radio at all the brief reveals it at once.
	var o := Objectives.new()
	o._play_brief()
	assert_true(o.revealed and bool(GameState.flags.get("onboard_brief", false)), "no WREN: the card still starts")
	o.free()
	# The bent frame: only a first flight to an unseen, sleeping Gantry Works bends it, and its wake mends it.
	var base: int = FarYard.rocket_base("verdance")
	var gantry: int = -1
	for e: Dictionary in HubPlan.entries("verdance"):
		if str(e.get("id", "")) == "gantry_works":
			gantry = int(e["site"])
	HubPlan.state(base)["woken"] = true
	assert_true(HubHop.first_diversion("verdance", base, gantry))
	HubPlan.state(gantry)["seen"] = true
	assert_false(HubHop.first_diversion("verdance", base, gantry), "a walker who saw Gantry first is never diverted")
	HubPlan.state(gantry)["seen"] = false
	GameState.flags["rocket_frame_bent"] = true
	HubPlan.wake("verdance", gantry)
	assert_false(GameState.flags.has("rocket_frame_bent"), "the wake mends the frame")
	assert_false(HubHop.first_diversion("verdance", base, gantry), "and it cannot bend again")
	# A walker with two side towns awake is at the Mk I supply limit, and the lift coil's base is exempt.
	GameState.flags = {"rocket_tier": 1}
	GameState.orbit = {}
	var side: Array = []
	for e: Dictionary in HubPlan.entries("verdance"):
		if not HubPlan.is_main("verdance", int(e["site"])) and side.size() < 2:
			side.append(int(e["site"]))
			HubPlan.state(int(e["site"]))["woken"] = true
	assert_true(HubPlan.at_limit("verdance"), "two side towns: Mk I is full")
	assert_false(Hub.rocket_built())
	var src: String = FileAccess.get_file_as_string("res://planet/sites/hub_purpose.gd")
	assert_true(src.contains("return HubPlan.at_limit(planet) and not (i == FarYard.rocket_base(planet) and not Hub.rocket_built())"),
		"needs_supply_upgrade still exempts the first-rocket base: no 'rocket needs upgrade, upgrade needs rocket' cycle")
	assert_eq(RocketTiers.blocker(), TranslationServer.translate("Build the rocket"), "the upgrade itself waits for the hull")


func test_c252_the_ending_needs_no_exit_scene() -> void:
	# Every exit beat skipped (never spoken): restored worlds still count as given, and Mk VII opens.
	var p := CradleMode.default_profile()
	p["worlds"][0]["index"] = 0
	CradleMode.profile = p
	GameState.flags = {}
	var s: Dictionary = Homeward.state()
	for k: int in Homeward.planets().size():
		(s["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = 1.0
	s["drive"] = 6
	assert_eq((s["beats"] as Array).size(), 0)
	assert_true(StoryArc.full(), "meters full with no beat on record")
	assert_eq(Homeward.drive_blocker(true), "")
	assert_ne(Homeward.drive_blocker(false), "", "only at the Landing Yard")
