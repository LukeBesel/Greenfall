extends RefCounted
## F002. Verdance from the Bot Fabricator's purchase to the tenth base, one
## second at a time, to compare reserve rules for the line.
##
## Real: the BotFabricator (orders, payment, build seconds, cap of 98), the
## wallet, every price (Hub.far_cost, base levels, the Mk V drive, the arms),
## the gifts each base pays when it wakes, the flags the reserve reads.
## Modelled: income. A trace gives cubes and Parts a minute from the number of
## robots and bases (see PROFILES). The player buys the next story purchase the
## second the wallet holds its price, and nothing else. This is not a
## playthrough: it answers what each rule does under the same income.

const Line := preload("res://systems/fable/f002/reserve_line.gd")

const RULES: Array[String] = ["off", "existing", "story", "parts", "share"]
## cubes: a robot-minute of income at the first base, times far_hub.sell_growth per woken base.
## parts_hand: what Lumi finds a minute. parts_bot: what a robot adds a minute.
const PROFILES := {
	"scarce": {"cubes": 20.0, "parts_hand": 4.0, "parts_bot": 0.05},
	"lean": {"cubes": 20.0, "parts_hand": 6.0, "parts_bot": 0.15},
	"even": {"cubes": 20.0, "parts_hand": 8.0, "parts_bot": 0.4},
	"rich": {"cubes": 20.0, "parts_hand": 10.0, "parts_bot": 1.0},
}
const START_ROBOTS := 4
const START_WOKEN := 2  # Garden Row and Gantry Works: the line unlocks at the Gantry Crane
const HOURS := 40.0

var host: Node
var _keep: Dictionary = {}


func _init(parent: Node) -> void:
	host = parent


func hold_game() -> void:
	_keep = {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true),
		"profile": CradleMode.profile.duplicate(true), "cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float()}


func restore_game() -> void:
	GameState.flags = _keep.flags
	GameState.stats = _keep.stats
	CradleMode.profile = _keep.profile
	GameState.currencies["cubes"] = BigNum.from_float(_keep.cubes)
	GameState.currencies["parts"] = BigNum.from_float(_keep.parts)


## The story purchases after the line is bought, in the order the card asks for them.
static func story() -> Array:
	var sites := []
	for e: Dictionary in HubPlan.entries("verdance"):
		if int(e.get("order", 0)) > 1:
			sites.append(e)
	var out := []
	out.append({"id": "depot", "name": "Landing Yard level 3", "cost": (Hub._hub_cfg()["levels"][2] as Dictionary).cost})
	for n: int in range(START_WOKEN, sites.size()):
		var e: Dictionary = sites[n]
		out.append({"id": str(e.id), "name": str(e.name), "cost": Hub.far_cost(n), "gift": e.get("gift", {}), "wake": true})
		if str(e.id) == "stack_works":
			out.append({"id": "drive", "name": "Mk V Orbital drive", "cost": Homeward.drive_def(5).cost})
	return out


