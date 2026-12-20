extends "res://tests/fixtures/f041/bale_race.gd"
## C282 (docs/claude2/C281.md): ownership of STACKED bales after Lumi moves one by hand.
## Builds on F041's one-bale harness (tests/fixtures/f041/bale_race.gd at the pinned base): the same
## yard, crew, bale view, Lumi (Patch), Haul Bug and scale, all production code. What is new:
##   - four bales with distinct values: three crew bales pressed on one spot and stacked into a
##     tower (crew records 11, 13, 17, cubes one on another), and one of Lumi's own (7) on a second
##     spot; every holder and every payment is mapped back to its bale by value;
##   - ops for stacks: Lumi walking between the two spots, Lumi putting his top bale down ON the
##     tower, the tower settling after a bale leaves it, and the tower toppling sideways;
##   - a per-bale audit after every op: each bale held exactly once (crew record, loose cube,
##     orphan cube, Lumi's stack, the Haul Bug's forks) or paid exactly once, live and in a save,
##     and the wallet equal to the receipts; and a drain that sells all four at a fair price.
##
## Ops: the F041 letters (F H U L P W D T S A X R) plus
##   K  Lumi walks to the other spot (stack spot <-> Lumi's spot)
##   Q  Lumi puts his top bale down on top of the tower (placed where the tower stands)
##   G  the tower settles: free cubes standing on the same spot drop to fill a gap
##   N  the tower topples: every free cube on the tower's spot slides 1.5 m sideways (records follow at the next sync)

const STACK_VALUES: Array[float] = [11.0, 13.0, 17.0]
const OWN_VALUE := 7.0
const SPOT2_M := 15.0
const OPS2 := "FHULPWDTSAXRKQGN"

var at_stack := true
var values: Array[float] = []
var crew_paid_keys: Array[int] = []  # a Haul Bug is paid once per load: the bales of each paid load
var load_err := ""


func _init(p_host: Node) -> void:
	super(p_host, "stack")  # no F041 origin matches: the yard starts empty
	values = STACK_VALUES.duplicate()
	values.append(OWN_VALUE)
	var d := _point(BALE_M)
	for v: float in STACK_VALUES:
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": _grid.cell_at(d), "value": v, "units": 10.0, "claimed": ""})
	view.sync()
	_restack()
	var cube := JunkCube.create(BigNum.from_float(OWN_VALUE), SphereBales.bale_info(12.0))
	yard.add_cube(cube)
	var d2 := _point(SPOT2_M)
	cube.global_position = crew.surface.ground(d2) + d2 * (cube.size * 0.5 + 0.02)
	cube._park(true)


func _stand(metres: float = BALE_M - 1.0) -> void:
	if metres == BALE_M - 1.0 and not at_stack:
		metres = SPOT2_M - 1.0
	super(metres)


## Free cubes (crew-owned or loose) whose spot is the tower's, bottom first.
func _tower() -> Array[JunkCube]:
	var d := _point(BALE_M)
	var out: Array[JunkCube] = []
	for n: Node in host.get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c == null or not yard.is_ancestor_of(c) or c.carried or c.claimed or c.is_queued_for_deletion():
			continue
		if crew.surface.up_at(c.global_position).angle_to(d) * crew.surface.radius < 0.6:
			out.append(c)
	out.sort_custom(func(a: JunkCube, b: JunkCube) -> bool:
		return (a.global_position - crew.surface.ground(d)).dot(d) < (b.global_position - crew.surface.ground(d)).dot(d))
	return out


## Lay the tower's cubes one on another (what physics does with bales pressed on one spot).
func _restack() -> void:
	var d := _point(BALE_M)
	var h := 0.0
	for c: JunkCube in _tower():
		c.global_position = crew.surface.ground(d) + d * (h + c.size * 0.5 + 0.02)
		h += c.size + 0.02


func apply(op: String) -> void:
	match op:
		"K":
			at_stack = not at_stack
			_stand()
		"Q":
			if not player.carried.is_empty() and not far:
				var c: JunkCube = player.carried.back()
				player.place_top_cube()
				var tower := _tower()
				var d := _point(BALE_M)
				var h := 0.0
				for t: JunkCube in tower:
					h += t.size + 0.02
				# Where it lands: on the tower top (the drop pose the save writes, and the tween's end).
				var dest := crew.surface.ground(d) + d * (h + c.size * 0.5 + 0.02)
				if c.has_meta(Patch.DROP_POSE):
					var pose: Transform3D = c.get_meta(Patch.DROP_POSE)
					c.set_meta(Patch.DROP_POSE, Transform3D(pose.basis, dest))
				for tw: Tween in host.get_tree().get_processed_tweens():
					if tw.is_valid():
						tw.custom_step(10.0)
				c.global_position = dest
		"G":
			_restack()
		"N":
			var d := _point(BALE_M)
			var side := SphereGrid.frame(d).z
			var k := 0
			for c: JunkCube in _tower():
				k += 1
				var to: Vector3 = SphereMath.advance(d, side, (1.5 * k) / crew.surface.radius)[0]
				c.global_position = crew.surface.ground(to) + to * (c.size * 0.5 + 0.02)
		"U":
			var keys: Array[int] = []
			var expect := 0.0
			var raw: Dictionary = driver.get("manual_raw", {})
			var cargo: Array = driver["carry"]
			for j: int in cargo.size():
				keys.append(_key(float(raw.get(str(j), cargo[j]))))
				expect += float(cargo[j]) * Hub.trade_mult()
			var n0 := crew_paid.size()
			super(op)
			if crew_paid.size() > n0:
				var got := 0.0
				for v: float in crew_paid.slice(n0):
					got += v
				crew_paid_keys.append_array(keys)
				if absf(got - expect) > 1e-4:
					load_err = "load %s paid %.4f, fair %.4f" % [str(keys), got, expect]
		_:
			super(op)


