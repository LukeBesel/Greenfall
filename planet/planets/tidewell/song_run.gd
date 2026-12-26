extends Node3D
## The song under the water: something sings in the sea, and it isn't a ship. Lumi follows the song
## with the mail boat, louder and quieter, past three listening buoys that a school class left. At the
## end of it a whale lies in Corran's old nets. He cuts it free, slowly, for the boat frightens it, and
## keeps the drifting trash off while it lies there and breathes, and herds two shoals of fish for it by
## sailing round them. Then he sails ahead of it: old wreck
## bells clang on the way out, and it only passes the ones he has quietened. Something calls back; he
## turns the bow to it and answers with the horn, and in deep water two others come. Later they greet
## the boat now and then.
##
## Boat, lanes and landings are the mail round's (mail_run.gd passes the card's questions on:
## route.json "trail": "mail", "part": "song"). Numbers: song_run.json. Looks: whale.gd, song_props.gd.
## Saved: GameState.flags["tw_song"] {places: [cell], lead: [cells], bells: [k], m, greeted}; the card
## counts GameState.stats tw_song_boat, tw_song_1 to 3, tw_song_free, tw_song_breath, tw_song_feed,
## tw_song_bells, tw_song_horn, tw_song_deep and tw_song_log. While Lumi listens the card says whether the song gets louder; the marker shows the place
## only when he has not come nearer for a while.

const Whale := preload("res://planet/planets/tidewell/whale.gd")
const Props := preload("res://planet/planets/tidewell/song_props.gd")
const MailRun := preload("res://planet/planets/tidewell/mail_run.gd")
const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const Words := preload("res://planet/planets/tidewell/song_words.gd")
const MailLane := preload("res://planet/planets/tidewell/mail_lane.gd")
const SeaWay := preload("res://planet/planets/tidewell/sea_way.gd")
const PATH: String = "res://planet/planets/tidewell/song_run.json"
const STATE: String = "tw_song"
const BOAT_STEP: String = "tw_song_boat"
const FREE_STEP: String = "tw_song_free"
const BREATH_STEP: String = "tw_song_breath"
const FEED_STEP: String = "tw_song_feed"
const BELLS_STEP: String = "tw_song_bells"
const HORN_STEP: String = "tw_song_horn"
const BUOY_M: float = 3.4        # and this far off a buoy
const DEEP_STEP: String = "tw_song_deep"
const LOG_STEP: String = "tw_song_log"
const ANSWERED: String = "tw_harbour_answered"
const PLACES: int = 3
## The parts after the listening places, see part_now().
const NETS: int = 3
const BREATH: int = 4
const FEED: int = 5
const BELLS: int = 6
const HORN: int = 7
const DEEP: int = 8
const LOG: int = 9
const OVER: int = 10
const POLL_S: float = 0.3
const AHEAD_STEPS: int = 4       # so many steps before the first one the places are looked for
const LOST_M: float = 180.0
const LED_M: float = 60.0  # this near the whale's own way the boat needs no other (it came round to the quay meanwhile)
const TRIES: int = 14            # places looked at before the chapter is left out
const NEAR_M: float = 170.0      # "right here somewhere"
const WIDE_M: float = 4.6        # the boat's middle keeps this far off the whale's back
const DEEP_S: float = 27.0
const SMALL_M: float = 6.4       # the small one's length
const EYE_M: float = 2.5         # so far the view leans toward the leap
const VIEW_M: float = 16.0
const DAWN: Vector2 = Vector2(0.27, 0.8)  # local times the last part is not darker than (0.5 noon)
const QUIET: Array[String] = ["", "boat", "leg", "song", "ferry", "wind"]  # parts of the card without a greeting

var cfg: Dictionary = {}
var ready_: bool = false
var mail: Node3D                 # mail_run.gd
var whale: Node3D
var lane: MailLane              # its own searches, the mail round has one of its own
var _other: Node3D               # the one that answers
var _state: Dictionary = {}
var _lead: SeaWay
var _way: SeaWay
var _way_to: String = ""
var _looking: bool = false
var _floats: MultiMeshInstance3D
var _things: Dictionary = {}     # "place:k", "bell:k", "net", "quay" -> Node3D
var _gauge: Node3D
var _wait: float = 0.0
var _laying: bool = false
var _sing_t: float = 2.0
var _best_m: float = INF         # nearest to the song so far, for the help
var _best_t: float = 0.0
var _hunt_t: float = 0.0
var _helped: bool = false         # the marker stays until the place is found
var _was_m: float = INF
var _louder: int = 0             # 1 louder, -1 quieter, 0 not moving
var _shy_t: float = 0.0
var _calm_t: float = 0.0         # just after it moved, a fast boat beside it is no fright
var _told_shy: bool = false
var _sunk: float = 1.0           # how deep the whale lies: 0 at the surface, 1 out of sight
var _sink_to: float = 1.0
var _drag_left: float = 0.0
var _moving: float = 0.0         # its speed now
var _held_t: float = 0.0
var _deep_t: float = -1.0
var _breath_t: float = 8.0
var _t: float = 0.0
var _small: Node3D               # the small one
var _small_t: float = 0.0
var _small_left: float = 0.0     # so many metres it still swims along
var _clumps: Array[Dictionary] = []  # what drifts at it: {node, m: away from its back, back: seconds it is pushed off}
var _wave_t: float = 1.5
var _told_drift: bool = false
var _swept: float = 0.0          # radians he has sailed round the shoal
var _was_at := Vector3.ZERO      # from the shoal to the boat, a frame ago
var _lunge_t: float = -1.0       # the whale is on its way up through the shoal
var _told_fish: bool = false
var _horn_t: float = -1.0        # seconds since the horn
var _wait_t: float = 0.0         # looking for the answer's side
var _far: AudioStreamPlayer3D    # the voice from far out
var _hush: Node3D                # see _looks_on()
var _eye: Node3D
var _view: Dictionary = {}       # the camera as it was
var _greeting: bool = false      # the chapter is over
var _greet_t: float = 0.0
var _meet_t: float = -1.0
var _pod: Array[Node3D] = []


func _init() -> void:
	name = "SongRun"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _process(delta: float) -> void:
	_t += delta
	if _greeting:
		_greet(delta)
		return
	if ready_ and whale != null:
		_swim(delta)
		_keep_off()
		_ring_out(delta)
	_wait -= delta
	if _wait > 0.0 or _laying:
		return
	var waited: float = POLL_S - _wait
	_wait = POLL_S
	if GameState.flags.get(ANSWERED, false) and not GameState.flags.has(STATE):
		_skip()  # an older save whose story is over
		return
	if mail != null and mail.left_out:
		_skip()
		return
	_fill_in()
	if mail == null or not mail.ready_:
		return
	if not ready_:
		if GameState.flags.has(STATE) or mail.steps_to(BOAT_STEP) <= AHEAD_STEPS:
			_lay_out()
		return
	if over():
		_clear_away()
		return
	if mail.steps_to(BOAT_STEP) > 0:
		return
	_tend(waited)


# --- The story ------------------------------------------------------------------------------------

static func key_of(k: int) -> String:
	return "tw_song_%d" % (k + 1)


func _stat(key: String) -> int:
	return int(GameState.stats.get(key, 0))


## 0 to 2: the listening places; then NETS, BREATH, FEED, BELLS, HORN, DEEP, LOG (on the quay) and OVER.
func part_now() -> int:
	if _stat(LOG_STEP) > 0:
		return OVER
	for k: int in PLACES:
		if _stat(key_of(k)) < 1:
			return k
	if _stat(FREE_STEP) < int(cfg["nets"]):
		return NETS
	if _stat(BREATH_STEP) < waves_to((cfg["waves"] as Array).size()):
		return BREATH
	if _stat(FEED_STEP) < (cfg["feed_m"] as Array).size():
		return FEED
	if _stat(BELLS_STEP) < int(cfg["bells"]):
		return BELLS
	if _stat(HORN_STEP) < (cfg["horn_m"] as Array).size():
		return HORN
	return DEEP if _stat(DEEP_STEP) < 1 else LOG


## How many clumps drift in with the first n waves.
func waves_to(n: int) -> int:
	return int((cfg["waves"] as Array).slice(0, n).reduce(func(a: float, b: float) -> float: return a + b, 0.0))


func begun() -> bool:
	return _stat(BOAT_STEP) > 0


func over() -> bool:
	return part_now() >= OVER


## See mail_run.gd, parts.
func boat_stop() -> int:
	if not ready_ or over() or mail.steps_to(BOAT_STEP) > 0:
		return -1
	return int(cfg["home"]) if part_now() < 3 else int(cfg["quay"])


