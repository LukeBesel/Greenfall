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
		# orbit_sites.gd: the --orbit-home dev hook (DevHooks), not a player path.
		assert_true(w.begins_with("systems/homeward_director.gd") or w.begins_with("planet/sites/orbit_sites.gd"), w)
	var dev: String = FileAccess.get_file_as_string("res://planet/sites/orbit_sites.gd")
	assert_true(dev.contains("if DevHooks.has(\"orbit-home\"):"), "the other home_last_seed writer sits behind a dev hook")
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


# --- C253 ---------------------------------------------------------------------------------------
# "Historical gate credit": what an older profile already holds (stored clean share at or past a
# leave gate, a drive tier, a visited planet). "Required tool": the four planet tools
# (data/homeward.json tech), the rocket (the Shuttle build), the drives, the five rocket pieces.

const LOCAL_GATES: Array = [0.15, 0.25, 0.35, 0.45]  # the local 15/25/35/45% gates, a fixture only


func _set_gates(g: Array) -> void:
	for k: int in g.size():
		((Homeward.cfg()["planets"] as Array)[k]["leave"] as Dictionary)["pct"] = float(g[k])


func _gate(k: int) -> float:
	return Homeward.leave_pct(k)


## A profile with planets 0..visited-1 on record, Lumi on Verdance, on an older globe (no flags).
func _profile_of(pcts: Array, drive: int, visited: int, legacy: bool, techs: Array = [], beats: Array = []) -> void:
	var p: Dictionary = CradleMode.default_profile()
	for k: int in range(1, visited):
		var d: Dictionary = Homeward.planet_def(k)
		(p["worlds"] as Array).append({"index": k, "planet": str(d["id"]), "seed": int(d["seed"]), "name": str(d["name"]), "type": str(d["type"]), "slot": k})
	var pct: Dictionary = {}
	for k: int in pcts.size():
		pct[str(Homeward.planet_def(k)["id"])] = float(pcts[k])
	var src: Dictionary = {"pct": pct, "drive": drive, "techs": techs.duplicate(), "beats": beats.duplicate()}
	if not legacy:
		src["whole_cells"] = true
	p["homeward"] = Homeward.sanitize(src)
	CradleMode.profile = p


## Independent oracle for sanitize: the credit a stored share ends up as.
func _credit(k: int, v: float, legacy: bool) -> float:
	var g: float = _gate(k)
	return maxf(v, g) if legacy and g > 0.0 and v >= g - 0.0001 else v


func test_c253_stored_credit_grants_a_tool_only_at_its_threshold() -> void:
	var checked: int = 0
	var early: Array = []
	for fixture: String in ["pinned", "local"]:
		if fixture == "local":
			_set_gates(LOCAL_GATES)
		for t: Dictionary in Homeward.tech_defs():
			var k: int = Homeward.planet_index(str(t["planet"]))
			var at: float = float(t["at"])
			for legacy: bool in [false, true]:
				for thr: float in [at, _gate(k) if _gate(k) > 0.0 else at]:
					for d: float in [-0.0002, -0.000101, -0.0000999, -0.00000001, -0.00000000001, 0.0, 0.0001]:
						var v: float = thr + d
						var pcts: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
						pcts[k] = v
						_profile_of(pcts, 0, 1, legacy)
						var want: bool = v >= at - (0.0001 if legacy else 1e-10)
						assert_eq(Homeward.has_tech(str(t["id"])), want, "%s %s legacy=%s share=%.12f" % [fixture, t["id"], legacy, v])
						assert_almost_eq(Homeward.stored_pct(k), _credit(k, v, legacy), 1e-12)
						assert_eq(Homeward.techs().size(), 1 if want else 0, "no other tool comes with it")
						if want and v < at - 1e-9:  # below the threshold by more than float noise (SHARE_EPS)
							early.append("%s/%s/legacy=%s/%.7f" % [fixture, t["id"], legacy, v])
						checked += 1
	print("[c253] sanitize threshold cases=%d; tool granted below its `at` (%d): %s" % [checked, early.size(), str(early)])
	for e: String in early:
		assert_true(e.contains("legacy=true"), "only a legacy profile gets the 0.0001 slack: %s" % e)


