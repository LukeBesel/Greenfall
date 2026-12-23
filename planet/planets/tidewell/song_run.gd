extends Node3D
## The song under the water: something sings in the sea, and it isn't a ship. Lumi follows the song
## with the mail boat, louder and quieter, past three listening buoys that a school class left. At the
## end of it a whale lies in Corran's old nets. He cuts it free, slowly, for the boat frightens it, and
## then sails ahead of it: old wreck bells clang on the way out, and it only passes the ones he has
## quietened. In deep water another whale answers.
##
## Boat, lanes and landings are the mail round's (mail_run.gd passes the card's questions on:
## route.json "trail": "mail", "part": "song"). Numbers: song_run.json. Looks: whale.gd, song_props.gd.
## Saved: GameState.flags["tw_song"] {places: [cell], lead: [cells], cuts, bells: [k], m}; the card counts
## GameState.stats tw_song_boat, tw_song_1 to 3, tw_song_free, tw_song_bells, tw_song_deep and
## tw_song_log. While Lumi listens the card says whether the song gets louder; the marker shows the place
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
const BELLS_STEP: String = "tw_song_bells"
const BUOY_M: float = 3.4        # and this far off a buoy
const DEEP_STEP: String = "tw_song_deep"
const LOG_STEP: String = "tw_song_log"
const ANSWERED: String = "tw_harbour_answered"
const PLACES: int = 3
const POLL_S: float = 0.3
const AHEAD_STEPS: int = 4       # so many steps before the first one the places are looked for
const LOST_M: float = 180.0
const LED_M: float = 60.0  # this near the whale's own way the boat needs no other (it came round to the quay meanwhile)
const TRIES: int = 14            # places looked at before the chapter is left out
const NEAR_M: float = 170.0      # "right here somewhere"
const WIDE_M: float = 4.6        # the boat's middle keeps this far off the whale's back
const DEEP_S: float = 24.0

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


func _init() -> void:
	name = "SongRun"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _process(delta: float) -> void:
	_t += delta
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


## 0 to 2: the listening places; 3 the nets, 4 the bells, 5 deep water, 6 the log on the quay, 7 over.
func part_now() -> int:
	for k: int in PLACES:
		if _stat(key_of(k)) < 1:
			return k
	if _stat(FREE_STEP) < int(cfg["nets"]):
		return 3
	if _stat(BELLS_STEP) < int(cfg["bells"]):
		return 4
	if _stat(DEEP_STEP) < 1:
		return 5
	return 6 if _stat(LOG_STEP) < 1 else 7


func begun() -> bool:
	return _stat(BOAT_STEP) > 0


