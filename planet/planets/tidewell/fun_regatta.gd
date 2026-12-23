extends "res://planet/planets/tidewell/fun_part.gd"
## The Tidewell Regatta. Once the harbour radio is answered, the robots of whichever island Lumi
## comes to have five boats made of trash at the shore. He starts the race at the painted board,
## cheers for a boat by standing at its pennant, and may walk away whenever he likes. Nothing is
## timed, nothing is at stake. After a race here the next one waits on another island.
##
## Lines and numbers: fun_regatta.json. Looks: fun_regatta_props.gd. The race: fun_regatta_race.gd.
## Saved in mine(): at (island), held (raced there), spots {island: [shore, out to sea, size]},
## races, wins [5], last (winner), cheer, acts (the last race's mishaps), told (weather ids),
## said and gift (once a stay).

const Props := preload("res://planet/planets/tidewell/fun_regatta_props.gd")
const Race := preload("res://planet/planets/tidewell/fun_regatta_race.gd")
const PATH: String = "res://planet/planets/tidewell/fun_regatta.json"
const BOATS: int = 5
const RETRY_S: float = 45.0
const GONE_M: float = 280.0
const HEAR_M: float = 110.0     # WREN follows the race while Lumi is this near the shore
const CHEER_M: float = 1.6
const PENNANT_M: float = 1.75
const SIZES: Array[float] = [1.15, 1.0, 0.85, 0.7]
const TURNS: Array[float] = [0.0, 0.3, -0.3, 0.6, -0.6]
const CLEAR_M: float = 5.0
const DOCK_M: float = 30.0

var cfg: Dictionary = {}
var race: Race
var stage: Node3D
var stage_site: int = -1
var board: Node3D
var pennants: Array[Node3D] = []
var _laying: bool = false
var _wait: float = 0.0
var _tried: int = -1
var _chat_in: float = -1.0
var _hoist: Tween


func _init() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func came(site: int) -> void:
	if site >= 0 and site != stage_site and not _laying:  # else _lay() sees to it at its end
		_clear()
	if site != _tried:
		_wait = 0.0


func poll(dt: float) -> void:
	if _laying or not Fun.story_told():
		return
	var here: int = fun.site()
	if stage != null:
		if fun.near_m(stage.global_position) > GONE_M:
			_clear()
			return
		_cheer()
		_invite()
		_small_talk(dt)
		return
	_wait -= dt
	if here < 0 or _wait > 0.0 or not fun.awake(here) or not fun.at_ease():
		return
	_wait = RETRY_S
	_tried = here
	_lay(here)


# --- Where ----------------------------------------------------------------------------------------

func _lay(site: int) -> void:
	_laying = true
	var spot: Array = _saved_spot(site)
	if spot.is_empty():
		spot = await _look_for(site)
		if not spot.is_empty():
			var s: Vector3 = spot[0]
			var o: Vector3 = spot[1]
			_spots()[str(site)] = [s.x, s.y, s.z, o.x, o.y, o.z, spot[2], spot[3]]
	if not is_inside_tree() or spot.is_empty() or fun.site() != site:
		_laying = false
		return
	var my: Dictionary = mine()
	if int(my.get("at", -1)) != site:
		my["at"] = site
		my["held"] = false
		my["said"] = false
		my["gift"] = false
		my["cheer"] = -1
		my["sky"] = _pick_sky()
	await _build(site, spot)
	_laying = false
	if fun.site() >= 0 and fun.site() != site:
		_clear()


func _spots() -> Dictionary:
	if not mine().get("spots") is Dictionary:
		mine()["spots"] = {}
	return mine()["spots"]


func _saved_spot(site: int) -> Array:
	var v: Variant = _spots().get(str(site))
	if not v is Array or (v as Array).size() < 8:
		return []
	return [Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), float(v[6]), float(v[7])]


