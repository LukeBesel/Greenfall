class_name BenchLists
extends RefCounted
## [ui6] Row data for the workbench's list + detail tabs (ui/list_detail.gd), one provider per
## tab, all read from the systems that own the numbers (Economy upgrades, Hub, HubBuilds, Glim,
## RocketTiers, Research). [v1guide] Rows keep a fixed order (owner 2026-11-08): every open row in
## its place, plus at most two "? ?" locked rows per category.

const LOCKED_SHOWN: int = 2
## Builds without a picture of their own (ui/item_picture.gd): a drawn one from the goal card.
const STEP_ICON: Dictionary = {"trash_bin": "bin", "shack": "house", "shuttle": "rocket", "camera_bot": "bot", "glim": "lantern"}
## Juno's rows; the others keep the star.
const GLIM_ICON: Dictionary = {"light": "lantern", "glow": "lantern", "scan": "hex", "auto": "hex"}

## How many levels one press buys: 1, 10, or 0 for as many as the player can pay for. The strip
## under the row's numbers sets it (ui/bench_amount.gd); each visit to a bench starts at 1.
static var amount: int = 1

# l10n:begin
const UPGRADE_CATS: Array = [["lumi", "Lumi"], ["base", "Base"], ["machines", "Machines"], ["glim", "Juno"], ["rocket", "Rocket"]]
# l10n:end

static func _tr(s: String) -> String:
	return TranslationServer.translate(s)


static func _num(v: float) -> String:
	if absf(v - round(v)) < 0.005:
		return str(int(round(v)))
	return "%.2f" % v


static func _state(cost: Dictionary) -> String:
	return "ready" if GameState.can_afford_all(cost) else "short"


static func _price_text(cost: Dictionary) -> String:
	return Currencies.cost_text(cost)


# --- Upgrades -----------------------------------------------------------------------------

## The levels one press buys now: never more than the player can pay for, and at least one, so a
## row that is still too dear quotes its next level.
static func buy_count(id: String) -> int:
	if amount == 1:
		return 1
	var can := maxi(1, Economy.max_affordable(id))
	return can if amount <= 0 else mini(amount, can)


## The bin retires when the press is fitted. Several locks can also
## bite the same large piece before the scoop moves on.
static func upgrade_description(id: String, shown_value: float) -> String:
	if id == "compartment_size" and not Pace.dump_allowed():
		return _tr("Hold more trash and stop less often to press bales.")
	if id == Pace.UP_SCOOP_SIZE:
		return _tr("Up to %d grabs per scoop, even on one big piece.") % roundi(shown_value)
	return _tr(str(Economy.upgrade_defs[id].get("desc", "")))


