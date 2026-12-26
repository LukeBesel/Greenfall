extends "res://planet/planets/ochre/fun/ochre_fun_machines_acts.gd"
## Ochre's machines notice Lumi. Each has one to three small answers to what he does there: comes back
## after a long time, brings a big load, bumps into it, stands beside it, passes for the hundredth time.
## They only add something for a moment (a smoke ring, a duster on a long arm, a wheel that turns faster);
## no machine, prompt or price changes, and everything is put back. An answer has the turn of OchreFun from its
## first second to its last, so no other surprise begins over it.
##
## What he did is read from here (watch()), what a machine does about it is one act_<key>(m: Dictionary)
## in ochre_fun_machines_acts.gd that works by itself: m = {key, at, up, front, site, node}. ANSWERS says
## which machine answers what.
## Saved in state(): next {key: play time}, seen {site: play time}, visits {site: n}, said {line: true}.

## act -> [machine, what Lumi did, chance, seconds before it may happen again]
const ANSWERS: Dictionary = {
	"bin_burp": ["bin", "load", 0.7, 420.0],
	"bin_hungry": ["bin", "stand", 0.6, 600.0],
	"bench_spanner": ["bench", "bump", 1.0, 240.0],
	"bench_flag": ["bench", "visit", 1.0, 60.0],
	"bay_duster": ["bot_bay", "stand", 0.8, 540.0],
	"locker_knock": ["locker", "bump", 1.0, 240.0],
	"asleep_knock": ["asleep", "stand", 0.8, 420.0],
	"silo_pebble": ["silo", "bump", 1.0, 240.0],
	"wheel_stops": ["wheel", "back", 0.8, 900.0],
	"dome_drops": ["dome", "stand", 0.8, 600.0],
	"pump_hello": ["pump", "back", 0.8, 900.0],
	"mirrors_look": ["mirrors", "stand", 0.8, 900.0],
	"oh7_lamps": ["oh7", "back", 0.8, 900.0],
	"oh7_horn": ["oh7", "bump", 1.0, 240.0],
	"stack_ring": ["stack", "load", 0.8, 600.0],
	"mast_hello": ["mast", "back", 0.8, 900.0],
}
const MILESTONES: Array[int] = [10, 25, 50, 100, 150, 200, 300, 400, 500, 750, 1000]
const NEAR_M: float = 55.0
const BACK_S: float = 900.0      # away this long: he comes back
const BUMP_M: float = 9.0        # only this near one is his pace looked at each physics step
const STAND_S: float = 6.0
const MOST_S: float = 30.0       # longer than any answer
const GAP_S: float = 45.0        # between two answers, whatever they are
const LOAD_SHARE: float = 0.6    # of his chest at once
const LOAD_BALES: int = 4
const LANDMARKS: Array[String] = ["silo", "wheel", "dome", "pump", "mirrors", "oh7", "stack", "mast"]

var site: int = -1
var machines: Array[Dictionary] = []

var _look_t: float = 0.0
var _gap: float = 20.0
var _still: float = 0.0
var _stood: bool = false         # one answer for each time he stands still
var _was: Vector3
var _fast: float = 0.0
var _way: Vector3                # where he went while he was fast
var _bumped: bool = false
var _fill: float = 0.0
var _bales: int = 0
var _bale_t: float = 0.0
var _far: bool = true            # he was away from the workbench since the last visit
var _back: bool = false
var _warm: bool = true
var _free: bool = false


func plan() -> void:
	set_physics_process(false)
	if not EventBus.cube_cashed.is_connected(_on_bale):
		EventBus.cube_cashed.connect(_on_bale)
	var s: Dictionary = state()
	for k: String in ["next", "seen", "visits", "said"]:
		if not (s.get(k) is Dictionary):
			s[k] = {}


func _exit_tree() -> void:
	end_act()
	Props.call("drop")


static func now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func tick(dt: float, lumi: Vector3, free: bool) -> void:
	_warm = _warm and bool(Props.call("warm"))
	_free = free
	if is_instance_valid(_stage):
		_stage.process_mode = Node.PROCESS_MODE_INHERIT if free else Node.PROCESS_MODE_DISABLED
		if _stage.global_position.distance_to(lumi) > 160.0:
			end_act()
	if not free:
		_still = 0.0
		_fast = 0.0
		return
	_gap -= dt
	var here: int = base_near(lumi, NEAR_M)
	if here != site:
		_leave()
		site = here
		if site >= 0:
			_arrive()
	set_physics_process(site >= 0 and _beside_one(lumi))
	if site < 0:
		return
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 3.0
		machines = find_machines(site)
	state()["seen"][str(site)] = now()
	_watch(dt, lumi)