## [shore, unit vector out to sea, course size, side of the board]: clean ground by a wide, clean
## stretch of sea, the nearest to the rocket's pad. Empty when the island has none (yet).
func _look_for(site: int) -> Array:
	var field: SphereField = fun.field
	var from: Vector3 = fun.pad(site)
	var found: Array = []
	for c: int in fun.purpose.sm.regions[site]:
		if field.is_water(c) or field.hex_hub[c] != 0 or not field.is_clean(c) or not fun.by_water(c):
			continue
		var d: float = field.hex_center(c).distance_to(from)
		if d >= float(cfg["near_m"]) and d <= float(cfg["far_m"]):
			found.append([d, c])
	found.sort()
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	var shut: PackedVector3Array = _taken()
	var stands: PackedVector3Array = _standing(site)
	# A smaller course near the pad comes before a wide one far along the shore.
	var tries: Array = []
	for e: Array in found:
		for size: float in SIZES:
			tries.append([float(e[0]) + (SIZES[0] - size) * 90.0, e[1], size])
	tries.sort()
	for e: Array in tries:
		var size: float = e[2]
		await get_tree().process_frame
		if not is_inside_tree() or fun.site() != site:
			return []
		var c: int = e[1]
		var at: Vector3 = fun.in_hex(c, true)
		var up: Vector3 = at.normalized()
		var sea := Vector3.ZERO
		for n: int in field.grid.neighbors(c):
			if field.is_water(n):
				sea += (field.hex_center(n) - at).slide(up).normalized()
		if sea.length() < 0.5:
			continue
		for turn: float in TURNS:
			var out: Vector3 = sea.normalized().rotated(up, turn)
			if not _sea_fits(at, out, size, shut):
				continue
			var side: float = _land_fits(at, out, reach, stands)
			if side != 0.0:
				return [at, out, size, side]
	return []


## Places other chapters keep: the mail's landings, the grove's islets, the whale's buoys.
func _taken() -> PackedVector3Array:
	var out := PackedVector3Array()
	var cells: Array = []
	for pair: Array in [["tw_mail", "docks"], ["tw_song", "places"], ["tw_song", "lead"]]:
		var st: Variant = GameState.flags.get(pair[0])
		if st is Dictionary and (st as Dictionary).get(pair[1]) is Array:
			cells.append_array(st[pair[1]])
	var grove: Variant = GameState.flags.get("tw_grove")
	if grove is Dictionary and (grove as Dictionary).get("islets") is Array:
		for islet: Dictionary in grove["islets"]:
			cells.append_array(islet.get("cells", []))
			cells.append(islet.get("moor", -1))
	for c: Variant in cells:
		if (c is int or c is float) and int(c) >= 0:
			out.append(fun.field.hex_center(int(c)))
	return out


func _sea_fits(at: Vector3, out: Vector3, size: float, shut: PackedVector3Array) -> bool:
	var field: SphereField = fun.field
	var along: Vector3 = out.cross(at.normalized())
	var dir_of := func(p: Vector2) -> Vector3: return (at + along * p.x + out * p.y).normalized()
	for x: float in [-10.5, -5.0, 0.0, 5.0, 10.5]:
		if not field.is_water(field.hex_at_exact(dir_of.call(Vector2(x, Race.MOOR_M - 1.5)) * at.length())):
			return false
	var clean: int = 0
	var all: int = 0
	for path: PackedVector2Array in [Race.course(-1, size), Race.course(BOATS, size)]:
		for i: int in range(0, path.size(), 2):
			var p: Vector2 = path[i]
			var dir: Vector3 = dir_of.call(p)
			var c: int = field.grid.cell_at_exact(dir)
			if not field.is_water(c) or (p.y > Race.MOOR_M + 12.0 and not fun.roomy_sea(dir)):
				return false
			all += 1
			clean += 1 if field.is_clean(c) else 0
	if clean < all * float(cfg["clean_share"]):
		return false
	var mid: Vector3 = dir_of.call(Vector2(0, 26.0 * size))
	for p: Vector3 in shut:
		if p.distance_to(mid * p.length()) < 42.0 * size + DOCK_M and (_near_course(p, at, along, out, size) < DOCK_M * 0.5 or p.distance_to(at) < DOCK_M):
			return false
	var outskirts: Node = fun.purpose.sites.outskirts
	if outskirts != null and outskirts.has_method("solid_circles_near"):
		for s: Array in outskirts.call("solid_circles_near", mid, 60.0 * size):
			var p: Vector3 = (s[0] as Vector3) * at.length()
			if _near_course(p, at, along, out, size) < float(s[1]) + CLEAR_M:
				return false
	return true


func _near_course(p: Vector3, at: Vector3, along: Vector3, out: Vector3, size: float) -> float:
	var flat := Vector2((p - at).dot(along), (p - at).dot(out))
	var best: float = INF
	for q: Vector2 in Race.course(2, size):
		best = minf(best, flat.distance_to(q))
	return best