static func _upgrade_item(id: String, cat: String, pilot: Patch = null) -> Dictionary:
	var d: Dictionary = Economy.upgrade_defs[id]
	var lv: int = GameState.level_of(id)
	var mx: int = Economy.upgrade_max(id)
	var unit: String = _tr(str(d.get("unit", "")))
	var n: int = buy_count(id)
	var cost: Dictionary = {"cubes": Economy.cost_for_n(id, n).to_float()}
	# The local yard can gate the next purchase. Fully fitted equipment
	# still works on arrival, even at a level-one bench.
	var maxed: bool = Economy.is_maxed(id)
	var fitted: bool = d.get("travels", false) and maxed
	var locked: bool = not fitted and not Economy.is_unlocked(id)
	var now: float = Economy.stat_with_upgrade_level(id, lv)
	var nxt: float = Economy.stat_with_upgrade_level(id, lv + n)
	var it: Dictionary = {"id": id, "cat": cat, "icon": str(d.get("icon", "cube")), "icon_set": "ui", "name": _tr(str(d.get("name", id))),
		"desc": upgrade_description(id, now if maxed else nxt), "lv": lv, "max": mx, "count": n, "price": cost, "_cost": cost.get("cubes", 0.0),
		"state": "locked" if locked else ("done" if maxed else _state(cost)),
		"table": [[_tr("Level"), "%d / %d" % [lv, mx] if mx > 0 else str(lv)], [_tr("Now"), "%s%s" % [_num(now), unit]],
			[_tr("Next"), "%s%s" % [_num(nxt), unit]], [_tr("Cost"), _price_text(cost)]],
		"requires": Economy.lock_reason(id) if locked else "",
		"action": _tr("Buy level %d") % (lv + 1) if n == 1 else _tr("Buy %d levels") % n,
		"act": func() -> bool: return Economy.buy_upgrade(id, n) > 0}
	if n > 1 and not maxed:
		it.table[0][1] = "%d → %d" % [lv, lv + n] + (" / %d" % mx if mx > 0 else "")
	# Show the same load on both sides. The hotbar already counts
	# scrap in flight, including overfill and fractional capacity bonuses.
	if id == "compartment_size" and pilot:
		var load_now := pilot.compartment.reserved_fill()
		# Fractional limits may round a nearly full load differently at the
		# next level. In that case keep the precise capacity comparison.
		if Hotbar.chest_units(load_now, now) == Hotbar.chest_units(load_now, nxt):
			it.table[1][1] = Hotbar.chest_text(load_now, now)
			it.table[2][1] = Hotbar.chest_text(load_now, nxt)
	if id == "compartment_size":  # "0 / 12 -> 0 / 17" is a load; the detail says what the chest holds
		it["gain"] = [_tr("Holds %s") % roundi(now), _tr("Holds %s") % roundi(nxt)]
	if mx == 1:  # one purchase, not a ladder
		it["action"] = _tr("Buy")
	if id in ["auto_compactor", "auto_collect", "baler", "hover_jets"]:
		it["table"][1][1] = _tr("On") if lv > 0 else _tr("Off")
		it["table"][2][1] = _tr("On")
	if d.has("chart_levels"):
		it["picture"] = ""  # Show the equipment's own icon.
		if locked and lv > 0:
			it["name"] = _tr("%s Lv %d") % [it["name"], lv]
	if maxed and it["state"] == "done":  # nothing left to sell: no next level, no price
		if fitted or str(d.get("robot", "")) == "":  # a robot's table is filled in by BenchBots._quote_fleet
			it["table"] = it["table"].slice(0, 2)
		it["action"] = ""
		it["price"] = {}
		it["reason"] = _tr("Fully upgraded.")
	if fitted:
		if id == "auto_collect":
			var collecting := Pace.auto_collect()
			it["table"][1][1] = _tr("On") if collecting else _tr("Off")
			it["state"] = "ready"
			it["tag"] = it["table"][1][1]
			it["action"] = _tr("Collect by hand") if collecting else _tr("Turn Auto Collect on")
			it["setting"] = true
			it["purchase_sound"] = false
			it["act"] = Pace.set_auto_collect.bind(not collecting)
		if id == "auto_compactor":
			var automatic := Pace.automatic_press()
			it["table"][1][1] = _tr("On") if automatic else _tr("Off")
			it["state"] = "ready"
			it["tag"] = it["table"][1][1]
			it["action"] = _tr("Press by hand") if automatic else _tr("Turn Auto Bale on")
			it["desc"] = _tr("Press by hand for Perfect bonuses. Switch back here for automatic bales.")
			it["setting"] = true
			it["purchase_sound"] = false
			# The row may be redrawn while an input is still buffered.
			it["act"] = Pace.set_automatic_press.bind(not automatic)
	elif it["state"] == "done":
		# The last level is in: no next one to quote or to buy.
		it["action"] = ""
		it["price"] = {}
		if cat != "fleet":  # the Bot Bay fills in its own values (BenchBots._quote_fleet)
			it["table"] = it["table"].slice(0, 2)
	return it


## [v1guide] Owner (2026-11-08 #27): every upgrade keeps its own place in the list. Rows stay in
## the bench order (data/workbench.json "upgrade_order", then the data order) whatever they cost or
## whether you can pay; the first LOCKED_SHOWN locked ones show as "? ?" teasers in their place.
static func _trim(rows: Array) -> Array:
	var out: Array = []
	var locked: int = 0
	for r: Dictionary in rows:
		if str(r["state"]) == "locked" and int(r.get("lv", 0)) == 0:
			locked += 1
			if locked > LOCKED_SHOWN:
				continue
		out.append(r)
	return out


