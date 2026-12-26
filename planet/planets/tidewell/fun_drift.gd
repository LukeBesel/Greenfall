extends "res://planet/planets/tidewell/fun_part.gd"
## Things nobody expects drift past an island: a fleet of rubber ducks, a piano, a door that knocks.
## One every eight to fifteen minutes, never the same twice in a row, all of them before any again.
## They only pass: nothing waits, nothing is lost by not looking. One comes only while nobody else has the
## moment, keeps out of the way of the mail boat and the races, and leaves before a storm.
##
## start(kind) sends one past Lumi and end() takes it away; choosing the time and the kind (poll,
## _pick) is apart from that, so that a shared event system can do the choosing instead.
## The kinds: fun_drift.json (numbers, words), fun_drift_props.gd (looks), fun_drift_acts.gd (what
## they do), fun_drift_thing.gd (how they move), fun_drift_way.gd (where), fun_drift_sea.gd (the sea itself).
## Saved: mine() = {"t": seconds on Tidewell, "next": when the next one comes, "seen": [id, newest
## last], "said": [id], "notes": {id: read}}. One that is passing is not saved.

const IN_THE_GAME: bool = true

signal started(kind: String)
signal ended(kind: String)

const Thing := preload("res://planet/planets/tidewell/fun_drift_thing.gd")
const Props := preload("res://planet/planets/tidewell/fun_drift_props.gd")
const Way := preload("res://planet/planets/tidewell/fun_drift_way.gd")
const Sea := preload("res://planet/planets/tidewell/fun_drift_sea.gd")
const PATH: String = "res://planet/planets/tidewell/fun_drift.json"
const LOST_M: float = 480.0  # Lumi has gone somewhere else
const SEEN_S: float = 2.0    # looked at so long before anybody remarks on it
const STORM_S: float = 45.0  # a storm comes up, or a chapter wants the sea for itself: gone after so long at the latest

var cfg: Dictionary = {}
var now: Node3D  # the one that is passing, null when none is
var looking: bool = false
var _seen_s: float = 0.0
var _shore: Vector3 = Vector3.ZERO  # the check's own


func _init() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func kinds() -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in cfg["kinds"]:
		out.append(str(r["id"]))
	return out


func row_of(kind: String) -> Dictionary:
	for r: Dictionary in cfg["kinds"]:
		if r["id"] == kind:
			return r
	return {}


# --- One passes -----------------------------------------------------------------------------------

## Sends one past Lumi. false when there is one already, somebody else has the moment or the sea has no
## room here. Await it.
func start(kind: String) -> bool:
	var row: Dictionary = row_of(kind)
	if row.is_empty() or now != null or looking or not _free_now():
		return false
	looking = true
	var from: int = fun.site()
	if kind == "ducks":
		await AssetLib.lite_ahead("rubber_duck_toy", 4000)
		await AssetLib.lite_ahead("rubber_duck_toy", 320)
	var finder := Way.new()
	finder.setup(fun)
	var way := PackedVector3Array()
	for see: float in cfg["see_m"]:
		way = await finder.find(fun.lumi.global_position, cfg["near_m"], cfg["best_m"], see)
		if not way.is_empty():
			break
	var prop: Node3D = await Props.build(kind, true) if not way.is_empty() else null
	looking = false
	if prop == null:
		return false
	if fun.site() != from or not _free_now():  # he has left, or somebody has the moment by now
		prop.free()
		return false
	now = Thing.new()
	now.setup(fun, row, cfg, way, prop)
	now.site = from
	now.gone.connect(end)
	_seen_s = 0.0
	add_child(now)
	started.emit(kind)
	return true


## Gone at once: call it when nobody can see it. send_off() lets it leave by itself.
func end() -> void:
	if now == null:
		return
	var kind: String = now.kind
	now.queue_free()
	now = null
	ended.emit(kind)


func send_off() -> void:
	if now != null:
		now.leave()


# --- When and which -------------------------------------------------------------------------------

func poll(dt: float) -> void:
	var s: Dictionary = mine()
	s["t"] = float(s.get("t", 0.0)) + dt
	if not s.has("next"):
		s["next"] = float(s["t"]) + randf_range(cfg["first_s"][0], cfg["first_s"][1])
	if now != null:
		if fun.near_m(now.global_position) > LOST_M:
			end()
			return
		if not now.leaving and (fun.chapter() in Fun.HUSHED or Sea.storm(fun)):
			now.leave(STORM_S)
		_remark(dt)
		return
	if not looking and float(s["t"]) >= float(s["next"]) and _free_now() and _in_sight():
		_send_next()


## Lumi is on foot on an island, nobody else has the moment and no storm is on.
func _free_now() -> bool:
	return fun.site() >= 0 and not fun.aboard() and fun.may_begin() and not Sea.storm(fun)


