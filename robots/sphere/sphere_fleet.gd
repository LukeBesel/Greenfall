class_name SphereFleet
extends Fleet
## [orbC] The game's Fleet on a round planet: the workbench Bots tab, robot cards, the Builder and
## everything else that talks to `world.fleet` keep working, but the robots are the SphereCrew's
## (near SphereBots and far records) instead of flat Robot nodes. Counts, crew sizes and build
## prices read the crew; build() spawns into it at the bench; Mk upgrades re-dress its robots.
## Saving is the crew's (GameState.orbit["robots"]), so Fleet's flat save is off here.

## Manual hire at a particular yard. Robot names can repeat across crews.
signal hired_at(hub: int, role: String)
## Retire purchase guidance at payment. Crew counts change only on release.
signal order_paid(hub: int, role: String)

var _tip_in: float = FinderTip.EVERY_S
var crew: SphereCrew

const BAY_CLEAR_M := 1.4  # room for two of the widest workers
const BAY_STEP_M := 1.9


func _ready() -> void:
	# This fleet skips Fleet._ready's flat WaterNet and persist group. It still needs
	# the Locker hook before the crew promotes a saved or fabricated robot.
	RobotDesign.register_hooks()
	EventBus.upgrade_bought.connect(_on_upgrade)
	EventBus.crew_design_changed.connect(_refresh_stat)
	EventBus.research_completed.connect(_on_research)


func _on_upgrade(id: String, _level: int) -> void:
	_refresh_stat(str(Economy.upgrade_defs.get(id, {}).get("stat", "")))


func _on_research(id: String) -> void:
	for effect: Dictionary in Research.def(id).get("effects", []):
		_refresh_stat(str(effect.get("stat", "")))


## Work rates are read at each pickup. The drive speed and visible
## fraction of a loaded bin need refreshing as soon as a purchase lands.
func _refresh_stat(stat: String) -> void:
	var bin_changed := stat.ends_with(".capacity")
	if not is_instance_valid(crew) or not (bin_changed or stat.ends_with(".speed")):
		return
	var kind := stat.get_slice(".", 0)
	for u: Dictionary in crew.robots():
		if kind != "*" and u["type"] != kind:
			continue
		if bin_changed:
			if float(u["hopper"]) > 0.0:
				crew._show_hopper(u)
			continue
		# Update both the body and the record used by crews at other bases.
		var speed: float = SphereRobotKinds.speed(u["type"], int(u["tier"]))
		u["rec"]["speed"] = speed
		if u.has("spd0"):
			u["spd0"] = speed  # finish the current slow sweep before speeding up
		elif u["bot"] != null:
			crew._yard_drive.cruise(u, u["bot"], speed)


const ASSEMBLY_SECONDS := 60.0


# One paid order per physical Bay. Keep it with planet flags so streaming
# out a yard or closing the Bay screen cannot drop its order.
func bay_orders() -> Dictionary:
	return GameState.flags.get("bay_orders_" + PlanetSteps.planet(), {})


## [X006] The planet's fleet cap: the same number the Fabricator stops at (98 on Verdance),
## read from the planet's globe spec (the live globe is generated from it).
## Every new robot needs room under it as well as under its Bay's job crew limit. A paid Bay
## order is checked when it is placed; at release it may still go one over (release_role), so
## each Bay adds at most one robot past either limit. The robots a card step asks for may go past
## this limit too, up to the number it asks for. Nothing removes a robot already here.
func planet_cap() -> int:
	var freq := int(GlobeSpec.of(PlanetSteps.planet()).frequency)
	return BotFabricator.cap_for_cells(GlobeSpec.cells_for(freq)) if crew != null else 0


