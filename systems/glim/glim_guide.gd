extends RefCounted
## Juno speaks the next useful action when it has settled. The mission and
## its target stay with Objectives. Only spoken cues enter the local save.

const WindDown := preload("res://systems/glim/wind_down.gd")
const CHECK_S := 0.35
const SETTLE_S := 1.0
const GAP_S := 11.0
const FIRST_BIN := "landing/bin"
const FIRST_BENCH := "landing/bench"
const AGAIN := "task_again"  # the bar's name for a task said again
const DEPOT_WALK_M := 150.0  # further on, turning back is not worth it

var _wait := 0.0
var _candidate := ""
var _stable := 0.0
var _invitation := {}


func tick(delta: float, world: Node) -> String:
	_wait -= delta
	if _wait > 0.0:
		return ""
	_wait = CHECK_S
	var bar := Subtitles.current
	if world == null or Loader.active or not is_instance_valid(bar) or not bar.guide_ready() or not Glim.is_found():
		return ""
	if world.has_method("any_screen_open"):
		if world.any_screen_open():
			return ""
	elif world.has_method("any_modal_open") and world.any_modal_open():
		return ""
	var wren := world.get("wren") as Wren
	if (wren and wren.queued() > 0) or CdFinds.reading_first_card(world):
		return ""
	var ob := world.get("objectives") as Objectives
	if not ob or not ob.revealed or ob.guide_off() or ob._hold > 0.0:
		return ""
	var tutorial := world.get("tutorial") as Tutorial
	if tutorial and not tutorial.done():
		return ""
	var cue := next_cue(ob)
	var said: Dictionary = GameState.flags.get("glim_guide", {})
	cue = WindDown.offer(ob, cue, said)
	var id := str(cue.get("id", ""))
	var topic := str(cue.get("topic", id))
	if topic != _candidate:
		_candidate = topic
		_stable = 0.0
	if id.is_empty() or said.has(id) or said.has(topic) or str(cue.get("text", "")).strip_edges().is_empty():
		return ""
	_stable += CHECK_S
	if _stable < float(cue.get("settle_s", SETTLE_S)):
		return ""
	# Leave the timed press to the player. Keep a settled cue ready for
	# the first quiet moment, provided the action is still available.
	if cue.has("landing") or id in ["scan", "command_map", "hex3/scoopie", "wend_west/haul"]:
		var pilot := ob._patch()
		if pilot and (pilot._scoop_busy > 0.0 or pilot._cubing > 0.0 or pilot.compartment.pending > 0.0):
			return ""
		if pilot and Pace.baler_unlocked() and not Pace.automatic_press() \
				and pilot.compartment.in_perfect_band(pilot.capacity(), Economy.cube_rules.get("perfect_band", [0.9, 1.0])):
			return ""
	var line := str(cue["text"])
	bar.queue_line(line, "glim", id)
	if id == FIRST_BIN:
		# The reveal has its own live instructions for the load in hand.
		TrashBin.events.built.connect(bar.dismiss_guide.bind(id), CONNECT_ONE_SHOT)
	if id == "return_yard":
		_invitation = cue
		# A queued voice line may have waited behind a repair or WREN.
		ob.return_invite_until_ms = Time.get_ticks_msec() + Objectives.RETURN_INVITE_MS
	if id == "crew_bale":
		ob.offered_bale = ob._patch().pickup_target()
		EventBus.cube_cashed.connect(bar.dismiss_guide.bind(id).unbind(2), CONNECT_ONE_SHOT)
	if cue.has("hire_role"):
		var fleet := world.get("fleet") as SphereFleet
		if fleet and fleet.here_hub() >= 0:
			for event: Signal in [fleet.hired_at, fleet.order_paid]:
				if event.is_connected(_on_hire):
					event.disconnect(_on_hire)
				event.connect(_on_hire.bind(fleet, fleet.here_hub(), cue.hire_role, bar, id))
	if id in ["robot", "hex3/scoopie", "robot2", "hex10/haul", "haul"]:
		# An optional hire tip can expire before the cleanup task.
		# Godot treats both bound IDs as one listener. Replace the old
		# one so the purchase dismisses the instruction still on screen.
		var dismiss := bar.dismiss_guide.bind(id).unbind(1)
		if EventBus.robot_built.is_connected(dismiss):
			EventBus.robot_built.disconnect(dismiss)
		EventBus.robot_built.connect(dismiss, CONNECT_ONE_SHOT)
	if id in ["command_map", "scan"]:  # the line names Juno's button: it opens that page next
		JunoHub.ask("robots" if id == "command_map" else "upgrades")
	said[id] = true
	if topic != id:
		said[topic] = true
	GameState.flags["glim_guide"] = said
	GameState.flags.erase("glim_hello")
	_wait = GAP_S
	return line


## The task once more, also when it was said before: where the card sends Lumi first (the bin, the
## scale), else Juno's own words for the step, else the card's. On a planet's route: the card's.
func task_again(ob: Objectives) -> Dictionary:
	if not ob.situation_target().is_empty():
		return {"text": ob.situation}
	var d := ob.current()
	if d.is_empty() or (not d.has("_ending") and ob.value_of(d) >= ob.target_of(d)):
		return {}
	var target := ob.step_target(d)
	if target.get("fly_home", false):
		return {"text": tr("Let's fly back to the workbench at home.")}
	var cue := task_cue(d, target, ob)
	var card := Objectives.texts(d)
	# On a planet's route his own line may tell a story (what the depot needs next, on Ochre). Who has
	# lost the way needs the job. Without an id the story still comes by itself, once.
	var way := _planet_line(d, "ways")
	if way != "" and str(cue.get("text", "")).strip_edges() in ["", card[0].strip_edges()]:
		return {"text": way}
	var own := _planet_line(d)
	if own != "" and str(cue.get("text", "")) == own and not PlanetSteps.is_hub_step(d) and not card[1].strip_edges().is_empty():
		return {"text": card[1]}
	if not str(cue.get("text", "")).strip_edges().is_empty():
		return cue
	return {"text": card[1] if not card[1].strip_edges().is_empty() else card[0]}


## Says it on the bar and returns the line. `lost`: nobody asked, so it waits for a quiet bar ("" until
## then) and names the way to ask.
func say_again(world: Node, lost: bool = false) -> String:
	var bar := Subtitles.current
	var ob := world.get("objectives") as Objectives if world else null
	if ob == null or not is_instance_valid(bar):
		return ""
	if lost:
		var wren := world.get("wren") as Wren
		if not bar.guide_ready() or ob._hold > 0.0 or ob.guide_off() or (wren and wren.queued() > 0):
			return ""
	var cue := task_again(ob)
	var line := str(cue.get("text", "")).replace("\n", " ").strip_edges()
	if line.is_empty():
		return ""
	if lost:
		line = (line + " " + Objectives.ask_tip()).strip_edges()
	bar.dismiss_guide(AGAIN)  # asked twice: the line starts over, it does not queue behind itself
	bar.queue_line(line, "glim", AGAIN)
	var said: Dictionary = GameState.flags.get("glim_guide", {})
	for key: String in ["id", "topic"]:  # said now: the automatic cue need not follow
		if cue.has(key):
			said[str(cue[key])] = true
	GameState.flags["glim_guide"] = said
	_wait = GAP_S
	return line


## A driver tip shares the clean-up goal's ID. Only retire it after
## the requested hire here, even while the Bot Bay has paused the bar.
func _on_hire(hub: int, role: String, fleet: SphereFleet, yard: int, wanted: String, bar: Subtitles, id: String) -> void:
	if hub != yard or (not wanted.is_empty() and wanted != role):
		return
	for event: Signal in [fleet.hired_at, fleet.order_paid]:
		if event.is_connected(_on_hire):
			event.disconnect(_on_hire)
	if is_instance_valid(bar):
		bar.dismiss_guide(id)