## From the middle of some islands no sea is seen: there one comes only while he is at the water himself.
func _in_sight() -> bool:
	if not (cfg["inland"] as Array).any(func(at: Variant) -> bool: return int(at) == fun.site()):
		return true
	var grid: SphereGrid = fun.field.grid
	for c: int in grid.cells_within(fun.lumi.global_position.normalized(), float(cfg["shore_m"])):
		if fun.roomy_sea(grid.centers[c]):
			return true
	return false


func _send_next() -> void:
	var s: Dictionary = mine()
	var kind: String = _pick()
	s["next"] = float(s["t"]) + float(cfg["retry_s"])
	if await start(kind):
		s = mine()
		s["next"] = float(s["t"]) + randf_range(cfg["gap_s"][0], cfg["gap_s"][1])
		var seen: Array = s.get("seen", [])
		seen.erase(kind)
		seen.append(kind)
		s["seen"] = seen


## One he has not had yet; when he has had them all, one of the older half.
func _pick() -> String:
	var seen: Array = mine().get("seen", [])
	var fresh: Array = kinds().filter(func(k: String) -> bool: return not seen.has(k))
	if fresh.is_empty():
		var known: Array = seen.filter(func(k: Variant) -> bool: return not row_of(str(k)).is_empty())
		@warning_ignore("integer_division")
		fresh = known.slice(0, maxi(known.size() / 2, 1))
	return str(fresh.pick_random())


func came(site: int) -> void:
	if now != null and site >= 0 and site != now.site:
		end()


## He may follow one out to sea on foot; a flight leaves it behind.
func left(_site: int) -> void:
	var hop: Node = fun.purpose.sites.hop
	if now != null and hop != null and bool(hop.get("flying")):
		end()


# --- Words ----------------------------------------------------------------------------------------

## The first time one is seen, one of the two says something. If the moment is not free it waits.
func _remark(dt: float) -> void:
	var said: Array = mine().get("said", [])
	if said.has(now.kind) or now.leaving or now.under or not now.seen(24.0, 112.0) or bool(now.acts.get("_down")):
		return
	_seen_s += dt
	var who: String = str(now.row["who"])
	if _seen_s < SEEN_S or not fun.may_speak() or (who == "juno" and not Glim.is_found()):
		return
	if fun.chat("drift_" + str(now.kind), [{who: str(now.row["line"])}]):
		said.append(now.kind)
		mine()["said"] = said


func notes_left(kind: String) -> int:
	return (row_of(kind)["notes"] as Array).size() - int((mine().get("notes", {}) as Dictionary).get(kind, 0))


## The next of a kind's short notes; after the last one they start again.
func next_note(kind: String) -> void:
	var read: Dictionary = mine().get("notes", {})
	var n: int = int(read.get(kind, 0))
	var all: Array = row_of(kind)["notes"]
	fun.note(tr(str(all[n % all.size()])))
	read[kind] = n + 1
	mine()["notes"] = read


# --- The check ------------------------------------------------------------------------------------

func demo(p: Node) -> void:
	if p.resuming():
		var s: Dictionary = mine()
		p.say("seen %s, said %s, notes %s kept" % [s.get("seen"), s.get("said"), s.get("notes")], (s.get("seen", []) as Array).size() == 1 and int((s.get("notes", {}) as Dictionary).get("lefts", 0)) == 1)
		p.say("the clock runs on (%.0f, next %.0f)" % [float(s["t"]), float(s["next"])], float(s["next"]) > float(s["t"]) + 300.0)
		p.say("nothing passes after the load", now == null)
		var last: String = str(s["seen"][-1])
		s["next"] = 0.0
		p.say("the next one comes", await p.until(func() -> bool: return now != null, 60.0))
		p.say("and is another one (%s after %s)" % [now.kind if now != null else "none", last], now != null and now.kind != last)
		return
	print("[tw-fun] radius %.0f m" % fun.field.terrain.R)
	_check_pick(p)
	if DevHooks.get_s("drift-ways", "") == "all":
		await _check_ways()
		return
	await p.fly(int(DevHooks.get_f("drift-site", 1)))
	Glim.set_found(true)
	print("[tw-fun] hexes %.0f m, Juno %s" % [fun.field.hex_size, GlimDirector.of(fun.world) != null])
	p.say("a place by the sea", await _to_shore())
	if DevHooks.has("drift-ways"):
		_check_near()
	var only: String = DevHooks.get_s("drift-only", "")
	for kind: String in kinds():
		if only == "" or kind in only.split(","):
			await _show(p, kind)
	# The clock's own way: due, sent, and booked.
	mine().erase("seen")
	mine()["next"] = 0.0
	p.say("one comes when it is due", await p.until(func() -> bool: return now != null and not (mine().get("seen", []) as Array).is_empty(), 60.0))
	p.say("booked %s, next in %.0f s" % [mine().get("seen"), float(mine()["next"]) - float(mine()["t"])], float(mine()["next"]) - float(mine()["t"]) >= 470.0)
	if DevHooks.has("tw-fun-save"):
		p.save_and_quit()
		return
	p.say("the props can be looked at alone", Props.board().all(func(e: Array) -> bool: return e[0] is Node3D))
	await p.fly(0)
	p.say("gone after a flight", now == null and get_child_count() == 0)


