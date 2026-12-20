extends RefCounted
## [O239 copy] Verbatim from fable/verdance-F036-96cf7d7 @ b709506e except res:// paths.
## [F036] Counterexample search: can work the home crew cannot reach (the east bank while the
## Wend bridge is down) take anything from the work it can reach?
##
## One seeded scenario is played twice on the real SphereCrew over the real Bellford ground: once
## with only the reachable west-bank work (the control) and once with unreachable extras on top
## (east junk, east bales, an east paint order, robots saved on the east bank, a Continue halfway).
## The extras may not change what the west crew does:
##   claim    a west robot's job or bale lies on the east bank
##   starve   a free west robot sits idle 8 s while a reachable job nobody holds is waiting
##   late     the west work ends later than the control allows (15% + 20 s)
##   unpaid   reachable cargo never reached the scale by the end
##   ledger   the scale paid something other than the delivered values, or east work changed
##   lost     a stranded robot's load changed before the repair, or was not paid once after it

const Fixture := preload("res://tools/opus/o239/f036/bank_fixture.gd")

const STEP_S := 0.5
const LIMIT_S := 1500.0
const STARVE_S := 8.0
const EXTRAS: Array[String] = ["east_junk", "east_bales", "east_paint", "east_cleaner", "east_driver", "east_loaded", "reload", "west_done"]

var fx: Fixture
var parent: Node
var kind: GDScript


func _init(p_fx: Fixture, p_parent: Node, p_kind: GDScript = null) -> void:
	fx = p_fx
	parent = p_parent
	kind = p_kind


