extends "res://tools/fable/f041/bale_race.gd"
## F043 harness: two piles of bales 140 m apart, more than the bale view can show at
## once, while Lumi jumps between them faster than the view syncs. Every bale carries
## its own value as a tag, so a duplicate or a lost bale is named.
##
## Ops on top of the F041 ones (F H U L T S A R):
##   a b  Lumi is at pile A (by the scale) / pile B, 150 m away
##   m    Lumi is between the piles (both in the 110-140 m band)
##   x    Lumi is 400 m away (everything is a record)
##   Z    adopt_loose() with half the rest time (an adoption a transition interrupts)
##   W    Lumi sells his stack on the scale and returns to where he stood

const SITE_OPS := "abmxabmxSSAZLTFHUWR"
const PILE := 45  # per pile: 90 bales against SphereBales.MAX_CUBES = 60
const SPOT := {"a": 20.0, "b": 150.0, "m": 85.0, "x": 400.0}

var at := "a"
var tags: Dictionary = {}
var paid := 0


func _init(p_host: Node) -> void:
	super(p_host, "none")
	for pile: int in 2:
		for i: int in PILE:
			var metres := (9.0 if pile == 0 else 150.0) + 0.5 * i
			var tag := 100.0 + pile * PILE + i
			tags[tag] = true
			if i % 5 == 4:  # Lumi's own, not adopted yet
				_cube_at(metres, tag)
			else:
				crew._bale_seq += 1
				var d := _point(metres)
				crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": _grid.cell_at(d), "value": tag, "units": 10.0, "claimed": ""})
				if i % 5 == 3:  # Lumi's own, adopted earlier
					crew.bales[-1]["raw"] = tag
	_go("a")
	view.sync()


func _cube_at(metres: float, tag: float) -> void:
	var cube := JunkCube.create(BigNum.from_float(tag), SphereBales.bale_info(12.0))
	yard.add_cube(cube)
	var d := _point(metres)
	cube.global_position = crew.surface.ground(d) + d * 0.3
	cube._park(true)


func _go(where: String) -> void:
	at = where
	# Half a metre to the side of the row, so E has a nearest bale.
	var d := _point(SPOT[where] + 0.25)
	player.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))


func apply(op: String) -> void:
	match op:
		"a", "b", "m", "x":
			_go(op)
		"U":
			# A driver on its way to a bale holds that bale's claim; the crew
			# sends it home itself. Forcing the unload here would leak the claim.
			if str(driver["mode"]) != "to_bale":
				super(op)
		"Z":
			view.adopt_loose(SphereBales.ADOPT_REST_S * 0.5)
		"W":
			var back := at
			var d := _grid.centers[HOME]
			player.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))
			yard.depot._feed_timer = 0.0
			yard.depot._physics_process(1.0 / 60.0)
			_go(back)
		"R":
			paid += yard.depot.cashed
			super("R")
			_go(at)
			view.sync()
		_:
			super(op)


func sold() -> int:
	return paid + yard.depot.cashed


## Tag of everything held, with where it is held. A tag twice is a duplicate.
func held() -> Array:
	var out: Array = []
	var ids: Dictionary = {}
	for b: Dictionary in crew.bales:
		ids[int(b["id"])] = true
		if view.still_owned(int(b["id"])):
			out.append([float(b.get("raw", b["value"])), "record"])
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.is_queued_for_deletion() and (not c.carried or c.has_meta(Patch.DROP_POSE)):
			out.append([c.value.to_float(), "loose"])
	for n: Node in view.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.carried and not c.is_queued_for_deletion() and not ids.has(view._cubes.find_key(c)):
			out.append([c.value.to_float(), "orphan"])
	for c: JunkCube in player.carried:
		out.append([c.value.to_float(), "lumi"])
	var cargo: Array = driver["carry"]
	var manual: Dictionary = driver.get("manual_raw", {})
	for k: int in cargo.size():
		out.append([float(manual.get(str(k), cargo[k])), "cargo"])
	return out


func audit() -> String:
	var seen: Dictionary = {}
	var list := held()
	for h: Array in list:
		var tag := snappedf(float(h[0]), 0.001)
		if not tags.has(tag):
			return "unknown bale %s (%s)" % [tag, h[1]]
		if seen.has(tag):
			return "bale %s held twice: %s and %s" % [tag, seen[tag], h[1]]
		seen[tag] = h[1]
		if h[1] == "orphan":
			return "bale %s is a cube with no record" % tag
	if list.size() + sold() != tags.size():
		return "%d held + %d sold of %d" % [list.size(), sold(), tags.size()]
	var saved := saved_count(snapshot())
	if saved + sold() != tags.size():
		return "a save here holds %d + %d sold of %d" % [saved, sold(), tags.size()]
	# The view itself: every shown cube is a different body.
	var bodies: Dictionary = {}
	for id: int in view._cubes:
		var c: Variant = view._cubes[id]
		if is_instance_valid(c):
			if bodies.has(c):
				return "records %d and %d show the same cube" % [bodies[c], id]
			bodies[c] = id
	return ""


## Nothing is stranded: Lumi visits both piles until the haulers own every loose bale,
## then the driver empties both piles.
func drain() -> String:
	for op: String in "TSWT".split(""):
		apply(op)
	for visit: String in "abab".split(""):
		for op: String in [visit, "S", "A", "S"]:
			apply(op)
	apply("x")
	apply("S")
	var bad := audit()
	if bad != "":
		return "drain: " + bad
	for trip: int in tags.size() + 4:
		if sold() == tags.size():
			break
		var before := sold()
		for pick: int in 12:
			apply("F")
			if str(driver["mode"]) != "to_bale":
				break
			apply("H")
		apply("U")
		if sold() == before:
			break
	bad = audit()
	if bad != "":
		return "drain: " + bad
	if sold() != tags.size():
		var left: Dictionary = {}
		for h: Array in held():
			left[h[1]] = int(left.get(h[1], 0)) + 1
		return "stranded: %d of %d sold, left %s" % [sold(), tags.size(), str(left)]
	return ""


static func run_sites(p_host: Node, trace: String) -> String:
	var world := new(p_host)
	var bad := world.audit()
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
