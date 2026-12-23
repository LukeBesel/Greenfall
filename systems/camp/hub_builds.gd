class_name HubBuilds
extends RefCounted
## Every structure in the yard is a build of the home base (owner: "Only the workbench, which you
## have to repair to start, and the garbage bin. Everything else is a build in the Hub."), and each
## base level opens some of them (owner: "the build options shouldnt they just be part of base
## upgrades?"). The workbench shows them under Upgrades, Base (BenchLists._base), around the next
## base level. Each entry routes to the system that owns the thing:
##   once-builds (drop off the list when built): lean-to, generator, yard lamps, compost press,
##     CD player, robot nursery (systems/camp/yard_builds.gd), the bale stations
##     (automation/stations.gd), the telescope (automation/telescope.gd), the museum
##     (systems/museum.gd, only at its site);
##   tiered (only the next tier is shown): the trash bin (automation/trash_bin.gd) and the signal
##     tower (story/signal_tower.gd, only at the start base).
## An entry is only listed once its story condition holds (no spoilers). One that only waits for a
## base level is listed with that as its reason. What stands stays, whatever the level. Building one
## shows it in the world at once with MachineReveal.
##
## Entry: {id, kind ("one_time" | "tiered"), name, desc, cost, reason ("" = can build now),
##   tier ("" for a building, else "Trash bin, level 3 of 5" style)}.
## The list, its order, each id's kind and base level come from data/builds.json. A tiered id with
## first_build_one_time (the signal tower) counts as a building until its first tier stands.

const PATH: String = "res://data/builds.json"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in cfg().get("builds", []):
		out.append(str(b["id"]))
	return out


static func def(id: String) -> Dictionary:
	for b: Dictionary in cfg().get("builds", []):
		if str(b["id"]) == id:
			return b
	return {}


## Whether the next purchase of `id` is a building ("one_time") or a further tier ("tiered").
static func kind_now(id: String) -> String:
	var d: Dictionary = def(id)
	if str(d.get("kind", "one_time")) == "tiered" and bool(d.get("first_build_one_time", false)) and _count(id) == 0:
		return "one_time"
	return str(d.get("kind", "one_time"))


## How many of a counted/tiered thing stand here (tower tier, scrubbers).
static func _count(id: String) -> int:
	match id:
		"signal_tower":
			return SignalTower.tier()
		"air_scrubber":
			return int(GameState.world.get("hub_scrubbers", 0))
	return 0


## The base level that opens `id` (`tier`: which tier of a tiered build, the first is 1).
static func base_level(id: String, tier: int = 1) -> int:
	var d: Dictionary = def(id)
	if bool(d.get("research", false)):  # opened by its research project
		return maxi(1, int(Research.def(id).get("min_base_level", 1)))
	var steps: Array = d.get("base_levels", [])
	if not steps.is_empty():
		return int(steps[clampi(tier, 1, steps.size()) - 1])
	return int(d.get("base_level", 1))


## The base level the next purchase of `id` needs.
static func next_level(id: String) -> int:
	return base_level(id, (TrashBin.level() if id == "trash_bin" else _count(id)) + 1)


## True while `id` only waits for a higher base level. A researched machine, the telescope after its
## research and Blink after enough play time don't wait.
static func level_locked(world: Node, id: String) -> bool:
	if bool(def(id).get("research", false)) or _hub_level(world) >= next_level(id):
		return false
	match id:
		"telescope":
			var rid: String = Telescope.research_id()
			return not (Research.exists(rid) and Research.has(rid))
		"camera_bot":
			return not YardBuilds.unlocked(id, _hub_level(world))
	return true


## The level a far base must have before its marked spot `id` can be used (planet/sites/far_yard.gd).
static func far_level(id: String) -> int:
	return int((cfg().get("far", {}) as Dictionary).get(id, 1))


