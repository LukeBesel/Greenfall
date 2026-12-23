extends RefCounted
## Dev: the real trips for the four tools. From a save in free play after Verdance's ending: build the drive
## the next planet needs, fly there by clicking through the rocket's list and the map, clean it with the
## pacing bot (tools/autoplay.gd) until its tool is found at 25%, fly back the same way, and see Verdance's
## limit rise. Then the next planet, until --tool-trip-last=K (1 Ochre, the default, to 4 Anvil). Nothing is
## handed over. A save from another planet goes on from there (add --autoplay --no-travel --past-exit for its bot).
##   --orbit --no-intro --save-dir=NAME --walk-planets --walk-planets-tool [--tool-trip-last=4] [--tool-trip-speed=8]
## The flights are clicks on the real buttons; standing beside the rocket is set by the walk.

const TAG := "[tool-trip]"
const Walk := preload("res://tools/walk_planets.gd")
const STALL_MIN := 45.0


static func run(so: SliceOrbit) -> void:
	EventBus.toast.connect(func(t: String, k: String) -> void:
		if k == "story":
			print("%s %.1f min  said: %s" % [TAG, _min(), t]))
	var last := int(DevHooks.get_f("tool-trip-last", 1.0))
	if Homeward.current_planet() == 0:
		Walk._check(VerdanceEnding.over(), "the save is in free play after the ending")
	_state(so, "start")
	while so != null and (Homeward.current_planet() > 0 or _next() in range(1, last + 1)):
		so = await _trip(so)
	if so != null:
		Walk._check(_next() == -1 or _next() > last, "every tool up to %s is on board: %s" % [Homeward.planet_name(last), str(Homeward.techs())])


## The first planet, in flying order, whose tool is still missing (-1: none).
static func _next() -> int:
	for k: int in range(1, Homeward.planets().size()):
		if not Homeward.has_tech(_tool(k)):
			return k
	return -1


static func _tool(k: int) -> String:
	for t: Dictionary in Homeward.tech_defs():
		if str(t["planet"]) == str(Homeward.planet_def(k)["id"]):
			return str(t["id"])
	return ""


## There and back for one tool. Returns the world of Verdance afterwards, or null when something stopped it.
static func _trip(so: SliceOrbit) -> SliceOrbit:
	var tree := so.get_tree()
	var physical := Homeward.stored_pct(0)
	var crew := -1
	var k := Homeward.current_planet()
	if k == 0:
		k = _next()
		physical = so.sites.sm.planet_fraction()
		crew = (so.w.get("fleet") as Fleet).robot_total()
		if Homeward.drive() < int(Homeward.planet_def(k).get("nav", 0)) and not await _buy(so):
			return null
		_bot(true)  # the pacing bot takes over on the ground there
		if not await Walk._choose_flight(so, k):
			return null
		so = await Walk._next_world(tree, Homeward.planet_name(k))
		if so == null:
			return null
		Walk._check(Homeward.current_planet() == k and not Homeward.has_tech(_tool(k)), "on %s, without its tool" % Homeward.planet_name(k))
		await Walk._close_docs(so)
	if not Homeward.has_tech(_tool(k)):
		var landed := _min()
		_state(so, "landed")
		if not await _clean_until(so, _tool(k)):
			return null
		print("%s %s after %.1f min on %s" % [TAG, Homeward.tech_name(_tool(k)), _min() - landed, Homeward.planet_name(k)])
		# A player again: the bot lets go before the flight home.
		Engine.time_scale = 1.0
		(so.w.get("patch") as Patch).input = SphereInput.new()
		so.w.set("bot", null)
	_bot(false)
	return await _home(so, k, physical, crew)


## The bot only knows the ground round the start pad and stood there for hours once it was clean. It flies
## to the base in the flight list with the most ground left and works there.
static func _fly_on(so: SliceOrbit, bot: RefCounted) -> void:
	var sm: SiteManager = so.sites.sm
	var here: int = so.sites.rocket_site()  # Lumi may have strayed outside every base
	if here > 0 and not HubPlan.woken(here):  # the rocket is at a base that is not woken: build it up first
		if int(bot.get("_hop_state")) == 0:
			print("%s %.1f min  builds up and wakes the base its rocket is at (site %d)" % [TAG, _min(), here])
			bot.set("_hop_to", here)
			bot.set("_hop_t", bot.call("_now"))
			bot.set("_hop_state", 2)
		return
	var to := -1
	var most := 3
	for e: Dictionary in so.sites.destinations():
		var i := int(e["site"])
		if i == here or e.has("locked"):
			continue
		var count: Vector2i = sm.region_counts(i)
		if i > 0 and not HubPlan.woken(i):  # waking it opens the next one, however clean its ground is
			to = i
			most = count.y - count.x
			break
		if count.y - count.x > most:
			most = count.y - count.x
			to = i
	if to < 0:
		return
	print("%s %.1f min  nothing left in reach: flies on to site %d (%d hexes left)" % [TAG, _min(), to, most])
	if not HubPlan.woken(to):  # the bot's own way to a new base: build it up, wake it, fly back
		bot.set("_hop_state", 1)
		bot.set("_hop_t", bot.call("_now"))
		bot.set("_hop_to", to)
	if not await so.sites.hop_to(to):
		bot.set("_hop_state", 0)
		return
	if not HubPlan.woken(to):
		return
	bot.set("_play_area", so.globe.grid.cells_around(so.globe.grid.cell_at(sm.pad_xf(to).origin), SiteManager.REGION_RINGS))
	(bot.get("_skip_hex") as Dictionary).clear()
	bot.set("_focus_hex", -1)
	bot.set("_target_piece", -1)