func next_cue(ob: Objectives) -> Dictionary:
	var said: Dictionary = GameState.flags.get("glim_guide", {})
	if GameState.flags.get("glim_hello", false) and not said.has("hello"):
		return {"id": "hello", "text": tr("Lumi! Follow my light. For music, open %s.") % Tunes.receiver_control()}
	var d := ob.current()
	# The job still wants a robot until release. The paid order card owns
	# the countdown and return prompt, so don't ask for a second purchase.
	if d.has("_bay_order"):
		return {}
	if d.is_empty() or (not d.has("_ending") and ob.value_of(d) >= ob.target_of(d)):
		return {}
	# The landing director waits for the approach and disembarkation. Let
	# WREN explain how to fly back before Juno starts the local assignment.
	if d.get("id") == "ochre_depot" and HomewardDirector.of(ob.world) and not Homeward.beat_done("ochre_arrive"):
		return {}
	var active := ob.situation_target()
	var build := _first_buy(ob, d, said)
	if not build.is_empty():
		if not _standing_still(ob) or Settings.guide_level == Access.Guide.OFF:
			return {}
		build["landing"] = true
		return build
	if not active.is_empty() and active[0] is Vector3:
		var rocket: Variant = ob.away_rocket()
		if rocket is Vector3 and active[0] == rocket:
			return {}
		match ob.situation_to:
			"depot":
				if is_instance_valid(ob.offered_bale):
					return {}  # already asked for this delivery
				return {"id": "scale", "text": tr("I'll lead you to the scale. Bring that bale!")}
			"bin":
				if not Pace.dump_allowed():
					return {}  # The Baler may have arrived since the card's last poll.
				return {"id": "bin", "text": tr("Full chest? Let's empty it at the bin.")}
		return {}
	var target := ob.step_target(d)
	if target.get("fly_home", false):
		return {"id": "fly_home", "text": tr("Let's fly back to the workbench at home.")}
	# A paid builder arrives switched off. Point out its controls once
	# while the player can still visit the Bay in this yard.
	if not said.has("builder_start") and BotFabricator.pending_intro(ob.world) \
			and ob.world.get("launching") != true and not d.has("_visit") \
			and not str(d.get("id", "")).begins_with("hub_wake_") and target.get("to") != "rocket":
		return {"id": "builder_start", "text": tr("Your builder is ready. Start it at the Bot Bay.")}
	# Robots rest at finished bases and no new one can be bought: only a page of the Bot Bay spoke of the shuttle.
	if not said.has("crew_shuttle"):
		var builder := BotFabricator.of(ob.world)
		if builder and builder.shuttle_tip():
			return {"id": "crew_shuttle", "text": tr("Some robots have nothing left to do. Switch on the free Crew shuttle at the Bot Bay. It takes them where there is work.")}
	if ob.return_invite_until_ms > Time.get_ticks_msec() and not said.has("return_yard") and d.has("_goal") \
			and not Goals.is_return(str(d.get("id", ""))):
		var town := _return_destination(ob.world)
		if town != "":
			return {"id": "return_yard", "stop": town, "goal": d._goal,
				"text": tr("We could fly to %s and start a crew there.") % town}
	# A second cleaner can help finish the third block. Mention the
	# funded hire once before teaching the lamp, leaving the street marked.
	if d.get("_scoopie_offer", false) and target.get("to") == "hex" and not said.has("hex3/scoopie"):
		var pilot := ob._patch()
		if is_instance_valid(pilot) and pilot.carried.is_empty():
			return {"id": "hex3/scoopie", "text": d["desc"]}
	# Lumi can finish the first hex before repairing Juno. Offer the control
	# hints on the next cleanup instead, unless the player has already scanned.
	if said.has("hello") and not said.has("scan") and target.get("to") == "hex" and GameState.stats.get("glim_scans", 0) == 0:
		return {"id": "scan", "text": tr("Press %s and choose Scan. I'll light up what's left. My upgrades are there too.") % Settings.glyph("open_juno")}
	# The robot works on its own. Introduce steering without blocking the mission.
	if d.get("id") in ["hex3", "hex10", "wend_west"] and target.get("to") == "hex" \
			and not said.has("command_map") and GameState.stats.get("robots_built", 0) > 0:
		var key := Settings.glyph("open_juno")
		if key != "—":
			return {"id": "command_map", "text": tr("Press %s and choose Robots. Pick a dirty hex to send Scoopie there first.") % key}
	# WREN's plans can arrive several hexes before the hire objective. Once
	# the Bay can act on them, stop suggesting hand delivery as the only job.
	if d.get("_haul_offer", false) and target.get("to") == "hex":
		var pilot := ob._patch()
		if is_instance_valid(pilot) and pilot.carried.is_empty():
			return {"id": "hex10/haul", "text": d["desc"]}
	# Teach hand delivery once, on the bale the button would actually take.
	# Lumi may already have pressed enough to pay for the second cleaner.
	if d.get("id") in ["hex3", "robot2", "hex10", "haul"] and target.get("to") == "hex" and not said.has("crew_bale"):
		var line := _bale_in_reach(ob, d["id"])
		if not line.is_empty():
			return {"id": "crew_bale", "text": line}
	# Share one scanner lesson with the optional driver and the later bills.
	if Objectives.parts_scan_job(d) and target.get("to") == "hex" and not said.has("base2/metal"):
		var juno := GlimDirector.of(ob.world)
		if juno and juno.parts_scan_ready(ob):
			var button := Settings.glyph("open_juno")
			if button != "—":
				return {"id": "base2/metal", "text": tr("Press %s and choose Scan. Diamonds mark metal for Parts.") % button}
	if d.has("_bay_action"):
		return {"id": "bench2/" + str(d["_bay_action"]), "text": str(d["desc"])}
	var price := ob.step_price()
	var work: Dictionary = d.get("_launch_work", {})
	if work.get("cue") in ["assembling", "release"]:
		return {}  # The timer and the Bay's ready notice cover the paid order.
	if not work.is_empty() and (work.get("cue") in ["claim", "fund_trip"] or not Objectives.parts_only_short(price)):
		return _automatic_task(d, target, ob)
	if not price.is_empty() and not GameState.can_afford_all(price):
		if d.get("id") == "base2" and not GameState.can_afford_all({"parts": price.get("parts", 0)}):
			if said.has("base2/metal"):
				return {}
			return {"id": "base2/save", "text": tr("Save Parts for the Workshop. Your bales will be worth more.")}
		if Objectives.parts_only_short(price):
			if ob.metal_available():
				return {"id": "parts", "text": tr("Scoop up scrap metal for Parts.")}
			if target.get("to") == "hex" and HexSalvage.per_hex() > 0.0:
				return {"id": "parts", "text": tr("Clean new hexes for Parts.")}
			return {}
		if (d.get("id") in ["base_4", "rocket_tier_3", "base_5"] or Objectives.base_bill(d)) and target.get("to") == "hex":
			if said.has("fleet/backlog"):
				return {}
			var tip := _backlog_tip(ob, price)
			if not tip.is_empty():
				return {"id": "fleet/backlog", "hire_role": "haul", "text": tip}
		# Distant crews earn income but cannot collect bales at this scale.
		var local := ob.world.get("fleet") as SphereFleet if ob.world else null
		if local and local.here_hub() >= 0 and local.crew_size("haul") > 0:
			if not Currencies.local_is_cubes():
				return {"id": "earn", "text": tr("Press bales. Your Haul Bug burns them for %s.") % Currencies.local_unit()}
			return {"id": "earn", "text": tr("Press bales. Your Haul Bug burns them for cubes.")}
		if not Currencies.local_is_cubes():
			return {"id": "earn", "text": tr("Carry bales to the scale by the bin for %s.") % Currencies.local_unit()}
		return {"id": "earn", "text": tr("Carry bales to the scale by the bin for cubes.")}
	# Both banks are done and the walk is long: the one stretch with savings and nothing to buy.
	if d.get("id") == "hub_fly_2" and not said.has("hub_fly_2/depot") and _depot_before_walk(ob, d):
		return {"id": "hub_fly_2/depot", "text": tr("We can afford the Depot at the home workbench. Bales are worth more with it.")}
	var task := _automatic_task(d, target, ob)
	if not task.is_empty() and not said.has(task.id) and not said.has(task.get("topic", task.id)):
		return task
	# The crane's plans were a transient reward caption. Offer them again
	# at a usable bench, after the current directions have had their turn.
	if not said.has("builder_plans") and target.get("to") in ["bench", "hex"] \
			and not d.has("_visit") and d.get("key") != "hubs_woken" and _builder_ready(ob.world, price):
		return {"id": "builder_plans", "text": tr("Want a robot that builds robots? Look under Base.")}
	return task


