extends FunPart
## Lumi's own foundry games: ten oil drums to bowl over at Switchback Yard, slag pucks to slide onto
## painted rings at Blackglass Cut. Each opens once its base is awake and about a third of its land
## is clean, and is there for good: a round is three throws, as often as he likes. The old shifts' scores
## stand on the board; the first strike and beating each of them pay once, nothing else does.
## The lane itself: bowling_lane.gd. Numbers and words: data/planets/anvil/fun/bowling.json.
##
## Saved: {<site>: {open, at: [x, y, z, forward x, y, z], deep, told, met, paid: [ids], <lane keep>}}.

const Lane := preload("res://planet/planets/anvil/fun/bowling_lane.gd")
const Sim := preload("res://planet/planets/anvil/fun/bowling_sim.gd")
const Props := preload("res://planet/planets/anvil/fun/bowling_props.gd")
const SIDE_M: float = 3.9      # clear ground each side of the lane's middle line
const BEHIND_M: float = 8.6    # and behind the rail: the boards, the ramp, a step to walk on
const AHEAD_M: float = 15.2
const NEAR_PAD_M: float = 21.0
const FAR_PAD_M: float = 85.0
const FAR_COST: float = 0.014   # a metre farther from the pad weighs as much as this much rise
const ROUGH_M: float = 1.15    # more than this: no lane there
const BUILD_MS: float = 2.0    # of a frame, while looking for the ground
const UNSEEN_M: float = 48.0
const CLEAR_M: float = 9.0    # from the landmark and the spots of others
const PAY_WAIT_S: float = 1.4
const HOW_TO: String = "Move to aim, step back for power"  # l10n

var lane: Lane
var _busy: bool = false
var _no_ground: bool = false      # looked through this base on this visit
var _kept_clear: Dictionary = {}  # sites whose lane is in this world's keep-out
var _said: Dictionary = {}        # which line of a list comes next


func _cfg(i: int) -> Dictionary:
	return (AnvilFun.data("bowling").get("lanes", {}) as Dictionary).get(str(i), {})


func _keep(i: int) -> Dictionary:
	var all: Dictionary = AnvilFun.state("bowling")
	if not all.get(str(i)) is Dictionary:
		all[str(i)] = {}
	return all[str(i)]


func on_arrive(i: int) -> void:
	if not _cfg(i).is_empty() and _is_open(i):
		_place(i, true)


func on_leave(_i: int) -> void:
	if is_instance_valid(lane):
		lane.put_back()
		_crew_round(null)
	lane = null
	_no_ground = false


## A ball under way is his moment. While he only holds one or takes aim, the rest of the world goes on.
func showing() -> bool:
	return is_instance_valid(lane) and lane.phase == Lane.Phase.ROLLING


func on_share(i: int, _share: float) -> void:
	if not _cfg(i).is_empty():
		_is_open(i)


func _is_open(i: int) -> bool:
	if AnvilFun.state("bowling").has(str(i)) and _keep(i).get("open", false):
		return true
	if not fun.awake(i) or fun.share(i) < float(AnvilFun.data("bowling")["open_clean"]):
		return false
	_keep(i)["open"] = true
	return true


func tick(_dt: float) -> void:
	var i: int = fun.site
	if _cfg(i).is_empty() or not AnvilFun.state("bowling").has(str(i)):
		return
	if lane == null:
		if not _busy and not _no_ground and _keep(i).get("open", false) and _unseen(i):
			_place(i)
		return
	var away: float = lane.global_position.distance_to(fun.lumi().global_position)
	if away < Lane.WAKE_M:
		lane.wake()
	if away > 14.0 and not _keep(i).get("told", false) and not _keep(i).get("met", false):
		_keep(i)["told"] = fun.say(_way_there(i), true)
	if away < 9.0 and not _keep(i).get("met", false) and fun.chat(_cfg(i)["found"]):
		_keep(i)["met"] = true


## A word that there is something out there, and on which side of the base.
func _way_there(i: int) -> String:
	var pad: Vector3 = fun.pad(i)
	var up: Vector3 = pad.normalized()
	var mark: Vector3 = (fun.landmark(i)["pos"] as Vector3) - pad
	var same_side: bool = (lane.global_position - pad).slide(up).normalized().dot(mark.slide(up).normalized()) > 0.3
	return tr(str(_cfg(i)["told"]["past" if same_side else "across"]["line"]))