func _skip() -> void:
	_laying = false
	GameState.stats[BOAT_STEP] = 1
	for k: int in PLACES:
		GameState.stats[key_of(k)] = 1
	GameState.stats[FREE_STEP] = int(cfg["nets"])
	GameState.stats[BREATH_STEP] = waves_to((cfg["waves"] as Array).size())
	GameState.stats[FEED_STEP] = (cfg["feed_m"] as Array).size()
	GameState.stats[BELLS_STEP] = int(cfg["bells"])
	GameState.stats[HORN_STEP] = (cfg["horn_m"] as Array).size()
	GameState.stats[DEEP_STEP] = 1
	GameState.stats[LOG_STEP] = 1
	MailRun.pass_by(get_parent())
	set_process(false)


## A save from before the breath, the shoals and the horn: what came before the part it had reached
## counts as done, or the card would ask for it for good once the whale is gone.
func _fill_in() -> void:
	var gone: bool = _stat(DEEP_STEP) > 0 or _stat(LOG_STEP) > 0
	if gone or _stat(BELLS_STEP) > 0:
		GameState.stats[BREATH_STEP] = waves_to((cfg["waves"] as Array).size())
		GameState.stats[FEED_STEP] = (cfg["feed_m"] as Array).size()
	if gone:
		GameState.stats[HORN_STEP] = (cfg["horn_m"] as Array).size()


func _keep() -> void:
	GameState.flags[STATE] = _state


# --- The places -----------------------------------------------------------------------------------

func _lay_out() -> void:
	_laying = true
	lane = MailLane.new()
	lane.setup(mail.lane.grid, mail.lane.cells, mail.lane.radius)
	lane.solids = mail.lane.solids
	_state = GameState.flags.get(STATE, {})
	if not _state.has("lead"):
		var found: Dictionary = await _plan()
		if not lane.here(self) or not SiteReach._alive(mail):
			_laying = false
			return
		_state = found
		if _state.is_empty():
			push_warning("[tw-song] no room in the sea; the song is left out")
			_skip()
			return
	for key: String in ["places", "lead", "bells"]:  # a loaded save has them as floats
		_state[key] = (_state.get(key, []) as Array).map(func(c: Variant) -> int: return int(c))
	_state["m"] = float(_state.get("m", 0.0))
	_lead = SeaWay.new(lane.grid, _state["lead"], lane.radius)
	whale = Whale.new()
	add_child(whale)
	whale.setup(float(cfg["whale_m"]))
	whale.set_nets(int(cfg["nets"]) - _stat(FREE_STEP))
	whale.dive(1.0)
	whale.visible = false
	ready_ = true
	_laying = false


## Three listening places, one from the other, then the nets, then the way out to deep water near the
## quay: all on open sea, all joined by it. {} when this sea has no such round.
func _plan() -> Dictionary:
	var grid: SphereGrid = lane.grid
	var home: Vector3 = mail.dock_xf(int(cfg["home"])).origin.normalized()
	var quay: Vector3 = mail.dock_xf(int(cfg["quay"])).origin.normalized()
	var deeps: Array[int] = await _open_places(quay, 350.0, float(cfg["quay_m"]), float(cfg["deep_roomy_m"]))
	if not lane.here(self) or not SiteReach._alive(mail):
		return {}
	if deeps.is_empty():
		deeps = await _open_places(quay, 350.0, float(cfg["quay_m"]), float(cfg["roomy_m"]))
		if not lane.here(self) or not SiteReach._alive(mail):
			return {}
	for turn: int in TRIES:
		var places: Array[int] = []
		var from: Vector3 = home
		for k: int in PLACES + 1:
			var reach: Array = cfg["leg_m"] if k < PLACES else cfg["net_m"]
			var free: Array[int] = await _open_places(from, float(reach[0]), float(reach[1]), float(cfg["roomy_m"]))
			if not lane.here(self) or not SiteReach._alive(mail):
				return {}
			free = free.filter(func(c: int) -> bool: return places.all(func(o: int) -> bool: return grid.distance_m(o, c) > float(reach[0]) * 0.8) \
				and grid.centers[c].angle_to(home) * lane.radius > 420.0 and grid.centers[c].angle_to(quay) * lane.radius > float(cfg["lead_m"][0]) * 0.6)
			if free.is_empty():
				break
			# On toward the quay, a little to one side or the other: another way each turn.
			free.sort_custom(func(a: int, b: int) -> bool: return grid.centers[a].angle_to(quay) < grid.centers[b].angle_to(quay))
			var pick: int = free[(turn + k * 2 + 1) % mini(6, free.size())]
			var way: PackedInt32Array = await lane.find(grid.cell_at_exact(from), pick, get_tree())
			if not lane.here(self) or not SiteReach._alive(mail):
				return {}
			if way.is_empty() or way.size() * 17.0 > float(reach[1]) * 2.2:
				break
			places.append(pick)
			from = grid.centers[pick]
		if places.size() < PLACES + 1:
			continue
		for to: int in deeps:
			var far: float = grid.distance_m(places[-1], to)
			if far < float(cfg["lead_m"][0]) * 0.8 or far > float(cfg["lead_m"][1]):
				continue
			var lead: PackedInt32Array = await lane.find(places[-1], to, get_tree())
			if not lane.here(self) or not SiteReach._alive(mail):
				return {}
			if lead.is_empty():
				continue
			var long: float = SeaWay.new(grid, Array(lead), lane.radius).length_m()
			if long > float(cfg["lead_m"][0]) and long < float(cfg["lead_m"][1]):
				print("[tw-song] places %s, led for %.0f m, turn %d" % [places, long, turn])
				return {"places": Array(places.slice(0, PLACES)), "lead": Array(lead), "bells": [], "m": 0.0}
			break
	return {}


## Cells between two distances from a direction with open water all round them.
func _open_places(dir: Vector3, near: float, far: float, roomy: float) -> Array[int]:
	var grid: SphereGrid = lane.grid
	var frame: Basis = SphereGrid.frame(dir)
	var out: Array[int] = []
	for i: int in 3:
		var m: float = lerpf(near, far, (i + 0.5) / 3.0)
		for a: int in 20:
			var way: Vector3 = frame.x * cos(TAU * (a + i * 0.33) / 20.0) + frame.z * sin(TAU * (a + i * 0.33) / 20.0)
			var c: int = grid.cell_at_exact((dir + way * m / lane.radius).normalized())
			if lane.roomy(c) and _all_open(grid.centers[c], roomy):
				out.append(c)
		await get_tree().process_frame
		if not lane.here(self) or not SiteReach._alive(mail):
			return []
	return out


func _all_open(dir: Vector3, within_m: float) -> bool:
	for c: int in lane.grid.cells_within(dir, within_m):
		if not lane.open(c):
			return false
	return true


func _on_sea(dir: Vector3) -> Vector3:
	return dir.normalized() * mail.boat_sea(dir.normalized())


func place_at(k: int) -> Vector3:
	return _on_sea(lane.grid.centers[int(_state["places"][k])])


func bell_m(k: int) -> float:
	var first: float = shoal_m((cfg["feed_m"] as Array).size() - 1) + 90.0
	return lerpf(first, _lead.length_m() - float(cfg["horn_m"][0]) - 90.0, float(k) / maxf(1.0, float(cfg["bells"]) - 1.0))


## Where the k-th shoal stands: on the way out, after the place where it has rested.
func shoal_m(k: int) -> float:
	return float(cfg["drag_m"]) * (float(cfg["nets"]) - 1.0) + float(cfg["feed_m"][mini(k, (cfg["feed_m"] as Array).size() - 1)])


## Where along the way out it stops and listens for the k-th answer.
func horn_m(k: int) -> float:
	return _lead.length_m() - float(cfg["horn_m"][mini(k, (cfg["horn_m"] as Array).size() - 1)])


## A frame on the way out, -Z the way on.
func _on_lead(m: float, side: float = 0.0) -> Transform3D:
	var up: Vector3 = _lead.at(m)
	var on: Vector3 = (_lead.at(m + 6.0) - _lead.at(m - 6.0)).slide(up).normalized()
	if side != 0.0:
		up = (up + on.cross(up) * side / _lead.radius).normalized()
		on = on.slide(up).normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(up, on), _on_sea(up))


func _bell_quiet(k: int) -> bool:
	return (_state["bells"] as Array).has(k)


# --- What there is to see ---------------------------------------------------------------------------

