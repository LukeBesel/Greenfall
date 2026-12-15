class_name ExtrasDirector
extends Node
## [extras] Sets up each district's radio, nursery, photo album and Keepsakes panel.
## Dev hooks
##   --extras=treasures|radio|album|nursery   open that tab after --extras-at=S seconds
##   --album-snap=before+m50+thriving+base5   take those album pictures now (after --album-at=S s)
##   --album-adopt          list album pictures already on disk for this slot (staged shots with --save-dir)
##   --nursery-sample=N     N retired caretakers in the nursery;  --radio-all unlocks every song
##   --radio-play=ID        play a song
##   --extras-cam=x,z,yaw,dist,pitch   fixed camera (shots); --extras-nohud hides the HUD

var world: Node
var radio: Radio
var nursery: Nursery
var album: PhotoAlbum
var panel: ExtrasPanel
var _wall_jobs: Array = []  # dev: [msec, Callable] run by the wall clock (slow software renders)


static func attach(slice: Node) -> ExtrasDirector:
	var d := ExtrasDirector.new()
	d.name = "ExtrasDirector"
	d.world = slice
	slice.add_child(d)
	d._setup()
	return d


static func of(slice: Node) -> ExtrasDirector:
	return slice.get_node_or_null("ExtrasDirector") as ExtrasDirector if slice else null


func _process(_delta: float) -> void:
	for i: int in range(_wall_jobs.size() - 1, -1, -1):
		if Time.get_ticks_msec() >= int(_wall_jobs[i][0]):
			var cb: Callable = _wall_jobs[i][1]
			_wall_jobs.remove_at(i)
			cb.call()


func _setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("persist")
	BuildBudget.busy += 1  # [v5load]
	radio = Radio.new()
	world.add_child(radio)
	radio.setup(world)
	await _slice("extras:radio")
	nursery = Nursery.new()
	world.add_child(nursery)
	if DevHooks.has("nursery-sample"):
		_sample_nursery(int(DevHooks.get_f("nursery-sample", 4.0)))
	await nursery.setup(world)
	await _slice("extras:nursery")
	album = PhotoAlbum.new()
	add_child(album)
	album.setup(world)
	await _slice("extras:album")
	if DevHooks.has("album-adopt"):  # shots: pick up pictures a previous --save-dir run left on disk
		album.dev_adopt()
	panel = ExtrasPanel.new()
	panel.name = "ExtrasPanel"
	panel.world = world
	world.add_child(panel)
	BuildBudget.busy -= 1  # [v5load]
	if DevHooks.has("radio-all"):
		for s: Dictionary in Radio.songs():
			if s.has("cond") and not (str(s["id"]) in (Radio.st()["unlocked"] as Array)):
				(Radio.st()["unlocked"] as Array).append(str(s["id"]))
	if DevHooks.has("radio-play"):
		Radio.play(DevHooks.get_s("radio-play", "verdance_sweep"))
	if DevHooks.has("album-snap"):
		_wall_jobs.append([Time.get_ticks_msec() + int(DevHooks.get_f("album-at", 8.0) * 1000.0), func() -> void:
			album.dev_snap(Array(DevHooks.get_s("album-snap", "before").split("+", false)))])
	if DevHooks.has("extras"):
		_wall_jobs.append([Time.get_ticks_msec() + int(DevHooks.get_f("extras-at", 1.0) * 1000.0), func() -> void:
			ExtrasPanel.open_for(world, DevHooks.get_s("extras", "radio"))])
	if DevHooks.has("extras-cam"):
		_cam.call_deferred()
	if DevHooks.has("extras-nohud") and world.get("hud") != null:
		_dev_hide_hud.call_deferred()


## Deferred from _setup (--extras-nohud) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_hide_hud() -> void:
	world.hud.visible = false


## [v5load] On the globe the loader's build waits for this setup (BuildBudget.idle), so it may hand
## frames back between its steps. The flat game and budget-less runs stay synchronous.
func _slice(at: String) -> void:
	if world.get("orbit") != null:
		await BuildBudget.check(at)


## Dev / shots: a few retired caretakers with varied types, tiers and traits.
func _sample_nursery(n: int) -> void:
	var types: Array[String] = ["scoopie", "haulbug", "drip", "seedling", "scoopie", "skimmer"]
	var names: Array[String] = ["Bobbin-07", "Tansy-21", "Pip-88", "Marlo-14", "Juniper-02", "Cog-55"]
	var tl: Array = RobotBuilder.traits()
	Nursery.list().clear()
	for i: int in mini(n, types.size()):
		Nursery.list().append({"name": names[i], "type": types[i] if types[i] != "skimmer" else "scoopie", "tier": i % 3,
			"trait": str(tl[i % tl.size()]["id"]) if not tl.is_empty() else "", "build": {}, "unix": 0.0, "from": 0})


func _cam() -> void:
	var v: PackedStringArray = DevHooks.get_s("extras-cam", "0,14,3.14,9,-0.5").split(",")
	var anchor := Node3D.new()
	world.add_child(anchor)
	anchor.global_position = Vector3(float(v[0]), 0.8, float(v[1]))
	world.cam.target = anchor
	world.cam.yaw = float(v[2]) if v.size() > 2 else 0.0
	world.cam.distance = float(v[3]) if v.size() > 3 else 9.0
	world.cam.pitch = float(v[4]) if v.size() > 4 else -0.5
	world.cam.snap()