## It opened while he is here: it is built where he isn't looking.
func _unseen(i: int) -> bool:
	var at: Variant = _keep(i).get("at")
	if not at is Array:
		return true  # only the ground is looked for yet
	var there := Vector3(at[0], at[1], at[2])
	var cam: Camera3D = get_viewport().get_camera_3d()
	var off: Vector3 = there - fun.lumi().global_position
	return off.length() > UNSEEN_M or off.length() > 20.0 and cam != null and off.normalized().dot(-cam.global_basis.z) < -0.1


# --- Where it stands ------------------------------------------------------------------------------

## at_once: he has only just arrived, nobody has seen the ground empty.
func _place(i: int, at_once: bool = false) -> void:
	if _busy or lane != null:
		return
	_busy = true
	while fun.site == i and not standing(i):  # just woken: what is solid there is not known yet
		await get_tree().create_timer(0.25).timeout
	if fun.site != i:
		_busy = false
		return
	var mine: Dictionary = _keep(i)
	if not mine.get("at") is Array:
		var waited: float = await _job_laid_out(i)
		var found: Dictionary = await _find_ground(i) if fun.site == i else {}
		if fun.site != i:
			_busy = false
			return
		if found.is_empty():
			_no_ground = true
			_busy = false
			return
		var f: Vector3 = found["way"]
		var o: Vector3 = found["at"]
		mine["at"] = [o.x, o.y, o.z, f.x, f.y, f.z]
		mine["deep"] = found["deep"]
		var spots: Dictionary = AnvilFun.state("spots")  # so that nobody else's things are laid on it
		for k: int in 3:
			var p: Vector3 = o + f * (k * 9.0 - 3.0)
			spots["%d/bowling%d" % [i, k]] = [p.x, p.y, p.z, fun.field().hex_at(p)]
		if (not at_once or waited > 6.0) and not _unseen(i):
			_busy = false
			return  # tick() builds it once he looks away
	await _build(i)
	_busy = false


func _build(i: int) -> void:
	var mine: Dictionary = _keep(i)
	var v: Array = mine["at"]
	var at := Vector3(v[0], v[1], v[2])
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = Vector3(v[3], v[4], v[5]).slide(up).normalized()
	var xf := Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), at)
	_clear(i, xf)
	var made := Lane.new()
	made.name = "Lane"
	made.setup(_cfg(i), mine, float(mine.get("deep", 1.0)))
	made.lumi = fun.lumi()
	keep(made, xf)
	made.build()
	while is_instance_valid(made) and made.sim == null:  # not awaited: when he flies off, it goes and would never answer
		await get_tree().process_frame
	if fun.site != i or not is_instance_valid(made):
		return
	lane = made
	_crew_round(made)
	var cfg: Dictionary = _cfg(i)
	on_use(made.get_node("Rack") as Node3D, 2.0, tr(str(cfg["take"]["prompt"])), made.take, made.can_take)
	on_use(made, 2.4, tr(str(cfg["set"]["prompt"])), made.set_down, made.can_set)
	on_use(made, float(cfg["pull"]["far"]) + 1.1, _go_words.bind(made), made.go, made.can_go)
	made.rolled.connect(_on_rolled.bind(i))
	made.round_over.connect(_on_round.bind(i))
	made.spoiled.connect(func() -> void: _remark(i, "touched"))
	print("[bowling] lane at site %d, legs %.2f m" % [i, float(mine.get("deep", 1.0))])


## Nothing about the rail says that his own place aims it: through the first round here the prompt does.
func _go_words(made: Lane) -> String:
	var words: String = tr(str(made.cfg["go"]["prompt"]))
	return words if int(made.keep["best"]) > 0 else words + "   ·   " + tr(HOW_TO)


