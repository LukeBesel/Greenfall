extends Node3D
## The lost ferry: the last ferry of Tidewell sailed into the fog and never came in. At the Old Ferry
## Dock's landing Lumi reads its log and takes the spyglass, sails to three lookouts and takes a
## bearing at each, over the sea mark the lookout's note names. The three lines cross on the sea
## chart. There the boat's sounding line feels for the wreck, cast by cast, and through a water glass
## he brings up the ferry's bell and the purser's list: everyone had got off. The bell is hung at the dock.
##
## The boat and the dock's landing are the mail round's (mail_run.gd, which passes the card's
## questions on: route.json "trail": "mail", "part": "ferry"). Numbers: lost_run.json, words:
## lost_words.gd, looks: lost_props.gd. Its screens: lost_scope.gd (the spyglass), lost_chart.gd,
## lost_chart_card.gd (while sounding), lost_dive.gd (the water glass).
## Saved: GameState.flags["tw_lost"] {posts: [{at: [x, y, z], moor: cell}], cross: [x, y, z],
## wreck: [x, y, z], casts: [[x, y, z, metres]], up: [ids],
## list_read: true}. The card counts GameState.stats
## tw_lost_log, tw_lost_1 to 3, tw_lost_chart, tw_lost_sound, tw_lost_raise and tw_lost_home.

const Sounds := preload("res://planet/planets/tidewell/lost_sounds.gd")
const Props := preload("res://planet/planets/tidewell/lost_props.gd")
const Words := preload("res://planet/planets/tidewell/lost_words.gd")
const Scope := preload("res://planet/planets/tidewell/lost_scope.gd")
const Chart := preload("res://planet/planets/tidewell/lost_chart.gd")
const Card := preload("res://planet/planets/tidewell/lost_chart_card.gd")
const Dive := preload("res://planet/planets/tidewell/lost_dive.gd")
const Bell := preload("res://planet/planets/tidewell/lost_bell.gd")
const Guide := preload("res://planet/planets/tidewell/sea_guide.gd")
const MailRun := preload("res://planet/planets/tidewell/mail_run.gd")
const PATH: String = "res://planet/planets/tidewell/lost_run.json"
const STATE: String = "tw_lost"
const LOG_STEP: String = "tw_lost_log"
const CHART_STEP: String = "tw_lost_chart"
const SOUND_STEP: String = "tw_lost_sound"
const RAISE_STEP: String = "tw_lost_raise"
const HOME_STEP: String = "tw_lost_home"
const ANSWERED: String = "tw_harbour_answered"
const POLL_S: float = 0.3
const SIGHT_M: float = 190.0     # as far as the sea marks stand
const CLEAR_DEG: float = 10.0    # to each side of a bearing nothing should stand before them
const LOOK_AT: int = 8           # places looked at for sheds, the ones with the least land in view
const COAST_PX: int = 256
const DESK := Vector3(-1.45, 0.505, -1.1)    # on the landing, beside its letter box
const FRAME := Vector3(1.2, 0.505, -1.1)
const CARD_LAYER: int = 6                    # over the HUD, under every screen
const FULL: Dictionary = {LOG_STEP: 1, "tw_lost_1": 1, "tw_lost_2": 1, "tw_lost_3": 1, CHART_STEP: 1, SOUND_STEP: 1, RAISE_STEP: 3, HOME_STEP: 1}

var cfg: Dictionary = {}
var ready_: bool = false
var mail: Node3D                 # mail_run.gd
var show_all: bool = false       # a test player asks for the next cast's place too (tools/tw_lost_hands.gd)
var scope: Node
var chart: CanvasLayer
var dive: CanvasLayer
var _state: Dictionary = {}
var _guide: Node3D
var _posts: Array[Node3D] = []
var _marks: Array[Node3D] = []   # the sea marks of the lookout Lumi is bound for
var _marks_of: int = -1
var _dock: Node3D
var _helm: Node3D                # goes with the boat: where the sounding line and the water glass are used
var _kit: Node3D
var _kit_model: Node3D
var _kit_look: int = -1          # 0 none, 1 the search gear, 2 with the bell aboard
var _ring: MultiMeshInstance3D
var _flags: Node3D
var _card_layer: CanvasLayer
var _card: Control
var _line: Node3D                # the lead on its way down
var _lowering: bool = false
var _coast: Image
var _coast_task: int = -1
var _wait: float = 0.0
var _laying: bool = false


func _init() -> void:
	name = "LostRun"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