func _tend(delta: float) -> void:
	var boat: Node3D = mail.boat
	var lumi: Vector3 = boat.lumi.global_position
	if not begun() and boat.aboard:
		GameState.stats[BOAT_STEP] = 1
		_best_m = INF
		_keep()
	var now: int = part_now()
	var see: float = float(cfg["see_m"])
	for k: int in PLACES:
		_show("place:%d" % k, begun() and k <= now and place_at(k).distance_to(lumi) < see and (k < now or _is_found(k)), _put_place.bind(k))
	for k: int in int(cfg["bells"]):
		_show("bell:%d" % k, now >= NETS and _on_lead(bell_m(k)).origin.distance_to(lumi) < see, _put_bell.bind(k))
	_show("net", now == NETS, _put_net)
	for k: int in (cfg["feed_m"] as Array).size():
		_show("shoal:%d" % k, now in [BREATH, FEED] and k >= _stat(FEED_STEP) and _on_lead(shoal_m(k)).origin.distance_to(lumi) < see, _put_shoal.bind(k))
	_show("quay", now == LOG and mail.landing_xf(int(cfg["quay"])).origin.distance_to(lumi) < see, _put_quay)
	mail.boat.nets = _stat(FREE_STEP)
	if now < PLACES and begun():
		_listen(now, delta)
	elif now == HORN:
		_hark(delta)
	elif _gauge != null:
		_gauge.queue_free()
		_gauge = null
	if _hush == null and _leads():
		_hush = Node3D.new()
		mail.boat.lumi.add_child(_hush)
		_use(_hush, 9.0, func() -> String: return "", func() -> void: pass, _looks_on)
	_tell()
	_tend_way()


func _show(id: String, on: bool, put: Callable) -> void:
	if on and not _things.has(id):
		var n := Node3D.new()
		add_child(n)
		_things[id] = n
		put.call(n)
	elif not on and _things.has(id):
		(get_parent().get("interactables") as Interactables).unregister(_things[id])
		(_things[id] as Node).queue_free()
		_things.erase(id)


func _clear_away() -> void:
	for id: String in _things.keys():
		_show(id, false, Callable())
	_let_view()
	_drop_clumps()
	mail.boat.nets = 0
	for n: Node in [_gauge, _floats, whale, _other, _small, _far, _hush]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_gauge = null
	_floats = null
	whale = null
	_other = null
	_small = null
	_far = null
	_hush = null
	_greeting = true
	_greet_t = float(cfg["greet_first_s"])


func _exit_tree() -> void:
	_let_view()


## E at it, only from the boat and only when it has all but stopped.
func _use(n: Node3D, reach: float, words: Callable, on_use: Callable, open: Callable) -> void:
	var use: Interactables = get_parent().get("interactables") as Interactables
	use.mark_build(use.register(n, reach, words, on_use, func() -> bool: return mail.boat.aboard and bool(open.call())), true)


func _put_place(n: Node3D, k: int) -> void:
	var at: Vector3 = place_at(k)
	var up: Vector3 = at.normalized()
	n.global_transform = Transform3D(SphereGrid.frame(up), at)
	n.add_child(Props.song_buoy())
	_use(n, 13.0, func() -> String: return tr("%s   read the page in the buoy") % "E", _read_page.bind(k), func() -> bool: return part_now() == k)


func _put_bell(n: Node3D, k: int) -> void:
	n.global_transform = _on_lead(bell_m(k), float(cfg["bell_side_m"]) * (1.0 if k % 2 == 0 else -1.0))
	_dress_bell(n, k)
	_use(n, float(cfg["bell_m"]), func() -> String: return tr("%s   tie the clapper of the bell") % "E", _quiet.bind(k), func() -> bool: return part_now() == BELLS and not _bell_quiet(k))


func _dress_bell(n: Node3D, k: int) -> void:
	for old: Node in n.get_children():
		old.queue_free()
	n.add_child(MailProps.buoy(40 + k, _bell_quiet(k), 1.5))


func _put_net(n: Node3D) -> void:
	n.global_position = _alongside()
	_use(n, float(cfg["cut_m"]), _net_words, _cut, func() -> bool: return part_now() == NETS)


func _put_shoal(n: Node3D, k: int) -> void:
	n.global_transform = _on_lead(shoal_m(k))
	n.add_child(Props.shoal())


func _put_quay(n: Node3D) -> void:
	n.global_transform = mail.landing_xf(int(cfg["quay"]))
	_use(n, 16.0, func() -> String: return tr("%s   put the whale log in the box") % "E", _keep_log, func() -> bool: return part_now() == LOG)


# --- Listening ------------------------------------------------------------------------------------

func _is_found(k: int) -> bool:
	return int(_state.get("found", 0)) > k


func _helps() -> bool:
	_helped = _helped or _hunt_t - _best_t > float(cfg["help_s"]) or _hunt_t > float(cfg["help_all_s"])
	return _helped


func _listen(k: int, delta: float) -> void:
	var p: Vector3 = mail.boat.lumi.global_position
	var m: float = place_at(k).distance_to(p)
	if mail.boat.aboard and not _is_found(k):
		_hunt_t += delta
		if m < _best_m - 25.0:
			_best_m = m
			_best_t = _hunt_t
		var gained: float = _was_m - m
		_louder = 0 if absf(gained) < 1.2 * delta or _was_m == INF else (1 if gained > 0.0 else -1)
	_was_m = m
	_dial(_loud(m))
	if not _is_found(k) and m < float(cfg["found_m"]):
		_find(k)


## The class's spare buoy stands by the wheel, its dial shows how loud the song is.
func _dial(loud: float) -> void:
	if _gauge == null:
		_gauge = Props.song_buoy()
		mail.boat.add_child(_gauge)
		_gauge.position = Vector3(0.72, 0.75, -2.5)
		_gauge.scale = Vector3.ONE * 0.55
	_gauge.visible = mail.boat.aboard
	Props.set_loud(_gauge, loud)


## 0 far off, 1 right at it.
static func _loud(m: float) -> float:
	return clampf(1.0 - m / 900.0, 0.03, 1.0)


## It comes up beside the class's old buoy, breathes, looks, and is gone again.
func _find(k: int) -> void:
	_state["found"] = k + 1
	_keep()
	_best_m = INF
	_best_t = 0.0
	_hunt_t = 0.0
	_helped = false
	_was_m = INF
	var at: Vector3 = place_at(k)
	var away: Vector3 = (at - mail.boat.lumi.global_position).slide(at.normalized()).normalized()
	whale.visible = true
	_set_whale(at + away * 26.0, away.cross(at.normalized()))
	_sunk = 1.0
	_sink_to = 0.12
	_moving = 3.0
	whale.swim(_moving)
	_wait = 0.0
	var seen: Node3D = whale
	await get_tree().create_timer(2.6).timeout
	if not lane.here(self) or not SiteReach._alive(seen) or whale != seen:
		return
	whale.blow()
	EventBus.toast.emit([tr("Something dark, bigger than the boat. It breathed, and now it is gone."),
		tr("There it is again. It pulls something behind it."), tr("It is tired. It hardly comes up any more.")][k], "story")
	await get_tree().create_timer(6.0).timeout
	if lane.here(self) and SiteReach._alive(seen) and whale == seen and part_now() <= k + 1:
		_sink_to = 1.0


func _read_page(k: int) -> void:
	if part_now() != k:
		return
	GameState.stats[key_of(k)] = 1
	_best_m = INF
	_page(k)


func _page(k: int) -> void:
	Audio.play("tw_mail_page")
	var viewer: DocumentView = get_parent().get("doc_view") as DocumentView
	if viewer == null:
		return
	(get_parent().get("orbit") as Node).call("set_input", false)
	viewer.show_doc({"kind": "letter", "header": "A   L O G", "title": Words.title(), "body": Words.pages()[k]})


## Where the song comes from: the place still to find, else the whale.
func _source() -> Vector3:
	var now: int = part_now()
	return place_at(now) if now < PLACES and not _is_found(now) else whale.global_position


## With every call a ring spreads on the water by the boat, from the song's side; near the song also
## where it is.
func _ring_out(delta: float) -> void:
	if not begun() or part_now() >= LOG or _deep_t >= 0.0 or _horn_t >= 0.0:
		return
	_sing_t -= delta
	if _sing_t > 0.0:
		return
	var p: Vector3 = mail.boat.lumi.global_position
	var from: Vector3 = _source()
	var m: float = p.distance_to(from)
	var loud: float = _loud(m)
	_sing_t = float(cfg["sing_every_s"]) * lerpf(1.25, 0.8, loud)
	if m > 2500.0:
		return
	if part_now() == HORN and _at_horn():
		if mail.boat.aboard:
			_call_back(0.45)
		return
	whale.sing(loud)
	if mail.boat.aboard and part_now() < PLACES:
		var up: Vector3 = p.normalized()
		var side: Vector3 = (from - p).slide(up).normalized()
		_ring_at(p + side * 13.0, lerpf(2.5, 8.0, loud), 1.8)
	if m < NEAR_M + 60.0:
		_ring_at(from, 16.0, 3.0)


func _ring_at(at: Vector3, size: float, time: float) -> void:
	var ring: Node3D = Props.ring(size * 2.0, time)
	add_child(ring)
	var up: Vector3 = at.normalized()
	ring.global_transform = Transform3D(SphereGrid.frame(up), _on_sea(up))


# --- What the card says -----------------------------------------------------------------------------