## Joint model check on production predicates. States: 4 share levels per planet (0, just under its
## gate, its gate, 100%) ^ 5 planets x drive {0,5,6} x planets on record {1..5} x legacy x 2 gate
## fixtures. Older globe (no repair-route flag), Lumi on Verdance, funds for any drive.
func test_c253_gate_credit_never_opens_a_new_planet_or_a_drive_without_its_tool() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e10))
	GameState.add_currency("parts", BigNum.from_float(1.0e7))
	var n: int = Homeward.planets().size()
	var states: int = 0
	var flights: int = 0
	var return_no_drive: int = 0
	var new_open: int = 0
	var drive_open: int = 0
	var bad: Array = []
	var t0: int = Time.get_ticks_msec()
	for fixture: String in ["pinned", "local"]:
		if fixture == "local":
			_set_gates(LOCAL_GATES)
		var lv: Array = []
		for k: int in n:
			var g: float = _gate(k) if _gate(k) > 0.0 else float(Homeward.cfg().get("chart_at", 0.5))
			lv.append([0.0, g - 0.00005, g, 1.0])
		for code: int in 1024:
			var pcts: Array = []
			var c: int = code
			for k: int in n:
				pcts.append(lv[k][c % 4])
				c /= 4
			for drive: int in [0, 5, 6]:
				for visited: int in range(1, n + 1):
					for legacy: bool in [false, true]:
						_profile_of(pcts, drive, visited, legacy)
						states += 1
						var share: Array = []
						for k: int in n:
							share.append(_credit(k, pcts[k], legacy))
							if absf(Homeward.clean_share(k) - float(share[k])) > 1e-12:
								bad.append("share %s k=%d" % [str(pcts), k])
						var disc: bool = true
						for k: int in range(1, n):
							var gk: float = _gate(k - 1)
							var been: bool = k < visited
							var charted: bool = float(share[k - 1]) >= (gk if gk > 0.0 else float(Homeward.cfg().get("chart_at", 0.5))) - 1e-10
							var want_flight: bool = been or (drive >= int(Homeward.planet_def(k)["nav"]) and charted)
							disc = disc and (been or float(share[k - 1]) >= minf(float(Homeward.cfg().get("discover_at", 0.25)), gk if gk > 0.0 else 1.0) - 1e-10)
							var got_flight: bool = Homeward.flight_blocker(k) == ""
							var got_launch: bool = SystemMap.launch_blocker(null, k) == "" and Homeward.first_launch_allowed(k)
							flights += 1
							if got_flight != want_flight or got_launch != (want_flight and disc):
								bad.append("flight %s %s drive=%d visited=%d legacy=%s k=%d got=%s/%s want=%s/%s" % [fixture, str(pcts), drive, visited, legacy, k, got_flight, got_launch, want_flight, want_flight and disc])
							if got_flight and been and drive < int(Homeward.planet_def(k)["nav"]):
								return_no_drive += 1
							if got_flight and not been:
								new_open += 1
						# The next drive.
						var want_drive: bool
						if drive == 0:
							want_drive = float(share[0]) >= _gate(0) - 1e-10
						elif drive == 5:
							want_drive = float(share[2]) >= _gate(2) - 1e-10
						else:
							want_drive = true
							for k: int in n:
								want_drive = want_drive and float(share[k]) >= 1.0
						var got_drive: bool = Homeward.drive_blocker(true) == ""
						if got_drive != want_drive:
							bad.append("drive %s %s drive=%d visited=%d legacy=%s got=%s (%s)" % [fixture, str(pcts), drive, visited, legacy, got_drive, Homeward.drive_blocker(true)])
						if got_drive:
							drive_open += 1
							if drive == 6:
								for t: Dictionary in Homeward.tech_defs():
									if not Homeward.has_tech(str(t["id"])):
										bad.append("Mk VII without %s: %s" % [t["id"], str(pcts)])
	print("[c253] states=%d flight checks=%d new-planet opens=%d return flights below the planet's drive=%d drive opens=%d mismatches=%d ms=%d" % [
		states, flights, new_open, return_no_drive, drive_open, bad.size(), Time.get_ticks_msec() - t0])
	for b: String in bad.slice(0, 12):
		print("[c253]   MISMATCH " + b)
	assert_eq(bad.size(), 0, "production agrees with the oracle: a new planet needs its drive and its chart; Mk VII needs every tool")
	assert_gt(return_no_drive, 0, "a planet on record keeps its route below its drive tier (flight_blocker: world_of(k) >= 0)")


