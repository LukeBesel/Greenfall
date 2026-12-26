class_name Races
extends Node3D
## Races for fun, beside the story: a painted board stands at the start, E there and Lumi races a robot
## of the crew over the course, through the gates in order. On foot, on the hover-sled or with
## Tidewell's mail boat, whose courses lead through the stone arches. Losing costs nothing and the start
## is where the finish is, so the next try is one press away. Nothing in the story asks for a race.
##
## Which races there are, how fast the robots go and what is to win: data/races.json. The courses:
## data/race_courses/<planet>.json, laid out by tools/race_bake.gd. The robot: race_rival.gd. Looks:
## race_props.gd. The clock and the words on screen: race_hud.gd.
## Saved: GameState.flags["races"][id] = {"best": s, "won": bool, "tries": n}, stats "races_won" (each
## race once), "race_<id>" (1 once won) and "races_all_here" (1 once every race of this planet is won).
## Dev: --race=ID plays one with a test driver (tools/race_play.gd), --race-open opens all of them.

signal ended(id: String, won: bool, seconds: float)

const Way := preload("res://planet/races/race_way.gd")
const Props := preload("res://planet/races/race_props.gd")
const Rival := preload("res://planet/races/race_rival.gd")
const Hud := preload("res://planet/races/race_hud.gd")
const Guide := preload("res://planet/races/race_guide.gd")
const PATH: String = "res://data/races.json"
const NEAR_M: float = 300.0     # the board and the line stand while Lumi is this near the start
const ARCH_M: float = 520.0
const POLL_S: float = 0.5
const COUNT_S: float = 3.0
const CLEAR_M: float = 2.4      # so far to each side of the way no trash may lie
const LANE_M: float = 2.2       # Lumi starts this far right of the middle, the robot left of it
const LOST_M: Dictionary = {"foot": 45.0, "sled": 70.0, "boat": 110.0}
const LOST_S: float = 7.0       # so long off the course and the race is over
const OFF_WAY_M: float = 16.0
const LATE_S: float = 25.0      # and so long after the robot is home
const BOARD_M: Dictionary = {"foot": 3.2, "sled": 4.0, "boat": 13.0}

var world: Node
var so: SliceOrbit
var lumi: Patch
var planet: String = ""
var defs: Array[Dictionary] = []
var hud: Hud
var run: Dictionary = {}         # the race that is on: see _start()
var _ways: Dictionary = {}       # id -> Way
var _stands: Dictionary = {}     # id -> Node3D
var _arches: Dictionary = {}     # "id:n" -> Node3D
var _wait: float = 0.0
var _result_t: float = 0.0
var _lines := preload("res://planet/races/race_lines.gd").new()
var _cells: Dictionary = {}      # race id -> course_cells
var _grip: Dictionary = {}       # the sled's own handling, kept during a race on ice
var _boost: float = 0.0          # the boat's own boost, kept during a race that has a stronger one
var _plough: float = 0.0         # the boat's own speed in trash, kept during a race

static var _all: Array = []
static var _guide_cfg: Dictionary = {}


static func attach(p_so: SliceOrbit) -> Races:
	var r := Races.new()
	r.name = "Races"
	r.so = p_so
	r.world = p_so.w
	p_so.w.add_child(r)
	return r


## Whether a race is on in this world, or a yard game (planet/games/): storms, visits and story lines wait for both.
static func running(p_world: Node) -> bool:
	if YardGames.running(p_world):
		return true
	var r := p_world.get_node_or_null("Races") as Races
	return r != null and not r.run.is_empty()


## A race or its result is on screen: no other card may lie over it.
static func on_screen(p_world: Node) -> bool:
	if YardGames.on_screen(p_world):
		return true
	var r := p_world.get_node_or_null("Races") as Races
	return r != null and (not r.run.is_empty() or r._result_t > 0.0)


## Every race of the game as in data/races.json.
static func all() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))["races"]
	return _all


static func saved(id: String) -> Dictionary:
	var f: Variant = GameState.flags.get("races")
	if not f is Dictionary:
		f = {}
		GameState.flags["races"] = f
	if not (f as Dictionary).get(id) is Dictionary:
		f[id] = {}
	return f[id]


static func won(id: String) -> bool:
	return bool(saved(id).get("won", false))


