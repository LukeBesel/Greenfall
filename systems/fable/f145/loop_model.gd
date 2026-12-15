extends RefCounted
## F145 prototype. The closed loop around a queued incinerator:
##
##   Scoopies press bales -> bales wait in the field -> Haul Bugs carry a fork at a time ->
##   the F141 queue accepts or refuses -> each burn pays the wallet -> an automatic buyer
##   spends the wallet on more Scoopies, more Haul Bugs or the next incinerator level ->
##   more bales, more carrying, faster burning and a better price.
##
## Real numbers: a Scoopie's bale (CrewRate.units_value of a full Mk I hopper), the Haul Bug
## fork (SphereRobotKinds.bale_limit), robot prices (BotFabricator.robot_cost), incinerator
## prices, value_mult and feed_interval (TrashBin, data/trash_bin.json), Hub.trade_mult().
## Measured elsewhere on the real crew code and used as inputs: a Scoopie presses 2.0 bales a
## minute and a Mk I Haul Bug's round trip at 26 m is about 53 s (docs/fable/F014.md).
##
## Assumed, because the game has no such thing: the queue itself, its number of places, and
## how long one burn takes. `burn_scale` x TrashBin.feed_interval() is the burn time, so an
## incinerator upgrade also raises capacity: scale 1 is the feed speed of today (0.3 s at
## level 1), scale 30 is a 9 s burn at level 1 and 2.7 s at level 5.
##
## Parts are counted (`parts_spent`) but never block a purchase here; cubes do.
## Mass is counted in bales, exactly: pressed = field + forks + queue + paid.

const Queue := preload("res://systems/fable/f141/intake_queue.gd")
const Stream := preload("res://tools/fable/f141/intake_stream.gd")
const BotFabricator := preload("res://robots/fabricator/bot_fabricator.gd")
const TICK_MS := 100
const PRESS_MS := 30000   # 2.0 bales a minute per Scoopie (F014)
const TRIP_MS := 53000    # Mk I Haul Bug round trip at 26 m (F014)
const PATIENCE_MS := 20000  # a Haul Bug leaves with a part load after this long at the field


static func config(o: Dictionary = {}) -> Dictionary:
	var c := {"seed": 1, "minutes": 30, "scoopies": 1, "haulers": 1, "bin_level": 1, "capacity": 8, "burn_scale": 1.0,
		"policy": "none", "cap": 9, "pricing": "accept", "start_cubes": 0.0,
		"burst_at_min": -1, "burst_bales": 0, "outage_at_min": -1, "outage_s": 0, "hold_headway": false}
	c.merge(o, true)
	return c


static func burn_ms_for(scale: float) -> int:
	return maxi(TICK_MS, int(round(TrashBin.feed_interval() * 1000.0 * scale / TICK_MS)) * TICK_MS)


## Bales a minute the incinerator can burn at the current level.
static func capacity_per_min(scale: float) -> float:
	return 60000.0 / burn_ms_for(scale)


