class_name OrbitCrews
extends Node
## [orbB] The robots' side of a globe (phase A's VerdanceGlobe crew code as its own node; orbC
## ports the real Fleet onto it). Near robots are SphereBots on the hex graph (this node is their
## `graph`: claim_dirty, path, work_cell, junk_left, release); far crews are data only, each
## clearing whole cells nearest its hub at `rate` cells per minute (the shape of CrewRate.fleet_work).
## [orbC] The real crew is SphereCrew (robots/sphere/), plugged in at the bottom of this file.

var globe: OrbitPlanet
var bots: Array[SphereBot] = []
var crews: Array[Dictionary] = []
## How often on_view() ran: headless has no mouse mode, so the tests count the calls instead.
var view_syncs: int = 0
var _claimed: Dictionary = {}
signal cell_worked(cell: int, left: float)


func setup(p_globe: OrbitPlanet) -> void:
	globe = p_globe


## Stand-in near crew around a hub (phase A's four bots). Robots proper come with Fleet (orbC).
func spawn_demo_bots(hub: int, n: int, parent: Node) -> void:
	var grid: SphereGrid = globe.grid
	var around: PackedInt32Array = grid.cells_around(hub, 1)
	for i: int in n:
		var b := SphereBot.new()
		b.name = "Bot%d" % i
		parent.add_child(b)
		b.setup(globe.surface, grid.centers[around[(i + 1) % around.size()]])
		b.add_visual(["scoopie", "haulbug", "scoopie", "scoopie"][i % 4])
		b.graph = self
		b.hub_cell = hub
		b.cell = around[(i + 1) % around.size()]
		b.swarm = globe.swarm
		globe.swarm.add(b)
		bots.append(b)


func add_far_crew(hub: int, rate: float) -> void:
	crews.append({"hub": hub, "rate": rate, "acc": 0.0})


func claim_dirty(from: int, hub: int, rings: int) -> int:
	var grid: SphereGrid = globe.grid
	var cells: SphereCells = globe.cells
	var lim: float = (rings + 0.5) * 17.3
	var seen: Dictionary = {from: true}
	var front := PackedInt32Array([from])
	while not front.is_empty():
		var nxt := PackedInt32Array()
		for c: int in front:
			if cells.is_dirty(c) and not _claimed.has(c):
				_claimed[c] = true
				return c
			for j: int in grid.neighbors(c):
				if not seen.has(j) and grid.distance_m(j, hub) < lim:
					seen[j] = true
					nxt.append(j)
		front = nxt
	return -1


func path(from: int, to: int) -> PackedInt32Array:
	if to < 0:
		return PackedInt32Array()
	var grid: SphereGrid = globe.grid
	var prev: Dictionary = {from: -1}
	var front := PackedInt32Array([from])
	var lim: float = grid.distance_m(from, to) + 100.0
	while not front.is_empty() and not prev.has(to):
		var nxt := PackedInt32Array()
		for c: int in front:
			for j: int in grid.neighbors(c):
				if not prev.has(j) and grid.distance_m(j, to) < lim:
					prev[j] = c
					nxt.append(j)
		front = nxt
	var out := PackedInt32Array()
	var cur: int = to
	while cur != -1 and prev.has(cur):
		out.insert(0, cur)
		cur = prev[cur]
	return out


func work_cell(c: int, left: float) -> void:
	var field: SphereField = globe.field
	if field.materialized[c] == 1:
		for pid: int in field.reduce_to(c, left):
			globe.junk_view.hide_piece(pid)
		globe.write_cell(c)
		globe.junk_view.refresh_hex(c)
		if SphereCells.clean_left(left) and field.hex_clean[c] == 0:  # [v2feel]
			field.hex_clean[c] = 1
			field.cleaned_count += 1
	else:
		globe.cells.set_junk(c, left)
		field.settle(c)
	if SphereCells.clean_left(left) and globe.cells.state[c] == 0:  # [v2feel]
		globe.cells.set_state(c, 1)
	cell_worked.emit(c, left)


func junk_left(c: int) -> float:
	var field: SphereField = globe.field
	return (1.0 - field.removed_fraction(c)) if field and field.materialized[c] == 1 else globe.cells.junk[c]


func release(c: int) -> void:
	_claimed.erase(c)