func _ready() -> void:
	planet = PlanetCfg.current_or("verdance")
	var path: String = "res://data/race_courses/%s.json" % planet
	if not FileAccess.file_exists(path):
		set_process(false)
		set_physics_process(false)
		return
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var courses: Dictionary = file["courses"] if int(file.get("seed", -1)) == so.globe.seed_value else {}
	for d: Dictionary in all():
		if d["planet"] == planet and courses.has(d["id"]):
			var def: Dictionary = d.duplicate()
			def["laid"] = courses[d["id"]]
			defs.append(def)
			_ways[d["id"]] = Way.new(_points(def["laid"]["way"]), so.globe.terrain.R)
	TrashPileView.keep_free = _on_a_course
	hud = Hud.new()
	add_child(hud)
	_wait = 1.0


func _exit_tree() -> void:
	_lines.cancel(world)
	if not run.is_empty():
		Subtitles.race_hold(false)
	if _plough > 0.0 and is_instance_valid(_mail()) and _mail().get("boat") != null:  # left in the middle of a race
		_mail().get("boat").get("cfg")["plough_ms"] = _plough


## A car at the foot of a trash heap stays until the whole heap is gone, also when the course beside
## it is clean: none lies on a course.
func _on_a_course(at: Vector3, room: float) -> bool:
	var d: Vector3 = at.normalized()
	for def: Dictionary in defs:
		var way: Way = _ways[def["id"]]
		if def["ride"] != "boat" and d.angle_to(way.at(way.nearest_m(d))) * way.radius < room + CLEAR_M:
			return true
	return false


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _points(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for a: Array in list:
		out.append(_v(a).normalized())
	return out


func def_of(id: String) -> Dictionary:
	for d: Dictionary in defs:
		if d["id"] == id:
			return d
	return {}


func way_of(id: String) -> Way:
	return _ways.get(id)


# --- Where things stand -----------------------------------------------------------------------------

func spot_at(d: Vector3, ride: String) -> Vector3:
	var g: Vector3 = so.globe.terrain.ground(d)
	return g - d * SphereWater.BELOW_LAND if ride == "boat" else g


func _frame(d: Vector3, on: Vector3, ride: String, side: float = 0.0) -> Transform3D:
	var up: Vector3 = d
	if side != 0.0:
		up = (d * so.globe.terrain.R + on.cross(d).normalized() * side).normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(up, on.slide(up).normalized()), spot_at(up, ride))


## The line's frame, `side` metres to the right of its middle, -Z the way on.
func start_xf(id: String, side: float = 0.0, back: float = 0.0) -> Transform3D:
	var way: Way = _ways[id]
	var t: Transform3D = _frame(way.at(0.0), way.ahead(0.0), def_of(id)["ride"], side)
	if back != 0.0:
		t = _frame((t.origin + t.basis.z * back).normalized(), -t.basis.z, def_of(id)["ride"])
	return t


## The same line turned to face whoever comes home: a course may come in from another side than it sets off
## to. Lumi ran past the end of a line that stood along his way.
func finish_xf(id: String) -> Transform3D:
	var way: Way = _ways[id]
	return _frame(way.at(0.0), home_on(way), def_of(id)["ride"])


## Which way Lumi crosses the finish: as he comes over the last metres, not as the very end is bent to meet the start.
static func home_on(way: Way) -> Vector3:
	var end: Vector3 = way.at(way.length_m())
	return (end - way.at(way.length_m() - 12.0)).slide(end).normalized()


## The cloth turns from the start to the finish while Lumi is far off, and back when the race is over.
func _turn_line(id: String, home: bool) -> void:
	if _stands.has(id):
		(_stands[id].get_node("Line") as Node3D).global_transform = finish_xf(id) if home else start_xf(id)


func board_xf(def: Dictionary) -> Transform3D:
	var side: float = 9.5 if def["ride"] == "boat" else float(def["course"].get("board_m", 4.6))
	var t: Transform3D = start_xf(def["id"], side, 1.0)
	return Transform3D(Basis(t.basis.y, -0.5) * t.basis, t.origin)  # its front looks to whoever comes to the line


# --- Which races are open ---------------------------------------------------------------------------

func _mail() -> Node:
	return world.find_child("MailRun", true, false) if planet == "tidewell" else null


