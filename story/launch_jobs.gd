extends RefCounted
## Optional work while Verdance's crews restore the route out. No extra goals,
## payments, timers or saved state: this reads the very same board as the bench.


static func spare(cost: Dictionary, purchase: Dictionary) -> bool:
	var needed := cost.duplicate()
	for key: String in purchase:
		needed[key] = float(needed.get(key, 0.0)) + float(purchase[key])
	return GameState.can_afford_all(needed)


static func board_job(board: Contracts, bench: bool, payout: String = "") -> Dictionary:
	if not board or not BenchTiers.tab_open("contracts") or not Contracts.unlocked():
		return {}
	var for_cubes := payout == "cubes"
	var active: Dictionary = {}
	var best := -1.0
	var needs_switch := false
	var cleanup := false
	var progress := ""
	var slots := Contracts.slots()
	for i: int in slots.size():
		var slot: Dictionary = slots[i]
		var kind := str(slot.get("state", ""))
		var task := Contracts.template(str(slot.get("tpl", "")))
		if kind not in ["done", "active"] or task.is_empty():
			continue
		if payout != "" and str(slot.get("pay", "cubes")) != payout:
			continue  # Only offer a claim that helps pay this bill.
		if kind == "done":
			if bench:
				var hint := TranslationServer.translate("Claim your cubes at the workbench. Open Requests.") if for_cubes \
					else TranslationServer.translate("Claim a reward at the workbench. Open Requests.")
				return {"why": hint, "cue": "claim", "requests": true, "claim_slot": i}
			continue
		if payout == "parts":
			continue  # Prefer a new block over starting a request for Parts.
		if not Contracts.junk_left(board.world):
			continue  # [O103] No junk left here: point to sales, not a request that cannot move.
		var total := int(slot.get("n", 0))
		if total <= 0:
			continue
		var count := int(Contracts.count_of(slot, board.live_value(slot)))
		var fraction := float(count) / float(total)
		# A Perfect order may be partway done when the player fits Auto
		# Bale. Prefer work that still has a cue with this setup. A finished
		# order, even between ejection and the board tick, always comes first.
		var hand: bool = slot.get("tpl") == "perfect_bales" and count < total and Pace.automatic_press()
		if hand and not bench:
			continue
		if not active.is_empty() and hand != needs_switch:
			if hand:
				continue
		elif fraction < best or (fraction == best and (cleanup or not task.get("cleanup", false))):
			continue
		needs_switch = hand
		best = fraction
		cleanup = task.get("cleanup", false)
		active = slot
		progress = "%d/%d" % [count, total]
	if active.is_empty():
		return {}
	if needs_switch:
		var hint := Contracts.press_tip("perfect_bales")
		var label := progress + "  ·  " + hint
		if for_cubes:
			label = TranslationServer.translate("Request for cubes") + "  ·  " + progress + "\n" + hint
		return {"why": label, "cue": "request", "bench": "auto_compactor"}
	if not for_cubes:
		return {"why": Contracts.text_of(active) + "  ·  " + progress, "cue": "request", "unstarted": best == 0.0}
	var why := "%s  ·  %s" % [TranslationServer.translate("Request for cubes"), progress]
	if best < 1.0:  # the last press can precede the next board tick
		var tip := Contracts.press_tip(str(active["tpl"])) if Pace.baler_unlocked() else ""
		why += "\n" + (Tutorial.glyphs(tip) if tip != "" else Contracts.text_of(active))
	return {"why": why, "cue": "request"}


static func can_build_board(world: Node) -> bool:
	return world and world.get("contracts") is Contracts and BenchTiers.tier() + 1 == BenchTiers.tier_for_tab("contracts") \
		and Contracts.unlocked() and BenchTiers.can_buy(world)