func _beside_one(lumi: Vector3) -> bool:
	return machines.any(func(m: Dictionary) -> bool: return (m["at"] as Vector3).distance_to(lumi) < float(m["r"]) + BUMP_M)


func _arrive() -> void:
	var s: Dictionary = state()
	var last: float = float(s["seen"].get(str(site), -1.0))
	_back = last >= 0.0 and now() - last >= BACK_S
	_look_t = 0.0
	_far = true
	_fill = _share()


func _leave() -> void:
	machines.clear()
	_bales = 0
	_stood = false


# --- What stands here --------------------------------------------------------------------------------

## The machines of a base that are built: [{key, at (its foot), r (m from there to its side), up, front,
## site, node}]. A base's landmark is "asleep" until it wakes.
func find_machines(i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var yard: FarYard = FarYard.of(all.world)
	var bin: Depot = (all.world.get("depot") as Depot) if i == 0 else (yard.depot(i) if yard != null else null)
	if bin != null and bin.is_inside_tree() and bin.standing:
		out.append(_m("bin", i, bin, bin.bin_world(), 1.7))
	var bench: Node3D = null
	var locker: Node3D = null
	if i == 0:
		var bits: Variant = all.world.get("_ruin_bits")
		if bits is Dictionary:
			bench = (bits as Dictionary).get("bench") as Node3D
		locker = all.world.get_node_or_null("LockerCabinet") as Node3D
	elif yard != null:
		bench = yard._models.get("%d:bench" % i) as Node3D
		locker = yard._models.get("%d:locker" % i) as Node3D
	if _stands(bench) and (i > 0 or Camp.bench_ok()):
		out.append(_m("bench", i, bench, bench.global_position, 1.3))
	if _stands(locker):
		out.append(_m("locker", i, locker, locker.global_position, 0.9))
	var bay: BotBay = BotBay.of(all.world, str(i))
	if _stands(bay):
		out.append(_m("bot_bay", i, bay, bay.global_position, 1.8))
	var sites: OrbitSites = all.sites()
	var lm: Dictionary = sites.purpose.landmark(i) if sites.purpose != null and can_stand(i) else {}
	if not lm.is_empty():
		var kind: String = LANDMARKS[i] if awake(i) else "asleep"
		var foot: Vector3 = ground_xf((lm["top"] as Vector3).normalized(), Vector3.UP).origin
		var r: float = {"silo": 5.2, "oh7": 7.5}.get(kind, 4.0)
		if kind == "asleep":
			foot = lm["pos"]
		var m: Dictionary = _m(kind, i, _part(i, kind), foot, r)
		m["top"] = lm["top"]
		m["console"] = lm["pos"]
		out.append(m)
	return out


func can_stand(i: int) -> bool:
	var p: SitePrefab = all.sites().sm.prefab(i)
	return p != null and p.is_built and p.is_inside_tree()


static func _stands(n: Node3D) -> bool:
	return is_instance_valid(n) and n.is_inside_tree() and n.is_visible_in_tree()


func _m(key: String, i: int, node: Node3D, at: Vector3, r: float) -> Dictionary:
	var up: Vector3 = at.normalized()
	var front: Vector3 = node.global_basis.z.slide(up).normalized() if node != null else up.cross(Vector3.RIGHT).normalized()
	return {"key": key, "site": i, "node": node, "at": at, "r": r, "up": up, "front": front}


## The moving part of a base's landmark (OchreMotion), where it has one.
func _part(i: int, kind: String) -> Node3D:
	var nm: String = {"wheel": "Wheel", "pump": "PumpWheel", "mirrors": "Mirrors", "mast": "MastCups"}.get(kind, "")
	if nm == "":
		return null
	return all.sites().sm.prefab(i).find_child(nm, true, false) as Node3D


# --- What Lumi does there ----------------------------------------------------------------------------

func _watch(dt: float, lumi: Vector3) -> void:
	# Comes back after a long time: once he is in the yard.
	if _back and base_near(lumi, 32.0) == site:
		_back = false
		_answer_all("back", lumi, 60.0)
	# Passes the workbench again.
	var bench: Dictionary = _machine("bench")
	if not bench.is_empty():
		var d: float = (bench["at"] as Vector3).distance_to(lumi)
		if d > 22.0:
			_far = true
		elif d < 6.0 and _far:
			_far = false
			var v: Dictionary = state()["visits"]
			v[str(site)] = int(v.get(str(site), 0)) + 1
			if int(v[str(site)]) in MILESTONES:
				answer("visit", bench)
	# Stands still beside one.
	_still = _still + dt if lumi.distance_to(_was) < 0.12 else 0.0
	_stood = _stood and _still > 0.0
	_was = lumi
	if _still > STAND_S and not _stood:
		_stood = true
		_answer_all("stand", lumi, 3.4)
	# Brings a big load: the chest goes empty at once, or bale after bale goes in.
	var share: float = _share()
	if _fill - share > LOAD_SHARE:
		_brought(lumi)
	_fill = share
	if _bales > 0:
		_bale_t += dt
		if _bale_t > 1.6:
			if _bales >= LOAD_BALES:
				_brought(lumi)
			_bales = 0


func _share() -> float:
	var p: Patch = fun.lumi()
	return p.compartment.ratio(p.capacity()) if p != null else 0.0


func _brought(lumi: Vector3) -> void:
	var bin: Dictionary = _machine("bin")
	if bin.is_empty() or (bin["at"] as Vector3).distance_to(lumi) > 9.0:
		return
	if not answer("load", bin) and not _machine("stack").is_empty():
		answer("load", _machine("stack"))


func _on_bale(_value: BigNum, at: Vector3) -> void:
	if site >= 0 and at.distance_to(all.land.focus.global_position) < 9.0:
		_bales += 1
		_bale_t = 0.0


## Bumps into one: he pushes on and suddenly loses his pace, with a machine where he was going.
func _physics_process(dt: float) -> void:
	var p: Patch = fun.lumi()
	if not _free or p == null or p.input == null or p.sphere_motor == null:
		return
	var pace: float = p.sphere_motor.hv.length()
	_fast = maxf(pace, _fast - dt * 8.0)
	if pace > 1.5 and pace > _fast * 0.9:
		_bumped = false
		_way = p.sphere_motor.hv / pace
	var pushes: bool = p.input.get_world_move(0.0).length() > 0.5
	if _bumped or not pushes or _fast < 1.8 or pace > _fast * 0.62:
		return
	_bumped = true
	var m: Dictionary = in_front(machines, p.global_position, _way)
	if not m.is_empty():
		answer("bump", m)


static func in_front(list: Array[Dictionary], at: Vector3, way: Vector3) -> Dictionary:
	for m: Dictionary in list:
		var to: Vector3 = ((m["at"] as Vector3) - at).slide(at.normalized())
		if to.length() < float(m["r"]) + 1.3 and to.normalized().dot(way) > 0.35:
			return m
	return {}


func _machine(key: String) -> Dictionary:
	for m: Dictionary in machines:
		if m["key"] == key:
			return m
	return {}


func _answer_all(did: String, lumi: Vector3, reach: float) -> void:
	for m: Dictionary in machines:
		var d: float = (m["at"] as Vector3).distance_to(lumi)
		if m["key"] == "mirrors":
			d = maxf(0.0, d - 24.0)  # anywhere among them
		elif m.has("console"):
			d = minf(maxf(0.0, d - float(m["r"])), (m["console"] as Vector3).distance_to(lumi))
		if d < reach and answer(did, m):
			return


# --- Whether it answers ------------------------------------------------------------------------------

## The act of this machine for what he did ("" = it has none).
static func act_for(key: String, did: String) -> String:
	for act: String in ANSWERS:
		if ANSWERS[act][0] == key and ANSWERS[act][1] == did:
			return act
	return ""


## Not every time: a chance, its own long pause and a short one after any other.
func may(act: String, r: float) -> bool:
	return _gap <= 0.0 and r < float(ANSWERS[act][2]) and now() >= float(state()["next"].get(act, 0.0))


## True: the machine answers now.
func answer(did: String, m: Dictionary) -> bool:
	var act: String = act_for(str(m["key"]), did)
	if act == "" or is_instance_valid(_stage) or fun.holder != "" or not may(act, randf()) or not fun.quiet():
		return false
	play(act, m)
	return true


func play(act: String, m: Dictionary) -> void:
	end_act()
	fun.take_turn(id, MOST_S, true)
	_gap = GAP_S
	state()["next"][act] = now() + float(ANSWERS[act][3])
	tally("answers")
	_stage = Node3D.new()
	_stage.name = "Answer"
	add_child(_stage)
	var up: Vector3 = m["up"]
	var z: Vector3 = m["front"]
	_stage.global_transform = Transform3D(Basis(up.cross(z).normalized(), up, z).orthonormalized(), m["at"])
	print("[ochre-fun] machine %s at base %d" % [act, int(m["site"])])
	call("act_" + act, m)


# --- Dev ------------------------------------------------------------------------------------------------

static func bench(what: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: String in (["duster", "spanner", "flag", "pebble", "ring"] if what == "all" else Array(what.split("+"))):
		var holder := Node3D.new()
		var mi: Node3D = Props.call("ring", Color(0.62, 0.56, 0.52)) if n == "ring" else Props.call("make", n)
		holder.add_child(mi)
		match n:
			"duster": mi.transform = Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.8, 0.8, 0))
			"spanner": mi.position.y = 1.2
			"flag": OchreLandmarks.marking(mi, "100", KitMesh.xf(Vector3(0, 0.57, 0.018)), 0.2, Color(0.2, 0.1, 0.07))
			"ring": mi.position.y = 1.4
		out.append(holder)
	return out