## Whether a race is there to be seen at all.
func offered(def: Dictionary) -> bool:
	if DevHooks.has("race-open") or DevHooks.has("race"):
		return true
	if def.has("after") and not won(def["after"]):
		return false
	match def["ride"]:
		"boat":  # once the mail is out and the boat is Lumi's own
			var mail: Node = _mail()
			return mail != null and mail.get("ready_") and mail.get("boat") != null and int(mail.call("leg_now")) >= int(mail.call("legs"))
		"sled":
			return HoverSled.owned_tier() > 0 and _awake(def)
	return _awake(def)


func _awake(def: Dictionary) -> bool:
	var site: int = int(def["course"]["site"])
	return HubPlan.is_home(planet, site) or HubPlan.woken(site)


## Hexes of the course still under trash (a boat pushes it aside).
func trash_left(def: Dictionary) -> int:
	if def["ride"] == "boat" or DevHooks.has("race-open"):
		return 0
	var field: SphereField = world.get("field") as SphereField
	return course_cells(def).reduce(func(n: int, c: int) -> int: return n + int(field.counts_hex(c) and field.hex_clean[c] == 0), 0)


## The hexes a course on land runs through.
func course_cells(def: Dictionary) -> Array:
	var id: String = def["id"]
	if _cells.has(id):
		return _cells[id]
	var way: Way = _ways[id]
	var seen: Dictionary = {}
	for m: int in range(0, int(way.length_m()), 3):
		var side: Vector3 = way.ahead(m).cross(way.at(m)) * CLEAR_M / way.radius
		for k: int in [-1, 0, 1]:
			seen[so.globe.grid.cell_at((way.at(m) + side * k).normalized())] = true
	_cells[id] = seen.keys()
	return _cells[id]


func _prompt(def: Dictionary) -> String:
	if not run.is_empty():
		return ""
	var left: int = int(def.get("_left", 0))
	if left > 0:
		return "~ " + tr("Course blocked. Hexes left to clean: %d") % left
	if def["ride"] == "boat" and not _aboard():
		return "~ " + tr("Board the mail boat to race here.")
	if is_hunt(def):
		return tr("%s   race against the clock") % "E"
	return tr("%s   race %s") % ["E", rival_name(def)]


func _aboard() -> bool:
	var mail: Node = _mail()
	return mail != null and mail.get("boat") != null and bool(mail.get("boat").get("aboard"))


## The numbers of the light and the arrows that show the way, for one ride.
static func guide_cfg(ride: String) -> Dictionary:
	if _guide_cfg.is_empty():
		_guide_cfg = (JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary)["guide"]
	return _guide_cfg[ride]


## Flags to fetch in any order, against the clock and without a robot.
static func is_hunt(def: Dictionary) -> bool:
	return bool(def["course"].get("flags", false))


static func prize_name(def: Dictionary) -> String:
	var prize: Dictionary = def["prize"]
	if prize.has("song"):
		return TranslationServer.translate("CD: %s") % Tunes.title(prize["song"])
	if prize.has("parts"):
		return TranslationServer.translate("+%d Parts") % int(prize["parts"])
	return TranslationServer.translate(str(prize["name"]))


static func rival_name(def: Dictionary) -> String:
	return TranslationServer.translate(str(def["rival"])) if str(def["rival"]) != "" else ""


# --- Every half second: what stands and what does not -------------------------------------------------

func _process(delta: float) -> void:
	if _result_t > 0.0:
		_result_t -= delta
		if _result_t <= 0.0 and run.is_empty():
			hud.hide_all()
	_lines.tick(world, delta, _result_t)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if lumi == null:
		lumi = world.get("patch") as Patch
		if lumi == null or world.get("interactables") == null:
			lumi = null
			return
	for def: Dictionary in defs:
		_tend(def)


func _tend(def: Dictionary) -> void:
	var id: String = def["id"]
	var open: bool = offered(def)
	var gates: Array = def["laid"]["gates"]
	for i: int in gates.size():
		if gates[i]["look"] != "new_arch":
			continue
		var key: String = "%s:%d" % [id, i]
		var at: Vector3 = spot_at(_v(gates[i]["at"]), "boat")
		var near: bool = at.distance_to(lumi.global_position) < ARCH_M
		if near and not _arches.has(key):
			var a: Node3D = Props.arch()
			add_child(a)
			a.global_transform = _frame(_v(gates[i]["at"]), _v(gates[i]["on"]), "boat")
			_arches[key] = a
		elif not near and _arches.has(key):
			(_arches[key] as Node3D).queue_free()
			_arches.erase(key)
	var far: float = start_xf(id).origin.distance_to(lumi.global_position)
	var on: bool = open and (far < NEAR_M or run.get("id") == id)
	if on and not _stands.has(id):
		_put_up(def)
	elif not on and _stands.has(id) and run.get("id") != id:
		_take_down(id)
	if on and far < 60.0:
		def["_left"] = trash_left(def)


