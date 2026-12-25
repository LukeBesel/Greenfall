class_name BotFabricator
extends Node
## The Bot Fabricator builds workers from the proceeds of their cleanup.
## The Gantry Crane opens a local line on Verdance. Legacy campaign access
## and in-flight orders survive. A lost final slot returns the payment.
## [planet-features] Every planet runs Verdance's line ("robot_orders", local_orders()) and its
## crew shuttle ("crew_shuttle") unless its planet.json switches the feature off.
## The fleet cap scales with the planet's size (data/fabricator.json cap_per_kcell x hexes), so
## fleets reach the hundreds; on the round planet only near robots are real (SphereCrew far
## records and its near budget keep that cheap).
##
## State (persists with the save): GameState.flags["fabricator"][planet id] =
##   {built, paused, mix: {type: weight}, queue: [type, ...] (one-offs, built before the mix),
##    made: {type: n}, cur: type being built ("" = none), paid: {cubes, parts}, t: 0..1, level, protected, show_controls}
##
## UI API (ui/fabricator_panel.gd, the workbench Bots tab): BotFabricator.of(world) -> node, then
## mix() / set_mix(d) / set_weight(t, w) / weight(t), queue() / enqueue(t) / clear_queue(),
## priority_options() / prioritize(t) / cancel_priority() / latest_request() on Verdance,
## upcoming(n), cap_now(), fleet_size(), built_count(), paused() / set_paused(on), status_line(),
## and static robot_cost(t), types(), built(world), unlocked(world), cost().
## The node itself is rebuilt by attach(world) whenever a world with a built Fabricator starts.

signal robot_made(type_id: String)
signal worker_moved

const CrewRide := preload("res://robots/sphere/crew_ride.gd")

const PATH: String = "res://data/fabricator.json"

static var _cfg: Dictionary = {}

var world: Node
var planet_id: String = "verdance"
## Adapter to the world's robots: spawn_fn.call(type_id, tier) -> bool, count_fn.call() -> int.
var spawn_fn: Callable
var count_fn: Callable
## HUD and Bay can ask for previews every frame. Share the yard survey for
## two seconds of play, then verify availability again before a debit.
var work_fn: Callable
var route_fn: Callable
var _routes := {}
## Returns one transfer receipt, or an empty dictionary if no one can ride.
var shuttle_fn: Callable
var _work: Dictionary = {}
var _survey_left := 0.0
var _survey_crew: SphereCrew
var cap: int = 0
var status: String = ""
## The yard's 3D model (systems/camp/fabricator_model.gd), beside the Depot.
var model: FabricatorModel
var _model_on: bool = false
## Types it may build (empty = BotFabricator.types(): what research has unlocked).
var only_types: Array[String] = []


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func settings(pid: String) -> Dictionary:
	return cfg().get(pid, cfg())


static var _features: Dictionary = {}


## [planet-features] PlanetCfg.has_feature, remembered (the line and the crew ask every frame).
## Planet data is read once per run, so the answer cannot change under it.
static func feature(pid: String, key: String) -> bool:
	var k := pid + "/" + key
	if not _features.has(k):
		_features[k] = PlanetCfg.has_feature(pid, key)
	return _features[k]


## [planet-features] "robot_orders": the player's own line, first made for Verdance. A new table
## starts paused with protected funds and a reserve, every order keeps a receipt, a lost last slot
## is refunded, one request can go ahead of the mix, and deliveries go only to open Bot Bays.
## A planet whose data says "features": {"robot_orders": false} (or an unknown id) keeps the
## older campaign line.
static func local_orders(pid: String) -> bool:
	return feature(pid, "robot_orders")


static func state(pid: String) -> Dictionary:
	if not (GameState.flags.get("fabricator") is Dictionary):
		GameState.flags["fabricator"] = {}
	var all: Dictionary = GameState.flags["fabricator"]
	if not (all.get(pid) is Dictionary):
		all[pid] = {"built": false, "paused": false, "mix": (settings(pid).get("default_mix", {"scoopie": 3, "haulbug": 1}) as Dictionary).duplicate(),
			"queue": [], "made": {}, "cur": "", "t": 0.0}
	var st: Dictionary = all[pid]
	if local_orders(pid) and st.get("cur", "") != "" and not st.has("paid"):
		# Older orders predate receipts. Resolve their price before a
		# player can change the reserve setting introduced with local plans.
		st["paid"] = robot_cost(str(st.cur), pid if st.has("protected") else "")
	return st


## The planet a world is on: the globe's planet on the round planet, else the campaign planet.
static func planet_of(w: Node) -> String:
	var so: Object = w.get("orbit") if w != null else null
	if so != null and so.get("globe") != null:
		var sp: Variant = (so.get("globe") as Object).get("spec")
		if sp is Dictionary:
			return str((sp as Dictionary).get("id", "verdance"))
	var k: int = Homeward.current_planet()
	var d: Dictionary = Homeward.planet_def(k)
	return str(d.get("id", "verdance")) if not d.is_empty() else "verdance"


## A local plan does not switch on the campaign-wide flag for other worlds.
static func unlocked(w: Node) -> bool:
	if bool(GameState.flags.get("fabricator_unlocked", false)) or DevHooks.has("fabricator"):
		return true
	if planet_of(w) == "verdance":
		for site: Dictionary in HubPlan.entries("verdance"):
			if site.id == settings("verdance").unlock_site:
				return HubPlan.woken(int(site.site))
		return false
	var pid := planet_of(w)
	var need: int = Homeward.planet_index(str(cfg().get("unlock_planet", "tidewell")))
	var here: int = Homeward.planet_index(pid)
	if need >= 0 and here >= need:
		GameState.flags["fabricator_unlocked"] = true
		return true
	# [planet-features] A planet before that one (Ochre) opens its own plans once enough of its
	# far bases are awake. Like Verdance's, that is local: the campaign flag stays off.
	var bases := int((cfg().get("unlock_bases", {}) as Dictionary).get(pid, 0))
	return bases > 0 and local_orders(pid) and HubPlan.woken_count(pid) >= bases


