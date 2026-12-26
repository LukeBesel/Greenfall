extends FunPart
## Six optional commissions once the home light is lit. Flight, other jobs
## and quitting cost no progress. Each handle writes its move immediately.
## No timer owns a piece of play, even while finding a free bench site.

const Rules := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const Words := preload("res://planet/planets/anvil/fun/favour_words.gd")
const Props := preload("res://planet/planets/anvil/fun/favour_props.gd")
const PAY := 6
const OBSTACLE := "anvil_favour"
const CALL_GAP := 360.0

var bench: Node3D
var handles: Array[Node3D] = []
var _piece: Node3D
var _visit: int = 0
var _probe: int = 0
var _quiet: float = 75.0  # leave the end of the film to WREN
var _settled: float = 0.0


## Objectives.done() waits for the last clean-up goal as well.
func after_story() -> bool:
	if int(GameState.stats.get("anvil_light_lit", 0)) < 1:
		return false
	var story := world.get("objectives") as Objectives
	return story != null and not story.chain.is_empty() and story.step >= story.chain.size()


static func record(i: int) -> Dictionary:
	var all: Dictionary = AnvilFun.state("favours")
	var key: String = str(i)
	if not all.get(key) is Dictionary:
		all[key] = {}
	return all[key]


func on_leave(_i: int) -> void:
	_visit += 1
	_probe = 0
	_settled = 0.0
	if bench != null:
		if fun.crew() != null:
			fun.crew().set_obstacles(OBSTACLE, [], false)
		var uses := world.get("interactables") as Interactables
		for h: Node3D in handles:
			uses.unregister(h)
	handles.clear()
	_piece = null
	bench = null


func tick(dt: float) -> void:
	if fun.site < 0 or fun.site != fun.purpose.site or not after_story() or Races.on_screen(world):
		return
	_quiet -= dt
	_settled += dt
	var i: int = fun.site
	if i in Rules.SITES and fun.awake(i) and standing(i) and bench == null:
		_find(i)
	if _quiet > 0.0 or _settled < 12.0 or not fun.may_talk() or Surprises.on(world) != "":
		return
	# Once per crew. A sleeping base has no request to make.
	for site: int in Rules.SITES:
		if not fun.awake(site):
			continue
		var job: Dictionary = record(site)
		if not job.get("called", false) and not job.get("begun", false):
			if fun.say(Words.call_out(site), true):
				job["called"] = true
				_quiet = CALL_GAP
			return
	_quiet = CALL_GAP


## Like the awards board, search between the hex centres as well. Try a
## half-circle a tick. Other surprises know to leave saved spots free.
func _find(i: int) -> void:
	var taken: Dictionary = AnvilFun.state("spots")
	var key: String = "%d/favour" % i
	if taken.get(key) is Array:
		var v: Array = taken[key]
		_build(i, Vector3(v[0], v[1], v[2]))
		return
	# A running search took its list of occupied spots before yielding.
	# Let it reserve its result before trying any fresh spot here.
	if fun._finding:
		return
	var land: SphereField = fun.field()
	var pad: Vector3 = fun.pad(i)
	var up: Vector3 = pad.normalized()
	var axis: Vector3 = SphereGrid.frame(up).z
	var reach: TargetReach = TargetReach.for_world(world, true)
	var used: Array[Vector3] = fun._taken(i)
	var landmark: Dictionary = fun.landmark(i)
	if not landmark.has("pos"):
		return
	used.append(landmark["pos"])
	# An evening can be due much later. Keep its proposed places free,
	# as well as a place it already chose and saved in hub coordinates.
	var hub: Transform3D = fun.purpose.sm.sites[i]["transform"]
	for place: Array in TownEvenings.town(i, "anvil").get("at", []):
		used.append(hub * Vector3(place[0], 0, place[1]))
	var party: Variant = TownEvenings.peek(i).get("spot")
	if party is Array and party.size() >= 3:
		used.append(hub * Vector3(party[0], party[1], party[2]))
	var posts := world.get("outposts") as Outposts
	var skip: Dictionary = {}
	if posts != null and posts.hub_index == i:
		for spot: Dictionary in posts.spots:
			skip[int(spot["hex"])] = true
	for _attempt: int in 12:
		var m: float = 24.0 + 4.0 * (floori(_probe / 24.0) % 16)
		var angle: float = TAU * (_probe % 24) / 24.0 + floori(_probe / 24.0) * 0.17
		_probe += 1
		var d: Vector3 = (pad + axis.rotated(up, angle) * m).normalized()
		var c: int = land.grid.cell_at(d)
		if c < 0 or skip.has(c) or land.is_water(c) or land.hex_hub[c] != 0 or fun.purpose.sm.cells.has_flag(c, SphereCells.F_HUB):
			continue
		var at: Vector3 = land.terrain.ground(d)
		if not _fits(at, pad, reach, used):
			continue
		# One full path search per poll, even in a dead end.
		if reach.reach(AnvilFun.stand(at, pad) * Vector3(0, 0, 1.7)) == "":
			taken[key] = [at.x, at.y, at.z, c]
			_build(i, at)
		return