func over() -> bool:
	return part_now() >= 7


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
	GameState.stats[BELLS_STEP] = int(cfg["bells"])
	GameState.stats[DEEP_STEP] = 1
	GameState.stats[LOG_STEP] = 1
	MailRun.pass_by(get_parent())
	set_process(false)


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
		_state = await _plan()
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
	if deeps.is_empty():
		deeps = await _open_places(quay, 350.0, float(cfg["quay_m"]), float(cfg["roomy_m"]))
	for turn: int in TRIES:
		var places: Array[int] = []
		var from: Vector3 = home
		for k: int in PLACES + 1:
			var reach: Array = cfg["leg_m"] if k < PLACES else cfg["net_m"]
			var free: Array[int] = await _open_places(from, float(reach[0]), float(reach[1]), float(cfg["roomy_m"]))
			free = free.filter(func(c: int) -> bool: return places.all(func(o: int) -> bool: return grid.distance_m(o, c) > float(reach[0]) * 0.8) \
				and grid.centers[c].angle_to(home) * lane.radius > 420.0 and grid.centers[c].angle_to(quay) * lane.radius > float(cfg["lead_m"][0]) * 0.6)
			if free.is_empty():
				break
			# On toward the quay, a little to one side or the other: another way each turn.
			free.sort_custom(func(a: int, b: int) -> bool: return grid.centers[a].angle_to(quay) < grid.centers[b].angle_to(quay))
			var pick: int = free[(turn + k * 2 + 1) % mini(6, free.size())]
			var way: PackedInt32Array = await lane.find(grid.cell_at_exact(from), pick, get_tree())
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
	var first: float = float(cfg["drag_m"]) * (float(cfg["nets"]) - 1.0) + 150.0
	return lerpf(first, _lead.length_m() - 170.0, float(k) / maxf(1.0, float(cfg["bells"]) - 1.0))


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
	var now: int = part_now()
	var see: float = float(cfg["see_m"])
	for k: int in PLACES:
		_show("place:%d" % k, begun() and k <= now and place_at(k).distance_to(lumi) < see and (k < now or _is_found(k)), _put_place.bind(k))
	for k: int in int(cfg["bells"]):
		_show("bell:%d" % k, now >= 3 and _on_lead(bell_m(k)).origin.distance_to(lumi) < see, _put_bell.bind(k))
	_show("net", now == 3, _put_net)
	_show("quay", now == 6 and mail.landing_xf(int(cfg["quay"])).origin.distance_to(lumi) < see, _put_quay)
	if now < PLACES and begun():
		_listen(now, delta)
	elif _gauge != null:
		_gauge.queue_free()
		_gauge = null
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
	for n: Node in [_gauge, _floats, whale, _other]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_gauge = null
	_floats = null
	whale = null
	_other = null
	set_process(false)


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
	_use(n, float(cfg["bell_m"]), func() -> String: return tr("%s   tie the clapper of the bell") % "E", _quiet.bind(k), func() -> bool: return part_now() == 4 and not _bell_quiet(k))


func _dress_bell(n: Node3D, k: int) -> void:
	for old: Node in n.get_children():
		old.queue_free()
	n.add_child(MailProps.buoy(40 + k, _bell_quiet(k), 1.5))


func _put_net(n: Node3D) -> void:
	n.global_position = _alongside()
	_use(n, float(cfg["cut_m"]), _net_words, _cut, func() -> bool: return part_now() == 3)


func _put_quay(n: Node3D) -> void:
	n.global_transform = mail.landing_xf(int(cfg["quay"]))
	_use(n, 16.0, func() -> String: return tr("%s   put the whale log in the box") % "E", _keep_log, func() -> bool: return part_now() == 6)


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
	if _gauge == null:
		_gauge = Props.song_buoy()
		mail.boat.add_child(_gauge)
		_gauge.position = Vector3(0.72, 0.75, -2.5)
		_gauge.scale = Vector3.ONE * 0.55
	_gauge.visible = mail.boat.aboard
	Props.set_loud(_gauge, _loud(m))
	if not _is_found(k) and m < float(cfg["found_m"]):
		_find(k)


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
	await get_tree().create_timer(2.6).timeout
	if whale == null:
		return
	whale.blow()
	EventBus.toast.emit([tr("Something dark, bigger than the boat. It breathed, and now it is gone."),
		tr("There it is again. It pulls something behind it."), tr("It is tired. It hardly comes up any more.")][k], "story")
	await get_tree().create_timer(6.0).timeout
	if whale != null and part_now() <= k + 1:
		_sink_to = 1.0


func _read_page(k: int) -> void:
	if part_now() != k:
		return
	GameState.stats[key_of(k)] = 1
	_best_m = INF
	_page(k)