## Lumi stands at a far base that is not awake yet and has fewer robots than its own steps ask for
## (one, or two at many bases of Ochre, Tidewell and Anvil; Coral Reach asks for a Dredger). It cannot
## be woken without them, and no robot can be sent to a base that is not awake: a full planet must
## not stop those hires. Once the base is awake robots can be sent there and away, so an emptied one
## is not new: the limit holds. A paid order waiting in this base's Bay counts as hired.
func base_wants(type_id: String) -> bool:
	var here := here_hub()
	if here < 0 or here == crew.hub_cell:
		return false
	var site := crew.hubs.find(here)
	if HubPlan.woken(site):
		return false
	var team: Array[String] = []
	for u: Dictionary in crew.hub_robots(here):
		team.append(str(u["type"]))
	if bay_orders().has(str(site)):
		team.append(str(bay_orders()[str(site)].get("type", "")))
	if team.is_empty():
		return true
	for step: Dictionary in HubPlan.chain(PlanetSteps.planet(), site):
		if str(step.get("do", "")) != "robot":
			continue
		var kind := str(step.get("kind", ""))
		if not Economy.robots.has(kind) or not Research.robot_unlocked(kind):
			kind = ""  # any robot does, as HubPurpose counts it
		if (kind == "" or kind == type_id) and (team.size() if kind == "" else team.count(kind)) < int(step.get("count", 1)):
			return true
	return false


## The goal card asks for this planet's own robot (a Frost Plow, three Sand Sifters) and there are
## not enough of them yet. A crew that happens to be full of older robots must not stop that hire:
## the card would stand still until the base was upgraded, and it does not say so.
func card_wants(type_id: String) -> bool:
	if PlanetRobots.planet_of(type_id) == "" or world == null:
		return false
	var ob: Object = world.get("objectives")
	var step: Dictionary = ob.current() if ob and ob.has_method("current") else {}
	return str(step.get("type", "")) == "robot" and str(step.get("key", "")) == type_id \
		and count(type_id) < int(step.get("target", 1))


func join_crew(type_id: String) -> String:
	var job := super.join_crew(type_id)
	return crew_of_type(type_id) if job == "" and card_wants(type_id) else job


func build_block_reason(type_id: String) -> String:
	# The one Parts Finder is not a crew robot and stays exempt. So are the robots a far base needs to wake, and the
	# planet's own robot while the card asks for it (the Fabricator can fill the planet before that step).
	var cap := planet_cap()
	if type_id != "finder" and cap > 0 and robot_total() >= cap and not base_wants(type_id) and not card_wants(type_id) \
			and PlanetRobots.allowed_here(type_id, count(type_id)) and Research.robot_unlocked(type_id):
		return tr("No room for more robots.")
	if type_id == "finder":
		if count(type_id) > 0:
			return tr("Your Parts Finder is already on duty.")
		for order: Dictionary in bay_orders().values():
			if order.get("type") == type_id:
				return tr("A Parts Finder is already on order.")
	return super.build_block_reason(type_id)


## A robot paid for and waiting in another base's Bay already raises the next one's price. Without it
## several Bays sold the same robot at one price, and the price jumped when the first was released.
func _priced_count(type_id: String) -> int:
	var n := super(type_id)
	for order: Dictionary in bay_orders().values():
		n += int(order.get("type") == type_id)
	return n


func start_order(bay: BotBay, rid: String) -> bool:
	if not crew or bay.world != world or not BotBay.built(bay.key) or not can_build(rid):
		return false
	var orders := bay_orders()
	if orders.has(bay.key):
		return false
	var cost := {"parts": build_parts(rid).to_float(), "cubes": build_cost(rid).to_float()}
	orders[bay.key] = {"type": rid, "paid": cost, "left": ASSEMBLY_SECONDS}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = orders
	if not GameState.settle_order(cost):
		orders.erase(bay.key)
		return false
	var hub := crew.nearest_hub(crew.grid.centers[crew.grid.cell_at(bay.build_point())])
	order_paid.emit(hub, crew_of_type(rid))
	bay.flash_build()
	EventBus.toast.emit(tr("Ready in 1 min. Keep cleaning while you wait."), "reward")
	return true


func advance_orders(delta: float) -> void:
	for order: Dictionary in bay_orders().values():
		if order.left <= 0.0:
			continue
		order.left = maxf(0.0, float(order.left) - delta)
		if order.left < 1.0e-8:
			order.left = 0.0
		if order.left == 0.0:
			EventBus.toast.emit(tr("%s is ready. Open the Bot Bay where you placed the order.") % tr(str(Economy.robots[order.type].name)), "story")