## What the island's own jobs and the other small surprises have put on the ground.
func _standing(site: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var lists: Array = []
	var jobs: Variant = HubPlan.state(site).get("jobs")
	if jobs is Dictionary:
		for job: Variant in (jobs as Dictionary).values():
			if job is Dictionary and (job as Dictionary).get("spots") is Array:
				lists.append(job["spots"])
	var others: Dictionary = Fun.state("spots")
	for key: String in others:
		if key.begins_with("%d:" % site) and others[key] is Array:
			lists.append(others[key])
	for list: Array in lists:
		for v: Variant in list:
			if v is Array and (v as Array).size() >= 3:
				out.append(Vector3(v[0], v[1], v[2]))
	return out


## Which side of the pennants the board can stand on, 0 when there is no room for it all.
func _land_fits(at: Vector3, out: Vector3, reach: TargetReach, stands: PackedVector3Array) -> float:
	var along: Vector3 = out.cross(at.normalized())
	for k: int in BOATS:
		if not _bare(at + along * _pennant_x(k), reach, stands):
			return 0.0
	for side: float in [-1.0, 1.0]:
		var fits: bool = true
		for x: float in [4.4, 6.6, 8.9]:
			fits = fits and _bare(at + along * side * x - out * 1.5, reach, stands)
		if fits and reach.reach(at - out * 2.0) == "":
			return side
	return 0.0


## Dry, level ground with nothing on it, off the paths.
func _bare(p: Vector3, reach: TargetReach, stands: PackedVector3Array) -> bool:
	if reach.why(p.normalized()) != "" or fun.purpose.sites.is_track_cell(fun.field.hex_at_exact(p)):
		return false
	for o: Vector3 in stands:
		if (o - p).slide(p.normalized()).length() < 3.2:
			return false
	return true


static func _pennant_x(k: int) -> float:
	return (k - (BOATS - 1) * 0.5) * PENNANT_M


# --- What stands there ----------------------------------------------------------------------------

func _build(site: int, spot: Array) -> void:
	var at: Vector3 = spot[0]
	var out: Vector3 = spot[1]
	var along: Vector3 = out.cross(at.normalized())
	stage = Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	stage.global_position = at
	stage_site = site
	for x: float in [-5.0, 0.0, 5.0]:
		fun.make_room(at + along * x - out * 1.5, 4.5)
	race = Race.new()
	race.name = "Race"
	race.fun = fun
	race.cfg = cfg
	race.happened.connect(_on_happened)
	race.won.connect(_on_won)
	stage.add_child(race)
	race.lay(at, along, out, float(spot[2]))
	var names: Array = (cfg["boats"] as Array)
	for k: int in BOATS:
		await get_tree().process_frame
		var p: Node3D = Props.pennant(k, str(names[k]))
		stage.add_child(p)
		var foot: Vector3 = fun.field.terrain.ground((at + along * _pennant_x(k)).normalized())
		p.global_transform = Fun.stand(foot, foot + out * 10.0)
		pennants.append(p)
		await get_tree().process_frame
		await race.add_boat(k)
	board = Props.board(names, tr(str(cfg["title"])))
	stage.add_child(board)
	var side: float = spot[3]
	var spot_b: Vector3 = fun.field.terrain.ground((at + along * side * 6.7 - out * 1.5).normalized())
	board.global_transform = Fun.stand(spot_b, spot_b + out * 10.0 - along * side * 3.0)
	_show_board()
	for k: int in BOATS:
		(pennants[k].get_node("Flag") as Node3D).position.y = Props.FLAG_HIGH if k == _cheering() else Props.FLAG_LOW
	fun.usable(board, 3.4, _words, start, func() -> bool: return race != null and race.ready_to_go())


func _show_board() -> void:
	Props.set_tally(board, wins())
	var last: int = int(mine().get("last", -1))
	Props.set_hoist(board, last)
	(board.get_node("Hoist") as Node3D).position.y = Props.HOIST_HIGH if last >= 0 else Props.HOIST_LOW
	_paint_sky()


func _paint_sky() -> void:
	Props.set_words(board.get_node("Weather") as Label3D, tr(str(_sky().get("board", ""))), 0.21, 2.3)


func _clear() -> void:
	if board != null:
		fun.forget(board)
	if _hoist != null:
		_hoist.kill()
		_hoist = null
	if stage != null:
		stage.queue_free()
	stage = null
	race = null
	board = null
	pennants.clear()
	stage_site = -1
	_chat_in = -1.0
	_wait = 0.0


# --- The race -------------------------------------------------------------------------------------

func wins() -> Array:
	var out: Array = [0, 0, 0, 0, 0]
	var v: Variant = mine().get("wins")
	if v is Array:
		for k: int in mini(BOATS, (v as Array).size()):
			out[k] = int(v[k])
	return out


func _cheering() -> int:
	return int(mine().get("cheer", -1))


func _words() -> String:
	var again: bool = bool(mine().get("held", false))
	var k: int = _cheering()
	if k < 0:
		return tr(str(cfg["again" if again else "start"]))
	return tr(str(cfg["again_for" if again else "start_for"])) % str(cfg["boats"][k])


func start() -> void:
	if race == null or not race.ready_to_go():
		return
	if bool(mine().get("held", false)):
		mine()["sky"] = _pick_sky()
		_paint_sky()
	race.go(_pick_acts())
	mine()["acts"] = race.plan_ids()
	_radio([tr(str(_sky().get("radio", "")))])


## So many of the mishaps, never the same handful twice running.
func _pick_acts() -> Array[String]:
	var last: Array = mine().get("acts", [])
	var all: Array = (cfg["acts"] as Dictionary).keys()
	var out: Array[String] = []
	for turn: int in 8:
		all.shuffle()
		out.assign(all.slice(0, int(cfg["mishaps"])))
		if out.any(func(a: String) -> bool: return not a in last):
			break
	return out


func _sky() -> Dictionary:
	for e: Dictionary in cfg["weather"]:
		if str(e["id"]) == str(mine().get("sky", "")):
			return e
	return cfg["weather"][0]


## A weather joke that fits the hour and has not been told lately.
func _pick_sky() -> String:
	var director: SkyDirector = fun.world.get("sky_director") as SkyDirector
	var now: String = "clear"
	if fun.is_night():
		now = "night"
	elif director != null and director.clouds > 0.55:
		now = "cloud"
	var told: Array = mine().get("told", [])
	var fits: Array[String] = []
	for turn: int in 2:
		for e: Dictionary in cfg["weather"]:
			if str(e["when"]) in ["any", now] and not str(e["id"]) in told:
				fits.append(str(e["id"]))
		if not fits.is_empty():
			break
		told = [str(mine().get("sky", ""))]
	var id_: String = fits.pick_random()
	told.append(id_)
	mine()["told"] = told
	return id_


## Lumi stands at a pennant: it goes up, and its robot has seen it.
func _cheer() -> void:
	if race == null or board == null or not race.may_choose():
		return
	for k: int in pennants.size():
		if fun.near_m(pennants[k].global_position) > CHEER_M or k == _cheering():
			continue
		var was: int = _cheering()
		mine()["cheer"] = k
		_slide(k, Props.FLAG_HIGH)
		if was >= 0:
			_slide(was, Props.FLAG_LOW)
		race.greet(k)
		Race.sound("tw_fun_pennant_up", "sweep", pennants[k].global_position, 1.35, -10.0)
		return


func _slide(k: int, to: float) -> void:
	var flag: Node3D = pennants[k].get_node("Flag")
	flag.create_tween().tween_property(flag, "position:y", to, 0.9).set_trans(Tween.TRANS_SINE)


func _on_happened(act: String, a: int, b: int) -> void:
	var line: String = tr(str((cfg["acts"][act] as Array).pick_random()))
	_radio([line % ([cfg["boats"][a], cfg["boats"][b]] if b >= 0 else [cfg["boats"][a]])])


func _on_won(k: int) -> void:
	var my: Dictionary = mine()
	var all: Array = wins()
	all[k] += 1
	my["wins"] = all
	my["races"] = int(my.get("races", 0)) + 1
	my["last"] = k
	my["held"] = true
	Props.set_tally(board, all)
	Props.set_hoist(board, k)
	var up: Node3D = board.get_node("Hoist")
	up.position.y = Props.HOIST_LOW
	if _hoist != null:
		_hoist.kill()
	_hoist = up.create_tween()
	_hoist.tween_property(up, "position:y", Props.HOIST_HIGH, 3.2).set_trans(Tween.TRANS_SINE)
	Race.sound("tw_fun_regatta_win", "fanfare", board.global_position, 1.0, -9.0)
	_radio([tr(str((cfg["finish"] as Array).pick_random())) % str(cfg["boats"][k])])
	if fun.near_m(stage.global_position) < HEAR_M:
		_chat_in = 9.0
		if not bool(my.get("gift", false)):
			my["gift"] = true
			fun.gift(fun.lumi.global_position, float(cfg["gift_income_s"]), int(cfg["gift_parts"]))


# --- Talk -----------------------------------------------------------------------------------------

## The race is spoken only while Lumi is there to see it and WREN has nothing else to say.
func _radio(lines: Array[String]) -> void:
	var wren: Wren = fun.world.get("wren") as Wren
	if stage == null or fun.near_m(stage.global_position) > HEAR_M or not fun.at_ease() or wren == null or wren.queued() > 0:
		return
	if wren.awake() or DevHooks.has("tw-fun"):
		fun.radio(lines)


func _invite() -> void:
	if board == null or bool(mine().get("said", false)) or not fun.may_speak() or fun.near_m(stage.global_position) > GONE_M * 0.6:
		return
	mine()["said"] = true
	var all: Array = cfg["invite"]
	var k: int = mini(int(mine().get("races", 0)), all.size() - 1)
	var line: Array[String] = [tr(str(all[k])) % HubPlan.hub_name(Fun.PLANET, stage_site)]
	var wren: Wren = fun.world.get("wren") as Wren
	if wren != null and (wren.awake() or DevHooks.has("tw-fun")):
		fun.radio(line)


func _small_talk(dt: float) -> void:
	if _chat_in < 0.0:
		return
	_chat_in -= dt
	if _chat_in >= 0.0:
		return
	if fun.near_m(stage.global_position) > HEAR_M or not fun.at_ease():
		return
	var kind: String = "chat_any"
	if _cheering() >= 0 and randf() < 0.8:
		kind = "chat_won" if _cheering() == int(mine().get("last", -1)) else "chat_lost"
	fun.chat("regatta", (cfg[kind] as Array).pick_random())


# --- For the preview tool -------------------------------------------------------------------------

func demo(p: Node) -> void:
	p.story_told()
	if p.resuming():
		await _demo_resume(p)
		return
	await p.awake_all()
	if DevHooks.has("tw-fun-sites"):  # dev: which islands have room for it
		_laying = true
		for site: int in 12:
			if await p.fly(site):
				_demo_clean(site)
				var t0: float = p.now()
				var spot: Array = await _look_for(site)
				print("[tw-fun] site %d: %s, looked %.1f s" % [site, "none" if spot.is_empty() else "size %.2f, %d m from the pad" % [spot[2], fun.pad(site).distance_to(spot[0])], p.now() - t0])
		return
	var first: int = -1
	for site: int in [5, 1, 4, 8, 0, 3]:
		if not await p.fly(site):
			continue
		_demo_clean(site)
		_wait = 0.0
		if await p.until(func() -> bool: return board != null, 60.0):
			first = site
			break
		print("[tw-fun] no room for a regatta at site %d" % site)
	p.say("a course at an island (site %d)" % first, first >= 0)
	if first < 0:
		return
	var spot: Array = _saved_spot(first)
	print("[tw-fun] course size %.2f, %d m from the pad, %d boats" % [spot[2], fun.pad(first).distance_to(spot[0]), race.racers.size()])
	await _demo_look(p, "shore")
	p.say("board and pennants stand on dry ground", TargetReach.for_world(fun.world, true).reach(board.global_position - board.global_basis.z * -2.0) == "")
	await p.stand_at(pennants[3].global_position, 1.0)
	p.say("standing at a pennant picks its boat", await p.until(func() -> bool: return _cheering() == 3, 4.0))
	await p.stand_at(pennants[1].global_position, 1.0)
	p.say("another pennant changes it", await p.until(func() -> bool: return _cheering() == 1, 4.0))
	await p.seconds(1.0)
	await p.pic("pennant")
	await p.stand_at(board.global_position, 2.0)
	p.say("the board offers the race: '%s'" % p.prompt(), p.prompt().contains(str(cfg["boats"][1])))
	await p.pic("board")
	await _demo_race(p, first, true)
	p.say("the tally counts one race", wins().reduce(func(a: int, n: int) -> int: return a + n) == 1 and int(mine()["races"]) == 1)
	var acts: Array = mine()["acts"]
	await p.stand_at(board.global_position, 2.0)
	await p.press()
	p.say("a second race with other mishaps %s, then %s" % [acts, mine()["acts"]], race.mode == "greet" and acts.any(func(a: String) -> bool: return not a in mine()["acts"]))
	if DevHooks.has("tw-fun-save"):
		p.save_and_quit()
		return
	# He walks off in the middle of it, by rocket.
	await p.seconds(12.0)
	var second: int = -1
	for site: int in [1, 4, 8, 5, 0, 3]:
		if site == first or not await p.fly(site):
			continue
		p.say("the first island's boats are gone", stage == null or stage_site != first)
		_demo_clean(site)
		_wait = 0.0
		if second < 0 and await p.until(func() -> bool: return stage != null, 30.0):
			came(first)  # as if he left while it is being built
		if await p.until(func() -> bool: return board != null and not _laying, 60.0):
			second = site
			break
	p.say("the next regatta is on another island (site %d), its joke '%s'" % [second, mine()["sky"]], second >= 0 and int(mine()["at"]) == second and not bool(mine()["held"]))
	if second >= 0:
		await _demo_look(p, "second")
		await p.stand_at(board.global_position, 2.0)
		await _demo_race(p, second, false)
		p.say("the tally holds both islands' races", int(mine()["races"]) == 2)


## Makes the sea and shore of an island as clean as the robots leave it.
func _demo_clean(site: int) -> void:
	for c: int in fun.field.grid.cells_within(fun.pad(site).normalized(), 230.0):
		fun.field.force_clean(c)


func _demo_look(p: Node, name_: String) -> void:
	if not p.pictures():
		return
	var up: Vector3 = stage.global_position.normalized()
	var out: Vector3 = race._out
	await p.pic(name_, stage.global_position + out * 9.0 + up, stage.global_position - out * 9.0 + up * 4.2 + race._along * 3.0)
	await p.pic(name_ + "_boats", race._spot(Vector2(0, 12)) + up * 0.8, race._spot(Vector2(-6, 4)) + up * 2.6)


func _demo_race(p: Node, site: int, pics: bool) -> void:
	await p.press()
	p.say("E starts the race", race.mode == "greet")
	var t0: float = p.now()
	var seen: Array = []
	race.happened.connect(func(act: String, a: int, _b: int) -> void: seen.append([act, a]))
	var worst: float = INF
	var wet: bool = true
	var n: int = 0
	while race.mode != "ready" and p.now() - t0 < 150.0:
		await get_tree().process_frame
		for i: int in 5:
			var a: Race.Racer = race.racers[i]
			wet = wet and fun.field.is_water(fun.field.hex_at_exact(a.node.global_position))
			for j: int in range(i + 1, 5):
				worst = minf(worst, a.pos.distance_to(race.racers[j].pos))
		if pics and p.pictures():
			if n < seen.size() and race.racers[seen[n][1]].act_t > 3.2:
				var r: Race.Racer = race.racers[seen[n][1]]
				var at: Vector3 = r.node.global_position
				await p.pic("act_" + str(seen[n][0]), at + at.normalized() * 0.9, race._spot(r.pos + Vector2(3.0, -8.5)) + at.normalized() * 3.4)
				if n == 0:
					await p.pic("from_shore", race._spot(Vector2(0, 26)), stage.global_position - race._out * 3.0 + at.normalized() * 2.6)
				n += 1
	p.say("race over in %.0f s, won by %s, mishaps %s" % [p.now() - t0, cfg["boats"][maxi(race.winner, 0)], seen], race.mode == "ready" and race.winner >= 0)
	p.say("no boat left the water, none closer than %.1f m" % worst, wet and worst > 1.4)
	p.say("the winner's pennant is up", int(mine()["last"]) == race.winner and (board.get_node("Hoist") as Node3D).position.y > 4.0)
	if pics:
		await p.pic("won")
		await _demo_look(p, "after")


func _demo_resume(p: Node) -> void:
	var site: int = int(mine().get("at", -1))
	p.say("the state came back: site %d, %d race(s), wins %s" % [site, int(mine().get("races", 0)), wins()], site >= 0 and int(mine().get("races", 0)) == 1)
	p.say("the regatta stands where it was", await p.until(func() -> bool: return board != null, 90.0) and stage_site == site)
	if board == null:
		return
	p.say("the winner's pennant still flies", (board.get_node("Hoist") as Node3D).get_child_count() == 1 and (board.get_node("Hoist") as Node3D).position.y > 4.0)
	await p.stand_at(board.global_position, 2.0)
	p.say("it can be sailed again: '%s'" % p.prompt(), p.prompt().contains("again"))
	await p.press()
	p.say("and starts", race.mode == "greet")