## The heaps on it go, and what lies loose under it: nobody could pick that up any more, and its
## hexes must still come clean.
func _clear(i: int, xf: Transform3D) -> void:
	for z: float in [-5.5, -1.0, 3.5, 8.0, 12.5]:
		fun.make_room(xf * Vector3(0, 0, z), 3.6)
	if _kept_clear.has(i):
		return
	_kept_clear[i] = true
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	if orbit == null or orbit.globe == null:
		return
	var out: YardKeepOut = orbit.globe.outskirts_keep_out()
	if out == null:
		return
	var long: float = (AHEAD_M + BEHIND_M) * 0.5
	var mid: Transform3D = xf.translated_local(Vector3(0, 0, AHEAD_M - long))
	out.add_clear_box(mid, Vector2(SIDE_M - 0.4, long - 0.5), true)
	fun.field().bare = out.bare_ground
	if orbit.sites:
		orbit.sites.sweep_ground(mid.origin, long + 1.0)


## The working crew drives round the lane, not through it. null: the way is free again.
func _crew_round(made: Lane) -> void:
	var crew: SphereCrew = fun.crew()
	if crew == null:
		return
	var round_: Array = []
	if made != null:
		for z: float in [-6.0, -2.5, 1.0, 4.5, 8.0, 11.5, 14.0]:
			round_.append([(made.global_transform * Vector3(0, 0, z)).normalized(), 3.0])
	crew.set_obstacles("anvil_bowling", round_, false)


## The base's own job lays its spots out in the first seconds of a visit, also at a base that was woken
## before it had one (an older save): the lane looks for its ground after that. Seconds waited.
func _job_laid_out(i: int) -> float:
	var waited: float = 0.0
	for step: Dictionary in HubPlan.chain("anvil", i):
		if step["do"] != "job":
			continue
		while fun.site == i and waited < 30.0 and not HubPlan.job_peek(i, str(step["id"])).get("spots") is Array:
			await get_tree().create_timer(0.5).timeout
			waited += 0.5
	return waited


## Level enough, free ground for the whole lane, as near the pad as there is: {at, way, deep}. at is
## the top of the boards at the rail. Clean land is preferred. Await it.
func _find_ground(i: int) -> Dictionary:
	var land: SphereField = fun.field()
	var cells: SphereCells = fun.purpose.sm.cells
	var pad: Vector3 = fun.pad(i)
	var taken: Array[Vector3] = fun._taken(i)
	taken.append(fun.landmark(i)["pos"])
	var hexes: Dictionary = {}
	var posts: Outposts = world.get("outposts") as Outposts
	if posts != null and posts.hub_index == i:
		for s: Dictionary in posts.spots:
			hexes[int(s["hex"])] = true
	var open: Array[int] = []
	for c: int in fun.purpose.sm.regions[i]:
		var away: float = land.hex_center(c).distance_to(pad)
		if away > NEAR_PAD_M and away < FAR_PAD_M and not land.is_water(c) and not cells.has_flag(c, SphereCells.F_HUB) and land.hex_hub[c] == 0:
			open.append(c)
	open.sort_custom(func(a: int, b: int) -> bool: return land.hex_center(a).distance_squared_to(pad) < land.hex_center(b).distance_squared_to(pad))
	var reach: TargetReach = TargetReach.for_field(land)
	var good: Array[Dictionary] = []
	var t0: int = Time.get_ticks_usec()
	for c: int in open:
		var foot: Vector3 = land.terrain.ground(land.hex_center(c).normalized())
		for turn: int in 12:
			if Time.get_ticks_usec() - t0 > BUILD_MS * 1000.0:
				await get_tree().process_frame
				if fun.site != i or not is_instance_valid(land):
					return {}
				t0 = Time.get_ticks_usec()
			var axes: Basis = SphereGrid.frame(foot.normalized())
			var way: Vector3 = axes.z.rotated(axes.y, TAU * turn / 12.0)
			var spot: Dictionary = _try_ground(land, reach, foot, way, pad, taken, hexes)
			if not spot.is_empty():
				good.append(spot)
		if good.size() >= 12 and good.any(func(g: Dictionary) -> bool: return float(g["cost"]) < foot.distance_to(pad) * FAR_COST):
			break  # farther out it only gets worse
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["cost"]) < float(b["cost"]))
	var solid: TargetReach = TargetReach.for_world(world, true)
	for spot: Dictionary in good.slice(0, 40):
		await get_tree().process_frame
		if fun.site != i or not is_instance_valid(land):
			return {}
		if _nothing_solid(solid, spot) and reach.reach((spot["at"] as Vector3) - (spot["way"] as Vector3) * (BEHIND_M - 0.4)) == "":
			return spot
	return {}