## [v1guide] The fixed display order of the Lumi / machine upgrades.
static func bench_order() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in BenchTiers.cfg().get("upgrade_order", []):
		if Economy.upgrade_defs.has(str(id)) and not (str(id) in out):
			out.append(str(id))
	for id: String in Economy.upgrade_order:
		if not (id in out):
			out.append(id)
	for i in range(out.size() - 1, -1, -1):
		if Economy.upgrade_defs[out[i]].get("retired", false):
			out.remove_at(i)
	return out


static func upgrades(world: Node) -> Array:
	var out: Array = []
	var lumi: Array = []
	var machines: Array = []
	var pilot := world.get("patch") as Patch if world else null
	for id: String in bench_order():  # [v1guide] fixed order
		if Economy.upgrade_hidden(id):
			continue
		var tab: String = str(Economy.upgrade_defs[id].get("tab", "patch"))
		if tab == "patch":
			if Economy.upgrade_defs[id].has("chart_levels") and Economy.available_levels(id) == 0:
				continue
			lumi.append(_upgrade_item(id, "lumi", pilot))
		elif tab == "hub":
			var rs: String = str(Economy.upgrade_defs[id].get("requires_station", ""))
			if rs == "" or Stations.built_in_state(rs):
				machines.append(_upgrade_item(id, "machines"))
	out.append_array(_trim(lumi))
	out.append_array(_base(world))
	out.append_array(_trim(machines))
	out.append_array(_machine_controls(world))
	out.append_array(_glim())
	out.append_array(_rocket(world))
	_first_hire_budget(world, out)
	return out


## The Bay supplies the first hire's money, but it can be spent freely.
## Show the trade-off only when this purchase would put the job out of reach.
static func _first_hire_budget(world: Node, rows: Array) -> void:
	if not world or GameState.stats.get("robots_built", 0) > 0:
		return
	var ob := world.get("objectives") as Objectives
	var job := ob.current() if ob else {}
	if job.get("id") not in ["bench2", "robot"]:
		return
	var bill := ob.step_price(job)
	if bill.is_empty() or not GameState.can_afford_all(bill):
		return
	for item: Dictionary in rows:
		# The Bay row is the bill itself while the job is to build it.
		if item.state != "ready" or item.get("id") == "bot_bay":
			continue
		# Both halves of the bill: a Parts-only build can strand the hire too.
		var gaps: Array[String] = []
		for cid: String in ["cubes", "parts"]:
			var short := Currencies.missing(cid, float(bill.get(cid, 0)) + float(item.price.get(cid, 0)))
			if short > 0.0:
				gaps.append(L10nFmt.amount(cid, short))
		if not gaps.is_empty():
			var note := _tr("After buying, you’ll need %s more for the Bot Bay.") if job.id == "bench2" else _tr("After buying, you’ll need %s more for Scoopie.")
			item["desc"] += "\n" + note % ", ".join(gaps)