## The four later routes start with a local cleanup, then WREN's tower.
## Both marked spots are free. Leave the card and its marker on the job.
func _first_buy(ob: Objectives, d: Dictionary, said: Dictionary) -> Dictionary:
	var tower := str(d.get("id", "")) == "tower"
	if not tower and (ob.step != 0 or d.get("key") != "hexes_cleaned"):
		return {}
	var planet := PlanetSteps.planet()
	if planet == "verdance" or d.get("_planet") != planet or SignalTower.tier() > 0:
		return {}
	var sites := OrbitSites.of(ob.world)
	# Tidewell's landing can be between yards, with home still nearest.
	if sites and sites.purpose and sites.purpose.hud_site() != 0:
		return {}
	if ob.situation_to == "home" or ob._depot_lift(d):
		return {}
	var bin := Camp.bin_ok()
	var delivery: bool = ob.situation_to in ["bin", "depot"] or d.get("_bay_action") == "sell"
	var price := SignalTower.next_cost()
	var funded := not price.is_empty() and GameState.can_afford_all(price)
	if not bin and (not said.has(FIRST_BIN) or delivery or (tower and not funded)):
		var pilot := ob._patch()
		var bale := not Pace.dump_allowed() or (pilot != null and not pilot.carried.is_empty())
		return {"id": FIRST_BIN, "text": tr("Build the trash bin first. Its scale takes your bales.") if bale \
			else tr("Let's build the trash bin, Lumi. You can empty your chest there.")}
	if delivery:
		return {}
	if not Camp.bench_ok():
		if (bin or tower) and (not said.has(FIRST_BENCH) or tower):
			return {"id": FIRST_BENCH, "text": tr("Build the workbench on its marked spot first.")}
		return {}
	if ob.situation_to == "bench" and not tower:
		return {}
	if funded and not said.has("tower") and HubBuilds.listed(ob.world, "signal_tower"):
		# Share the route's speech key. A later card or Continue cannot repeat it.
		var line := _planet_line(d) if tower else tr("We can buy a signal tower, Lumi. Look under Base at the workbench.")
		return {"id": "tower", "text": line}
	if tower and not funded and not Pace.baler_unlocked():
		return {"id": "earn", "text": tr("Empty your chest at the bin to earn money for the tower.")}
	return {}


func _standing_still(ob: Objectives) -> bool:
	var pilot := ob._patch()
	if not pilot or pilot.cine_hold or pilot.hands_busy or pilot._moving:
		return false
	if pilot.input is PlayerInput and not (pilot.input as PlayerInput).enabled:
		return false
	var camp := Camp.of(ob.world)
	if camp and camp.repairing:
		return false
	var motor := pilot.sphere_motor
	return motor.grounded and motor.hv.is_zero_approx() if motor else pilot.velocity.is_zero_approx()


func _builder_ready(world: Node, price: Dictionary) -> bool:
	if not world or world.get("launching") == true:
		return false
	var planet := BotFabricator.planet_of(world)
	# On Verdance the plans come with the crane's plates. Elsewhere they came along.
	if planet == "verdance":
		if not GameState.flags.get("rocket_piece_plates", false) or GameState.flags.get("rocket_piece_fuel", false):
			return false
	elif not PlanetSteps.guided(planet) or not BotFabricator.unlocked(world) or BotFabricator.built(world):
		return false
	if not world.has_method("near_bench") or not world.call("near_bench") or not Camp.bench_ok() \
			or not HubBuilds.listed(world, "bot_fabricator") or not UpgradesScreen.tab_visible("patch", world):
		return false
	# Budget for the same first order as the workbench row. Savings can
	# cover the current objective, so don't count the Depot bill twice.
	var config := BotFabricator.settings(planet)
	var first := BotFabricator.next_type(config.default_mix, {}, BotFabricator.types())
	if first.is_empty():
		return false
	var keep := BotFabricator.reserve_for(world, planet)
	for key: String in price:
		keep[key] = maxf(float(keep.get(key, 0)), float(price[key]))
	var order := BotFabricator.robot_cost(first, planet)
	for key: String in order:
		keep[key] = float(keep.get(key, 0)) + float(order[key])
	return Objectives.LaunchJobs.spare(keep, BotFabricator.cost(planet))


## Only highlight a town Juno actually named. Landing there or losing
## capacity cancels the invitation instead of suggesting a different town.
func invited_stop(ob: Objectives, card: Dictionary) -> String:
	if _invitation.is_empty() or Time.get_ticks_msec() >= ob.return_invite_until_ms:
		return ""
	if _invitation.goal != card.get("_goal") or ob.step_target(card).get("fly_home", false):
		return ""
	return _invitation.stop if _invitation.stop == _return_destination(ob.world) else ""


## Offer one real destination from the local rocket list. Leave the marker
## and the free flight to Ochre alone until Lumi chooses another town.
func _return_destination(world: Node) -> String:
	return str(return_stop(world).get("name", ""))


func return_stop(world: Node, resume: bool = false) -> Dictionary:
	var k := Homeward.current_planet()
	if k < 0 or not Goals.can_revisit(k) or StoryArc.full() \
			or Homeward.clean_share(k) >= Homeward.cap_for(k) - Homeward.SHARE_EPS:
		return {}
	var planet := PlanetSteps.planet()
	if k == 0 and Homeward.drive() == 5 and Homeward.progress_blocker(Homeward.drive_def(6)).is_empty():
		return {}
	var sites := OrbitSites.of(world)
	if not sites or not sites.purpose or not sites.rocket_spot or not sites.rocket_unlocked():
		return {}
	var here := sites.purpose.site
	if here != sites.rocket_site() or HubPlan.at_limit(planet):
		return {}
	if not HubPlan.is_main(planet, here) and not HubPlan.woken(here):
		return {}
	var unfinished := {}
	for row: Dictionary in sites.destinations():
		var site := int(row.site)
		if row.has("locked") or HubPlan.is_main(planet, site) or HubPlan.woken(site):
			continue
		if not HubPlan.seen(site):
			return row
		if resume and unfinished.is_empty():
			unfinished = row
	if unfinished.is_empty():
		return {}
	# The last visit need not have finished its landmark. Check the whole
	# plan before falling back, including towns not listed at this pad.
	for entry: Dictionary in HubPlan.entries(planet):
		var site := int(entry.site)
		if not HubPlan.is_main(planet, site) and not HubPlan.seen(site) and not HubPlan.woken(site):
			return {}
	return unfinished