## An optional route from the first Research Desk project to hands-free
## pressing. Only point to a row that can be bought now. Every project
## and prerequisite is still paid for separately through the workbench.
static func press_help(cost: Dictionary, stage: String) -> Dictionary:
	if not BenchTiers.tab_open("research") or GameState.level_of(Pace.UP_BALER) < 1:
		return {}
	var automatic := GameState.level_of("auto_compactor") > 0
	if not automatic and not Economy.field_automation_open():
		return {}
	if not automatic:
		var req: Dictionary = Economy.upgrade_defs["auto_compactor"]["requires"]
		var target := int(req["compartment_size"])
		if GameState.level_of("compartment_size") < target:
			var price := {"cubes": Economy.upgrade_cost("compartment_size").to_float()}
			if Economy.is_unlocked("compartment_size") and spare(cost, price):
				return {"bench": "compartment_size", "upgrade_cost": price, "why": TranslationServer.translate("Upgrade Chest Size to level %d for Auto Bale.") % target}
			return {}
		if Research.has("auto_baler"):
			var price := {"cubes": Economy.upgrade_cost("auto_compactor").to_float()}
			if Economy.is_unlocked("auto_compactor") and spare(cost, price):
				return {"bench": "auto_compactor", "upgrade_cost": price, "why": Tutorial.glyphs(TranslationServer.translate("Fit Auto Bale at the workbench. Hold {scoop} to keep going."))}
			return {}
		# The first stage has time for the full chain. Finish a started
		# logistics project later, but don't start a fresh chain at 10%.
		if not Research.has("salvage_logic"):
			return {}
		if stage == "pct_17" or Research.status("field_notebook") in ["researched", "active", "queued"]:
			# The first project was the player's choice. Offer either missing branch.
			for project: String in ["scoop_beam", "wide_beam", "field_notebook", "conveyor", "auto_baler"]:
				if Research.status(project) in ["researched", "active", "queued"]:
					continue
				var price := {Research.CURRENCY: Research.cost(project).to_float()}
				if not Research.can_start(project) or not spare(cost, price):
					return {}
				var label := TranslationServer.translate(str(Research.def(project)["name"]))
				return {"research": project, "upgrade_cost": price, "cue": "auto", "why": TranslationServer.translate("Research %s at the workbench for Auto Bale.") % label}
	if stage == "pct_21" and Research.can_start("bigger_hopper"):
		var price := {Research.CURRENCY: Research.cost("bigger_hopper").to_float()}
		if spare(cost, price):
			return {"research": "bigger_hopper", "upgrade_cost": price, "cue": "capacity", "why": TranslationServer.translate("Research Bigger Chest for fewer presses.")}
	return {}


## An optional Models row. The cleanup marker stays on the ground, and
## opening the Bay quotes the same model and price for the whole crew.
static func _model_tip(fleet: SphereFleet, model: String, cost: Dictionary) -> Dictionary:
	var count := fleet.count(model)
	if count == 0:
		return {}
	var paid := fleet.tier_requirements(model)
	if not paid.get("ok", false) or not spare(cost, {"cubes": paid.cost.to_float(), "parts": paid.parts.to_float()}):
		return {}
	var tier := fleet.tier_of(model)
	var benefit: String
	if model == "scoopie":
		benefit = "%s x%s → x%s" % [TranslationServer.translate("Work speed"),
			Economy.robot_tiers[tier].mult, paid.next.mult]
	else:
		var speed := SphereRobotKinds.speed(model, tier)
		var after := SphereRobotKinds.speed(model, tier + 1)
		if after > speed:
			benefit = "%s %s → %s%s" % [TranslationServer.translate("Speed"),
				BenchLists._num(speed), BenchLists._num(after), TranslationServer.translate(" m/s")]
		else:
			var load_now := SphereRobotKinds.bale_limit(model, tier)
			var load_next := SphereRobotKinds.bale_limit(model, tier + 1)
			if load_next <= load_now:
				return {}
			benefit = "%s %d → %d" % [TranslationServer.translate("Bales carried"), load_now, load_next]
	# Three short lines in the survey card. The model applies to all yards,
	# not just the workers standing at this Bay.
	var name := TranslationServer.translate(str(Economy.robots[model].name))
	var scope := TranslationServer.translate_plural("%d robot", "%d robots", count) % count
	var why := "%s · %s %s\n%s · %s\n%s" % [TranslationServer.translate("Bot Bay"), name,
		Economy.tier_name(tier + 1), Homeward.planet_name(0), scope, benefit]
	return {"why": why, "bay": "tier_" + model,
		"upgrade_cost": {"cubes": paid.cost.to_float(), "parts": paid.parts.to_float()}}