## What base level `level` opens here, as names for the player: builds and tiers that don't stand
## yet and the workbench's own tiers. Things behind the story stay out (no spoilers).
static func opens(world: Node, level: int) -> Array[String]:
	var out: Array[String] = []
	for t: int in range(BenchTiers.tier() + 1, BenchTiers.max_tier() + 1):
		if BenchTiers.base_level(t) == level:
			out.append(BenchTiers.short_name(t))
	for id: String in ids():
		if bool(def(id).get("research", false)) or not listed(world, id):
			continue
		match id:
			"trash_bin":
				for t: int in range(TrashBin.level() + 1, TrashBin.max_level() + 1):
					if base_level(id, t) == level:
						out.append(TranslationServer.translate(TrashBin.name_of(t)))
			"signal_tower":
				var tiers: Array = SignalTower.cfg().get("tiers", [])
				for t: int in range(SignalTower.tier() + 1, SignalTower.max_tier() + 1):
					if base_level(id, t) == level:
						out.append(TranslationServer.translate(str((tiers[t - 1] as Dictionary).get("name", ""))))
			_:
				if base_level(id) == level and (_count(id) == 0):
					out.append(TranslationServer.translate(str(entry(world, id)["name"])))
	return out


## The machines whose research base level `level` opens, as names for the player.
static func opens_research(level: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids():
		if bool(def(id).get("research", false)) and base_level(id) == level and Research.exists(id) and not Research.has(id):
			out.append(TranslationServer.translate(str(Research.def(id).get("name", id))))
	return out


static func _hub_level(world: Node) -> int:
	var hub: Hub = world.get("hub") as Hub if world else null
	return hub.level if hub else int(GameState.world.get("hub_level", 1))


## Whether a block reason only means "can't afford it yet" (the button shows the cost then).
static func not_enough(reason: String) -> bool:
	return reason in [TranslationServer.translate("Not enough materials."), TranslationServer.translate("Not enough %s or parts.") % Currencies.local_unit(),
		TranslationServer.translate("Not enough %s, parts or seeds") % Currencies.local_unit()]  # [planets-money] the planet's money


## True once a one-time build stands (tiered builds never count as done while a tier is left).
static func is_built(world: Node, id: String) -> bool:
	match id:
		"trash_bin":
			return TrashBin.next_def().is_empty()
		"signal_tower":
			return SignalTower.tier() >= SignalTower.max_tier()
		"air_scrubber":
			var hub: Hub = world.get("hub") as Hub if world else null
			return hub != null and hub.scrubbers >= int(hub.scrubber_def().get("max", 6))
		"conveyor", "auto_baler", "recycler":
			return Stations.built_in_state(id)
		"telescope":
			var t: Telescope = Telescope.of(world) if world else null
			return t != null and t.built()
		"museum":
			return Museum.built()
		"bot_fabricator":  # [orbC] per planet (robots/fabricator/bot_fabricator.gd)
			return BotFabricator.built(world)
		"shuttle":  # [v10pace] built once; a rocket that already flies counts
			return Hub.rocket_built()
	return YardBuilds.built(id)


## Whether `id` is offered at this base (its story condition holds and it isn't done). It may still
## wait for a base level: level_locked() and the entry's reason say so.
static func listed(world: Node, id: String) -> bool:
	if is_built(world, id):
		return false
	if id in Homeward.hidden_builds():  # [v7play] nothing to do with the next planet closed (data/homeward.json closed.hide_builds)
		return false
	if bool(YardBuilds.def(id).get("far_pad", false)) and FarYard.rocket_base(PlanetCfg.current_or("verdance")) > 0:
		return false  # [journey] built on a far base's pad (FarYard ROCKET), not from this workbench
	match id:
		"trash_bin":  # its first level is built on the marked spot in the yard
			return Camp.bin_ok()
		"composter":  # [v13goals] no seeds to press: the compost press is only for the planting game
			if AutoGrow.on():
				return false
		"signal_tower":
			return world != null and world.get_node_or_null("SignalTower") != null
		"air_scrubber":
			var hub: Hub = world.get("hub") as Hub if world else null
			return hub != null
		"conveyor", "auto_baler", "recycler":
			return Stations.of(world) != null and Research.exists(id) and Research.has(id) if world else false
		"telescope":
			var t: Telescope = Telescope.of(world) if world else null
			return t != null
		"museum":
			return world != null and Museum.site_here(world) and Museum.unlocked()
		"bot_fabricator":  # Gantry Works or the later campaign unlock
			return BotFabricator.unlocked(world)
	return YardBuilds.listed(id, _hub_level(world))


## False at a far base for what has a marked spot of its own there (the Locker, the Sled Post): bought
## from this list it would go up in the start yard. The Bot Bay stays on the list: buying the start
## yard's is also the workbench's second tier (BenchTiers), which no far base's Bay brings.
static func sold_here(world: Node, id: String) -> bool:
	return id == "bot_bay" or not FarYard.SPOTS.has(id) or not FarYard.at_far_base(world)


static func entry(world: Node, id: String) -> Dictionary:
	var e: Dictionary = {"id": id, "kind": kind_now(id), "name": id, "desc": "", "cost": {}, "reason": "", "tier": ""}
	var hl: int = _hub_level(world)
	match id:
		"trash_bin":
			var nd: Dictionary = TrashBin.next_def()
			e["name"] = str(nd.get("name", "Trash Bin"))
			e["desc"] = str(nd.get("desc", ""))
			e["cost"] = TrashBin.next_cost()
			e["reason"] = TrashBin.block_reason(hl)
			e["tier"] = TranslationServer.translate("Trash bin, level %d of %d") % [TrashBin.level() + 1, TrashBin.max_level()]
		"signal_tower":
			var tiers: Array = SignalTower.cfg().get("tiers", [])
			var td: Dictionary = tiers[SignalTower.tier()] if SignalTower.tier() < tiers.size() else {}
			e["name"] = str(td.get("name", "Signal Tower"))
			e["desc"] = TranslationServer.translate("WREN reaches you through the signal tower. Each level makes him clearer.")
			e["cost"] = SignalTower.next_cost()
			e["reason"] = "" if Hub.can_pay(e["cost"]) else TranslationServer.translate("Not enough materials.")
			if SignalTower.tier() > 0:
				e["tier"] = TranslationServer.translate("Tier %d of %d") % [SignalTower.tier() + 1, SignalTower.max_tier()]
		"air_scrubber":
			var hub: Hub = world.get("hub") as Hub if world else null
			if hub:
				var sd: Dictionary = hub.scrubber_def()
				e["name"] = str(sd.get("name", "Air Scrubber"))
				e["desc"] = str(sd.get("desc", ""))
				e["cost"] = hub.scrubber_cost()
				e["reason"] = "" if Hub.can_pay(e["cost"]) else TranslationServer.translate("Not enough materials.")
				e["tier"] = TranslationServer.translate("%d of %d built") % [hub.scrubbers, int(sd.get("max", 6))]
		"conveyor", "auto_baler", "recycler":
			var st: Stations = Stations.of(world) if world else null
			if st:
				e["name"] = str(st.def(id).get("name", id))
				e["desc"] = str(st.def(id).get("desc", ""))
				e["cost"] = st.def(id).get("cost", {})
				e["reason"] = st.block_reason(id)
		"telescope":
			var t: Telescope = Telescope.of(world) if world else null
			if t:
				e["name"] = str(t.data.get("name", "Telescope"))
				e["desc"] = str(t.data.get("desc", ""))
				e["cost"] = Telescope.cost()
				e["reason"] = t.block_reason()
		"museum":
			e["name"] = TranslationServer.translate("Museum")
			e["desc"] = TranslationServer.translate("A hall with a plinth for everything Lumi found, for whoever comes next.") if Museum.whole() \
				else TranslationServer.translate("A hall for everything Lumi found on this planet, for whoever comes next.")
			e["cost"] = Museum.cost()
			e["reason"] = Museum.blocker()
		"bot_bay":  # [v10pace] the Bot Bay: price and conditions of data/workbench.json tiers[1]
			var bd: Dictionary = BenchTiers.def(2)
			e["name"] = str(bd.get("name", "Bot Bay"))
			e["desc"] = str(bd.get("desc", ""))
			e["cost"] = bd.get("cost", {})
			e["grants"] = bd.get("grants", {})
			e["reason"] = BenchTiers.block_reason(world)
			if str(e["reason"]) == "" and not GameState.can_afford_all(e["cost"]):
				e["reason"] = TranslationServer.translate("Not enough materials.")
		"bot_fabricator":  # [orbC]
			e["name"] = str(BotFabricator.cfg().get("name", "Bot Fabricator"))
			e["desc"] = str(BotFabricator.settings(BotFabricator.planet_of(world)).get("desc", ""))
			e["cost"] = BotFabricator.cost(BotFabricator.planet_of(world))
			e["reason"] = BotFabricator.block_reason(world)
		_:
			var d: Dictionary = YardBuilds.def(id)
			e["name"] = str(d.get("name", id))
			e["desc"] = str(d.get("desc", ""))
			e["cost"] = d.get("cost", {})
			e["reason"] = YardBuilds.block_reason(id, hl)
	if level_locked(world, id) and id != "telescope":  # the telescope's own reason names its research too
		e["reason"] = TranslationServer.translate("Requires base level %d.") % next_level(id)
	return e


## What this base offers, in order. kind "one_time" = buildings, "tiered" = further tiers, "" = both.
static func available(world: Node, kind: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in ids():
		if listed(world, id) and sold_here(world, id) and (kind == "" or kind_now(id) == kind):
			out.append(entry(world, id))
	return out


## Names of the one-time builds already standing here (the collapsed "Built" line).
static func built_names(world: Node) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids():
		if str(def(id).get("kind", "one_time")) != "one_time":
			continue
		if id == "museum" and not (world != null and Museum.site_here(world)):
			continue
		if is_built(world, id):
			out.append(str(entry(world, id)["name"]))
	return out


## Builds (or raises a tier of) `id`. Pays, puts it in the world and reveals it.
static func build(world: Node, id: String) -> bool:
	if not listed(world, id) or not sold_here(world, id):
		return false
	var e: Dictionary = entry(world, id)
	if str(e["reason"]) != "":
		return false
	var nm: String = TranslationServer.translate(str(e["name"]))
	match id:
		"trash_bin":
			if not TrashBin.upgrade(_hub_level(world)):
				return false
			var dp: Node3D = world.get("depot") as Node3D if world else null
			MachineReveal.reveal(world, nm, dp.global_position + Vector3(0, 0, -2.7) if dp else Vector3.ZERO)
		"signal_tower":
			var tw: Node3D = world.get_node_or_null("SignalTower") as Node3D
			if tw == null or not Hub.pay(e["cost"]):
				return false
			tw.call("raise")
			MachineReveal.reveal(world, nm, tw.global_position, false)
		"air_scrubber":
			var hub: Hub = world.get("hub") as Hub
			if hub == null or not hub.build_scrubber():
				return false
			MachineReveal.reveal(world, nm, _newest_child(hub, hub.global_position), false)
		"conveyor", "auto_baler", "recycler":
			var st: Stations = Stations.of(world)
			if st == null or not st.build(id):
				return false
		"telescope":
			var t: Telescope = Telescope.of(world)
			if t == null or not t.build():
				return false
			MachineReveal.reveal(world, nm, t.door_point(), false)
		"museum":
			var m := Museum.attach(world)
			if m == null or not m.build_from_hub():
				return false
			MachineReveal.reveal(world, nm, m.global_position, false)
		"bot_fabricator":  # [orbC]
			if not BotFabricator.build(world):
				return false
			var table := BotFabricator.of(world).model
			if is_instance_valid(table):
				MachineReveal.reveal(world, nm, table.global_position, false)
		"bot_bay":  # [v10pace] BenchTiers pays, grants the robot kit and tells the yard (YardBuilds.events.built)
			if BenchTiers.tier() != 1 or not BenchTiers.buy(world):
				return false
		_:
			if not YardBuilds.build(id, _hub_level(world)):
				return false  # Camp shows it and reveals it (YardBuilds.events.built)
	GameState.inc_stat("hub_builds")
	return true


static func _newest_child(n: Node, fallback: Vector3) -> Vector3:
	for i: int in range(n.get_child_count() - 1, -1, -1):
		var c: Node3D = n.get_child(i) as Node3D
		if c:
			return c.global_position
	return fallback