## `what`: bases joined by "+" ("0+4+5"), or nothing for the ones worth a picture.
func demo(p: Node, what: String) -> void:
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	p.call("noon")
	var bases: PackedStringArray = what.split("+") if what != "" else PackedStringArray(["0", "4", "5"])
	for b: String in bases:
		if b == "live":
			await _demo_live(p)
			continue
		var i: int = int(b)
		if i != 0:
			await p.call("fly", i)
		_demo_yard(i)
		await p.call("wait", 3.0)
		_look_t = 0.0
		await p.call("wait", 1.5)
		p.call("check", "base %d: its machines are found: %s" % [i, ", ".join(machines.map(func(m: Dictionary) -> String: return str(m["key"])))], not machines.is_empty())
		for m: Dictionary in machines.duplicate():
			for did: String in ["back", "load", "bump", "stand", "visit"]:
				var act: String = act_for(str(m["key"]), did)
				if act == "":
					continue
				if act == "bench_flag":
					state()["visits"][str(i)] = 100
				var beside: float = float(m["r"]) + 1.2
				await p.call("go", (m["at"] as Vector3) + (m["front"] as Vector3) * (beside if m["key"] in ["bin", "bench", "bot_bay", "locker"] else 0.0), 0.3 if m["key"] in ["bin", "bench", "bot_bay", "locker"] else beside + 5.0)
				await p.call("wait", 1.0)
				play(act, m)
				await _demo_shots(p, act, m)
				for k: int in 60:
					if not is_instance_valid(_stage):
						break
					await p.call("wait", 0.5)
				p.call("check", "%s is over and cleared" % act, not is_instance_valid(_stage) and _undo.is_empty())