func _tell() -> void:
	var steps: Objectives = get_parent().get("objectives") as Objectives
	if steps == null or steps.step >= steps.chain.size() or str(steps.chain[steps.step].get("part", "")) != "song":
		return
	var says: String = _card()
	if says != "" and steps.chain[steps.step].get("desc") != says:
		steps.chain[steps.step]["desc"] = says


func _card() -> String:
	var now: int = part_now()
	if not begun():
		return ""
	if now < LOG and not mail.boat.aboard:
		return tr("Take the wheel of the mail boat.")
	if now < PLACES:
		if _is_found(now):
			return tr("An old buoy from the school. There is a page in it.")
		if _helps():
			return tr("It has to be over there. Follow the marker.")
		if _was_m < NEAR_M:
			return tr("Very loud now. It is right here somewhere.")
		match _louder:
			1: return tr("The song is getting louder.")
			-1: return tr("The song is getting quieter. Turn the boat.")
		return tr("Sail and listen. The rings on the water come from the song's side.")
	if now == NETS:
		if _shy_t > 0.0:
			return tr("It is afraid of the boat. Wait until it comes up again, then go slowly.")
		if _drag_left > 0.0:
			return tr("It is dragging the nets. Stay beside it.")
		return tr("Bring the boat slowly alongside and cut the net.")
	if now == BREATH:
		if _strays():
			return tr("It lies there all alone. Go back to it.")
		if _clumps.is_empty():
			return tr("It breathes. Stay close.")
		return tr("Trash is drifting toward the whale. Catch it with the bow.")
	if now == FEED and not _strays():
		if _lunge_t >= 0.0:
			return tr("Look at the water.")
		if _off_shoal().length() > 40.0:
			return tr("Fish! Sail to the shoal and go round it.")
		return tr("Sail round and round the fish, so that they bunch up.")
	if now in [FEED, BELLS, HORN]:
		if _strays():
			return tr("It can't hear where you are. Go back to it.")
		if _rubbish() >= 0:
			return tr("It won't swim through trash. Clear the way with the bow.")
		if now == HORN:
			if not _at_horn():
				return tr("Sail slowly ahead. It follows the boat.")
			if _horn_t >= 0.0:
				return tr("Listen.")
			if _points():
				return tr("That is where it calls from. Sound the horn.")
			return tr("It has to be over there. Point the bow at the marker.") if _wait_t > float(cfg["horn_help_s"]) else tr("Something calls back. Turn the bow until the dial is full.")
		if bell_m(_next_bell()) - float(_state["m"]) < float(cfg["bell_stop_m"]) + 8.0:
			return tr("The bell frightens it. Tie the clapper.")
		return tr("Sail slowly ahead. It follows the boat.")
	if now == DEEP:
		return tr("The last stretch, out to deep water. It is right behind you.") if _deep_t < 0.0 else tr("Listen.")
	return ""


# --- The whale ------------------------------------------------------------------------------------

func _set_whale(at: Vector3, ahead: Vector3) -> void:
	var up: Vector3 = at.normalized()
	ahead = ahead.slide(up).normalized()
	whale.global_transform = Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), _on_sea(up))


func _swim(delta: float) -> void:
	var before: float = _sunk
	_sunk = move_toward(_sunk, _sink_to, delta * 0.32)
	if _sunk != before:
		whale.dive(_sunk)
	var now: int = part_now()
	if now < PLACES or not begun():
		whale.visible = _sunk < 0.99
		if whale.visible:
			_set_whale(whale.global_position + whale.global_basis.z * _moving * delta, whale.global_basis.z)
		return
	if now >= LOG and _deep_t < 0.0:
		whale.visible = false
		_race(delta)
		return
	whale.visible = true
	if _deep_t >= 0.0:
		_farewell(delta)
		return
	var p: Vector3 = mail.boat.lumi.global_position
	if whale.global_position.distance_to(_on_lead(float(_state["m"])).origin) > 60.0:
		var there: Transform3D = _on_lead(float(_state["m"]))
		_set_whale(there.origin, -there.basis.z)
	var want: float = 0.0
	if now == NETS:
		want = _caught(delta, p)
	elif now == BREATH:
		_breathe(delta, p)
	elif now == FEED and _herd(delta, p):
		want = float(cfg["lunge_ms"]) if float(_state["m"]) < shoal_m(_stat(FEED_STEP)) else 1.0
	else:
		want = _led(delta, p)
	_horn_on(delta)
	if now >= HORN:
		_toward_dawn(delta)
	_moving = move_toward(_moving, want, delta * 3.0)
	_state["m"] = minf(float(_state["m"]) + _moving * delta, _lead.length_m())
	_drag_left = maxf(0.0, _drag_left - _moving * delta) if _moving > 0.05 else _drag_left
	whale.swim(_moving)
	var at: Transform3D = _on_lead(float(_state["m"]))
	_set_whale(at.origin, (-at.basis.z).slerp(whale.global_basis.z.slide(at.basis.y).normalized(), exp(-1.2 * delta)) if whale.global_position.distance_to(at.origin) < 30.0 else -at.basis.z)

## In the nets: it lies still, and goes under when the boat comes fast.
func _caught(delta: float, p: Vector3) -> float:
	var fast: float = mail.boat.lumi.sphere_motor.hv.length() if mail.boat.aboard else 0.0
	var near: bool = _off_whale(p) < float(cfg["shy_m"])
	_calm_t = 3.0 if _drag_left > 0.0 else maxf(0.0, _calm_t - delta)
	if near and fast > float(cfg["fast_ms"]) and _calm_t <= 0.0:
		if _shy_t <= 0.0:
			Audio.play("tw_song_shy")
			if not _told_shy:
				_told_shy = true
				EventBus.toast.emit(tr("Too fast. It hides under the water when the boat rushes at it."), "info")
		_shy_t = float(cfg["shy_s"])
	_shy_t = maxf(0.0, _shy_t - delta)
	_sink_to = 0.75 if _shy_t > 0.0 else 0.1
	if _things.has("net"):
		(_things["net"] as Node3D).global_position = _alongside()
	return float(cfg["drag_ms"]) if _drag_left > 0.0 else 0.0


## How far a place is from the whale's back, seen as a line.
func _off_whale(p: Vector3) -> float:
	return _from_back(p).length()


func _from_back(p: Vector3) -> Vector3:
	var half: float = float(cfg["whale_m"]) * 0.42
	var on: Vector3 = whale.global_basis.z
	var along: float = clampf((p - whale.global_position).dot(on), -half, half)
	return (p - whale.global_position - on * along).slide(whale.global_basis.y)


## The boat does not sail over the whale, nor over a buoy.
func _keep_off() -> void:
	if not mail.boat.aboard:
		return
	var lumi: Patch = mail.boat.lumi
	var middle: Vector3 = lumi.global_position + lumi.forward() * 1.75
	if (_sunk < 0.5 or _lunge_t >= 0.0) and _deep_t < 0.0 and part_now() >= NETS and part_now() < LOG:
		_shove(_from_back(middle), WIDE_M)
	for id: String in _things:
		if id.begins_with("place") or id.begins_with("bell"):
			var n: Node3D = _things[id]
			_shove((middle - n.global_position).slide(n.global_position.normalized()), BUOY_M)


func _shove(out: Vector3, wide: float) -> void:
	if out.length() > wide:
		return
	var lumi: Patch = mail.boat.lumi
	var way: Vector3 = out.normalized() if out.length() > 0.1 else lumi.global_basis.x
	lumi.global_position += way * minf(wide - out.length(), 0.25)
	if lumi.sphere_motor.hv.dot(way) < 0.0:
		lumi.sphere_motor.hv = lumi.sphere_motor.hv.slide(way)


func _net_now() -> int:
	return _stat(FREE_STEP)


## The boat's place beside the net that comes next.
func _alongside() -> Vector3:
	var net: Vector3 = whale.global_transform.affine_inverse() * whale.net_point(mini(_net_now(), int(cfg["nets"]) - 1))
	net.x = signf(net.x) * maxf(absf(net.x), float(cfg["alongside_m"]))
	return _on_sea(whale.global_transform * Vector3(net.x, 0.0, net.z))


func _net_words() -> String:
	if _shy_t > 0.0 or _sunk > 0.4:
		return tr("Wait until it comes up.")
	if _drag_left > 0.0:
		return tr("Stay beside it.")
	return tr("%s   cut the net") % "E" if _slow() else tr("Slowly.")


func _slow() -> bool:
	return mail.boat.lumi.sphere_motor.hv.length() < 3.5