static func built(w: Node) -> bool:
	return bool(state(planet_of(w)).get("built", false))


static func cost(pid: String = "verdance") -> Dictionary:
	return (settings(pid).get("cost", {"cubes": 30000, "parts": 900}) as Dictionary).duplicate()


static func block_reason(w: Node) -> String:
	if built(w):
		return TranslationServer.translate("Built.")
	if not unlocked(w):
		return TranslationServer.translate("Not yet.")
	if not Hub.can_pay(cost(planet_of(w))):
		return TranslationServer.translate("Not enough materials.")
	return ""


## The Hub build: pays, marks it built for this planet and starts it.
static func build(w: Node) -> bool:
	if block_reason(w) != "" or not Hub.pay(cost(planet_of(w))):
		return false
	var pid := planet_of(w)
	var st := state(pid)
	st["built"] = true
	if local_orders(pid):
		# Visiting a yard on an older build could put the campaign recipe in
		# the save before the player had a table. Only seed it on purchase.
		st["mix"] = (settings(pid).default_mix as Dictionary).duplicate()
		st["paused"] = true
		st["protected"] = true
		st["show_controls"] = true
	attach(w)
	return true


## Fleet cap on a round planet of `cells` hexes.
static func cap_for_cells(cells: int) -> int:
	return maxi(1, roundi(float(cells) / 1000.0 * float(cfg().get("cap_per_kcell", 0.6))))


## Cubes and parts for one robot of a type (no growth with the fleet's size).
static func robot_cost(type_id: String, pid: String = "") -> Dictionary:
	var d: Dictionary = Economy.robots.get(type_id, {})
	var m: float = float(settings(pid).get("cost_mult", 0.6))
	return {"cubes": ceilf(float(d.get("cost", 100)) * m), "parts": ceilf(float(d.get("parts", 30)) * m)}


func level() -> int:
	return clampi(int(state(planet_id).get("level", 1)), 1, max_level())


func max_level() -> int:
	return 1 + (settings(planet_id).get("upgrades", []) as Array).size()


func build_seconds(at_level: int = 0) -> float:
	var rank := level() if at_level == 0 else clampi(at_level, 1, max_level())
	var data := settings(planet_id)
	return float(data.build_s if rank == 1 else data.upgrades[rank - 2].build_s)


func upgrade_cost() -> Dictionary:
	if level() >= max_level():
		return {}
	return (settings(planet_id).upgrades[level() - 1].cost as Dictionary).duplicate()


## Only the globe size sets this limit. Neither a faster arm nor a higher
## base level can make room for another automatic delivery on Verdance.
func at_verdance_limit() -> bool:
	return local_orders(planet_id) and cap > 0 and fleet_size() >= cap


## Buying an arm never resets the paid unit, starts the line or orders a robot.
func upgrade() -> bool:
	var st := state(planet_id)
	var price := upgrade_cost()
	if not st.built or price.is_empty() or at_verdance_limit() or not GameState.spend_all(price):
		return false
	st["level"] = level() + 1
	if is_instance_valid(model):
		model.set_level(level())
	return true


static func saving_for_drive(pid: String) -> bool:
	return pid == "verdance" and GameState.flags.get("rocket_piece_fuel", false) and Homeward.drive() < 5


func drive_reserve_active() -> bool:
	return saving_for_drive(planet_id)


func reserve() -> Dictionary:
	return reserve_for(world, planet_id)


## The workbench can show the actual savings rule before the table exists.
static func reserve_for(w: Node, pid: String) -> Dictionary:
	var keep: Dictionary = settings(pid).get("reserve", {}).duplicate()
	var bill: Dictionary = {}
	# Once the thrusters are in, keep the full orbital drive payment safe.
	# Release the extra funds on return, after the drive is fitted.
	if saving_for_drive(pid):
		bill = Homeward.drive_def(5).get("cost", {})
	elif pid == "verdance" and w and GameState.flags.get("rocket_piece_plates", false):
		# Gantry unlocks the line before the required Depot. Use the same
		# price as the objective card until Landing Yard reaches level 3.
		var hub := w.get("hub") as Hub
		if hub and hub.level == 2:
			bill = hub.level_def(3).get("cost", {})
	for key: String in bill:
		keep[key] = maxf(float(keep.get(key, 0.0)), float(bill[key]))
	# From the fourth far base on, a wake costs more than the usual reserve. Once the wallet covers
	# it, automatic orders may not take it back below. Before that they go on: each new robot earns,
	# so holding the line back while the player saves would only delay the wake (F191).
	if local_orders(pid) and HubPlan.next_site(pid) >= 0:
		var wake := HubPlan.wake_cost(pid)
		if GameState.can_afford_all(wake):
			for key: String in wake:
				keep[key] = maxf(float(keep.get(key, 0.0)), float(wake[key]))
	return keep


func protected_funds() -> bool:
	return bool(state(planet_id).get("protected", false))


func set_protected_funds(on: bool) -> void:
	state(planet_id)["protected"] = on


## The price and what must be in the wallet differ when savings are protected.
func _required(type_id: String) -> Dictionary:
	var bill := robot_cost(type_id, planet_id)
	var keep: Dictionary = reserve() if protected_funds() else {}
	var hold := drive_hold(planet_id)
	for key: String in hold:
		keep[key] = maxf(float(keep.get(key, 0.0)), float(hold[key]))
	for key: String in keep:
		bill[key] = float(bill.get(key, 0.0)) + float(keep[key])
	return bill