## Before the card catches up with what is done: an older save whose story is over has no lost ferry.
func _ready() -> void:
	if GameState.flags.get(ANSWERED, false) and not GameState.flags.has(STATE):
		_skip()


func _exit_tree() -> void:
	if _coast_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_coast_task)
		_coast_task = -1


func _process(delta: float) -> void:
	if ready_:
		_follow_boat()
	_wait -= delta
	if _wait > 0.0 or _laying:
		return
	_wait = POLL_S
	if GameState.flags.get(ANSWERED, false) and not GameState.flags.has(STATE):
		_skip()
		return
	if mail != null and not mail.ready_ and not mail.is_processing():
		_skip()  # no way over this sea, so no boat either
		return
	if mail == null or not mail.ready_:
		return
	if not ready_:
		if GameState.flags.has(STATE) or mail.steps_to(LOG_STEP) <= 0:
			_lay_out()
		return
	_tend()


# --- The story ------------------------------------------------------------------------------------

func count() -> int:
	return (cfg["posts"] as Array).size()


static func key_of(i: int) -> String:
	return "tw_lost_%d" % (i + 1)


func _has(key: String) -> bool:
	return int(GameState.stats.get(key, 0)) >= int(FULL[key])


## The lookout whose bearing is missing, count() once all three are taken.
func post_now() -> int:
	for i: int in count():
		if not _has(key_of(i)):
			return i
	return count()


## What the story waits for: one of the step ids, "" once the bell hangs.
func stage() -> String:
	for key: String in FULL:
		if not _has(key):
			return key
	return ""


func active() -> bool:
	return ready_ and stage() != ""


## See mail_run.gd, parts.
func boat_stop() -> int:
	return int(cfg["stop"]) if active() else -1


func _skip() -> void:
	for key: String in FULL:
		GameState.stats[key] = FULL[key]
	MailRun.pass_by(get_parent())
	set_process(false)


func _count(key: String, n: int = 1) -> void:
	GameState.stats[key] = n
	GameState.flags[STATE] = _state


# --- Where everything lies --------------------------------------------------------------------------

func _lay_out() -> void:
	_laying = true
	_state = GameState.flags.get(STATE, {})
	if not _state.has("posts"):
		var cross: PackedInt32Array = mail.lane.moorings(_dir(cfg["cross"]), 220.0, 1)
		if cross.is_empty():
			push_warning("[tw-lost] no open sea where the bearings cross; the lost ferry is left out")
			_skip()
			return
		var at: Vector3 = mail.lane.grid.centers[cross[0]]
		var posts: Array = []
		for e: Dictionary in cfg["posts"]:
			var one: Dictionary = await _place_post(_dir(e["near"]), at)
			if one.is_empty():
				push_warning("[tw-lost] no shore for a lookout near %s; the lost ferry is left out" % [e["near"]])
				_skip()
				return
			posts.append(one)
		_state = {"posts": posts, "cross": _arr(at), "wreck": _arr(_open_from(at, float(cfg["drift_deg"]), float(cfg["drift_m"])))}
	for k: String in ["casts", "up"]:
		_state[k] = _state.get(k, [])
	GameState.flags[STATE] = _state
	if not _has(CHART_STEP):
		_coast_task = WorkerThreadPool.add_task(_bake_coast, false, "sea chart")
		while not WorkerThreadPool.is_task_completed(_coast_task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(_coast_task)
		_coast_task = -1
	_guide = Guide.new()
	_guide.mail = mail
	_guide.every_m = float(cfg["float_every_m"])
	add_child(_guide)
	_helm = Node3D.new()
	add_child(_helm)
	_use(_helm, 2.0, _helm_words, _use_helm, func() -> bool: return _lowering or _helm_words() != "")
	for i: int in count():
		_posts.append(null)
	ready_ = true
	_laying = false


static func _dir(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2]).normalized()


static func _arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


