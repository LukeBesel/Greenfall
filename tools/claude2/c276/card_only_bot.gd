extends AutoplayBot
## [C278, copied from opus/O022-6762a034 @741b019 tools/opus/o022/novice_bot.gd] [O022] A card-only player: walks, scoops, bales and sells exactly like tools/autoplay.gd, but at
## the workbench buys only what the goal card names (its upgrade, bench tier, robot, base level,
## build, tower or Juno repair). Never research, optional upgrades, tiers or stations.


func _init(p_world: Node) -> void:
	super(p_world)


func _card() -> Dictionary:
	var ob: Objectives = world.get("objectives") as Objectives
	return ob.current() if ob else {}


## The bench trip is worth it only when the card's own item is affordable now.
func _shopping_list() -> Dictionary:
	var out: Dictionary = {"trip": false, "reserve": 0.0, "robot": ""}
	var c: Dictionary = _card()
	match str(c.get("type", "")):
		"upgrade":
			var k: String = str(c.get("key", ""))
			out["trip"] = Economy.upgrade_defs.has(k) and Economy.is_unlocked(k) and not Economy.is_maxed(k) \
				and GameState.can_afford("cubes", Economy.upgrade_cost(k))
		"bench":
			out["trip"] = BenchTiers.can_buy(world)
		"robot":
			var rid: String = str(c.get("key", "any"))
			if rid == "any":
				rid = "scoopie"
			var fl: Fleet = world.get("fleet")
			if fl != null and BenchTiers.tab_open("bots") and fl.can_build(rid):
				out["robot"] = rid
				out["trip"] = true
		"hub_level":
			var nxt: Dictionary = world.hub.level_def(world.hub.level + 1)
			out["trip"] = not nxt.is_empty() and Hub.can_pay(nxt.get("cost", {}))
		"build":
			var bid: String = str(c.get("key", ""))
			out["trip"] = HubBuilds.listed(world, bid) and str(HubBuilds.entry(world, bid)["reason"]) == ""
		"tower":
			out["trip"] = GameState.can_afford_all(SignalTower.next_cost())
		"flag":
			if str(c.get("key", "")) == "glim_repaired":
				out["trip"] = HubBuilds.listed(world, GlimDirector.BUILD_ID) and str(HubBuilds.entry(world, GlimDirector.BUILD_ID)["reason"]) == ""
	return out


func _shop(want: Dictionary) -> void:
	var c: Dictionary = _card()
	match str(c.get("type", "")):
		"upgrade":
			var k: String = str(c.get("key", ""))
			if Economy.upgrade_defs.has(k) and Economy.is_unlocked(k) and not Economy.is_maxed(k) and GameState.can_afford("cubes", Economy.upgrade_cost(k)):
				Economy.buy_upgrade(k, 1)
		"bench":
			if BenchTiers.can_buy(world) and BenchTiers.buy(world):
				_progress()
		"robot":
			var rid: String = str(want.get("robot", ""))
			var fl: Fleet = world.get("fleet")
			if rid != "" and fl != null and fl.can_build(rid):
				var at: Vector3 = world.upgrades.build_at.call() if world.upgrades.build_at.is_valid() else BENCH_STAND
				var bay: BotBay = BotBay.of(world)
				if bay and bay.visible:
					at = bay.build_point()
				fl.build(rid, at)
		"hub_level":
			world.hub.upgrade()
		"build":
			HubBuilds.build(world, str(c.get("key", "")))
		"tower":
			var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
			if tower and GameState.can_afford_all(SignalTower.next_cost()):
				GameState.spend_all(SignalTower.next_cost())
				tower.raise()
		"flag":
			if str(c.get("key", "")) == "glim_repaired" and HubBuilds.listed(world, GlimDirector.BUILD_ID):
				HubBuilds.build(world, GlimDirector.BUILD_ID)
	if str(c.get("key", "")) == "map_seen":
		GameState.flags["map_seen"] = true