## Advance far crews by dt seconds (also used to pre-simulate: --orbit-presim=MIN).
func tick(list: Array[Dictionary], dt: float) -> void:
	for cr: Dictionary in list:
		cr["acc"] = float(cr["acc"]) + float(cr["rate"]) * dt / 60.0
		while float(cr["acc"]) >= 1.0:
			cr["acc"] = float(cr["acc"]) - 1.0
			var c: int = claim_dirty(int(cr["hub"]), int(cr["hub"]), 16)
			if c < 0:
				break
			globe.cells.set_junk(c, 0.0)
			globe.cells.set_state(c, 1)
			if globe.field.materialized[c] == 1:
				work_cell(c, 0.0)
			else:
				globe.field.settle(c)
			release(c)


func _process(delta: float) -> void:
	if globe:
		tick(crews, delta)
	_away_t += delta
	if _away_t >= 1.0:  # [v6crew]
		_away_tick(_away_t)
		_away_t = 0.0
	_move_t += delta
	if _move_t >= float(Economy.robot_cfg.get("move_on", {}).get("every_s", 3.0)):  # [last-tenth]
		_move_t = 0.0
		_move_on()


## [last-tenth] Finished crews go where trash is left (CrewRide.move_on). Said once per planet: near
## the end several bases are clean at the same time, and one line explains them all.
func _move_on() -> void:
	if crew == null or _sm == null or crew.focus == null or not is_instance_valid(crew.focus):
		return
	var sites := OrbitSites.of(crew.world) if crew.world else null
	if sites == null or sites.sm != _sm or (is_instance_valid(local_hop) and local_hop.flying):
		return
	var moved := OrbitSites.CrewRide.move_on(sites)
	var said: Dictionary = GameState.flags.get("crews_move_on", {})
	if moved.is_empty() or said.has(_sm.planet_id):
		return
	said[_sm.planet_id] = true
	GameState.flags["crews_move_on"] = said
	EventBus.toast.emit(tr("%s is clean, so its robots ride to %s. From now on, finished crews go where trash is left.")
		% [sites.site_name(int(moved[0].from)), sites.site_name(int(moved[0].to))], "crew_clean")


func cleaned_by_bots() -> int:
	var n: int = 0
	for b: SphereBot in bots:
		n += b.cleaned
	return n


# --- [orbC] The phase C crew (robots/sphere/): near SphereBots, far records, jobs by cell id ---
## SphereCrew does the work; this node plugs it into the slice (scenes/slice_orbit.gd calls
## build_crew, save_crew, restore_crew and on_view): saving in GameState.orbit["robots"]
## (directions, never x/z). Loading a save restores exactly what was saved: no time is made up
## for the hours the game was closed (owner item 110). The stand-in bots and far crews above stay
## for --orbit-bots only.

var crew: SphereCrew
var local_hop: HubHop
var _sm: SiteManager  # [yard-obstacles] for refresh_site
var _dressing_hooks: Dictionary = {}  # site index -> its live StreetDressing solids_changed hook

# --- [v6crew] Looking at a robot; what a hub's crew did while Lumi was away ---------------------
## Lumi stands this close to a robot: its line shows as the prompt (what it does, or why it can't).
const LOOK_M: float = 3.4
## A hub's crew reports once when Lumi comes back within HERE_M after AWAY_S or more past GONE_M.
const HERE_M: float = 150.0
const GONE_M: float = 330.0
const AWAY_S: float = 180.0
var _away_t: float = 0.0
var _move_t: float = 0.0
var _away_quiet: float = 0.0


## Pause beside a worker to read its status. Walking through a busy
## yard or holding the scoop keeps the interaction slot free.
func robot_prompt(pilot: Patch) -> String:
	var u: Dictionary = robot_by(pilot)
	return "~ " + CrewTalk.look_text(crew, u) if not u.is_empty() else ""


## The robot Lumi has stopped beside ({} for none).
func robot_by(pilot: Patch) -> Dictionary:
	if crew == null or pilot._idle_time < 0.35 or pilot._scoop_busy > 0.0:
		return {}
	var pos := pilot.global_position
	var best: Dictionary = {}
	var bd: float = LOOK_M
	for u: Dictionary in crew.robots():
		if u["bot"] == null:
			continue
		var d: float = (u["bot"] as SphereBot).global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = u
	return best


