extends GutTest
## F101. Does a paid manual Bot Bay order always get a berth? (tools/fable/f101/bay_rig.gd; docs/fable/F101.md)

const Rig := preload("res://tools/fable/f101/bay_rig.gd")

var rig: RefCounted


func before_each() -> void:
	rig = Rig.new(self)
	rig.keep()


func after_each() -> void:
	rig.give_back()
	await get_tree().process_frame  # the fleet's stand-in robots free themselves a frame later


## Two pools, 1,957 orders each: every way in, then the save and the clock among the arrivals.
const POOLS := [["release", "build", "fab", "kit", "ride", "level"], ["release", "build", "fab", "level", "continue", "tick"]]
const JOINERS := ["build", "fab", "kit", "ride"]


## Every order of every subset of each pool's events with a ready order and one berth left.
## Returns {runs, released, berth, refund, bad: [..], why: {joiner set: refunds}}.
func _sweep(rid: String, free: int = 1) -> Dictionary:
	var out := {"runs": 0, "released": 0, "berth": 0, "refund": 0, "bad": [], "why": {}, "over": 0, "paid_twice": 0}
	for seq: Array in Rig.orders(POOLS[0]) + Rig.orders(POOLS[1]):
		var r: Dictionary = rig.run(rid, seq, free)
		out.runs += 1
		# Money: the wallet is down by exactly the robots that were bought and kept.
		if absf(r.spent.cubes - r.owed.cubes) > 0.001 or absf(r.spent.parts - r.owed.parts) > 0.001:
			out.bad.append("%s: spent %s, owed %s" % [seq, r.spent, r.owed])
		if r.second:
			out.bad.append("%s: one order released twice" % [seq])
		if (r.got == "waiting") != r.order_left:
			out.bad.append("%s: order record %s while %s" % [seq, r.order_left, r.got])
		if seq.has("release") and r.got == "waiting":
			out.bad.append("%s: a ready order was refused" % [seq])
		out.over = maxi(out.over, int(r.over))
		if r.got in ["berth", "refund"]:
			out.released += 1
			out[r.got] += 1
			if r.got == "refund":
				var before: Array = []
				for e: String in seq.slice(0, seq.find("release")):
					if JOINERS.has(e) or e == "level":
						before.append(e)
				before.sort()
				var k := "+".join(before)
				out.why[k] = int(out.why.get(k, 0)) + 1
	return out


func _print(name: String, r: Dictionary) -> void:
	print("[f101] %s: %d orders of events, %d released: %d berth, %d refund; most past the cap %d; faults %d" % [
		name, r.runs, r.released, r.berth, r.refund, r.over, r.bad.size()])
	for b: String in (r.bad as Array).slice(0, 5):
		print("[f101]   FAULT %s" % b)
	var keys: Array = r.why.keys()
	keys.sort()
	for k: String in keys:
		print("[f101]   refund after %s x%d" % [k, r.why[k]])


## Today's code: the money is always right and no order is released twice, but the paid robot
## loses its berth whenever anything joined the crew first.
func test_today_the_paid_robot_can_lose_its_berth(rid: String = use_parameters(["scoopie", "haulbug"])) -> void:
	var r := _sweep(rid)
	_print("today " + rid, r)
	assert_eq(r.bad.size(), 0, "money, single release and the order record hold in every order of events")
	assert_gt(r.refund, 0, "counterexample: a ready paid order refunded")
	assert_lte(r.over, 3, "deliveries, kits and shipped workers already pass the cap today")
	# The shortest counterexamples, one per way in.
	for joiner: String in JOINERS:
		var one: Dictionary = rig.run(rid, [joiner, "release"])
		assert_eq(one.got, "refund", "%s then release" % joiner)
	# A refund is exactly a full crew at the moment of release: a level in between saves it.
	for joiner: String in JOINERS:
		assert_eq(rig.run(rid, [joiner, "level", "release"]).got, "berth")
	# Two free berths: one joiner is not enough, two are.
	assert_eq(rig.run(rid, ["fab", "release"], 2).got, "berth")
	assert_eq(rig.run(rid, ["fab", "ride", "release"], 2).got, "refund")


## The same events before the minute is up: the berth is lost just the same, and the player
## finds out only at release.
func test_the_berth_can_go_during_the_build() -> void:
	rig.run("scoopie", ["fab"], 1, 1, false)
	assert_false(rig.fleet.release_order(rig.bay, "scoopie"), "not ready yet")
	rig.fleet.advance_orders(1.0)
	var paid: Dictionary = rig.money()
	assert_true(rig.fleet.release_order(rig.bay, "scoopie"))
	assert_eq(rig.fleet.count("scoopie"), 3 + 1, "two cleaners, the delivery, the rider at the other yard: no new one")
	assert_almost_eq(rig.money().cubes - paid.cubes, 370.0, 0.001, "refunded")


## The candidate (systems/fable/f101/held_berth.gd): same events, same start, the order holds its berth.
func test_candidate_always_berths(rid: String = use_parameters(["scoopie", "haulbug"])) -> void:
	rig.fleet_script = load("res://systems/fable/f101/held_berth.gd")
	var r := _sweep(rid)
	_print("candidate " + rid, r)
	assert_eq(r.bad.size(), 0)
	assert_eq(r.refund, 0, "every ready paid order rolls out")
	assert_eq(r.berth, r.released)
	assert_lte(r.over, 3, "past the cap only by arrivals that never asked the cap")
	# The instant purchase can no longer take the held berth.
	var one: Dictionary = rig.run(rid, ["build", "release"])
	assert_eq(one.results, ["refused", "berth"])
	assert_eq(one.over, 0)
	# With manual purchases only, the crew never passes the cap.
	for seq: Array in Rig.orders(["release", "build", "level", "continue", "tick"]):
		assert_eq(int(rig.run(rid, seq).over), 0, str(seq))


## The candidate changes nothing when nothing competes.
func test_candidate_matches_today_without_competition() -> void:
	for seq: Array in Rig.orders(["release", "level", "continue", "tick"]):
		rig.fleet_script = SphereFleet
		var a: Dictionary = rig.run("scoopie", seq)
		rig.fleet_script = load("res://systems/fable/f101/held_berth.gd")
		var b: Dictionary = rig.run("scoopie", seq)
		assert_eq(a.got, b.got, str(seq))
		assert_eq(a.spent, b.spent, str(seq))
		assert_eq(a.robots, b.robots, str(seq))