## One campaign. Returns the times and counts described in docs/fable/F002.md.
func run(rule: String, profile: Dictionary, options: Dictionary = {}) -> Dictionary:
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")
	GameState.flags["rocket_piece_plates"] = true
	GameState.flags.erase("rocket_piece_fuel")
	Homeward.state()["drive"] = 0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	var yard := Node.new()
	yard.set_script(_Yard)
	var hub := Hub.new()
	hub.level = 2
	yard.set("hub", hub)
	var fab := Line.new()
	fab.set_process(false)
	fab.planet_id = "verdance"
	fab.world = null
	fab.rule = rule
	fab.cap = BotFabricator.cap_for_cells(GlobeSpec.cells_for(int(GlobeSpec.of("verdance")["frequency"])))
	fab.only_types = ["scoopie", "haulbug"]
	var fleet := [START_ROBOTS]
	fab.count_fn = func() -> int: return fleet[0]
	fab.spawn_fn = func(_t: String, _tier: int) -> bool:
		fleet[0] += 1
		return true
	host.add_child(fab)
	fab.world = yard
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = rule == "off"
	st["protected"] = true
	st["mix"] = (BotFabricator.settings("verdance").default_mix as Dictionary).duplicate()
	var plan := story()
	var step := 0
	var woken := START_WOKEN
	var growth := float(Hub.far_cfg().get("sell_growth", 3.5))
	var arm_at: Array = []
	var bought: Array = []
	var starve := 0.0
	var worst_starve := 0.0
	var worst_starve_at := 0.0
	var starved_total := 0.0
	var min_over := {"cubes": INF, "parts": INF}
	var full_at := -1.0
	var limit := int(float(options.get("hours", HOURS)) * 3600.0)
	var arms: bool = options.get("arms", true)
	var built_by_hour := []
	var t := 0
	while t < limit and (step < plan.size() or fleet[0] < fab.cap):
		t += 1
		var cubes := float(profile.cubes) * float(fleet[0]) * pow(growth, float(woken - START_WOKEN)) / 60.0
		var parts := (float(profile.parts_hand) + float(profile.parts_bot) * float(fleet[0])) / 60.0
		GameState.add_all({"cubes": cubes, "parts": parts})
		fab.parts_in += parts
		fab.story_bill = plan[step].cost if step < plan.size() else {}
		# The player: the story purchase first, then an arm when the story is not waiting on it.
		if step < plan.size() and GameState.can_afford_all(plan[step].cost):
			var item: Dictionary = plan[step]
			GameState.spend_all(item.cost)
			GameState.add_all(item.get("gift", {}))
			match str(item.id):
				"depot":
					hub.level = 3
				"stack_works":
					GameState.flags["rocket_piece_fuel"] = true
				"drive":
					Homeward.state()["drive"] = 5
			if item.get("wake", false):
				woken += 1
			bought.append({"id": item.id, "name": item.name, "at": t})
			step += 1
			fab.parts_in = 0.0
			fab.parts_out = 0.0
			fab.story_bill = plan[step].cost if step < plan.size() else {}
		elif arms and step >= plan.size() and not fab.upgrade_cost().is_empty() and fab.upgrade():
			arm_at.append(t)
		var before := GameState.get_currency("parts").to_float()
		fab.tick(1.0)
		var spent := before - GameState.get_currency("parts").to_float()
		if spent > 0.0:
			fab.parts_out += spent
			var keep := BotFabricator.reserve_for(yard, "verdance")
			for id: String in min_over:
				min_over[id] = minf(min_over[id], GameState.get_currency(id).to_float() - float(keep.get(id, 0.0)))
		if fleet[0] >= fab.cap and full_at < 0.0:
			full_at = t
		# Starved: room for a robot, the line running, nothing on the table, and it cannot pay.
		if rule != "off" and fleet[0] < fab.cap and str(st.get("cur", "")) == "" and fab.status == "Waiting for cubes and parts.":
			starve += 1.0
			starved_total += 1.0
			if starve > worst_starve:
				worst_starve = starve
				worst_starve_at = t
		else:
			starve = 0.0
		if t % 3600 == 0:
			built_by_hour.append(fab.built_count())
	var result := {"rule": rule, "bought": bought, "story_done_s": bought[-1].at if step >= plan.size() else -1,
		"story_left": plan.size() - step, "stuck_on": plan[step].name if step < plan.size() else "",
		"built": fab.built_count(), "fleet": fleet[0], "full_at_s": full_at, "seconds": t,
		"worst_starve_s": worst_starve, "worst_starve_end_s": worst_starve_at, "starved_s": starved_total,
		"min_over_reserve": min_over, "built_by_hour": built_by_hour, "arms_at_s": arm_at}
	fab.free()
	hub.free()
	yard.free()
	return result


const _Yard := preload("res://tools/fable/f002/yard.gd")


## Every rule under one income profile, with each story purchase's delay against "off".
func compare(profile: Dictionary, rules: Array = RULES, options: Dictionary = {}) -> Dictionary:
	var out := {}
	for rule: String in rules:
		out[rule] = run(rule, profile, options)
	if out.has("off"):
		var base := {}
		for b: Dictionary in out.off.bought:
			base[b.id] = b.at
		for rule: String in out:
			var worst := 0.0
			var worst_id := ""
			for b: Dictionary in out[rule].bought:
				var late := float(b.at) - float(base.get(b.id, b.at))
				if late > worst:
					worst = late
					worst_id = b.name
			out[rule]["worst_delay_s"] = worst
			out[rule]["worst_delay_on"] = worst_id
	return out