static func run(o: Dictionary = {}) -> Dictionary:
	var c := config(o)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	TrashBin.set_level(int(c["bin_level"]))
	var scale: float = float(c["burn_scale"])
	var q := Queue.new()
	q.capacity = int(c["capacity"])
	q.burn_ms = burn_ms_for(scale)
	var fork: int = SphereRobotKinds.bale_limit("haulbug", 0)
	var bale: Dictionary = Stream.crew_bale(0)
	var scoop_cost: Dictionary = BotFabricator.robot_cost("scoopie")
	var haul_cost: Dictionary = BotFabricator.robot_cost("haulbug")
	var total_ms: int = int(c["minutes"]) * 60000
	var scoopies: Array = []  # next press ms
	for i: int in int(c["scoopies"]):
		scoopies.append(rng.randi_range(0, PRESS_MS / TICK_MS) * TICK_MS)
	var haulers: Array = []   # {state: "field"|"out"|"mouth"|"back", until, load, since, n}
	for i: int in int(c["haulers"]):
		haulers.append({"state": "back", "until": (i * TRIP_MS / maxi(int(c["haulers"]), 1) / TICK_MS) * TICK_MS, "load": 0, "since": 0, "n": 0})
	var field: int = 0
	# Counters live in a dictionary: a GDScript lambda copies plain local numbers.
	var st := {"wallet": float(c["start_cubes"]), "min_paid": 0, "min_cubes": 0.0}
	var out := {"pressed": 0, "paid_n": 0, "earned": 0.0, "spent": 0.0, "parts_spent": 0.0, "buys": [], "per_min": [], "stand_ms": [],
		"stand_by_min": [], "field_by_min": [], "refusals": 0, "bales_made": 0}
	var min_stand: int = 0
	var bale_n: int = 0
	var last_leave_ms: int = -1000000
	var busy_ms: int = 0       # ms the chamber burned in the last minute (utilisation)
	var util: float = 0.0
	var line_seen: int = 0     # ticks in the last minute with a Haul Bug kept waiting at the mouth
	var blocked: float = 0.0
	var pay := func(e: Dictionary) -> void:
		var cubes: float = float(e["quote"]) if str(c["pricing"]) == "accept" else float(e["value"]) * TrashBin.value_mult() * Hub.trade_mult()
		st["wallet"] += cubes
		out["earned"] += cubes
		out["paid_n"] += 1
		st["min_paid"] += 1
		st["min_cubes"] += cubes
	var t: int = 0
	while t < total_ms:
		# Bursts and outages.
		if int(c["burst_at_min"]) >= 0 and t == int(c["burst_at_min"]) * 60000:
			field += int(c["burst_bales"])
			out["pressed"] += int(c["burst_bales"])
		if int(c["outage_at_min"]) >= 0:
			var o0: int = int(c["outage_at_min"]) * 60000
			q.powered = not (t >= o0 and t < o0 + int(c["outage_s"]) * 1000)
		# Scoopies press.
		for i: int in scoopies.size():
			if t >= int(scoopies[i]):
				scoopies[i] = int(scoopies[i]) + PRESS_MS
				field += 1
				out["pressed"] += 1
		# Haul Bugs.
		var mouth: Array = []
		for h: Dictionary in haulers:
			match str(h["state"]):
				"back":
					if t >= int(h["until"]):
						h["state"] = "field"
						h["since"] = t
				"field":
					var take: int = mini(fork, field)
					var may_go: bool = not bool(c["hold_headway"]) or t - last_leave_ms >= TRIP_MS / haulers.size()
					if may_go and take > 0 and (take >= fork or t - int(h["since"]) >= PATIENCE_MS):
						field -= take
						h["load"] = take
						h["state"] = "out"
						h["until"] = t + TRIP_MS / 2
						last_leave_ms = t
				"out":
					if t >= int(h["until"]):
						h["state"] = "mouth"
						h["since"] = t
		for h: Dictionary in haulers:
			if str(h["state"]) == "mouth":
				mouth.append(h)
		mouth.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["since"]) < int(b["since"]))
		var waiting_at_mouth := false
		for h: Dictionary in mouth:
			while int(h["load"]) > 0 and q.offer({"id": "b%07d" % bale_n, "grams": int(bale["grams"]), "value": float(bale["value"]), "source": Queue.AUTO}, TrashBin.value_mult() * Hub.trade_mult()):
				h["load"] = int(h["load"]) - 1
				bale_n += 1
			if int(h["load"]) > 0:
				out["refusals"] += 1
				waiting_at_mouth = true
				break  # the next in line waits behind it
			out["stand_ms"].append(t - int(h["since"]))
			min_stand = maxi(min_stand, t - int(h["since"]))
			h["state"] = "back"
			h["until"] = t + TRIP_MS / 2
		line_seen += 1 if waiting_at_mouth else 0
		busy_ms += TICK_MS if not q.burning.is_empty() or not q.waiting.is_empty() else 0
		q.step(TICK_MS, pay)
		t += TICK_MS
		if t % 60000 == 0:
			out["per_min"].append([st["min_paid"], st["min_cubes"]])
			out["stand_by_min"].append(min_stand)
			out["field_by_min"].append(field)
			util = busy_ms / 60000.0
			blocked = line_seen * TICK_MS / 60000.0
			st["min_paid"] = 0
			st["min_cubes"] = 0.0
			min_stand = 0
			busy_ms = 0
			line_seen = 0
		# The automatic buyer, once a second.
		if t % 1000 == 0 and str(c["policy"]) != "none":
			var bin_cost: Dictionary = TrashBin.next_cost()
			var options: Dictionary = {}
			if scoopies.size() < int(c["cap"]):
				options["scoopie"] = scoop_cost
			if haulers.size() < int(c["cap"]):
				options["haulbug"] = haul_cost
			if not bin_cost.is_empty():
				options["bin"] = bin_cost
			var want: String = ""
			match str(c["policy"]):
				"greedy":  # whatever is cheapest
					for k: String in options:
						if want == "" or float(options[k].get("cubes", 0)) < float(options[want].get("cubes", 0)):
							want = k
				"scoopies_first":
					want = "scoopie" if options.has("scoopie") else ("haulbug" if options.has("haulbug") else ("bin" if options.has("bin") else ""))
				"bin_only":
					want = "bin" if options.has("bin") else ""
				"balanced":
					# Buy for the stage that is the bottleneck now: carrying, then burning, then
					# pressing. When the incinerator is the limit, save for it and buy no robots.
					var bin_limits: bool = util > 0.8 or blocked > 0.1
					if options.has("haulbug") and field > fork * haulers.size() and not bin_limits:
						want = "haulbug"
					elif bin_limits:
						want = "bin" if options.has("bin") else ""
					elif options.has("scoopie"):
						want = "scoopie"
					elif options.has("bin"):
						want = "bin"
				"planned":
					# Feed forward from the known rates instead of a measured, late signal:
					# add a Scoopie only while the crew presses less than the incinerator burns
					# (so at most one Scoopie too many), and a Haul Bug before it when the
					# carrying would fall short.
					var supply: float = scoopies.size() * 60000.0 / PRESS_MS
					var one_more: float = supply + 60000.0 / PRESS_MS
					var carry: float = haulers.size() * fork * 60000.0 / TRIP_MS
					if supply < capacity_per_min(scale) and options.has("scoopie"):
						want = "scoopie" if carry >= one_more or not options.has("haulbug") else "haulbug"
					elif carry < supply and options.has("haulbug"):
						want = "haulbug"
					elif options.has("bin"):
						want = "bin"
			if want != "" and float(st["wallet"]) >= float(options[want].get("cubes", 0)):
				st["wallet"] -= float(options[want].get("cubes", 0))
				out["spent"] += float(options[want].get("cubes", 0))
				out["parts_spent"] += float(options[want].get("parts", 0))
				out["buys"].append([t / 1000, want])
				match want:
					"scoopie":
						scoopies.append(t + PRESS_MS)
					"haulbug":
						haulers.append({"state": "field", "until": 0, "load": 0, "since": t, "n": 0})
					"bin":
						TrashBin.set_level(TrashBin.level() + 1)
						q.burn_ms = burn_ms_for(scale)
	var on_forks: int = 0
	for h: Dictionary in haulers:
		on_forks += int(h["load"])
	out["field"] = field
	out["on_forks"] = on_forks
	out["in_queue"] = q.occupancy()
	out["faults"] = q.faults()
	out["wallet"] = st["wallet"]
	out["scoopies"] = scoopies.size()
	out["haulers"] = haulers.size()
	out["bin_level"] = TrashBin.level()
	out["fork"] = fork
	out["bale_value"] = float(bale["value"])
	out["held_quote"] = q.held_quote()
	return out


## Mean bales paid a minute over minutes [from, to).
static func rate(r: Dictionary, from: int, to: int) -> float:
	var n: int = 0
	for i: int in range(from, mini(to, (r["per_min"] as Array).size())):
		n += int(r["per_min"][i][0])
	return float(n) / maxf(1.0, to - from)


static func cubes_rate(r: Dictionary, from: int, to: int) -> float:
	var n: float = 0.0
	for i: int in range(from, mini(to, (r["per_min"] as Array).size())):
		n += float(r["per_min"][i][1])
	return n / maxf(1.0, to - from)