## Lumi to the water's edge, where something can pass.
func _to_shore() -> bool:
	var finder := Way.new()
	finder.setup(fun)
	var shore: Array = Array(fun.field.grid.cells_within(fun.pad(fun.site()).normalized(), 190.0)).filter(func(c: int) -> bool:
		return not fun.field.is_water(c) and fun.by_water(c))
	for c: int in shore:
		if not (await finder.find(fun.field.hex_center(c), cfg["near_m"], cfg["best_m"], cfg["see_m"][0])).is_empty():
			_shore = fun.in_hex(c, true) + fun.field.hex_center(c).normalized() * 1.2
			fun.lumi.global_position = _shore
			fun.lumi.sphere_motor.hv = Vector3.ZERO
			await get_tree().create_timer(2.0).timeout
			return true
	return false


func _check_pick(p: Node) -> void:
	var was: Variant = mine().get("seen", [])
	var seen: Array = []
	var twice: bool = false
	for k: int in 200:
		mine()["seen"] = seen
		var kind: String = _pick()
		twice = twice or (not seen.is_empty() and seen[-1] == kind)
		seen.erase(kind)
		seen.append(kind)
		if k == kinds().size() - 1:
			p.say("all %d kinds before any again" % kinds().size(), seen.size() == kinds().size())
	p.say("never twice in a row in 200", not twice)
	mine()["seen"] = was


func _show(p: Node, kind: String) -> void:
	var t0: int = Time.get_ticks_msec()
	var tries: int = 1
	while not await start(kind):  # the clock tries again too, every retry_s
		tries += 1
		if tries > 5:
			p.say("%s: starts" % kind, false)
			return
		await p.until(_free_now, 30.0)
	var near: float = INF
	var near_at: float = 0.0
	var dry: int = 0
	var at: float = 0.0
	while at < now.length:
		var dir: Vector3 = now.dir_at(at)
		dry += 0 if fun.field.is_water(fun.field.grid.cell_at_exact(dir)) else 1
		var far: float = fun.near_m(fun.sea_top(dir))
		if far < near:
			near = far
			near_at = at
		at += 2.0
	var first: float = fun.near_m(fun.sea_top(now.dir_at(0.0)))
	p.say("%s: way %.0f m, starts %.0f m off, passes at %.0f m, dry %d, found in %d ms" % [kind, now.length, first, near, dry, Time.get_ticks_msec() - t0], dry == 0 and near >= 28.0 and near <= 92.0 and first > 150.0)
	await p.seconds(0.5)
	p.look_at_(now.global_position)
	if kind in ["ducks", "bath"]:
		await p.pic(kind + "_start")
	now.m = maxf(near_at - 12.0, 0.0)
	now.set("_speed", 1.5)
	await p.seconds(0.6)
	now.set("_face", Vector3.ZERO)
	p.look_at_(now.global_position)
	fun.set("_quiet_until", 0.0)
	var said: bool = await p.until(func() -> bool:
		p.look_at_(now.global_position)
		return (mine().get("said", []) as Array).has(kind), 40.0)
	p.say("%s: somebody remarks on it" % kind, said)
	if not said:
		var bar: Subtitles = Subtitles.current
		print("[tw-fun]   seen %s, ease %s, may %s, bar %s, juno %s" % [now.seen(24.0, 112.0), fun.at_ease(), fun.may_speak(), is_instance_valid(bar) and bar.needs_bar(), Glim.is_found()])
	await p.seconds(0.8)
	await p.pic(kind + "_passes")
	if kind == "vending":
		p.say("vending: no can while Lumi is inland, or he is at the shore", not now.acts.log_.has("let go") or bool(now.acts.call("_at_shore")))
	# Out to it.
	fun.lumi.global_position = fun.sea_top(now.global_position.normalized()) + (fun.lumi.global_position - now.global_position).normalized() * 3.6 + now.global_position.normalized()
	p.look_at_(now.global_position)
	if kind == "submarine":
		await p.until(func() -> bool: return not now.acts.get("_down") and float(now.acts.lift) > -0.1, 20.0)
	await p.seconds(1.0)
	fun.lumi.global_position = now.global_position + (fun.lumi.global_position - now.global_position).normalized() * 3.4
	await p.seconds(0.3)
	var side: Vector3 = now.global_basis.z * 5.2 + now.global_basis.x * 3.4 + now.global_position.normalized() * 2.6
	await p.pic(kind + "_near", now.global_position + now.global_position.normalized() * 1.5, now.global_position + side * (1.5 if kind in ["ducks", "deckchairs", "lights"] else 1.0))
	var words: String = p.prompt()
	p.say("%s: E says '%s'" % [kind, words], words.ends_with(tr(str(now.row["use"]))))
	await p.press()
	await p.seconds(3.6)
	await p.pic(kind + "_used", now.global_position + now.global_position.normalized() * 1.5, now.global_position + side * (1.5 if kind in ["ducks", "deckchairs", "lights"] else 1.0))
	await p.seconds(3.0)
	p.say("%s: %s" % [kind, now.acts.log_], now.acts.used == 1)
	if kind == "vending":
		p.say("vending: the can reaches him", await p.until(func() -> bool: return now.acts.log_.has("can"), 25.0))
	fun.lumi.global_position = _shore
	await p.seconds(1.0)
	if kind == "door":
		p.say("door: knocks by itself", await p.until(func() -> bool: return now.acts.log_.has("knock"), 40.0) if fun.near_m(now.global_position) < 95.0 else true)
	now.m = now.length - 1.0
	p.say("%s: leaves cleanly" % kind, await p.until(func() -> bool: return now == null, 20.0))
	await p.seconds(0.2)
	p.say("%s: nothing left behind" % kind, get_child_count() == 0)


