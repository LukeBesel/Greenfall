extends GutTest
## C201-C205 (docs/claude2/C201.md): interrupted payment chains.
## Harness: tools/claude2/c201/chain.gd. Run through tools/claude2/c201/run.sh so
## the snapshot shim is loaded; without it the crash sweeps are skipped (pending)
## and only the reduced regressions run.

const Chain := preload("res://tools/claude2/c201/chain.gd")

var c: Chain


func before_each() -> void:
	c = Chain.new()
	c.begin()


func after_each() -> void:
	c.end()
	c = null


func _env(name: String, fallback: int) -> int:
	return int(OS.get_environment(name)) if OS.get_environment(name) != "" else fallback


func _order(rec: Dictionary) -> String:
	var out: Array[String] = []
	for e: Array in rec["log"]:
		out.append("%s %s%s" % [e[0], e[1], (" -> " + e[2]) if e[2] != "" else ""])
	return " | ".join(out)


## C202 (native evidence): the order in which production touches the slot file,
## its temp file, its backup and the profile for every paying call.
func test_c202_write_order_of_every_paying_call() -> void:
	if not Chain.native():
		pending("snapshot shim not loaded (use tools/claude2/c201/run.sh)")
		return
	c.earn(37.0)
	var first := c.record(c.save)
	gut.p("[c202] first save (single world): " + _order(first))
	assert_true(c.fly(1, true))
	assert_true(c.fly(0, true))
	c.spend(30.0)
	var rec := c.record(c.save)
	gut.p("[c202] save after a spend: " + _order(rec))
	gut.p("[c202]   crash states: %d" % rec["states"].size())
	var want := ["close-write slot_0.save.tmp", "unlink slot_0.save.bak", "rename slot_0.save -> slot_0.save.bak",
		"rename slot_0.save.tmp -> slot_0.save", "close-write profile.save.tmp", "unlink profile.save.bak",
		"rename profile.save -> profile.save.bak", "rename profile.save.tmp -> profile.save"]
	assert_eq(_order(rec), " | ".join(want), "slot first (temp, backup, publish), then the profile the same way")
	rec = c.record(c.fly.bind(2, true))
	gut.p("[c202] pad save + first flight to Tidewell + arrival save: " + _order(rec))
	rec = c.record(c.fly.bind(1, true))
	gut.p("[c202] pad save + return flight to Ochre + arrival save: " + _order(rec))
	rec = c.record(c.buy_drive)
	gut.p("[c202] drive purchase: " + _order(rec))
	assert_true(rec["ok"])
	rec = c.record(c.pick.bind(0))
	gut.p("[c202] title pick of Verdance + load: " + _order(rec))
	rec = c.record(c.new_game)
	gut.p("[c202] New Game + first save: " + _order(rec))
	assert_eq(c.audit(), [] as Array[String])


# --- shared sweep helpers ------------------------------------------------------------

var _found: Dictionary = {}   # class -> {n, first}
var _runs: int = 0


func _note(cls: String, where: String) -> void:
	if not _found.has(cls):
		_found[cls] = {"n": 0, "first": where}
	_found[cls]["n"] = int(_found[cls]["n"]) + 1


func _class_of(finding: String) -> String:
	return finding.get_slice(":", 0)


func _report(tag: String) -> void:
	var keys: Array = _found.keys()
	keys.sort()
	gut.p("[%s] tree %s: %d recoveries, %d finding classes" % [tag, Chain.tree(), _runs, keys.size()])
	for k: String in keys:
		gut.p("[%s]   %s x%d, first at: %s" % [tag, k, int(_found[k]["n"]), _found[k]["first"]])


func _count(prefixes: Array) -> int:
	var n := 0
	for k: String in _found:
		for p: String in prefixes:
			if k.begins_with(p):
				n += int(_found[k]["n"])
	return n


## After a restart on `state`: one way back in (`how`: "continue" or "pick K"), the
## ledger audit, then a tour of every planet that has a world record, with an audit
## on each. Every finding is counted by class.
func _recover_and_tour(state: Dictionary, acked: Dictionary, how: String, where: String) -> void:
	c.crash_to(state["files"], acked)
	var at := "%s > %s > %s" % [where, state["label"], how]
	if how.begins_with("pick"):
		var k := int(how.get_slice(" ", 1))
		if Homeward.world_of(k) < 0:
			return  # that planet is not in this profile yet: the picker does not list it
		_runs += 1
		if not c.pick(k):
			_note("REFUSED pick %d" % k, at)
			if not c.continue_game():
				_note("SOFTLOCK no Continue", at)
				return
	else:
		_runs += 1
		if not c.continue_game():
			_note("SOFTLOCK no Continue", at)
			return
	for f: String in c.audit():
		_note(_class_of(f), at)
	var here := Homeward.current_planet()
	var route: Array = []
	for k: int in Homeward.planets().size():
		if k != here and Homeward.world_of(k) >= 0:
			route.append(k)
	route.append(here)
	for k: int in route:
		if k == Homeward.current_planet():
			continue
		if not c.fly(k):
			_note("UNREACHABLE planet %d by rocket" % k, at + " > fly %d" % k)
			continue
		for f: String in c.audit():
			_note(_class_of(f) + " (after a later flight)", at + " > fly %d" % k)