## Which bale (index into values) a held amount or a payment belongs to, or -1.
func _key(v: float) -> int:
	var sf: float = yard.depot.sell_factor()
	var tm: float = Hub.trade_mult()
	for i: int in values.size():
		var r: float = values[i]
		for cand: float in [r, r * sf / tm, r * sf, r * tm]:
			if absf(v - cand) < 1e-4:
				return i
	return -1


## Per bale: where it is held right now (one entry per holder) and what paid for it.
func ledger() -> Array:
	var per: Array = []
	for i: int in values.size():
		per.append([])
	var add := func(where: String, v: float) -> void:
		var k := _key(v)
		if k < 0:
			per.append(["UNKNOWN %s %.4f" % [where, v]])
		else:
			(per[k] as Array).append(where)
	var ids: Dictionary = {}
	for b: Dictionary in crew.bales:
		ids[int(b["id"])] = true
		if view.still_owned(int(b["id"])):
			add.call("record", float(b.get("raw", b["value"])))
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.is_queued_for_deletion() and (not c.carried or c.has_meta(Patch.DROP_POSE)):
			add.call("loose", c.value.to_float())
	for n: Node in view.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.carried and not c.is_queued_for_deletion() and not ids.has(view._cubes.find_key(c)):
			add.call("orphan", c.value.to_float())
	for c: JunkCube in player.carried:
		if not c.has_meta(Patch.DROP_POSE):
			add.call("lumi", c.value.to_float())
	var raw: Dictionary = driver.get("manual_raw", {})
	var cargo: Array = driver["carry"]
	for j: int in cargo.size():
		add.call("forks", float(raw.get(str(j), cargo[j])))
	for v: float in scale_paid:
		add.call("scale_paid", v)
	for k: int in crew_paid_keys:
		(per[k] as Array).append("crew_paid")
	return per


func audit() -> String:
	var per := ledger()
	var bad: Array[String] = []
	for i: int in per.size():
		if i >= values.size():
			bad.append(str(per[i]))
		elif (per[i] as Array).size() != 1:
			bad.append("bale %.0f held %d times %s" % [values[i], (per[i] as Array).size(), str(per[i])])
	if load_err != "":
		bad.append(load_err)
	if not bad.is_empty():
		return "; ".join(bad)
	var paid_n := scale_paid.size() + crew_paid_keys.size()
	var saved := saved_count(snapshot())
	if saved + paid_n != values.size():
		return "a save here holds %d with %d paid (of %d)" % [saved, paid_n, values.size()]
	var wallet := GameState.get_currency("cubes").to_float()
	var paid := 0.0
	for v: float in scale_paid + crew_paid:
		paid += v
	if absf(wallet - paid) > 0.0001:
		return "wallet %.3f, receipts %.3f" % [wallet, paid]
	return ""



## Play on until all four are sold, each at a fair price, with the audit after every op.
func drain() -> String:
	if far:
		apply("X")
	for turn: int in 60:
		if scale_paid.size() + crew_paid_keys.size() >= values.size():
			break
		var steps := "TS"
		var h := holders()
		if int(h["lumi"]) > 0:
			steps = "WTS"
		elif int(h["cargo"]) > 0 and (turn % 3 == 2 or crew.bales.is_empty()):
			steps = "UTS"
		elif crew.bales.size() > 0:
			steps = "TSFH"
		elif int(h["loose"]) > 0:
			steps = "TSA" if turn < 30 else "KTSL"
		elif int(h["cargo"]) > 0:
			steps = "UTS"
		for op: String in steps.split(""):
			apply(op)
			var bad := audit()
			if bad != "":
				return "drain turn %d %s: %s" % [turn, op, bad]
	var per := ledger()
	var sf: float = yard.depot.sell_factor()
	var tm: float = Hub.trade_mult()
	for i: int in values.size():
		var w: Array = per[i]
		if w.size() != 1 or not str(w[0]).ends_with("_paid"):
			return "bale %.0f never sold: %s" % [values[i], str(w)]
	for v: float in scale_paid:
		var r: float = values[_key(v)]
		if absf(v - r * sf) > 1e-4:
			return "scale paid %.3f for bale %.0f (fair %.3f)" % [v, r, r * sf]
	return ""


static func run2(p_host: Node, trace: String) -> String:
	var world := new(p_host)
	var bad: String = world.audit()
	if bad != "":
		world.close()
		return "start: " + bad
	for i: int in trace.length():
		world.apply(trace[i])
		bad = world.audit()
		if bad != "":
			world.close()
			return "after %s (step %d): %s" % [trace[i], i + 1, bad]
	bad = world.drain()
	world.close()
	return bad