## A lookout's ground near a direction, and the boat's mooring by it: free, and with as little land and
## no shed before the sea marks as can be had there. `cross` is where its glass will point.
func _place_post(near: Vector3, cross: Vector3) -> Dictionary:
	var lane: RefCounted = mail.lane
	var found: Array = []  # [metres of land in view, cell, mooring]
	for c: int in lane.grid.cells_within(near, float(cfg["post_within_m"])):
		var dir: Vector3 = lane.grid.centers[c]
		if lane.cells.state[c] == lane.WATER or lane.cells.has_flag(c, SphereCells.F_SITE) or not _roomy(dir):
			continue
		var moor: PackedInt32Array = lane.moorings(dir, float(cfg["moor_within_m"]), 1)
		if not moor.is_empty():
			found.append([_land_ahead(dir, cross), c, moor[0]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best: Dictionary = {}
	var least: float = INF
	for f: Array in found.slice(0, LOOK_AT):
		var bad: float = f[0] + 200.0 * _sheds_ahead(lane.grid.centers[f[1]], cross)
		if bad < least:
			least = bad
			best = {"at": _arr(lane.grid.centers[f[1]]), "moor": f[2]}
		if bad == f[0]:
			break  # nothing further down the list is better
		await get_tree().process_frame
	return best


## Metres of land on five sight lines from a place toward the crossing, as far as the sea marks stand.
func _land_ahead(dir: Vector3, cross: Vector3) -> float:
	var out: float = 0.0
	var on: Vector3 = (cross - dir).slide(dir).normalized()
	for deg: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		var side: Vector3 = dir.cross(on.rotated(dir, deg_to_rad(deg))).normalized()
		for m: int in range(10, int(SIGHT_M), 10):
			var c: int = mail.lane.grid.cell_at(dir.rotated(side, m / mail.lane.radius))
			if mail.lane.cells.state[c] != mail.lane.WATER:
				out += 10.0
	return out


func _sheds_ahead(dir: Vector3, cross: Vector3) -> int:
	if not mail.lane.solids.is_valid():
		return 0
	var on: Vector3 = (cross - dir).slide(dir).normalized()
	var mid: Vector3 = dir.rotated(dir.cross(on).normalized(), SIGHT_M * 0.5 / mail.lane.radius)
	var n: int = 0
	for s: Array in mail.lane.solids.call(mid, SIGHT_M * 0.5):
		var to: Vector3 = ((s[0] as Vector3) - dir).slide(dir) * mail.lane.radius
		var wide: float = rad_to_deg(atan2(float(s[1]), maxf(to.length(), 1.0)))
		if to.length() < SIGHT_M and rad_to_deg(on.angle_to(to)) - wide < CLEAR_DEG:
			n += 1
	return n


func _roomy(dir: Vector3) -> bool:
	var lane: RefCounted = mail.lane
	if mail.field_out != null and mail.field_out.has_method("blocks"):
		for deg: float in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:  # not on the boardwalk
			if mail.field_out.blocks(_off(dir, deg, 4.0)):
				return false
	if lane.solids.is_valid():
		for s: Array in lane.solids.call(dir, 40.0):
			if dir.angle_to(s[0]) * lane.radius < float(s[1]) + 5.0:
				return false
	return true


## The wreck lies where the boat can float over it: from the crossing on, or a little less far.
func _open_from(at: Vector3, deg: float, m: float) -> Vector3:
	while m > 20.0:
		var to: Vector3 = _off(at, deg, m)
		if mail.lane.roomy(mail.lane.grid.cell_at_exact(to)):
			return to
		m -= 10.0
	return at


## A direction `m` metres from another, `deg` clockwise from the chart's north.
func _off(at: Vector3, deg: float, m: float) -> Vector3:
	var on: Vector3 = _north(at).rotated(at, -deg_to_rad(deg))
	return at.rotated(at.cross(on).normalized(), m / mail.lane.radius)


static func _north(up: Vector3) -> Vector3:
	return Vector3.UP.slide(up).normalized()


func _terrain() -> SphereTerrain:
	return (_orbit().get("globe") as OrbitPlanet).terrain


func _orbit() -> Node:
	return get_parent().get("orbit") as Node


func _on_sea(dir: Vector3) -> Vector3:
	return dir * mail.boat_sea(dir)


func _cross() -> Vector3:
	return _dir(_state["cross"])


func _wreck() -> Vector3:
	return _dir(_state["wreck"])


func _moor(i: int) -> Vector3:
	return _on_sea(mail.lane.grid.centers[int(_state["posts"][i]["moor"])])


func _landing() -> Vector3:
	return mail.dock_xf(int(cfg["stop"])).origin


## A lookout stands on the ground and looks out along its bearing.
func post_xf(i: int) -> Transform3D:
	var dir: Vector3 = _dir(_state["posts"][i]["at"])
	var out: Vector3 = (_cross() - dir).slide(dir).normalized()
	return Transform3D(Basis(dir.cross(out).normalized(), dir, out), _terrain().ground(dir))


# --- The sea chart: a flat picture on which every straight line is a bearing ------------------------

func chart_at(dir: Vector3) -> Vector2:
	var up: Vector3 = _dir(cfg["middle"])
	var north: Vector3 = _north(up)
	var k: float = mail.lane.radius / dir.dot(up)
	return Vector2(dir.dot(north.cross(up)), dir.dot(north)) * k


func bearing(i: int) -> float:
	var d: Vector2 = chart_at(_cross()) - chart_at(_dir(_state["posts"][i]["at"]))
	return fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)


func _bake_coast() -> void:
	var up: Vector3 = _dir(cfg["middle"])
	var north: Vector3 = _north(up)
	var east: Vector3 = north.cross(up)
	var half: float = float(cfg["half_m"]) / mail.lane.radius
	var lane: RefCounted = mail.lane
	_coast = Chart.bake(func(p: Vector2) -> bool:
		return lane.cells.state[lane.grid.cell_at((up + (east * p.x + north * p.y) * half).normalized())] != lane.WATER, COAST_PX)


func _open_chart(shown: int, fresh: bool, marking: bool) -> void:
	if chart == null:
		var posts: Array = []
		for i: int in count():
			posts.append({"at": chart_at(_dir(_state["posts"][i]["at"])), "name": Words.post_name(i), "deg": bearing(i)})
		chart = Chart.new()
		get_parent().add_child(chart)
		chart.setup({"image": _coast, "half_m": float(cfg["half_m"]), "posts": posts, "cross": chart_at(_cross()), "tolerance_m": float(cfg["chart_tolerance_m"])})
		chart.marked.connect(func() -> void: _count(CHART_STEP))
		chart.closed.connect(func() -> void: StoryScene.set_input(get_parent(), true))
	StoryScene.set_input(get_parent(), false)
	chart.open(shown, fresh, marking)


# --- What stands there ------------------------------------------------------------------------------

func _tend() -> void:
	var lumi: Vector3 = mail.boat.lumi.global_position
	var see: float = float(cfg["see_m"])
	for i: int in count():
		var near: bool = _has(LOG_STEP) and post_xf(i).origin.distance_to(lumi) < see
		if near and _posts[i] == null:
			_put_post(i)
		elif not near and _posts[i] != null:
			_drop(_posts[i])
			_posts[i] = null
	var by_dock: bool = _landing().distance_to(lumi) < see
	if by_dock and _dock == null:
		_put_dock()
	elif not by_dock and _dock != null:
		_drop(_dock)
		_dock = null
	_tend_marks(lumi, see)
	_tend_search(lumi, see)
	_boat_comes_round(lumi, see * 0.5)
	if mail.boat.aboard and _has(LOG_STEP) and active() and not _in_ring():
		_guide.lead(_sail_to())
	else:
		_guide.clear()


## Never left on a lookout's island without the boat.
func _boat_comes_round(lumi: Vector3, far: float) -> void:
	if mail.boat.aboard or not active() or mail.boat.global_position.distance_to(lumi) < far:
		return
	for i: int in count():
		if post_xf(i).origin.distance_to(lumi) < float(cfg["ashore_m"]):
			mail.boat.moor(_moor(i), _north(_moor(i).normalized()))
			mail._keep()
			return


func _use(n: Node3D, reach: float, words: Callable, on_use: Callable, can: Callable) -> void:
	var use: Interactables = get_parent().get("interactables") as Interactables
	use.mark_build(use.register(n, reach, words, on_use, can), true)  # E before a bale lying there


func _drop(n: Node3D) -> void:
	(get_parent().get("interactables") as Interactables).unregister(n)
	for c: Node in n.get_children():
		if c is Node3D:
			(get_parent().get("interactables") as Interactables).unregister(c)
	n.queue_free()


func _toast(text: String, kind: String = "story") -> void:
	EventBus.toast.emit(text, kind)


func _read(doc: Dictionary) -> void:
	var viewer: DocumentView = get_parent().get("doc_view") as DocumentView
	if viewer == null:
		return
	_orbit().call("set_input", false)
	viewer.show_doc({"kind": "letter", "header": "A   L E T T E R", "title": doc["title"], "body": doc["body"]})


func _show_list() -> void:
	_state["list_read"] = true
	_read(Words.list())


func _put_dock() -> void:
	_dock = Node3D.new()
	add_child(_dock)
	_dock.global_transform = mail.landing_xf(int(cfg["stop"]))
	_dress_dock()
	_use(_dock, float(cfg["dock_m"]), _dock_words, _use_dock, func() -> bool: return _dock_words() != "")


func _dress_dock() -> void:
	if _dock == null:
		return
	for old: Node in _dock.get_children():
		_dock.remove_child(old)
		old.queue_free()
	var desk: Node3D = Props.dock_desk(_has(LOG_STEP))
	desk.position = DESK
	_dock.add_child(desk)
	var frame: Node3D = Props.bell_frame(_has(HOME_STEP))
	frame.name = "Frame"
	frame.position = FRAME
	_dock.add_child(frame)


func _dock_words() -> String:
	match stage():
		LOG_STEP: return tr("%s   read the ferry's log") % "E"
		HOME_STEP: return tr("%s   hang up the Marigold's bell") % "E"
	return ""


func _use_dock() -> void:
	match stage():
		LOG_STEP:
			_count(LOG_STEP)
			Sounds.play("log", "sweep", 1.2, -8.0)
			_read(Words.log_page())
		HOME_STEP:
			_count(HOME_STEP)
			if mail.boat.aboard:
				mail.go_ashore()
			_toast(tr("The Marigold's bell hangs at the dock again. Everyone on her list got home."))
			_dress_dock()
			_ring_bell(_dock.get_node("Frame"))
			var look: Node = Bell.open(get_parent(), _dock.get_node("Frame"))
			if not _state.get("list_read", false):  # the game was closed over the wreck
				look.closed.connect(_show_list)
			return
	_dress_dock()


func _ring_bell(frame: Node3D) -> void:
	var bell: Node3D = frame.find_child("Swing", true, false) as Node3D
	if bell == null:
		return
	var tw: Tween = bell.create_tween()
	for k: int in 6:
		var lean: float = 0.42 * pow(0.72, k) * (1.0 if k % 2 == 0 else -1.0)
		if k < 4:
			tw.tween_callback(Sounds.play.bind("bell", "tidewell_bell", 1.35, -4.0, 2.5 * k))
		tw.tween_property(bell, "rotation:x", lean, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(bell, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _put_post(i: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = post_xf(i)
	_posts[i] = n
	_clear_ground(n.global_position)
	_dress_post(i)
	_use(n, float(cfg["use_m"]), _post_words.bind(i), _use_post.bind(i), func() -> bool: return not mail.boat.aboard and _post_words(i) != "")


func _dress_post(i: int) -> void:
	for old: Node in _posts[i].get_children():
		old.queue_free()
	_posts[i].add_child(Props.lookout(i, _has(key_of(i))))


## No heap on the lookout or its ramp.
func _clear_ground(at: Vector3) -> void:
	var field: SphereField = get_parent().get("field") as SphereField
	if field == null:
		return
	var view: Object = get_parent().get("view")
	for c: int in field.clear_piles_near(at, 6.5):
		if view != null and view.has_method("piles_changed"):
			view.call("piles_changed", c)


func _post_words(i: int) -> String:
	if stage() == key_of(i):
		return tr("%s   look through the spyglass") % "E"
	return tr("%s   spread out the sea chart") % "E" if stage() == CHART_STEP and i == count() - 1 else ""


func _use_post(i: int) -> void:
	if stage() == CHART_STEP:
		_open_chart(count(), false, true)
		return
	if is_instance_valid(scope) and scope.get("is_open"):
		return  # a second press in the same moment put a second spyglass under the first
	var post: Dictionary = cfg["posts"][i]
	var eye: Vector3 = post_xf(i) * Props.EYE
	var up: Vector3 = eye.normalized()
	var on: Vector3 = (_cross() * eye.length() - eye).slide(up).normalized()
	var side: float = 1.0 if i % 2 == 0 else -1.0
	scope = Scope.open(get_parent(), {
		"eye": eye, "ahead": on.rotated(up, deg_to_rad(float(cfg["start_off_deg"])) * side), "target": on,
		"north": on.rotated(up, deg_to_rad(bearing(i))),  # the glass reads what the chart will say
		"tolerance_deg": float(post["tolerance_deg"]), "fingers": bool(post.get("fingers", false)),
		"finger_deg": float(cfg["finger_deg"]), "note": Words.note(i), "hide": _posts[i]})
	scope.taken.connect(func(_deg: float) -> void:
		_count(key_of(i))
		_dress_post(i)
		_open_chart(i + 1, true, i == count() - 1))


## The sea marks a lookout's note speaks of stand round its bearing.
func _tend_marks(lumi: Vector3, see: float) -> void:
	var i: int = post_now()
	if i >= count() and _marks_of >= 0 and post_xf(_marks_of).origin.distance_to(lumi) < see:
		i = _marks_of  # they don't go while he can see them
	var near: bool = _has(LOG_STEP) and i < count() and post_xf(i).origin.distance_to(lumi) < see
	if _marks_of >= 0 and _marks_of != i and post_xf(_marks_of).origin.distance_to(lumi) < see:
		return
	if near and _marks_of == i:
		return
	for m: Node3D in _marks:
		m.queue_free()
	_marks.clear()
	_marks_of = -1
	if not near:
		return
	_marks_of = i
	for e: Array in cfg["posts"][i]["marks"]:
		var at: Vector3 = mark_at(i, e)
		if at == Vector3.ZERO:
			continue
		var n: Node3D = Props.sea_mark(e[0])
		add_child(n)
		var up: Vector3 = at.normalized()
		var to: Vector3 = (post_xf(i).origin - at).slide(up).normalized()
		n.global_transform = Transform3D(Basis(up.cross(to).normalized(), up, to), at)
		_marks.append(n)


## Where a sea mark stands: on its bearing from the glass, nearer when there is land. ZERO: nowhere.
func mark_at(i: int, mark: Array) -> Vector3:
	var eye: Vector3 = post_xf(i) * Props.EYE
	var up: Vector3 = eye.normalized()
	var on: Vector3 = (_cross() * eye.length() - eye).slide(up).normalized().rotated(up, -deg_to_rad(float(mark[1])))
	var m: float = float(mark[2])
	while m > 60.0:
		var dir: Vector3 = up.rotated(up.cross(on).normalized(), m / mail.lane.radius)
		if mail.lane.open(mail.lane.grid.cell_at_exact(dir)):
			return _on_sea(dir)
		m -= 15.0
	return Vector3.ZERO


# --- The search -------------------------------------------------------------------------------------

func _off_m(dir: Vector3) -> float:
	return mail.boat.lumi.global_position.normalized().angle_to(dir) * mail.lane.radius


func _in_ring() -> bool:
	return stage() in [SOUND_STEP, RAISE_STEP] and _off_m(_cross()) < float(cfg["ring_m"]) + 12.0


func _slow() -> bool:
	return mail.boat.lumi.sphere_motor.hv.length() < float(cfg["slow_ms"])


## Metres under a place: a bank rises to where she lies.
func depth_at(off_m: float) -> int:
	return roundi(lerpf(float(cfg["top_m"]), float(cfg["deep_m"]), pow(clampf(off_m / float(cfg["slope_m"]), 0.0, 1.0), 0.8)))


func _near(depth: float) -> float:
	return 1.0 - clampf((depth - float(cfg["top_m"])) / (float(cfg["deep_m"]) - float(cfg["top_m"])), 0.0, 1.0)


func _tend_search(lumi: Vector3, see: float) -> void:
	var on: bool = stage() in [SOUND_STEP, RAISE_STEP] and _on_sea(_cross()).distance_to(lumi) < see
	if on and _ring == null:
		_put_search()
	elif not on and _ring != null:
		_ring.queue_free()
		_flags.queue_free()
		_ring = null
	var carded: bool = on and stage() == SOUND_STEP and mail.boat.aboard and _off_m(_cross()) < float(cfg["ring_m"]) * 1.8
	if carded and _card == null:
		_card_layer = CanvasLayer.new()
		_card_layer.layer = CARD_LAYER
		add_child(_card_layer)
		_card = Card.new()
		_card.setup(float(cfg["ring_m"]) * 1.15)
		_card.ring_m = float(cfg["ring_m"])
		_card_layer.add_child(_card)
		_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 18)
	elif not carded and _card != null:
		_card_layer.queue_free()
		_card = null


func _put_search() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.ring_float_mesh()
	mm.instance_count = int(cfg["ring_floats"])
	for k: int in mm.instance_count:
		var dir: Vector3 = _off(_cross(), 360.0 * k / mm.instance_count, float(cfg["ring_m"]))
		mm.set_instance_transform(k, Transform3D(SphereMath.basis_from_up_fwd(dir, _north(dir)), _on_sea(dir)))
	_ring = MultiMeshInstance3D.new()
	_ring.multimesh = mm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_flags = Node3D.new()
	add_child(_flags)
	for c: Array in _state["casts"]:
		_put_flag(c)


func _put_flag(c: Array) -> Node3D:
	var dir := Vector3(c[0], c[1], c[2])
	var n: Node3D = Props.sounding_flag(int(c[3]), _near(float(c[3])))
	_flags.add_child(n)
	n.global_transform = Transform3D(SphereMath.basis_from_up_fwd(dir, _north(dir)), _on_sea(dir))
	return n


## Every frame: what is used aboard goes with the boat, and the chart card shows where it is.
func _follow_boat() -> void:
	var boat: Node3D = mail.boat
	_helm.global_position = boat.lumi.global_position
	if boat._model != _kit_model or _kit_look != _look():
		_dress_boat()
	if _card == null or not boat.aboard:
		return
	var here: Vector3 = boat.lumi.global_position.normalized()
	var mid: Vector2 = chart_at(_cross())
	var on: Vector2 = chart_at((here + boat.lumi.forward() * 0.002).normalized()) - chart_at(here)
	var casts: Array = []
	for c: Array in _state["casts"]:
		casts.append([chart_at(Vector3(c[0], c[1], c[2])) - mid, int(c[3]), _near(float(c[3]))])
	_card.show_at(chart_at(here) - mid, rad_to_deg(atan2(on.x, on.y)), casts)
	if not _lowering:
		_card.caption = _search_words()


func _search_words() -> String:
	if not _in_ring():
		return tr("Sail into the ring.")
	if not _slow():
		return tr("Stop to lower the line.")
	var casts: Array = _state["casts"]
	if casts.size() < 2:
		return tr("Lower the line here.") if casts.is_empty() else tr("Try another place.")
	var by: int = int(casts[-1][3]) - int(casts[-2][3])
	return tr("Shallower. Getting closer.") if by < 0 else (tr("Deeper. Wrong way.") if by > 0 else tr("As deep as the last one."))


func _look() -> int:
	return 0 if not _has(LOG_STEP) or stage() == "" else (2 if _has(RAISE_STEP) else 1)


func _dress_boat() -> void:
	_kit_model = mail.boat._model
	_kit_look = _look()
	if is_instance_valid(_kit):
		_kit.queue_free()
	_kit = null
	if _kit_look > 0:
		_kit = Props.boat_kit(_kit_look == 2)
		_kit_model.add_child(_kit)


func _helm_words() -> String:
	if not mail.boat.aboard or _lowering or not _slow():
		return ""
	if stage() == SOUND_STEP and _in_ring():
		return tr("%s   lower the sounding line") % "E"
	if stage() == RAISE_STEP and _off_m(_wreck()) < float(cfg["dive_m"]):
		return tr("%s   look down through the water glass") % "E"
	return ""


func _use_helm() -> void:
	if _lowering:
		return  # an impatient press; without this it would be the boat's "step off"
	if stage() == SOUND_STEP:
		_sound_here()
	else:
		_look_down()


## The lead goes over the side, the metres run, and a float with the number stays.
func _sound_here() -> void:
	_lowering = true
	mail.boat.lumi.sphere_motor.hv = Vector3.ZERO
	var dir: Vector3 = mail.boat.lumi.global_position.normalized()
	var off: float = _off_m(_wreck())
	var found: bool = off < float(cfg["find_m"])
	var depth: int = int(cfg["top_m"]) if found else maxi(depth_at(off), int(cfg["top_m"]) + 1)
	_line = Node3D.new()
	_kit.add_child(_line)
	_line.position = Props.DAVIT_HEAD
	var lead: Node3D = Props.sounding_lead()
	_line.add_child(lead)
	var rope := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.018
	tube.bottom_radius = 0.018
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 1
	rope.mesh = tube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a08a60")
	rope.material_override = mat
	_line.add_child(rope)
	Sounds.play("line_out", "sweep", 0.6, -10.0)
	var wet: Array[bool] = [false]
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		if not is_instance_valid(lead):
			return
		var y: float = -0.3 - v * 5.0
		lead.position.y = y
		rope.position.y = y * 0.5
		rope.scale.y = -y
		if v > 0.45 and not wet[0]:
			wet[0] = true
			if Audio.has_sound("tw_lost_line_splash"):
				Audio.play("tw_lost_line_splash")
			Vfx.burst("puff", lead.global_position, Color(0.9, 0.97, 1.0, 0.7), 0.7)
		if _card != null:
			_card.caption = tr("%d m") % roundi(depth * v), 0.0, 1.0, float(cfg["lower_s"])).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: Sounds.play("line_wood" if found else "line_sand", "thud", 1.5 if found else 0.8, -9.0))
	tw.tween_interval(0.7)
	tw.tween_callback(_sounded.bind(dir, off, depth, found))


func _sounded(dir: Vector3, off: float, depth: int, found: bool) -> void:
	_lowering = false
	if is_instance_valid(_line):
		_line.queue_free()
	(_state["casts"] as Array).append([dir.x, dir.y, dir.z, depth])
	GameState.flags[STATE] = _state
	if _flags != null:
		var flag: Node3D = _put_flag(_state["casts"][-1])
		var size: Vector3 = flag.scale
		flag.scale = size * 0.2
		flag.create_tween().tween_property(flag, "scale", size, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if found:
		_count(SOUND_STEP)
		Audio.play("ding", 0.7, -6.0)
		_toast(tr("%d m, and a knock on wood. That is her deck.") % depth)
		return
	_toast(tr("%d m. On the lead: %s") % [depth, Words.tallow(off)], "info")
	if (_state["casts"] as Array).size() == int(cfg["help_after"]):
		_toast(tr("A shoal of fish stands still over one spot. The marker shows it."))


func _look_down() -> void:
	mail.boat.lumi.sphere_motor.hv = Vector3.ZERO
	StoryScene.set_input(get_parent(), false)
	dive = Dive.new()
	dive.raised.connect(func(id: String) -> void:
		if not (_state["up"] as Array).has(id):
			(_state["up"] as Array).append(id)
		_count(RAISE_STEP, (_state["up"] as Array).size()))
	dive.closed.connect(func() -> void:
		dive.queue_free()
		dive = null
		StoryScene.set_input(get_parent(), true)
		if _has(RAISE_STEP):
			_show_list())
	dive.open(get_parent(), _state["up"])


# --- For the card and the test player ---------------------------------------------------------------

## Where the boat goes next.
func _sail_to() -> Vector3:
	match stage():
		LOG_STEP, HOME_STEP: return _landing()
		CHART_STEP: return _moor(count() - 1)
		SOUND_STEP: return _on_sea(_cross())
		RAISE_STEP: return _on_sea(_wreck())
	return _moor(post_now())


## The lookout Lumi has gone ashore at, -1 for none.
func _ashore_at(p: Vector3) -> int:
	var i: int = count() - 1 if stage() == CHART_STEP else post_now()
	if stage() in [LOG_STEP, SOUND_STEP, RAISE_STEP, HOME_STEP] or i >= count():
		return -1
	return i if post_xf(i).origin.distance_to(p) < float(cfg["ashore_m"]) else -1


func trail_site() -> int:
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if not ready_ or mail.boat.aboard or sites == null or not sites.rocket_unlocked():
		return -1
	var p: Vector3 = mail.boat.lumi.global_position
	var dock: int = int(mail.cfg["stops"][int(cfg["stop"])])
	if _ashore_at(p) >= 0 or (mail.hubs[dock] * mail.lane.radius).distance_to(p) < 340.0:
		return -1
	if stage() != LOG_STEP and mail.boat.global_position.distance_to(p) < mail.BACK_M:
		return -1
	return dock


func trail_target() -> Variant:
	if not ready_ or stage() == "":
		return null
	if trail_site() >= 0:
		var sites: OrbitSites = OrbitSites.of(get_parent())
		if sites.rocket_spot.visible:
			return sites.rocket_spot.global_position
		return mail.boat.global_position if mail.boat.global_position.distance_to(mail.boat.lumi.global_position) < mail.BACK_M else null
	var p: Vector3 = mail.boat.lumi.global_position
	if mail.boat.aboard:
		if stage() == SOUND_STEP and _in_ring():
			return _next_cast()
		return _sail_to()
	var i: int = _ashore_at(p)
	if i >= 0:
		return post_xf(i).origin
	if stage() in [LOG_STEP, HOME_STEP] and _landing().distance_to(p) < 60.0:
		return _landing()
	return mail.boat.global_position


## In the ring the player looks for himself; after some casts the marker shows her.
func _next_cast() -> Variant:
	var n: int = (_state["casts"] as Array).size()
	if n >= int(cfg["help_after"]):
		return _on_sea(_wreck())
	if not show_all:
		return null
	return _on_sea([_cross(), _off(_cross(), 90.0, 70.0), _off(_cross(), 180.0, 70.0), _wreck()][mini(n, 3)])


func trail_hex() -> int:
	return -1


func trail_way() -> Variant:
	var to: Variant = trail_target()
	return _guide.steer(to) if to is Vector3 and mail.boat.aboard and not _in_ring() else to
