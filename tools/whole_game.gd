extends RefCounted
## One save through all five planets, with nothing handed over. Each start of the game plays one stage
## on the save it finds (--save-dir=NAME), then saves and quits, so every stage also tests the save:
##   --whole-game=play --autoplay --far-chain-max=1000000 --time-scale=8
##       the pacing bot (tools/autoplay.gd) plays the planet with what it earns. The run stops when the
##       next planet is open and its drive is owned or can be paid, or on the last planet when the
##       Museum can be paid.
##   --whole-game=fly
##       real input: quit and Continue, the rocket's list, the map, the drive, the launch. On the next
##       planet: its own money, crew, card and save. Then back to the planet left behind (crew, away pay,
##       Museum offered), quit and Continue there, on again, and quit and Continue on the new planet.
##   --whole-game=museum
##       builds this planet's Museum from the workbench's list with the money that is there, then quit
##       and Continue.
##   --whole-game=visit --whole-game-to=0
##       flies to a planet Lumi has been to, by the map, and checks its crew and pay.
##   --whole-game=crews
##       only prints what the robots on the planets left behind have done and still have to do.
## Prints [whole-game] lines and exits 1 on a failure. It gives no money, robots, land or bases; it does
## set Lumi down beside the rocket instead of walking there.

const TAG: String = "[whole-game]"
const AWAY_S: float = 240.0  # longer than RemoteProgress's shortest paid trip

static var _live: bool = false


static func run_dev(so: SliceOrbit) -> void:
	if _live:  # the next planet, or Continue
		WalkPlanets._reborn = so
		(so.w.get_node("HubHop") as HubHop).approaching.connect(func() -> void: so.w.set_meta("saw_approach", true), CONNECT_ONE_SHOT)
		return
	_live = true
	var tree: SceneTree = so.w.get_tree()
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkPlanets._toasts.append(t))
	var stage: String = DevHooks.get_s("whole-game", "play")
	if stage == "play":
		await _play(so)
		return
	await tree.create_timer(8.0).timeout
	await WalkPlanets._ready(so)
	_say("start", so)
	match stage:
		"fly":
			await _fly(so)
		"museum":
			await _museum(so)
		"crews":
			_crews(so)
		"visit":
			await _visit(so, int(DevHooks.get_f("whole-game-to", 0.0)))
		_:
			WalkPlanets._check(false, "a stage called '%s'" % stage)
	WalkPlanets._fails.append_array(WalkTravel._fails)
	print("%s %s" % [TAG, "PASS" if WalkPlanets._fails.is_empty() else "FAIL: " + "; ".join(WalkPlanets._fails)])
	SaveManager.finish_write()
	tree.quit(0 if WalkPlanets._fails.is_empty() else 1)


static func _say(what: String, so: SliceOrbit) -> void:
	var k: int = Homeward.current_planet()
	print("%s %s: %s, %.1f min played, %.2f%% clean, %.0f %s, %.0f Parts, crew %d, drive Mk %d, stored %s" % [TAG, what, Homeward.planet_name(k),
		float(GameState.stats.get("time_played", 0.0)) / 60.0, Homeward.planet_clean(k) * 100.0, _money(), Currencies.local_name(),
		GameState.get_currency("parts").to_float(), WalkBases._staff(so).size(), Homeward.drive(), str(Homeward.pct_list())])


static func _money() -> float:
	return GameState.get_currency("cubes").to_float()


## The next planet nobody has landed on yet, or -1.
static func _next() -> int:
	for k: int in range(1, Homeward.planets().size()):
		if Homeward.world_of(k) < 0:
			return k
	return -1


static func _nav(k: int) -> int:
	return int(Homeward.planet_def(k).get("nav", 0))


# --- Playing a planet -------------------------------------------------------------------------