func _try_ground(land: SphereField, reach: TargetReach, foot: Vector3, way: Vector3, pad: Vector3, taken: Array[Vector3], hexes: Dictionary) -> Dictionary:
	var up: Vector3 = foot.normalized()
	var side: Vector3 = up.cross(way)
	for p: Vector3 in taken:
		var off: Vector3 = p - foot
		var z: float = clampf(off.dot(way), -BEHIND_M, AHEAD_M)
		if (off - way * z).slide(up).length() < CLEAR_M:
			return {}
	var low: float = INF
	var high: float = -INF
	var dirty: int = 0
	var n: int = 0
	for z: float in [-BEHIND_M, AHEAD_M, 0.0, -4.4, 7.5, 3.7, 11.4, -2.2, 1.8, 5.6, 9.4, 13.3, -6.5]:
		for x: float in [0.0, -SIDE_M, SIDE_M]:
			var at: Vector3 = foot + way * z + side * x
			var d: Vector3 = at.normalized()
			if at.distance_to(pad) < NEAR_PAD_M - 3.0 or reach.why_ground(d) != "":
				return {}
			var cell: int = land.hex_at(at)
			if hexes.has(cell) or land.hex_hub[cell] != 0:
				return {}
			n += 1
			dirty += 0 if land.is_clean(cell) else 1
			if z > -5.0:
				var h: float = (land.terrain.ground(d) - foot).dot(up)
				low = minf(low, h)
				high = maxf(high, h)
				if high - low > ROUGH_M:
					return {}
	var cost: float = high - low + 0.35 * dirty / n + FAR_COST * foot.distance_to(pad)
	return {"at": foot + up * (high + 0.2), "way": way, "deep": high - low + 0.75, "cost": cost}


func _nothing_solid(solid: TargetReach, spot: Dictionary) -> bool:
	var at: Vector3 = spot["at"]
	var way: Vector3 = spot["way"]
	var side: Vector3 = at.normalized().cross(way)
	var z: float = -BEHIND_M
	while z <= AHEAD_M:
		for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			if solid._solid((at + way * z + side * x).normalized()):
				return false
		z += 1.5
	return true


# --- What a throw brings ----------------------------------------------------------------------------

func _on_rolled(points: int, clean: bool, cleared: bool, i: int) -> void:
	if cleared and clean:
		if not _pay(i, "strike", _cfg(i)["first_strike"]):
			_remark(i, "all")
	elif points == 0:
		_remark(i, "miss")
	elif (_keep(i)["left"] as Array).size() == 1 and str(_cfg(i)["id"]) == "drums":
		_remark(i, "one")


func _on_round(score: int, best: bool, i: int) -> void:
	var paid: bool = false
	for old: Dictionary in _cfg(i)["old"]:
		if score >= int(old["need"]) and _pay(i, str(old["id"]), old, PAY_WAIT_S if not paid else PAY_WAIT_S + 4.0):
			paid = true
	if best and not paid:
		_remark(i, "best")


## Once in a game each. False when it was paid before.
func _pay(i: int, id: String, prize: Dictionary, wait_s: float = 0.0) -> bool:
	var keep_: Dictionary = _keep(i)
	if not keep_.get("paid") is Array:
		keep_["paid"] = []
	if id in (keep_["paid"] as Array):
		return false
	(keep_["paid"] as Array).append(id)
	GameState.add_currency("parts", BigNum.from_float(float(prize["parts"])))
	var say: Callable = func() -> void:
		Audio.play("ding", 0.9, -5.0)
		fun.say(tr(str(prize["line"])) % str(int(prize["parts"])))
	if wait_s > 0.0:
		get_tree().create_timer(wait_s).timeout.connect(say)
	else:
		say.call()
	return true


## The next of a few lines, when nobody has just spoken.
func _remark(i: int, about: String) -> void:
	var lines: Array = _cfg(i).get(about, [])
	if lines.is_empty():
		return
	var key: String = "%d/%s" % [i, about]
	var n: int = int(_said.get(key, 0))
	if fun.chat(lines[n % lines.size()]):
		_said[key] = n + 1


