extends GutTest
## F103. Lumi switches yards on the tick a Bay build completes (tools/fable/f103/yard_switch.gd; docs/fable/F103.md).

const Rig := preload("res://tools/fable/f101/bay_rig.gd")
const Switch := preload("res://tools/fable/f103/yard_switch.gd")

var rig: RefCounted
var sw: RefCounted


func before_each() -> void:
	rig = Rig.new(self)
	rig.keep()
	sw = Switch.new(rig)


func after_each() -> void:
	rig.give_back()
	await get_tree().process_frame


func _sweep(name: String) -> Dictionary:
	var n := {"cases": 0, "paid": 0, "released": 0, "berth": 0, "refund": 0, "wrong_bay": 0, "wrong_yard": 0, "twice": 0, "dup_name": 0,
		"money_bad": 0, "other_bad": 0, "sold_elsewhere": 0, "wrong_room": 0, "over": 0, "refund_with_room": 0, "first": {}}
	for rid: String in ["scoopie", "haulbug"]:
		for c: Dictionary in Switch.cases():
			var r: Dictionary = sw.play(c, rid)
			n.cases += 1
			for k: String in ["paid", "released", "wrong_bay", "wrong_yard", "twice", "dup_name", "sold_elsewhere", "wrong_room"]:
				if r[k]:
					n[k] += 1
					if k in ["wrong_bay", "wrong_yard", "twice", "dup_name", "wrong_room", "sold_elsewhere"] and not n.first.has(k):
						n.first[k] = [rid, c, r]
			if r.got != "none":
				n[r.got] += 1
			if r.got == "refund" and r.wrong_room:
				n.refund_with_room += 1
			if not r.money_ok:
				n.money_bad += 1
			if not r.other_ok:
				n.other_bad += 1
			n.over = maxi(n.over, int(r.over))
	print("[f103] %s: %d cases, %d paid, %d released (%d berth, %d refund); wrong Bay %d, wrong yard %d, twice %d, same name %d, money %d, second order %d" % [
		name, n.cases, n.paid, n.released, n.berth, n.refund, n.wrong_bay, n.wrong_yard, n.twice, n.dup_name, n.money_bad, n.other_bad])
	print("[f103]   sold while Lumi stood in the other yard %d; room judged by the other yard's crew %d (refund with room at the paying yard %d); most past the cap %d" % [
		n.sold_elsewhere, n.wrong_room, n.refund_with_room, n.over])
	for k: String in n.first:
		print("[f103]   first %s: %s %s" % [k, n.first[k][0], n.first[k][1]])
	return n


## The serial: in every case only the paying Bay releases the order, once, into its own yard,
## with a name no other robot has, and the money is exact.
func test_only_the_paying_bay_releases() -> void:
	var n := _sweep("today")
	assert_eq(n.cases, 1024)
	assert_gt(n.released, 0)
	assert_eq(n.wrong_bay, 0, "the other Bay never releases or changes the order")
	assert_eq(n.wrong_yard, 0, "the robot joins the paying Bay's yard")
	assert_eq(n.twice, 0)
	assert_eq(n.dup_name, 0)
	assert_eq(n.money_bad, 0)
	assert_eq(n.other_bad, 0, "the other Bay's own order is untouched")
	# What does not hold today: the room answer follows Lumi, not the Bay.
	assert_gt(n.wrong_room, 0, "counterexample: room judged in the yard Lumi stands in")
	assert_gt(n.sold_elsewhere, 0)


## The shortest counterexamples, by hand.
func test_room_is_judged_where_lumi_stands() -> void:
	# Home has a berth, the away yard is full; Lumi is away when Release is pressed at home.
	var a: Dictionary = sw.play({"pay": 0, "stand_pay": 0, "stand_done": 1, "stand_release": 1, "via": 0, "full": [false, true], "both": false, "save": false})
	assert_eq(a.got, "refund", "refunded although the home crew has room")
	# Home is full, the away yard has a berth; Lumi stands away for payment and release.
	var b: Dictionary = sw.play({"pay": 0, "stand_pay": 1, "stand_done": 1, "stand_release": 1, "via": 0, "full": [true, false], "both": false, "save": false})
	assert_true(b.paid, "sold into a full crew")
	assert_eq(b.got, "berth")
	assert_eq(b.over, 1, "the home crew is one past its cap with manual purchases only")
	# Standing at the paying Bay, both are right.
	var c: Dictionary = sw.play({"pay": 0, "stand_pay": 0, "stand_done": 1, "stand_release": 0, "via": 0, "full": [false, true], "both": false, "save": false})
	assert_eq(c.got, "berth")
	assert_eq(c.over, 0)


## The candidate (systems/fable/f103/yard_bound.gd): a Bay sells and releases only in its own yard.
func test_candidate_binds_the_bay_to_its_yard() -> void:
	rig.fleet_script = load("res://systems/fable/f103/yard_bound.gd")
	var n := _sweep("candidate")
	for k: String in ["wrong_bay", "wrong_yard", "twice", "dup_name", "money_bad", "other_bad", "wrong_room", "sold_elsewhere", "over"]:
		assert_eq(n[k], 0, k)
	assert_gt(n.berth, 0)
	# Walking back to the paying Bay always works: nothing is lost by the refusal.
	var c := {"pay": 0, "stand_pay": 0, "stand_done": 1, "stand_release": 1, "via": 0, "full": [false, true], "both": false, "save": true}
	var r: Dictionary = sw.play(c)
	assert_false(r.released, "refused while Lumi is away")
	assert_true(rig.fleet.bay_orders().has(rig.bay.key), "the order waits")
	rig.stand(Rig.HOME_CELL)
	assert_true(rig.fleet.release_order(rig.bay, "scoopie"))
	assert_eq(rig.at_yard(Rig.HOME_CELL, "clean"), 3)
