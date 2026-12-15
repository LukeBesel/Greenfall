extends RefCounted
## F103. Two yards, two Bays, one or two paid orders, and Lumi changing yards on the tick the
## build completes. Real SphereFleet / SphereCrew / BotBay through the F101 rig.
##
## A case: {pay: 0|1 (the Bay that sold), stand_pay, stand_done, stand_release: 0|1 (the yard Lumi
## stands in at payment, on the completion tick, at release), via: 0|1 (the Bay whose Release is
## pressed), full: [home full, away full], both: a second order at the other Bay, save: Continue
## on the completion tick}.

const Rig := preload("res://tools/fable/f101/bay_rig.gd")

var rig: RefCounted


func _init(p_rig: RefCounted) -> void:
	rig = p_rig


func cell(yard: int) -> int:
	return Rig.HOME_CELL if yard == 0 else rig.away_cell


func bay(yard: int) -> BotBay:
	return rig.bay if yard == 0 else rig.away_bay


static func cases() -> Array:
	var out: Array = []
	for bits: int in 1 << 9:
		out.append({"pay": bits & 1, "stand_pay": (bits >> 1) & 1, "stand_done": (bits >> 2) & 1, "stand_release": (bits >> 3) & 1,
			"via": (bits >> 4) & 1, "full": [bool((bits >> 5) & 1), bool((bits >> 6) & 1)], "both": bool((bits >> 7) & 1), "save": bool((bits >> 8) & 1)})
	return out


func names() -> Array:
	var out: Array = []
	for u: Dictionary in rig.crew.robots():
		out.append(str(u["name"]))
	return out


## Plays one case. Returns {paid, sold_elsewhere (payment taken while Lumi stood in the other
## yard), wrong_bay (the other Bay released it), released, got: berth|refund|none, joined (the
## yard the robot joined, -1), wrong_yard, wrong_room (the room answer came from the other
## yard's crew: a refund with room at the paying yard, or a robot past the paying yard's cap),
## over, money_ok, twice, dup_name, other_ok}.
func play(c: Dictionary, rid: String = "scoopie") -> Dictionary:
	var cap := Fleet.crew_cap_at(1)
	var role := Fleet.crew_of_type(rid)
	rig.start(0)
	# Fill or leave one berth in each yard's crew of this job (the rig has one of each job away).
	for yard: int in 2:
		var want: int = cap if c.full[yard] else cap - 1
		while rig.at_yard(cell(yard), role) < want:
			rig.crew.spawn(rid, 0, cell(yard), cell(yard), "", role)
	var out := {"paid": false, "sold_elsewhere": false, "wrong_bay": false, "released": false, "got": "none", "joined": -1,
		"wrong_yard": false, "wrong_room": false, "over": 0, "money_ok": true, "twice": false, "dup_name": false, "other_ok": true}
	var pay: int = c.pay
	var other := 1 - pay
	var wallet: Dictionary = rig.money()
	rig.stand(cell(c.stand_pay))
	var cost: Dictionary = rig.price(rid)
	out.paid = rig.fleet.start_order(bay(pay), rid)
	if not out.paid:
		out.money_ok = rig.money() == wallet
		return out
	out.sold_elsewhere = c.stand_pay != pay
	var cost2 := {}
	if c.both:
		rig.stand(cell(other))
		cost2 = rig.price(rid)
		if not rig.fleet.start_order(bay(other), rid):
			cost2 = {}
	# The completion tick: the last frame of the minute, with Lumi already in another yard.
	rig.fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS - 1.0 / 60.0)
	rig.stand(cell(c.stand_done))
	rig.fleet.advance_orders(1.0 / 60.0)
	if c.save:
		rig.do_continue()
	rig.stand(cell(c.stand_release))
	var state := {pay: "waiting", other: "waiting" if not cost2.is_empty() else "none"}
	if c.via != pay:
		# The other Bay's Release first. With its own order it may release that one, never this one.
		var mine: Dictionary = (rig.fleet.bay_orders()[bay(pay).key] as Dictionary).duplicate()
		var r := _release(other, rid)
		if state[other] == "waiting" and r.got != "refused":
			state[other] = r.got
		elif r.got != "refused":
			out.wrong_bay = true
		if not rig.fleet.bay_orders().has(bay(pay).key) or rig.fleet.bay_orders()[bay(pay).key] != mine:
			out.wrong_bay = true
	var room_at_pay: bool = rig.at_yard(cell(pay), role) < cap
	var known := names()
	var mine_r := _release(pay, rid)
	out.released = mine_r.got != "refused"
	if out.released:
		out.got = mine_r.got
		state[pay] = mine_r.got
		out.joined = mine_r.joined
		out.wrong_yard = out.got == "berth" and out.joined != pay
		out.wrong_room = room_at_pay if out.got == "refund" else not room_at_pay
		out.twice = _release(pay, rid).got != "refused"
		var now := names()
		for n: String in now:
			if now.count(n) > 1:
				out.dup_name = true
		out["new_names"] = now.size() - known.size()
	out.over = maxi(0, rig.at_yard(cell(pay), role) - cap)
	var owed := 0.0
	if state[pay] != "refund":
		owed += float(cost.cubes)
	if state[other] in ["waiting", "berth"]:
		owed += float(cost2.cubes)
	out.other_ok = (state[other] == "waiting") == rig.fleet.bay_orders().has(bay(other).key)
	out.money_ok = absf((float(wallet.cubes) - float(rig.money().cubes)) - owed) < 0.001
	return out


## Presses Release at one yard's Bay. {got: berth|refund|refused, joined: yard or -1}.
func _release(yard: int, rid: String) -> Dictionary:
	var role := Fleet.crew_of_type(rid)
	var before := [rig.at_yard(cell(0), role), rig.at_yard(cell(1), role)]
	var had: bool = rig.fleet.bay_orders().has(bay(yard).key)
	if not rig.fleet.release_order(bay(yard), rid) or not had:
		return {"got": "refused", "joined": -1}
	var after := [rig.at_yard(cell(0), role), rig.at_yard(cell(1), role)]
	if after[0] + after[1] == before[0] + before[1]:
		return {"got": "refund", "joined": -1}
	return {"got": "berth", "joined": 0 if after[0] > before[0] else 1}