## The base in one list: what can be built at this base level, the next base level with what it
## opens, then a look at the first things that level opens. Things further off stay out.
static func _base(world: Node) -> Array:
	var now: Array = []
	var ahead: Array = []
	var hub: Hub = world.get("hub") as Hub if world else null
	var level: int = hub.level if hub else int(GameState.world.get("hub_level", 1))
	for e: Dictionary in HubBuilds.available(world):
		var id: String = str(e["id"])
		if not HubBuilds.level_locked(world, id):
			now.append(_build_item(world, e))
		elif HubBuilds.next_level(id) == level + 1:
			ahead.append(_build_item(world, e))
	var bench: Dictionary = _bench_tier(world)  # the workbench's own next tier leads its group
	if not bench.is_empty():
		if str(bench["state"]) != "locked":
			now.push_front(bench)
		elif BenchTiers.base_level(BenchTiers.tier() + 1) <= level + 1:
			ahead.push_front(bench)
	var out: Array = _trim(now)
	if hub:
		var nxt: Dictionary = hub.level_def(hub.level + 1)
		if not nxt.is_empty():
			var cost: Dictionary = nxt.get("cost", {})
			# A Haul Bug can sell robot bales directly. Only weighed bales
			# get the scale bonus. Every crew gains the extra slots.
			var next_scale := float(nxt.get("bonus", {}).get("sell_mult", 0.0))
			var table: Array = [[_tr("Level"), "%d / %d" % [hub.level, (hub.data.get("levels", []) as Array).size()]],
				[_tr("Now"), _tr("Scale +%d%%") % roundi(hub.sell_mult() * 100.0)],
				[_tr("Next"), _tr("Scale +%d%%") % roundi(next_scale * 100.0)]]
			var cap := Fleet.crew_cap_at(hub.level)
			var next_cap := Fleet.crew_cap_at(hub.level + 1)
			if next_cap > cap:
				table.append([_tr("Robots per crew"), "%d → %d" % [cap, next_cap]])
			var opens := HubBuilds.opens(world, hub.level + 1)
			if not opens.is_empty():
				table.append([_tr("Opens"), ", ".join(opens)])
			var plans := HubBuilds.opens_research(hub.level + 1)
			if not plans.is_empty():
				table.append([_tr("Research"), ", ".join(plans)])
			table.append([_tr("Cost"), _price_text(cost)])
			# [v9b] The card says "Rebuild the base to level 2"; the row said only "Workshop". Both now.
			out.append({"id": "hub_level", "cat": "base", "icon": "house", "icon_set": "step", "name": "%s  ·  %s" % [TranslationServer.translate("Base level %d") % (hub.level + 1), _tr(str(nxt.get("name", "")))],
				"desc": _tr(str(nxt.get("desc", ""))), "lv": hub.level, "max": (hub.data.get("levels", []) as Array).size(),
				"price": cost, "state": _state(cost), "table": table, "requires": "",
				"gain": [_tr("Bales make +%d%%") % roundi(hub.sell_mult() * 100.0), _tr("Bales make +%d%%") % roundi(next_scale * 100.0)],
				"action": TranslationServer.translate("Build base level %d") % (hub.level + 1), "act": func() -> bool: return hub.upgrade()})
	out.append_array(_trim(ahead))
	out.append_array(LateWorks.rows(world))
	return out


## [v1guide] The next workbench tier (ui/bench_tiers.gd): it opens the next tab(s).
static func _bench_tier(world: Node) -> Dictionary:
	var nd: Dictionary = BenchTiers.next_def()
	if nd.is_empty() or str(nd.get("build", "")) != "":  # [v10pace] the Bot Bay is a build of its own, not a bench upgrade
		return {}
	var cost: Dictionary = nd.get("cost", {})
	var why: String = BenchTiers.block_reason(world)
	var t: int = BenchTiers.tier()
	var tabs: Array[String] = []
	for tab: Variant in nd.get("tabs", []):
		for td: Dictionary in UpgradesScreen.TABS:
			if str(td["id"]) == str(tab):
				tabs.append(_tr(str(td["name"])))
	return {"id": "bench_tier", "cat": "base", "icon": "box", "icon_set": "ui", "name": _tr(str(nd.get("name", ""))),
		"desc": _tr(str(nd.get("desc", ""))), "lv": t, "max": BenchTiers.max_tier(), "price": cost,
		"state": "locked" if why != "" else _state(cost),
		"table": [[_tr("Level"), "%d / %d" % [t, BenchTiers.max_tier()]], [_tr("Opens"), ", ".join(tabs)], [_tr("Cost"), _price_text(cost)]],
		"requires": why, "action": _tr("Upgrade the workbench"),
		"act": func() -> bool: return BenchTiers.buy(world)}


static func _glim() -> Array:
	var out: Array = []
	if not Glim.is_found():
		return out
	var rows: Array = []
	for t: Dictionary in Glim.tracks():
		var id: String = str(t.get("id", ""))
		var lv: int = Glim.tier(id)
		var mx: int = Glim.max_tier(id)
		if lv >= mx:
			continue
		var why: String = Glim.block_reason(id)
		var cost: Dictionary = Glim.next_cost(id)
		rows.append({"id": "glim_" + id, "cat": "glim", "icon": str(GLIM_ICON.get(id, "star")), "icon_set": "step" if GLIM_ICON.has(id) else "hud", "name": _tr(str(t.get("name", id))), "desc": _tr(str(t.get("desc", ""))),
			"lv": lv, "max": mx, "price": cost, "_cost": float(cost.get("cubes", 0.0)),
			"state": "locked" if why != "" else _state(cost),
			"table": [[_tr("Level"), "%d / %d" % [lv, mx]], [_tr("Cost"), _price_text(cost)]],
			"requires": GlimBench.reason_text(id) if why != "" else "", "action": _tr("Buy level %d") % (lv + 1),
			"act": func() -> bool: return Glim.buy(id)})
	return _trim(rows)


