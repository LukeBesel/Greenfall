extends OchreFunPart
## Sam's eight lamp roads (OchreLampLine): 332 lamps are a long walk, so something stands at about every
## fourth. Each road has a running idea that goes on from lamp to lamp and ends in a small payoff:
##   depot > the Flats      Sam's signs and the night shift argue about how many lamps are left
##   the Flats > the spring taps; every one says the next one works. The last does
##   the spring > the dunes B shift's hats on posts look round at Lumi; one place is free
##   the dunes > the wheel  lost gloves with opinions, applause at the end
##   the dunes > Bench Cut  Sam's head counters, one too many
##   the depot > OH-7       a song laid across the road; OH-7 has the last note
##   the Flats > the mirrors rain gauges with umbrellas that never needed opening
##   the mirrors > OH-7     blank signs for Lumi to paint, and one Sam did write
## and most have a bigger thing on the way (ochre_fun_roads_big.gd). Where: ochre_fun_roads_plan.gd.
##
## They don't care about the lamps: on a road lit long ago they simply stand there. Nothing is announced and
## nothing pays. What stands there and looks round at Lumi, or rings under his wheels, always does. What begins
## something by itself (a glove waves, an umbrella opens) asks begins() first, so there is one at a time.
## Beyond NEAR_M nothing of them runs, beyond FREE_M they are not there.
## Saved in state(): "<kind><i>" what was done there, "found", "said", "helped".
## Dev: --ochre-fun=roads[:where]

const Plan := preload("res://planet/planets/ochre/fun/ochre_fun_roads_plan.gd")
const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const Rows := preload("res://planet/planets/ochre/fun/ochre_fun_roads_rows.gd")
const RowsFar := preload("res://planet/planets/ochre/fun/ochre_fun_roads_rows_far.gd")
const Big := preload("res://planet/planets/ochre/fun/ochre_fun_roads_big.gd")
const SEE_M: float = 140.0
const FREE_M: float = 200.0
const NEAR_M: float = 60.0
## Metres past the lamp, tried in this order until the ground there is free.
const PAST_M: Array[float] = [9.0, 13.0, 17.0, 21.0, 6.5, 25.0]
const BAR_GAP_M: float = 1.7
const SAY_S: float = 12.0

var spots: Array[Dictionary] = []  # {kind, i, last, road, lamp, xf, dir, [bars], ahead, node}
var _later: Array = []      # what waits to be said: [key, beats]
var _later_s: float = 0.0
var _who: int = 0           # the thing whose scene is on (its instance id), and for how long
var _scene_s: float = 0.0
var _talking: bool = false  # one of our lines is being said


# --- Where they stand --------------------------------------------------------------------------------

func plan() -> void:
	for road: Array in Plan.ROADS:
		var r: int = _road(road[0])
		if r < 0:
			continue  # the ground of an old save: other roads
		var row: Array = road[3]
		for k: int in row.size():
			_place(r, road, str(road[2]), int(row[k]), k, k == row.size() - 1)
		for kind: String in road[4]:
			_place(r, road, kind, int((road[4] as Dictionary)[kind]), 0, false)
	# Trash that was laid before this (a load beside a road) moves off.
	var late := PackedInt32Array()
	for spot: Dictionary in spots:
		if (spot["dir"] as Vector3).angle_to(all.land.focus.global_position) * all.land.terrain.R < SEE_M:
			late.append(all.land.grid.cell_at(spot["dir"]))
	if not late.is_empty():
		all.land.keep_out_late.emit(late)


func _road(ends: Vector2i) -> int:
	return all.land.road_ends.find(ends)


## The road's points in the order the story walks them, and the lamp's place among them.
func _walk(r: int, road: Array) -> PackedVector3Array:
	var line: PackedVector3Array = (all.land.roads[r] as PackedVector3Array).duplicate()
	if (road[0] as Vector2i).x != int(road[1]):
		line.reverse()
	return line


## Lamp `n` of a road (from 1) in _walk's order; -1 when the road is too short for it.
func lamp_point(r: int, road: Array, n: int) -> int:
	var size: int = (all.land.roads[r] as PackedVector3Array).size()
	var lamps: Array = range(OchreLampLine.FIRST, size - 2, OchreLampLine.EVERY)
	if n < 1 or n > lamps.size():
		return -1
	return int(lamps[n - 1]) if (road[0] as Vector2i).x == int(road[1]) else size - 1 - int(lamps[lamps.size() - n])