## Off Verdance the line has no reserve and no protect switch, and it spends shared
## Parts the next drive needs. Once the wallet holds the drive's money it keeps the
## whole bill (O171), and before that it keeps the drive's Parts once they are saved up. An early
## yard with fewer Parts than that still gets its robots.
static func drive_hold(pid: String) -> Dictionary:
	if pid == "verdance":
		return {}
	var cost: Dictionary = Homeward.next_drive().get("cost", {})
	if not cost.is_empty() and Currencies.missing("cubes", float(cost.get("cubes", 0.0))) <= 0.0:
		return cost.duplicate()  # saved up: the last Parts are for the drive too
	var parts := float(cost.get("parts", 0.0))
	return {"parts": parts} if parts > 0.0 and Currencies.missing("parts", parts) <= 0.0 else {}


## Stage the receipt and queue together before a wallet listener can
## save, hire the last worker, or ask for a refund.
func _pay_robot(nt: String) -> bool:
	if not GameState.can_afford_all(_required(nt)):
		return false
	var price := robot_cost(nt, planet_id)
	var st := state(planet_id)
	var q: Array = st.get("queue", [])
	if local_orders(planet_id):
		st["paid"] = price
	if not q.is_empty() and str(q[0]) == nt:
		q.pop_front()
		# The next request can be queued while this one is in assembly.
		if st.get("requested") == nt:
			st["paid_request"] = nt
		st.erase("requested")
	st["cur"] = nt
	st["t"] = 0.0
	_restore_wait_s = INF  # New orders don't need the Continue wait.
	return GameState.settle_order(price)


## Robot types the player can put in the mix (unlocked by research, in the game's order).
static func types() -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.robot_order:
		if id == "finder":
			continue  # Unique, ordered at a Bay.
		if (Research.robot_unlocked(id) and PlanetRobots.allowed_here(id)) or DevHooks.has("fabricator"):
			out.append(id)
	return out


## Puts the Fabricator node into a world whose base has one built (idempotent). Returns it or null.
static func attach(w: Node) -> BotFabricator:
	if w == null or not built(w):
		return null
	var f: BotFabricator = w.get_node_or_null("BotFabricator") as BotFabricator
	if f == null:
		f = BotFabricator.new()
		f.name = "BotFabricator"
		w.add_child(f)
	f.world = w
	f.planet_id = planet_of(w)
	f._wire()
	f._place_model()
	return f


## Legacy fallback when no globe yard is present.
const MODEL_OFFSET := Vector3(-5.0, 0.0, 0.0)


func _place_model() -> void:
	if model != null and is_instance_valid(model):
		return
	# YardSite creates the anchored model, sometimes after the crew loads.
	# Never create a second collider by the depot on top of the workbench.
	if world.get("orbit") != null:
		var anchored := world.get_meta("builder_table", null) as FabricatorModel if world.has_meta("builder_table") else null
		if is_instance_valid(anchored):
			bind_table(anchored)
		return
	var dp: Node3D = world.get("depot") as Node3D if "depot" in world else null
	if dp == null or dp.get_parent() == null:
		return
	model = FabricatorModel.new()
	model.name = "FabricatorModel"
	# Same parent as the Depot (the yard, or the start site's prefab on the globe), so the model
	# sits on that ground in its local frame (+Y up).
	dp.get_parent().add_child(model)
	model.transform = dp.transform * Transform3D(Basis(), MODEL_OFFSET)
	bind_table(model)


func bind_table(table: FabricatorModel) -> void:
	model = table
	YardSite._show(model, true)
	table.set_level(level())
	var so: Object = world.get("orbit")
	if so != null and so.get("crews") != null and (so.get("crews") as Object).get("crew") != null:
		var crew: SphereCrew = (so.get("crews") as Object).get("crew")
		crew.set_obstacles("fabricator", [[crew.surface.up_at(model.global_position), 2.8]])
	_model_on = false
	model.set_building(false)
	_sync_model()
	if DevHooks.has("fabricator-build"):
		print("[fabricator] model under %s" % model.get_parent().name)


func _sync_model() -> void:
	if model == null or not is_instance_valid(model):
		return
	var st: Dictionary = state(planet_id)
	var progress := float(st.t) if str(st.get("cur", "")) != "" else -1.0
	var on := not bool(st.get("paused", false)) and progress >= 0.0 and progress < 1.0
	model.set_assembly(progress, on)
	if on != _model_on:
		_model_on = on
		if DevHooks.has("fabricator-build"):
			print("[fabricator] building %s (%s)" % [str(on), status_line()])


static func of(w: Node) -> BotFabricator:
	return w.get_node_or_null("BotFabricator") as BotFabricator if w != null else null


## Connects to the world's robots: the SphereCrew on the round planet, the Fleet on a flat district.
func _wire() -> void:
	_survey_crew = null
	work_fn = Callable()
	route_fn = Callable()
	shuttle_fn = Callable()
	_reset_survey()
	var so: Object = world.get("orbit")
	if so != null and so.get("crews") != null and (so.get("crews") as Object).get("crew") != null:
		var crew: SphereCrew = (so.get("crews") as Object).get("crew")
		var g: Object = so.get("globe")
		cap = cap_for_cells((g.get("grid") as SphereGrid).cell_count())
		count_fn = func() -> int: return crew.robots().size()
		if local_orders(planet_id):
			_survey_crew = crew
			shuttle_fn = _send_worker
			route_fn = func(type_id: String) -> int:
				return route_now(crew, g.get("sites"), type_id)
			work_fn = func(type_id: String) -> bool:
				return crew.can_employ(delivery_sites(g.get("sites")), type_id)
		spawn_fn = func(type_id: String, tier: int) -> bool:
			var sites: Array = g.get("sites")
			return spawn_on_globe(crew, delivery_sites(sites), type_id, tier, _record_delivery.bind(sites))
		return
	var fl: Fleet = world.get("fleet") as Fleet
	if fl != null:
		cap = fl.crew_cap() * int(cfg().get("flat_cap_crews", 3))
		count_fn = func() -> int: return fl.robots().size()
		spawn_fn = func(type_id: String, tier: int) -> bool:
			var dp: Node3D = world.get("depot") as Node3D
			var at: Vector3 = (dp.global_position if dp else Vector3.ZERO) + Vector3(randf_range(-2.0, 2.0), 0.3, randf_range(1.5, 3.0))
			var job := fl.join_crew(type_id) if str(Economy.robots[type_id].get("role", "")) == "any" else ""
			var r: Robot = fl.spawn(type_id, tier, at, 0.0, Fleet.NAMES[randi() % Fleet.NAMES.size()] + "-%02d" % (randi() % 100))
			if r != null and job != "":
				r.job = job
			return r != null