## Stored credit above a cap stays, but can only grow past the cap with the tool.
func test_c253_credit_cannot_cross_a_tool_cap() -> void:
	var n: int = Homeward.planets().size()
	var lv: Array = [0.0, 0.3, 0.7, 0.93, 1.0]
	var calls: int = 0
	var kept_above_cap: int = 0
	var bad: int = 0
	for code: int in 3125:
		var pcts: Array = []
		var c: int = code
		for k: int in n:
			pcts.append(lv[c % 5])
			c /= 5
		for cur: int in n:
			_profile_of(pcts, 6, n, false)
			CradleMode.profile["current"] = cur
			var cap: float = 1.0
			for pair: Variant in Homeward.planet_def(cur).get("needs_tech", []):
				var src: int = Homeward.planet_index(str(Homeward.tech_def(str(pair[0]))["planet"]))
				if float(pcts[src]) < float(Homeward.tech_def(str(pair[0]))["at"]):
					cap = minf(cap, float(pair[1]))
			var before: float = Homeward.stored_pct(cur)
			Homeward.store_current(1.0)
			var after: float = Homeward.stored_pct(cur)
			calls += 1
			if before > cap:
				kept_above_cap += 1
			if absf(after - maxf(before, cap)) > 1e-12:
				bad += 1
				if bad < 6:
					print("[c253]   CAP %s cur=%d before=%f after=%f cap=%f" % [str(pcts), cur, before, after, cap])
	print("[c253] store_current(1.0) calls=%d, credit already above the cap (kept, not raised)=%d, mismatches=%d" % [calls, kept_above_cap, bad])
	assert_eq(bad, 0, "a full survey lands on max(old credit, tool cap), never past it")


## Under raised local gates an Ochre share between the old and the new gate loses the chart to a
## planet not yet on record, although the exit beat (the gate passed once) is on record.
func test_c253_raised_gates_drop_a_chart_already_earned() -> void:
	var beats: Array = [StoryArc.exit_beat(0), StoryArc.exit_beat(1)]
	_profile_of([0.15, 0.2, 0.0, 0.0, 0.0], 5, 2, false, [], beats)
	assert_eq(Homeward.flight_blocker(2), "", "pinned gates: Ochre at 20% has charted Tidewell")
	assert_true(StoryArc.given(1), "and Ochre's fuel and power are in the meters")
	_set_gates(LOCAL_GATES)
	_profile_of([0.15, 0.2, 0.0, 0.0, 0.0], 5, 2, false, [], beats)
	var why: String = Homeward.flight_blocker(2)
	print("[c253] local gates, Ochre 20%%, exit beat on record, Tidewell not on record: flight_blocker(2)=%s given(1)=%s discovered(2)=%s" % [why, StoryArc.given(1), Homeward.discovered(2)])
	var fixed: bool = FileAccess.get_file_as_string("res://systems/homeward.gd").contains("  # [c253]\n")
	if fixed:
		assert_eq(why, "", "with the proposed change the recorded exit beat keeps the chart")
	else:
		assert_ne(why, "", "FINDING (local-gate fixture only): the chart is gone while the beat and the meters stay")
	assert_true(StoryArc.given(1))
	# The same for a drive: Tidewell at 20% with its exit beat on record, Mk VI not bought yet.
	GameState.add_currency("cubes", BigNum.from_float(1.0e10))
	GameState.add_currency("parts", BigNum.from_float(1.0e7))
	_profile_of([0.15, 0.25, 0.2, 0.0, 0.0], 5, 3, false, [], beats + [StoryArc.exit_beat(2)])
	var why6: String = Homeward.drive_blocker()
	print("[c253] local gates, Tidewell 20%%, exit beat on record, Mk V: drive_blocker()=%s" % why6)
	if FileAccess.get_file_as_string("res://systems/homeward.gd").contains("# [c253-drive]"):
		assert_eq(why6, "", "with the proposed change the recorded exit beat keeps Mk VI open")
	else:
		assert_ne(why6, "", "FINDING (local-gate fixture only): Mk VI closes again")
	_set_gates([0.15, 0.15, 0.15, 0.15])
	_profile_of([0.15, 0.25, 0.2, 0.0, 0.0], 5, 3, false, [], beats + [StoryArc.exit_beat(2)])
	assert_eq(Homeward.drive_blocker(), "", "pinned gates: Mk VI is open at Tidewell 20%")
	_set_gates(LOCAL_GATES)
	# Once on record, the planet stays open either way.
	_profile_of([0.15, 0.2, 0.0, 0.0, 0.0], 5, 3, false, [], beats)
	assert_eq(Homeward.flight_blocker(2), "")