func _cut() -> void:
	if part_now() != NETS or _shy_t > 0.0 or _sunk > 0.4 or _drag_left > 0.0 or not _slow():
		return
	var at: Vector3 = whale.net_point(mini(_net_now(), int(cfg["nets"]) - 1))
	GameState.stats[FREE_STEP] = _stat(FREE_STEP) + 1
	whale.set_nets(int(cfg["nets"]) - _stat(FREE_STEP))
	var torn: Node3D = Props.net_float(true)
	add_child(torn)
	torn.global_transform = Transform3D(SphereGrid.frame(at.normalized()), _on_sea(at.normalized()))
	torn.create_tween().tween_property(torn, "scale", Vector3.ONE * 0.05, 14.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
	get_tree().create_timer(14.2).timeout.connect(torn.queue_free)
	Vfx.burst("puff", at, Color(0.85, 0.96, 1.0, 0.8), 1.6)
	if _stat(FREE_STEP) < int(cfg["nets"]):
		_drag_left = float(cfg["drag_m"])
		Audio.play("tw_song_net_off")
	else:
		whale.blow()
		Audio.play("tw_song_free")
		EventBus.toast.emit(tr("The last net is off. It could swim anywhere now, but it stays by the boat."), "story")
	_keep()


## Behind the boat along the way out: what it will do now.
func _led(delta: float, p: Vector3) -> float:
	_sink_to = 0.15 + 0.12 * sin(_t * 0.35)
	var m: float = float(_state["m"])
	var ahead: float = _lead.nearest_m(p) - m
	if not mail.boat.aboard or _strays() or ahead < float(cfg["gap_m"]) * 0.6:
		_held_t = 0.0
		return 0.0
	var stop: float = _lead.length_m() - 45.0
	if part_now() == FEED:
		stop = shoal_m(_stat(FEED_STEP)) - float(cfg["feed_wait_m"])
	elif part_now() == BELLS:
		stop = bell_m(_next_bell()) - float(cfg["bell_stop_m"])
	elif part_now() == HORN:
		stop = horn_m(_stat(HORN_STEP))
	if _rubbish() >= 0:
		_held_t += delta
		return 0.0
	if _moving > 1.0:
		if _dirt_ahead() < 0:  # past the trash it did not wait for any longer
			_held_t = 0.0
		_breath_t -= delta
		if _breath_t < 0.0:
			_breath_t = randf_range(14.0, 24.0)
			_sink_to = 0.05
			whale.blow()
	if m >= stop - 0.5:
		if part_now() == DEEP:
			_deep()
		return 0.0
	return float(cfg["lead_ms"]) * clampf((ahead - float(cfg["gap_m"]) * 0.5) / float(cfg["gap_m"]), 0.35, 1.0) * clampf((stop - m) / 12.0, 0.12, 1.0)


func _strays() -> bool:
	var p: Vector3 = mail.boat.lumi.global_position
	return _lead.nearest_m(p) - float(_state["m"]) > float(cfg["wait_m"]) or _lead.off_m(p) > 90.0


func _next_bell() -> int:
	for k: int in int(cfg["bells"]):
		if not _bell_quiet(k):
			return k
	return int(cfg["bells"]) - 1


## A dirty hex just ahead of it, -1 for none. When the bow may not clean any more, or he does not get
## at it, the whale dives under.
func _rubbish() -> int:
	return -1 if _held_t > 25.0 or not mail.boat.get("_may") else _dirt_ahead()


## The same whether it waits for it or not.
func _dirt_ahead() -> int:
	var m: float = float(_state["m"])
	for on: float in [12.0, 22.0]:
		var c: int = lane.grid.cell_at_exact(_lead.at(m + on))
		if lane.cells.junk[c] > SphereCells.CLEAN_LEFT:
			return c
	return -1


func _quiet(k: int) -> void:
	if part_now() != BELLS or _bell_quiet(k):
		return
	(_state["bells"] as Array).append(k)
	GameState.stats[BELLS_STEP] = (_state["bells"] as Array).size()
	_keep()
	_dress_bell(_things["bell:%d" % k], k)
	Audio.play("tw_song_bell_wrap")
	whale.blow()
	if part_now() == HORN:
		EventBus.toast.emit(tr("The last bell is quiet. Listen to how still it is now."), "story")


var _clang_t: float = 3.0


func _clang(delta: float) -> void:
	_clang_t -= delta
	if _clang_t > 0.0 or part_now() != BELLS:
		return
	_clang_t = 2.3
	var at: Vector3 = _on_lead(bell_m(_next_bell())).origin
	Audio.play_at("tw_song_wreck_bell", at, 1.0, 0.0, 0.0, "", 30.0, 260.0)


# --- It breathes --------------------------------------------------------------------------------------

## Worn out, it lies still at the surface. Clumps of trash drift at it, in waves, and the bow takes
## them out of the water. One that gets there makes it duck away; the swell carries it off again.
func _breathe(delta: float, p: Vector3) -> void:
	_shy_t = maxf(0.0, _shy_t - delta)
	_sink_to = 0.7 if _shy_t > 0.0 else 0.1 + 0.05 * sin(_t * 0.5)
	_breath_t -= delta
	var done: int = _stat(BREATH_STEP)
	if _breath_t < 0.0 and _shy_t <= 0.0:
		_breath_t = lerpf(6.0, 10.0, float(done) / waves_to(9))  # calmer all the time
		whale.blow()
	if not mail.boat.aboard or _strays():
		return  # the sea waits for him
	if _clumps.is_empty():
		_wave_t -= delta
		if _wave_t <= 0.0:
			_wave_t = float(cfg["wave_wait_s"])
			_drift_in(done)
		return
	var bow: Vector3 = p + mail.boat.lumi.forward() * float(cfg["bow_m"])
	for c: Dictionary in _clumps.duplicate():
		var n: Node3D = c["node"]
		var off: Vector3 = _from_back(n.global_position)
		c["back"] = maxf(0.0, float(c["back"]) - delta)
		var way: Vector3 = off.normalized() * (4.5 if float(c["back"]) > 0.0 else -float(c["ms"]))
		var up: Vector3 = (n.global_position + way * delta).normalized()
		n.global_position = _on_sea(up)
		n.global_basis = Basis(up.cross(n.global_basis.z).normalized(), up, n.global_basis.z.slide(up).normalized()).orthonormalized().rotated(up, delta * 0.12)
		if (n.global_position - bow).slide(up).length() < float(cfg["catch_m"]) or (n.global_position - p).slide(up).length() < float(cfg["catch_m"]) * 0.7:
			_catch(c)
		elif off.length() < 5.5 and float(c["back"]) <= 0.0:
			c["back"] = 7.0
			_shy_t = 3.0
			Audio.play("tw_song_shy")
			if not _told_drift:
				_told_drift = true
				EventBus.toast.emit(tr("It ducks away from the trash. Catch the next one before it gets there."), "info")


## The clumps still to come of the wave that is on, all from different sides.
func _drift_in(done: int) -> void:
	var wave: int = 0
	while waves_to(wave + 1) <= done:
		wave += 1
	var from: float = randf() * TAU
	var many: int = waves_to(wave + 1) - done
	for k: int in many:
		var at: Vector3 = _open_side(from + TAU * (k + 0.25 * randf()) / many, float(cfg["drift_m"]) + 9.0 * k)
		var n: Node3D = Props.drift(done + k)
		add_child(n)
		n.global_transform = Transform3D(SphereGrid.frame(at.normalized()), at)
		n.scale = Vector3.ONE * 0.05
		n.create_tween().tween_property(n, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_SINE)
		_clumps.append({"node": n, "back": 0.0, "ms": float(cfg["drift_ms"]) * (1.0 + 0.12 * wave)})
	if wave > 0:
		EventBus.toast.emit([tr("Its breath gets slower. More trash comes in with the current."), tr("Nearly there. It has opened its eye and looks at the boat.")][mini(wave, 2) - 1], "story")


## A place on open water that far off the whale, on one side of it if there is water, or nearer.
func _open_side(turn: float, far: float) -> Vector3:
	var up: Vector3 = whale.global_position.normalized()
	for k: int in 12:
		var way: Vector3 = whale.global_basis.z.slide(up).normalized().rotated(up, turn + (k % 6) * PI / 3.0)
		var at: Vector3 = whale.global_position + way * far * (1.0 if k < 6 else 0.6)
		if lane.open(lane.grid.cell_at_exact(at.normalized())):
			return _on_sea(at)
	return _on_lead(float(_state["m"]) + far * 0.7).origin


func _catch(c: Dictionary) -> void:
	_clumps.erase(c)
	var n: Node3D = c["node"]
	var go: Tween = n.create_tween()
	go.tween_property(n, "scale", Vector3.ONE * 0.05, 0.45).set_trans(Tween.TRANS_SINE)
	go.tween_callback(n.queue_free)
	Vfx.burst("puff", n.global_position, Color(0.9, 0.97, 1.0, 0.8), 1.8)
	Audio.play("sweep", 0.8, -5.0)
	GameState.stats[BREATH_STEP] = _stat(BREATH_STEP) + 1
	if part_now() != BREATH:
		whale.blow()
		whale.sing(0.9)
		Audio.play("ding", 0.8, -6.0)
		EventBus.toast.emit(tr("It takes one long breath and lifts its head. It is ready to go."), "story")
	_keep()


func _drop_clumps() -> void:
	for c: Dictionary in _clumps:
		(c["node"] as Node).queue_free()
	_clumps.clear()


# --- It eats ------------------------------------------------------------------------------------------

func _shoal() -> Vector3:
	return _on_lead(shoal_m(_stat(FEED_STEP))).origin


func _off_shoal() -> Vector3:
	var at: Vector3 = _shoal()
	return (mail.boat.lumi.global_position - at).slide(at.normalized())


## How tight the shoal is, 0 to 1.
func herded() -> float:
	return clampf(_swept / (TAU * float(cfg["feed_turns"])), 0.0, 1.0)


## Every bit he sails round the shoal, either way, draws it closer; straight through it, it opens up
## again. Bunched up, it is a meal: the whale comes up through it. True while it does.
func _herd(delta: float, p: Vector3) -> bool:
	var id: String = "shoal:%d" % _stat(FEED_STEP)
	var fish: Node3D = (_things[id] as Node3D).get_child(0) if _things.has(id) else null
	if _lunge_t >= 0.0:
		return _come_up(delta, fish)
	var off: Vector3 = _off_shoal()
	if mail.boat.aboard and _was_at != Vector3.ZERO:
		if off.length() < 6.0:
			if _swept > 0.6 and not _told_fish:
				_told_fish = true
				EventBus.toast.emit(tr("Not through them. Go round them, a little further out."), "info")
			_swept = maxf(0.0, _swept - delta * 1.2)
		elif off.length() < float(cfg["feed_wide_m"]):
			var was: int = int(_swept / (TAU / 4.0))
			_swept += minf(off.angle_to(_was_at), 0.2)
			if int(_swept / (TAU / 4.0)) > was:  # a quarter round
				_ring_at(p, 8.0, 2.0)
				Audio.play("sweep", 0.8 + 0.35 * herded(), -9.0)
	_was_at = off
	if fish != null:
		Props.stir(fish, _t, herded())
	if herded() >= 1.0 and float(_state["m"]) > shoal_m(_stat(FEED_STEP)) - float(cfg["feed_wait_m"]) - 25.0:
		_lunge_t = 0.0
		whale.sing(0.9)
		return true
	return false


func _come_up(delta: float, fish: Node3D) -> bool:
	var left: float = shoal_m(_stat(FEED_STEP)) - float(_state["m"])
	var was: float = _lunge_t
	if left > 7.0:
		_sink_to = 1.0
		if fish != null:
			Props.stir(fish, _t, 1.0)
		return true
	_lunge_t += delta
	_sink_to = 0.1
	if was == 0.0:
		whale.breach()
	if fish != null:  # what is left of them is off in all directions
		Props.stir(fish, _t, 1.0 - smoothstep(1.4, 3.4, _lunge_t) * 1.6)
		fish.visible = _lunge_t < 3.6
	if _lunge_t < 5.0:
		return true
	_lunge_t = -1.0
	_swept = 0.0
	_was_at = Vector3.ZERO
	var k: int = _stat(FEED_STEP)
	GameState.stats[FEED_STEP] = k + 1
	_keep()
	EventBus.toast.emit([tr("A whole mouthful. There is another shoal further on."), tr("That was good. It swims like a different whale now.")][mini(k, 1)], "story")
	return false


# --- Something calls back -----------------------------------------------------------------------------

func _at_horn() -> bool:
	return part_now() == HORN and not _strays() and float(_state["m"]) >= horn_m(_stat(HORN_STEP)) - 1.0


## The way to the one that calls: it swims about out there, each time it is somewhere else.
func _far_way() -> Vector3:
	var up: Vector3 = mail.boat.lumi.global_position.normalized()
	var turns: Array = cfg["horn_turn_deg"]
	var on: Vector3 = -_on_lead(horn_m(_stat(HORN_STEP))).basis.z
	return on.slide(up).normalized().rotated(up, deg_to_rad(float(turns[mini(_stat(HORN_STEP), turns.size() - 1)])))


func _bow_off() -> float:
	return mail.boat.lumi.forward().angle_to(_far_way())


func _points() -> bool:
	return _bow_off() < deg_to_rad(float(cfg["horn_deg"]))


func _hark(delta: float) -> void:
	var here: bool = _at_horn()
	_show("horn", here and mail.boat.aboard, _put_horn)
	if not here:
		_dial(0.03)
		_wait_t = 0.0
		return
	_wait_t += delta if mail.boat.aboard and _horn_t < 0.0 else 0.0
	_dial(1.0 if _points() else clampf(0.86 - _bow_off() / PI, 0.03, 0.8))


func _put_horn(n: Node3D) -> void:
	n.reparent(mail.boat.lumi, false)
	_use(n, 6.0, func() -> String: return tr("%s   sound the horn") % "E" if _points() else tr("Turn the bow to the song."), _sound_horn, func() -> bool: return _at_horn() and _horn_t < 0.0)


func _sound_horn() -> void:
	if not _at_horn() or _horn_t >= 0.0 or not _points():
		return
	_horn_t = 0.0
	_say_far("horn", mail.boat.lumi.global_position + mail.boat.lumi.forward() * 4.0, 0.0, 1.0)
	_ring_at(mail.boat.lumi.global_position + mail.boat.lumi.forward() * 9.0, 14.0, 2.6)


## The voice from far out, and its ring on the water beside the boat.
func _call_back(loud: float) -> void:
	var p: Vector3 = mail.boat.lumi.global_position
	_say_far("tw_song_whale_far", p + _far_way() * 90.0, lerpf(-8.0, 0.0, loud), 0.84)
	_ring_at(p + _far_way() * 13.0, lerpf(3.0, 9.0, loud), 2.0)


func _say_far(what: String, at: Vector3, db: float, pitch: float) -> void:
	var s: AudioStream
	if Audio.has_sound(what):
		var takes: Array = Audio.streams_of(what)
		if takes.is_empty():  # the sound is listed but none of its takes imported
			return
		s = takes[Audio.pick_take(what, takes.size())]
	else:  # the boat's horn
		s = (load("res://planet/planets/tidewell/whale_song.gd") as GDScript).call("stream", what)
	if s == null:
		return
	if _far == null:
		_far = whale.call("_player", 60.0, 1500.0)
		_far.reparent(self)
	_far.global_position = at
	_far.stream = s
	_far.volume_db = db
	_far.pitch_scale = pitch
	_far.play()


func _horn_on(delta: float) -> void:
	if _horn_t < 0.0:
		return
	var was: float = _horn_t
	_horn_t += delta
	if was < 2.0 and _horn_t >= 2.0:
		_call_back(1.0)
		_ring_at(mail.boat.lumi.global_position + _far_way() * 70.0, 24.0, 4.0)
	if was < 3.4 and _horn_t >= 3.4:
		whale.sing(0.9)
		_ring_at(whale.global_position, 16.0, 3.0)
	if _horn_t < 4.6:
		return
	_horn_t = -1.0
	_wait_t = 0.0
	var k: int = _stat(HORN_STEP)
	GameState.stats[HORN_STEP] = k + 1
	_keep()
	EventBus.toast.emit([tr("It heard you. It is still far away."), tr("It has moved. It is much nearer now."), tr("It is coming. Our whale can hardly wait.")][mini(k, 2)], "story")


## Is it night when they sing to each other, the morning comes a little sooner than it would have.
func _toward_dawn(delta: float) -> void:
	var sky: SkyDirector = get_parent().get("sky_director") as SkyDirector
	if sky == null or sky.frozen or not mail.boat.aboard or sky.time_of_day > DAWN.x and sky.time_of_day < DAWN.y:
		return
	sky.spin = fposmod(sky.spin + TAU * delta * float(cfg["dawn_speed"]), TAU)


# --- Deep water --------------------------------------------------------------------------------------

func _deep() -> void:
	_deep_t = 0.0
	_other = Whale.new()
	add_child(_other)
	_other.setup(float(cfg["whale_m"]) * 1.12)
	_other.set_nets(0)
	_other.dive(1.0)
	_other.visible = false
	_small = Whale.new()
	add_child(_small)
	_small.setup(SMALL_M)
	_small.dive(1.0)
	_small.visible = false


## The other one answers; ours swims once round the boat, breathes, and they go together. The small
## one tries the leap too.
func _farewell(delta: float) -> void:
	var was: float = _deep_t
	_deep_t += delta
	var end: Transform3D = _on_lead(_lead.length_m())
	var p: Vector3 = mail.boat.lumi.global_position
	var up: Vector3 = p.normalized()
	var meet: Vector3 = end.origin - end.basis.z * 55.0
	for beat: Array in [[1.0, _answers.bind(meet)], [6.0, _answers.bind(meet)], [9.0, whale.blow], [14.5, _other.blow], [17.0, whale.breach], [21.4, _small.breach]]:
		if was < float(beat[0]) and _deep_t >= float(beat[0]):
			(beat[1] as Callable).call()
	_other.visible = _deep_t > 5.0
	var down: float = clampf(1.0 - (_deep_t - 5.0) * 0.3, 0.12, 1.0) if _deep_t < 24.0 else clampf((_deep_t - 24.0) * 0.4, 0.12, 1.0)
	_other.dive(down)
	_other.swim(4.0)
	var oup: Vector3 = meet.normalized()
	var turn: float = _deep_t * 0.12
	var oat: Vector3 = _on_sea(meet + (end.basis.x * cos(turn) - end.basis.z * sin(turn)) * 22.0)
	var oon: Vector3 = (-end.basis.x * sin(turn) - end.basis.z * cos(turn)).slide(oup).normalized()
	_other.global_transform = Transform3D(Basis(oup.cross(oon).normalized(), oup, oon), oat)
	_small.visible = _other.visible
	_small.dive(down if _deep_t < 24.0 else 0.12)
	_small.swim(6.0)
	_place_whale(_small, oat + oon.cross(oup) * 9.0 - oon * (3.0 + 2.0 * sin(_t * 0.6)), oon)
	_look_at_leap(delta)
	_sunk = 0.12 if _deep_t < 24.0 else clampf((_deep_t - 24.0) * 0.4, 0.12, 1.0)
	_sink_to = _sunk
	whale.dive(_sunk)
	var on: Vector3
	var speed: float = 7.0
	if _deep_t < 13.0:  # round the boat
		var out: Vector3 = (whale.global_position - p).slide(up)
		var round_: Vector3 = up.cross(out).normalized()
		on = (round_ - out.normalized() * clampf((out.length() - 17.0) / 12.0, -1.0, 1.0)).normalized()
	else:
		on = (oat - whale.global_position).slide(whale.global_basis.y)
		speed = 9.0 if on.length() > 14.0 else 4.0
		on = on.normalized() if on.length() > 14.0 else oon
	whale.swim(speed)
	on = whale.global_basis.z.slerp(on, 1.0 - exp(-1.3 * delta))
	_set_whale(whale.global_position + on * speed * delta, on)
	if _deep_t < DEEP_S:
		return
	_deep_t = -1.0
	whale.visible = false
	_other.queue_free()
	_other = null
	_let_view()
	_small_left = float(cfg["race_m"])
	_small_t = 3.0
	GameState.stats[DEEP_STEP] = 1
	_state["m"] = _lead.length_m()
	_keep()


static func _place_whale(w: Node3D, at: Vector3, ahead: Vector3) -> void:
	var up: Vector3 = at.normalized()
	ahead = ahead.slide(up).normalized()
	w.global_transform = Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), at)