static func _rocket(world: Node) -> Array:
	var out: Array = []
	if not UpgradesScreen.tab_visible("rockets", world):
		return out
	var nd: Dictionary = RocketTiers.next_def()
	var top: int = RocketsPanel.offer_limit()
	if not nd.is_empty() and int(nd["tier"]) <= top:
		var cost: Dictionary = nd.get("cost", {})
		var why: String = RocketTiers.lock_reason()
		var short: bool = not GameState.can_afford_all(cost)
		out.append({"id": "rocket_tier", "cat": "rocket", "icon": "rocket", "icon_set": "step", "name": _tr(str(nd.get("name", ""))), "desc": _tr(str(nd.get("desc", ""))),
			"lv": RocketTiers.tier(), "max": top, "price": cost,
			"state": "short" if short else ("ready" if why == "" else "locked"),
			"table": [[_tr("Level"), "%d / %d" % [RocketTiers.tier(), top]], [_tr("Cost"), _price_text(cost)]],
			"requires": why, "reason": why, "action": _tr("Upgrade the rocket"),
			"act": func() -> bool:
				var ok: bool = RocketsPanel.buy_offer(int(nd["tier"]))
				if ok and world and world.has_method("refresh_rocket"):
					world.refresh_rocket()
				return ok})
	out.append({"id": "launch_pad", "cat": "rocket", "icon": "rocket", "icon_set": "step", "name": _tr("Launch pad"), "desc": "",
		"state": "busy", "tag": _tr("FLY"), "table": [], "requires": "", "action": "",
		"custom": func(w: Node) -> Control:
			var rp := RocketsPanel.new()
			rp.world = w
			return rp})
	return out


static func upgrades_counter() -> String:
	var have: int = 0
	var total: int = 0
	# [ui7] Only what's open to you now (unlocked, machine standing): not every level in the game.
	for id: String in bench_order():
		var d: Dictionary = Economy.upgrade_defs[id]
		if not (str(d.get("tab", "patch")) in ["patch", "hub"]):
			continue
		if GameState.level_of(id) == 0 and not Economy.is_unlocked(id):
			continue
		var rs: String = str(d.get("requires_station", ""))
		if rs != "" and not Stations.built_in_state(rs):
			continue
		have += GameState.level_of(id)
		total += maxi(Economy.available_levels(id), GameState.level_of(id))
	return _tr("BOUGHT  %d / %d") % [have, total]


# --- Base builds --------------------------------------------------------------------------

## The Bay shows the same example as the workbench before the machine is built.
static func fabricator_quote(world: Node, price: Dictionary, show_balance: bool, pid: String = "verdance") -> Dictionary:
	var table := []
	var warning := ""
	var ready_note := ""
	# Only the table is charged at checkout. Show an example job
	# and its separate reserve before the player commits to it.
	var config := BotFabricator.settings(pid)
	var example := BotFabricator.next_type(config.default_mix, {}, BotFabricator.types())
	var reserve := BotFabricator.reserve_for(world, pid)
	if example != "":
		var model := _tr(str(Economy.robots[example].name))
		var label := model + " · " + _tr("%ds") % roundi(config.build_s)
		var worker := BotFabricator.robot_cost(example, pid)
		table.append([label, Currencies.cost_text(worker, 1.0, true), worker, "cost"])
		if show_balance:
			var gaps := PackedStringArray()
			for key: String in worker:
				var total := float(price.get(key, 0)) + float(worker[key]) + float(reserve.get(key, 0))
				var gap := Currencies.missing(key, total)
				if gap > 0:
					gaps.append(L10nFmt.amount(key, gap, false, "", true))
			if not gaps.is_empty():
				warning = _tr("For %s, save %s more after purchase.") % [model, ", ".join(gaps)]
			else:
				ready_note = _tr("Enough for this, %s and your reserve.") % model
	var caption := _tr("Drive reserve") if BotFabricator.saving_for_drive(pid) else _tr("Keep in reserve")
	table.append([caption, Currencies.cost_text(reserve, 1.0, true), reserve, "cost"])
	return {"rows": table, "warning": warning, "ready": ready_note}