## The graph's view: which fresh-save prerequisites of the ending an older profile no longer needs.
func test_c253_history_removes_only_what_production_waives() -> void:
	var g0 := _graph()
	var m0: Array = _mandatory(g0, "done", [])
	var tools: Array = []
	for id: String in m0:
		if id.begins_with("tech:") or id.begins_with("drive>=") or id in ["build:shuttle", "rocket", "repairs:verdance"] or id.begins_with("rocket_tier"):
			tools.append(id)
	print("[c253] fresh save: %d mandatory rules, tools among them: %s" % [m0.size(), str(tools)])
	var cases: Dictionary = {
		"older globe (no repair route)": {},
		"Mk V on record, Ochre never flown": {"drive": 5},
		"Ochre on record": {"drive": 5, "visited": ["ochre"]},
		"Verdance 100% on record": {"stored": {"verdance": 1.0}},
		"Ochre past its gate, 20%": {"drive": 5, "visited": ["ochre"], "stored": {"verdance": 0.15, "ochre": 0.2}},
		"all five at 100%, Mk VI": {"drive": 6, "visited": ["ochre", "tidewell", "rime", "anvil"], "stored": {"verdance": 1.0, "ochre": 1.0, "tidewell": 1.0, "rime": 1.0, "anvil": 1.0}},
	}
	for name: String in cases:
		var g := _graph({"repair_route": false})
		g.add_history(cases[name])
		var c: Dictionary = g.closure()
		assert_true(c["have"].has("done"), name)
		var m: Array = _mandatory(g, "done", [])
		var waived: Array = []
		for id: String in tools:
			if not (id in m):
				waived.append(id)
		var techs_had: Array = []
		for t: Dictionary in Homeward.tech_defs():
			if c["have"].has("tech:%s" % t["id"]):
				techs_had.append(t["id"])
		print("[c253] %s: mandatory=%d, tool rules no longer needed: %s; tools still derived=%d/4" % [name, m.size(), str(waived), techs_had.size()])
		assert_eq(techs_had.size(), 4, "every tool is still on the way to the ending (%s)" % name)
		if name == "older globe (no repair route)":
			# repairs:verdance is still a rule there, but an empty one (first_repair_route() false).
			assert_eq((g.rule("repairs:verdance")["needs"] as Array), ["start"])
			assert_eq(waived, ["rocket_tier>=1", "rocket_tier>=2", "rocket_tier>=3"], "an older globe waives the workshop receipts (and so the rocket refits that reach them), nothing else")
			assert_has(m, "build:shuttle")
			assert_has(m, "rocket")
			assert_has(m, "drive>=5")
		if name == "Verdance 100% on record":
			assert_has(waived, "tech:deep_drill", "only Verdance needs the drill: with Verdance's 100% on record it gates nothing")
			for id: String in ["tech:tide_pump", "tech:cryo_beacon", "tech:heat_core", "build:shuttle", "rocket", "drive>=5", "drive>=6", "drive>=7"]:
				assert_has(m, id)