func _put_up(def: Dictionary) -> void:
	var id: String = def["id"]
	var boat: bool = def["ride"] == "boat"
	var root := Node3D.new()
	add_child(root)
	var line: Node3D = Props.line(8.0 if boat else 4.0, boat)
	line.name = "Line"
	root.add_child(line)
	line.global_transform = start_xf(id)
	var board: Node3D = Props.board(tr(str(def["name"])), ["", "", ""], boat)
	board.name = "Board"
	root.add_child(board)
	board.global_transform = board_xf(def)
	_stands[id] = root
	_write_board(def)
	var use: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = use.register(board, BOARD_M[def["ride"]], _prompt.bind(def), _press.bind(def), func() -> bool: return run.is_empty() and not _busy())
	use.mark_build(e, true)
	e["over_sled"] = true


func _take_down(id: String) -> void:
	var root: Node3D = _stands[id]
	(world.get("interactables") as Interactables).unregister(root.get_node("Board"))
	root.queue_free()
	_stands.erase(id)


func _write_board(def: Dictionary) -> void:
	if not _stands.has(def["id"]):
		return
	var board: Node3D = (_stands[def["id"]] as Node3D).get_node("Board")
	var mine: Dictionary = saved(def["id"])
	Props.set_line(board, 0, tr("Flags in any order") if is_hunt(def) else tr("Against %s") % rival_name(def))
	Props.set_line(board, 1, tr("Target time: %s") % Hud.clock_text(float(def["rival_s"]) + float(def.get("behind_s", 0.0))))
	Props.set_line(board, 2, tr("Your best: %s") % Hud.clock_text(float(mine["best"])) if mine.has("best") else tr("Prize: %s") % prize_name(def))


func _busy() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	return sites != null and sites.hop != null and sites.hop.flying or bool(world.get("launching"))


# --- The race ---------------------------------------------------------------------------------------

func _press(def: Dictionary) -> void:
	if int(def.get("_left", 0)) > 0 or (def["ride"] == "boat" and not _aboard()) or not run.is_empty():
		return
	start(def["id"])


func start(id: String) -> void:
	var def: Dictionary = def_of(id)
	var ride: String = def["ride"]
	var sled: HoverSled = OrbitSites.of(world).sled
	if ride == "sled" and not sled.mounted:
		sled.mount()
	elif ride != "sled" and sled.mounted:
		sled.dismount()
	if ride == "boat":  # in a race the trash it pushes aside does not slow it
		var boat_cfg: Dictionary = _mail().get("boat").get("cfg")
		_plough = float(boat_cfg["plough_ms"])
		boat_cfg["plough_ms"] = boat_cfg["clean_ms"]
		_boost = lumi.sphere_motor.boost_mult
		lumi.sphere_motor.boost_mult = float(def.get("boost", _boost))
	var rival: Rival = null
	if not is_hunt(def):
		rival = Rival.new()
		add_child(rival)
		rival.setup(_ways[id], ride, def, spot_at.bind(ride))
		rival.name_ = rival_name(def)
	var root := Node3D.new()   # the gates, only while the race is on
	add_child(root)
	run = {"id": id, "def": def, "ride": ride, "phase": "count", "t": 0.0, "next": 0, "m": 0.0, "rival": rival, "root": root,
		"gates": def["laid"]["gates"], "mats": [], "lost": 0.0, "was": 0.0, "said": -1, "count": COUNT_S, "flags": {}, "nodes": [], "limit": float(def["rival_s"]), "behind": float(def.get("behind_s", 0.0))}
	_lines.before(world, id)
	Subtitles.race_hold(true)
	_weather(str(def.get("weather", "")))
	_slip(float(def.get("grip", 1.0)))
	for g: Dictionary in run["gates"]:
		if str(g["look"]).ends_with("arch"):
			continue
		var n: Node3D
		match str(g["look"]):
			"flag": n = Props.flag(ride == "boat")
			"buoys": n = Props.buoys(float(g["half"]))
			_: n = Props.flags(float(g["half"]))
		run["nodes"].append(n)
		root.add_child(n)
		n.global_transform = _frame(_v(g["at"]), _v(g["on"]), ride)
		if rival == null:  # any order: every flag still to fetch has a slim light of its own
			n.add_child(Guide.beam(guide_cfg(ride), 0.45))
	for p: Dictionary in def["laid"]["pads"]:
		var n: Node3D = Props.mat(ride == "boat")
		root.add_child(n)
		n.global_transform = _frame(_v(p["at"]), _v(p["on"]), ride)
		run["mats"].append({"at": n.global_position, "rest": 0.0})
	var light: Node3D = Props.beacon()
	root.add_child(light)
	run["light"] = light
	var guide := Guide.new()
	root.add_child(guide)
	guide.setup(guide_cfg(ride), _frame.bind(ride), def["laid"]["pads"])
	run["guide"] = guide
	_to_line()
	_light_next()
	saved(id)["tries"] = int(saved(id).get("tries", 0)) + 1
	hud.hide_all()
	hud.open(tr(str(def["name"])))
	if rival != null:
		hud.show_run(0.0, 1, (run["gates"] as Array).size(), 0.0, rival.name_)
	else:
		hud.show_flags(0, (run["gates"] as Array).size(), run["limit"])
	if float(run["behind"]) > 0.0:
		hud.note(tr("%s starts %d seconds after you.") % [rival.name_, int(run["behind"])], 4.5)
	elif rival == null:
		hud.note(tr("Get every flag in any order, then return to the start."), 4.5)
	_result_t = 0.0


