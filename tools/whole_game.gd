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
##   --whole-game=parcel [--parcels] [--parcel-shots=/abs/dir]
##       the first parcel between worlds (story/world_parcels.gd) from a save that has opened the way on
##       from Ochre: the question, the flight to Verdance, three trees, the flight back, the windbreak at
##       Bench Cut, with quit and Continue in the middle of both halves. Needs --parcels.
##   --whole-game=clean [--whole-game-share=0.5]
##       STAGED: every hex that counts on this planet is handed over except one. Lumi clears that one with
##       the scoop key, then the planet's finish moment, quit and Continue. With a share, only that much
##       of the planet is handed over and nothing is scooped.
##   --whole-game=home
##       on Verdance with all five planets at 100%: the last drive by a click, the last seed, the launch,
##       the ending, the credits and free play again, then quit and Continue.
##   --whole-game=crews
##       only prints what the robots on the planets left behind have done and still have to do.
## Prints [whole-game] lines and exits 1 on a failure. Apart from the clean stage it gives no money, robots, land or bases; it does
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
		"clean":
			await _clean(so)
		"home":
			await _home(so)
		"parcel":
			await _parcel(so)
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
	if away >= RemoteProgress.min_away_s() and clean < 1.0:  # robots on finished ground earn nothing, and nothing is said
		WalkPlanets._check(WalkPlanets._said("while we were away"), "one line tells what the robots did: '%s'" % WalkPlanets._quote("while we were away"))
	so = await _again(so)
	if so != null:
		_say("end", so)