# --- C201 ------------------------------------------------------------------------------

## C201: O029's double interruption, generalised. First interruption: every crash
## point of the first flight to Ochre (pad save, profile, arrival checkpoint,
## including torn temp files: O011's case). Then Continue and a 30 Part purchase.
## Second interruption: every crash point of the save that follows. Then every
## way back in (Continue, the picker on Verdance, the picker on Ochre) and a tour.
func test_c201_double_interruption_keeps_the_ledger() -> void:
	if not Chain.native():
		pending("snapshot shim not loaded (use tools/claude2/c201/run.sh)")
		return
	_found = {}
	_runs = 0
	c.earn(37.0)
	assert_true(c.save())
	var acked0 := c.acked.duplicate(true)
	var rec1 := c.record(c.fly.bind(1, true))
	assert_true(rec1["ok"])
	var pairs := 0
	for s1: Dictionary in rec1["states"]:
		c.crash_to(s1["files"], acked0)
		if not c.continue_game():
			_note("SOFTLOCK no Continue", "landing " + s1["label"])
			continue
		for f: String in c.audit():
			_note(_class_of(f) + " (after the first interruption)", "landing " + s1["label"])
		assert_gt(c.spend(30.0), 0, "the purchase is affordable")
		var acked1 := c.acked.duplicate(true)
		var rec2 := c.record(c.save)
		for s2: Dictionary in rec2["states"]:
			pairs += 1
			for how: String in ["continue", "pick 0", "pick 1"]:
				_recover_and_tour(s2, acked1, how, "landing " + s1["label"] + " > spend 30")
	gut.p("[c201] first interruption states %d, interruption pairs %d" % [rec1["states"].size(), pairs])
	_report("c201")
	assert_eq(_count(["DUP", "LOSS", "LOCAL", "DRIVE", "LOST-COMMIT", "WORLDS"]), 0, "no interruption pair changes the ledger")
	assert_eq(_count(["UNREACHABLE", "SOFTLOCK"]), 0, "every planet stays reachable")


# --- C204 ------------------------------------------------------------------------------

## C204: the drive purchase (profile written before the slot, see C202) crossed
## with the first kit receipt. First interruption: every crash point of the drive
## purchase on Verdance. Then Continue and the first flight to Ochre (its kit is
## booked once by the ledger). Second interruption: every crash point of that
## flight and its arrival checkpoint. Then every way back in and a tour.
## C204_STRIDE=n samples every n-th second interruption (default 1 = all).
func test_c204_drive_purchase_crossed_with_first_kit() -> void:
	if not Chain.native():
		pending("snapshot shim not loaded (use tools/claude2/c201/run.sh)")
		return
	_found = {}
	_runs = 0
	var stride := maxi(1, _env("C204_STRIDE", 1))
	c.earn(37.0)
	assert_true(c.save())
	var acked0 := c.acked.duplicate(true)
	var rec1 := c.record(c.buy_drive)
	assert_true(rec1["ok"], "the drive purchase succeeds when nothing interrupts it")
	var pairs := 0
	for s1: Dictionary in rec1["states"]:
		c.crash_to(s1["files"], acked0)
		if not c.continue_game():
			_note("SOFTLOCK no Continue", "drive " + s1["label"])
			continue
		for f: String in c.audit():
			_note(_class_of(f) + " (after the first interruption)", "drive " + s1["label"])
		var acked1 := c.acked.duplicate(true)
		var rec2 := c.record(c.fly.bind(1, true))
		if not rec2["ok"]:
			_note("UNREACHABLE planet 1 by rocket (first flight)", "drive " + s1["label"])
			continue
		var n := 0
		for s2: Dictionary in rec2["states"]:
			n += 1
			if n % stride != 0:
				continue
			pairs += 1
			for how: String in ["continue", "pick 0", "pick 1"]:
				_recover_and_tour(s2, acked1, how, "drive " + s1["label"] + " > first flight")
	gut.p("[c204] drive interruption states %d, interruption pairs %d (stride %d)" % [rec1["states"].size(), pairs, stride])
	_report("c204")
	assert_eq(_count(["DUP", "LOSS", "LOCAL", "DRIVE", "LOST-COMMIT", "WORLDS"]), 0, "no interruption pair changes the ledger")
	assert_eq(_count(["UNREACHABLE", "SOFTLOCK"]), 0, "every planet stays reachable")