## A robot must not complete a future town's first hire before Lumi gets there.
func delivery_sites(sites: Array) -> Array:
	if not local_orders(planet_id) or not HubPlan.has_plan(planet_id):
		return sites
	var ready := []
	for i: int in sites.size():
		if i == 0 or (HubPlan.woken(i) and BotBay.built(str(i))):
			ready.append(sites[i])
	return ready


## Once every town is open, the player can switch the line from buying
## new bots to shipping existing workers. Never infer consent from a full
## fleet or an empty mix, including when loading a pre-shuttle save.
## [planet-features] "crew_shuttle". Verdance offers it once every town is awake. A planet whose
## data gives shuttle_bases offers it as soon as that many bases have an open Bot Bay: on
## Tidewell's islands no crew can walk to the next base.
func shuttle_available() -> bool:
	if not feature(planet_id, "crew_shuttle") or not shuttle_fn.is_valid() or not state(planet_id).built:
		return false
	if HubPlan.next_site(planet_id) < 0:
		return true
	var need := int(settings(planet_id).get("shuttle_bases", 0))
	return need > 0 and CrewRide.open_bases(OrbitSites.of(world)) >= need


func shuttle_on() -> bool:
	return feature(planet_id, "crew_shuttle") and state(planet_id).get("shuttle", false)


## Every robot's place is taken, some rest at a finished base, and the free shuttle that would take them to work is off:
## worth a word from Juno (systems/glim/glim_guide.gd). Near the planet's end the crews ride by themselves (CrewRide.move_on).
## The search goes through whole regions, so its answer stands for TIP_MS.
const TIP_MS: int = 10000
var _tip: bool = false
var _tip_until: int = 0


func shuttle_tip() -> bool:
	if shuttle_on() or paused() or str(state(planet_id).get("cur", "")) != "" or fleet_size() < cap_now():
		return false
	var now := Time.get_ticks_msec()
	if now >= _tip_until:
		_tip_until = now + TIP_MS
		var sites := OrbitSites.of(world)
		var alone: float = float((Economy.robot_cfg.get("move_on", {}) as Dictionary).get("from_share", 0.9))
		_tip = sites != null and sites.sm != null and shuttle_available() and sites.sm.planet_fraction() < alone \
			and not CrewRide.next_ride(sites).is_empty()
	return _tip


func toggle_shuttle() -> bool:
	if not shuttle_on() and not shuttle_available():
		return false
	state(planet_id)["shuttle"] = not shuttle_on()
	_reset_survey()
	return true


func _send_worker() -> Dictionary:
	var orbit := world.get("orbit") as SliceOrbit
	return CrewRide.redeploy(orbit.sites) if orbit and orbit.sites else {}


## Dispatches only go to unfinished surveyed land. Outer streets, waiting
## bales and missing restoration tools do not reopen a shuttle destination.
## Use the map's cached count when drawing the status or dispatching.
func _shuttle_clear_bases(sites: OrbitSites) -> int:
	if not sites or not sites.sm:
		return 0
	var counts := sites.sm.live_counts()
	return sites.sm.sites.size() if counts.y > 0 and counts.x == counts.y else 0


func _tick_shuttle(st: Dictionary, delta: float) -> void:
	# Never compete with a passenger choice or change the crew between
	# boarding and touchdown. The main _process guard covers system travel.
	var sites := OrbitSites.of(world)
	if sites:
		if (sites.hop and sites.hop.flying) or (sites.picker and sites.picker.is_open):
			return
	st.shuttle_s = maxf(0.0, float(st.get("shuttle_s", 0.0)) - delta)
	status = "Crew shuttle"  # l10n
	if st.shuttle_s > 0.0 or not shuttle_available():
		return
	# A new delivery or Continue leaves the first crew step pending.
	# Keep this trip due until each worker has had a chance to claim a job.
	if _survey_crew and _survey_crew.claims_pending():
		return
	st.shuttle_s = float(settings(planet_id).get("shuttle_s", 60.0))
	if _shuttle_clear_bases(sites) > 0:
		return
	var moved: Dictionary = shuttle_fn.call()
	if moved.is_empty():
		return
	if st.has("latest_request") and moved.has("slot") and int(moved.slot) == int(st.latest_request.get("slot", -1)):
		st.erase("latest_request")
	_log_delivery(st, moved)
	worker_moved.emit()


## The dispatch slip describes the original assignment, even after a transfer.
## Keep only IDs and the worker's name so the log can change languages.
func _record_delivery(worker: Dictionary, sites: Array) -> void:
	if not local_orders(planet_id):
		return
	for i: int in sites.size():
		if int(sites[i].cell) == int(worker.hub):
			var st := state(planet_id)
			var slip := {"site": i, "type": str(worker.type), "name": str(worker.name),
				"slot": worker.slot, "hub": worker.hub}
			_log_delivery(st, slip)
			if st.get("paid_request") == worker.type and st.cur == worker.type:
				st["latest_request"] = slip.duplicate()
			return


func _delivery_crew() -> SphereCrew:
	if not local_orders(planet_id) or not is_instance_valid(world):
		return null
	var fleet := world.get("fleet") as SphereFleet
	return fleet.crew if fleet and fleet.crew and fleet.crew.planet_id == planet_id else null


