extends RefCounted
## F144. A convoy of Haul Bugs and Lumi at one incinerator queue, and how long each stands there.
##
## A Haul Bug arrives with a full fork (SphereRobotKinds.bale_limit) and offers its bales one
## after another every tick until the fork is empty; it stands "loaded" from arrival until its
## last bale is accepted. Haul Bugs unload in order of arrival, one at a time ("head" = the one
## at the mouth; `hauler_head_ms` is how long each was the head, the oldest hauler's wait).
## Lumi arrives with a chest and throws one bale per feed interval (TrashBin.feed_interval)
## when the queue takes it; he "stands" from arrival until his last bale is accepted.
##
## `discipline`: "fifo", "manual_first", "reserved" (systems/fable/f144/fair_intake.gd), and
## "line": one FIFO queue and Lumi also waits his turn OUTSIDE it, behind every Haul Bug that
## arrived before him (strict order of arrival). In the other three Lumi walks to the mouth
## and his throw is offered before any robot's in the same tick.

const Queue := preload("res://systems/fable/f141/intake_queue.gd")
const Fair := preload("res://systems/fable/f144/fair_intake.gd")
const Stream := preload("res://tools/fable/f141/intake_stream.gd")
const TICK_MS := 50


static func config(o: Dictionary = {}) -> Dictionary:
	var c := {"discipline": "reserved", "capacity": 8, "burn_ms": 1000, "reserve": 1, "auto_reserve": 2, "max_run": 2,
		"haulers": 8, "tier": 0, "convoy_every_ms": 60000, "convoy_spread_ms": 4000, "convoys": 1,
		"chest": 5, "lumi_every_ms": 0, "lumi_from_ms": 5000, "visits": 1, "seed": 1}
	c.merge(o, true)
	return c


static func run(o: Dictionary = {}) -> Dictionary:
	var c := config(o)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var q := Fair.new()
	var in_line: bool = str(c["discipline"]) == "line"
	q.discipline = "fifo" if in_line else str(c["discipline"])
	q.capacity = int(c["capacity"])
	q.burn_ms = int(c["burn_ms"])
	q.reserve = int(c["reserve"])
	q.auto_reserve = int(c["auto_reserve"])
	q.max_run = int(c["max_run"])
	var fork: int = SphereRobotKinds.bale_limit("haulbug", int(c["tier"]))
	var bale: Dictionary = Stream.crew_bale(int(c["tier"]))
	var feed_ms: int = maxi(TICK_MS, int(round(TrashBin.feed_interval() * 1000.0 / TICK_MS)) * TICK_MS)
	# Arrival plans. The random spread is drawn the same way for every discipline.
	var hauler_arrivals: Array = []  # [ms, id]
	var hid: int = 0
	for k: int in int(c["convoys"]):
		for h: int in int(c["haulers"]):
			hauler_arrivals.append([((k * int(c["convoy_every_ms"]) + rng.randi_range(0, int(c["convoy_spread_ms"]))) / TICK_MS) * TICK_MS, hid])
			hid += 1
	hauler_arrivals.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var lumi_arrivals: Array = []
	for k: int in int(c["visits"]):
		lumi_arrivals.append(((int(c["lumi_from_ms"]) + k * int(c["lumi_every_ms"])) / TICK_MS) * TICK_MS)
	var line: Array = []       # haulers standing: {id, at, left, n, head_at}
	var lumi: Dictionary = {}  # {at, left, next_ms, n, visit}
	var visit_at: Dictionary = {}  # visit -> ms Lumi arrived
	var out := {"hauler_stand_ms": [], "hauler_head_ms": [], "lumi_stand_ms": [], "manual_paid": [], "auto_wait_ms": [],
		"paid": 0, "paid_twice": 0, "offered": int(c["convoys"]) * int(c["haulers"]) * fork + int(c["visits"]) * int(c["chest"])}
	var paid_ids: Dictionary = {}
	var pay := func(e: Dictionary) -> void:
		out["paid_twice"] += 1 if paid_ids.has(e["id"]) else 0
		paid_ids[e["id"]] = true
		out["paid"] += 1
		if e["source"] == Queue.MANUAL:
			# [number of the bale in this visit from 1, ms from Lumi's arrival to its payout]
			var parts: PackedStringArray = str(e["id"]).substr(1).split("_")
			out["manual_paid"].append([int(parts[1]) + 1, int(e["paid_ms"]) - int(visit_at[int(parts[0])])])
		else:
			out["auto_wait_ms"].append(int(e["paid_ms"]) - int(e["at_ms"]))
	var t: int = 0
	var hi: int = 0
	var li: int = 0
	while hi < hauler_arrivals.size() or li < lumi_arrivals.size() or not line.is_empty() or not lumi.is_empty() or q.occupancy() > 0:
		while hi < hauler_arrivals.size() and int(hauler_arrivals[hi][0]) <= t:
			line.append({"id": int(hauler_arrivals[hi][1]), "at": int(hauler_arrivals[hi][0]), "left": fork, "n": 0, "head_at": -1})
			hi += 1
		if lumi.is_empty() and li < lumi_arrivals.size() and int(lumi_arrivals[li]) <= t:
			lumi = {"at": t, "left": int(c["chest"]), "next_ms": t, "n": 0, "visit": li}
			visit_at[li] = t
			li += 1
		var lumi_turn: bool = not lumi.is_empty() and (not in_line or line.is_empty() or int(line[0]["at"]) > int(lumi["at"]))
		if lumi_turn and t >= int(lumi["next_ms"]):
			if q.offer({"id": "m%04d_%03d" % [lumi["visit"], lumi["n"]], "grams": 8000, "value": 20.0, "source": Queue.MANUAL}, 1.0):
				lumi["left"] = int(lumi["left"]) - 1
				lumi["n"] = int(lumi["n"]) + 1
				lumi["next_ms"] = t + feed_ms
				if int(lumi["left"]) <= 0:
					out["lumi_stand_ms"].append(t - int(lumi["at"]))
					lumi = {}
		# Robots unload in order of arrival: the head empties its fork before the next moves up.
		while not line.is_empty() and not (in_line and not lumi.is_empty() and int(line[0]["at"]) > int(lumi["at"])):
			var h: Dictionary = line[0]
			if int(h["head_at"]) < 0:
				h["head_at"] = t
			while int(h["left"]) > 0 and q.offer({"id": "a%04d_%02d" % [h["id"], h["n"]], "grams": int(bale["grams"]), "value": float(bale["value"]), "source": Queue.AUTO}, 1.0):
				h["left"] = int(h["left"]) - 1
				h["n"] = int(h["n"]) + 1
			if int(h["left"]) > 0:
				break
			out["hauler_stand_ms"].append(t - int(h["at"]))
			out["hauler_head_ms"].append(t - int(h["head_at"]))
			line.pop_front()
		q.step(TICK_MS, pay)
		t += TICK_MS
		if t > 4 * 3600 * 1000:
			out["gave_up"] = true
			break
	out["faults"] = q.faults()
	out["end_ms"] = t
	out["fork"] = fork
	out["feed_ms"] = feed_ms
	return out


static func worst(a: Array) -> int:
	return int(a.max()) if not a.is_empty() else 0


## The latest payout of Lumi's bales, in ms from his arrival.
static func last_manual(r: Dictionary) -> int:
	var w: int = 0
	for p: Array in r["manual_paid"]:
		w = maxi(w, int(p[1]))
	return w