## The full task remains available on request. Automatic speech should
## add something beyond either version of the title already on the card.
func _automatic_task(d: Dictionary, target: Dictionary, ob: Objectives) -> Dictionary:
	# Keep a start for the named receipt if Lumi hires immediately. The
	# Bot Bay hint can still play when a second slot opens before the hire.
	if d.get("id") == "robot" and is_instance_valid(Subtitles.current) and not Subtitles.current.room_for_warning():
		return {}
	# The paid pad card covers the action. WREN has already explained
	# the coil, and the first climb needs room for the descent warning.
	if d.get("id") == "shuttle" and "shuttle" in GameState.flags.get("wren_steps", []):
		return {}
	if d.get("id") == "hub_fly_3" and is_instance_valid(Subtitles.current) \
			and HubHop.first_diversion(PlanetCfg.current_or("verdance"), int(GameState.orbit.get("rocket_site", -1)), ob.plan_site(3)) \
			and not Subtitles.current.room_for_warning():
		return {}
	# WREN explains the coil on departure. Save the single boost lesson
	# for the open lane, or the first 100 m if Lumi takes a side street.
	# Asking for directions manually still gives the controls at once.
	if d.get("id") == "hub_fly_2" and ob.walking(d):
		var orbit := ob.world.get("orbit") as SliceOrbit
		var terrain := orbit.globe.terrain if orbit and orbit.globe else null
		var pilot := ob._patch()
		if terrain and terrain.service_clear_m > 0.0 and pilot and not terrain.on_service_road(pilot.global_position):
			var left := ob.walk_left_m(d)
			if float(GameState.flags.get("walk_from_m", left)) - left < 100.0:
				return {}
	if d.get("id") == "wend_west" and target.get("to") == "hex" and not target.has("scale_cost") \
			and not GameState.flags.get("glim_guide", {}).has("wend_west/haul"):
		var fleet := ob.world.get("fleet") as SphereFleet if ob.world else null
		if _can_relieve_crossing(fleet):
			return {"id": "wend_west/haul", "hire_role": "haul", "text": CrewTalk.pile_line(fleet.crew, fleet.crew.hub_cell)}
	var cue := task_cue(d, target, ob)
	var line := str(cue.get("text", "")).strip_edges()
	if line.is_empty() or line == ObjectiveCard.title_of(d, true).strip_edges() \
			or (d.has("short") and line == ObjectiveCard.title_of(d).strip_edges()):
		return {}
	# With Juno along, WREN takes the first story line. A second can be
	# Juno's own hint. LateRadio takes every line paired with radio_at.
	# Requests still go straight to task_cue, even before WREN has spoken.
	if d.get("radio", false):
		var lines := Objectives.step_lines(d)
		for i: int in (lines.size() if d.has("radio_at") else mini(1, lines.size())):
			if line == Objectives.glyphs(tr(str(lines[i]))).strip_edges():
				return {}
	return cue


## Back on the home bank, cover both the extra driver and the first
## Garden Row crew before suggesting a detour to the Bay.
func _can_relieve_crossing(fleet: SphereFleet) -> bool:
	if not fleet or not fleet.crew or fleet.bay_orders().has(BotBay.HOME) or not BotBay.built() or PlanetCfg.current_or("verdance") != "verdance":
		return false
	var home := fleet.crew.hub_cell
	if not fleet.crew.short_haul.get(home, false) or fleet.here_hub() != home or fleet.crew_size("haul") != 1:
		return false
	if not fleet.can_build("haulbug") or not CrewTalk.needs_hauler(fleet.crew, home):
		return false
	return GameState.can_afford_all(_crossing_budget(fleet))


## The card asks for the Depot only after the second rocket, but it is sold from base level 2 on.
## Offered while Lumi is still near home, and only if Garden Row stays paid for.
func _depot_before_walk(ob: Objectives, d: Dictionary) -> bool:
	var hub := ob.world.get("hub") as Hub if ob.world else null
	var fleet := ob.world.get("fleet") as SphereFleet if ob.world else null
	if not hub or hub.level != 2 or not fleet or not fleet.crew or not ob.walking(d):
		return false
	var left := ob.walk_left_m(d)
	if float(GameState.flags.get("walk_from_m", left)) - left > DEPOT_WALK_M:
		return false
	return GameState.can_afford_all(_depot_budget(hub))


## The Depot, and what Garden Row asks for first. The crew at home earns the rest of Garden Row's
## bill several times over during the walk.
static func _depot_budget(hub: Hub) -> Dictionary:
	var total: Dictionary = hub.level_def(3).get("cost", {}).duplicate()
	for price: Dictionary in [HubPlan.wake_cost("verdance"), FarYard.cost("verdance", "bench")]:
		for key: String in price:
			total[key] = float(total.get(key, 0)) + float(price[key])
	return total


static func _crossing_budget(fleet: SphereFleet) -> Dictionary:
	var total := HubPlan.wake_cost("verdance").duplicate()
	for building: String in ["bench", "bot_bay"]:
		var price := FarYard.cost("verdance", building)
		for key: String in price:
			total[key] = float(total.get(key, 0)) + float(price[key])
	for model: String in ["scoopie", "haulbug"]:
		total["cubes"] = float(total.get("cubes", 0)) + fleet.build_cost(model).to_float()
		total["parts"] = float(total.get("parts", 0)) + fleet.build_parts(model).to_float()
	total["cubes"] += fleet.build_cost("haulbug", 1).to_float()
	total["parts"] += fleet.build_parts("haulbug", 1).to_float()
	return total


## While saving for the last two towns, one optional hire can put a local
## pile to work. Leave the card, marker and workbench on the original job.
func _backlog_tip(ob: Objectives, price: Dictionary) -> String:
	var sites := OrbitSites.of(ob.world) if ob.world else null
	if not sites or not sites.purpose or not sites.sm or not PlanetSteps.guided(sites.sm.planet_id):
		return ""
	var site := sites.purpose.site
	if site <= 0 or site >= sites.sm.sites.size() or not HubPlan.woken(site) or not FarYard.is_built(site, "bot_bay"):
		return ""
	var fleet := ob.world.get("fleet") as SphereFleet
	var hub := int(sites.sm.sites[site].get("cell", -1))
	if hub < 0 or not fleet or not fleet.crew or fleet.bay_orders().has(str(site)) or not fleet.crew.short_haul.get(hub, false) or fleet.here_hub() != hub:
		return ""
	var cash := GameState.get_currency("cubes").to_float()
	var goal := float(price.get("cubes", 0))
	# Preserve all required Parts. A hire must be small both against our
	# savings and the amount left to earn. Let the last tenth go to the goal.
	if cash >= goal * 0.9 or fleet.build_cost("haulbug").to_float() > 0.1 * minf(cash, goal - cash):
		return ""
	if GameState.get_currency("parts").to_float() < float(price.get("parts", 0)) + fleet.build_parts("haulbug").to_float():
		return ""
	# The crew's one-second summary can outlive a pickup. Count reachable,
	# unclaimed bales again and match the hire the Bot Bay opens on.
	if fleet.crew_size("clean") == 0 or not fleet.can_build("haulbug") or not CrewTalk.needs_hauler(fleet.crew, hub):
		return ""
	if fleet.crew_size("haul") == 0:
		return tr("Add a Haul Bug here to carry the crew’s bales to the bin.")
	return CrewTalk.pile_line(fleet.crew, hub)