## The first two models can already be Mk II when Stack Works wakes.
## The drive may only be paid off near the end of 6%. Leave Mk III
## cleaners available through 7% unless a request needs that slot.
static func _fleet_window(fleet: SphereFleet, id: String, cost: Dictionary, job: Dictionary) -> Dictionary:
	if PlanetCfg.current != "verdance":
		return {}
	var percent := floori(Homeward.hud_fraction() * 100.0)
	if id == "pct_17" and (percent in [6, 8] or (percent == 7 and job.is_empty())):
		var model := "scoopie" if percent < 8 else "haulbug"
		if fleet.tier_of(model) == 1:
			return _model_tip(fleet, model, cost)
	# Manual crews can improve their Mk III cleaners without using Parts.
	# Leave running builders room for an arm upgrade at this point.
	if id == "pct_21" and percent == 10 and job.is_empty() and fleet.tier_of("scoopie") == 2:
		const PICKUP := "bot_scoopie_scoop_rate"
		if GameState.level_of(PICKUP) != 1 or fleet.count("scoopie") == 0 or BotFabricator.built(fleet.world):
			return {}
		if Economy.is_maxed(PICKUP) or not Economy.is_unlocked(PICKUP):
			return {}
		var price := {"cubes": Economy.upgrade_cost(PICKUP).to_float()}
		if spare(cost, price):
			var label := TranslationServer.translate("Pick-up speed")
			return {"why": TranslationServer.translate("Try %s at the Bot Bay. It speeds up every Scoopie.") % label, "bay": PICKUP, "upgrade_cost": price}
	if id == "pct_21" and percent == 12 and fleet.tier_of("scoopie") == 2:
		return _model_tip(fleet, "scoopie", cost)
	return {}


## Two gaps between model offers. Quote the next arm only on a running
## line with room and money for another order after fitting the arm.
static func _arm_tip(world: Node, id: String, cost: Dictionary) -> Dictionary:
	var percent := floori(Homeward.hud_fraction() * 100.0)
	# Keep Arm II available across the 10% survey handoff. A fast crew
	# can earn the survey while Lumi is on the way back to the Bay.
	var rank := 0
	if (id == "pct_17" and percent == 9) or (id == "pct_21" and percent == 10):
		rank = 1
	elif id == "pct_21" and percent == 11:
		rank = 2
	if rank == 0 or PlanetCfg.current != "verdance":
		return {}
	var fab := BotFabricator.of(world)
	if not fab or fab.planet_id != "verdance" or fab.level() != rank or fab.paused():
		return {}
	var st := BotFabricator.state("verdance")
	if not st.built or float(st.t) >= 1.0 or fab.fleet_size() + int(st.cur != "") >= fab.cap_now():
		return {}
	var upcoming := fab.upcoming(1)
	var arm := fab.upgrade_cost()
	if upcoming.is_empty() or arm.is_empty():
		return {}
	# Check both purchases, but quote only the arm on the survey card.
	var bill := arm.duplicate()
	var order := BotFabricator.robot_cost(upcoming[0], fab.planet_id)
	for key: String in order:
		bill[key] = float(bill.get(key, 0.0)) + float(order[key])
	if not spare(cost, bill):
		return {}
	var seconds := TranslationServer.translate("%ds")
	var why := TranslationServer.translate("Add an arm at the Bot Bay. %s → %s per robot.") % [
		seconds % roundi(fab.build_seconds()), seconds % roundi(fab.build_seconds(rank + 1))]
	return {"why": why, "bay": "fabricator_upgrade", "upgrade_cost": arm}


static func funded(world: Node, id: String, cost: Dictionary, bench: bool, bay: bool, fleet: SphereFleet) -> Dictionary:
	var board := world.get("contracts") as Contracts if world else null
	var job := board_job(board, bench)
	# A completed request is ready to collect. Auto-accepted requests
	# refill forever, so let an earned press kit surface between claims.
	if job.get("requests", false):
		return job
	# Keep the last two percent free of new purchase suggestions. The
	# player can still finish existing requests all the way to the launch.
	if id == "pct_25":
		return job
	var help := press_help(cost, id) if bench and (job.is_empty() or Research.has("auto_baler")) else {}
	if help.get("bench") == "auto_compactor":
		return help
	var at_bay := bay and fleet != null and fleet.here_hub() >= 0
	if at_bay and (job.is_empty() or job.get("unstarted", false)):
		var tip := _arm_tip(world, id, cost)
		if tip.is_empty():
			tip = _fleet_window(fleet, id, cost, job)
		if not tip.is_empty():
			return tip
	if not job.is_empty():
		return job
	if not help.is_empty():
		return help
	if bench and can_build_board(world):
		var price := BenchTiers.next_cost()
		if spare(cost, price):
			return {"upgrade_cost": price, "why": TranslationServer.translate("Build the Request Board at the workbench for more jobs."), "bench": "bench_tier"}
	if not at_bay:
		return {}
	# A shared upgrade has value across all six bases. Offer one tier per
	# stage and show only upgrades that leave the entire launch bill intact.
	var target := 1 if id == "pct_17" else 2
	# A single sale can unlock both Mk II drivers and Mk III cleaners.
	# Catch up the lower tier first so the driver offer isn't skipped.
	for tier: int in target:
		for model: String in ["scoopie", "haulbug"]:
			if fleet.tier_of(model) != tier:
				continue
			var tip := _model_tip(fleet, model, cost)
			if not tip.is_empty():
				return tip
	return {}