## A name can repeat. Keep older slips and past assignments as history
## without attributing another worker's activity to them.
func _delivery_worker(crew: SphereCrew, order: Dictionary) -> Dictionary:
	var slot := int(order.get("slot", -1))
	if not crew or slot < 0 or slot >= crew.units.size():
		return {}
	var u := crew.units[slot]
	if u.slot != slot or u.hub != int(order.get("hub", -1)) or u.type != order.get("type") or u.name != order.get("name"):
		return {}
	return u


## A rocket passenger can move between deliveries. Retire the assignment
## when its worker leaves, even if the passenger later returns.
func _current_request(st: Dictionary) -> Dictionary:
	if not st.latest_request is Dictionary:
		st.erase("latest_request")
		return {}
	var slip: Dictionary = st.latest_request
	var crew := _delivery_crew()
	if not crew:
		return {}
	if _delivery_worker(crew, slip).is_empty() or int(slip.get("site", -1)) < 0:
		if not Loader.active:
			st.erase("latest_request")
		return {}
	return slip


func latest_request() -> Dictionary:
	var st := state(planet_id)
	return _current_request(st).duplicate() if st.built and st.has("latest_request") else {}


func delivery_line(order: Dictionary) -> String:
	var crew := _delivery_crew()
	var u := _delivery_worker(crew, order)
	if u.is_empty():
		return ""
	if order.has("from") and u.mode == "hello":
		return tr("On my way to work.")
	return CrewTalk.line(crew, u)


static func _log_delivery(st: Dictionary, entry: Dictionary) -> void:
	var logbook: Array = st.get("deliveries", [])
	logbook.push_front(entry)
	if logbook.size() > 3:
		logbook.resize(3)
	st["deliveries"] = logbook


## Preview the same assignment a delivery would get now, without reserving
## any work. The destination is chosen again when assembly finishes.
static func dispatch_target(crew: SphereCrew, sites: Array, type_id: String) -> Dictionary:
	const OPEN_WORK := 6
	var role := SphereRobotKinds.role_of(type_id)
	var check_coverage := role == "haul" and crew.smart() and sites.size() > 1 and not crew.bales.is_empty()
	var available := {}
	var searched := {}
	var alternatives: Array[int] = []
	var per_hub: Dictionary = {}
	for s: Dictionary in sites:
		per_hub[int(s["cell"])] = Vector2i.ZERO  # cleaners and skimmers, haulers
	for u: Dictionary in crew.robots():
		var home := int(u["hub"])
		if per_hub.has(home):
			per_hub[home] += Vector2i(0, 1) if u["role"] == "haul" else Vector2i(1, 0)
			if check_coverage and SphereBales.available_to_haul(u):
				if u.mode == "idle" and u.bale < 0 and u.carry.is_empty():
					available[home] = int(available.get(home, 0)) + 1
				# A driver heading for the last bale has already checked this yard.
				# Give fresh arrivals a chance to search before overriding fleet balance.
				if u.bale >= 0 or not u.carry.is_empty() or (u.mode == "idle" and u.idle == "no bales"):
					searched[home] = true
	var hub: int = crew.hub_cell
	var best: int = 1 << 30
	var fewest_in_job := 0
	var best_waiting := -1
	var priority := -1
	var multi := type_id == "multibot"
	var assigned := role
	for h: int in per_hub:  # sites[0] (the start hub) first on ties
		var team: Vector2i = per_hub[h]
		var needs_haul := team.x > 0 and team.y == 0
		# A partnerless crew comes first. Otherwise send the next driver to
		# a busy yard before adding an extra driver to a quiet, smaller one.
		# Check reachable, unclaimed bales using the same rule as the Bay.
		var backlog := crew.smart() and team.x > 0 and team.y > 0 \
			and (role == "haul" or multi) and CrewTalk.needs_hauler(crew, h)
		var job := "haul" if multi and (needs_haul or backlog) else role
		var pairs := needs_haul if job == "haul" else team.x == 0 and team.y > 0
		var urgency := 2 if pairs else (1 if backlog else 0)
		# Use the hiring check first. A driver already here may cover the
		# last bale or partial load. Keep that yard ahead of an empty one
		# for a paid delivery, including a Multibot between cleaning jobs.
		if crew.smart() and per_hub.size() > 1 and urgency + OPEN_WORK >= priority:
			if backlog or crew.can_employ_at(h, job, multi, true):
				urgency += OPEN_WORK
			elif urgency + 3 >= priority and team.y > 0 and (job == "haul" or multi) \
					and crew.can_employ_at(h, job, multi):
				urgency += 3
		var size := team.x + team.y
		var in_job := team.y if job == "haul" else team.x
		var wins_tie := size < best or (size == best and in_job < fewest_in_job)
		# Below the warning, balance drivers first. Keep the ordinary
		# candidates in case the preferred yard has every pickup covered.
		if urgency == OPEN_WORK and not searched.is_empty():
			alternatives.append(h)
		var waiting := -1
		var tied_drivers := urgency == priority and urgency >= OPEN_WORK and job == "haul" and assigned == "haul"
		if tied_drivers and urgency == OPEN_WORK and in_job != fewest_in_job:
			wins_tie = in_job < fewest_in_job
		elif tied_drivers and not crew.bales.is_empty():
			# Count only tied yards. Compare bales per driver without rounding.
			if best_waiting < 0:
				best_waiting = crew.bales_waiting(hub)
			waiting = crew.bales_waiting(h)
			var advantage := waiting * maxi(1, fewest_in_job) - best_waiting * maxi(1, in_job)
			if advantage != 0:
				wins_tie = advantage > 0
		if urgency > priority or (urgency == priority and wins_tie):
			priority = urgency
			best = size
			fewest_in_job = in_job
			best_waiting = waiting
			hub = h
			assigned = job
	if priority == OPEN_WORK and alternatives.size() > 1 and searched.has(hub):
		var free_here := int(available.get(hub, 0))
		if crew.bales_waiting(hub, free_here + 1) <= free_here:
			hub = _pickup_yard(crew, hub, alternatives, per_hub, available)
	return {"hub": hub, "role": assigned}