# --- C254 ---------------------------------------------------------------------------------------
# "Shortest": the fewest player actions (rules with act: a build, a purchase, a wake, a flight, a
# clean level, a refit). "Without optional rewards": every rule tagged reward (hub gifts, goal
# rewards) is off. Lower bound: the act rules no proof can do without. Upper bound: slice().

const NO_REWARDS: Array = ["tag:reward"]


func _acts(g: RefCounted, ids: Array) -> Array:
	var out: Array = []
	for id: String in ids:
		if bool(g.rule(id)["act"]):
			out.append(id)
	return out


func test_c254_shortest_route_to_the_ending_without_optional_rewards() -> void:
	for opts: Dictionary in [{"repair_route": true, "walk": true}, {"repair_route": true, "walk": false}, {"repair_route": false, "walk": true}]:
		var g := _graph(opts)
		var t0: int = Time.get_ticks_msec()
		assert_true(g.closure(NO_REWARDS)["have"].has("done"), "the ending needs no optional reward (%s)" % str(opts))
		var lost: Array = []
		var all_have: Dictionary = g.closure()["have"]
		var bare: Dictionary = g.closure(NO_REWARDS)["have"]
		for a: String in all_have:
			if not bare.has(a) and not a.begins_with("gift:") and not a.begins_with("goal:"):
				lost.append(a)
		lost.sort()
		var must: Array = _mandatory(g, "done", NO_REWARDS)
		var lower: Array = _acts(g, must)
		var s: Dictionary = g.slice("done", NO_REWARDS)
		var only: Dictionary = s["set"]
		assert_true(g.closure([], only)["have"].has("done"), "the witness rules alone derive the ending")
		for id: String in s["rules"]:
			assert_false("reward" in g.rule(id)["tags"], "no reward rule in the witness: %s" % id)
		for id: String in must:
			assert_has(s["rules"], id, "a mandatory rule is in every proof")
		var extra: Array = []
		for id: String in _acts(g, s["rules"]):
			if not (id in lower):
				extra.append(id)
		# Each extra action must be one of several ways to get something: removing it alone keeps the ending.
		print("[c254] %s: rules=%d witness rules=%d actions: lower bound=%d, witness=%d, not mandatory (%d): %s; atoms only a reward gives: %s; ms=%d" % [
			str(opts), g.rules.size(), s["rules"].size(), lower.size(), int(s["cost"]), extra.size(), str(extra), str(lost), Time.get_ticks_msec() - t0])
		assert_gte(int(s["cost"]), lower.size())
		# A tighter lower bound: atoms the ending cannot do without whose every producer is a player
		# action. Each costs at least one action; producers are counted once (disjoint sets only).
		var used: Dictionary = {}
		var forced: Array = []
		for a: String in g.by_give:
			var prods: Array = []
			var all_act: bool = true
			for ri: int in g.by_give[a]:
				var r: Dictionary = g.rules[ri]
				if Dep._is_off(r, NO_REWARDS):
					continue
				prods.append(r["id"])
				all_act = all_act and bool(r["act"])
			if prods.is_empty() or not all_act:
				continue
			var clash: bool = false
			for id: String in prods:
				clash = clash or used.has(id)
			if clash or g.closure(NO_REWARDS + prods)["have"].has("done"):
				continue
			for id: String in prods:
				used[id] = true
			forced.append(a)
		var gap: Array = []
		for id: String in _acts(g, s["rules"]):
			if not used.has(id):
				gap.append(id)
		print("[c254] %s: atoms that force an action (disjoint producers)=%d, witness actions=%d, witness actions outside them: %s" % [str(opts), forced.size(), int(s["cost"]), str(gap)])
		assert_lte(forced.size(), int(s["cost"]))
		g.budget_ms = 20000
		var t1: int = Time.get_ticks_msec()
		var m: Dictionary = g.min_proof("done", NO_REWARDS)
		print("[c254] %s: branch and bound: cost=%d leaves=%d timed_out=%s ms=%d" % [str(opts), int(m["cost"]), int(m["leaves"]), g.timed_out, Time.get_ticks_msec() - t1])
		if int(m["cost"]) >= 0:
			assert_gte(int(m["cost"]), lower.size())
			if not g.timed_out:
				assert_lte(int(m["cost"]), int(s["cost"]), "the search is never worse than the slice")
		if opts == {"repair_route": true, "walk": true}:
			print("[c254] witness, actions in firing order: %s" % str(_acts(g, s["rules"])))
			var free: Array = []
			for id: String in s["rules"]:
				if not bool(g.rule(id)["act"]):
					free.append(id)
			print("[c254] witness, rules that are not actions: %s" % str(free))