## Only a prepaid Bay order can take one extra spot when another hire
## fills the crew during assembly. Normal hiring still uses join_crew.
func release_role(bay: BotBay, rid: String) -> String:
	var order: Dictionary = bay_orders().get(bay.key, {})
	if not crew or bay.world != world or not bay.is_inside_tree() or order.get("type") != rid or not Economy.robots.has(rid):
		return ""
	if rid == "finder" and count(rid) > 0:
		return ""
	# Count the Bay's own yard, not the one Lumi stands nearest.
	var hub := crew.nearest_hub(crew.grid.centers[crew.grid.cell_at(bay.build_point())])
	var counts := {}
	for unit: Dictionary in crew.hub_robots(hub):
		counts[unit.role] = int(counts.get(unit.role, 0)) + 1
	var limit := crew_cap()
	var jobs: Array[String] = [crew_of_type(rid)]
	if str(Economy.robots[rid].get("role", "")) == "any":
		jobs = AUTO_JOBS if AutoGrow.on() else MULTI_JOBS
	for j: String in jobs:
		if int(counts.get(j, 0)) < limit:
			return j
	var paid: Variant = order.get("paid")
	if not paid is Dictionary or (float(paid.get("parts", 0)) <= 0 and float(paid.get("cubes", 0)) <= 0):
		return ""
	if card_wants(rid):
		return crew_of_type(rid)
	for role: String in counts:
		if counts[role] > limit:
			return ""
	return crew_of_type(rid)


func release_order(bay: BotBay, rid: String) -> bool:
	var orders := bay_orders()
	var order: Dictionary = orders.get(bay.key, {})
	# A detached Bay has no position: keep the order until it stands in the world again.
	if not crew or bay.world != world or not bay.is_inside_tree() or order.get("type") != rid or order.left > 0.0:
		return false
	var role := release_role(bay, rid)
	orders.erase(bay.key)
	# An automatic build or crew reassignment can fill the last slot.
	if role == "":
		if order.get("paid") is Dictionary:
			GameState.settle_order(order.paid, true)
		return true
	var hired := crew.units.size()
	if _roll_out(rid, bay.build_point(), role) != null:
		return true
	# Placement failed before the robot joined the crew: keep the paid
	# order so the next press retries it without a second charge.
	if crew.units.size() == hired:
		orders[bay.key] = order
	return false


func _process(_delta: float) -> void:
	if crew and not Loader.active and not (world and world.get("launching") == true):
		advance_orders(_delta)
		_tip_in -= _delta
		if _tip_in <= 0.0 and world:
			_tip_in = FinderTip.EVERY_S if not FinderTip.told() else INF
			if _tip_in < INF:
				FinderTip.look(self, world)
	if not GameState.parts.is_empty():
		RobotParts.fold_items()  # as the flat Fleet; the [bots] table is the crew's


func count(type_id: String) -> int:
	return crew.count(type_id) if crew else 0


func robot_total() -> int:
	return crew.robots().size() if crew else 0


## The crew of one job at the base Lumi is at. Every base has its own crew spots: a Bot Bay at a
## far base is never "full" because of the robots at home.
func crew_size(role_id: String) -> int:
	var n: int = 0
	if crew == null:
		return 0
	var here: int = here_hub()
	for u: Dictionary in crew.robots():
		if str(u["role"]) == role_id and (here < 0 or int(u["hub"]) == here):
			n += 1
	return n


## The hub (its cell) Lumi is at: where a robot built now would belong. -1 without Lumi.
func here_hub() -> int:
	var f: Node3D = crew.focus if crew else null
	if f == null or not is_instance_valid(f) or not f.is_inside_tree():
		return -1
	return crew.nearest_hub(crew.surface.up_at(f.global_position))


## Builds a robot at the bench into the crew (same checks and prices as the flat Fleet). The flat
## API returns a Robot; here it is a stand-in carrying the name and type (never in the tree).
func build(type_id: String, at: Vector3) -> Robot:
	if crew == null or not can_build(type_id):
		return null
	var job := join_crew(type_id)
	GameState.spend("parts", build_parts(type_id))
	GameState.spend("cubes", build_cost(type_id))
	return _roll_out(type_id, at, job)