## How many shore places of each island see something pass, per distance it comes from.
func _check_ways() -> void:
	for site: int in 12:
		var from: Vector3 = fun.pad(site)
		var shore: Array[int] = []
		var water: Dictionary = {"wet": 0, "open": 0, "free": 0}
		var finder := Way.new()
		finder.setup(fun)
		var nearest: float = INF
		for c: int in fun.field.grid.cells_within(from.normalized(), 340.0):
			var m: float = fun.field.hex_center(c).distance_to(from)
			if fun.field.is_water(c):
				water["wet"] += 1
				if finder.call("_open", fun.field.grid.centers[c], Way.BANK_M):
					water["open"] += 1
					if not finder.call("_in_the_way", fun.field.grid.centers[c]):
						water["free"] += 1
						nearest = minf(nearest, m)
			elif fun.by_water(c):
				shore.append(c)
		shore.shuffle()
		var got: Array[int] = [0, 0, 0, 0]
		var first_m: float = INF
		var t0: int = Time.get_ticks_msec()
		for c: int in shore.slice(0, 24):
			var k: int = 0
			for see: float in cfg["see_m"]:
				if not (await finder.find(fun.field.hex_center(c), cfg["near_m"], cfg["best_m"], see)).is_empty():
					first_m = minf(first_m, fun.field.hex_center(c).distance_to(from))
					break
				k += 1
			got[k] += 1
		print("[tw-fun] site %d: shore %d, water %s, nearest free %.0f m; found at see_m[0..2]/none %s, nearest %.0f m from the pad, in %d ms" % [site, shore.size(), water, nearest, got, first_m, Time.get_ticks_msec() - t0])


## What keeps things from passing nearer to where Lumi stands.
func _check_near() -> void:
	var finder := Way.new()
	finder.setup(fun)
	var me: Vector3 = fun.lumi.global_position.normalized()
	var frame: Basis = SphereGrid.frame(me)
	for m: float in [20.0, 30.0, 40.0, 50.0, 60.0, 75.0, 90.0]:
		var line: String = ""
		var what: Dictionary = {}
		for k: int in 32:
			var a: float = TAU * k / 32.0
			var dir: Vector3 = (me * finder.radius + (frame.x * cos(a) + frame.z * sin(a)) * m).normalized()
			var c: int = fun.field.grid.cell_at_exact(dir)
			if fun.field.is_water(c) and finder.call("_built_on", fun.field.grid.centers[c]):
				for hit: Dictionary in fun.get_world_3d().direct_space_state.intersect_shape(finder.get("_box"), 6):
					var n: Node3D = hit["collider"]
					what["%s/%s %d" % [n.get_parent().name, n.name, (n as CollisionObject3D).collision_layer]] = snappedf(n.global_position.length() - fun.sea_top(dir).length(), 0.1)
			line += "L" if not fun.field.is_water(c) else "b" if not finder.call("_sea_cell", c) else "s" if finder.call("_in_the_way", dir) else "." if finder.call("_open", dir, Way.BANK_M) else "e"
		print("[tw-fun] %2.0f m: %s   (L land, b base, s something stands there, e edge, . free) %s" % [m, line, what])