# --- Dev --------------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var all: Dictionary = AnvilFun.data("bowling")["lanes"]
	var out: Dictionary = {}
	for site: String in all:
		var one := Lane.new()
		one.setup(all[site], {"best": 17, "rolls": [8, 10, 3], "score": 21} if site == "10" else {"best": 8, "rolls": [5, 3], "score": 8, "throws": 2, "left": [[0.2, 9.4], [-0.6, 10.1]]}, 1.0)
		one.ready.connect(one.build)
		one.position = Vector3(0, 0.62, 4.5)
		one.rotation.y = PI
		var stand := Node3D.new()  # the preview moves what it is given
		stand.add_child(one)
		out[str(all[site]["id"])] = stand
	var aimed := Lane.new()  # a ball on the rail, the spring half pulled
	aimed.setup(all["10"], {}, 1.0)
	aimed.ready.connect(_aim_at.bind(aimed))
	aimed.position = Vector3(0, 0.62, 1.0)
	aimed.rotation.y = PI
	var under := Node3D.new()
	under.add_child(aimed)
	out["aim"] = under
	var struck := Lane.new()  # ten drums a moment after the ball has met them
	struck.setup(all["10"], {}, 1.0)
	struck.ready.connect(_strike.bind(struck))
	struck.position = Vector3(0, 0.62, 9.5)
	struck.rotation.y = PI
	var holder := Node3D.new()
	holder.add_child(struck)
	out["hit"] = holder
	var set_: Dictionary = {"drum": Props.drum(), "ball": Props.ball(), "puck": Props.puck()}
	for id: String in set_:
		var mesh := MeshInstance3D.new()
		mesh.mesh = set_[id]
		mesh.position.y = 0.33 if id == "ball" else 0.0
		var stand := Node3D.new()
		stand.add_child(mesh)
		out[id] = stand
	out["rack"] = Props.rack("drums")
	out["bench"] = Props.bench()
	var rail: Node3D = Props.rail()
	rail.add_child(Props.carriage())
	out["rail"] = rail
	return out


## Steers Lumi in the dev walk as a held key would.
class Walker:
	extends InputSource
	var world_space: bool = true
	var way := Vector3.ZERO

	func get_world_move(_cam_yaw: float) -> Vector3:
		return way