static func _play(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await WalkPlanets._ready(so)
	_say("start", so)
	var here: int = Homeward.current_planet()
	var opened: bool = false
	while true:
		await tree.create_timer(1.0).timeout
		if not is_instance_valid(so) or not is_instance_valid(so.w) or Homeward.current_planet() != here:
			print("%s FAIL: the bot left %s by itself" % [TAG, Homeward.planet_name(here)])
			tree.quit(1)
			return
		if so.sites.hop.flying or SaveManager.in_flight() or VerdanceEnding.playing:
			continue
		var to: int = _next()
		if to > 0:
			if Homeward.departure_blocker(here) != "":
				continue
			if not opened:
				opened = true
				_say("%s is open" % Homeward.planet_name(to), so)
			if Homeward.drive() < _nav(to) and Homeward.drive_blocker() != "":
				continue
		elif Museum.built() or Museum.blocker() != "":
			continue
		_say("done", so)
		SaveManager.save_game()
		SaveManager.finish_write()
		print("%s PASS" % TAG)
		tree.quit()
		return


# --- Flying on --------------------------------------------------------------------------------

static func _fly(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var from: int = Homeward.current_planet()
	var to: int = _next()
	WalkPlanets._check(to > 0, "a planet is left to fly to")
	if to < 0:
		return
	var tn: String = Homeward.planet_name(to)
	WalkPlanets._check(Homeward.departure_blocker(from) == "", "%s lets Lumi go at %.2f%% ('%s')" % [Homeward.planet_name(from), Homeward.planet_clean(from) * 100.0, Homeward.departure_blocker(from)])
	so = await _again(so)
	if so == null:
		return
	WalkPlanets._check(not Museum.unlocked() or Museum.built(), "no Museum here before the next planet")
	var crew: Array[String] = WalkBases._staff(so)
	if Homeward.drive() < _nav(to) and not await _build_drive(so, to):
		return
	var left: float = _money()
	var clean: float = Homeward.planet_clean(from)
	if not await WalkPlanets._choose_flight(so, to):
		return
	so = await WalkPlanets._next_world(tree, tn)
	if so == null:
		return
	await WalkPlanets._land(so, to)
	_say("landed", so)
	_visited(to)
	WalkPlanets._check(SystemMap.launch_blocker(so.w, from) == "", "the way back to %s is open" % Homeward.planet_name(from))
	var fresh: Array[String] = WalkBases._staff(so)
	await _wait_away(tree)
	# Back to the planet left behind: the same crew, its pay, its Museum.
	WalkPlanets._toasts.clear()
	var purse: float = _money()
	if not await WalkPlanets._choose_flight(so, from):
		return
	so = await WalkPlanets._next_world(tree, Homeward.planet_name(from))
	if so == null:
		return
	WalkPlanets._check(Homeward.current_planet() == from and Currencies.local_name() == WalkPlanets.tr_(WalkPlanets.MONEY[from]), "back on %s with its own money" % Homeward.planet_name(from))
	_same(WalkBases._staff(so), crew, "the crew left on %s" % Homeward.planet_name(from))
	for i: int in 40:
		if WalkPlanets._said("while we were away"):
			break
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(WalkPlanets._said("while we were away"), "one line tells what the robots did: '%s'" % WalkPlanets._quote("while we were away"))
	WalkPlanets._check(_money() > left, "they earned money while Lumi was away (%.0f, was %.0f)" % [_money(), left])
	WalkPlanets._check(Homeward.planet_clean(from) >= clean - 0.0001, "%s is no dirtier than it was (%.3f%%, was %.3f%%)" % [Homeward.planet_name(from), Homeward.planet_clean(from) * 100.0, clean * 100.0])
	WalkPlanets._check(Museum.unlocked() and HubBuilds.listed(so.w, "museum"), "%s's Museum is on the workbench's list" % Homeward.planet_name(from))
	_say("back", so)
	so = await _again(so)
	if so == null or not await WalkPlanets._choose_flight(so, to):
		return
	so = await WalkPlanets._next_world(tree, tn)
	if so == null:
		return
	WalkPlanets._check(Homeward.current_planet() == to, "on %s again" % tn)
	_same(WalkBases._staff(so), fresh, "%s's crew, not given twice" % tn)
	WalkPlanets._check(_money() >= purse - 1.0 and _money() < purse + 1.0e5, "%s's money is as it was left (%.0f, was %.0f)" % [tn, _money(), purse])
	so = await _again(so)
	if so != null:
		_say("end", so)


## To a planet Lumi has been to: the robots recorded in its save are there, and paid for the time away.
static func _visit(so: SliceOrbit, to: int) -> void:
	var tn: String = Homeward.planet_name(to)
	WalkPlanets._check(Homeward.world_of(to) >= 0 and to != Homeward.current_planet(), "%s is a planet Lumi has been to" % tn)
	if Homeward.world_of(to) < 0:
		return
	var world: Dictionary = CradleMode.worlds()[Homeward.world_of(to)]
	var crew: int = (RemoteProgress.snapshot(world).get("robots", []) as Array).size()
	var clean: float = Homeward.clean_share(to)
	var away: float = RemoteProgress.away_s(world)
	print("%s %s before: %d robots, %.2f%% clean, %.0f s away" % [TAG, tn, crew, clean * 100.0, away])
	if not await WalkPlanets._choose_flight(so, to):
		return
	var orders: Array[String] = []  # the Bot Fabricator pays for the next robot the moment one is done
	var paid := func(type: String, _price: Dictionary) -> void: orders.append(type)
	EventBus.fabricator_order_paid.connect(paid)
	so = await WalkPlanets._next_world(so.w.get_tree(), tn)
	EventBus.fabricator_order_paid.disconnect(paid)
	if so == null:
		return
	WalkPlanets._check(Homeward.current_planet() == to and Currencies.local_name() == WalkPlanets.tr_(WalkPlanets.MONEY[to]), "on %s with its own money" % tn)
	var here: int = WalkBases._staff(so).size()
	WalkPlanets._check(here >= crew and here <= crew + orders.size(), "%s: %d robots, %d in its save, the Fabricator began %d more" % [tn, here, crew, orders.size()])
	WalkPlanets._check(Homeward.clean_share(to) >= clean - 0.0001, "%s: %.3f%% clean, %.3f%% on the map before" % [tn, Homeward.clean_share(to) * 100.0, clean * 100.0])
	if away >= RemoteProgress.min_away_s():
		WalkPlanets._check(WalkPlanets._said("while we were away"), "one line tells what the robots did: '%s'" % WalkPlanets._quote("while we were away"))
	so = await _again(so)
	if so != null:
		_say("end", so)


static func _build_drive(so: SliceOrbit, to: int) -> bool:
	var tree: SceneTree = so.w.get_tree()
	await WalkPlanets._open_rocket(so)
	var other: Button = WalkPlanets._find_button(so.sites.picker, WalkPlanets.tr_("Other planets"))
	WalkPlanets._check(other != null, "the rocket's list offers Other planets")
	if other == null:
		return false
	await WalkPlanets._click(tree, other)
	await WalkPlanets._wait(tree, 1.5)
	var map: SystemMap = WalkPlanets._map(so.w)
	for i: int in 8:
		if map.selected == to:
			break
		await WalkPlanets._tap(tree, "ui_left")
		await WalkPlanets._frames(tree, 4)
	var cost: Dictionary = Homeward.next_drive().get("cost", {})
	var cubes: float = _money()
	var parts: float = GameState.get_currency("parts").to_float()
	var b: Button = WalkPlanets._find_button(map, WalkPlanets.tr_("Build the drive"))
	WalkPlanets._check(b != null and not b.disabled, "Build the drive is ready with %.0f %s and %.0f Parts ('%s')" % [cubes, Currencies.local_name(), parts, Homeward.drive_blocker()])
	if b == null or b.disabled:
		return false
	await WalkPlanets._click(tree, b)
	await WalkPlanets._wait(tree, 0.8)
	WalkPlanets._check(Homeward.drive() >= _nav(to), "a click builds the drive (Mk %d)" % Homeward.drive())
	WalkPlanets._check(cubes - _money() > float(cost.get("cubes", 0)) * 0.98 and parts - GameState.get_currency("parts").to_float() > float(cost.get("parts", 0)) - 2.0,
		"it was paid for: %.0f and %.0f Parts" % [cubes - _money(), parts - GameState.get_currency("parts").to_float()])
	for i: int in 4:
		if not map.is_open and not so.sites.picker.is_open:
			break
		await WalkPlanets._tap(tree, "ui_cancel")
		await WalkPlanets._frames(tree, 6)
	return Homeward.drive() >= _nav(to)


## Every planet behind planet `k`: a save on disk, its share kept, its robots still counted, its Museum open.
static func _visited(k: int) -> void:
	for j: int in k:
		var pn: String = Homeward.planet_name(j)
		var world: Dictionary = CradleMode.worlds()[Homeward.world_of(j)]
		var snap: Dictionary = RemoteProgress.snapshot(world)
		WalkPlanets._check(WalkPlanets._save_on_disk(j), "%s's save is on disk" % pn)
		WalkPlanets._check(not (snap.get("robots", []) as Array).is_empty(), "%s's robots are still in its save (%d)" % [pn, (snap.get("robots", []) as Array).size()])
		WalkPlanets._check(Museum.unlocked(str(Homeward.planet_def(j).get("id", ""))), "%s's Museum is unlocked" % pn)


static func _crews(so: SliceOrbit) -> void:
	var sm: SiteManager = so.sites.sm
	for i: int in sm.sites.size():
		if sm.built[i] != 0:
			var c: Vector2i = sm.region_counts(i)
			print("%s here, %s: %d of %d cells clean round it, %d robots" % [TAG, so.sites.site_name(i), c.x, c.y,
				WalkBases._staff(so).filter(func(n: String) -> bool: return n.begins_with("%d/" % int(sm.sites[i]["cell"]))).size()])
	print("%s the card: %s" % [TAG, str((so.w.get("objectives") as Objectives).current().get("text", ""))])
	for w: Dictionary in RemoteProgress.visited_worlds():
		if RemoteProgress.is_current_world(w):
			continue
		var snap: Dictionary = RemoteProgress.snapshot(w)
		var now: Dictionary = RemoteProgress.pending(snap, w)
		print("%s %s: %.1f min away, %.2f%% clean when left, +%.2f%% since, %.0f to be paid" % [TAG, str(snap.get("name", "?")),
			RemoteProgress.away_s(w) / 60.0, float(snap.get("share", 0.0)) * 100.0, float(now.get("gain", 0.0)) * 100.0, float(now.get("cubes", 0.0))])
		for h: Dictionary in snap.get("hubs", []):
			print("%s   base at cell %d: %d robots, %d dirty cells in reach, %.0f units on land, %.0f on water" % [TAG, int(h["cell"]),
				(h["robots"] as Array).size(), int(h["dirty"]), float(h["land_units"]), float(h["water_units"])])


static func _wait_away(tree: SceneTree) -> void:
	Engine.time_scale = 4.0
	await tree.create_timer(AWAY_S, true, false, false).timeout
	Engine.time_scale = 1.0


# --- Museum -----------------------------------------------------------------------------------

static func _museum(so: SliceOrbit) -> void:
	WalkPlanets._check(Museum.unlocked(), "the Museum is unlocked on %s" % Homeward.planet_name(Homeward.current_planet()))
	WalkPlanets._check(HubBuilds.listed(so.w, "museum"), "the workbench's list has it")
	var cost: Dictionary = Museum.cost()
	var cubes: float = _money()
	WalkPlanets._check(Museum.blocker() == "", "it can be paid from what was earned ('%s')" % Museum.blocker())
	WalkPlanets._check(HubBuilds.build(so.w, "museum") and Museum.built(), "it is built")
	WalkPlanets._check(cubes - _money() > float(cost.get("cubes", 0)) * 0.98, "for %.0f %s" % [cubes - _money(), Currencies.local_name()])
	so = await _again(so)
	if so == null:
		return
	WalkPlanets._check(Museum.built() and not HubBuilds.listed(so.w, "museum"), "the Museum still stands after Continue")
	_say("end", so)


# --- Quit and Continue ------------------------------------------------------------------------

## The pause menu's Quit, the title, Continue. The same planet, crew, money, drive and share come back.
static func _again(so: SliceOrbit) -> SliceOrbit:
	var k: int = Homeward.current_planet()
	var crew: Array[String] = WalkBases._staff(so)
	var cubes: float = _money()
	var parts: float = GameState.get_currency("parts").to_float()
	var drive: int = Homeward.drive()
	var clean: float = Homeward.planet_clean(k)
	for i: int in 240:  # the homecoming film plays when Verdance greened a lot meanwhile; Esc there skips, it does not pause
		if not CradleAnswers.playing:
			break
		await WalkPlanets._wait(so.w.get_tree(), 0.5)
	WalkPlanets._check(not CradleAnswers.playing, "no film holds the screen")
	var orders := {"cubes": 0.0, "parts": 0.0}  # what the Bot Fabricator pays for its next robot meanwhile
	var paid := func(_type: String, price: Dictionary) -> void:
		for key: String in orders:
			orders[key] += float(price.get(key, 0.0))
	EventBus.fabricator_order_paid.connect(paid)
	so = await WalkPlanets._reload(so)
	EventBus.fabricator_order_paid.disconnect(paid)
	if so == null:
		return null
	var pn: String = Homeward.planet_name(k)
	WalkPlanets._check(Homeward.current_planet() == k and Homeward.drive() == drive, "Continue: on %s, drive Mk %d" % [Homeward.planet_name(Homeward.current_planet()), Homeward.drive()])
	_same(WalkBases._staff(so), crew, "Continue: %s's crew" % pn)
	WalkPlanets._check(_money() >= cubes - orders.cubes - 1.0 and GameState.get_currency("parts").to_float() >= parts - orders.parts - 0.5, "Continue: the money is there (%.0f, was %.0f; %.0f Parts, was %.0f; the Fabricator paid %.0f and %.0f Parts)" % [_money(), cubes, GameState.get_currency("parts").to_float(), parts, orders.cubes, orders.parts])
	WalkPlanets._check(Homeward.planet_clean(k) >= clean - 0.0001, "Continue: %.3f%% clean, was %.3f%%" % [Homeward.planet_clean(k) * 100.0, clean * 100.0])
	return so


## Nobody lost and nobody doubled. A robot finished while the check runs may be there on top.
static func _same(now: Array[String], was: Array[String], what: String) -> void:
	var lost: Array[String] = was.filter(func(n: String) -> bool: return n not in now)
	var twice: int = 0
	for i: int in range(1, now.size()):
		if now[i] == now[i - 1]:
			twice += 1
	WalkPlanets._check(lost.is_empty() and twice == 0 and now.size() <= was.size() + 5, "%s: %d robots, was %d, %d lost, %d doubled" % [what, now.size(), was.size(), lost.size(), twice])