## Only reconsider the final choice. Comparing a quiet yard, a new arrival
## and a live queue pairwise would make the result depend on site order.
static func _pickup_yard(crew: SphereCrew, fallback: int, sites: Array[int], teams: Dictionary, available: Dictionary) -> int:
	var best := fallback
	var fewest := 1 << 30
	var largest := -1
	for h: int in sites:
		var team: Vector2i = teams[h]
		if h == fallback or team.y > fewest:
			continue
		var waiting := crew.bales_waiting(h)
		if waiting <= int(available.get(h, 0)):
			continue
		if team.y < fewest or waiting > largest or (waiting == largest and team.x < teams[best].x):
			best = h
			fewest = team.y
			largest = waiting
	return best


static func spawn_on_globe(crew: SphereCrew, sites: Array, type_id: String, tier: int, delivered: Callable = Callable()) -> bool:
	var target := dispatch_target(crew, sites, type_id)
	var hub: int = target.hub
	# Hubs are 1.6-5.5 km apart across lakes: the robot is shipped to its hub's site (as a far
	# record when that is away from Lumi) instead of trekking there, and starts work at once.
	var at: int = crew.depot_of(crew.hub_cell) if hub == crew.hub_cell else hub
	var ring: PackedInt32Array = crew.grid.cells_around(at, 1)
	var land: Array[int] = []
	for c: int in ring:
		if c != at and crew.cells.state[c] != 5:
			land.append(c)
	var worker := crew.spawn(type_id, tier, land[randi() % land.size()] if not land.is_empty() else at, hub, "", target.role)
	if delivered.is_valid():
		delivered.call(worker)
	return true


## Next type to build: the one furthest below its share of the mix ("" = empty mix).
static func next_type(mix: Dictionary, made: Dictionary, allowed: Array[String]) -> String:
	var wsum: float = 0.0
	var msum: float = 0.0
	for t: String in allowed:
		wsum += maxf(0.0, float(mix.get(t, 0)))
		msum += float(made.get(t, 0))
	if wsum <= 0.0:
		return ""
	var best: String = ""
	var best_gap: float = -INF
	for t: String in allowed:
		var w: float = float(mix.get(t, 0))
		if w <= 0.0:
			continue
		var gap: float = w / wsum - float(made.get(t, 0)) / maxf(msum + 1.0, 1.0)
		if gap > best_gap + 1e-9:
			best_gap = gap
			best = t
	return best


func set_weight(type_id: String, w: int) -> void:
	state(planet_id)["mix"][type_id] = clampi(w, 0, int(cfg().get("max_weight", 9)))


func weight(type_id: String) -> int:
	return int((state(planet_id)["mix"] as Dictionary).get(type_id, 0))


func mix() -> Dictionary:
	return (state(planet_id)["mix"] as Dictionary).duplicate()


func set_mix(d: Dictionary) -> void:
	var m: Dictionary = {}
	for t: String in d:
		m[t] = clampi(int(d[t]), 0, int(cfg().get("max_weight", 9)))
	state(planet_id)["mix"] = m


## One-off orders, built before the mix (in order).
func queue() -> Array:
	return (state(planet_id).get("queue", []) as Array).duplicate()


func enqueue(type_id: String) -> void:
	var st: Dictionary = state(planet_id)
	if not (st.get("queue") is Array):
		st["queue"] = []
	(st["queue"] as Array).append(type_id)


func clear_queue() -> void:
	var st := state(planet_id)
	st["queue"] = []
	st.erase("requested")


func _local_builder() -> bool:
	return local_orders(planet_id) and (world == null or planet_of(world) == planet_id) and state(planet_id).built


## A paid robot already owns one delivery slot. Keep any older queue intact
## and allow a single request once it empties, even while the line is paused.
func _priority_open() -> bool:
	if not _local_builder() or shuttle_on():
		return false
	var st := state(planet_id)
	return st.get("queue", []).is_empty() and fleet_size() + int(st.get("cur", "") != "") < cap


func _has_work(type_id: String, verify: bool = false) -> bool:
	if not work_fn.is_valid():
		return true
	if verify or not _work.has(type_id):
		_work[type_id] = work_fn.call(type_id)
	return _work[type_id]


func _reset_survey() -> void:
	_work.clear()
	_routes.clear()


## Use the full map for names and only the open Bays for dispatch.
## The estimate never holds a job or picks a random spawn position.
func route_now(crew: SphereCrew, sites: Array, type_id: String) -> int:
	var open := delivery_sites(sites)
	if open.is_empty():
		return -1
	var target := dispatch_target(crew, open, type_id)
	for i: int in sites.size():
		if int(sites[i].cell) == target.hub:
			return i
	return -1


## Both open Fabricator panels share the two-second survey with the order
## controls. The actual worker always gets a fresh decision.
func projected_site(type_id: String) -> int:
	if not local_orders(planet_id) or not route_fn.is_valid():
		return -1
	if not _routes.has(type_id):
		_routes[type_id] = route_fn.call(type_id)
	return int(_routes[type_id])


func priority_options() -> Array[String]:
	var out: Array[String] = []
	if _priority_open():
		for id: String in (only_types if not only_types.is_empty() else types()):
			if _has_work(id):
				out.append(id)
	return out


## Confirm the job again on click. The normal queue owns payment and
## delivery from here, including any wait for protected funds.
func prioritize(type_id: String) -> bool:
	if not _priority_open():
		return false
	var allowed := only_types if not only_types.is_empty() else types()
	if not allowed.has(type_id) or not _has_work(type_id, true):
		return false
	enqueue(type_id)
	state(planet_id)["requested"] = type_id
	return true