## Lumi on the line, looking down the course, with a full boost.
func _to_line() -> void:
	var t: Transform3D = start_xf(run["id"], LANE_M * (1.6 if run["ride"] == "boat" else 1.0), 1.5)
	if run["ride"] == "boat":
		_mail().get("boat").call("carry", t.origin, -t.basis.z)
	else:
		lumi.place_on_sphere(t.origin + t.basis.y * (HoverSled.RIDE_LIFT if run["ride"] == "sled" else 0.0), -t.basis.z)
		(so.cam as SphereCam).reset_frame(-t.basis.z)
	lumi.sphere_motor.hv = Vector3.ZERO
	lumi.boost_charge.refill()
	so.set_input(false)


func _physics_process(delta: float) -> void:
	if run.is_empty():
		return
	if not is_instance_valid(lumi) or _busy():
		_close(false)
		return
	match run["phase"]:
		"count": _count(delta)
		"race": _race(delta)
		"home": _home(delta)


## Arrows on the ground from Lumi on to the gate, the flag or the line that comes next.
func _arrows(delta: float) -> void:
	var way: Way = _ways[run["id"]]
	var gates: Array = run["gates"]
	var m: float = run["m"]
	var to: int = run["next"] if run["rival"] != null or int(run["next"]) >= gates.size() else int(run.get("lit", 0))
	var to_m: float = way.length_m()
	if to < gates.size():
		to_m = gates[to]["m"]
	elif run["rival"] == null and m < to_m * 0.5:
		to_m = 0.0  # home the short way
	var guide: Guide = run["guide"]
	if run["rival"] == null and way.at(m).angle_to(lumi.global_position.normalized()) * way.radius > OFF_WAY_M:
		guide.clear_trail()  # on a way of his own: the light in the sky is enough
	else:
		guide.trail(way, m, to_m, run["rival"] == null, delta)


func _count(delta: float) -> void:
	_arrows(delta)
	run["count"] = float(run["count"]) - delta
	lumi.sphere_motor.hv = Vector3.ZERO
	var n: int = ceili(run["count"])
	if run["rival"] != null:
		(run["rival"] as Rival).run(0.0, delta, lumi.global_position)
	if n != int(run["said"]):
		run["said"] = n
		hud.count(str(n) if n > 0 else tr("Go!"))
		Audio.play("blip" if n > 0 else "confirm", 0.9 if n > 0 else 1.2, -4.0)
	if n <= 0:
		run["phase"] = "race"
		so.set_input(true)


