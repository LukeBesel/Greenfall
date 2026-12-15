extends GutTest
## [F156] The census and the growth rule behind tools/fable/f156/retention_probe.gd. The probe
## itself needs the whole game (4 to 8 minutes); this checks that what it reports can be trusted:
## a planted leak of each kind is named, and steady or sawtooth numbers are not.

const Tally := preload("res://tools/fable/f156/growth.gd")


class Holder:
	extends Node
	signal pinged
	var kept: Array = []
	var by_name: Dictionary = {}


func test_numbers_in_names_fold_to_one_owner() -> void:
	assert_eq(Tally.fold("Site3"), "Site#")
	assert_eq(Tally.fold("Site12_wall07"), "Site#_wall#")
	assert_eq(Tally.fold("@Node3D@4821"), "Node#D@#")
	assert_eq(Tally.fold("Yard"), "Yard")


func test_only_growth_on_every_return_is_named() -> void:
	var series: Array[Dictionary] = []
	for i: int in 9:
		series.append({"leak": 10 + i * 3, "steady": 40, "warm": mini(i, 2) * 50, "saw": 20 + (i % 3) * 5, "late": 5 if i < 8 else 9})
	var grown: Array = Tally.growing(series, 2)
	assert_eq(grown.size(), 1)
	assert_eq(grown[0].key, "leak")
	assert_almost_eq(float(grown[0].rate), 3.0, 0.001)
	var drift: Array = Tally.drifting(series, 2)
	var keys: Array = drift.map(func(d: Dictionary) -> String: return d.key)
	assert_has(keys, "late")
	assert_does_not_have(keys, "steady")
	assert_does_not_have(keys, "warm", "caches that fill during warm-up are not growth")
	assert_does_not_have(keys, "leak")


func test_too_few_returns_name_nothing() -> void:
	var series: Array[Dictionary] = [{"a": 1}, {"a": 2}, {"a": 3}, {"a": 4}]
	assert_eq(Tally.growing(series, 2).size(), 0)


func test_a_planted_leak_of_each_kind_is_attributed() -> void:
	var holder := Holder.new()
	holder.name = "F156Holder"
	add_child_autofree(holder)
	var series: Array[Dictionary] = []
	var listeners: Array = []
	for i: int in 7:
		# One return's worth: a child left in the tree, an entry left in two tables, a listener
		# left on a signal.
		var left := Node3D.new()
		left.name = "Left%d" % i
		holder.add_child(left)
		holder.kept.append(i)
		holder.by_name["k%d" % i] = i
		var l := Node.new()
		listeners.append(l)
		holder.pinged.connect(l.queue_free)
		var c: Dictionary = {}
		Tally._count_tree(holder, c)
		Tally._signals(holder, "holder", c)
		Tally._containers(holder, "holder", c)
		series.append(c)
	var keys: Array = Tally.growing(series, 2).map(func(d: Dictionary) -> String: return d.key)
	assert_has(keys, "tree/Node3D")
	assert_has(keys, "under/F#Holder/Left#")
	assert_has(keys, "held/holder.kept")
	assert_has(keys, "held/holder.by_name")
	assert_has(keys, "signal/holder.pinged <- Node")
	for l: Node in listeners:
		l.free()


func test_engine_totals_see_a_node_outside_the_tree() -> void:
	var before: Dictionary = Tally.census(get_tree())
	var stray := Node3D.new()
	var after: Dictionary = Tally.census(get_tree())
	assert_eq(int(after["engine/orphans"]) - int(before["engine/orphans"]), 1)
	assert_eq(int(after.get("orphan/Node3D", 0)) - int(before.get("orphan/Node3D", 0)), 1)
	stray.free()
