extends RefCounted
## Dev: the real trip for the first tool. From a save in free play after Verdance's ending, with its count
## at the 68% limit: build the Mk V drive and fly to Ochre by clicking through the rocket's list and the
## map, clean Ochre with the pacing bot (tools/autoplay.gd) until it finds the Deep Drill at 25%, fly back
## the same way, and see Verdance's limit rise to 80%. Nothing is handed over.
##   --orbit --no-intro --save-dir=NAME --walk-planets --walk-planets-tool [--tool-trip-speed=8]
## The flights are clicks on the real buttons; standing beside the rocket is set by the walk.

const TAG := "[tool-trip]"
const Walk := preload("res://tools/walk_planets.gd")
const STALL_MIN := 45.0


static func run(so: SliceOrbit) -> void:
	var tree := so.get_tree()
	EventBus.toast.connect(func(t: String, k: String) -> void:
		if k == "story":
			print("%s %.1f min  said: %s" % [TAG, _min(), t]))
	if Homeward.current_planet() == 1 and Homeward.has_tech("deep_drill"):  # a save from Ochre, drill on board: just the way home
		await _home(so, Homeward.planet_clean(0), -1)
		return
	Walk._check(VerdanceEnding.over(), "the save is in free play after the ending")
	_state(so, "start")
	var cap := Homeward.cap_for(0)
	var physical := so.sites.sm.planet_fraction()
	var crew: int = (so.w.get("fleet") as Fleet).robot_total()
	Walk._check(Homeward.blocking_tech(0) == "deep_drill" and is_equal_approx(cap, 0.68), "Verdance waits for the Deep Drill at 68%")
	if Homeward.drive() < 5 and not await _buy(so):
		return
	DevHooks.args["autoplay"] = "1"  # the pacing bot takes over on Ochre's ground
	DevHooks.args["no-travel"] = "1"
	DevHooks.args["past-exit"] = "1"
	if Homeward.current_planet() == 0 and not await Walk._choose_flight(so, 1):
		return
	var ochre: SliceOrbit = await Walk._next_world(tree, "Ochre")
	if ochre == null:
		return
	Walk._check(Homeward.current_planet() == 1 and not Homeward.has_tech("deep_drill"), "on Ochre, without the drill")
	await Walk._close_docs(ochre)
	var landed := _min()
	_state(ochre, "landed")
	if not await _clean_until_drill(ochre):
		return
	print("%s the Deep Drill after %.1f min on Ochre" % [TAG, _min() - landed])
	# A player again: the bot lets go before the flight home.
	DevHooks.args.erase("autoplay")
	Engine.time_scale = 1.0
	(ochre.w.get("patch") as Patch).input = SphereInput.new()
	ochre.w.set("bot", null)
	await _home(ochre, physical, crew)


## `physical`: Verdance's clean share on leaving. `crew`: its robots then (-1: not known).
static func _home(ochre: SliceOrbit, physical: float, crew: int) -> void:
	var tree := ochre.get_tree()
	await Walk._close_docs(ochre)
	var p := ochre.w.get("patch") as Patch
	print("%s to the rocket: site %d, Lumi near site %d, carrying %d, chest %.1f, prompt \"%s\", input %s" % [TAG, ochre.sites.rocket_site(), ochre.sites.purpose.site,
		p.carried.size(), p.compartment.fill, ochre.interact_prompt(p), str((p.input as PlayerInput).enabled)])
	for i: int in 3:  # a load in hand takes the E first, as it does for a player
		if p.carried.is_empty():
			break
		await Walk._tap(tree, "interact")
		await tree.create_timer(1.0).timeout
	if not await Walk._choose_flight(ochre, 0):
		print("%s at the rocket the prompt says \"%s\", modal %s" % [TAG, ochre.interact_prompt(p), str(ochre.w.call("any_modal_open"))])
		return
	var home: SliceOrbit = await Walk._next_world(tree, "Verdance")
	if home == null:
		return
	Walk._check(Homeward.has_tech("deep_drill") and is_equal_approx(Homeward.cap_for(0), 0.8), "the drill came home: Verdance counts up to 80%")
	Walk._check(home.sites.sm.planet_fraction() >= physical - 0.0001, "no clean ground was lost (%.4f, %.4f on leaving)" % [home.sites.sm.planet_fraction(), physical])
	if crew >= 0:
		Walk._check((home.w.get("fleet") as Fleet).robot_total() == crew, "the crew of %d is still here" % crew)
	await tree.create_timer(12.0).timeout
	var want := minf(home.sites.sm.planet_fraction(), 0.8)
	Walk._check(Homeward.stored_pct(0) >= want - 0.002, "the trash cleared before counts at once: %.2f%%" % (Homeward.stored_pct(0) * 100.0))
	_state(home, "back home")


static func _min() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


static func _state(so: SliceOrbit, what: String) -> void:
	var ob := so.w.get("objectives") as Objectives
	var card: Array[String] = ob.texts(ob.current()) if ob and not ob.current().is_empty() else (["", ""] as Array[String])
	print("%s %.1f min  %s: %s, counted %.2f%%, clean %.2f%%, limit of Verdance %.0f%%, tools %s, %.0f money %.0f Parts, %d robots | card \"%s\" / %s" % [TAG, _min(), what,
		Homeward.planet_name(Homeward.current_planet()), Homeward.stored_pct(Homeward.current_planet()) * 100.0, so.sites.sm.planet_fraction() * 100.0, Homeward.cap_for(0) * 100.0,
		str(Homeward.techs()), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(), (so.w.get("fleet") as Fleet).robot_total(), card[0], card[1].replace("\n", " / ")])


static func _buy(so: SliceOrbit) -> bool:
	var tree := so.get_tree()
	await Walk._open_rocket(so)
	var other := Walk._find_button(so.sites.picker, Walk.tr_("Other planets"))
	Walk._check(other != null, "the rocket's list offers Other planets")
	if other == null:
		return false
	await Walk._click(tree, other)
	await Walk._wait(tree, 1.5)
	var map := Walk._map(so.w)
	var build := Walk._find_button(map, Walk.tr_("Build the drive")) if map else null
	Walk._check(build != null and not build.disabled, "the drive can be paid from what was earned (%s)" % str(Homeward.next_drive().get("cost", {})))
	if build == null or build.disabled:
		return false
	await Walk._click(tree, build)
	await Walk._wait(tree, 1.0)
	Walk._check(Homeward.drive() >= 5, "the Mk V drive is built")
	_state(so, "drive built")
	await Walk._tap(tree, "ui_cancel")
	await Walk._frames(tree, 6)
	await Walk._close_docs(so)
	return Homeward.drive() >= 5


static func _clean_until_drill(so: SliceOrbit) -> bool:
	var tree := so.get_tree()
	Engine.time_scale = DevHooks.get_f("tool-trip-speed", 8.0)
	var best := -1.0
	var best_at := _min()
	var next_log := _min()
	while not Homeward.has_tech("deep_drill"):
		await tree.create_timer(5.0).timeout
		var share := so.sites.sm.planet_fraction()
		if share > best + 0.0005:
			best = share
			best_at = _min()
		if _min() >= next_log:
			next_log = _min() + 10.0
			_state(so, "cleaning")
		if _min() - best_at > STALL_MIN:
			Walk._check(false, "Ochre got no cleaner for %.0f min at %.2f%%" % [STALL_MIN, share * 100.0])
			_state(so, "stalled")
			return false
	_state(so, "Deep Drill found")
	return true