func _page(k: int) -> void:
	Audio.play("sweep", 1.3, -4.0)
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
	if not begun() or part_now() >= 6 or _deep_t >= 0.0:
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
	if now < 6 and not mail.boat.aboard:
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
	if now == 3:
		if _shy_t > 0.0:
			return tr("It is afraid of the boat. Wait until it comes up again, then go slowly.")
		if _drag_left > 0.0:
			return tr("It drags the nets on. Stay beside it.")
		return tr("Bring the boat slowly alongside and cut the net.")
	if now == 4:
		var k: int = _next_bell()
		if _strays():
			return tr("It can't hear where you are. Go back to it.")
		if _rubbish() >= 0:
			return tr("It won't swim through trash. Clear the way with the bow.")
		if bell_m(k) - float(_state["m"]) < float(cfg["bell_stop_m"]) + 8.0:
			return tr("The bell frightens it. Tie the clapper.")
		return tr("Sail slowly ahead. It follows the boat.")
	if now == 5:
		return tr("The last bit, out to deep water. It is right behind you.") if _deep_t < 0.0 else tr("Listen.")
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
	if now >= 6 and _deep_t < 0.0:
		whale.visible = false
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
	if now == 3:
		want = _caught(delta, p)
	else:
		want = _led(delta, p)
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
			Audio.play("whoosh", 0.6, -10.0)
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
	if _sunk < 0.5 and _deep_t < 0.0 and part_now() >= 3:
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
	if part_now() != 3 or _shy_t > 0.0 or _sunk > 0.4 or _drag_left > 0.0 or not _slow():
		return
	var at: Vector3 = whale.net_point(mini(_net_now(), int(cfg["nets"]) - 1))
	GameState.stats[FREE_STEP] = _stat(FREE_STEP) + 1
	whale.set_nets(int(cfg["nets"]) - _stat(FREE_STEP))
	var torn: Node3D = Props.net_float(true)
	add_child(torn)
	torn.global_transform = Transform3D(SphereGrid.frame(at.normalized()), _on_sea(at.normalized()))
	torn.create_tween().tween_property(torn, "scale", Vector3.ONE * 0.05, 14.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
	get_tree().create_timer(14.2).timeout.connect(torn.queue_free)
	Audio.play("sweep", 0.7, -2.0)
	Vfx.burst("puff", at, Color(0.85, 0.96, 1.0, 0.8), 1.6)
	if _stat(FREE_STEP) < int(cfg["nets"]):
		_drag_left = float(cfg["drag_m"])
	else:
		whale.blow()
		Audio.play("ding", 0.7, -5.0)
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
	if part_now() == 4:
		stop = bell_m(_next_bell()) - float(cfg["bell_stop_m"])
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
		if part_now() == 5:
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
	if part_now() != 4 or _bell_quiet(k):
		return
	(_state["bells"] as Array).append(k)
	GameState.stats[BELLS_STEP] = (_state["bells"] as Array).size()
	_keep()
	_dress_bell(_things["bell:%d" % k], k)
	Audio.play("tidewell_bell", 0.8, -14.0)
	Audio.play("sweep", 1.1, -4.0)
	whale.blow()
	if part_now() == 5:
		EventBus.toast.emit(tr("The last bell is quiet. Listen how still it is now."), "story")


var _clang_t: float = 3.0


func _clang(delta: float) -> void:
	_clang_t -= delta
	if _clang_t > 0.0 or part_now() != 4:
		return
	_clang_t = 2.3
	var at: Vector3 = _on_lead(bell_m(_next_bell())).origin
	Audio.play_at("clank", at, 0.55, -3.0, 0.12, "", 30.0, 260.0)


# --- Deep water --------------------------------------------------------------------------------------

func _deep() -> void:
	_deep_t = 0.0
	_other = Whale.new()
	add_child(_other)
	_other.setup(float(cfg["whale_m"]) * 1.12)
	_other.set_nets(0)
	_other.dive(1.0)
	_other.visible = false


## The other one answers; ours swims once round the boat, breathes, and they go together.
func _farewell(delta: float) -> void:
	var was: float = _deep_t
	_deep_t += delta
	var end: Transform3D = _on_lead(_lead.length_m())
	var p: Vector3 = mail.boat.lumi.global_position
	var up: Vector3 = p.normalized()
	var meet: Vector3 = end.origin - end.basis.z * 55.0
	for beat: Array in [[1.0, _answers.bind(meet)], [6.0, _answers.bind(meet)], [9.0, whale.blow], [14.5, _other.blow], [17.0, whale.breach]]:
		if was < float(beat[0]) and _deep_t >= float(beat[0]):
			(beat[1] as Callable).call()
	_other.visible = _deep_t > 5.0
	_other.dive(clampf(1.0 - (_deep_t - 5.0) * 0.3, 0.12, 1.0) if _deep_t < 21.0 else clampf((_deep_t - 21.0) * 0.4, 0.12, 1.0))
	_other.swim(4.0)
	var oup: Vector3 = meet.normalized()
	var turn: float = _deep_t * 0.12
	var oat: Vector3 = _on_sea(meet + (end.basis.x * cos(turn) - end.basis.z * sin(turn)) * 22.0)
	var oon: Vector3 = (-end.basis.x * sin(turn) - end.basis.z * cos(turn)).slide(oup).normalized()
	_other.global_transform = Transform3D(Basis(oup.cross(oon).normalized(), oup, oon), oat)
	_sunk = 0.12 if _deep_t < 21.0 else clampf((_deep_t - 21.0) * 0.4, 0.12, 1.0)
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
	GameState.stats[DEEP_STEP] = 1
	_state["m"] = _lead.length_m()
	_keep()


func _answers(at: Vector3) -> void:
	_other.sing(0.8)
	_ring_at(at, 22.0, 4.0)
	_ring_at(mail.boat.lumi.global_position + (at - mail.boat.lumi.global_position).slide(at.normalized()).normalized() * 14.0, 9.0, 2.4)


func _keep_log() -> void:
	if part_now() != 6:
		return
	GameState.stats[LOG_STEP] = 1
	Audio.play("thud", 1.1, -6.0)
	mail.go_ashore()
	_page(PLACES)


# --- The way over the sea ---------------------------------------------------------------------------

## Where the boat should go next, whether the marker shows it or not.
func _goal() -> Vector3:
	var now: int = part_now()
	if now < PLACES:
		var at: Vector3 = place_at(now)
		return _on_sea(at + (mail.boat.lumi.global_position - at).slide(at.normalized()).normalized() * 6.0)
	if now == 3:
		return _alongside()
	if now == 6:
		return mail.dock_xf(int(cfg["quay"])).origin
	var m: float = float(_state["m"])
	if _strays():
		return _on_lead(m + float(cfg["gap_m"])).origin
	var dirt: int = _rubbish()
	if dirt >= 0:
		return _on_sea(lane.grid.centers[dirt])
	if now == 5:
		return _on_lead(minf(m + 70.0, _lead.length_m() + 5.0)).origin
	var bell: float = bell_m(_next_bell())
	if bell - m < float(cfg["wait_m"]) * 0.9:
		return _on_lead(bell, float(cfg["bell_side_m"]) * (0.55 if _next_bell() % 2 == 0 else -0.55)).origin
	return _on_lead(m + 70.0).origin


func _tend_way() -> void:
	_clang(POLL_S)
	var now: int = part_now()
	var led: bool = now in [4, 5] and _lead.off_m(mail.boat.lumi.global_position) < LED_M
	var shown: bool = mail.boat.aboard and begun() and (now >= 3 and not led or now < PLACES and _helps())
	if _floats != null:
		_floats.visible = shown and _way != null and _way_to == _way_key()
	if not mail.boat.aboard or not begun() or led or _looking:
		return
	var p: Vector3 = mail.boat.lumi.global_position
	if _way_to != _way_key() or _way != null and _way.off_m(p) > LOST_M:
		_look(p)


func _way_key() -> String:
	return str(mini(part_now(), 6))


func _look(p: Vector3) -> void:
	_looking = true
	var key: String = _way_key()
	var cells: PackedInt32Array = await lane.find(lane.grid.cell_at_exact(p), lane.grid.cell_at_exact(_goal()), get_tree())
	_looking = false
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
	if _deep_t >= 0.0:
		return whale.global_position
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
	if p.distance_to(to) < (60.0 if part_now() < PLACES else 40.0):
		return to
	if part_now() in [3, 4, 5] and _lead.off_m(p) < LED_M:
		var m: float = _lead.nearest_m(p)
		return _lead.at(m + clampf(_lead.nearest_m(to) - m, -28.0, 28.0)) * p.length()
	if _way == null or _way_to != _way_key():
		return p
	return _way.at(_way.nearest_m(p) + 28.0) * p.length()