## A round as a player plays it, what happens when he walks into the drums, and what is left of it.
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	if _cfg(i).is_empty():
		return ["no lane belongs here"]
	var due: bool = fun.awake(i) and fun.share(i) >= float(AnvilFun.data("bowling")["open_clean"]) or _keep(i).get("open", false)
	if not due:
		await _pause(3.0)
		if lane != null or _keep(i).get("open", false):
			bad.append("open too early")
		print("[bowling] not open yet: %.0f%% clean" % (fun.share(i) * 100.0))
		return bad
	var t0: int = Time.get_ticks_msec()
	while lane == null and Time.get_ticks_msec() - t0 < 60000:
		if not _busy and not _no_ground:
			_place(i, true)
		await _pause(0.5)
	if lane == null:
		return ["no lane (no ground: %s)" % _no_ground]
	var at: Vector3 = lane.global_position
	print("[bowling] ground found and lane built in %d ms, %.0f m from the pad, came back with %s" % [Time.get_ticks_msec() - t0, at.distance_to(fun.pad(i)), JSON.stringify(_keep(i))])
	_report_ground(bad)
	var him: Patch = fun.lumi()
	var own: InputSource = him.input
	var walk := Walker.new()
	him.input = walk
	lane.wake()
	await _look(Vector3(-5.5, 4.6, -7.5), Vector3(0, 0.9, 6.5), snap, "lane")
	if DisplayServer.get_name() != "headless":  # a frame a second here: the pictures only, headless plays it all
		await _throw(-0.25, 0.75 if i == 10 else 0.5, bad, snap)
		await _look(Vector3(1.6, 3.4, 4.0), Vector3(0, 1.6, 12.0), snap, "after")
		him.input = own
		return bad
	him.place_on_sphere(lane.to_global(Vector3(3.0, 0.0, -20.0)), lane.global_basis.z)
	var wait_s: float = 0.0
	while not _keep(i).get("told", false) and not _keep(i).get("met", false) and wait_s < 30.0:
		await _pause(0.5)
		wait_s += 0.5
	print("[bowling] told %s after %.0f s: %s" % [_keep(i).get("told", false), wait_s, _way_there(i)])
	await _walk_about(walk, bad)
	var id: String = str(_cfg(i)["id"])
	var parts0: float = GameState.get_currency("parts").to_float()
	var paid0: int = (_keep(i).get("paid", []) as Array).size()
	while int(_keep(i)["throws"]) > 0:
		await _throw(0.0, 0.5, bad)  # a round begun before the reload is played out first
	for k: int in 3:
		while lane.tidying:
			await _pause(0.3)
		var best: Vector2 = _good_aim(i)
		var before: int = int(_keep(i)["score"]) if k > 0 else 0
		await _throw(best.x, best.y, bad, snap if k == 0 else Callable())
		print("[bowling] throw %d: aim %.2f pull %.2f -> %s, score %d (was %d)" % [k + 1, best.x, best.y, _keep(i)["rolls"], _keep(i)["score"], before])
	if int(_keep(i)["score"]) <= 0 or int(_keep(i)["best"]) < int(_keep(i)["score"]):
		bad.append("a good round scored nothing or is not the best: %s" % JSON.stringify(_keep(i)))
	if int(_keep(i)["throws"]) != 0:
		bad.append("the round did not end after three throws")
	await _pause(6.0)
	if lane.tidying:
		bad.append("the machine is still at it")
	print("[bowling] paid %s, %.0f Parts" % [_keep(i).get("paid", []), GameState.get_currency("parts").to_float() - parts0])
	for old: Dictionary in _cfg(i)["old"]:
		if (int(_keep(i)["best"]) >= int(old["need"])) != (str(old["id"]) in (_keep(i).get("paid", []) as Array)):
			bad.append("best %d and %s paid %s" % [int(_keep(i)["best"]), old["id"], _keep(i).get("paid", [])])
	if (_keep(i).get("paid", []) as Array).size() == paid0 and is_equal_approx(GameState.get_currency("parts").to_float(), parts0) != true:
		bad.append("Parts for nothing new")
	await _look(Vector3(0.6, 3.9, 3.0), Vector3(0, 4.2, 14.0), snap, "board")
	if id == "drums":
		await _barge_in(walk, bad, snap)
	# One throw into the next round, so that a load has something to bring back.
	await _throw(0.35, 0.7, bad)
	await _pause(5.0)
	if int(_keep(i)["throws"]) != 1:
		bad.append("one throw into a new round it says %d" % int(_keep(i)["throws"]))
	if id == "pucks":
		await _look(Vector3(2.6, 3.0, 4.5), Vector3(0, 0, 10.0), snap, "rings")
	him.input = own
	print("[bowling] left as %s" % JSON.stringify(_keep(i)))
	return bad


func _pause(s: float) -> void:
	await get_tree().create_timer(s).timeout


## The boards must be over the ground everywhere, and not too high for the ramp.
func _report_ground(bad: Array[String]) -> void:
	var land: SphereField = fun.field()
	var low: float = INF
	var high: float = -INF
	for z: float in [-4.4, -2.0, 0.5, 3.0, 6.0, 9.0, 12.0, 13.5]:
		for x: float in [-2.6, 0.0, 2.6]:
			var p: Vector3 = lane.global_transform * Vector3(x, 0, z)
			var h: float = land.terrain.altitude(p)
			low = minf(low, h)
			high = maxf(high, h)
	var foot: float = land.terrain.altitude(lane.global_transform * Vector3(0, -0.62, Props.BACK_Z - Props.RAMP_M))
	print("[bowling] boards %.2f to %.2f m over the ground, the ramp's foot %.2f" % [low, high, foot])
	for p: Vector3 in fun._taken(fun.site):
		var q: Vector3 = lane.to_local(p)
		if absf(q.x) < 4.5 and q.z > -8.0 and q.z < 15.0 and absf(q.x) > 0.2:
			bad.append("something else has its spot on the lane, at %s" % q)
	if low < 0.03:
		bad.append("ground comes through the boards")
	if foot > 0.35:
		bad.append("the ramp hangs %.2f m in the air" % foot)