static func _bot(on: bool) -> void:
	for a: String in ["autoplay", "no-travel", "past-exit"]:
		if on:
			DevHooks.args[a] = "1"
		else:
			DevHooks.args.erase(a)


## `physical`: Verdance's clean share on leaving. `crew`: its robots then (-1: not known).
static func _home(there: SliceOrbit, k: int, physical: float, crew: int) -> SliceOrbit:
	var tree := there.get_tree()
	await Walk._close_docs(there)
	var p := there.w.get("patch") as Patch
	print("%s to the rocket: site %d, Lumi near site %d, carrying %d, chest %.1f, prompt \"%s\", input %s" % [TAG, there.sites.rocket_site(), there.sites.purpose.site,
		p.carried.size(), p.compartment.fill, there.interact_prompt(p), str((p.input as PlayerInput).enabled)])
	for i: int in 3:  # a load in hand takes the E first, as it does for a player
		if p.carried.is_empty():
			break
		await Walk._tap(tree, "interact")
		await tree.create_timer(1.0).timeout
	if not await Walk._choose_flight(there, 0):
		print("%s at the rocket the prompt says \"%s\", modal %s" % [TAG, there.interact_prompt(p), str(there.w.call("any_modal_open"))])
		return null
	var home: SliceOrbit = await Walk._next_world(tree, "Verdance")
	if home == null:
		return null
	Walk._check(Homeward.has_tech(_tool(k)), "%s came home: Verdance counts up to %.0f%%, next %s" % [Homeward.tech_name(_tool(k)), Homeward.cap_for(0) * 100.0, str(Homeward.blocking_tech(0))])
	Walk._check(home.sites.sm.planet_fraction() >= physical - 0.0001, "no clean ground was lost (%.4f, %.4f on leaving)" % [home.sites.sm.planet_fraction(), physical])
	if crew >= 0:
		Walk._check((home.w.get("fleet") as Fleet).robot_total() == crew, "the crew of %d is still here" % crew)
	await tree.create_timer(12.0).timeout
	var want := minf(home.sites.sm.planet_fraction(), Homeward.cap_for(0))
	Walk._check(Homeward.stored_pct(0) >= want - 0.002, "the trash cleared before counts at once: %.2f%%" % (Homeward.stored_pct(0) * 100.0))
	_state(home, "back home")
	await Walk._close_docs(home)
	return home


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
	var had := Homeward.drive()
	var want := Homeward.next_drive()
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
	Walk._check(Homeward.drive() > had, "the %s drive is built" % str(want.get("name", "")))
	_state(so, "drive built")
	await Walk._tap(tree, "ui_cancel")
	await Walk._frames(tree, 6)
	await Walk._close_docs(so)
	return Homeward.drive() > had


static func _clean_until(so: SliceOrbit, tool: String) -> bool:
	var tree := so.get_tree()
	Engine.time_scale = DevHooks.get_f("tool-trip-speed", 8.0)
	var best := -1.0
	var best_at := _min()
	var next_log := _min()
	var idle := 0
	while not Homeward.has_tech(tool):
		await tree.create_timer(5.0).timeout
		var bot: RefCounted = so.w.get("bot")
		idle = idle + 1 if bot != null and bot.get("_task") == "idle" and int(bot.get("_hop_state")) == 0 else 0
		if bot != null and so.sites.rocket_site() > 0 and not HubPlan.woken(so.sites.rocket_site()) and int(bot.get("_hop_state")) == 0 and not so.sites.hop.flying:
			await _fly_on(so, bot)  # nothing further opens until this base is woken
		if idle > 20 and not so.sites.hop.flying:  # over 100 s with nothing in reach: a player flies on
			idle = 0
			await _fly_on(so, bot)
		var share := so.sites.sm.planet_fraction()
		if share > best + 0.0005:
			best = share
			best_at = _min()
		if _min() >= next_log:
			next_log = _min() + 10.0
			_state(so, "cleaning")
		if _min() - best_at > STALL_MIN:
			Walk._check(false, "%s got no cleaner for %.0f min at %.2f%%" % [Homeward.planet_name(Homeward.current_planet()), STALL_MIN, share * 100.0])
			_state(so, "stalled")
			return false
	_state(so, "%s found" % Homeward.tech_name(tool))
	return true