## The west-bank setup of a seed, the same for the control and the loaded run.
func plan(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var west := fx.bank_cells(false)
	var east := fx.bank_cells(true)
	var near: Array[int] = []
	for c: int in west:
		if fx.globe.grid.distance_m(c, fx.home) < 230.0 and c != fx.home:
			near.append(c)
	var out := {"seed": seed_value, "cleaners": [], "drivers": [], "west_junk": [], "west_bales": [],
		"east_junk": [], "east_bales": [], "east_paint": [], "east_units": [], "reload_at": 0.0}
	for i: int in rng.randi_range(1, 3):
		out.cleaners.append(near[rng.randi() % near.size()])
	for i: int in rng.randi_range(1, 2):
		out.drivers.append(near[rng.randi() % near.size()])
	for i: int in rng.randi_range(2, 6):
		out.west_junk.append(near[rng.randi() % near.size()])
	for i: int in rng.randi_range(1, 6):
		out.west_bales.append([near[rng.randi() % near.size()], 4.0 + float(rng.randi() % 9)])
	for i: int in rng.randi_range(3, 10):
		out.east_junk.append(east[rng.randi() % east.size()])
	for i: int in rng.randi_range(2, 8):
		out.east_bales.append([east[rng.randi() % east.size()], 20.0 + float(rng.randi() % 9), rng.randf() < 0.4])
	var brush := east[rng.randi() % east.size()]
	for c: int in fx.globe.grid.cells_around(brush, 1):
		if fx.dry(c) and fx.town.east_cells.has(c):
			out.east_paint.append(c)
	out.east_spots = [east[rng.randi() % east.size()], east[rng.randi() % east.size()], east[rng.randi() % east.size()]]
	out.reload_at = rng.randf_range(10.0, 90.0)
	out.carry = [30.0 + float(rng.randi() % 9)]
	return out


## Plays one run. `extras` names the unreachable additions (EXTRAS); `repair_at` > 0 fixes the
## bridge at that second (after the west verdict is taken) to see the stranded load paid once.
func play(p: Dictionary, extras: Array, repair_at: float = 0.0) -> Dictionary:
	var grid := fx.globe.grid
	var cells := fx.globe.cells
	cells.junk.fill(0.0)
	cells.state = fx.globe.planet.state.duplicate()
	fx.town.shares = {"west": 0.25 if "west_done" in extras else 0.0, "east": 0.0}
	GameState.flags.erase(Bellford.FLAG_FIXED)
	seed(int(p.seed))
	var crew := fx.crew(parent, kind)
	for c: int in p.west_junk:
		cells.state[c] = 0
		cells.junk[c] = 0.15
	if "east_junk" in extras:
		for c: int in p.east_junk:
			cells.state[c] = 0
			cells.junk[c] = 0.15
	var owed := 0.0
	var west_bale_cells := {}
	var id := 0
	for b: Array in p.west_bales:
		id += 1
		crew.bales.append({"id": id, "cell": b[0], "dir": grid.centers[b[0]], "value": b[1], "units": 1.0, "claimed": ""})
		owed += float(b[1])
	if "east_bales" in extras:
		for b: Array in p.east_bales:
			id += 1
			crew.bales.append({"id": id, "cell": b[0], "dir": grid.centers[b[0]], "value": b[1], "units": 1.0, "claimed": ""})
			if b[2]:
				crew.bales[-1]["raw"] = b[1]
	crew._bale_seq = id
	# Stranded robots are hired first: they think first every tick, the worst case for the rest.
	var stranded: Array[String] = []
	if "east_cleaner" in extras:
		stranded.append(str(crew.spawn("scoopie", 0, p.east_spots[0], fx.home)["name"]))
	if "east_driver" in extras:
		stranded.append(str(crew.spawn("haulbug", 0, p.east_spots[1], fx.home)["name"]))
	if "east_loaded" in extras:
		var u := crew.spawn("haulbug", 0, p.east_spots[2], fx.home)
		u["carry"] = (p.carry as Array).duplicate()
		stranded.append(str(u["name"]))
	for c: int in p.cleaners:
		crew.spawn("scoopie", 0, c, fx.home)
	for c: int in p.drivers:
		crew.spawn("haulbug", 0, c, fx.home)
	if "east_paint" in extras:
		for c: int in p.east_paint:
			if cells.is_dirty(c):
				crew.set_zone_cell("clean", c, true)
	var east_bales0 := _east_bales(crew)
	var east_junk0 := _east_junk()
	var faults: Array[String] = []
	var t := 0.0
	var done_at := -1.0
	var starving := {}
	var reloaded := "reload" not in extras
	while t < LIMIT_S:
		crew.run_far(STEP_S, STEP_S)
		t += STEP_S
		if not reloaded and t >= float(p.reload_at):
			reloaded = true
			# Continue: only what the save keeps comes back.
			crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
		var west_open := _west_open(crew)
		for u: Dictionary in crew.units:
			var who := str(u["name"])
			if stranded.has(who):
				continue
			var job := int(u["job"])
			var bi := crew._bale_index(int(u["bale"]))
			if (job >= 0 and crew.crossing.east.has(job)) or (bi >= 0 and crew.crossing.east.has(int(crew.bales[bi]["cell"]))):
				_note(faults, "claim %s at %.1f s" % [who, t])
			var wants: bool = (u["role"] == "haul" and west_open.bales > 0) or (u["role"] == "clean" and west_open.junk > 0)
			if u["mode"] == "idle" and wants:
				starving[who] = float(starving.get(who, 0.0)) + STEP_S
				if float(starving[who]) == STARVE_S:
					_note(faults, "starve %s (%s) from %.1f s" % [who, u["idle"], t - STARVE_S])
			else:
				starving.erase(who)
		if done_at < 0.0 and _west_done(crew, stranded):
			done_at = t
			break
	var paid := crew.cashed / Hub.trade_mult()
	var out := {"done_at": done_at, "paid": paid, "owed": owed, "faults": faults}
	if done_at < 0.0:
		_note(faults, "unpaid: %d reachable bales and %d reachable hexes left at %d s" % [_west_open(crew).bales, _west_open(crew).junk, int(LIMIT_S)])
	if _east_bales(crew) != east_bales0 or _east_junk() != east_junk0:
		_note(faults, "ledger: east work changed with the bridge down")
	for u: Dictionary in crew.units:
		if stranded.has(str(u["name"])) and u["role"] == "haul" and "east_loaded" in extras and not (u["carry"] as Array).is_empty():
			if u["carry"] != p.carry:
				_note(faults, "lost: stranded load is %s, was %s" % [u["carry"], p.carry])
	if repair_at > 0.0 and "east_loaded" in extras:
		var before := crew.cashed
		GameState.flags[Bellford.FLAG_FIXED] = true
		crew.run_far(repair_at, STEP_S)
		var carried := 0.0
		for v: float in p.carry:
			carried += v
		out["repair_paid"] = (crew.cashed - before) / Hub.trade_mult()
		out["repair_min"] = carried
	crew.free()
	GameState.flags.erase(Bellford.FLAG_FIXED)
	return out


## Control and loaded run of one seed. "faults" is empty when the extras changed nothing.
func compare(seed_value: int, extras: Array = EXTRAS) -> Dictionary:
	var p := plan(seed_value)
	var base_extras: Array = ["west_done"] if "west_done" in extras else []
	var control := play(p, base_extras)
	var loaded := play(p, extras)
	var faults: Array[String] = (loaded.faults as Array[String]).duplicate()
	if float(control.done_at) > 0.0 and float(loaded.done_at) > float(control.done_at) * 1.15 + 20.0:
		_note(faults, "late: %.0f s, control %.0f s" % [loaded.done_at, control.done_at])
	if float(control.done_at) > 0.0 and float(loaded.done_at) > 0.0 and absf(float(loaded.paid) - float(control.paid)) > 0.001:
		_note(faults, "ledger: paid %.2f, control %.2f" % [loaded.paid, control.paid])
	return {"seed": seed_value, "control": control, "loaded": loaded, "faults": faults}


## The smallest set of extras that still fails for this seed (one-at-a-time removal).
func minimize(seed_value: int, extras: Array = EXTRAS) -> Array:
	var keep: Array = extras.duplicate()
	for e: String in extras:
		var trial: Array = keep.duplicate()
		trial.erase(e)
		if not (compare(seed_value, trial).faults as Array).is_empty():
			keep = trial
	return keep


func _note(faults: Array[String], line: String) -> void:
	var kind_of := line.get_slice(" ", 0)
	for f: String in faults:
		if f.begins_with(kind_of):
			return  # the first of each kind is the trace's start
	faults.append(line)


func _west_open(crew: SphereCrew) -> Dictionary:
	var n := 0
	for b: Dictionary in crew.bales:
		var c := int(b["cell"])
		if str(b["claimed"]) == "" and not crew.crossing.east.has(c) and crew.haul_land(fx.home, crew.land_cell(c)).has(crew.land_cell(c)):
			n += 1
	var junk := 0
	for c: int in fx.town.west_cells:
		if fx.globe.cells.is_dirty(c) and not crew.is_claimed(c):
			junk += 1
	return {"bales": n, "junk": junk}


func _west_done(crew: SphereCrew, stranded: Array[String]) -> bool:
	for c: int in fx.town.west_cells:
		if fx.globe.cells.is_dirty(c):
			return false
	for b: Dictionary in crew.bales:
		if not crew.crossing.east.has(int(b["cell"])):
			return false
	for u: Dictionary in crew.units:
		if stranded.has(str(u["name"])):
			continue
		if not (u["carry"] as Array).is_empty() or float(u["hopper"]) > 0.0 or u["mode"] != "idle":
			return false
	return true


func _east_bales(crew: SphereCrew) -> int:
	var n := 0
	for b: Dictionary in crew.bales:
		n += int(crew.crossing.east.has(int(b["cell"])))
	return n


func _east_junk() -> float:
	var s := 0.0
	for c: int in fx.town.east_cells:
		s += fx.globe.cells.junk[c]
	return s