func test_c254_optional_rewards_are_not_on_the_route() -> void:
	var g := _graph()
	var rewards: Array = g.tagged("reward")
	var must: Array = _mandatory(g, "done", [])
	var on_route: Array = []
	for id: String in rewards:
		if id in must:
			on_route.append(id)
	print("[c254] reward rules=%d, mandatory for the ending=%s" % [rewards.size(), str(on_route)])
	assert_eq(on_route, [], "no gift or goal reward is a prerequisite of the ending")
	# What each gift is the only source of, if anything.
	for id: String in rewards:
		var have: Dictionary = g.closure([id])["have"]
		var only_here: Array = []
		for a: String in g.rule(id)["gives"]:
			if not have.has(a) and not a.begins_with("gift:") and not a.begins_with("goal:"):
				only_here.append(a)
		if not only_here.is_empty():
			print("[c254]   %s is the only source of %s" % [id, str(only_here)])


# --- C255 ---------------------------------------------------------------------------------------

## The system leg of the witness, replayed as forced state on the production predicates: each
## flight and each drive is shut one step before its prerequisites and open with them.
func test_c255_system_leg_of_the_witness_on_production_predicates() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e10))
	GameState.add_currency("parts", BigNum.from_float(1.0e7))
	var n: int = Homeward.planets().size()
	var g := _graph({"repair_route": false})
	var s: Dictionary = g.slice("done", NO_REWARDS)
	var steps: Array = []
	for id: String in s["rules"]:
		if str(id).begins_with("visited:") or str(id).begins_with("drive>="):
			steps.append(id)
	print("[c255] system leg of the witness: %s" % str(steps))
	var checked: int = 0
	var pcts: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var drive: int = 0
	var visited: int = 1
	var shut: Array = []
	for id: String in steps:
		if id == "visited:verdance":
			continue
		var r: Dictionary = g.rule(id)
		# One step short: the state so far, without this rule's clean-share needs.
		_profile_of(pcts, drive, visited, false)
		var before: String = Homeward.drive_blocker(true) if id.begins_with("drive>=") else Homeward.flight_blocker(visited)
		for need: String in r["needs"]:
			if str(need).begins_with("clean:"):
				var pid: String = need.get_slice(":", 1).get_slice(">", 0)
				var k: int = Homeward.planet_index(pid)
				pcts[k] = maxf(float(pcts[k]), float(int(need.get_slice("=", 1))) / 1000.0)
			if need == "all_restored" or need == "meter_full":
				for k: int in n:
					pcts[k] = 1.0
		_profile_of(pcts, drive, visited, false)
		var after: String = Homeward.drive_blocker(true) if id.begins_with("drive>=") else Homeward.flight_blocker(visited)
		checked += 1
		if before != "":
			shut.append(id)
		assert_eq(after, "", "%s is open once the graph's needs hold (pcts=%s drive=%d visited=%d): %s" % [id, str(pcts), drive, visited, after])
		if id.begins_with("drive>="):
			drive = int(id.get_slice("=", 1))
		else:
			visited += 1
	print("[c255] steps checked=%d; shut one step earlier=%s; end state pcts=%s drive=%d visited=%d" % [checked, str(shut), str(pcts), drive, visited])
	assert_eq(drive, 7)
	assert_eq(visited, n)
	_profile_of(pcts, 6, n, false)
	assert_true(StoryArc.full(), "meters full at the end of the witness with no exit beat on record")
	for t: Dictionary in Homeward.tech_defs():
		assert_true(Homeward.has_tech(str(t["id"])), "the witness ends with %s" % t["id"])


