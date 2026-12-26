class_name OrbitSites
extends Node
## [orbD] Hub sites, rocket hops and the hover-sled on the real slice-on-globe (scenes/slice_orbit.gd).
## OrbitPlanet.build_start_site() makes the SiteManager and the start yard prefab; this node adds
## what needs Lumi and the camera: the manager's focus, the parked hover-sled, hops, the interact
## prompt, planet %, saving the sites' state, and the dev flags:
##   --orbit-hop=N[,M]   rocket hop to hub N (then M) once the slice is up; prints [hop] lines
##   --orbit-sled[=T]    own the sled at tier T and ride it from the start
## Use: OrbitSites.attach(slice_orbit) after the patch, camera and depot exist.

const CrewRide := preload("res://robots/sphere/crew_ride.gd")

var so: SliceOrbit
var sm: SiteManager
var sled: HoverSled
var hop: HubHop
var arriving_from_orbit := false
var flown_in: bool = false  # this world began with a flight: the pad's title says it all (WorldBanner)


static func attach(p_so: SliceOrbit) -> OrbitSites:
	var o := OrbitSites.new()
	o.name = "OrbitSites"
	o.so = p_so
	p_so.w.add_child(o)
	o._setup()
	return o


func _setup() -> void:
	sm = so.globe.site_manager
	var patch: Patch = so.w.get("patch")
	if sm:
		sm.focus_node = patch
		sm.anchors_fixed.connect(_on_anchors_fixed)
		sm.site_built.connect(_on_site_built_keep_out)  # [opus O034]
	HoverSled.register_upgrade()
	if DevHooks.has("orbit-sled"):
		GameState.upgrades[HoverSled.UPGRADE_ID] = clampi(int(DevHooks.get_f("orbit-sled", 1.0)), 1, 3)
	sled = HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = patch
	so.w.add_child(sled)
	var p: SitePrefab = sm.prefab(0) if sm else null
	if p:
		var at: Transform3D = p.global_transform * Transform3D(Basis(), p.anchor_local("rocket_pad").origin + Vector3(7.0, 0, 2.0))
		sled.global_transform = Transform3D(at.basis, so.globe.terrain.ground(at.origin.normalized()))
	if DevHooks.has("orbit-sled"):
		sled.mount()
	var caller := SledCall.new()  # calling a sled that was left behind (Juno, the Sled Post)
	caller.name = "SledCall"
	caller.sites = self
	add_child(caller)
	if p:  # the call spot by the pad, a yard build (systems/camp/sled_post.gd)
		var post := SledPost.new()
		p.add_child(post)
		post.transform = p.anchor_local("rocket_pad") * Transform3D(Basis(), SledPost.POST)
		post.setup(self)
	hop = HubHop.new()
	hop.name = "HubHop"
	so.w.add_child(hop)
	if DevHooks.has("orbit-hop"):
		_dev_hop.call_deferred()
	_wire_survey.call_deferred()
	_build_stations()
	_build_litter()
	BuildBudget.lap("sites: litter")
	_build_hinterland()  # [v3city]
	_build_outskirts()  # [planet-hooks]
	BuildBudget.lap("sites: outskirts")
	_build_water()
	Bellford.attach(so)  # [bellford] the Wend's banks and bridge (a globe with the river only)
	VisionTvs.attach(so)  # [visions] the rare old TVs that show the planet's past
	Races.attach(so)  # races for fun, on foot, by sled and by boat (planet/races/)
	YardGames.attach(so)  # small games to replay, each with something to unlock (planet/games/)
	if DevHooks.has("race"):  # dev: drives one race (tools/race_play.gd)
		so.w.add_child((load("res://tools/race_play.gd") as GDScript).new())
	if DevHooks.has("race-bake"):  # dev: lays the races' courses out (tools/race_bake.gd)
		so.w.add_child((load("res://tools/race_bake.gd") as GDScript).new())
	if DevHooks.has("base-tour"):  # dev: every base side by side (tools/base_tour.gd)
		DevHooks.tool("base_tour").run.call_deferred(self)
	if DevHooks.has("fh-tour"):  # [first-hour] dev: the first hour's looks from one load (tools/first_hour_tour.gd)
		DevHooks.tool("first_hour_tour").run.call_deferred(so)
	if DevHooks.has("soak"):  # dev QA soak (planet/sites/soak_watch.gd)
		SoakWatch.attach(so)
	if DevHooks.has("soak") or DevHooks.has("bale-watch"):  # [v10pace] bales heaped on the pad (tools/bale_watch.gd)
		DevHooks.tool("bale_watch").attach(so)
	if DevHooks.has("site-reach"):
		_reach_audit.call_deferred()
	if DevHooks.has("city-walk"):  # [v3city] dev: walk check of the start town (planet/sites/city_walk.gd)
		CityWalk.run_dev(so)
	if DevHooks.has("spot-probe"):  # [v8fix] dev: what encloses a spot (planet/sites/spot_probe.gd)
		SpotProbe.run_dev.call_deferred(so)
	if DevHooks.has("clock-check") or DevHooks.has("work-watch"):  # dev: a save loads as it was saved whatever the clock says; who works where (tools/clock_check.gd)
		DevHooks.tool("clock_check").run_dev(so)
	if DevHooks.has("rewatch-check"):  # [v11film] dev: watching the opening film again changes nothing (tools/rewatch_check.gd)
		(load("res://tools/rewatch_check.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("rewatch-at"):  # [v11film] dev: start a rewatch S seconds in (to render it)
		(load("res://tools/rewatch_check.gd") as GDScript).call("run_at", so)
	if DevHooks.has("walk-opening"):  # [v9a] dev: New Game to the first robot with real input (tools/walk_opening.gd)
		DevHooks.tool("walk_opening").run_dev(so)
	if DevHooks.has("full-run") or DevHooks.has("full-run-log"):  # dev: a timeline of a long run (tools/full_run_log.gd)
		DevHooks.tool("full_run_log").attach(so)
	if DevHooks.has("quit-points") or DevHooks.has("quit-check"):  # dev: quitting and continuing at every story step (tools/quit_points.gd)
		(load("res://tools/quit_points.gd") as GDScript).call("attach", so)
	if DevHooks.has("full-run"):  # dev: from an earned save to the end of Planet 1 with real input (tools/full_run.gd)
		(load("res://tools/full_run.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("explore"):  # dev: a player who leaves the path, at every base (tools/explore.gd)
		(load("res://tools/explore.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("save-storm"):  # [g4] dev: no save may drop live state (tools/save_storm.gd)
		(load("res://tools/save_storm.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("save-anywhere"):  # dev: a save at any moment gives everything back (tools/save_anywhere/)
		(load("res://tools/save_anywhere/save_anywhere.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("walk-pad"):  # [g4pad] dev: the opening on a controller alone (tools/walk_pad.gd)
		(load("res://tools/walk_pad.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("walk-travel"):  # [v9c] dev: the travel steps played with real input (tools/walk_travel.gd)
		DevHooks.tool("walk_travel").run_dev(so)
	if DevHooks.has("walk-bellford"):  # [bellford] dev: the Wend Bridge broken, repaired and crossed with real input (tools/walk_bellford.gd)
		DevHooks.tool("walk_bellford").run_dev(so)
	if DevHooks.has("walk-journey"):  # [journey] dev: the walk to the second base and its rocket, real input (tools/walk_journey.gd)
		DevHooks.tool("walk_journey").run_dev(so)
	if DevHooks.has("base-shots"):  # [art-bases] dev: the start yard at each build stage (tools/base_shots.gd)
		DevHooks.tool("base_shots").run_dev(so)
	if DevHooks.has("yard-spots"):  # dev: every machine of the start yard on its own ground (tools/yard_spots.gd)
		(load("res://tools/yard_spots.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("walk-planets"):  # [planets] dev: Verdance to Ochre and back with real input (tools/walk_planets.gd)
		DevHooks.tool("walk_planets").run_dev(so)
	if DevHooks.has("whole-game"):  # dev: one earned save through all five planets (tools/whole_game.gd)
		(load("res://tools/whole_game.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("walk-landing"):  # dev: a new planet landed on with nothing standing (tools/walk_landing.gd)
		DevHooks.tool("walk_landing").run_dev(so)
	if DevHooks.has("shuttle-shots"):  # [art5] dev: frames of the shuttle and its hops (tools/shuttle_shots.gd)
		DevHooks.tool("shuttle_shots").run_dev(so)
	if DevHooks.has("walk-goals"):  # [v9d] dev: every goal can complete, one of each kind played with real input (tools/walk_goals.gd)
		DevHooks.tool("walk_goals").run_dev(so)
	if DevHooks.has("walk-stations"):  # dev: every far base's machines built and its robots at work (tools/walk_stations.gd)
		DevHooks.tool("walk_stations").run_dev(so)
	if DevHooks.has("walk-fabricator"):
		(load("res://tools/walk_fabricator.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("walk-map"):  # [v10ui] dev: the map turned, zoomed and closed with a real mouse (tools/walk_map.gd)
		DevHooks.tool("walk_map").run_dev(so)
	if DevHooks.has("step-shots"):  # [v9d] dev: a rendered frame as each story step starts (tools/step_shots.gd)
		DevHooks.tool("step_shots").run_dev(so)
	if DevHooks.has("walk-sled"):  # dev: the boost charge, the sled's levels and calling it (tools/walk_sled.gd)
		DevHooks.tool("walk_sled").run_dev(so)
	if DevHooks.has("walk-jump"):  # [v11jump] dev: Lumi's hop played with real keys (tools/walk_jump.gd)
		DevHooks.tool("walk_jump").run_dev(so)
	if DevHooks.has("walk-islet"):  # [bughunt] dev: off the sled over a lake, onto an islet and back (tools/walk_islet.gd)
		DevHooks.tool("walk_islet").run_dev(so)
	if DevHooks.has("walk-screens"):  # dev: screens stacked with real keys and a controller (tools/walk_screens.gd)
		DevHooks.tool("walk_screens").run_dev(so)
	if DevHooks.has("walk-input"):  # dev: input edge cases with real keys, wheel, trackpad (tools/walk_input.gd)
		DevHooks.tool("walk_input").run_dev(so)
	if DevHooks.has("walk-radio"):  # [v10snd] dev: the first CD and the radio, real input (tools/walk_radio.gd)
		DevHooks.tool("walk_radio").run_dev(so)
	if DevHooks.has("walk-treasures"):  # [treasures] dev: a treasure and a hidden CD found and kept, real input (tools/walk_treasures.gd)
		DevHooks.tool("walk_treasures").run_dev(so)
	if DevHooks.has("find-proof"):  # dev: every find of the planet, base by base (tools/find_proof.gd)
		(so.get("w") as Node).add_child.call_deferred((load("res://tools/find_proof.gd") as GDScript).new())
	if DevHooks.has("baler-spot"):  # dev: the auto-baler never lands in a house or on a prop (tools/baler_spot.gd)
		(load("res://tools/baler_spot.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("bale-spots"):  # [v15qa] dev: a bale at every station's E spot can be picked up (tools/bale_spots.gd)
		DevHooks.tool("bale_spots").run_dev(so)
	if DevHooks.has("mesh-at"):  # [v15qa] dev: what is drawn and what is solid at a spot (tools/mesh_at.gd)
		DevHooks.tool("mesh_at").run_dev(so)
	if DevHooks.has("cam-wall"):  # [v15qa] dev: the play camera never in or behind a wall where Lumi can stand (tools/cam_wall.gd)
		DevHooks.tool("cam_wall").run_dev(so)
	if DevHooks.has("beam-audit"):  # dev: the purple mission beam at every step of the game (tools/beam_audit.gd)
		DevHooks.tool("beam_audit").run_dev(so)
	if DevHooks.has("walk-home"):  # [v9b] dev: the home steps after the first robot, real input (tools/walk_home.gd)
		DevHooks.tool("walk_home").run_dev(so)
	if DevHooks.has("fx-burst"):  # [fx] dev: rendered frame bursts of the core loop (tools/fx_burst.gd)
		DevHooks.tool("fx_burst").run_dev(so)
	if DevHooks.has("fx-outline-probe"):  # [fx] dev: where the goal hex's outline is drawn (tools/fx_burst.gd)
		DevHooks.tool("fx_burst").run_outline_probe(so)
	if DevHooks.has("walk-dance"):  # [dance] dev: Lumi dances when left alone, a key ends it (tools/walk_dance.gd)
		DevHooks.tool("walk_dance").run_dev(so)
	if DevHooks.has("dance-film"):  # [dance] rendered: his dances from the play camera
		DevHooks.tool("walk_dance").run_film(so)
	if DevHooks.has("fx-walk"):  # [fx] dev: the clean trail and the hex's wipe with real keys (tools/fx_burst.gd)
		DevHooks.tool("fx_burst").run_walk(so)
	if DevHooks.has("art-guard"):  # [artguard] dev: what new art can break (tools/art_guard.gd, tools/art_guard.sh)
		(load("res://tools/art_guard.gd") as GDScript).call("run_dev", so)
	if DevHooks.has("art-guard-views"):  # [artguard] rendered: four fixed views, draw calls and memory
		(load("res://tools/art_guard.gd") as GDScript).call("run_views", so)
	if DevHooks.has("target-reach"):  # [v4world] dev: every collectible and objective target reachable (planet/sites/target_audit.gd)
		TargetAudit.run_dev(so)
	if DevHooks.has("planet-smoke"):  # [v7planet] dev: any planet boots, walks, hops, wakes, saves (planet/sites/planet_smoke.gd)
		PlanetSmoke.run_dev(so)
	if prepare_arrival():
		flown_in = true
		_arrive.call_deferred()
	if DevHooks.has("orbit-home"):  # dev: --orbit-home, the Homeward launch (drive Mk VII + last seed given)
		Homeward.state()["drive"] = maxi(Homeward.drive(), 7)
		GameState.flags["home_last_seed"] = true
		get_tree().create_timer(2.0).timeout.connect(func() -> void: HomewardDirector.launch_home(so.w))
	if DevHooks.has("orbit-planet-hop"):  # dev: --orbit-planet-hop=K, the interplanet rocket to planet K
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			await Loader.wait_done()  # a slow build outlasts the two seconds
			await get_tree().create_timer(2.0).timeout
			launch_planet(Homeward.PLANET_BASE - int(DevHooks.get_f("orbit-planet-hop", 1.0))))


## The destination must own the ship before the first possible checkpoint,
## including one taken while the landing animation is still queued. Older
## arrivals that missed the touchdown signal can recover their ship here too.
static func prepare_arrival() -> bool:
	if GameState.flags.get("arrived_from_rocket", false) or DevHooks.has("orbit-arrive"):
		GameState.orbit["rocket_owned"] = true
		GameState.orbit["rocket_site"] = 0
		# The inbound ship lands at the start yard. Restoring the previous
		# local pose would build and stream a distant town before touchdown.
		# Keep this world's cargo. Only the live slot loses its stale pose.
		var pilot: Dictionary = GameState.orbit.get("lumi", {})
		pilot.erase("at")
		pilot.erase("fwd")
		GameState.flags.erase("arrived_from_rocket")
		return true
	if not GameState.orbit.get("rocket_owned", false) and Homeward.current_planet() >= 0 \
			and Homeward.drive() >= 5 and Homeward.world_of(1) >= 0:
		GameState.orbit["rocket_owned"] = true
	return false


static func of(world: Node) -> OrbitSites:
	var o: Variant = world.get("orbit") if world else null
	return (o as SliceOrbit).sites if o is SliceOrbit else null


## [v2map] Owner note 40: the survey map (Tab) is only a map. Travel is at the rocket: it stands on
## the pad of the hub Lumi last landed at (from the base level in data/hub.json "rocket_level", or once Lumi
## has flown), and E there opens the destination list (ui/rocket_picker.gd): the other hubs on
## this globe (a rocket hop), other planets once the system is open, and the Homeward launch.
## Dev: --orbit-survey-launch=N still flies to the Nth hub in that list; --rocket parks it at once.
var picker: RocketPicker
var purpose: HubPurpose  # [v6hubs]
var keepers: BaseKeepers  # [v6pace]
var rocket_spot: Node3D
var _rocket_crew: SphereCrew
var _rocket_at: Vector3
var _site_hub: Dictionary = {}  # site index -> planet.hubs index


func _wire_survey() -> void:
	if sm == null:
		return
	var pl: PlanetData = so.globe.planet
	for k: int in pl.hubs.size():
		for i: int in sm.sites.size():
			if int(sm.sites[i]["cell"]) == pl.hubs[k]:
				_site_hub[i] = k
	var gv: Variant = so.w.get("globe")
	if gv is GlobeView:
		(gv as GlobeView).travel_in_map = false
	picker = RocketPicker.new()
	picker.name = "RocketPicker"
	so.w.add_child(picker)
	picker.entries_fn = _picker_destinations
	picker.blocker_fn = func() -> String: return tr("The rocket is in flight.") if hop.flying or so.w.get("launching") == true else ""
	picker.planets_open = func() -> bool: return Homeward.system_open()
	picker.open_planets = _open_planets
	picker.home_ready = func() -> bool: return HomewardDirector.home_ready(so.w)
	picker.launch_home = func() -> void: HomewardDirector.launch_home(so.w)
	picker.picked.connect(func(site: int) -> void: hop_to(site))
	picker.picked_with_robot.connect(func(site: int, passenger: Dictionary) -> void: hop_to(site, passenger))
	picker.closed.connect(func() -> void:
		if Subtitles.current:
			Subtitles.current.hush(0.0)  # the line waits and plays on after
		if not hop.flying and not (so.layers and so.layers.system_map and so.layers.system_map.is_open):
			so.on_modal_closed())
	rocket_spot = Node3D.new()
	rocket_spot.name = "RocketSpot"
	add_child(rocket_spot)
	_register_rocket()
	hop.hopped.connect(func(to_i: int) -> void:
		GameState.orbit["rocket_site"] = to_i
		GameState.orbit["rocket_owned"] = true
		GameState.orbit["hubs_flown"] = landing_history(to_i)
		# Interaction and collision follow the ship as soon as the pilot
		# regains control, even before the next half-second pad refresh.
		_sync_rocket())
	purpose = HubPurpose.attach(self)  # [v6hubs] every hub's purpose: arrival, local steps, the wake
	FarYard.attach(self)  # [v10base] every far base's bin, and the build spots for its bench, locker and Bot Bay
	keepers = BaseKeepers.attach(self)  # [v6pace] woken bases clean their own region while Lumi is away
	# What the player needs before the click: how far along, and that a short wallet still flies.
	# Each row shows its own fare.
	picker.planet_line_fn = func() -> String:
		if not HubPlan.has_plan(sm.planet_id):
			return ""
		var awake := HubPlan.awake_progress(sm.planet_id)
		var line := tr("Bases awake: %d of %d") % [awake.x, awake.y]
		if GameState.can_afford(Currencies.CUBES, BigNum.from_float(Hub.flight_cost())):
			return line
		return "%s\n%s" % [line, tr("You can fly even if you can't pay the full price.")]
	_sync_rocket()
	if DevHooks.has("orbit-rocket-open"):  # dev: open the rocket's list after T s; prints its rows
		get_tree().create_timer(DevHooks.get_f("orbit-rocket-open", 3.0)).timeout.connect(func() -> void:
			_sync_rocket()
			open_rocket()
			print("[rocket] parked %s at site %d, list %s, prompt '%s'" % [rocket_spot.visible, rocket_site(), str(picker.offered_sites()), rocket_prompt()])
			if DevHooks.has("hop-shots"):  # [v6hubs] dev: a picture of the list
				get_tree().create_timer(0.6, true, false, true).timeout.connect(func() -> void:
					await RenderingServer.frame_post_draw
					DevHooks.save_viewport("%s_picker.png" % DevHooks.get_s("hop-shots", "screenshots/hop")))
			for e: Dictionary in destinations():  # [v6hubs]
				print("[rocket]   site %d: %s | %s | %s | %s | %s%s" % [int(e["site"]), e["name"], e.get("town", ""), e.get("offer", ""), e.get("state", ""), e.get("robots", ""), " | " + str(e["tag"]) if str(e.get("tag", "")) != "" else ""]))
	if DevHooks.has("orbit-survey-launch"):  # dev: fly to the Nth hub of the rocket's list
		await get_tree().create_timer(1.0).timeout
		var keys: Array = picker.offered_sites()
		if keys.is_empty():
			print("[hop] rocket list empty")
			return
		var pick: int = int(keys[clampi(int(DevHooks.get_f("orbit-survey-launch", 1.0)), 0, keys.size() - 1)])
		print("[hop] rocket list %d hubs (at site %d), flying to site %d" % [keys.size(), rocket_site(), pick])
		hop_to(pick)


## Continue decodes numeric IDs as floats. Compare canonical IDs and
## repair repeated landings from older saves without changing visit order.
static func landing_history(arrival := -1) -> Array:
	var visited := {}
	for site: Variant in GameState.orbit.get("hubs_flown", []):
		visited[int(site)] = true
	if arrival >= 0:
		visited[arrival] = true
	return visited.keys()


## Whether Lumi has a rocket on this globe: [v10pace] the player builds it (the shuttle,
## Hub.rocket_built), and once Lumi has flown (a hop or an arrival from another planet) it travels with him.
func rocket_unlocked() -> bool:
	var hub: Variant = so.w.get("hub")
	return DevHooks.has("rocket") or bool(GameState.orbit.get("rocket_owned", false)) \
		or (hub is Hub and Hub.rocket_open((hub as Hub).level))


## The hub whose pad the rocket stands on (the last landing, else the start site).
func rocket_site() -> int:
	return clampi(int(GameState.orbit.get("rocket_site", 0)), 0, maxi(sm.sites.size() - 1, 0)) if sm else 0


## The first climb crashed at Gantry Works. The ship stays there until the crane mends its frame.
## A save from when the wreck could still hop may hold it at another base: that one can fly back.
static func grounded() -> bool:
	return bool(GameState.flags.get("rocket_frame_bent", false)) and PlanetCfg.current_or("verdance") == "verdance" \
		and HubPlan.entry("verdance", int(GameState.orbit.get("rocket_site", 0))).get("id", "") == "gantry_works"


static func grounded_text() -> String:
	return TranslationServer.translate("Rocket: wrecked. Wake the %s to repair it.") % HubPlan.landmark_name("verdance", int(GameState.orbit.get("rocket_site", 0)))


## "~ " is a line to read, with no key (HUD._prompt_text).
func rocket_prompt() -> String:
	return "~ " + grounded_text() if grounded() else tr("E   Rocket: choose where to fly")


func open_rocket() -> void:
	_open_picker(false)


## The one door to the flight list, from the pad and from the planet map.
func _open_picker(local_choice: bool) -> void:
	if picker == null or picker.is_open or hop.flying:
		return
	if grounded():
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(grounded_text(), "hint")
		return
	so.set_input(false)
	if Subtitles.current:  # [v10base] play-tester item 22: a WREN line stayed readable through the list
		Subtitles.current.hush(3600.0)
	# A required tool trip starts with Other planets. An early invitation
	# to go for the drill leaves the local flights in focus.
	var ob := so.w.get("objectives") as Objectives if so.w else null
	picker.open(not local_choice and ob != null and _prefer_planets(ob.current()))


func _prefer_planets(card: Dictionary) -> bool:
	if card.has("_onward"):
		return SystemMap.launch_blocker(so.w, int(card["_onward"])).is_empty()
	if card.has("_tool_trip"):
		return true
	# A crew may reach 15% while the player still needs another yard's
	# Parts. Keep the local selection until the drive can actually be fitted.
	if card.has("_launch_work") or card.has("_survey_stop"):
		return false
	if card.get("key") == "drive_tier":
		var dest := Homeward.current_planet() + 1
		var tier := int(card.get("target", -1))
		return dest < Homeward.planets().size() and Homeward.discovered(dest) \
			and int(Homeward.planet_def(dest).get("nav", 0)) == tier \
			and int(Homeward.next_drive().get("tier", 0)) == tier and Homeward.drive_blocker().is_empty()
	if Homeward.current_planet() != 0:
		return false
	match card.get("id", ""):
		"home_drive_5":
			return Homeward.drive() < 5 and Homeward.drive_blocker().is_empty()
		"home_land_1":
			return Homeward.drive() >= 5 and Homeward.world_of(1) < 0 and SystemMap.launch_blocker(so.w, 1).is_empty()
	return false


## Restored destinations already show their live clean and crew status.
## A pre-walk save can also fly to Garden Row before its windpump is awake.
static func destination_offer(planet: String, site: int) -> String:
	if HubPlan.is_home(planet, site) or HubPlan.woken(site):
		return ""
	var entry := HubPlan.entry(planet, site)
	if entry.get("first_rocket", false):
		return HubPlan.reason(planet, site)
	return str(entry.get("desc", ""))


## The rocket's list: [{site, name, km, town, offer, state, robots, tag, home, next}].
## [v6hubs] With a hub plan (data/planets.json hubs): home first, then the next hub of the path,
## then the other hubs the plan lists (restored or visited, extras once the path is done), nearest
## first, never capped. Without one: the six nearest hubs.
func destinations() -> Array:
	var out: Array = []
	if sm == null:
		return out
	var from_i: int = rocket_site()
	var here: Vector3 = sm.pad_xf(from_i).origin.normalized()
	var R: float = so.globe.terrain.R
	var plan: bool = HubPlan.has_plan(sm.planet_id)
	var next_i: int = HubPlan.next_site(sm.planet_id) if plan else -1
	for i: int in sm.sites.size():
		if i == from_i or (not _site_hub.is_empty() and not _site_hub.has(i)):
			continue
		if plan and not HubPlan.listed(sm.planet_id, i):
			continue
		var d: Vector3 = (sm.sites[i]["transform"] as Transform3D).origin.normalized()
		var e: Dictionary = {"site": i, "name": site_name(i), "km": here.angle_to(d) * R / 1000.0}
		if plan and not HubPlan.entry(sm.planet_id, i).is_empty():
			e["home"] = HubPlan.is_home(sm.planet_id, i)
			e["next"] = i == next_i and HubPlan.is_main(sm.planet_id, i)
			e["town"] = purpose.town_name(i) if purpose else HubPlan.town_name(sm.planet_id, i)
			e["offer"] = tr(destination_offer(sm.planet_id, i))
			e["state"] = purpose.status_text(i) if purpose else ""
			# A local crew now gets to work before the landmark wakes.
			e["robots"] = purpose.crew_line(i) if purpose and (bool(e["home"]) or HubPlan.woken(i) or HubPlan.seen(i)) else ""
			e["tag"] = tr("HOME") if bool(e["home"]) else (tr("NEXT STOP") if bool(e["next"]) else "")
			if not bool(e["home"]) and not HubPlan.woken(i) and not HubPlan.seen(i) and HubPlan.at_limit(sm.planet_id):
				e["locked"] = tr("Upgrade the rocket first")  # the rocket's tier (RocketTiers.hub_limit)
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = 0 if bool(a.get("home", false)) else (1 if bool(a.get("next", false)) else 2)
		var rb: int = 0 if bool(b.get("home", false)) else (1 if bool(b.get("next", false)) else 2)
		return ra < rb if ra != rb else float(a["km"]) < float(b["km"]))
	return out if plan else out.slice(0, 6)


## Only the open picker needs to check the crew's jobs. Juno and the
## ongoing survey also query destinations while the player walks.
func _picker_destinations() -> Array:
	var rows := destinations()
	var from_i := rocket_site()
	for e: Dictionary in rows:
		e["fare"] = HubHop.fare(sm.planet_id, from_i, int(e["site"]))
		CrewRide.offer(self, from_i, e)
		# Match the climb WREN proposes, even after a supply trip home.
		# Once Gantry has been visited its usual shipyard offer returns.
		if not e.has("locked") and HubHop.first_diversion(sm.planet_id, from_i, e.site):
			e["offer"] = tr(HubPlan.reason(sm.planet_id, e.site))
			e["preferred"] = true
	if HubPlan.has_plan(sm.planet_id):
		var ob := so.w.get("objectives") as Objectives if so and so.w else null
		var card := ob.current() if ob else {}
		var stop := str(card.get("_survey_stop", ""))
		if ob and stop.is_empty():
			stop = ob.flight_destination(card)
		if ob and stop.is_empty() and card.has("_goal"):
			var juno := GlimDirector.of(ob.world)
			if juno:
				stop = juno.guide.invited_stop(ob, card)
		_return_offers(rows, stop, sm.planet_id)
	return rows


## The card names one unlocked flight. Bring it into view beside Home
## without changing the distance order Juno uses when choosing a town.
static func _return_offers(rows: Array, stop: String, planet := "verdance") -> void:
	var guided := PlanetSteps.guided(planet)
	var marked := -1
	var pickup := -1
	for j: int in rows.size():
		var row: Dictionary = rows[j]
		var site := int(row.site)
		if guided and not HubPlan.is_main(planet, site) and not HubPlan.woken(site) and HubPlan.entry(planet, site).has("gift"):
			row["gift"] = HubPlan.entry(planet, site).get("gift", {})
		if not stop.is_empty() and row.name == stop and not row.has("locked") and not row.get("home", false):
			marked = j
		if pickup < 0 and row.get("pickup", false) and not row.has("locked"):
			pickup = j
	if marked >= 0:
		var slot := 1 if rows[0].get("home", false) else 0
		var pick: Dictionary = rows.pop_at(marked)
		pick.tag = TranslationServer.translate("NEXT STOP")
		pick.preferred = true  # Confirm follows the card. Up still reaches Home from a far yard.
		rows.insert(slot, pick)
	elif guided and pickup > 0 and stop.is_empty() and HubPlan.next_site(planet) < 0:
		# At ten yards or more a spare robot can be several screens down.
		# Show the closest pickup near Home without marking it as a mission.
		var slot := 1 if rows[0].get("home", false) else 0
		var source: Dictionary = rows.pop_at(pickup)
		rows.insert(slot, source)


func site_name(i: int) -> String:
	var pn: String = HubPlan.hub_name(sm.planet_id, i) if sm else ""  # [v6hubs] the hub's own name
	if pn != "":
		return pn
	var pl: PlanetData = so.globe.planet
	if _site_hub.has(i):
		var cell: int = pl.hubs[int(_site_hub[i])]
		if pl.city[cell] >= 0:
			return tr(str(pl.cities[pl.city[cell]]["name"]))
		return tr("%s site") % PlanetData.biome_name(pl.biome[cell])
	return tr("Base %d") % i


func _open_planets() -> void:
	var m: SystemMap = so.layers.system_map if so.layers else null
	var d: HomewardDirector = HomewardDirector.of(so.w)
	if d and d.map:
		m = d.map
	if m == null:
		so.on_modal_closed()
		return
	# "Bases on this planet" is an explicit request for the local list.
	m.on_here = _open_picker.bind(true)
	m.open_map(false, true)


## Keeps the parked rocket on its pad (shown once unlocked and the pad's site is built).
func _sync_rocket() -> void:
	if rocket_spot == null or sm == null:
		return
	var i: int = rocket_site()
	var p: SitePrefab = sm.prefab(i)
	var on: bool = rocket_unlocked() and p != null and p.is_built and p.is_inside_tree()
	rocket_spot.visible = on
	if hop.flying:
		_clear_rocket_obstacle()
		return
	var ship: ShipModel = hop.parked()
	if not on:
		_clear_rocket_obstacle()
		if ship:
			ship.visible = false
			HubHop.set_solid(ship, false)  # [v15qa] hidden: no invisible wall
		return
	var h := Hitch.t()
	var xf: Transform3D = sm.pad_xf(i)
	rocket_spot.global_transform = xf
	# The planetary drive supplies the later hulls, including the seed vault.
	# Rebuilding this model also removes its old solid. Refit it below.
	var look: int = ShipTiers.look()
	if ship == null:
		ship = hop.park(xf, look)
	elif not ShuttleBuild.building:
		ship.refit(look)
	ship.visible = true
	if ship.global_position.distance_to(xf.origin) > 0.5:
		ship.global_transform = xf
	var fitted := HubHop.set_solid(ship, true)
	if fitted:  # [v15qa] QA V15: Lumi walked through the parked rocket
		_step_out_of_ship(ship, xf)
	_sync_rocket_obstacle(ship, fitted)
	Hitch.mark("rocket park", h)


## The ship belongs to HubHop, outside the site colliders the crew scans.
## On Continue the solid can already be in place when the crew first loads.
func _sync_rocket_obstacle(ship: ShipModel, fitted: bool) -> void:
	var crew := so.crews.crew if so.crews else null
	if crew == null or not crew.smart() or crew.surface == null:
		return
	if not fitted and crew == _rocket_crew and ship.global_position == _rocket_at:
		return
	if not hop.boarded.is_connected(_clear_rocket_obstacle):
		hop.boarded.connect(_clear_rocket_obstacle)
	_rocket_crew = crew
	_rocket_at = ship.global_position
	# Use the actual solid's reach. The corners of a box around both wings
	# and the nose could cover the spot where Lumi and a passenger step off.
	var reach_sq := 0.0
	for v: Vector3 in HubHop.solid_shape(ship).get_faces():
		reach_sq = maxf(reach_sq, v.x * v.x + v.z * v.z)
	crew.set_obstacles("rocket", [[crew.surface.up_at(_rocket_at), sqrt(reach_sq)]])


func _clear_rocket_obstacle() -> void:
	if is_instance_valid(_rocket_crew):
		_rocket_crew.set_obstacles("rocket", [])
	_rocket_crew = null


## [v15qa] The rocket has just become solid (built on the pad, or an old save with Lumi standing
## where it stands): if Lumi is in it, he is put where he steps out after a flight.
func _step_out_of_ship(ship: ShipModel, pad: Transform3D) -> void:
	var lumi: Patch = so.w.get("patch") as Patch
	if lumi == null or not lumi.is_inside_tree():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(ship) or not is_instance_valid(lumi) or hop.flying:
		return
	var local: Vector3 = ship.global_transform.affine_inverse() * lumi.global_position
	if Vector2(local.x, local.z).length() > HubHop.SOLID_REACH_M + 0.6:
		return
	var body: Node = ship.get_node_or_null(HubHop.SOLID_NAME)
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = PhysLayers.PROP
	var up: Vector3 = lumi.global_position.normalized()
	var inside: bool = false
	for h: float in [0.5, 0.9, 1.3]:  # a hollow shell: his middle may be inside it without touching
		q.transform = Transform3D(Basis(), lumi.global_position + up * h)
		for hit: Dictionary in lumi.get_world_3d().direct_space_state.intersect_shape(q, 8):
			inside = inside or hit.get("collider") == body
	var box: bool = absf(local.x) < 1.3 and local.z > -3.2 and local.z < 3.2  # in the hull's own footprint
	if not inside and not box:
		return
	var step: Vector3 = pad * hop._free_side(pad, so.cam, so.globe.terrain)
	var north: Vector3 = -SphereGrid.frame(step.normalized()).z
	lumi.place_on_sphere(so.globe.terrain.ground(step.normalized()), north)
	print("[rocket] Lumi stood in the parked rocket: put beside it")


var _rocket_t: float = 0.0
var _rocket_registered: bool = false
const BOARDING_RADIUS := 6.5


## E can board with a stack. Only the active rocket entry takes precedence
## over placing a bale, so another machine beside the pad cannot take the key.
static func boarding_prompt(world: Node, pos: Vector3) -> String:
	var sites := of(world)
	if grounded() or not sites or not is_instance_valid(sites.rocket_spot) or not sites.rocket_spot.is_visible_in_tree():
		return ""
	# Avoid scanning the whole interaction list while hauling across town.
	# Allow for the deck and jump height before checking the actual reach.
	if pos.distance_squared_to(sites.rocket_spot.global_position) > (BOARDING_RADIUS + 1.0) ** 2:
		return ""
	var ia := world.get("interactables") as Interactables
	if ia and ia.nearest(pos).get("node") == sites.rocket_spot:
		return sites.rocket_prompt()
	return ""


## [v9c] The rocket's E entry. This runs (deferred) before the yard's Interactables exist, so the
## entry never took and E at the rocket did nothing: no way to fly at all with real input (the bot
## and the hub walkthrough call hop_to). Retried from _process until it takes, as HubPurpose does.
func _register_rocket() -> bool:
	if _rocket_registered or rocket_spot == null:
		return _rocket_registered
	var ia: Variant = so.w.get("interactables")
	if ia is Interactables:
		var e := (ia as Interactables).register(rocket_spot, BOARDING_RADIUS, rocket_prompt, open_rocket, func() -> bool: return rocket_spot.visible and not hop.flying and not ShuttleBuild.building and not _bench_nearer())  # [v10pace] not while it is being put together
		e["over_sled"] = true  # a sled parked here leaves E to the flight list (HoverSled.takes_e)
		_rocket_registered = true
	return _rocket_registered


## [h4] The ship's long reach covers a workbench beside the pad (Rime: E at the marked spot opened the
## flight list, so the bench could not be built there). What Lumi stands closer to has E.
func _bench_nearer() -> bool:
	var p := so.w.get("patch") as Node3D
	if p == null or so.globe == null or not so.near_bench():
		return false
	return p.global_position.distance_squared_to(so.bench_position()) < p.global_position.distance_squared_to(rocket_spot.global_position)


func _process(delta: float) -> void:
	if not _late_q.is_empty():  # [v6qa]
		_sweep_late_step()
	_rocket_t += delta
	if _rocket_t >= 0.5:
		_rocket_t = 0.0
		_register_rocket()
		_sync_rocket()


## Save before "launching" blocks writes. Closing the map reveals the old
## town's layer again, so release its title and WREN hold only once we board.
func _begin_launch() -> bool:
	if grounded():
		return false
	SaveManager._fail_quiet_until = 0  # a refused launch always says why
	if not SaveManager.save_game() and CradleMode.persist:
		return false
	so.w.set("launching", true)
	# Include the last cells between the director's periodic survey and
	# the pad save, before the first frame of the ascent.
	var director := HomewardDirector.of(so.w)
	if director and sm:
		director.record_survey(sm.planet_fraction())
	if purpose:
		purpose.dismiss_title()
	return true


## The interplanet rocket from this globe (SystemMap -> HomewardDirector): lift off from the
## nearest hub's pad, then Homeward switches worlds; the new globe lands Lumi on its start site.
## PLANET_BASE - k changes worlds. HOME stays in this scene for the orbital reunion.
func launch_planet(target: int) -> bool:
	if target == Homeward.HOME:
		return await launch_home()
	var k: int = Homeward.PLANET_BASE - target
	if k < 0 or k >= Homeward.planets().size() or k == Homeward.current_planet():
		return false
	if sm == null or hop.flying or so.w.get("launching") == true or not Homeward.first_launch_allowed(k):
		return false
	EndingWatch.leaving()  # before the pad save: nothing is written once the rocket is off
	if not _begin_launch():
		return false
	var from_i: int = sm.nearest if sm.nearest >= 0 else 0
	var patch: Patch = so.w.get("patch")
	if not await hop.depart_with(sm, patch, so.cam, so.globe.terrain, from_i):
		so.w.set("launching", false)
		return false
	GameState.flags["arrived_from_rocket"] = true
	print("[hop] interplanet to %s" % Homeward.planet_name(k))
	var source_library: Variant = GameState.flags.get("songs")
	if not Homeward.travel_to_planet(k, get_tree()):
		GameState.flags.erase("arrived_from_rocket")
		hop.cancel_departure(sm, patch, so.cam, so.globe.terrain, from_i)
		_sync_rocket()
		so.w.set("launching", false)
		if not so.any_screen_open():
			so.on_modal_closed()
		return false
	var deck := Tunes.director()
	if deck:
		deck.carry_case_request(source_library)
	return true


## Prepare free play under the veil as the ship leaves the planet. No landing
## thud, controller rumble or climb-out should play over the ascent to the Cradle.
func launch_home() -> bool:
	if sm == null or hop.flying or Homecoming.playing or so.w.get("launching") == true:
		return false
	# Preserve the manual last seed if the player quits during takeoff.
	if not _begin_launch():
		return false
	var from_i: int = sm.nearest if sm.nearest >= 0 else 0
	var patch: Patch = so.w.get("patch")
	if not await hop.depart_with(sm, patch, so.cam, so.globe.terrain, from_i):
		so.w.set("launching", false)
		return false
	hop._step_off(sm, patch, so.cam, so.globe.terrain, from_i, true)
	print("[hop] Homeward launch from %s hub %d" % [so.globe.planet_id, from_i])
	var h: Homecoming = Homecoming.play_now(so.w)
	await get_tree().create_timer(0.5).timeout
	hop.clear_veil()
	so.w.set("launching", false)
	return h != null


func _arrive() -> void:
	# OrbitSites attaches before the saved position, drive and camera
	# are restored. Resolve those first, including a return to Verdance.
	if so.w.get("building") == true:
		await so.w.built
	arriving_from_orbit = true
	var ok: bool = await hop.arrive_with(sm, so.w.get("patch"), so.cam, so.globe.terrain, 0)
	arriving_from_orbit = false
	if ok:
		var awards := so.w.get("achievements") as Achievements
		if awards:
			awards.record_landing()
		# The first visit may have no slot yet. A return may still have a
		# stale far-away pad and unclaimed crew earnings on disk.
		SaveManager.save_game(true, true)
	print("[hop] arrived on %s start site: %s" % [so.globe.planet_id, "ok" if ok else "FAIL"])


## The start site's depot follows its anchor if it had to move out of the prefab's geometry.
func _on_anchors_fixed(i: int, p: SitePrefab) -> void:
	if i != 0:
		return
	var d: Variant = so.w.get("depot")
	if d is Node3D and (d as Node3D).get_parent() == p.get_parent():
		(d as Node3D).transform = p.anchor_local("depot")
		if d is Depot:
			(d as Depot).seat_bin(p)  # [v3clear]
		if stations:
			_seat_stations(d as Node3D)


## Ground litter on junk cells near Lumi (planet/sites/sphere_litter.gd, the flat LitterView's
## carpet); the slice's `litter`, so Patch's scoop sweeps it. --no-litter turns it off.
var litter: SphereLitter


## [v3city] The land between the hub towns (planet/sites/hinterland.gd), Verdance only.
var hinterland: Hinterland


func _build_hinterland() -> void:
	if sm == null or not PlanetCfg.has_hinterland(sm.planet_id) or DevHooks.has("no-hinterland"):  # [v7planet] towns planets (data/planets.json hinterland)
		return
	var hubs: Array[Vector3] = _hub_dirs()
	hinterland = Hinterland.new()
	hinterland.name = "Hinterland"
	so.w.add_child(hinterland)
	hinterland.setup(sm.grid, sm.terrain, sm.cells, hubs, int(so.globe.get("seed_value")) if so.globe.get("seed_value") != null else 4471,
		so.globe.call("yard_keep_out") as YardKeepOut if so.globe.has_method("yard_keep_out") else null)
	hinterland.focus = so.w.get("patch")
	hinterland.keep_out_late.connect(_sweep_late_keep_out)  # [v6qa]
	if DevHooks.has("hinter-walk") or DevHooks.has("hinter-walk-at"):  # [v5play] dev: walk check of the hinterland (planet/sites/hinter_walk.gd)
		HinterWalk.run_dev(so, hinterland)
	var fld: Variant = so.globe.get("field")  # [v5look] no junk mounds on the hinterland's roads
	if fld is SphereField:
		(fld as SphereField).pile_block = hinterland.is_track_cell
		(fld as SphereField).before_lay = hinterland.ensure_decided  # [v6qa] roads and buildings decided before junk is laid there
	if DevHooks.has("hinter-goto"):  # [v5look] dev: stand Lumi by the nearest track / house / works (renders)
		hinterland.rebuilt.connect(func() -> void:
			var a: PackedStringArray = DevHooks.get_s("hinter-goto", "track").split(",")
			var lumi: Node3D = so.w.get("patch")
			var spot: Array = hinterland.dev_spot(a[0], lumi.global_position, float(a[1]) if a.size() > 1 else 14.0, float(a[2]) if a.size() > 2 else 0.0)
			if spot.size() == 2:
				var at: Vector3 = spot[0]
				(lumi as Patch).place_on_sphere(at.normalized() * (sm.terrain.R + sm.terrain.height(at.normalized()) + 0.6), spot[1])
				so.cam.reset_frame(spot[1])
				so.cam.snap(), CONNECT_ONE_SHOT)
	if DevHooks.has("hinter-report"):
		get_tree().create_timer(DevHooks.get_f("hinter-report", 20.0)).timeout.connect(func() -> void:
			print("[hinter] %s nearest %s" % [str(hinterland.stats), hinterland.debug_nearest(sm.grid.cell_at((so.w.get("patch") as Node3D).global_position))]))  # [v5look]
	if DevHooks.has("keepout-junk"):  # [v6qa] dev: live junk lying in the keep-out (roads, footprints) round Lumi
		get_tree().create_timer(DevHooks.get_f("keepout-junk", 20.0)).timeout.connect(func() -> void:
			print("[keepout] %d live pieces in the keep-out within 120 m, %d moved off late" % [keep_out_junk(120.0), moved_off_roads]))


func _hub_dirs() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: Dictionary in sm.sites:
		out.append((s["dir"] as Vector3).normalized())
	return out


## [planet-hooks] The land between the bases on a planet that brings its own (core/planet_hooks.gd).
var outskirts: Node3D


func _build_outskirts() -> void:
	if sm == null or hinterland != null or not PlanetHooks.has(sm.planet_id, "outskirts") or DevHooks.has("no-hinterland"):
		return
	var globe: OrbitPlanet = so.globe
	outskirts = PlanetHooks.run(sm.planet_id, "outskirts", so.w, {"planet": sm.planet_id, "grid": sm.grid, "terrain": sm.terrain,
		"cells": sm.cells, "hubs": _hub_dirs(), "seed": globe.seed_value, "keep_out": globe.outskirts_keep_out(), "focus": so.w.get("patch")}) as Node3D
	if outskirts == null:
		return
	if outskirts.has_signal("keep_out_late"):
		outskirts.connect("keep_out_late", _sweep_late_keep_out)
	if outskirts.has_method("is_track_cell"):
		globe.field.pile_block = Callable(outskirts, "is_track_cell")
	if outskirts.has_method("ensure_decided"):
		globe.field.before_lay = Callable(outskirts, "ensure_decided")


## A road or track of the land between the bases runs over this cell.
func is_track_cell(c: int) -> bool:
	if hinterland:
		return hinterland.is_track_cell(c)
	return is_instance_valid(outskirts) and outskirts.has_method("is_track_cell") and bool(outskirts.call("is_track_cell", c))


## [v6qa] Live pieces of made cells within r_m of Lumi whose spot is in the junk keep-out.
func keep_out_junk(r_m: float) -> int:
	var fld: SphereField = so.globe.get("field") as SphereField
	var lumi: Node3D = so.w.get("patch")
	if fld == null or lumi == null or not fld.keep_out.is_valid():
		return -1
	var n: int = 0
	for c: int in sm.grid.cells_within(lumi.global_position.normalized(), r_m):
		if fld.materialized[c] == 0:
			continue
		for pid: int in fld.pieces_in(c):
			if fld.piece_alive[pid] == 1 and bool(fld.keep_out.call(fld.piece_pos[pid].normalized())):
				n += 1
	return n


## [v6qa] The hinterland decided roads or buildings over cells whose junk was already made (made
## before the hinterland existed, during the load): that junk moves off them
## (SphereField.relocate_blocked), a few cells a frame (LATE_SWEEP_US).
func _sweep_late_keep_out(late: PackedInt32Array) -> void:
	var fld: SphereField = so.globe.get("field") as SphereField
	if fld == null:
		return
	for c: int in late:
		for c2: int in sm.grid.cells_around(c, 1):
			if fld.materialized[c2] == 1 and not _late_seen.has(c2):
				_late_seen[c2] = true
				_late_q.append(c2)


## A building the player just placed (the Museum) joined the keep-out: junk already laid within r_m
## of p goes, or moves off it, the same way.
func sweep_ground(p: Vector3, r_m: float) -> void:
	_sweep_late_keep_out(sm.grid.cells_within(p.normalized(), r_m))


## [opus O034] A hub town's buildings and outskirts join the junk keep-out only when the town is
## built. Junk already laid round it (Lumi there first: a fast sled ride in, a second town still
## building ahead of it) lay inside them, out of Lumi's reach yet counted. Sweep it off as the
## hinterland's late keep-out is.
func _on_site_built_keep_out(i: int, _p: SitePrefab) -> void:
	if i <= 0 or sm == null or not PlanetCfg.uses_towns(sm.planet_id):
		return
	var dir: Vector3 = sm.grid.centers[int(sm.sites[i]["cell"])]
	_sweep_late_keep_out(sm.grid.cells_within(dir, OrbitPlanet.VERDANCE_HUB_SITE_M + 30.0))


const LATE_SWEEP_US: int = 1500
var _late_q: Array[int] = []
var _late_seen: Dictionary = {}


func _sweep_late_step() -> void:
	var fld: SphereField = so.globe.get("field") as SphereField
	var jv: SphereJunkView = so.globe.get("junk_view") as SphereJunkView
	var t0: int = Time.get_ticks_usec()
	while not _late_q.is_empty() and Time.get_ticks_usec() - t0 < LATE_SWEEP_US:
		var c: int = _late_q.pop_back()
		_late_seen.erase(c)
		var r: Array = fld.relocate_blocked(c)
		if (r[0] as PackedInt32Array).is_empty() and (r[1] as PackedInt32Array).is_empty():
			continue
		if jv:
			for pid: int in r[0]:
				jv.move_piece(pid, fld.piece_pos[pid])
			for pid: int in r[1]:
				jv.hide_piece(pid)
		so.globe.call("write_cell", c)
		if jv and not (r[1] as PackedInt32Array).is_empty() and fld.check_clean(c):
			so.globe.call("write_cell", c)  # a building took the last of this hex: it counts as cleaned
			jv.refresh_hex(c, true)
			so.on_hex_clean(c, true)
		moved_off_roads += (r[0] as PackedInt32Array).size() + (r[1] as PackedInt32Array).size()
	Hitch.mark("late keep-out sweep", t0 if Hitch.on else 0)


var moved_off_roads: int = 0  # [v6qa] (for checks)


func _build_litter() -> void:
	if DevHooks.has("no-litter") or so.w.get("litter") != null:
		return
	litter = SphereLitter.new()
	litter.name = "Litter"
	so.w.add_child(litter)
	so.w.set("litter", litter)
	litter.setup_globe(so.globe)
	if DevHooks.has("litter-report"):
		for k: int in 3:  # three reports, a report-interval apart (a scoop run shows the sweep)
			get_tree().create_timer(DevHooks.get_f("litter-report", 6.0) * (k + 1)).timeout.connect(func() -> void:
				print("[litter] %d cells laid, %d pieces, slowest cell %.1f ms, near-ring fill max %.1f ms" % [litter.get("_cell").size(), litter.piece_count(), litter.build_max_ms, float(so.globe.stats.get("near_fill_max_ms", 0.0))]))  # [v1world] timings


## Lake surfaces on near water cells (planet/sites/sphere_water.gd). --water-report prints a count.
var water: SphereWater


func _build_water() -> void:
	water = SphereWater.new()
	water.name = "Lakes"
	so.w.add_child(water)
	water.world = so.w
	water.setup_globe(so.globe)
	if DevHooks.has("lake-view"):  # [v4world] dev: Lumi on a lake shore (water look renders)
		SphereWater.dev_view(so)
	if DevHooks.has("sea-view"):  # [water] sea-view: dev, Lumi on the sea shore by Garden Row (tools/sea_view.gd)
		load("res://tools/sea_view.gd").call("run", so)
	if DevHooks.has("water-report"):
		get_tree().create_timer(DevHooks.get_f("water-report", 6.0)).timeout.connect(func() -> void:
			print("[water] %d lake cells shown, %d fish" % [water.count(), water.fish_count()]))


## The flat game's Stations (conveyor feeder, auto-baler, recycler: automation/stations.gd) on the
## start site, in a frame that puts the flat depot spot (0, 0, -1.8) on the site's depot: the
## machines and their belts keep their flat layout round the depot, on the globe.
var stations: Stations


func _build_stations() -> void:
	var dep: Node3D = so.w.get("depot") as Node3D
	if dep == null or Stations.of(so.w) != null:
		return
	stations = Stations.new()
	stations.name = "Stations"
	stations.world = so.w
	# _ready restores belt cargo into the world's Cubes node at the hopper.
	# Set the feeder frame first or the bales stay behind at the site origin.
	_seat_stations(dep)
	dep.get_parent().add_child(stations)
	if "stations" in so.w:
		so.w.set("stations", stations)


## The stations' frame puts their scale spot on the site's depot; the hopper and the recycler stand
## on the site's "stations" and "recycler" anchors.
func _seat_stations(dep: Node3D) -> void:
	stations.transform = dep.transform * Transform3D(Basis(), -Stations.SCALE_POS)
	var p: SitePrefab = sm.prefab(0) if sm else null
	if p and p.anchor("stations") and p.anchor("recycler"):
		var inv: Transform3D = (p.anchor_local("depot") * Transform3D(Basis(), -Stations.SCALE_POS)).affine_inverse()
		stations.seat(inv * p.anchor_local("stations").origin, inv * p.anchor_local("recycler").origin)
	else:
		stations.seat(Stations.CAMP_HOPPER_POS, Stations.CAMP_RECYCLER_POS)


func interact_prompt() -> String:
	var t: String = sled.prompt() if sled else ""
	return ("E   " + t) if t != "" else ""


func planet_fraction() -> float:
	return sm.planet_fraction() if sm else 0.0


## Take the fare, or whatever is there when it is short: an empty wallet never strands Lumi.
## Returns what was paid.
static func _pay_fare(fare: float) -> float:
	var paid := minf(fare, Currencies.have_units(GameState.get_currency(Currencies.CUBES).to_float()))
	return paid if paid > 0.0 and GameState.spend(Currencies.CUBES, BigNum.from_float(paid)) else 0.0


## Rocket hop to hub i from the nearest one.
func hop_to(i: int, passenger: Dictionary = {}) -> bool:
	if sm == null or hop.flying or so.w.get("launching") == true or grounded():
		return false
	var from_i: int = sm.nearest if sm.nearest >= 0 else 0
	var to_i: int = clampi(i, 0, sm.sites.size() - 1)
	var rider := {}
	if not passenger.is_empty():
		if to_i != i or from_i != rocket_site():
			return false
		rider = CrewRide.board(self, from_i, to_i, passenger)
		if rider.is_empty():
			return false
	# No save is written while the ship flies (SaveManager.in_flight), so a quit in flight loads the
	# last save. This one, with Lumi on the ground by the rocket he is boarding, makes that save hold
	# everything up to the lift-off: nothing done at this base in the last minute is lost.
	if purpose and from_i != to_i:
		purpose.dismiss_title()
	# Boarding is transient. The checkpoint still owns this robot at its
	# original bay. Only a completed landing (including a skip) moves it.
	SaveManager.save_game(true, true)
	# Paid after that save, so a quit in flight loses neither the flight nor the fare.
	var paid := _pay_fare(HubHop.fare(sm.planet_id, from_i, to_i))
	var ok: bool = await hop.hop_with(sm, so.w.get("patch"), so.cam, so.globe.terrain, from_i, to_i)
	if not ok and paid > 0.0:
		GameState.settle_order({Currencies.CUBES: paid}, true)
	if not rider.is_empty():
		CrewRide.finish(self, from_i, to_i, rider, ok)
	if ok:
		# Replace the launch checkpoint only after the landed signal has
		# registered the visit, moved the rocket and restored Lumi. A normal
		# return to a familiar base must survive an interruption too.
		SaveManager.save_game(true, true)
	print("[hop] hub %d -> %d: %s, fare %.0f" % [from_i, to_i, "ok" if ok else "refused", paid if ok else 0.0])
	return ok


func save_state() -> Dictionary:
	var d: Dictionary = sm.save_state() if sm else {}
	# [O222] A save made on the sled (autosave, focus-out, quit) remembers it. The sled is saved
	# nowhere else, so Continue parked it back at the start pad and left Lumi wherever he rode:
	# out in a lake, or on an islet that no walk, wade or pocket rescue leaves.
	if sled != null and sled.mounted:
		d["sled_mounted"] = true
	elif sled != null and sled.is_inside_tree() and HoverSled.owned_tier() > 0:
		# Where he left it: Continue put a sled parked out in the hills back on the start pad, a
		# long walk from where he got off (direction + height above the ground, then its basis).
		var at: Transform3D = sled_rest()
		d["sled_at"] = so.globe.to_dirh(at.origin) + SliceOrbit._basis_arr(at.basis)
	return d


## Where the parked sled is, for a save. Called (player/sled_call.gd) and still in the air, that is
## where it is going to land: a save made in those seconds left it hanging in the sky after
## Continue, out of E's reach.
func sled_rest() -> Transform3D:
	var c: SledCall = get_node_or_null("SledCall") as SledCall
	return c.landing() if c != null and c.flying else sled.global_transform


func load_state(d: Dictionary) -> void:
	if sm and not d.is_empty():
		sm.load_state(d)
	# [O222] Saved on the sled: park it under Lumi (as dismount does), so E takes him on again.
	# restore_world has already put him at the saved spot.
	if bool(d.get("sled_mounted", false)) and sled != null and not sled.mounted:
		var patch: Patch = so.w.get("patch")
		if patch != null:
			sled.global_transform = Transform3D(patch.global_basis, patch.global_position)
	elif sled != null and not sled.mounted and HoverSled.owned_tier() > 0 and sled_spot_ok(d.get("sled_at")):
		var at: Array = d["sled_at"]
		sled.global_transform = Transform3D(SliceOrbit._arr_basis(at.slice(4)) if at.size() >= 13 else sled.global_basis, so.globe.from_dirh(at))
	_unstrand_on_load()  # [X001] saves from before the key: the sled is still at the pad


## A saved parked-sled spot that can be used: a direction (not zero) and a height, all numbers.
static func sled_spot_ok(v: Variant) -> bool:
	if not (v is Array) or (v as Array).size() < 4:
		return false
	for x: Variant in (v as Array):
		if not ((x is float or x is int) and is_finite(float(x))):
			return false
	return Vector3(float(v[0]), float(v[1]), float(v[2])).length() > 0.5


## [X001] A save made on the sled before it was remembered (O222) left Lumi, after Continue, on dry
## ground ringed by water with the sled parked back at the start pad. Nothing takes him off: the
## shore clamp stops him at the edge, the pocket rescue calls more than 9 m of dry ground "not a
## pocket", and Upgrades (Hover Jets) open only at the bench. Once on load: if he stands on land
## whose dry cells (flood fill over the hex grid, at most STRAND_MAX_CELLS) close inside water and
## reach no site (pad, rocket, bench), and he cannot hover, park the sled under him, as
## dismount() leaves it; with no sled bought, put him back at the start pad.
const STRAND_MAX_CELLS: int = 4096
const STRAND_SITE_M: float = 40.0
var unstrand_us: int = 0  # cost of the last check (dev probes read it)


func _unstrand_on_load() -> void:
	unstrand()


## [bughunt] Also in play (Patch._pocket_watch, after seconds of pushing with no way on): Lumi got
## off the sled over a lake, waded onto an islet and the sled stayed out over the water, past the
## shore the lake rule stops him at. True when it moved the sled or him.
func unstrand() -> bool:
	var patch: Patch = so.w.get("patch") as Patch
	if patch == null or sm == null or so.globe.field == null or patch.can_hover_water():
		return false
	if sled != null and (sled.mounted or sled.global_position.distance_to(patch.global_position) < HoverSled.REACH):
		return false
	var t0: int = Time.get_ticks_usec()
	var n: int = stranded_land(patch.global_position)
	unstrand_us = Time.get_ticks_usec() - t0
	if n <= 0:
		return false
	if sled != null and HoverSled.owned_tier() > 0:
		sled.global_transform = Transform3D(patch.global_basis, patch.global_position - patch.up() * patch.sphere_motor.ride_height)  # he is on foot here
		print("[unstrand] Lumi on %d cells of land cut off by water: the sled is parked under him (%d us)" % [n, unstrand_us])
	else:
		var p: SitePrefab = sm.prefab(0)
		if p == null:
			return false
		var at: Vector3 = (p.global_transform * Transform3D(Basis(), p.anchor_local("rocket_pad").origin + Vector3(7.0, 0, -2.0))).origin
		patch.place_on_sphere(so.globe.terrain.ground(at.normalized()), patch.forward())
		so.cam.reset_frame(patch.forward())
		so.cam.snap()
		print("[unstrand] Lumi on %d cells of land cut off by water, no sled: back at the start pad (%d us)" % [n, unstrand_us])
	return true


## [bughunt] A sled he got off over a lake stays out there, and from any shore the lake rule keeps
## him off the water: it was gone until the next load (which parks it back at the start pad). When
## he pushes on with no way ahead (Patch._pocket_watch), a sled parked over water comes to him.
func fetch_wet_sled() -> bool:
	var patch: Patch = so.w.get("patch") as Patch
	if patch == null or sled == null or sled.mounted or HoverSled.owned_tier() <= 0 or so.globe.field == null:
		return false
	if patch.can_hover_water() or patch._water_at(patch.global_position) or not patch._water_at(sled.global_position):
		return false
	if sled.global_position.distance_to(patch.global_position) < HoverSled.REACH:
		return false
	sled.global_transform = Transform3D(patch.global_basis, patch.global_position - patch.up() * patch.sphere_motor.ride_height)
	print("[unstrand] the sled was parked over water out of Lumi's reach: it is beside him now")
	return true


## [X001] Cells of the dry land under `at` when it is cut off: closed inside water within
## STRAND_MAX_CELLS cells and no site within STRAND_SITE_M. 0 when he is in water, the land is
## bigger than the bound (taken as connected) or reaches a site (the fill stops there).
func stranded_land(at: Vector3) -> int:
	var field: SphereField = so.globe.field
	var grid: SphereGrid = field.grid
	var start: int = field.hex_at_exact(at)
	if start < 0 or field.is_water(start):
		return 0
	var near_site: Dictionary = {}
	for s: Dictionary in sm.sites:
		for c: int in grid.cells_within((s["transform"] as Transform3D).origin.normalized(), STRAND_SITE_M):
			near_site[c] = true
	if near_site.has(start):
		return 0
	var bridge: bool = Bellford.active()
	var seen: Dictionary = {start: true}
	var q := PackedInt32Array([start])
	var qi: int = 0
	while qi < q.size():
		var c: int = q[qi]
		qi += 1
		for nb: int in grid.neighbors(c):
			if seen.has(nb):
				continue
			if field.is_water(nb) and not (bridge and Bellford.deck_at(so.globe.terrain.ground(grid.center(nb)))):
				continue
			if near_site.has(nb) or q.size() >= STRAND_MAX_CELLS:
				return 0  # a site is on this land, or it is too big to be an islet
			seen[nb] = true
			q.append(nb)
	return q.size()


func _dev_hop() -> void:
	await get_tree().create_timer(1.0).timeout
	for h: String in DevHooks.get_s("orbit-hop", "1").split(","):
		if DevHooks.has("quit-on-hop"):  # [v7play] dev: quit in the frame a hop starts (the autoplay stop after a wake; exit 134 repro)
			hop_to(int(h))
			await get_tree().create_timer(DevHooks.get_f("quit-on-hop", 0.0)).timeout if DevHooks.get_f("quit-on-hop", 0.0) > 0.0 else null
			print("[hop] dev: quitting %.2f s into the hop to %s" % [DevHooks.get_f("quit-on-hop", 0.0), h])
			get_tree().quit()
			return
		var t0: int = Time.get_ticks_msec()
		var ok: bool = await hop_to(int(h))
		var patch: Node3D = so.w.get("patch")
		var d: float = patch.global_position.distance_to(sm.pad_xf(int(h)).origin)
		print("[hop] to hub %s: %s in %d ms, %.1f m from its pad, site built %s" % [h, "ok" if ok else "FAIL", Time.get_ticks_msec() - t0, d, sm.prefab(int(h)) != null])
		await get_tree().create_timer(1.0 + (DevHooks.get_f("hub-dev-chain", 3.0) + 2.0 if DevHooks.has("hub-dev-chain") else 0.0)).timeout  # [v6hubs] room for the dev chain
		if DevHooks.has("hop-shots"):  # [v14travel] the arrival frames and the rocket's list first (wall clock: renders crawl)
			await DevHooks.wait_wall_for(45.0)


## Dev: --site-reach. Narrow-gap audit (planet/sites/site_reach.gd) of every hub site on this
## globe, one at a time; prints a [reach] line per hub and quits (1 if an anchor is cut off).
func _reach_audit() -> void:
	await get_tree().create_timer(1.0).timeout
	sm.set_process(false)
	var bad: int = 0
	SiteManager.probe_at_once = true  # [v15qa] see TargetAudit.site_settled
	var n_hubs: int = sm.sites.size() if not DevHooks.has("site-reach-hubs") else mini(sm.sites.size(), int(DevHooks.get_f("site-reach-hubs", 2.0)))
	for i: int in n_hubs:
		var had: bool = sm.prefab(i) != null
		var p: SitePrefab = sm.build_hub(i, true)
		var was_built: bool = p.is_built
		if not p.is_built:
			await p.rebuilt
		await TargetAudit.site_settled(sm, i, get_tree())  # [v15qa] measured too early, hub 1 gave hub 0's area
		if DevHooks.has("settle-log"):
			var pl: Vector3 = p.anchor_local("rocket_pad") * Vector3(4.5, 0, 3.0)
			print("[settle]   hub %d existed %s, built at once %s, start cell (%.2f, %.2f), site at %s, budget active %s" % [i, str(had), str(was_built), pl.x, pl.z, str(p.global_position.snapped(Vector3.ONE * 0.01)), str(BuildBudget.active())])
		await SiteReach.fix_anchors(p, so.globe.terrain)  # as SiteManager does after a build (idempotent) [orbE] a coroutine now
		var t0: int = Time.get_ticks_msec()
		if DevHooks.has("settle-log"):
			SiteReach._dbg = {}
		var r: Dictionary = await SiteReach.audit(p, so.globe.terrain)  # [orbE] a coroutine now
		if SiteReach._dbg != null:
			print("[settle]   hub %d flood: %s" % [i, str(SiteReach._dbg)])
			SiteReach._dbg = null
		if r.is_empty():
			continue  # [orbE] the site went away while the audit waited
		var cut: Array = r["cut"]
		bad += cut.size() + (0 if r["start_free"] else 1)
		print("[reach] %s hub %d %s: %d/%d anchors reachable, %d m2 walkable from the pad%s%s (%d ms)" % [
			so.globe.planet_id, i, p.site_id, (r["anchors"] as Dictionary).size() - cut.size(), (r["anchors"] as Dictionary).size(),
			int(int(r["reachable"]) * SiteReach.STEP * SiteReach.STEP), "" if r["start_free"] else ", LANDING SPOT BLOCKED (%s)" % r["why"],
			"" if cut.is_empty() else ", cut off: " + ", ".join(cut.map(func(nm: String) -> String: return "%s@(%.1f,%.1f)" % [nm, p.anchor_local(nm).origin.x, p.anchor_local(nm).origin.z])), Time.get_ticks_msec() - t0])
		if i > 0:
			sm.free_hub(i)
			await get_tree().process_frame
	print("[reach] %s: %s" % [so.globe.planet_id, "PASS" if bad == 0 else "FAIL (%d)" % bad])
	get_tree().quit(0 if bad == 0 else 1)