func _roll_out(type_id: String, at: Vector3, job: String) -> Robot:
	var cell: int = crew.grid.cell_at(at) if at != Vector3.ZERO else crew.depot_of(crew.hub_cell)
	var rname := crew.generated_name(NAMES[randi() % NAMES.size()], randi() % 100, true)
	# Match the actual Bay that sold this worker. Its cell centre can be
	# across the street. Kits and purchases from other points stay there.
	var first := Once.take("first_robot_rollout")
	var hub := crew.nearest_hub(crew.grid.centers[cell])
	var bay := BotBay.of(world, BotBay.HOME if hub == crew.hub_cell else str(crew.hubs.find(hub)))
	var at_bay := bay != null and at.is_equal_approx(bay.build_point())
	var start := Vector3.ZERO
	var rollout := Vector3.ZERO
	if at_bay:
		var pad := crew.surface.up_at(at)
		start = pad if first else _bay_start(bay, hub, at)
		if start != Vector3.ZERO:
			rollout = bay.rollout_direction(crew.focus) if start == pad else start - pad
	var u: Dictionary = crew.spawn(type_id, tier_of(type_id), cell, hub, rname, job, start)
	crew.greet(u, rollout)
	var fab := BotFabricator.of(world)
	if fab:
		fab.refund_full_order()
	if first and world != null and world.get("upgrades") != null and world.get("upgrades").has_method("close_screen"):
		(world.get("upgrades") as Node).call_deferred("close_screen")  # [v6crew] the first one: watch it roll out
	GameState.inc_stat("robots_built")
	hired_at.emit(hub, u["role"])
	EventBus.robot_built.emit(rname)
	var model_name := tr(str(Economy.robots[type_id]["name"]))
	var message: String = tr("%s built.") % (model_name + " " + rname)
	var announce := Once.take("toast_first_robot")
	if announce and at_bay and type_id == "scoopie" and crew.units.size() == 1 and GameState.stats.robots_built == 1:
		message = tr("Meet %s! Your first Scoopie is on cleanup duty.") % rname
	elif u["role"] == "clean":
		message = tr("%s %s is built. It starts cleaning.") % [model_name, rname]
	EventBus.toast.emit(message, "story" if announce else "reward")  # [v4calm] only the first
	var stand_in := Robot.new()
	stand_in.type_id = type_id
	stand_in.robot_name = rname
	stand_in.tier = tier_of(type_id)
	stand_in.queue_free()
	return stand_in


## Several purchases can land while the screen pauses movement. Use the
## pad first, then fan out in front of it. Read records too, as the swarm
## can still be on its previous frame or at the nearby body limit.
func _bay_start(bay: BotBay, hub: int, at: Vector3) -> Vector3:
	var occupied: Array[Vector3] = []
	if is_instance_valid(crew.focus):
		occupied.append(crew.surface.up_at(crew.focus.global_position))
	for other: Dictionary in crew.hub_robots(hub):
		occupied.append(crew.unit_dir(other))
		var bot: SphereBot = other["bot"]
		if bot and other["mode"] == "hello" and bot.has_goal():
			occupied.append(bot.goal)
	var gap_sq := pow(BAY_CLEAR_M / crew.surface.radius, 2.0)
	for row: int in 8:
		for i: int in 2 * row + 1:
			var side := ((i + 1) >> 1) * (-1 if i % 2 else 1)  # middle, left, right
			var d := crew.surface.up_at(at + bay.global_basis * Vector3(side, 0, row) * BAY_STEP_M)
			if crew.cells.state[crew.grid.cell_at(d)] == 5 or (crew.swarm and crew._inside_building(d)):
				continue
			var clear := true
			for pos: Vector3 in occupied:
				if d.distance_squared_to(pos) < gap_sq:
					clear = false
					break
			if clear:
				return d
	return Vector3.ZERO  # sealed apron, use the ordinary land placement


## [away] A robot that lands with Lumi on a new planet (the planet's arrival kit, the Old Crew
## heirloom: flags.late_start_robots): a crew robot of the start hub, rolling out of its depot at
## its type's Mk tier (flags.tier_<type>, which the kit's robot_tier raises), saved and paid like one
## built at the bench. Fleet.spawn would make a flat Robot node by the globe's centre. Returns its
## crew record ({} with no crew or an unknown type).
func spawn_kit(type_id: String, p_name: String) -> Dictionary:
	if crew == null or type_id == "finder" or not Economy.robots.has(type_id):
		return {}
	var at: int = crew.depot_of(crew.hub_cell)
	var u: Dictionary = crew.spawn(type_id, tier_of(type_id), at, crew.hub_cell, p_name, join_crew(type_id), _kit_spot(at))
	crew.greet(u)
	return u