## The view leans to the leap and turns to it, unless the player looks round himself.
func _look_at_leap(delta: float) -> void:
	var world: Node = get_parent()
	if world == null:
		return
	var lumi: Patch = mail.boat.lumi
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	var w: float = smoothstep(12.0, 15.5, _deep_t) * smoothstep(DEEP_S - 0.3, DEEP_S - 3.0, _deep_t)
	if orbit == null or not is_instance_valid(orbit.cam):
		return
	var cam: SphereCam = orbit.cam
	if _view.is_empty():
		if w <= 0.0 or _deep_t > 20.0 or cam.target != lumi or cam.view != "follow" or cam.lens_view:
			return
		_view = {"distance": cam.distance}
		_eye = Node3D.new()
		add_child(_eye)
		_eye.global_position = lumi.global_position
		cam.target = _eye
	if w <= 0.0 or cam.target != _eye or cam.view != "follow" or world.get("launching") == true:
		return _let_view()
	var up: Vector3 = lumi.up()
	var to: Vector3 = (whale.global_position - lumi.global_position).slide(up)
	_eye.global_position = lumi.global_position + (to.normalized() * EYE_M + up * 1.5) * w
	cam.distance = lerpf(float(_view["distance"]), VIEW_M, w)
	if float(cam.get("_since_look")) > 1.0:
		var off: float = (-cam.view_frame().z).slide(up).signed_angle_to(to, up)
		cam.add_yaw(clampf(off, -1.0, 1.0) * w * (1.0 - exp(-1.5 * delta)))