## The radio and the hire receipt may finish after Lumi leaves the Bay.
func _cleaner_in_view(world: Node) -> bool:
	var fleet := world.get("fleet") as SphereFleet if world else null
	if not fleet or not fleet.crew or not world.is_inside_tree():
		return false
	var camera := world.get_viewport().get_camera_3d()
	if not camera:
		return false
	for unit: Dictionary in fleet.crew.units:
		if unit.get("role") != "clean" or unit.get("mode") == "idle":
			continue
		var bot := unit.get("bot") as Node3D
		if is_instance_valid(bot) and bot.is_visible_in_tree() and camera.is_position_in_frustum(bot.global_position):
			return true
	return false


func _pickup(ob: Objectives) -> JunkCube:
	var p := ob._patch()
	if not is_instance_valid(p) or not p.is_inside_tree() or not p.carried.is_empty():
		return null
	var bale := p.pickup_target()
	return bale if is_instance_valid(bale) and not bale.is_queued_for_deletion() else null


func _bale_in_reach(ob: Objectives, step: String) -> String:
	var fleet := ob.world.get("fleet") as SphereFleet if ob.world else null
	if not fleet or fleet.crew_size("clean") == 0 or fleet.crew_size("haul") > 0:
		return ""
	var bale := _pickup(ob)
	if not bale:
		return ""
	if bale.get_parent() is SphereBales:
		return _crew_bale_tip(ob.goals())
	var pile := ob.world.get("_cubes_root") as Node
	if not pile or bale.get_parent() != pile or pile.get_child_count() < 2 or ob._patch()._cubing > 0.0:
		return ""
	var model := "scoopie" if step in ["hex3", "robot2"] and fleet.robot_total() < 2 else "haulbug"
	if GameState.can_afford("cubes", fleet.build_cost(model)):
		return ""
	return tr("Until we have a Haul Bug, press [%s] by a bale and carry it to the scale.") % Settings.glyph("interact")


func _crew_bale_tip(goals: Goals) -> String:
	var key := Settings.glyph("interact")
	# A sale advances the count now, even when earlier goals postpone its reward.
	if goals and "cash_10" not in GameState.flags.get("goals_done", []):
		for i: int in goals.chain.size():
			var goal: Dictionary = goals.chain[i]
			if goal.get("id") != "cash_10":
				continue
			if not goals.is_done(i) and goal.get("type") == "stat" and goal.get("key") == "cubes_cashed" \
					and goals.target_of(i) - goals.value_of(i) == 1.0:
				return tr("Press [%s] to pick up Scoopie's bale. Take it to the scale to reach %d burned!") % [key, int(goals.target_of(i))]
			break
	return tr("Scoopie made a bale! Press [%s] beside it and take it to the scale.") % key


## The map's last shore stretch is already the approach to Garden Row.
## Teach boost on the open road, in the same slot as Juno's directions.
func _walk_line(ob: Objectives, d: Dictionary, town: String, touch: bool) -> String:
	var usual := tr("This way to %s. I'll stay close.") % town
	var pad := Settings.last_input_pad
	var action := Settings.binding("boost", pad)
	var p := ob._patch()
	if not action or (touch and not pad) or not p or not p.sphere_motor or p.sphere_motor.boost_t > 0.0 \
			or p.sphere_motor.boost_mult <= 1.0 or p.thermal.reset_left > 0.0 or p._cubing > 0.0 \
			or ob.walk_left_m(d) <= float(JourneyGround.cfg().get("sea_seen_m", 420.0)):
		return usual
	if not pad and PromptGlyph.double_tap() != "":
		return tr("This way to %s. Double-tap [%s] to boost.") % [town, Settings.glyph("move_forward")]
	var key := Settings.glyph("boost")
	if action is InputEventJoypadButton and action.button_index in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		return tr("This way to %s. Click and hold [%s] to boost.") % [town, key]
	return tr("This way to %s. Hold [%s] to boost.") % [town, key]