func _race(delta: float) -> void:
	var t: float = float(run["t"]) + delta
	run["t"] = t
	if t > 0.9:
		hud.count("")
	var way: Way = _ways[run["id"]]
	var p: Vector3 = lumi.global_position
	if run["rival"] == null:
		_hunt(t, delta, p, way)
		return
	var gates: Array = run["gates"]
	var next: int = run["next"]
	var rival: Rival = run["rival"]
	var behind: float = run["behind"]
	rival.run(maxf(t - behind, 0.0), delta, p)
	# How far he is: looked for between the last gate and a little past the next one.
	var lo: float = float(gates[next - 1]["m"]) if next > 0 else 0.0
	var hi: float = float(gates[next]["m"]) if next < gates.size() else way.length_m()
	run["m"] = way.nearest_m(p, lo, hi)
	_mats(p, delta)
	if _through(next, p):
		next += 1
		run["next"] = next
		if next > gates.size():
			_finish(t)
			return
		Audio.play("ding", 0.94 + 0.012 * next, -9.0)
		_light_next()
		if next == maxi(1, gates.size() / 2):
			_turn_line(run["id"], true)
	_arrows(delta)
	hud.show_run(t, next + 1, gates.size(), rival.clock_at(run["m"]) + behind - t, rival.name_)
	if not _still_on(way, p, delta, t) and t > rival.total_s + behind + LATE_S:
		_lose(t)


## Off the course for long, off the boat or the sled: the race is over. True if it ended so.
func _still_on(way: Way, p: Vector3, delta: float, t: float) -> bool:
	var off: float = way.at(run["m"]).angle_to(p.normalized()) * way.radius
	run["lost"] = float(run["lost"]) + delta if off > float(LOST_M[run["ride"]]) else 0.0
	if float(run["lost"]) > 1.5:
		hud.note(tr("Back to the course"), 0.6)
	var ride_ok: bool = _aboard() if run["ride"] == "boat" else OrbitSites.of(world).sled.mounted == (run["ride"] == "sled")
	if float(run["lost"]) <= LOST_S and ride_ok:
		return false
	_close(false)
	hud.open(tr("Race stopped"))
	hud.result(t, tr("Try again at the board."))
	_result_t = 4.0
	return true


## The flag hunt: every flag once, in any order, then over the line before the time is up.
func _hunt(t: float, delta: float, p: Vector3, way: Way) -> void:
	var gates: Array = run["gates"]
	var got: Dictionary = run["flags"]
	run["m"] = way.nearest_m(p)
	_mats(p, delta)
	var reach: float = 7.0 if run["ride"] == "boat" else 2.6
	for i: int in gates.size():
		if got.has(i) or (p - spot_at(_v(gates[i]["at"]), run["ride"])).slide(p.normalized()).length() > reach:
			continue
		got[i] = true
		var n: Node3D = run["nodes"][i]
		Vfx.burst("puff", n.global_position + n.global_basis.y, Color(0.95, 0.75, 0.5, 0.7), 1.4)
		n.visible = false
		Audio.play("ding", 0.94 + 0.012 * got.size(), -9.0)
	if got.size() == gates.size() and int(run["next"]) < gates.size():
		run["next"] = gates.size()
		_light_next()
	elif got.size() < gates.size():
		_light_near(p)
	elif (p - way.at(0.0) * p.length()).length() < (8.4 if run["ride"] == "boat" else 4.4):  # home, from any side
		_finish(t)
		return
	_arrows(delta)
	hud.show_flags(got.size(), gates.size(), float(run["limit"]) - t)
	if not _still_on(way, p, delta, t) and t > float(run["limit"]):
		_lose(t)


## The light stands at the flag nearest to Lumi: a hint, not an order.
func _light_near(p: Vector3) -> void:
	var gates: Array = run["gates"]
	var best: int = -1
	var best_m: float = INF
	for i: int in gates.size():
		var m: float = _v(gates[i]["at"]).angle_to(p.normalized())
		if m < best_m and not (run["flags"] as Dictionary).has(i):
			best_m = m
			best = i
	var lit: int = run.get("lit", -1)
	if best < 0 or best == lit:
		return
	# It stays with the flag he is on his way to until another one is clearly nearer.
	if lit >= 0 and not (run["flags"] as Dictionary).has(lit) and best_m > 0.6 * _v(gates[lit]["at"]).angle_to(p.normalized()):
		return
	run["lit"] = best
	var light: Node3D = run["light"]
	light.global_transform = _frame(_v(gates[best]["at"]), _v(gates[best]["on"]), run["ride"])
	(run["guide"] as Guide).aim(light.global_transform)
	Props.spread(light, 2.2 if run["ride"] == "boat" else 1.0)
	hud.point_to(light.global_position + light.global_basis.y * 2.0)