## The camera as it was. Safe to call at any time.
func _let_view() -> void:
	if _view.is_empty():
		return
	var orbit: SliceOrbit = get_parent().get("orbit") as SliceOrbit if get_parent() != null else null
	if orbit != null and is_instance_valid(orbit.cam) and orbit.cam.target == _eye and is_instance_valid(mail.boat.lumi):
		orbit.cam.target = mail.boat.lumi
		orbit.cam.distance = _view["distance"]
	_view = {}
	if is_instance_valid(_eye):
		_eye.queue_free()
	_eye = null


## On the way to the quay the small one swims beside the boat and leaps when it is fast, for a while.
func _race(delta: float) -> void:
	if _small == null:
		return
	var lumi: Patch = mail.boat.lumi
	var fast: float = lumi.sphere_motor.hv.length() if mail.boat.aboard else 0.0
	var up: Vector3 = lumi.up()
	_small_left -= fast * delta
	var beside: Vector3 = lumi.global_position + lumi.forward().cross(up) * 8.5 + lumi.forward() * (2.0 + 4.0 * sin(_t * 0.4))
	var gap: Vector3 = (beside - _small.global_position).slide(up)
	var on: Vector3 = lumi.forward() if gap.length() < 6.0 else gap.normalized()
	var ms: float = clampf(fast + (gap.length() - 2.0) * 0.7, 1.5, 17.0) if gap.length() > 2.0 else maxf(fast, 1.5)
	if _small_left <= 0.0:  # home to the others
		on = -lumi.forward().rotated(up, 0.5)
		ms = 7.0
		_small.dive(1.0)
	else:
		_small.dive(0.1)
	on = _small.global_basis.z.slide(up).normalized().slerp(on, 1.0 - exp(-2.0 * delta)).normalized()
	var at: Vector3 = _small.global_position + (on * ms + (gap * 0.35 if gap.length() < 6.0 and _small_left > 0.0 else Vector3.ZERO)) * delta
	_small.visible = true
	_small.swim(ms)
	_place_whale(_small, _on_sea(at), on)
	_small_t -= delta
	if _small_left > 0.0 and _small_t < 0.0 and fast > 6.0 and gap.length() < 14.0:
		_small_t = randf_range(6.5, 11.0)
		_small.breach()
	elif _small_left <= 0.0 and _small_t > -90.0:
		if _small_t > -50.0:
			EventBus.toast.emit(tr("The small one turns round. The others are calling it."), "story")
			_small_t = -60.0
			_small.blow()
			get_tree().create_timer(6.0).timeout.connect(_small_home)


func _small_home() -> void:
	if is_instance_valid(_small):
		_small.queue_free()
	_small = null


# --- Later ------------------------------------------------------------------------------------------