## Builds the base's bin, workbench, locker and Bot Bay, as the player would have by then.
func _demo_yard(i: int) -> void:
	if i > 0:
		for id: String in ["bin", "bench", "locker", "bot_bay"]:
			FarYard.of(all.world).build(i, id, true)
		return
	Camp.set_bench_ok(true)
	Camp.of(all.world).call("_apply_bench", true, false)
	for id: String in ["bot_bay", "locker"]:
		YardBuilds.mark_built(id)
		YardBuilds.events.built.emit(id)
	(all.world.get("depot") as Depot).set_standing(true)


## Not played but met: he drives into the workbench, waits at the locker, stands beside the Bot Bay.
func _demo_live(p: Node) -> void:
	_demo_yard(0)
	_look_t = 0.0
	await p.call("wait", 3.0)
	for bump: String in ["locker", "bench"]:
		_gap = 0.0
		state()["next"].clear()
		var m: Dictionary = _machine(bump)
		var hit: bool = false
		for k: int in 3:  # something else may be talking just then
			await p.call("go", (m["at"] as Vector3) + (m["front"] as Vector3) * 0.4, 5.0)
			hit = hit or await _drive_at(p, m["at"])
		p.call("check", "driving into the %s: it answers" % bump, hit)
		end_act()
	_gap = 0.0
	state()["next"].clear()
	await p.call("go", _machine("bot_bay")["at"], 3.0)
	var stood: bool = false
	for k: int in 40:
		await p.call("wait", 0.25)
		stood = stood or is_instance_valid(_stage)
	p.call("check", "waiting beside the Bot Bay: something answers or lets it be", stood or not state()["next"].is_empty() or ANSWERS["bay_duster"][2] < 1.0)
	print("[ochre-fun] it did: %s" % str(state()["next"].keys()))
	end_act()
	await p.call("wait", 1.0)
	_knock_demo(p)