func test_c255_unsatisfied_assumptions_are_listed() -> void:
	var g := _graph()
	var side: Array = g.assumptions()
	var s: Dictionary = g.slice("done", NO_REWARDS)
	var on_route: Array = []
	for id: String in side:
		if id in s["rules"]:
			on_route.append(id)
	var odd: Array = []
	for r: Dictionary in g.rules:
		for a: String in (r["needs"] as Array) + (r["gives"] as Array):
			if (str(a).begins_with("cond:") or str(a).begins_with("station:")) and not (a in odd):
				odd.append(a)
	var must: Array = _mandatory(g, "done", NO_REWARDS)
	var side_must: Array = []
	for id: String in side:
		if id in must:
			side_must.append(id)
	print("[c255] assumptions (side rules) total=%d: %s" % [side.size(), str(side)])
	print("[c255] assumptions the witness leans on (%d): %s" % [on_route.size(), str(on_route)])
	print("[c255] assumptions every proof leans on (%d): %s" % [side_must.size(), str(side_must)])
	print("[c255] conditions the encoder could not name (%d): %s" % [odd.size(), str(odd)])
	assert_true(g.closure(NO_REWARDS + ["tag:side"])["have"].has("done") or not side_must.is_empty(),
		"either the ending needs no assumption, or the ones it needs are named above")
	print("[c255] ending derivable with every assumption off: %s; lost then: %s" % [g.closure(NO_REWARDS + ["tag:side"])["have"].has("done"), str(g.explain("done", NO_REWARDS + ["tag:side"]))])


## The exact minimum, by iterative deepening on the actions the lower bound does not account for.
## Let U be the producers of the forced atoms (disjoint sets, one action each at least) and C every
## other action. Any route costs at least |forced| + (number of C rules it uses). So the minimum is
## at least |forced| + j, where j is the fewest C rules that, with all of U and all free rules
## allowed, derive the ending; and a slice inside such a set gives the matching upper bound when
## it uses one producer per forced atom.
func _exact_min(g: RefCounted, budget_ms: int) -> Dictionary:
	var used: Dictionary = {}
	var forced: Array = []
	for a: String in g.by_give:
		var prods: Array = []
		var all_act: bool = true
		for ri: int in g.by_give[a]:
			var r: Dictionary = g.rules[ri]
			if Dep._is_off(r, NO_REWARDS):
				continue
			prods.append(r["id"])
			all_act = all_act and bool(r["act"])
		if prods.is_empty() or not all_act:
			continue
		var clash: bool = false
		for id: String in prods:
			clash = clash or used.has(id)
		if clash or g.closure(NO_REWARDS + prods)["have"].has("done"):
			continue
		for id: String in prods:
			used[id] = true
		forced.append(a)
	var base: Dictionary = {}
	var cand: Dictionary = {}
	for r: Dictionary in g.rules:
		if Dep._is_off(r, NO_REWARDS):
			continue
		if bool(r["act"]) and not used.has(r["id"]):
			cand[r["id"]] = r
		else:
			base[r["id"]] = true
	var deadline: int = Time.get_ticks_msec() + budget_ms
	var closures: int = 0
	var found: Array = []
	var j: int = 0
	var complete: bool = true
	while found.is_empty() and j <= 6:
		var seen: Dictionary = {}
		var stack: Array = [[]]
		while not stack.is_empty():
			if Time.get_ticks_msec() > deadline:
				complete = false
				break
			var pick: Array = stack.pop_back()
			var only: Dictionary = base.duplicate()
			for id: String in pick:
				only[id] = true
			var have: Dictionary = g.closure([], only)["have"]
			closures += 1
			if have.has("done"):
				found = pick
				break
			if pick.size() >= j:
				continue
			# Missing atoms on the way to the ending, walking through every non-reward rule.
			var miss: Dictionary = {}
			var todo: Array = ["done"]
			var next: Dictionary = {}
			while not todo.is_empty():
				var a: String = todo.pop_back()
				if miss.has(a) or have.has(a):
					continue
				miss[a] = true
				for ri: int in g.by_give.get(a, []):
					var r: Dictionary = g.rules[ri]
					if Dep._is_off(r, NO_REWARDS):
						continue
					if cand.has(r["id"]) and not (r["id"] in pick):
						next[r["id"]] = true
					for n: String in r["needs"]:
						todo.append(n)
			for id: String in next:
				var p2: Array = pick.duplicate()
				p2.append(id)
				p2.sort()
				var key: String = "|".join(PackedStringArray(p2))
				if not seen.has(key):
					seen[key] = true
					stack.append(p2)
		if not complete:
			break
		if found.is_empty():
			j += 1
	return {"forced": forced.size(), "j": j, "extra": found, "complete": complete, "closures": closures, "base": base, "cand": cand.size()}