func cancel_priority() -> bool:
	if not _local_builder():
		return false
	var st := state(planet_id)
	var q: Array = st.get("queue", [])
	if q.is_empty():
		return false
	q.pop_front()
	st.erase("requested")
	return true


## For automatic orders only. Skip a type with no reachable job, leaving
## the saved weights and the roster used by manual orders untouched.
func _mix_order(st: Dictionary, made: Dictionary, allowed: Array[String], verify: bool = false) -> String:
	var t := next_type(st.mix, made, allowed)
	if t.is_empty() or not work_fn.is_valid():
		return t
	var choices := allowed.duplicate()
	while not t.is_empty():
		if _has_work(t, verify):
			break
		choices.erase(t)
		t = next_type(st.mix, made, choices)
	return t


## The next `n` robots it will build (queue first, then the mix), for a preview row.
func upcoming(n: int = 5) -> Array[String]:
	var st: Dictionary = state(planet_id)
	var out: Array[String] = []
	if shuttle_on():
		return out
	var made: Dictionary = (st["made"] as Dictionary).duplicate()
	var current := str(st.get("cur", ""))
	if current != "":
		made[current] = int(made.get(current, 0)) + 1
	var allowed: Array[String] = only_types if not only_types.is_empty() else types()
	for t: Variant in st.get("queue", []):
		if out.size() < n and allowed.has(str(t)):
			out.append(str(t))
			made[str(t)] = int(made.get(str(t), 0)) + 1
	while out.size() < n:
		var t := _mix_order(st, made, allowed)
		if t == "":
			break
		out.append(t)
		made[t] = int(made.get(t, 0)) + 1
	return out


func cap_now() -> int:
	return cap


## Robots this Fabricator has built on this planet.
func built_count() -> int:
	var n: int = 0
	for t: String in state(planet_id)["made"]:
		n += int(state(planet_id)["made"][t])
	return n


## A new Verdance table waits for the player's first visit to any local Bay.
## The Bay at Gantry has already been opened to hire its first worker.
static func pending_intro(w: Node) -> BotFabricator:
	var fab := of(w)
	if not fab or not local_orders(fab.planet_id) or planet_of(w) != fab.planet_id:
		return null
	var st := state(fab.planet_id)
	return fab if st.get("show_controls", false) and st.built and st.paused else null


func controls_seen() -> void:
	state(planet_id).erase("show_controls")


func set_paused(on: bool) -> void:
	state(planet_id)["paused"] = on
	if not on:
		controls_seen()
	_sync_model()


func paused() -> bool:
	return bool(state(planet_id).get("paused", false))


func fleet_size() -> int:
	return int(count_fn.call()) if count_fn.is_valid() else 0


func _process(delta: float) -> void:
	# Continue enables nodes during warm-up. The outgoing planet also
	# remains visible after its last save. Neither interval is work time.
	# A flight between two yards keeps the same planet and its live crew.
	if local_orders(planet_id) and (Loader.active or (world and world.get("launching") == true)):
		return
	tick(delta)


## The panel needs the same order as the line, without consuming the queue.
func _order(st: Dictionary, allowed: Array[String]) -> String:
	var q: Array = st.get("queue", [])
	for item: Variant in q:
		if allowed.has(str(item)):
			return str(item)
	# A paid worker is still missing from made. Only an explicit request
	# is fixed until delivery updates the mix and the available jobs.
	if st.get("cur", "") != "":
		return ""
	return _mix_order(st, st.made, allowed)


var _stepping := false
var _delivering := false


## Runs the line: start a robot when it can pay (paid up front), finish it after build_s.
## One step pays for at most one robot and delivers at most one, whatever the wallet holds.
func tick(delta: float) -> void:
	# Payment and delivery announce themselves mid-step. A listener that
	# steps the line again would deliver the order this step still holds.
	if _stepping:
		return
	_stepping = true
	_survey_left -= delta
	if _survey_left <= 0.0:
		_reset_survey()
		_survey_left = 2.0
	_tick_line(delta)
	_sync_model()
	_stepping = false


## A manual hire can take the last delivery slot while assembly is paused.
## Settle before the Bay refreshes or saves. A previous save may still have
## a stranded order, so also check the first tick after Continue.
func refund_full_order() -> bool:
	if not local_orders(planet_id) or _delivering or not count_fn.is_valid() or fleet_size() < cap:
		return false
	var st := state(planet_id)
	var robot := str(st.get("cur", ""))
	if robot.is_empty():
		return false
	# A refund emits balance signals. Clear the order before any listener
	# can take a second look at it.
	var paid: Dictionary = st.paid
	_reset_survey()
	st.erase("paid")
	st.erase("paid_request")
	st["cur"] = ""
	st["t"] = 0.0
	status = "No room for more robots."  # l10n
	_sync_model()
	GameState.settle_order(paid, true)
	EventBus.fabricator_order_refunded.emit(robot, paid)
	return true


## Continue restores bales before distant drivers have searched for them.
## Give a saved order at most one crew step, even in a simulation without a crew clock.
var _restore_wait_s := 0.0