## Whether Lumi has just gone through a gate (or, after the last one, over the line).
func _through(i: int, p: Vector3) -> bool:
	var gates: Array = run["gates"]
	var at: Vector3
	var on: Vector3
	var half: float = 8.4 if run["ride"] == "boat" else 4.4
	if i < gates.size():
		at = _v(gates[i]["at"])
		on = _v(gates[i]["on"])
		half = float(gates[i]["half"]) + (1.2 if run["ride"] == "boat" else 0.7)
	else:
		at = (_ways[run["id"]] as Way).at(0.0)
		on = home_on(_ways[run["id"]])
	var v: Vector3 = p - at * p.length()
	var past: float = v.dot(on)
	var side: float = absf(v.dot(on.cross(at).normalized()))
	var was: float = run["was"]
	run["was"] = past
	if absf(past) > 40.0 or was > 0.0 or past <= 0.0 or was < -12.0:
		return false
	if side <= half:
		run["was"] = -99.0
		return true
	if side < half + 25.0:
		hud.note(tr("Loop back to the green light."))
		Audio.play("blip", 0.6, -6.0)
	return false


func _mats(p: Vector3, delta: float) -> void:
	var wide: float = 3.4 if run["ride"] == "boat" else 1.9
	for mat: Dictionary in run["mats"]:
		mat["rest"] = maxf(0.0, float(mat["rest"]) - delta)
		if float(mat["rest"]) > 0.0 or (p - (mat["at"] as Vector3)).slide(p.normalized()).length() > wide:
			continue
		mat["rest"] = 4.0
		lumi.boost_charge.refill()
		Audio.play("charge", 1.25, -8.0)
		Vfx.burst("puff", mat["at"], Color(0.6, 0.93, 1.0, 0.6), 1.2)


func _light_next() -> void:
	var gates: Array = run["gates"]
	if run["rival"] == null and int(run["next"]) < gates.size():
		_light_near(lumi.global_position)
		return
	var i: int = run["next"]
	var light: Node3D = run["light"]
	run["was"] = -99.0
	if i < gates.size():
		light.global_transform = _frame(_v(gates[i]["at"]), _v(gates[i]["on"]), run["ride"])
		Props.spread(light, float(gates[i]["half"]))
	else:
		light.global_transform = finish_xf(run["id"]) if run["rival"] != null else start_xf(run["id"])
		Props.spread(light, 8.4 if run["ride"] == "boat" else 4.4)
	(run["guide"] as Guide).aim(light.global_transform)
	hud.point_to(light.global_position + light.global_basis.y * 2.0)


func _finish(t: float) -> void:
	var def: Dictionary = run["def"]
	var rival: Rival = run["rival"]
	var ahead: float = float(run["limit"]) + float(run["behind"]) - t
	var mine: Dictionary = saved(def["id"])
	var record: bool = not mine.has("best") or t < float(mine["best"])
	if record:
		mine["best"] = snappedf(t, 0.01)
	var first: bool = ahead >= 0.0 and not won(def["id"])
	run["phase"] = "home"
	run["won"] = ahead >= 0.0
	hud.point_to(Vector3.INF)
	(run["light"] as Node3D).visible = false
	(run["guide"] as Node3D).visible = false
	var words: String
	if rival == null:
		words = tr("All flags home! Margin: %.1f s") % ahead
	else:
		words = tr("You won! %.1f s ahead of %s") % [ahead, rival.name_] if ahead >= 0.0 else tr("First across: %s by %.1f s") % [rival.name_, -ahead]
	var more: String = tr("Your best time") if record and int(mine["tries"]) > 1 else ""
	if ahead >= 0.0:
		Audio.play("fanfare", 1.0, -5.0)
		if rival != null:
			rival.cheer()
	else:
		Audio.play("confirm", 0.8, -4.0)
	if first:
		mine["won"] = true
		GameState.stats["race_%s" % def["id"]] = 1
		GameState.stats["races_won"] = int(GameState.stats.get("races_won", 0)) + 1
		if defs.all(func(d: Dictionary) -> bool: return won(d["id"])):
			GameState.stats["races_all_here"] = 1  # the achievement "Local Champion"
		var prize := _prize(def)
		more = prize if more == "" else prize + "\n" + more
	elif ahead < 0.0 and def.has("tip"):
		EventBus.toast.emit(tr(str(def["tip"])), "hint")
	hud.result(t, words, more)
	_write_board(def)
	ended.emit(def["id"], ahead >= 0.0, t)