## That robot says it itself, in a bubble by its head (robots/sphere/bot_speech.gd).
func speak(pilot: Patch) -> void:
	var u: Dictionary = robot_by(pilot)
	if u.is_empty():
		return
	if _speech == null:
		_speech = BotSpeech.new()
		_speech.name = "BotSpeech"
		add_child(_speech)
	_speech.tell(BotCharacter.card(crew, u), u["bot"] as SphereBot, pilot)  # and what it is like


var _speech: BotSpeech


## Cells ordered outside a robot's home district still belong to its own crew.
func work_log(cell: int) -> Dictionary:
	for u: Dictionary in crew.robots():
		if int(u["job"]) == cell:
			return crew._hub_log(int(u["hub"]))
	return crew._hub_log(crew.nearest_hub(crew.grid.centers[cell]))


## The Clean reward is credited on the next garden sample. Attribute it
## to the shift that did the work, only if the report is still unread.
func record_clean_level(cell: int, levels: HexLevels) -> void:
	if not crew or not levels:
		return
	var key := str(cell)
	for h: int in crew.hub_log:
		var report: Dictionary = crew.hub_log[h]
		if report.has("pending_clean") and report["pending_clean"].erase(key):
			if report["pending_clean"].is_empty():
				report.erase("pending_clean")
			var reward: Dictionary = levels.level_def(1).get("reward", {})
			report["bonus"] = float(report.get("bonus", 0.0)) + float(reward.get("cubes", 0.0))
			return


## Capture the badge before reading clears the shift. The display language
## and the abbreviated amount should never decide which currency it was.
func announce_return(hub: int, yard: String = "") -> void:
	if crew == null or not crew.hub_log.has(hub):
		return
	var report := crew._hub_log(hub)
	var kind := "crew_clean"
	if float(report.get("cubes", 0.0)) + float(report.get("bonus", 0.0)) >= 1.0:
		kind = "crew_sale"
	elif int(report.get("parts", 0)) > 0:
		kind = "crew_parts"
	var text := take_return_report(hub, false, yard)
	if not text.is_empty():
		EventBus.toast.emit(text, kind)


## Reading the log clears the report. Rewards were credited at work time.
## A local flight has its own title even after a short trip. Walks and
## interplanetary flights only report long shifts. Name the yard on a
## return from orbit since its shift can predate the trip by hours.
func take_return_report(hub: int, landed: bool = true, yard: String = "") -> String:
	if crew == null or not crew.hub_log.has(hub):
		return ""
	var log := crew._hub_log(hub)
	var line := ""
	if landed:
		line = CrewTalk.return_line(log)
	elif float(log["t"]) >= AWAY_S and _away_quiet <= 0.0:
		if not yard.is_empty() or log.has("kept") or int(log.get("parts", 0)) > 0:
			line = CrewTalk.return_line(log)
			if not yard.is_empty() and not line.is_empty():
				line = (tr("Since your last visit to %s") % yard) + "  ·  " + line
		else:
			line = CrewTalk.away_text(int(log["cells"]), float(log["cubes"]) + float(log.get("bonus", 0.0)))
	for key: String in ["cells", "cubes", "bales", "t"]:
		log[key] = 0.0
	for key: String in ["kept", "bonus", "parts", "pending_clean"]:
		log.erase(key)
	return line


## Once a second: time each hub's crew has worked unwatched. During a
## descent Lumi enters HERE_M before touchdown, so leave its log for the title.
func _away_tick(dt: float) -> void:
	if crew == null or crew.focus == null or not is_instance_valid(crew.focus):
		return
	_away_quiet = maxf(0.0, _away_quiet - dt)
	var at: Vector3 = crew.surface.up_at(crew.focus.global_position)
	var flying := is_instance_valid(local_hop) and local_hop.flying
	for u: Dictionary in crew.robots():
		crew._hub_log(int(u["hub"]))
	for h: int in crew.hub_log:  # includes unstaffed yards with a working keeper
		if h < 0 or h >= crew.grid.cell_count():
			continue  # a log from a previous layout can outlive its crew
		var log: Dictionary = crew._hub_log(h)
		var m: float = at.angle_to(crew.grid.centers[h]) * crew.surface.radius
		if m > GONE_M:
			log["t"] = float(log["t"]) + dt
		elif m < HERE_M and not flying:
			announce_return(h)


## [v9b] "Clean N hexes" counts the robots' hexes too: while such a step is on the card, a robot's
## hex says so (at most every NOTE_S), so the count moving by itself makes sense.
const NOTE_S: float = 20.0
var _note_ms: int = -100000


