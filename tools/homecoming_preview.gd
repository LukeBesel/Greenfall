extends Node3D
## Dev: plays the true ending (story/homecoming.gd) on a stand-in world, without building the globe, so it
## renders in a few minutes. Nothing is saved: the profile lives in memory (--fresh).
##   /workspace/wt/render.sh --small 900 --fixed-fps 10 res://tools/homecoming_preview.tscn -- --fresh --quality=1 \
##       --hc-frames=/abs/DIR [--hc-every=20] [--hc-from=S --hc-to=S] [--hc-part=worlds] [--hc-treasures=all|none|a,b] [--hc-relics=4] [--hc-no-juno] [--hc-awake]
## --hc-every: every Nth drawn frame is kept, named by film time in tenths. Outside --hc-from..to nothing is
## kept and the film runs as fast as it can. --hc-part=climb,worlds,dock,vault,shelf,window plays that part alone.

class World extends Node3D:
	var hud: Node
	var patch: Node3D
	var wren: Node
	var music: Node


var _dir: String
var _every: int
var _from: float
var _to: float
var _n: int = 0
var _t: float = 0.0
var _film: Homecoming
var _on: bool = false


func _ready() -> void:
	SaveManager.enabled = false
	_dir = DevHooks.get_s("hc-frames", "")
	_every = maxi(1, int(DevHooks.get_f("hc-every", 20.0)))
	_from = DevHooks.get_f("hc-from", 0.0)
	_to = DevHooks.get_f("hc-to", 1e9)
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
	CradleMode.profile = CradleMode.default_profile()
	_give_save()
	var w := World.new()
	w.name = "World"
	w.hud = CanvasLayer.new()  # hidden by the film: the captions drop into the letterbox, as in the game
	w.add_child(w.hud)
	add_child(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	if DevHooks.has("hc-stills"):
		_stills(w)
		return
	var subs := Subtitles.new()
	subs.world = w
	w.add_child(subs)
	await get_tree().process_frame
	_film = Homecoming.new()
	_film.world = w
	if DevHooks.has("hc-part"):
		_film.set("only_part", DevHooks.get_s("hc-part", ""))
	w.add_child(_film)
	_film.play()
	_on = true


## --hc-stills=0.4,5: every world of the way home at these seconds of its picture, one file each.
func _stills(w: Node) -> void:
	var st := SpaceStage.new()
	st.only = "planet"
	var layer := CanvasLayer.new()
	w.add_child(layer)
	layer.add_child(st)
	var worlds := HomecomingWorlds.on(st)
	await worlds.raise()
	var ship: RocketModel = RocketModel.new()
	worlds.add_child(ship)
	ship.build(7)
	ship.set_legs(0.0)
	worlds.ship = ship
	st.show_set(HomecomingWorlds.SET)
	if DevHooks.has("hc-tries"):
		await _tries(worlds)
		get_tree().quit()
		return
	var only: String = DevHooks.get_s("hc-only", "")
	for i: int in HomecomingWorlds.list().size():
		var id: String = str(HomecomingWorlds.list()[i]["id"])
		if only != "" and not id in only.split(","):
			continue
		for s: String in DevHooks.get_s("hc-stills", "0.4,5").split(","):
			worlds.pose(i, float(s), float(HomecomingWorlds.cfg()["world_s"]))
			for k: int in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [_dir, id, int(float(s) * 10.0)], 0.92)
	get_tree().quit()


## --hc-tries=FILE.json: [{"id", "name", "t", and anything of data/homecoming.json to try}], one picture each.
func _tries(worlds: HomecomingWorlds) -> void:
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DevHooks.get_s("hc-tries", ""))):
		for i: int in HomecomingWorlds.list().size():
			var w: Dictionary = HomecomingWorlds.list()[i]
			if str(w["id"]) != str(d["id"]):
				continue
			w.merge(d, true)
			var g: PlanetGlobe = worlds.globes[i]
			g.rotation_degrees = HomecomingWorlds.v3(w["turn"])
			var sun: Vector3 = HomecomingWorlds.v3(w["sun"]).normalized()
			g.set_sun_dirs(sun, sun.rotated(Vector3.UP, 0.24))
			var light: Dictionary = PlanetGlobe.sun_light(str(w["id"]))
			g.set_sun_colors(light["a"] * float(w["bright"]), light["b"] * float(w["bright"]))
			worlds.pose(i, float(d.get("t", 5.0)), float(HomecomingWorlds.cfg()["world_s"]))
			for k: int in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_dir, d["name"]], 0.9)


## A save that has earned the ending.
func _give_save() -> void:
	GameState.new_game()
	var s: Dictionary = Homeward.state()
	s["drive"] = 7
	for k: int in Homeward.planets().size():
		var pid: String = str(Homeward.planet_def(k)["id"])
		s["pct"][pid] = 1.0 if not DevHooks.has("hc-awake") or k == 0 else 0.6
		var rid: String = str(Homeward.planet_def(k).get("relic", ""))
		if rid != "" and Homeward.relics().size() < int(DevHooks.get_f("hc-relics", 4.0)):
			Homeward.relics().append(rid)
	Glim.set_found(not DevHooks.has("hc-no-juno"))
	var want: String = DevHooks.get_s("hc-treasures", "all")
	var got: Array = []
	for pid: String in Treasures.planets():
		for d: Dictionary in Treasures.list(pid):
			if want == "all" or str(d["id"]) in want.split(","):
				got.append(str(d["id"]))
	GameState.flags["treasures"] = got


func _process(delta: float) -> void:
	_t += delta
	_n += 1
	if DevHooks.has("hc-log") and _n % 20 == 0:
		print("[hc] %.1f s of film, %.0f s real" % [_t, Time.get_ticks_msec() / 1000.0])
	if _dir != "" and not DevHooks.has("hc-stills") and _n % _every == 0 and _t >= _from and _t <= _to:
		get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [_dir, int(round(_t * 10.0))], 0.92)
	if _film != null and is_instance_valid(_film) and _film._c != null and _film._c.stage != null and _film._c._stage_layer.visible:
		# Only the frames that are kept get drawn (and the one before them).
		_film._c.stage.set_live((_n + 1) % _every <= 1 and _t >= _from - 0.3 or _every < 3)
	var roll: bool = false
	if _on:
		for n: Node in get_node("World").get_children():
			roll = roll or n is CreditsRoll
	if _t > _to + 0.5 or roll or (_on and not is_instance_valid(_film)):
		print("[hc] over at %.1f s" % _t)
		get_tree().quit()