func _place(r: int, road: Array, kind: String, n: int, i: int, last: bool) -> void:
	var line: PackedVector3Array = _walk(r, road)
	var at: int = lamp_point(r, road, n)
	if at < 0:
		return
	var size: Array = Plan.SIZE[kind]
	# Lamps stand to one side of their road's own direction; walked backwards that is the other hand.
	var lamp_side: float = 1.0 if (road[0] as Vector2i).x == int(road[1]) else -1.0
	for hand: float in [-lamp_side, lamp_side]:
		for past: float in PAST_M:
			var m: float = at + past / OchreHinter.SEG_M
			if int(m) + 2 >= line.size():
				continue
			var p: Vector3 = line[int(m)].slerp(line[int(m) + 1], m - floorf(m))
			var on: Vector3 = (line[int(m) + 1] - line[int(m)]).slide(p).normalized()
			var side: Vector3 = p.cross(on).normalized() * hand
			var turn: float = deg_to_rad(float(size[2]))
			var xf: Transform3D = all.land._frame(all.land._off(p, side * float(size[1])), -side * cos(turn) - on * sin(turn))
			if not _free(xf, size[0]):
				continue
			var spot: Dictionary = {"kind": kind, "i": i, "last": last, "road": r, "lamp": n, "xf": xf,
				"dir": xf.origin.normalized(), "ahead": signf(on.dot(xf.basis.x)), "node": null}
			if kind == "strip":
				spot["bars"] = _bars(line, m + 1.0, (Plan.SONG[i] as Array).size())
			spots.append(spot)
			keep_free("%s%d" % [kind, i], xf, (size[0] as Vector2) * 0.5)
			return


## Where the bars of a line of the song lie: [direction, the way on].
func _bars(line: PackedVector3Array, from: float, n: int) -> Array:
	var out: Array = []
	for k: int in n:
		var m: float = minf(from + k * BAR_GAP_M / OchreHinter.SEG_M, line.size() - 1.01)
		out.append([line[int(m)].slerp(line[int(m) + 1], m - floorf(m)), (line[int(m) + 1] - line[int(m)]).normalized()])
	return out


## Dry and fairly level, off every road, clear of the camps and machines, of ground somebody else has taken (signs,
## side moments, yards) and of what stands here already.
func _free(xf: Transform3D, size: Vector2) -> bool:
	var land: OchreHinter = all.land
	var c: int = land.grid.cell_at(xf.origin)
	if land._is_shore(c):
		return false
	var lo: float = INF
	var hi: float = -INF
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var h: float = land.terrain.height((xf * Vector3(s.x * size.x * 0.5, 0, s.y * size.y * 0.5)).normalized())
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if hi - lo > 0.3 + maxf(size.x, size.y) * 0.14:
		return false
	for spot: Dictionary in spots:
		if (spot["xf"] as Transform3D).origin.distance_to(xf.origin) < 9.0:
			return false
	var nx: int = ceili(size.x / 1.5)
	var nz: int = ceili(size.y / 1.5)
	for x: int in nx + 1:
		for z: int in nz + 1:
			if land.keep_out.blocks((xf * Vector3(size.x * (float(x) / nx - 0.5), 0, size.y * (float(z) / nz - 0.5))).normalized()):
				return false
	for at: Vector3 in _lifts():
		var q: Vector3 = xf.affine_inverse() * (at * xf.origin.length())
		if absf(q.x) < size.x * 0.5 + 0.9 and absf(q.z) < size.y * 0.5 + 0.9:  # it keeps 1 m off ours
			return false
	for o: int in land.grid.cells_around(c, 1):
		for p: Vector3 in land._pts_by_cell.get(o, PackedVector3Array()):
			var w: Vector3 = xf.affine_inverse() * (p * xf.origin.length())
			if Vector2(maxf(absf(w.x) - size.x * 0.5, 0.0), maxf(absf(w.z) - size.y * 0.5, 0.0)).length() < OchreHinter.ROAD_W * 0.5 + 0.1:
				return false
		for thing: Array in land.solids(o):
			if Hinterland.rect_gap(xf, size, (thing[1] as Transform3D).orthonormalized(), thing[2]) < 1.2:
				return false
	return true


## Where the old things that want a lift wait in this save (planet/sites/road_folk_lifts.gd): directions.
static func _lifts() -> PackedVector3Array:
	var out := PackedVector3Array()
	var all_: Variant = GameState.flags.get("road_lifts")
	for one: Variant in (all_ as Dictionary).values() if all_ is Dictionary else []:
		var at: Variant = (one as Dictionary).get("at") if one is Dictionary else null
		if at is Array and (at as Array).size() == 3:
			out.append(Vector3(at[0], at[1], at[2]).normalized())
	return out


# --- While Lumi is about --------------------------------------------------------------------------------

func tick(dt: float, lumi: Vector3, _free_play: bool) -> void:
	_tend_talk(dt)
	var next: Dictionary = {}
	var best: float = SEE_M
	for spot: Dictionary in spots:
		var d: float = (spot["xf"] as Transform3D).origin.distance_to(lumi)
		var node: Thing = spot["node"]
		if node == null:
			if d < best:
				best = d
				next = spot
		elif d > FREE_M:
			node.close()
			spot["node"] = null
		elif d < NEAR_M:
			node.near(dt, node.to_local(lumi))
		else:
			node.rest()
	if not next.is_empty():  # one at a time: the first of a kind takes a few milliseconds
		show_spot(next)