func _robot_hex_note(w: Node) -> void:
	var ob: Objectives = w.get("objectives") as Objectives if w else null
	if ob == null or Time.get_ticks_msec() - _note_ms < int(NOTE_S * 1000.0):
		return
	var def: Dictionary = ob.current()
	if def.is_empty() or str(def.get("key", "")) != "hexes_cleaned" or def.has("_goal"):
		return
	_note_ms = Time.get_ticks_msec()
	# Multiple clears can finish the goal before a queued toast appears.
	# The objective card already owns the live count.
	EventBus.toast.emit(tr("Your robot cleaned a hex."), "info")


## Builds the crew into the slice (`so` = SliceOrbit, after Patch and the camera exist).
func build_crew(so: Node) -> SphereCrew:
	var g: Object = so.get("globe")
	var sites := so.get("sites") as OrbitSites
	local_hop = sites.hop if sites else null
	var patch: Node3D = (so.get("w") as Node).get("patch")
	crew = SphereCrewDev.install(g, so.get("w"), patch, so.get("cam"), Callable(g, "write_cell"))
	# Robot-cleaned hexes go through the player's flow (bonus, stats, milestones, hex levels via
	# EventBus.hex_cleaned), quietly when Lumi can't see them.
	crew.area_finished.connect(func(_count: int) -> void:
		var line := tr("Area clean! Mark a new spot in Robot Command or let your crew keep going.")
		if Glim.is_found():
			Subtitles.say(line, "glim")
		else:
			EventBus.toast.emit(line, "story"))
	crew.cell_cleaned.connect(func(c: int) -> void:
		var lumi: Node3D = (so.get("w") as Node).get("patch")
		var near: bool = lumi != null and lumi.global_position.distance_to((g.get("field") as SphereField).hex_center(c)) < 60.0
		if so.has_method("on_hex_clean"):
			so.call("on_hex_clean", c, not near, work_log(c))
			_robot_hex_note(so.get("w") as Node)  # [v9b]
		else:
			var f: SphereField = g.get("field")
			EventBus.field_progress_changed.emit(f.cleaned_count, f.junk_hex_count))
	_watch_sites(g)
	var w: Node = so.get("w")
	if w.get("fleet") == null:  # the workbench, robot cards and Builder talk to world.fleet
		var sf := SphereFleet.new()
		sf.name = "Fleet"
		sf.world = w
		sf.crew = crew
		w.add_child(sf)
		w.set("fleet", sf)
	if DevHooks.has("fabricator-build"):  # dev: a Fabricator standing at this planet's base
		BotFabricator.state(BotFabricator.planet_of(so.get("w")))["built"] = true
		GameState.add_currency("cubes", BigNum.from_float(DevHooks.get_f("fabricator-build", 1e6) if DevHooks.get_f("fabricator-build", 1.0) > 1.0 else 1e6))
		GameState.add_currency("parts", BigNum.from_float(1e5))
	BotFabricator.attach(so.get("w"))  # a built Bot Fabricator builds into this crew
	return crew


## Every hub site's buildings become obstacles for the crew (routes, claims and steering).
func _watch_sites(g: Object) -> void:
	var sm: SiteManager = g.get("site_manager") as SiteManager
	if sm == null:
		return
	_sm = sm
	var add: Callable = func(i: int, p: SitePrefab) -> void:
		if p == null or crew == null:
			return
		_on_site_rebuilt(i, p)
		if not p.rebuilt.is_connected(_on_site_rebuilt.bind(i, p)):
			p.rebuilt.connect(_on_site_rebuilt.bind(i, p))
	sm.site_built.connect(add)
	for i: int in sm.prefabs.size():
		var p: SitePrefab = sm.prefabs[i] as SitePrefab
		if p != null and p.is_built:
			add.call(i, p)


## [yard-obstacles] A site's own solids changed without a rebuild (YardSite shows a Fabricator,
## telescope, lamps or radio after a build): its circles are measured again so the crew routes
## round the new machine at once, the way FarYard._block does for far yards.
func refresh_site(p: SitePrefab) -> void:
	if crew == null or _sm == null or not is_instance_valid(p):
		return
	var i: int = _sm.prefabs.find(p)
	if i >= 0:
		_on_site_rebuilt(i, p)