func _tick_line(delta: float) -> void:
	var st: Dictionary = state(planet_id)
	if not bool(st.get("built", false)) or not spawn_fn.is_valid():
		status = ""
		return
	if st.has("latest_request"):
		_current_request(st)
	var cur: String = str(st.get("cur", ""))
	if cur != "" and refund_full_order():
		return
	if bool(st.get("paused", false)):
		status = "Paused."  # l10n
		return
	if cur == "":
		if shuttle_on():
			_tick_shuttle(st, delta)
			return
		if fleet_size() >= cap:
			status = "No room for more robots."  # l10n
			return
		var allowed: Array[String] = only_types if not only_types.is_empty() else types()
		var q: Array = st.get("queue", [])
		while not q.is_empty() and not allowed.has(str(q[0])):
			q.pop_front()  # a queued type that is no longer allowed is dropped
			st.erase("requested")
		# A distant worker may still be greeting its yard or waiting for
		# its first crew step. Let it claim the last job before paying again.
		if q.is_empty() and _survey_crew and _survey_crew.claims_pending():
			status = "Waiting for work."  # l10n
			return
		var nt := _order(st, allowed)
		if q.is_empty() and nt != "" and work_fn.is_valid() and GameState.can_afford_all(_required(nt)):
			# A cleaner may have claimed the last job since the preview.
			nt = _mix_order(st, st.made, allowed, true)
		if nt == "":
			status = "Set a mix to start." if next_type(st.mix, st.made, allowed) == "" else "Waiting for work."  # l10n
			return
		if not _pay_robot(nt):
			status = "Waiting for cubes and Parts."  # l10n
			return
		if st.get("cur", "") != nt:
			return  # Already refunded during the balance notification.
		cur = nt
		if local_orders(planet_id):
			EventBus.fabricator_order_paid.emit(nt, st.paid.duplicate())
			if st.get("cur", "") != nt:
				return
	st["t"] = minf(1.0, float(st["t"]) + delta / build_seconds())
	status = "Building."  # l10n
	var settling := cur == "haulbug" and _survey_crew and _restore_wait_s < _survey_crew.far_every
	if settling:
		_restore_wait_s += delta
	if float(st["t"]) < 1.0 - 1.0e-10:
		return
	st["t"] = 1.0  # Snap accumulated roundoff at the paid deadline.
	# On the older campaign line a slot can reopen, so keep the finished order.
	if fleet_size() >= cap:
		status = "No room for more robots."  # l10n
		return
	if settling and _survey_crew.hubs.size() > 1 and not _survey_crew.bales.is_empty() and _survey_crew.claims_pending():
		status = "Waiting for delivery."  # l10n
		return
	var tier: int = int(GameState.flags.get("tier_" + cur, 0))
	# The incoming robot itself may fill the last slot.
	_delivering = true
	var delivered := bool(spawn_fn.call(cur, tier))
	_delivering = false
	if not delivered:
		status = "Waiting for delivery."  # l10n
		return
	(st["made"] as Dictionary)[cur] = int((st["made"] as Dictionary).get(cur, 0)) + 1
	_reset_survey()
	st.erase("paid")
	st.erase("paid_request")
	st["cur"] = ""
	st["t"] = 0.0
	GameState.inc_stat("robots_built")
	robot_made.emit(cur)


## The line can be paused, resumed or reweighted between ticks. Read the
## current order here. A paid robot keeps its progress even with an empty mix.
func display_status() -> Dictionary:
	var st: Dictionary = state(planet_id)
	var cur: String = str(st.get("cur", ""))
	var n := fleet_size()
	var head := tr("Robots %d / %d") % [n, cap] + "  ·  "
	if paused():
		var line := head + tr("Paused.")
		if cur != "":
			line += "  %s  %d%%" % [tr(str(Economy.robots.get(cur, {}).get("name", cur))), int(float(st.t) * 100.0)]
		return {"tag": tr("PAUSED"), "line": line}
	if cur != "":
		if float(st.t) >= 1.0:
			if n >= cap:
				return {"tag": tr("Full").to_upper(), "full": true, "line": head + tr("No room for more robots.")}
			return {"tag": tr("idle").to_upper(), "line": head + tr("Waiting for delivery.")}
		var robot := tr(str(Economy.robots.get(cur, {}).get("name", cur)))
		return {"tag": tr("ACTIVE"), "line": head + tr("Building a %s, %d%%") % [robot, int(float(st["t"]) * 100.0)]}
	if shuttle_on():
		var clear := _shuttle_clear_bases(OrbitSites.of(world))
		if clear > 0:
			return {"tag": tr("idle").to_upper(), "line": tr("Crew shuttle") + "  ·  " + tr("%d of %d bases clean") % [clear, clear]}
		var clock := RocketTiers.fmt_time(float(st.get("shuttle_s", 0.0)))
		return {"tag": tr("ACTIVE"), "line": tr("Crew shuttle") + "  ·  " + tr("Next check in %s") % clock}
	if n >= cap:
		return {"tag": tr("Full").to_upper(), "full": true, "line": head + tr("No room for more robots.")}
	var allowed := only_types if not only_types.is_empty() else types()
	var order := _order(st, allowed)
	if order == "":
		if next_type(st.mix, st.made, allowed) == "":
			return {"tag": tr("idle").to_upper(), "line": head + tr("Set a mix to start.")}
		return {"tag": tr("idle").to_upper(), "line": head + tr("Waiting for work."), "waiting_for_work": true}
	var name_ := tr(str(Economy.robots[order]["name"]))
	var missing := order_shortfall(order)
	if not missing.is_empty():
		# Keep the reserve badge distinct from an unaffordable worker.
		# In either case the running line retries on income.
		var saving := protected_funds() and GameState.can_afford_all(robot_cost(order, planet_id))
		return {"tag": tr("SAVING") if saving else tr("idle").to_upper(), "saving": saving, "waiting_for_funds": true,
			"line": head + name_ + "  ·  " + missing}
	return {"tag": tr("ACTIVE"), "line": head + tr("Next") + "  " + name_}


## A paid assembly can occupy the status line while a second, unpaid
## request waits. Quote the same remaining balance in either view.
func order_shortfall(order: String) -> String:
	var cost := _required(order)
	var missing := PackedStringArray()
	for id: String in cost:
		var left := Currencies.missing(id, cost[id])
		if left > 0.0:
			missing.append(L10nFmt.amount(id, left, false, "", true))
	return tr("You still need %s.") % ", ".join(missing) if not missing.is_empty() else ""


func status_line() -> String:
	return display_status()["line"]