func _look(from: Vector3, to: Vector3, snap: Callable, name_: String) -> void:
	if DisplayServer.get_name() == "headless" or not snap.is_valid():
		return
	var old: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 58.0
	cam.look_at_from_position(lane.to_global(from), lane.to_global(to), lane.global_basis.y)
	cam.make_current()
	await snap.call(name_)
	if is_instance_valid(old):
		old.make_current()
	cam.queue_free()


func _stand(x: float, z: float) -> void:
	var him: Patch = fun.lumi()
	him.place_on_sphere(lane.to_global(Vector3(x, 0.05, z)), lane.global_basis.z, true)
	await _pause(0.25)


func _walk_to(walk: Walker, to: Vector3, s: float) -> float:
	var him: Patch = fun.lumi()
	var goal: Vector3 = lane.to_global(to)
	var left: float = s
	while left > 0.0:
		var off: Vector3 = (goal - him.global_position).slide(him.up())
		if off.length() < 0.35:
			break
		walk.way = off.normalized()
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	walk.way = Vector3.ZERO
	return (goal - him.global_position).slide(him.up()).length()


## Up the ramp, down to the drums' end beside them, over the gutters, off the side and back on.
func _walk_about(walk: Walker, bad: Array[String]) -> void:
	var him: Patch = fun.lumi()
	var u: Vector3 = lane.global_basis.y
	him.place_on_sphere(lane.to_global(Vector3(0, -0.6, -8.0)), lane.global_basis.z)
	await _pause(0.4)
	for stop: Array in [["up the ramp", Vector3(0, 0, -3.4)], ["beside the rail", Vector3(1.2, 0, -0.6)], ["on the lane", Vector3(1.2, 0, 4.0)], ["in the gutter", Vector3(1.85, 0, 6.0)],
			["across", Vector3(-1.85, 0, 6.0)], ["back at the rail", Vector3(-1.2, 0, 1.0)], ["by the rack", Vector3(-1.4, 0, -1.7)], ["off the side", Vector3(-4.6, 0, -3.0)]]:
		var off: float = await _walk_to(walk, stop[1], 7.0)
		var y: float = lane.to_local(him.global_position).y
		if off > 0.6 or (str(stop[0]) != "off the side" and absf(y) > 0.4):
			bad.append("walking %s: %.1f m short, %.2f m high" % [stop[0], off, y])
	if (him.global_position - lane.global_position).dot(u) > 0.4:
		bad.append("he floats beside the lane")


## The aim and pull that the simulation likes best for what stands now.
func _good_aim(i: int) -> Vector2:
	var cfg: Dictionary = _cfg(i)
	var best := Vector2.ZERO
	var most: float = -1.0
	for pull10: int in range(3, 11):
		for turn: int in range(-10, 11, 2):
			var s := Sim.new(cfg["sim"])
			for b: Sim.Body in lane.sim.bodies:
				if b != lane._ball_body and not b.out:
					var copy: Sim.Body = s.add(b.kind, b.pos, b.index)
					copy.pos = b.pos
			var way := Vector2(0, 1).rotated(-deg_to_rad(float(cfg["turn"]["aim_deg"])) * turn / 10.0)
			var ball: Sim.Body = s.add("ball" if cfg["id"] == "drums" else "puck", way * Lane.GO_Z, 9)
			ball.vel = way * lane.speed_of(pull10 / 10.0)
			s.start()
			s.finish()
			var worth: float = s.fallen()
			if cfg["id"] == "pucks":
				worth = 0.0 if ball.out else 5.0 - ball.pos.distance_to(Vector2(0, float(cfg["middle"])))
			if worth > most:
				most = worth
				best = Vector2(turn / 10.0, pull10 / 10.0)
	return best