func _fits(at: Vector3, pad: Vector3, reach: TargetReach, used: Array[Vector3]) -> bool:
	if AnvilFun.on_a_course(at, 4.5) or fun.lumi().global_position.distance_to(at) < 5.0:
		return false
	for other: Vector3 in used:
		if other.distance_to(at) < AnvilFun.GAP_M:
			return false
	if (world.get("interactables") as Interactables).crowds(at, 8.0):
		return false
	var frame: Transform3D = AnvilFun.stand(at, pad)
	for x: float in [-1.9, 0.0, 1.9]:
		for z: float in [0.0, 1.7, -1.7]:
			var p: Vector3 = frame * Vector3(x, 0, z)
			if not reach.is_free(p) or reach.buried(p, 0.0):
				return false
			var floor_at: Vector3 = fun.field().terrain.ground(p.normalized())
			if absf(floor_at.length() - at.length()) > (0.24 if z == 0.0 else 0.55):
				return false
	return true


func _build(i: int, at: Vector3) -> void:
	fun.make_room(at, 4.2)
	bench = keep(Props.bench(), AnvilFun.stand(at, fun.pad(i)))
	YardArt.solid(bench, Vector3(4.75, 1.4, 1.2), Vector3(0, 0.5, 0))
	var circles: Array = []
	for k: int in 3:
		var x: float = Props.SPACING * (k - 1)
		circles.append([(bench.global_transform * Vector3(x, 0, 0)).normalized(), 0.95])
		_handle(i, k, Vector3(x, 0.98, 0.68))
	_handle(i, -1, Vector3(0, 1.0, -0.7))  # read again from the back
	if fun.crew() != null:
		fun.crew().set_obstacles(OBSTACLE, circles, false)
	_show_work(i)


func _handle(i: int, k: int, pos: Vector3) -> void:
	var h := Marker3D.new()
	h.position = pos
	bench.add_child(h)
	handles.append(h)
	on_use(h, 1.95, _prompt.bind(i, k), _use.bind(i, k, _visit), _enabled.bind(i, _visit))


func _show_work(i: int) -> void:
	if _piece != null:
		_piece.hide()
		_piece.queue_free()
	var job: Dictionary = record(i)
	_piece = Props.work(i, Rules.read(i, job), bool(job.get("done", false)))
	bench.add_child(_piece)


func _enabled(i: int, visit: int) -> bool:
	return visit == _visit and bench != null and fun.site == i and fun.purpose.site == i \
			and fun.awake(i) and standing(i) and after_story() and not record(i).get("done", false) \
			and fun.free_to_play() and not Races.on_screen(world) \
			and Surprises.on(world) not in ["surprise", "party", "waking"]


func _prompt(i: int, k: int) -> String:
	var job: Dictionary = record(i)
	return Words.prompt(i, Rules.read(i, job), k, bool(job.get("begun", false)))


func _use(i: int, k: int, visit: int) -> void:
	if not _enabled(i, visit):
		return
	var job: Dictionary = record(i)
	if k < 0 or not job.get("begun", false):
		job["begun"] = true
		fun.say(Words.note(i))
		return
	var before: Array = Rules.read(i, job)
	var after: Array = Rules.advance(i, before, k)
	if before == after:
		fun.say(Words.note(i))
		return
	job["work"] = after
	var done: bool = Rules.solved(i, after)
	job["done"] = done
	_show_work(i)
	if done:
		# Set the latch before crediting the player or emitting a message.
		GameState.add_currency("parts", BigNum.from_float(float(PAY)))
		Audio.play("chime", 1.0, -5.0)
		fun.say(Words.thanks(i) + "  " + L10nFmt.reward("parts", PAY))
	else:
		Audio.play("an_train_lever", 0.92 + 0.08 * k, -8.0)