func test_c254_exact_minimum_number_of_actions() -> void:
	for opts: Dictionary in [{"repair_route": true, "walk": true}, {"repair_route": true, "walk": false}, {"repair_route": false, "walk": true}]:
		var g := _graph(opts)
		var t0: int = Time.get_ticks_msec()
		var e: Dictionary = _exact_min(g, 100000)
		var lower: int = int(e["forced"]) + int(e["j"])
		var upper: int = -1
		var acts: Array = []
		if not (e["extra"] as Array).is_empty() or int(e["j"]) == 0:
			# A slice inside the found set: off = every rule not allowed.
			var only: Dictionary = (e["base"] as Dictionary).duplicate()
			for id: String in e["extra"]:
				only[id] = true
			var off: Array = []
			for r: Dictionary in g.rules:
				if not only.has(r["id"]):
					off.append(r["id"])
			var s: Dictionary = g.slice("done", off)
			assert_true(g.closure([], s["set"])["have"].has("done"), "the route alone derives the ending")
			for id: String in s["rules"]:
				assert_false("reward" in g.rule(id)["tags"])
			# Drop actions the route does not need (the slice may pick two producers of one atom).
			var keep: Dictionary = (s["set"] as Dictionary).duplicate()
			for id: String in s["rules"]:
				if bool(g.rule(id)["act"]):
					keep.erase(id)
					if not g.closure([], keep)["have"].has("done"):
						keep[id] = true
			assert_true(g.closure([], keep)["have"].has("done"))
			acts = _acts(g, keep.keys())
			upper = acts.size()
		print("[c254] exact %s: forced atoms=%d + fewest other actions=%d (%s) -> lower bound=%d, route found=%d actions, search complete=%s, candidates=%d, closures=%d, ms=%d" % [
			str(opts), int(e["forced"]), int(e["j"]), str(e["extra"]), lower, upper, e["complete"], int(e["cand"]), int(e["closures"]), Time.get_ticks_msec() - t0])
		if upper >= 0:
			assert_gte(upper, lower)
			if bool(e["complete"]) and upper == lower:
				print("[c254] exact %s: MINIMUM PROVEN = %d actions" % [str(opts), upper])
				var fired: Dictionary = g.closure()["fired"]
				acts.sort_custom(func(x: String, y: String) -> bool: return int(fired[x]) < int(fired[y]) or (int(fired[x]) == int(fired[y]) and x < y))
				print("[c254] exact %s route: %s" % [str(opts), str(acts)])