## turn -1..1 (+: toward +x), pull 0..1.
func _throw(turn: float, pull: float, bad: Array[String], snap: Callable = Callable()) -> void:
	var things: Interactables = world.get("interactables") as Interactables
	var cfg: Dictionary = _cfg(fun.site)
	var him: Patch = fun.lumi()
	var before: int = int(_keep(fun.site)["throws"])
	await _stand(Lane.RACK_AT.x + 1.0, Lane.RACK_AT.z)
	while lane.tidying:
		await _pause(0.3)
	if not things.try_use(him.global_position) or lane.phase != Lane.Phase.HELD:
		bad.append("no ball from the rack (prompt '%s')" % things.prompt(him.global_position))
		return
	await _stand(0.0, -1.3)
	if not things.try_use(him.global_position) or lane.phase != Lane.Phase.LOADED:
		bad.append("the ball will not go on the rail (prompt '%s')" % things.prompt(him.global_position))
		return
	var a: float = -turn * deg_to_rad(float(cfg["turn"]["walk_deg"]))
	var back: float = lerpf(float(cfg["pull"]["near"]), float(cfg["pull"]["far"]), pull)
	await _stand(sin(a) * back, -cos(a) * back)
	await _pause(0.6)
	if absf(lane.pull - pull) > 0.08 or absf(rad_to_deg(lane.aim) - turn * float(cfg["turn"]["aim_deg"])) > 0.8:
		bad.append("he stands for turn %.2f pull %.2f, the rail says %.2f %.2f" % [turn, pull, rad_to_deg(lane.aim) / float(cfg["turn"]["aim_deg"]), lane.pull])
	if snap.is_valid():
		await _look(Vector3(1.3, 2.9, -6.6), Vector3(0, 0.9, 5.0), snap, "aim")
	if not things.try_use(him.global_position) or lane.phase != Lane.Phase.ROLLING:
		bad.append("the ball will not go (prompt '%s')" % things.prompt(him.global_position))
		return
	var t0: float = lane.sim.time
	if snap.is_valid() and DisplayServer.get_name() != "headless":
		while lane.sim.time < 1.75 and not lane.sim.over:
			await get_tree().process_frame
		get_tree().paused = false
		await _look(Vector3(2.2, 2.5, 4.4), Vector3(0, 0.4, 10.2), snap, "hit")
	var waited: float = 0.0
	while lane.phase == Lane.Phase.ROLLING and waited < 40.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if waited >= 40.0:
		bad.append("a throw never ended (from %.1f)" % t0)
	if int(_keep(fun.site)["throws"]) == before:
		bad.append("a throw was not counted")


## He walks into the drums: they fall, nothing is counted, and the machine sets them up again.
func _barge_in(walk: Walker, bad: Array[String], snap: Callable) -> void:
	var i: int = fun.site
	var score: int = int(_keep(i)["score"])
	await _stand(0.3, 7.6)
	await _walk_to(walk, Vector3(-0.2, 0, 10.8), 4.0)
	await _pause(1.0)
	var over: int = lane.sim.fallen()
	await _look(Vector3(2.4, 2.4, 5.4), Vector3(0, 0.4, 10.2), snap, "barge")
	if over == 0:
		bad.append("he walked through the drums")
	if lane.tidying:
		bad.append("the machine moved with him under it")
	await _walk_to(walk, Vector3(0, 0, 3.0), 6.0)
	await _pause(8.0)
	if lane.tidying or lane.sim.of_kind("drum").size() != 10 or lane.sim.fallen() > 0:
		bad.append("the drums were not set up again")
	if int(_keep(i)["score"]) != score or int(_keep(i)["throws"]) != 0:
		bad.append("walking into the drums counted")
	print("[bowling] walked into the drums: %d fell" % over)


static func _strike(one: Lane) -> void:
	await one.build()
	one._ball.visible = true
	one._ball_body = one.sim.add("ball", Vector2(0.0, 0.6))
	one._ball_body.vel = Vector2(0.3, 8.0)
	one.sim.start()
	for k: int in 14:
		one.sim.advance(0.1)
	one._turn_ball(0.0)
	one._show_pieces()


static func _aim_at(one: Lane) -> void:
	await one.build()
	var him := Patch.new()  # only his place counts
	one.lumi = him
	one.add_child(him)
	him.process_mode = Node.PROCESS_MODE_DISABLED
	him.position = Vector3(0.7, 0, -2.2)
	one.phase = Lane.Phase.LOADED
	one._ball.reparent(one._rail, false)
	one._ball.visible = true
	one._arrow.visible = true
	one._follow_aim(1.0)
	one._show_rack()
