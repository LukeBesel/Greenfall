extends "res://planet/planets/tidewell/island_jobs.gd"
## The work only one of Rime's bases has: a "job" step of its chain (data/planets/rime/planet.json
## hubs[].chain). Each job is a small game of its own in jobs/<step id>.gd (rime_job.gd says what it can
## use). This node makes the one of the base Lumi is at, tells it where its spots are, and passes the
## card's, Juno's and the test player's questions on to it.
## Dev: --rime-jobs[=DIR] plays them all in the real game (jobs_walk.gd); jobs_stage.tscn takes pictures.

const DIR := "res://planet/planets/rime/jobs/"

var game: Node3D


func _init() -> void:
	name = "RimeJobs"
	planet = "rime"


func _leave() -> void:
	if is_instance_valid(game):  # out of the tree while its base's step is still here: it may tidy up by it
		if game.get_parent() != null:
			game.get_parent().remove_child(game)
		game.queue_free()
	game = null
	super()


func _arrive() -> void:
	if is_instance_valid(game):
		return
	_laying_out = true
	var site: int = _site
	game = (load(DIR + str(_step["id"]) + ".gd") as GDScript).new()
	game.name = "Job_" + str(_step["id"])
	add_child(game)
	game.call("setup", self, get_parent(), _step)
	var mine: Node3D = game
	if not _state().get("spots") is Array:
		var found: Array = await mine.call("plan")
		if not is_instance_valid(mine) or _purpose == null or _purpose.site != site:
			_laying_out = false
			return  # flown on before it was done: laid out on the next visit
		_state()["spots"] = found
		print("[rime-jobs] %s: %d spots for %d" % [_step["id"], found.size(), int(_step["count"])])
	await mine.call("lay_out")
	_laying_out = false


func focus() -> Dictionary:
	if _purpose == null or _step.is_empty() or _laying_out or not is_instance_valid(game) or _site != _purpose.site:
		return {}
	return game.call("focus")


func use_focus() -> void:
	if is_instance_valid(game) and not _laying_out:
		game.call("use_focus")


## One more of the step's `count` is finished (k: which one, any whole number not counted yet).
func count_done(k: int) -> void:
	if _is_done(k):
		return
	var job: Dictionary = _state()
	if not job.get("done") is Array:
		job["done"] = []
	(job["done"] as Array).append(k)
	var count: Vector2i = HubPlan.job_count(_site, _step)
	if count.x == count.y:
		EventBus.toast.emit(tr(str(_step["done"])), "story")


## The free hexes of this base between near and far metres from the pad (rime_job.gd find_pitch).
func _candidates_all(near: float, far: float) -> Array[int]:
	var field: SphereField = get_parent().get("field") as SphereField
	var at_pad: Vector3 = _purpose.sm.pad_xf(_site).origin
	var out: Array[int] = []
	for c: int in _candidates(field, at_pad, {}, false):
		var away: float = field.hex_center(c).distance_to(at_pad)
		if away >= near and away <= far:
			out.append(c)
	return out


## Not above the shared 25 to 90 m when a step says nothing else.
func _candidates(field: SphereField, at_pad: Vector3, taken: Dictionary, shore: bool) -> Array[int]:
	var posts: Outposts = get_parent().get("outposts") as Outposts
	if posts != null and posts.hub_index == _site:
		for s: Dictionary in posts.spots:
			taken[int(s["hex"])] = true
	return super(field, at_pad, taken, shore)