func _on_site_rebuilt(i: int, p: SitePrefab) -> void:
	if crew == null or not is_instance_valid(p):
		return
	if p.planet_id == "verdance" and p.content:
		for site in p.content.get_children():
			if site is VerdanceSite and site.dressing:
				_watch_dressing(i, p, site.dressing)
				return
	crew.set_obstacles("site%d" % i, SphereObstacles.circles(p, crew.surface))


## A live wake swaps the ruined sign for open ground without rebuilding the site.
## Keep the surrounding town's circles in their original steering order.
func _watch_dressing(i: int, p: SitePrefab, dressing: StreetDressing) -> void:
	var before: Array[Node] = []
	var after: Array[Node] = []
	var reached := false
	for body in p.find_children("*", "StaticBody3D", true, false):
		if dressing.is_ancestor_of(body):
			reached = true
		elif reached:
			after.append(body)
		else:
			before.append(body)
	var update := _refresh_dressing.bind(i, p, dressing, SphereObstacles.for_bodies(p, crew.surface, before), SphereObstacles.for_bodies(p, crew.surface, after))
	# [yard-obstacles] A refresh re-measures before/after: drop the stale snapshot's hook.
	var old: Variant = _dressing_hooks.get(i)
	if old is Callable and dressing.solids_changed.is_connected(old):
		dressing.solids_changed.disconnect(old)
	_dressing_hooks[i] = update
	if not dressing.solids_changed.is_connected(update):
		dressing.solids_changed.connect(update)
	update.call()


func _refresh_dressing(i: int, p: SitePrefab, dressing: StreetDressing, before: Array, after: Array) -> void:
	if not is_instance_valid(crew) or not is_instance_valid(p):
		return
	var bodies := dressing.find_children("*", "StaticBody3D", true, false)
	crew.set_obstacles("site%d" % i, before + SphereObstacles.for_bodies(p, crew.surface, bodies) + after)


func save_crew() -> Dictionary:
	return crew.to_dict() if crew != null else {}


## Restores the crew from GameState.orbit: the robots as they were saved, nothing more. The
## system clock is never read here (owner item 110: no work while the game is closed).
func restore_crew(_so: Node, od: Dictionary) -> void:
	if crew == null:
		return
	var rd: Dictionary = od.get("robots", {})
	if not rd.is_empty():
		crew.from_dict(rd)


## [away] Saved with the globe (GameState.orbit["crew_regions"], scenes/slice_orbit.gd) so another
## planet can show this one's planet % and what its crews do while Lumi is away without building
## its grid (RemoteProgress.snapshot_from_save, SphereWork.estimate): the HUD planet %'s counts
## (SiteManager.planet_counts) and, per hub that has robots, its crew region (the cells catch_up
## works) as [land junk units, lake junk units, dirty cells that count for the planet %, their units,
## legacy ten-point samples, whole-cell budget runs].
func region_summary(sm: SiteManager) -> Dictionary:
	if crew == null or globe == null:
		return {}
	var cells: SphereCells = globe.cells
	var pc: Vector2i = sm.planet_counts() if sm != null else Vector2i.ZERO
	var all_r: bool = sm.all_regions_count() if sm != null else false
	var counts: Callable = func(c: int) -> bool: return sm != null and sm.counts_for_pct(c, all_r)
	var hubs: Dictionary = {}
	for u: Dictionary in crew.robots():
		var h: int = int(u["hub"])
		if hubs.has(str(h)) or h < 0:
			continue
		var reg: Array = _region_lists(h, true)
		var land := SphereWork.land_summary(cells, reg[0], counts)
		hubs[str(h)] = [snappedf(land["land_units"], 0.01), snappedf(SphereWork.units_left(cells, reg[1]), 0.01),
			land["dirty"], snappedf(land["dirty_units"], 0.01), land["steps"], land["runs"]]
	return {"pct": [pc.x, pc.y], "hubs": hubs}


## While Lumi is on another planet, a woken Verdance yard can finish the
## same land its keepers tend when Lumi is elsewhere on this planet.
## The home crew has its own river routes. Lake jobs keep their old range.
func _land_rings(h: int) -> int:
	var sm := globe.site_manager
	if (h != crew.hub_cell or crew.crossing == null) and sm and crew.rings < SiteManager.REGION_RINGS:
		for i: int in sm.sites.size():
			if int(sm.sites[i]["cell"]) == h and (i == 0 or HubPlan.woken(i)):
				return SiteManager.REGION_RINGS
	return crew.rings


## Cache one pair of lists per yard. A worker can be hired and saved
## before the landmark wakes, so recheck the range when using the pair.
var _regions: Dictionary = {}