func task_cue(d: Dictionary, target: Dictionary, ob: Objectives) -> Dictionary:
	var id := str(d.get("id", ""))
	var key := str(d.get("key", ""))
	var cue := {"id": id, "text": Objectives.texts(d)[0]}
	var own := _planet_line(d)
	if d.get("_supply_upgrade", false):
		return {"id": id + "/supply", "text": tr("More towns need supplies. Let's upgrade the rocket at the workbench.")}
	if d.get("type") == "river":
		if id == "wend_approach" and target.get("row", []) == ["patch", Pace.UP_LIFT]:
			cue["text"] = tr("Let your crew lift heavy trash or buy Lift Strength II at the workbench.")
		elif id == "wend_approach" and target.get("row", []) == ["patch", Pace.UP_SCOOP_SIZE]:
			cue["text"] = tr("Scoop Size II grabs up to three pieces at once.")
		elif id == "wend_approach" or d.get("bank") == "repair":
			# The card gives the action and key. Juno can explain what
			# lies on the other bank and why the crew needs a crossing.
			var lines := Objectives.step_lines(d)
			cue["text"] = str(lines[0]) if not lines.is_empty() else Objectives.texts(d)[1]
		elif target.get("to") == "place" and d.get("bank") == "east":
			cue["text"] = tr("Follow my light to the east bank.")
		elif target.get("to") == "hex" and d.get("bank") == "east":
			cue["text"] = tr("Help the crew clear the east bank for rocket parts.")
		elif id == "wend_west" and target.has("scale_cost"):
			cue["text"] = tr("Repair this outpost for %s to shorten the drive.") % Outposts.cost_text(target.scale_cost)
		elif target.get("to") == "hex":
			cue["text"] = tr("Clear this bank for rocket parts. I'll light the way.")
		return cue
	if key == "hubs_seen" and id.begins_with("hub_fly_"):
		var site := ob.plan_site(int(id.get_slice("_", 2)))
		var planet := PlanetCfg.current_or("verdance")
		var town := HubPlan.hub_name(planet, site) if site > 0 else ""
		if town != "":
			var pad := int(GameState.orbit.get("rocket_site", -1))
			if ob.walking(d):
				cue["text"] = _walk_line(ob, d, town, DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
			elif pad >= 0 and Hub.rocket_built() and GameState.orbit.get("hubs_flown", []).is_empty() \
					and pad == FarYard.rocket_base(planet) and HubHop.first_diversion(planet, pad, site):
				# Juno clung to the outside of the pod on the way down.
				cue["text"] = tr("Pick %s at the rocket. I'm riding inside this time!") % town
			else:
				cue["text"] = own if own != "" else _flight_line(planet, site, town)
		return cue
	if key == "hubs_woken":
		if d.has("_yard_price") and target.get("to") == "":
			return {}  # Wait until the building spot actually has a marker.
		return town_cue(ob, d)
	if Objectives.offers_survey_flight(d) and not d.has("_survey_stop"):
		var next := ob.survey_stop()
		if next < 0:
			return {}
		var sites := OrbitSites.of(ob.world)
		var region := sites.purpose.planet
		var reward := Currencies.cost_text(HubPlan.entry(region, next).get("gift", {}))
		if reward.is_empty():
			return {}
		cue["id"] = "%s/%d" % [id, next]
		var town := HubPlan.hub_name(region, next)
		var work := _trade_tip(ob, id, sites.purpose, next, town) if target.get("to") == "hex" else ""
		cue["text"] = work if work != "" else tr("Keep cleaning or fly to {base}. Wake it to earn {reward}.").format({"base": town, "reward": reward})
		return cue
	if d.has("_drill_option") and target.get("to") == "hex":
		# One invitation across every five-percent marker and Continue.
		var line := tr(str(Homeward.leave_def(0).get("toast", "")))
		return {"id": "home_restore/drill", "text": line + " " + str(d["_drill_option"])}
	if d.has("_tool_trip") and target.get("pos") is Vector3 and Homeward.current_planet() == 0:
		var drill := Homeward.blocking_tech(0) == "deep_drill" and Homeward.stored_pct(0) <= Homeward.cap_for(0) + Homeward.SHARE_EPS
		# The crew can finish the streets long after hitting a tool limit.
		# The survey uses exact live land, never the rounded or credited share.
		# Keep the planet's renewal ceremony for the actual restoration.
		if Homeward.hud_fraction() >= 1.0 and HubPlan.next_site("verdance") < 0 \
				and not OnePlanet.on() and Homeward.cap_for(0) < 1.0 and not Homeward.restored(0):
			var said: Dictionary = GameState.flags.get("glim_guide", {})
			var line := tr("I flew down every street, Lumi. They're clear in all ten towns!")
			if drill and not said.has("home_restore/drill_limit"):
				line = tr("All ten towns are clear, Lumi! Ochre's drill gets us past 68%.")
			return {"id": "home_restore/streets", "text": line}
		if drill:
			return {"id": "home_restore/drill_limit", "text": tr(str(Homeward.tech_def("deep_drill").desc))}
	if Goals.is_return(id):
		# The rocket marker already names the next yard. Save the cleanup
		# instruction for a landing with a marked hex.
		if d.has("_survey_stop"):
			return {}
		# All optional surveys share one instruction. Skip the reward list.
		return {"id": id, "topic": "verdance_return", "text": tr(Objectives.goal_reason(d))}
	if d.has("_launch_work"):
		# Three cleanup milestones can recommend the same job. Say it once
		# across all three and keep at most one job announcement per milestone.
		var work: Dictionary = d["_launch_work"]
		if work.get("cue", "") in ["request", "claim"]:
			# The board announces its own rewards. Keep the running count quiet.
			return {}
		var topic := "bench" if work.has("bench") else str(work.get("bay", work.get("cue", id)))
		cue["topic"] = "launch/" + topic
		if topic.begins_with("build_"):
			cue["hire_role"] = Fleet.crew_of_type(topic.trim_prefix("build_"))
		if id == "home_drive_5":
			# One crew or sales tip and one tool tip at most. Keep the actual
			# drive cue available for the moment we can point at the rocket.
			cue["id"] = id + ("/tool" if topic == "bench" else "/earn")
		cue["text"] = work["why"]
		return cue
	if not d.get("wait_flag", "").is_empty() and not GameState.flags.get(d["wait_flag"], false):
		return {"id": id + "/wait", "text": Objectives.texts(d)[1]}
	if d.has("_research_active"):
		# Reuse the project's speech key so starting work never adds a prompt.
		cue["text"] = str(d["desc"])
		return cue
	if Objectives.bench_short(d):
		return {"id": id + "/bench", "text": Objectives.texts(d)[1]}
	match id:
		"glim", "tower2", "hex":
			return {}  # the repair, the radio scene or the scanner cue already covers this
		"bench2":
			cue["text"] = tr("Let's build a Bot Bay at the workbench. I could use a hand.")
		"robot":
			cue["text"] = tr("The Bot Bay is ready. Let's make our first robot!")
		"hex3":
			cue["text"] = tr("Look at it go! Let's clear three hexes together.") if _cleaner_in_view(ob.world) else tr("Let's clear three hexes. Scoopie's work counts too.")
		"hex10":
			var fleet := ob.world.get("fleet") as SphereFleet if ob.world else null
			var bale := _pickup(ob)
			if bale and bale.get_parent() is SphereBales and fleet and fleet.crew_size("clean") > 0 and fleet.crew_size("haul") == 0:
				cue["text"] = tr("Haul the crew’s bales while they clear the next hex.")
			else:
				cue["text"] = tr("Let's clear five hexes. I'll count the crew's, too.")
		"ochre_depot":
			if target.get("row") == ["patch", Pace.UP_LIFT]:
				cue["text"] = ob.depot_tip()
			elif target.get("to") == "hex" and Pace.baler_unlocked() and int(CradleMode.profile.get("travel_upgrades", {}).get("baler", 0)) > 0:
				# Quote Ochre's bonus on this load, independent of Lumi's
				# pressure upgrade or any Perfect and Pure multipliers.
				var bonus := roundi((CradleMode.mod_mult("cube_value_mult", CradleMode.modifiers()) - 1.0) * 100.0)
				var unit := Currencies.local_unit("ochre")
				if bonus > 0:
					cue["text"] = tr("Your tools came along. Burn bales at the scale for %d%% more %s.") % [bonus, unit]
				else:
					cue["text"] = tr("Your tools came along, Lumi. Burn bales at the scale for %s.") % unit
			else:
				cue["text"] = tr("Three hexes, Lumi. Let's see where those tracks go.")
		"shuttle":
			if GameState.flags.get("rocket_piece_repair", false):
				cue["text"] = tr("We found the coil! Build the rocket on Garden Row's pad.")
			else:
				cue["text"] = tr("Build our rocket on the marked pad at Garden Row.")
		"base_4", "base_5", "rocket_tier_3", "tier_1", "home_drive_5", "home_land_1":
			cue["text"] = tr(Objectives.goal_reason(d))
		_:
			if own != "":
				cue["text"] = own
			elif not d.has("_goal") and not d.has("_planet"):
				var lines := Objectives.step_lines(d)
				if not lines.is_empty():
					cue["text"] = Objectives.glyphs(tr(str(lines[0])))
	return cue


## Juno's own words for a step of the planet's route: "juno": {"<step id>": "..."} in
## data/planets/<id>/story.json. "" when there are none. "ways" there are plain directions: he gives them
## to a player who asks or is lost, never by himself (WREN has already spoken on that step).
static func _planet_line(d: Dictionary, key: String = "juno") -> String:
	if not d.has("_planet"):
		return ""
	var lines: Dictionary = PlanetFiles.read(str(d["_planet"]), "story.json").get(key, {})
	return Objectives.glyphs(TranslationServer.translate(str(lines[d["id"]]))) if lines.has(d.get("id", "")) else ""


## Every wake raises sale prices (Ochre's pump and mirrors say so themselves). Show a useful local action
## until the next bench and repair are covered. Flights are always free.
func _trade_tip(ob: Objectives, step_id: String, hp: HubPurpose, next: int, town: String) -> String:
	var here := hp.site
	if ob.target_hex < 0 or here <= 0 or not Pace.baler_unlocked():
		return ""
	if not PlanetSteps.guided(hp.planet) or not HubPlan.woken(here) or not HubPlan.is_main(hp.planet, next):
		return ""
	if hp.planet == "ochre":
		var stop := str(HubPlan.entry("ochre", next).get("id", ""))
		var from_site := str(HubPlan.entry("ochre", here).get("id", ""))
		if not ((from_site == "bench_cut" and stop == "mirror_field") or (from_site == "mirror_field" and stop == "truck_stop")):
			return ""
	var fleet := ob.world.get("fleet") as SphereFleet
	if not fleet or not fleet.crew or fleet.here_hub() < 0:
		return ""
	var yard := FarYard.of(ob.world)
	var scale := yard.depot(here) if yard else null
	if not is_instance_valid(scale) or not scale.is_visible_in_tree() or not scale.is_physics_processing() \
			or float(Hub.far_cfg().get("sell_growth", 1)) <= 1.0:
		return ""
	var bill := float(HubPlan.wake_cost(hp.planet).get("cubes", 0.0))
	if not FarYard.is_built(next, "bench"):
		bill += float(FarYard.cost(hp.planet, "bench").get("cubes", 0.0))
	var short := bill - GameState.get_currency("cubes").to_float()
	if short <= 0:
		return ""
	if fleet.crew_size("haul") > 0:
		return tr("Press bales. What our Haul Bug burns will help fund %s.") % town
	if not GameState.flags.get("glim_guide", {}).has("%s/%d" % [step_id, next]):
		var cost := _haul_cost(ob.world, hp, next, short)
		if not cost.is_empty():
			return tr("For %s, a Bot Bay and Haul Bug can burn our bales here.") % Currencies.cost_text(cost)
	return tr("Bales pay more! Clean the marked hex and burn bales at the scale to fund %s.") % town


func _flight_line(planet: String, site: int, town: String) -> String:
	# The flight step numbers are reused on every planet.
	if planet == "verdance":
		match str(HubPlan.entry(planet, site).get("id", "")):
			"signal_heights":
				return tr("Pick %s at the rocket. We need that star chart.") % town
			"fairground":
				return tr("Fly to %s. The Big Wheel has a fuel cell.") % town
			"stack_works":
				return tr("Fly to %s for the thrusters. Let's beat gravity!") % town
	return tr("Next stop, %s. Pick it at the rocket.") % town


func town_cue(ob: Objectives, d: Dictionary) -> Dictionary:
	var sites := OrbitSites.of(ob.world)
	if not sites or not sites.purpose:
		return {}
	var hp := sites.purpose
	var id := str(d["id"])
	if ob._other_base(d, sites):
		return {"id": id + "/back", "text": str(d.get("desc", ""))}
	if hp.site <= 0:
		return {}
	var job := hp.current_step(hp.site)
	if job.is_empty():
		return {}
	var action := str(job["do"])
	if action == "build" and hp.yard_coming(hp.site):
		return {}  # he sends nobody to a spot that is not there yet
	var line := hp.step_text(hp.site, job)
	var cue_id := "%s/%d/%s/%s" % [id, hp.site, action, str(job.get("id", job.get("need", 0)))]
	var town := str(HubPlan.entry(hp.planet, hp.site).get("id", "")) if hp.planet == "verdance" else ""
	var repairing := town == "gantry_works" and bool(GameState.flags.get("rocket_frame_bent", false))
	match action:
		"clean":
			if int(job["need"]) > 1:
				# A base with a line of its own says that first. A crew tip comes after it, under its own name: under
				# the shared one the tip used the line up, and it was never heard.
				var said: Dictionary = GameState.flags.get("glim_guide", {})
				var own := BaseLines.said(hp.planet, hp.site, "clear", "") != ""
				var heard := said.has(cue_id) or said.has("base_line/%d/clean" % hp.site)
				var tip_id := cue_id + "/crew" if own else cue_id
				var tips := not own or (heard and not said.has(tip_id))
				if tips and d.has("_visit") and PlanetSteps.guided(hp.planet) and _can_pair_crew(ob.world, hp):
					return {"id": tip_id, "hire_role": "haul", "text": tr("Add a Haul Bug here to carry the crew’s bales to the bin.")}
				if tips and (town in ["gantry_works", "signal_heights", "fairground"] or (hp.planet != "verdance" and PlanetSteps.guided(hp.planet))):
					var tip := _fleet_tip(ob.world, hp, town)
					# The recent hires can leave the wallet short. Give the
					# crew a chance to sell while the clean marker stays up.
					if not own and tip.get("saving", false) and int(job.get("have", 0)) + 1 < int(job["need"]):
						return {}
					if tip.has("text"):
						tip["id"] = tip_id
						return tip
				match town:
					"gantry_works":
						line = tr("Help the crew clear the yard for the crane.")
					"signal_heights":
						line = tr("Help the crew clear the streets below the mast.")
					"fairground":
						line = tr("Let's help the crew. I want to see that wheel turn!")
					"stack_works":
						line = tr("Six crews! Let's clear the last hexes for the thrusters.")
					"":
						# Other planets can ask for a cleanup before there is a Bot Bay.
						var have := int(job.get("have", 0))
						if PlanetSteps.guided(hp.planet) and have > 0 and have + 1 < int(job["need"]):
							if heard and not said.has("wheel_haul"):
								var cost := _haul_cost(ob.world, hp, hp.site)
								if not cost.is_empty():
									return {"id": "wheel_haul", "text": tr("For %s, a Bot Bay and Haul Bug can burn our bales here.") % Currencies.cost_text(cost)}
						line = BaseLines.said(hp.planet, hp.site, "clear", tr("Clear the hexes around the %s.") % HubPlan.landmark_name(hp.planet, hp.site))
					_:
						line = tr("The crew can help us clear the rest of this patch.")
						if town == "garden_row" and _can_improve_chest(hp):
							line = tr("Upgrade %s at the workbench while your crew cleans.") % tr(str(Economy.upgrade_defs["compartment_size"]["name"]))
			elif town == "garden_row":
				line = tr("I see Garden Row's Windpump! Clear one hex for our crew.")
			elif repairing:
				line = tr("I'm still with you, Lumi. Clear one hex for our repair crew.")
			else:
				line = tr("Let's clear a spot for our crew at %s.") % HubPlan.hub_name(hp.planet, hp.site)
		"robot":
			if PlanetSteps.guided(hp.planet) and int(job.get("need", 1)) == 1:
				return {"id": cue_id, "hire_role": "", "text": line}
		"outposts":
			if d.get("_outpost", {}).has("hex"):
				line = tr("Let's clear the marked hex so we can repair the outpost.")
			else:
				line = tr("This outpost needs repairs. Follow me!")
		"build":
			line = BaseLines.said(hp.planet, hp.site, "bin", tr("Nothing is set up here. Let's build the trash bin first.")) if str(job["id"]) == FarYard.BIN \
				else tr("I've marked a spot for the %s.") % FarYard.title(str(job["id"]))
		"wake":
			var growth := float(Hub.far_cfg().get("sell_growth", 1.0)) if town == "garden_row" else 1.0
			if repairing:
				line = tr("Wake the crane. Let's get those plates on our rocket.")
			elif growth > 1.0:
				# Preview the change from today's price, even on a return visit
				# with other trade routes already paying their share.
				var factor := String.num(growth, 2)
				line = tr("Wake the Windpump and every bale makes %s× as much!") % factor
			else:
				line = BaseLines.said(hp.planet, hp.site, "wake", tr("Time to wake the %s. Right this way!") % HubPlan.landmark_name(hp.planet, hp.site))
	var cue := {"id": cue_id, "text": line}
	# An early visit turns into the card's own step when the planet passes its next mark, and the cue gets a
	# new id. What he says about this one base still comes once.
	if BaseLines.owns(hp.planet, hp.site, line):
		cue["topic"] = "base_line/%d/%s" % [hp.site, action]
	return cue


## An optional yard only requires one worker. The Fabricator starts
## sending reinforcements after the wake, so a driver can earn a head start.
func _can_pair_crew(world: Node, hp: HubPurpose) -> bool:
	var fleet := world.get("fleet") as SphereFleet
	if not fleet or not fleet.crew or fleet.bay_orders().has(str(hp.site)) or not FarYard.is_built(hp.site, "bot_bay") or fleet.here_hub() < 0:
		return false
	if fleet.crew_size("clean") == 0 or fleet.crew_size("haul") > 0 or not fleet.can_build("haulbug"):
		return false
	var bill := HubPlan.wake_cost(hp.planet).duplicate()
	bill["parts"] = float(bill.get("parts", 0)) + fleet.build_parts("haulbug").to_float()
	bill["cubes"] = float(bill.get("cubes", 0)) + fleet.build_cost("haulbug").to_float()
	return GameState.can_afford_all(bill)


## Reserve the first far base's bench and repair in full. At a later, already awake
## yard, only offer the hire when reachable stock can repay it twice.
func _haul_cost(world: Node, hp: HubPurpose, goal: int, short := 0.0) -> Dictionary:
	if short <= 0.0 and int(HubPlan.entry(hp.planet, hp.site).get("order", 0)) != 2:
		return {}
	if FarYard.is_built(hp.site, "bot_bay"):
		return {}
	var yard := FarYard.of(world)
	var fleet := world.get("fleet") as SphereFleet
	if not yard or not yard.spot_point(hp.site, "bot_bay") is Vector3 or not fleet or not fleet.crew:
		return {}
	var hub := fleet.here_hub()
	if hub < 0 or fleet.crew_size("haul") > 0 or not fleet.can_build("haulbug"):
		return {}
	var price := FarYard.cost(hp.planet, "bot_bay").duplicate()
	price["cubes"] = float(price.get("cubes", 0)) + fleet.build_cost("haulbug").to_float()
	price["parts"] = float(price.get("parts", 0)) + fleet.build_parts("haulbug").to_float()
	var total := price.duplicate()
	var bench := {} if FarYard.is_built(goal, "bench") else FarYard.cost(hp.planet, "bench")
	var repair := HubPlan.wake_cost(hp.planet)
	if short > 0.0:
		# Leave the bench, all repair Parts and at least two hires' worth
		# of Glass. A small gap is quicker to close with a hand sale.
		if short <= float(price.cubes):
			return {}
		repair = {"parts": repair.get("parts", 0), "cubes": 2.0 * float(price.cubes)}
	for bill: Dictionary in [repair, bench]:
		for key: String in bill:
			total[key] = float(total.get(key, 0)) + float(bill[key])
	if not GameState.can_afford_all(total):
		return {}
	var minimum := 2.0 * float(price.cubes) if short > 0.0 else 0.0
	return price if _paying_load(world, fleet.crew, hub, yard.depot(hp.site), minimum) else {}


## Loose bales are still Lumi's until the first local driver adopts them.
## At Signal Heights the Scoopie can also have stock in the crew ledger.
func _paying_load(world: Node, crew: SphereCrew, hub: int, scale: Depot, minimum: float, include_crew := false) -> bool:
	var waiting := 0
	var stock := 0.0
	var factor := scale.sell_factor() if minimum > 0.0 and is_instance_valid(scale) else 0.0
	if include_crew:
		var trade := Hub.trade_mult()
		for record: Dictionary in crew.bales:
			if not str(record.get("claimed", "")).is_empty() or not crew.can_haul(hub, int(record.cell)):
				continue
			# Lumi or the scale can take a bale before the ledger syncs.
			if is_instance_valid(crew.bale_view) and record.has("id") and not crew.bale_view.still_owned(int(record.id)):
				continue
			waiting += 1
			stock += float(record.raw) * factor if record.has("raw") and scale else float(record.get("value", 0.0)) * trade
			if waiting >= 3 and stock >= minimum:
				return true
	var root := world.get("_cubes_root") as Node
	if not root or not is_instance_valid(crew.bale_view) or not is_instance_valid(crew.focus) or not crew.grid or not crew.surface:
		return false
	for child: Node in root.get_children():
		var bale := child as JunkCube
		if not bale or bale.carried or bale.claimed or bale.is_queued_for_deletion() or bale.get_meta("reserved", false):
			continue
		if bale.linear_velocity.length() > 0.25 or crew.focus.global_position.distance_to(bale.global_position) > SphereBales.NEAR_M:
			continue
		if not crew.bale_view.keep_for_haulers(bale, scale):
			continue
		if crew.can_haul(hub, crew.grid.cell_at(crew.surface.up_at(bale.global_position))):
			waiting += 1
			if minimum > 0.0:
				stock += bale.value.to_float() * factor
			if waiting >= 3 and stock >= minimum:
				return true
	return false


## Use the existing crew line only. Keep the whole Windpump price in reserve.
func _can_improve_chest(hp: HubPurpose) -> bool:
	const CHEST := "compartment_size"
	if GameState.level_of(CHEST) != 1 or not FarYard.is_built(hp.site, "bench"):
		return false
	if Economy.is_maxed(CHEST) or not Economy.is_unlocked(CHEST):
		return false
	var cost := HubPlan.wake_cost(hp.planet).duplicate()
	cost["cubes"] = float(cost.get("cubes", 0)) + Economy.upgrade_cost(CHEST).to_float()
	return GameState.can_afford_all(cost)


## Keep the crew cue and its save key. A shared upgrade is useful only once
## this yard can run on its own and the required repairs are fully funded.
func _fleet_tip(world: Node, hp: HubPurpose, town: String) -> Dictionary:
	const PICKUP := "bot_scoopie_scoop_rate"
	var fleet := world.get("fleet") as SphereFleet
	if not fleet or not FarYard.is_built(hp.site, "bot_bay") or fleet.here_hub() < 0:
		return {}
	if fleet.crew_size("clean") < 1:
		return {}
	var bill := HubPlan.wake_cost(hp.planet).duplicate()
	if fleet.crew_size("haul") < 1:
		# The builder cannot send a driver until the mast wakes. Keep its
		# Parts safe and only dip into its cubes for a load that repays us.
		if town not in ["signal_heights", ""] or fleet.bay_orders().has(str(hp.site)) or GameState.flags.get("glim_guide", {}).has("fleet/backlog"):
			return {}
		if not fleet.crew or not fleet.can_build("haulbug"):
			return {}
		var sites := OrbitSites.of(world)
		var hub := fleet.here_hub()
		if not sites or not sites.sm or hp.site >= sites.sm.sites.size() or int(sites.sm.sites[hp.site].get("cell", -1)) != hub:
			return {}
		var price := fleet.build_cost("haulbug").to_float()
		bill["parts"] = float(bill.get("parts", 0)) + fleet.build_parts("haulbug").to_float()
		bill["cubes"] = float(bill.get("cubes", 0)) + price
		if not GameState.can_afford_all(bill):
			if not GameState.can_afford_all({"parts": bill.parts}):
				return {"saving": true}
			var yard := FarYard.of(world)
			if not _paying_load(world, fleet.crew, hub, yard.depot(hp.site) if yard else null, price, true):
				return {"saving": true}
		return {"topic": "fleet/backlog", "hire_role": "haul", "text": tr("Add a Haul Bug here to carry the crew’s bales to the bin.")}
	if fleet.count("scoopie") < 2:
		return {}
	if town == "gantry_works" and int(HubPlan.peek(hp.site).get("outposts", 0)) == 0:
		var outposts := world.get("outposts") as Outposts
		if not outposts or outposts.hub_index != hp.site:
			return {}
		var repair := outposts.repair_cost()
		for key: String in repair:
			bill[key] = float(bill.get(key, 0)) + float(repair[key])
	var topic := "fleet/pickup"
	var name_ := tr("Pick-up speed")
	if GameState.level_of(PICKUP) == 0 and Economy.is_unlocked(PICKUP) and not Economy.is_maxed(PICKUP):
		bill["cubes"] = float(bill.get("cubes", 0)) + Economy.upgrade_cost(PICKUP).to_float()
	elif fleet.tier_of("scoopie") == 0:
		var next := fleet.tier_requirements("scoopie")
		if next.get("maxed", false):
			return {}
		bill["cubes"] = float(bill.get("cubes", 0)) + next.cost.to_float()
		bill["parts"] = float(bill.get("parts", 0)) + next.parts.to_float()
		topic = "fleet/scoopie_2"
		name_ = Economy.tier_name(1)
	else:
		return {}
	if GameState.flags.get("glim_guide", {}).has(topic):
		return {}
	if not GameState.can_afford_all(bill):
		return {"saving": true}
	return {"topic": topic, "text": tr("Try %s at the Bot Bay. It speeds up every Scoopie.") % name_}