## Steers with the keys towards a place, whichever way the camera looks. True: something answered.
func _drive_at(p: Node, at: Vector3) -> bool:
	var lumi: Patch = p.get("lumi")
	var turn: float = 0.0
	var hit: bool = false
	for k: int in 60:
		var up: Vector3 = lumi.global_position.normalized()
		var pace: Vector3 = lumi.sphere_motor.hv
		if pace.length() > 0.8:
			turn -= pace.signed_angle_to((at - lumi.global_position).slide(up), up) * 0.5
		var keys: Dictionary = {"move_right": sin(turn), "move_left": -sin(turn), "move_forward": cos(turn), "move_back": -cos(turn)}
		for key: String in keys:
			if float(keys[key]) > 0.0:
				Input.action_press(key, keys[key])
			else:
				Input.action_release(key)
		await p.call("wait", 0.1)
		hit = is_instance_valid(_stage)
		if hit:
			break
	for key: String in ["move_right", "move_left", "move_forward", "move_back"]:
		Input.action_release(key)
	print("[ochre-fun] stopped %.1f m from it, quiet: %s" % [lumi.global_position.distance_to(at), fun.quiet()])
	return hit


func _knock_demo(p: Node) -> void:
	play("asleep_knock", _machine("bench"))
	p.call("check", "a sleeping machine's knock plays", is_instance_valid(_stage))


func _demo_shots(p: Node, act: String, m: Dictionary) -> void:
	var up: Vector3 = m["up"]
	var at: Vector3 = m["at"]
	var f: Vector3 = m["front"]
	var side: Vector3 = up.cross(f)
	match act:
		"bin_burp":
			await p.call("wait", 2.0)
			await _pic(p, at + f * 4.2 + side * 2.6 + up * 2.6, at + up * 1.9)
		"bench_spanner":
			await p.call("wait", 0.9)
			await _pic(p, at + f * 2.4 + side * 1.6 + up * 1.4, at + up * 0.8)
		"bench_flag":
			await p.call("wait", 2.2)
			await _pic(p, at + f * 2.4 + side * 1.6 + up * 1.7, at + up * 1.1)
		"bay_duster":
			await p.call("wait", 1.8)
			await _pic(p, at + f * 4.0 + side * 3.6 + up * 2.2, at + f * 1.3 + up * 0.9)
			await _pic(p)
		"silo_pebble":
			await p.call("wait", 2.6)
			await _pic(p)
		"mirrors_look":
			var me: Vector3 = all.land.focus.global_position
			await _pic(p, me + f * 9.0 + up * 6.0, me + up * 1.5)
			await p.call("wait", 3.4)
			await _pic(p, me + f * 9.0 + up * 6.0, me + up * 1.5)
			await _pic(p)
		"oh7_lamps":
			await p.call("wait", 2.6)
			var t: Transform3D = _oh7()
			await _pic(p, t * Vector3(15.0, 2.4, 3.5), t * Vector3(4.0, 2.0, 0))
		"stack_ring":
			await p.call("wait", 4.6)
			await _pic(p, at + f * 52.0 + up * 14.0, (m["top"] as Vector3) + up * 3.0)
		"dome_drops":
			await p.call("wait", 2.2)
			var o: Vector3 = site_xf(int(m["site"])).origin
			await _pic(p, o + side * 9.0 + up * 5.0, o)

## A picture with everything held still. Between pictures nothing is drawn: on a machine without a
## graphics card the game would otherwise crawl.
func _pic(p: Node, eye: Variant = null, look: Variant = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	await p.call("picture", eye, look)
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