## One row for a build or a further tier of one (HubBuilds.entry).
static func _build_item(world: Node, e: Dictionary) -> Dictionary:
	var id: String = str(e["id"])
	var cost: Dictionary = e.get("cost", {})
	var reason: String = str(e.get("reason", ""))
	var short: bool = reason != "" and HubBuilds.not_enough(reason)
	var tiered: bool = str(e["kind"]) == "tiered"
	var table: Array = [[_tr("Cost"), _price_text(cost)]]
	if tiered and str(e.get("tier", "")) != "":
		table.push_front([_tr("Level"), str(e["tier"])])
	var out: Dictionary = {"id": "hb_" + id if tiered else id, "cat": "base", "icon": "star" if tiered else "hex",
		"name": _tr(str(e.get("name", id))), "desc": _tr(str(e.get("desc", ""))), "price": cost,
		"state": "ready" if reason == "" else ("short" if short else "locked"), "table": table,
		"requires": "" if reason == "" or short else reason, "action": _tr("Upgrade") if tiered else _tr("Build"),
		"act": func() -> bool: return HubBuilds.build(world, id)}
	if STEP_ICON.has(id):
		out["icon"] = STEP_ICON[id]
		out["icon_set"] = "step"
	elif ItemPicture.texture(id) != null:  # the thing itself, small
		out["icon"] = id
		out["icon_set"] = "picture"
	elif not tiered:
		out["icon_set"] = "ui"
	if id == "bot_fabricator" and BotFabricator.local_orders(BotFabricator.planet_of(world)):
		var quote := fabricator_quote(world, cost, reason == "", BotFabricator.planet_of(world))
		table.append_array(quote.rows)
		if quote.warning != "":
			out["spend_warning"] = quote.warning
		elif quote.ready != "":
			out["ready_note"] = quote.ready
	if e.has("grants") and not e["grants"].is_empty():
		table.append([_tr("Reward"), L10nFmt.rewards(e["grants"]), e["grants"]])
	return out


## Machines that stand keep their few controls (route, move, the telescope view).
static func _machine_controls(world: Node) -> Array:
	var out: Array = []
	var st: Stations = Stations.of(world) if world else null
	if st and (st.conveyor != null or st.baler != null or st.recycler != null):
		out.append({"id": "stations_ctl", "cat": "machines", "icon": "auto", "icon_set": "ui", "name": _tr("Bale stations"), "desc": "",
			"state": "busy", "tag": _tr("Controls"), "table": [], "action": "", "custom": func(_w: Node) -> Control:
				var sp := StationsPanel.new()
				sp.compact = true
				return sp})
	var t: Telescope = Telescope.of(world) if world else null
	if t and t.built():
		out.append({"id": "telescope_ctl", "cat": "machines", "icon": "star", "name": _tr("Telescope"), "desc": "",
			"state": "done", "table": [], "action": "", "custom": func(_w: Node) -> Control: return TelescopePanel.new()})
	return out


# --- Research -----------------------------------------------------------------------------

static func research_cats() -> Array:
	var out: Array = []
	for b: Dictionary in Research.branches():
		out.append([str(b["id"]), str(b["name"])])
	return out


## The projects the lists show: the known tree without studies that change nothing in the game
## (data/research.json "study_only"). One that a save has finished or paid for stays.
static func studies() -> Array[String]:
	return Research.shown_ids().filter(func(id: String) -> bool:
		return not bool(Research.def(id).get("study_only", false)) or Research.has(id) or Research.is_active(id) or Research.is_queued(id))


## Known and listed projects, for the counters.
static func study_counts() -> Vector2i:
	var listed := studies()
	return Vector2i(listed.filter(func(id: String) -> bool: return Research.has(id)).size(), listed.size())