## After the chapter they come up beside the mail boat now and then, breathe, and are gone. Never while
## the card has him busy at the wheel (QUIET).
func _greet(delta: float) -> void:
	if _meet_t >= 0.0:
		return _meet(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	if not mail.boat.aboard or mail.boat.lumi.sphere_motor.hv.length() < 3.0 or not _free_card():
		return
	_greet_t -= 1.0
	if _greet_t > 0.0:
		return
	var at: Vector3 = _greet_place()
	if at == Vector3.ZERO:
		_greet_t = 15.0
		return
	_greet_t = randf_range(float(cfg["greet_s"][0]), float(cfg["greet_s"][1]))
	_meet_t = 0.0
	var on: Vector3 = mail.boat.lumi.forward()
	for k: int in 2 + int(randf() < 0.5):
		var w: Node3D = Whale.new()
		add_child(w)
		w.setup(SMALL_M if k == 1 else float(cfg["whale_m"]))
		w.dive(1.0)
		_place_whale(w, _on_sea(at + on.cross(at.normalized()) * 13.0 * k - on * 6.0 * k), on)
		_pod.append(w)


func _free_card() -> bool:
	var card: Objectives = get_parent().get("objectives") as Objectives
	if card == null or card.step >= card.chain.size():
		return true
	var def: Dictionary = card.chain[card.step]
	return str(def.get("trail", "")) != "mail" or not QUIET.has(str(def.get("part", "")))


## Ahead and to one side, on wide open water. ZERO: there is none here.
func _greet_place() -> Vector3:
	var lumi: Patch = mail.boat.lumi
	for turn: float in [0.55, -0.55, 0.9, -0.9]:
		var at: Vector3 = lumi.global_position + lumi.forward().rotated(lumi.up(), turn) * float(cfg["greet_m"])
		if _all_open(at.normalized(), 32.0):
			return _on_sea(at)
	return Vector3.ZERO


func _meet(delta: float) -> void:
	var was: float = _meet_t
	_meet_t += delta
	for k: int in _pod.size():
		var w: Node3D = _pod[k]
		w.swim(5.0)
		w.dive(1.0 if _meet_t < 0.6 * k or _meet_t > 16.0 + k else 0.08)
		_place_whale(w, _on_sea(w.global_position + w.global_basis.z * 5.0 * delta), w.global_basis.z)
		var breath: float = 3.0 + 1.7 * k
		if was < breath and _meet_t >= breath:
			w.blow()
	if was < 5.5 and _meet_t >= 5.5:
		_pod[0].sing(0.5)
		if not _state.get("greeted", false):
			_state["greeted"] = true
			_keep()
			EventBus.toast.emit(tr("There they are. They know the boat now."), "story")
	if was < 9.0 and _meet_t >= 9.0:
		_pod[1].breach()
	if _meet_t > 21.0:
		_meet_t = -1.0
		for w: Node3D in _pod:
			w.queue_free()
		_pod.clear()


func _answers(at: Vector3) -> void:
	_other.sing(0.8)
	_ring_at(at, 22.0, 4.0)
	_ring_at(mail.boat.lumi.global_position + (at - mail.boat.lumi.global_position).slide(at.normalized()).normalized() * 14.0, 9.0, 2.4)


func _keep_log() -> void:
	if part_now() != LOG:
		return
	GameState.stats[LOG_STEP] = 1
	Audio.play("tw_song_log")
	mail.go_ashore()
	_page(PLACES)


# --- The way over the sea ---------------------------------------------------------------------------

## Where the boat should go next, whether the marker shows it or not.
func _goal() -> Vector3:
	var now: int = part_now()
	if now < PLACES:
		var at: Vector3 = place_at(now)
		return _on_sea(at + (mail.boat.lumi.global_position - at).slide(at.normalized()).normalized() * 6.0)
	if now == NETS:
		return _alongside()
	if now == LOG:
		return mail.dock_xf(int(cfg["quay"])).origin
	var m: float = float(_state["m"])
	if _strays():
		return _on_lead(m + float(cfg["gap_m"])).origin
	if now == BREATH:
		var next: Vector3 = _on_lead(m + float(cfg["gap_m"])).origin
		var near: float = INF
		for c: Dictionary in _clumps:  # the one that gets there first
			var far: float = _from_back((c["node"] as Node3D).global_position).length() + 60.0 * float(float(c["back"]) > 0.0)
			if far < near:
				near = far
				next = (c["node"] as Node3D).global_position
		return next
	if now == FEED:
		return _shoal()
	if now == HORN and _at_horn():
		var p: Vector3 = mail.boat.lumi.global_position
		return p if _points() else _on_sea(p + _far_way() * 45.0)
	var dirt: int = _rubbish()
	if dirt >= 0:
		return _on_sea(lane.grid.centers[dirt])
	if now == HORN:
		return _on_lead(minf(m + 70.0, horn_m(_stat(HORN_STEP)) + 45.0)).origin
	if now == DEEP:
		return _on_lead(minf(m + 70.0, _lead.length_m() + 5.0)).origin
	var bell: float = bell_m(_next_bell())
	if bell - m < float(cfg["wait_m"]) * 0.9:
		return _on_lead(bell, float(cfg["bell_side_m"]) * (0.55 if _next_bell() % 2 == 0 else -0.55)).origin
	return _on_lead(m + 70.0).origin


func _tend_way() -> void:
	_clang(POLL_S)
	var now: int = part_now()
	var shown: bool = mail.boat.aboard and begun() and (now == LOG or now == NETS or _lost() or now < PLACES and _helps())
	if _floats != null:
		_floats.visible = shown and _way != null and _way_to == _way_key()
	if not mail.boat.aboard or not begun() or _leads() and not _lost() or _looking:
		return
	var p: Vector3 = mail.boat.lumi.global_position
	if _way_to != _way_key() or _way != null and _way.off_m(p) > LOST_M:
		_look(p)


func _leads() -> bool:
	return part_now() >= BREATH and part_now() <= DEEP


## Something happens that he only looks at or listens to: no marker, nothing to press.
func _looks_on() -> bool:
	return _deep_t >= 0.0 or _horn_t >= 0.0 or _lunge_t >= 0.0


## Back from somewhere else, far from the way out: he needs a way to the whale first.
func _lost() -> bool:
	return _leads() and _lead.off_m(mail.boat.lumi.global_position) > 90.0


func _way_key() -> String:
	return str(mini(part_now(), LOG))


func _look(p: Vector3) -> void:
	_looking = true
	var key: String = _way_key()
	var cells: PackedInt32Array = await lane.find(lane.grid.cell_at_exact(p), lane.grid.cell_at_exact(_goal()), get_tree())
	_looking = false
	if not lane.here(self) or not SiteReach._alive(mail) or _way_key() != key:
		return
	_way_to = key
	_way = SeaWay.new(lane.grid, Array(cells), lane.radius) if cells.size() > 1 else null
	if _way != null:
		_lay_floats()


func _lay_floats() -> void:
	if _floats != null:
		_floats.queue_free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MailProps.float_mesh()
	var every: float = float(cfg["float_every_m"])
	mm.instance_count = int(_way.length_m() / every)
	for i: int in mm.instance_count:
		var m: float = (i + 0.5) * every
		var up: Vector3 = _way.at(m)
		var on: Vector3 = (_way.at(m + 6.0) - _way.at(m - 6.0)).slide(up).normalized()
		up = (up + on.cross(up) * (3.4 if i % 2 == 0 else -3.4) / _way.radius).normalized()
		mm.set_instance_transform(i, Transform3D(SphereMath.basis_from_up_fwd(up, on.slide(up).normalized()), up * mail.boat_sea(up)))
	_floats = MultiMeshInstance3D.new()
	_floats.multimesh = mm
	_floats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floats.visible = false
	add_child(_floats)


# --- For the card and the test player ---------------------------------------------------------------

## The base to fly to when the boat is far off.
func trail_site() -> int:
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if not ready_ or mail.boat.aboard or sites == null or not sites.rocket_unlocked():
		return -1
	var p: Vector3 = mail.boat.lumi.global_position
	var site: int = int(mail.cfg["stops"][int(cfg["home"]) if part_now() < 3 else int(cfg["quay"])])
	if mail.boat.global_position.distance_to(p) < mail.BACK_M or (mail.hubs[site] * lane.radius).distance_to(p) < 340.0:
		return -1
	return site


func trail_target() -> Variant:
	if not ready_:
		return null
	if trail_site() >= 0:
		var sites: OrbitSites = OrbitSites.of(get_parent())
		return sites.rocket_spot.global_position if sites.rocket_spot.visible else null
	if not mail.boat.aboard:
		return mail.boat.global_position
	var now: int = part_now()
	if now < PLACES and not _is_found(now) and not _helps():
		return null  # he listens for it
	if _looks_on():
		return null  # he looks and listens
	if now == BREATH and _clumps.is_empty() and not _strays():
		return null
	if now == HORN and _at_horn() and not _points() and _wait_t < float(cfg["horn_help_s"]):
		return null  # by ear first
	return _goal()


func trail_hex() -> int:
	return -1


func trail_way() -> Variant:
	var to: Variant = trail_target()
	if not to is Vector3 or not mail.boat.aboard:
		return to
	return way_to_goal()


## The point to steer for now, over open water.
func way_to_goal() -> Vector3:
	var p: Vector3 = mail.boat.lumi.global_position
	if _deep_t >= 0.0:
		return p  # he looks on
	var to: Vector3 = _goal()
	if part_now() == BREATH and not _strays():
		return _round_whale(p, to)
	if part_now() == FEED and not _strays() and _off_shoal().length() < 45.0:
		if _lunge_t >= 0.0:
			return p
		var up: Vector3 = to.normalized()
		return _on_sea(to + _off_shoal().normalized().rotated(up, 0.8) * 19.0)  # round it
	if part_now() == HORN and _at_horn():
		return to
	if p.distance_to(to) < (60.0 if part_now() < PLACES else 40.0):
		return to
	if (part_now() == NETS or _leads()) and _lead.off_m(p) < LED_M:
		var m: float = _lead.nearest_m(p)
		return _lead.at(m + clampf(_lead.nearest_m(to) - m, -28.0, 28.0)) * p.length()
	if _way == null or _way_to != _way_key():
		return p
	return _way.at(_way.nearest_m(p) + 28.0) * p.length()


## Straight there, or round the whale when it lies between.
func _round_whale(p: Vector3, to: Vector3) -> Vector3:
	var up: Vector3 = whale.global_position.normalized()
	var a: Vector3 = (p - whale.global_position).slide(up)
	var b: Vector3 = (to - whale.global_position).slide(up)
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3.ZERO, a, b)
	if near.length() > 13.0 or a.length() < 0.1:
		return to
	var side: float = signf(a.cross(b).dot(up))
	return _on_sea(whale.global_position + a.normalized().rotated(up, (0.75 if side >= 0.0 else -0.75)) * 21.0)