## dirty_only: the land without its clean cells, for a summary that leaves them out anyway. Asking of
## each clean cell whether a road leads there was 36 ms of every save on a finished Anvil.
func _region_lists(h: int, dirty_only: bool = false) -> Array:
	var rings := _land_rings(h)
	if not _regions.has(h) or _regions[h][2] != rings:
		_regions[h] = [SphereWork.region(globe.grid, globe.cells, h, rings),
			SphereWork.region_water(globe.grid, globe.cells, h, crew.rings), rings]
	var land: PackedInt32Array = _regions[h][0]
	if crew.crossing != null and h == crew.hub_cell:
		land = crew.crossing.region(land)
	if dirty_only:
		var dirty := PackedInt32Array()
		for c: int in land:
			if globe.cells.is_dirty(c):
				dirty.append(c)
		land = dirty
	# The saved estimate and the actual landing use the same connected land.
	# haul_land refreshes on a bridge repair. Skimmers still get every lake.
	return [_order_first(h, crew.filter_land(h, land)), _regions[h][1]]


## A loaded or far crew works its painted clean order before the rest of
## its region (SphereCrew.claim_dirty). Away work takes cells in list order
## (SphereWork.take_units), so the order goes first, nearest the hub first,
## including painted cells just past the region ring that the crew reaches.
func _order_first(h: int, land: PackedInt32Array) -> PackedInt32Array:
	var zone: Dictionary = crew.zone_for("clean", h)
	if zone.is_empty():
		return land
	var painted: Array = []
	for c: Variant in zone:
		if globe.cells.state[int(c)] != 5:
			painted.append(int(c))
	painted.sort_custom(func(a: int, b: int) -> bool: return globe.grid.distance_m(h, a) < globe.grid.distance_m(h, b))
	var first := PackedInt32Array(painted)
	if crew.crossing != null and h == crew.hub_cell:
		first = crew.crossing.region(first)
	first = crew.filter_land(h, first)
	if first.is_empty():
		return land
	var seen: Dictionary = {}
	for c: int in first:
		seen[c] = true
	for c: int in land:
		if not seen.has(c):
			first.append(c)
	return first


## This planet's crews catch up on `play_s` seconds of PLAY they worked while Lumi was on another
## planet (systems/remote_progress.gd counts them while the game runs), at `pace` of the full
## rate, hub by hub. Pieces it removes are hidden in the junk view. Does not pay: the caller does.
func catch_up(play_s: float, pace: float = 1.0) -> Dictionary:
	var g: OrbitPlanet = globe
	var by_hub: Dictionary = {}
	for u: Dictionary in crew.robots():
		var h: int = int(u["hub"])
		if not by_hub.has(h):
			by_hub[h] = []
		(by_hub[h] as Array).append(crew.away_robot(u))
	var hubs: Array = []
	for h: int in by_hub:
		hubs.append({"cell": h, "robots": by_hub[h], "rings": crew.rings, "land_cells": _region_lists(h)[0]})
	var res: Dictionary = SphereWork.catch_up(g.get("grid"), g.get("cells"), g.get("field"), hubs, play_s, crew.planet_id, pace)
	var world: Node = get_parent()
	var levels: HexLevels = world.get("hex_levels") as HexLevels if world else null
	if levels != null:
		levels.track_away(res["cleaned_land"])
	var shards: ShardSystem = world.get("shards") as ShardSystem if world else null
	if shards and not res["cleaned_land"].is_empty():
		shards.reveal_clean()
	_away_quiet = 60.0  # [v6crew] the arrival note covers it: no second "while you were away"
	var jv: Object = g.get("junk_view")
	if jv != null:
		for pid: int in res["pieces"]:
			jv.call("hide_piece", pid)
		if jv.has_method("refresh_hex"):
			for h: Dictionary in res["hubs"]:
				for c: int in _region_lists(int(h["hub"]))[0]:
					if g.field.materialized[c] == 1:
						jv.call("refresh_hex", c)
	return res


## Command view on: free the mouse to paint zones and pick hexes; off: capture it again.
func on_view(so: Node) -> void:
	view_syncs += 1
	var cam: SphereCam = so.get("cam")
	var w: Node = so.get("w")
	if cam == null or w.get("bot") or DisplayServer.get_name() == "headless":
		return
	if cam.view == "command":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		InputGuard.capture()