static func research() -> Array:
	var out: Array = []
	for id: String in studies():  # [end] without the nodes a closed planet's tech locks for good
		var d: Dictionary = Research.def(id)
		var st: String = Research.status(id)
		var cost: Dictionary = {"cubes": Research.cost(id).to_float()}
		var fx: String = "  ·  ".join(Research.effect_lines(id))
		var table: Array = [[_tr("Effect"), fx], [_tr("Time"), Research.time_text(Research.duration(id))], [_tr("Cost"), _price_text(cost)]]
		var it: Dictionary = {"id": id, "cat": str(d.get("branch", "")), "icon": str(d.get("icon", "")), "icon_set": "research",
			"name": _tr(str(d.get("name", id))), "desc": _tr(str(d.get("desc", ""))), "price": cost, "table": table, "requires": "", "action": ""}
		match st:
			"researched":
				it["state"] = "done"
			"active", "queued":
				# The lab already took payment. Keep cancellation actionable
				# without showing a purchase prompt or playing a purchase sound.
				it["state"] = "ready"
				it["setting"] = true
				it["_busy_tag"] = true
				if st == "active":
					it["tag"] = Research.time_text(Research.remaining())
					it["table"] = [[_tr("Effect"), fx], [_tr("Left"), it["tag"]]]
				else:
					it["tag"] = _tr("Queued #%d") % (Research.queue_position(id) + 1)
				var plan := Research.cancellation_plan(id)
				var names: Array[String] = []
				for project: String in plan.ids:
					names.append(_tr(str(Research.def(project).get("name", project))))
				var refund := {Research.CURRENCY: plan.refund}
				var amount := Currencies.cost_text(refund, 1.0, true)
				# Keep the refund and its scope ahead of the effect and duration
				# on short screens. The project name is already in the header.
				it["desc"] = ""
				if names.size() > 1:
					it.table.push_front([_tr("Cancel"), ", ".join(names)])
				it.table.push_front([_tr("Refund"), amount, refund])
				it["refund_tip"] = TipPanel.text(it.tag, ", ".join(names), _tr("Refund") + "  " + amount)
				it["action"] = _tr("Cancel (refund)")
				it["price"] = {}
				it["act"] = func() -> bool: return Research.cancel(id)
			"locked":
				it["state"] = "locked"
				var names: Array[String] = []
				for r: String in Research.requires(id):
					if not Research.has(r) and not Research.is_active(r) and not Research.is_queued(r):
						names.append(_tr(str(Research.def(r).get("name", r))))
				it["requires"] = ", ".join(names) if not names.is_empty() else Research.reason(id)
				it["requires_research"] = not names.is_empty()
				# A project and a planet tool can both be missing. Keep both
				# requirements once the player has visited the source world.
				var tech := str(d.get("requires_tech", ""))
				if not names.is_empty() and tech != "" and not Homeward.has_tech(tech):
					var source := Homeward.planet_index(str(Homeward.tech_def(tech).get("planet", "")))
					if source > 0 and Homeward.world_of(source) >= 0:
						it["requires"] += "  ·  " + Research.reason(id)
			_:
				var why: String = Research.lock_reason(id)
				it["state"] = "ready" if Research.can_start(id) else ("short" if not GameState.can_afford("cubes", Research.cost(id)) else "locked")
				# Named while the price is still short too: nobody saves up for a project the base can't start.
				it["requires"] = why
				it["reason"] = why
				it["action"] = _tr("Research") if Research.active().is_empty() else _tr("Queue")
				it["act"] = func() -> bool: return Research.start(id)
		out.append(it)
	# Per branch: what's on now and next, the done ones, and at most two locked rows.
	var trimmed: Array = []
	for b: Array in research_cats():
		var rows: Array = out.filter(func(r: Dictionary) -> bool: return str(r["cat"]) == str(b[0]))
		var open: Array = rows.filter(func(r: Dictionary) -> bool: return str(r["state"]) in ["ready", "short"])
		var done: Array = rows.filter(func(r: Dictionary) -> bool: return str(r["state"]) == "done")
		var locked: Array = rows.filter(func(r: Dictionary) -> bool: return str(r["state"]) == "locked")
		trimmed.append_array(open)
		trimmed.append_array(locked.slice(0, LOCKED_SHOWN))
		trimmed.append_array(done)
	return trimmed


static func research_counter() -> String:
	var a: Dictionary = Research.active()
	var projects := study_counts()
	var line: String = _tr("PROJECTS KNOWN  %d / %d") % [projects.x, projects.y]
	if not a.is_empty():
		line = _tr("%s  ·  %s left") % [_tr(str(Research.def(Research.active_id()).get("name", ""))), Research.time_text(Research.remaining())] + "     " + line
	return line