## Where the next robot of the arrival crew waits: rings of six round the trash bin, KIT_GAP_M apart
## (they all stood inside one another on one spot, and rolled off in one direction).
const KIT_GAP_M: float = 2.6


func _kit_spot(cell: int) -> Vector3:
	var k: int = crew.units.size()
	var ring: int = k / 6 + 1
	var c: Vector3 = crew.grid.centers[cell]
	var side: Vector3 = SphereMath.any_perpendicular(c).rotated(c, (k % 6 + (ring % 2) * 0.5) / 6.0 * TAU)
	return SphereMath.advance(c, side, ring * KIT_GAP_M / crew.surface.radius)[0]


## Multibots per job at the base Lumi is at (the allocation board).
func allocation() -> Dictionary:
	var a: Dictionary = {}
	for j: String in SphereRobotKinds.JOBS:
		a[j] = 0
	for u: Dictionary in _multibots():
		a[str(u["role"])] += 1
	return a


func _multibots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var here := here_hub()
	for u: Dictionary in crew.robots() if crew else ([] as Array[Dictionary]):
		if u["type"] == "multibot" and (here < 0 or int(u["hub"]) == here):
			out.append(u)
	return out


func move_job(from_job: String, to_job: String) -> bool:
	if from_job == to_job or crew_size(to_job) >= crew_cap():
		return false
	for u: Dictionary in _multibots():
		if str(u["role"]) == from_job and crew.set_job(u, to_job) == "":
			return true
	return false


## The board's presets: shares of the Multibots that clean and plant. The rest water.
func apply_preset(clean_pct: float, plant_pct: float) -> void:
	var mb := _multibots()
	var want := {"clean": roundi(mb.size() * clean_pct), "plant": roundi(mb.size() * plant_pct)}
	want["water"] = maxi(0, mb.size() - int(want["clean"]) - int(want["plant"]))
	var movers: Array[Dictionary] = []
	for u: Dictionary in mb:
		if int(want.get(u["role"], 0)) > 0:
			want[u["role"]] -= 1
		else:
			movers.append(u)
	for u: Dictionary in movers:
		for j: String in want:
			if int(want[j]) > 0 and crew_size(j) < crew_cap():
				want[j] -= 1
				crew.set_job(u, j)
				break


func upgrade_tier(type_id: String) -> bool:
	if not super(type_id):
		return false
	var kind: int = tier_of(type_id)
	for u: Dictionary in crew.robots():
		if u["type"] == type_id:
			# A robot can be above its kind: an old save's Seedling or Drip became a Scoopie of its
			# own level (SaveManager.drop_planting). A bought level never takes one away.
			var t: int = maxi(int(u["tier"]), kind)
			u["tier"] = t
			# The tier affects every base immediately, including robots that
			# move as records and ones midway through a slow on-screen sweep.
			u["rec"]["speed"] = SphereRobotKinds.speed(type_id, t)
			u.erase("spd0")
			var b: SphereBot = u["bot"]
			if b != null:
				SphereRobotKinds.apply(b, type_id, t)
				crew._yard_drive.cruise(u, b, b.speed)
				var rv: RobotVisual = b.visual as RobotVisual
				if rv:
					rv.build(type_id, str(Economy.robot_tiers[clampi(t, 0, Economy.robot_tiers.size() - 1)].get("look", "salvage")))
				SphereCrew.dress(b, type_id, t)
				crew._show_hopper(u)  # A larger bin holds the same salvage at a lower level.
				var bd: BotBadge = b.get_node_or_null("Badge") as BotBadge  # [v6crew] the new model's height, and a flash
				if bd != null:
					bd.position.y = BotBadge.top_of(b.visual) + 0.22
					bd.set_tier(t)
				Vfx.ring(b.global_position + b.dir * 0.15, 2.2, UITheme.GOLD, 1.0)
	return true


func persist_save() -> void:
	pass


func restore() -> void:
	pass