## The robot has long been home: Lumi is brought back to the line for another try.
func _lose(t: float) -> void:
	var def: Dictionary = run["def"]
	var back: Transform3D = start_xf(run["id"], LANE_M * 1.6, 3.0)
	if run["ride"] == "boat":
		_mail().get("boat").call("carry", back.origin, -back.basis.z)
	else:
		lumi.place_on_sphere(back.origin + back.basis.y * 0.3, -back.basis.z)
		(so.cam as SphereCam).reset_frame(-back.basis.z)
	run["phase"] = "home"
	run["won"] = false
	hud.point_to(Vector3.INF)
	hud.result(t, tr("Time's up. Race again?") if run["rival"] == null else tr("First across: %s. Race again?") % (run["rival"] as Rival).name_)
	if def.has("tip"):
		EventBus.toast.emit(tr(str(def["tip"])), "hint")
	ended.emit(def["id"], false, t)


## After the finish: the robot comes in as well, then the gates are taken away.
func _home(delta: float) -> void:
	run["t"] = float(run["t"]) + delta
	if run["rival"] != null:
		(run["rival"] as Rival).run(maxf(float(run["t"]) - float(run["behind"]), 0.0), delta, lumi.global_position)
	run["over"] = float(run.get("over", 0.0)) + delta
	if float(run["over"]) > 3.0:
		_close(true)
		_result_t = 5.0


## A race may bring a spell of its own (data/weather/<planet>.json), "" sends it away.
func _weather(spell: String) -> void:
	var w: PlanetWeather = PlanetWeather.of(world)
	if w != null:
		w.lend(spell)


## How well the sled holds the course: above 1 it turns and brakes harder than on a normal ride,
## below 1 it slides. 1 gives everything back.
func _slip(grip: float) -> void:
	var m: SphereMotor = lumi.sphere_motor if is_instance_valid(lumi) else null
	if m == null:
		return
	if grip != 1.0:
		_grip = {"accel": m.accel, "decel": m.decel, "turn_rate": m.turn_rate}
		m.accel *= grip
		m.decel *= grip
		m.turn_rate *= sqrt(grip)
	elif not _grip.is_empty():
		if OrbitSites.of(world).sled.mounted:  # got off in the middle: the sled has put its own back
			for k: String in _grip:
				m.set(k, _grip[k])
		_grip = {}


## Takes the course away. `keep`: the result stays on screen a while.
func _close(keep: bool) -> void:
	if run.is_empty():
		return
	_lines.closed(world, run, keep)
	if run["phase"] == "count":
		so.set_input(true)
	if _plough > 0.0 and _mail() != null and _mail().get("boat") != null:
		_mail().get("boat").get("cfg")["plough_ms"] = _plough
	_plough = 0.0
	if _boost > 0.0 and _aboard():  # off the boat he has his own again already
		lumi.sphere_motor.boost_mult = _boost
	_boost = 0.0
	_slip(1.0)
	if run["rival"] != null:
		(run["rival"] as Node).queue_free()
	(run["root"] as Node).queue_free()
	_turn_line(run["id"], false)
	_weather("")
	Subtitles.race_hold(false)
	run = {}
	if not keep:
		hud.hide_all()


# --- What is to win ---------------------------------------------------------------------------------

func _prize(def: Dictionary) -> String:
	var prize: Dictionary = def["prize"]
	if prize.has("head"):
		var earned: Array = GameState.flags.get("style_earned", [])
		var key: String = "head:%s" % prize["head"]
		if not key in earned:
			earned.append(key)
		GameState.flags["style_earned"] = earned
	var parts: float = float(prize.get("parts", 0.0))
	if prize.has("flag"):  # a secret CD waits for it (data/songs.json, systems/tunes.gd)
		if Tunes.is_found(prize["song"]):  # found in the rubble before the races came: Parts instead
			parts = float(prize.get("owned_parts", 0.0))
		GameState.flags[prize["flag"]] = true
		Tunes.collect_secret_cds()
	if parts > 0.0:
		GameState.add_currency(Currencies.PARTS, BigNum.from_float(parts))
	# An already owned CD pays Parts. The result must use the amount decided above.
	var item: String = prize_name(def) if parts <= 0.0 or prize.has("parts") else tr("+%d Parts") % int(parts)
	var line: String = tr("You won: %s") % item
	EventBus.toast.emit(line, "reward")
	return line