static func _parcel(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var d: Dictionary = WorldParcels.all()[0]
	var to: int = Homeward.planet_index(str(d["to"]))
	var from: int = Homeward.planet_index(str(d["from"]))
	if WorldParcels.at(d) == "":  # else it goes on from where the save stands
		if Homeward.current_planet() != to:
			so = await _go_to(so, to)
			if so == null:
				return
		for i: int in 180:
			if WorldParcels.here._asking:
				break
			await WalkPlanets._wait(tree, 0.5)
		WalkPlanets._check(WorldParcels.here._asking, "in a quiet moment Lumi is asked")
		await _shot(tree, "1_ask")
		var yes: Button = WalkPlanets._find_button(tree.root, WalkPlanets.tr_(str(d["yes"])))
		WalkPlanets._check(yes != null, "with a button to go")
		if yes == null:
			return
		await WalkPlanets._click(tree, yes)
		await WalkPlanets._wait(tree, 1.5)
		WalkPlanets._check(_card(so) == "parcel_fly", "the card sends him to %s: %s" % [Homeward.planet_name(from), _card(so)])
		so = await _go_to(so, from)
		if so == null:
			return
	if WorldParcels.at(d) == "go":
		for k: int in range((WorldParcels.state(str(d["id"])).get("taken", []) as Array).size(), int(d["picks"])):
			if k == 2:
				so = await _again(so)
				if so == null:
					return
				WalkPlanets._check((WorldParcels.state(str(d["id"])).get("taken", []) as Array).size() == 2, "two trees are still in their boxes after Continue")
			await _until_target(tree)
			if k == 0:
				await _shot(tree, "2_packing")
			await _press_there(so)
			WalkPlanets._check(WorldParcels.here._held >= 0, "tree %d is in his arms" % (k + 1))
			await _shot(tree, "3_carried_%d" % k)
			if _stuck():
				return
			await WalkPlanets._wait(tree, 0.6)
			await _press_there(so)
			WalkPlanets._check((WorldParcels.state(str(d["id"])).get("taken", []) as Array).size() == k + 1, "tree %d is in its box" % (k + 1))
			await _shot(tree, "4_boxes_%d" % k)
			if _stuck():
				return
			await WalkPlanets._wait(tree, 0.6)
		WalkPlanets._check(WorldParcels.at(d) == "back" and _card(so) == "parcel_fly", "the card sends him back: %s" % _card(so))
		so = await _go_to(so, to)
		if so == null:
			return
	await WalkPlanets._wait(tree, 1.5)
	if so.sites.purpose.site != int(d["base"]):
		var ob: Objectives = so.w.get("objectives")
		WalkPlanets._check(ob.flight_destination(ob.current()) == HubPlan.hub_name(str(d["to"]), int(d["base"])), "the rocket's list opens on %s" % ob.flight_destination(ob.current()))
		WalkPlanets._check(await so.sites.hop_to(int(d["base"])), "the flight to %s" % HubPlan.hub_name(str(d["to"]), int(d["base"])))
	var n: int = WorldParcels.trees(d)
	for k: int in range((WorldParcels.state(str(d["id"])).get("set", []) as Array).size(), n):
		if k == n / 2:
			so = await _again(so)
			if so == null:
				return
			await _until_target(tree)
			await WalkPlanets._wait(tree, 1.0)
			WalkPlanets._check(WorldParcels.here._row.size() == k, "%d trees stand after Continue" % WorldParcels.here._row.size())
		await _until_target(tree)
		if k == 0:
			await _shot(tree, "5_wind")
		await _press_there(so)
		WalkPlanets._check((WorldParcels.state(str(d["id"])).get("set", []) as Array).size() == k + 1, "tree %d stands, wind %.2f" % [k + 1, WorldParcels.wind(d)])
		if _stuck():
			return
		await WalkPlanets._wait(tree, 0.4)
	await WalkPlanets._wait(tree, 5.0)
	await _shot(tree, "6_end")
	for i: int in 120:
		if not WorldParcels.here._busy:
			break
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(not WorldParcels.here._busy and WorldParcels.at(d) == "done" and not WorldParcels.offer, "it is done and the card goes on: %s" % _card(so))
	so = await _again(so)
	if so != null:
		await WalkPlanets._wait(tree, 3.0)
		WalkPlanets._check(WorldParcels.here._row.size() == n and WorldParcels.due().is_empty(), "the windbreak is there for good, and nobody asks again")
		_say("end", so)


static func _go_to(so: SliceOrbit, to: int) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	if not await WalkPlanets._choose_flight(so, to):
		return null
	var there: SliceOrbit = await WalkPlanets._next_world(tree, Homeward.planet_name(to))
	if there != null:
		await WalkPlanets._close_docs(there)
	return there


static func _card(so: SliceOrbit) -> String:
	return str((so.w.get("objectives") as Objectives).current().get("id", ""))


static func _until_target(tree: SceneTree) -> void:
	for i: int in 120:
		if is_instance_valid(WorldParcels.here) and not WorldParcels.here.def.is_empty() and WorldParcels.here.target() is Vector3:
			return
		await WalkPlanets._wait(tree, 0.5)


## Lumi stands before what the card's marker shows, and E is pressed.
static func _press_there(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var spot: Variant = WorldParcels.here.target()
	WalkPlanets._check(spot is Vector3, "the marker shows where")
	if not spot is Vector3:
		return
	var at: Vector3 = spot
	var lumi: Patch = so.w.get("patch")
	var side: Vector3 = (lumi.global_position - at).slide(at.normalized()).normalized()
	if side.length() < 0.5:
		side = SphereGrid.frame(at.normalized()).x
	for i: int in 40:  # a letter that comes a while after the landing is closed first
		WalkPlanets._stand(so, lumi, so.globe.terrain.ground((at + side * 1.6).normalized()), at)
		await WalkPlanets._wait(tree, 1.0)
		if lumi.input.enabled and WorldParcels.here._quiet():
			break
		if bool(so.w.call("any_modal_open")) or StoryScene.busy(so.w):  # or a film of Verdance's own story
			await WalkPlanets._tap(tree, "ui_cancel")
		if i in [4, 20]:
			var open: Array = []
			for n: Node in so.w.find_children("*", "", true, false) + tree.root.get_children():
				if typeof(n.get("is_open")) == TYPE_BOOL and n.get("is_open"):
					open.append(n.name)
			print("%s held: modal %s screen %s juno %s view %s film %s open %s" % [TAG, so.any_modal_open(), so.any_screen_open(), JunoHub.of(so.w) != null and JunoHub.of(so.w).holds_play(), so.cam.view, str(tree.get_nodes_in_group(StoryScene.FILMS).map(func(n: Node) -> String: return str(n.get_parent().get_script().resource_path))), open])
	if WorldParcels.here._ghost != null:  # the young tree stands where he looks: step round until it fits
		for i: int in 8:
			if WorldParcels.here._ghost.visible:
				break
			WalkPlanets._stand(so, lumi, so.globe.terrain.ground((at + side.rotated(at.normalized(), TAU * i / 8.0) * 1.6).normalized()), at)
			await WalkPlanets._wait(tree, 0.6)
	print("%s E here: '%s', input %s, %.1f m away" % [TAG, (so.w.get("interactables") as Interactables).prompt(lumi.global_position), str(lumi.input.enabled), lumi.global_position.distance_to(at)])
	await WalkPlanets._tap(tree, "interact")
	await WalkPlanets._wait(tree, 0.4)


## What follows a failure here would only repeat it.
static func _stuck() -> bool:
	return not WalkPlanets._fails.is_empty()


static func _shot(tree: SceneTree, what: String) -> void:
	var dir: String = DevHooks.get_s("parcel-shots", "")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [dir, what])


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
		var hours: PackedStringArray = []
		for n: int in range(1, 5):
			hours.append("%.2f" % (float(RemoteProgress.estimate(snap, {"away_s": 3600.0 * n})["gain"]) * 100.0))
		print("%s   points gained after 1, 2, 3 and 4 hours away: %s" % [TAG, ", ".join(hours)])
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


# --- The real ending --------------------------------------------------------------------------

const KEEP: int = 12  # hexes left near Lumi to choose the last one from


## Hands over the ground that counts (STAGED), all but one hex, and cleans that one with the scoop.
static func _clean(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var k: int = Homeward.current_planet()
	var pn: String = Homeward.planet_name(k)
	var share: float = DevHooks.get_f("whole-game-share", 1.0)
	var sm: SiteManager = so.sites.sm
	var p: Patch = so.w.get("patch") as Patch
	var left: Array[int] = _dirty(sm)
	left.sort_custom(func(a: int, b: int) -> bool:
		return sm.grid.centers[a].distance_squared_to(p.global_position.normalized()) < sm.grid.centers[b].distance_squared_to(p.global_position.normalized()))
	var counts: Vector2i = sm.planet_counts()
	var hand: int = maxi(0, ceili(counts.y * share) - counts.x if share < 1.0 else left.size() - KEEP)
	print("%s STAGED: %d of %s's %d hexes are handed over" % [TAG, hand, pn, counts.y])
	for i: int in hand:
		_hand_over(so, left.pop_back())
		if i % 400 == 0:
			await tree.process_frame
	if share < 1.0:
		await WalkPlanets._wait(tree, 12.0)
		WalkPlanets._check(Homeward.stored_pct(k) >= share - 0.0001, "%s counts %.2f%%" % [pn, Homeward.stored_pct(k) * 100.0])
		_say("end", so)
		SaveManager.save_game()
		return
	WalkPlanets._check(is_equal_approx(Homeward.cap_for(k), 1.0), "nothing caps %s: every tool it needs is on board (%s)" % [pn, str(Homeward.techs())])
	if left.is_empty():
		print("%s   %s's ground was clean already and waited for its tools" % [TAG, pn])
	elif not await _last_piece(so, p, left):
		return
	var shown: String = Homeward.GREEN_SHOWN if k == 0 else "%s_restored" % str(Homeward.planet_def(k)["id"])
	for i: int in 400:
		if Homeward.restored(k) and Homeward.beat_done(shown):
			break
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(Homeward.restored(k), "%s is at 100%% (%.4f%%)" % [pn, Homeward.stored_pct(k) * 100.0])
	WalkPlanets._check(Homeward.beat_done(shown), "its finish moment played")
	var relic: String = str(Homeward.planet_def(k).get("relic", ""))
	WalkPlanets._check(relic == "" or relic in Homeward.relics(), "its relic is on board (%s)" % str(Homeward.relics()))
	await WalkPlanets._wait(tree, 6.0)
	so = await _again(so)
	if so != null:
		WalkPlanets._check(Homeward.restored(k), "Continue: %s is still at 100%%" % pn)
		_say("end", so)


## All but one of `left` are handed over, and Lumi cleans that one. False: there was none to clean.
static func _last_piece(so: SliceOrbit, p: Patch, left: Array[int]) -> bool:
	var tree: SceneTree = so.w.get_tree()
	var sm: SiteManager = so.sites.sm
	var k: int = Homeward.current_planet()
	var last: int = await _last_hex(so, p, left)
	WalkPlanets._check(last >= 0, "a hex with junk Lumi can lift is left")
	if last < 0:
		return false
	for c: int in left:
		if c != last:
			_hand_over(so, c)
	await WalkPlanets._wait(tree, 6.0)
	var counts: Vector2i = sm.planet_counts()
	WalkPlanets._check(counts.y - counts.x == 1 and not Homeward.restored(k), "one hex is left (%d of %d), %s is not finished yet (%.3f%%)" % [counts.x, counts.y, Homeward.planet_name(k), Homeward.stored_pct(k) * 100.0])
	var scooped: float = float(GameState.stats.get("junk_scooped", 0))
	await _scoop_hex(so, p, last)
	print("%s   Lumi scooped %.0f pieces of the last hex" % [TAG, float(GameState.stats.get("junk_scooped", 0)) - scooped])
	WalkPlanets._check(float(GameState.stats.get("junk_scooped", 0)) > scooped and not sm.cells.is_dirty(last), "Lumi cleaned the last hex with the scoop")
	return true


static func _dirty(sm: SiteManager) -> Array[int]:
	var out: Array[int] = []
	var all: bool = sm.all_regions_count()
	for c: int in sm._region_of:
		if sm.counts_for_pct(c, all) and sm.cells.is_dirty(c):
			out.append(c)
	return out


## As SiteManager.grow restores a cell: no pay and no pickups.
static func _hand_over(so: SliceOrbit, c: int) -> void:
	var sm: SiteManager = so.sites.sm
	var f: SphereField = so.globe.field
	sm.cells.set_junk(c, 0.0)
	if f.materialized[c] == 1:
		f.sweep_cell(c)
	else:
		f.hex_left[c] = 0.0
	SphereWork.sync_clean(sm.cells, f, c)
	var pd: PlanetData = so.globe.get("planet") as PlanetData
	if pd:
		pd.set_junk(c, 0.0)
		pd.mark_clean(c)


## The first of `from` whose pieces Lumi can all lift. He is set down beside it, so its pieces are laid.
static func _last_hex(so: SliceOrbit, p: Patch, from: Array[int]) -> int:
	var f: SphereField = so.globe.field
	for c: int in from:
		var at: Vector3 = f.hex_center(c)
		WalkPlanets._stand(so, p, at + SphereGrid.frame(at.normalized()).x * 2.0, at)
		for i: int in 20:
			await WalkPlanets._wait(so.w.get_tree(), 0.5)
			if WalkTravel._alive_in(f, c) > 0:
				break
		var ok: bool = WalkTravel._alive_in(f, c) > 0 and so.sites.sm.cells.is_dirty(c)
		for q: int in f.hex_pieces[c]:
			ok = ok and (f.piece_alive[q] == 0 or Pace.piece_size(f, q) <= Pace.lift_class())
		if ok:
			return c
	return -1


## The scoop key held beside the nearest piece; a full chest is pressed and set down.
static func _scoop_hex(so: SliceOrbit, p: Patch, c: int) -> void:
	var tree: SceneTree = so.w.get_tree()
	var f: SphereField = so.globe.field
	await WalkPlanets._tap(tree, "tool_scoop")
	for i: int in 200:
		if not so.sites.sm.cells.is_dirty(c):
			return
		if p.compartment.fill >= p.capacity() * 0.9 or not p.carried.is_empty():
			if p.carried.is_empty():
				await WalkPlanets._tap(tree, "cube")
				await WalkPlanets._wait(tree, 0.8)
			await WalkPlanets._tap(tree, "drop")
			await WalkPlanets._wait(tree, 0.3)
		var pid: int = -1
		var best: float = INF
		for q: int in f.hex_pieces[c]:
			var d: float = f.piece_pos[q].distance_to(p.global_position)
			if f.piece_alive[q] != 0 and d < best:
				best = d
				pid = q
		if pid < 0:
			await WalkPlanets._wait(tree, 0.5)
			continue
		var at: Vector3 = f.piece_pos[pid]
		WalkPlanets._stand(so, p, at + SphereGrid.frame(at.normalized()).x * 1.1, at)
		await WalkPlanets._frames(tree, 3)
		await WalkTravel._hold(tree, "scoop", 1.0)


static func _home(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	WalkPlanets._check(Homeward.current_planet() == 0 and Homeward.all_restored() and StoryArc.full(), "on Verdance, all five planets at 100%%, fuel and power full (%s)" % StoryArc.meter_text())
	WalkPlanets._check(not Homeward.done() and Homeward.drive() == 6, "the ending has not played, drive Mk %d" % Homeward.drive())
	await WalkPlanets._open_rocket(so)
	var other: Button = WalkPlanets._find_button(so.sites.picker, WalkPlanets.tr_("Other planets"))
	WalkPlanets._check(other != null, "the rocket's list opens the map")
	if other == null:
		return
	await WalkPlanets._click(tree, other)
	await WalkPlanets._wait(tree, 1.5)
	var map: SystemMap = WalkPlanets._map(so.w)
	var b: Button = null
	for i: int in 8:
		b = WalkPlanets._find_button(map, WalkPlanets.tr_("Build the drive"))
		if b != null:
			break
		await WalkPlanets._tap(tree, "ui_left")
		await WalkPlanets._frames(tree, 4)
	WalkPlanets._check(b != null and not b.disabled, "the map offers the last drive ('%s')" % Homeward.drive_blocker(Homeward.at_home_site(so.w)))
	if b == null or b.disabled:
		return
	await WalkPlanets._click(tree, b)
	await WalkPlanets._wait(tree, 1.0)
	for i: int in 4:
		if not map.is_open and not so.sites.picker.is_open:
			break
		await WalkPlanets._tap(tree, "ui_cancel")
		await WalkPlanets._frames(tree, 6)
	var hd: HomewardDirector = HomewardDirector.of(so.w)
	WalkPlanets._check(Homeward.drive() == 7 and hd._bed != null, "a click builds the rocket home (Mk %d) and its seed bed stands by the pad" % Homeward.drive())
	if hd._bed == null:
		return
	if not await (load("res://tools/walk_homecoming.gd") as GDScript).call("plant_and_fly", so, hd._bed):
		WalkPlanets._check(false, "the ending plays through to free play")
		return
	_say("after the ending", so)
	so = await _again(so)
	if so != null:
		WalkPlanets._check(Homeward.done() and Homeward.all_restored(), "Continue: the ending stays done, all five planets at 100%")
		_say("end", so)