func show_spot(spot: Dictionary) -> Thing:
	var t: Thing = new_thing(str(spot["kind"]))
	t.part = self
	t.spot = spot
	t.i = int(spot["i"])
	t.last = bool(spot["last"])
	add_child(t)
	t.global_transform = ground_xf(spot["dir"], (spot["xf"] as Transform3D).basis.z)
	t.make()
	spot["node"] = t
	_keep_wrecks_off(t.global_position, maxf((Plan.SIZE[spot["kind"]][0] as Vector2).length() * 0.5, 1.5))
	return t


## The big wrecks of the trash have a list of their own (as at the miners' signs).
func _keep_wrecks_off(at: Vector3, r: float) -> void:
	var s: OrbitSites = all.sites()
	var field: SphereField = s.so.globe.get("field") as SphereField if s != null and s.so != null and s.so.globe != null else null
	if field == null:
		return
	var view: Object = all.world.get("view")
	for cell: int in field.clear_piles_near(at, r):
		if view != null and view.has_method("piles_changed"):
			view.call("piles_changed", cell)


static func new_thing(kind: String) -> Thing:
	for from: GDScript in [Rows, RowsFar, Big]:
		var t: Thing = from.call("make", kind)
		if t != null:
			return t
	return null


# --- What the things ask for ------------------------------------------------------------------------------

func _list(key: String) -> Array:
	var s: Dictionary = state()
	if not s.has(key):
		s[key] = []
	return s[key]


## Said once a save, and only if nobody else is talking. What was not heard is said the next time.
func talk(key: String, beats: Array) -> void:
	if not _list("said").has(key):
		_later = [key, beats]
		_later_s = 7.0
		_try_talk()


## A line may wait a few seconds for its turn; after that the moment is over.
func _try_talk() -> void:
	var ours: bool = fun.has_turn(id)
	if _later.is_empty() or not (ours or fun.take_turn(id, SAY_S, true)):
		return
	if chat(_later[1]):
		_list("said").append(_later[0])
		_later = []
		_talking = true
		fun.hold(id, SAY_S)
	elif not ours:
		fun.end_turn(id, 0.0)


## The turn is given back when the scene is over and its line is said.
func _tend_talk(dt: float) -> void:
	if fun.has_turn(id):
		_scene_s -= dt
		var b: Banter = all.world.get_node_or_null("Banter") as Banter
		_talking = _talking and b != null and not b.playing.is_empty()
		if _scene_s <= 0.0 and not _talking:
			_who = 0
			fun.end_turn(id, OchreFun.SMALL_GAP_S)
	else:
		_who = 0
		_talking = false
	if not _later.is_empty():
		_later_s -= dt
		_try_talk()
		if _later_s <= 0.0:
			_later = []


## A thing is about to do something for `secs`. False: another one or another surprise is on. It asks again later.
func begins(who: int, secs: float) -> bool:
	if fun.has_turn(id):
		if _who != who:
			return false
		_scene_s = maxf(_scene_s, secs)
		fun.hold(id, secs + SAY_S)
		return true
	if not fun.take_small(id, secs + SAY_S):
		return false
	_who = who
	_scene_s = secs
	return true


## A race: nothing more is said. What still moves (a waving glove) stops by itself in a moment.
func cut() -> void:
	_later = []
	_talking = false
	_who = 0
	_scene_s = 0.0


func found(key: String) -> void:
	if not _list("found").has(key):
		_list("found").append(key)
		tally("roads")



# --- To look at (tools/ochre_fun_bench.gd, tools/ochre_fun_preview.gd) ---------------------------------------

## `what`: kinds with their number, "sign0,sign7,vending"; the last of a row is its payoff.
static func bench(what: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for w: String in what.split(","):
		var kind: String = w.rstrip("0123456789")
		var t: Thing = new_thing(kind)
		if t == null:
			continue
		t.i = int(w.trim_prefix(kind))
		for road: Array in Plan.ROADS:
			t.last = t.last or (road[2] == kind and t.i == (road[3] as Array).size() - 1)
		t.make()
		out.append(t)
	return out


func _named(what: String) -> Dictionary:
	for spot: Dictionary in spots:
		if what == "%s%d" % [spot["kind"], spot["i"]]:
			return spot
	return {}


func demo(p: Node, what: String) -> void:
	var demo_: RefCounted = (load("res://planet/planets/ochre/fun/ochre_fun_roads_demo.gd") as GDScript).new()
	await demo_.call("run", self, p, what)
