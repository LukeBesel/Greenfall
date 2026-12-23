extends "res://planet/planets/tidewell/site_preview.gd"
## [planet-tidewell] All twelve Tidewell bases from one load, for before / after boards:
##   godot --path . res://planet/planets/tidewell/site_board.tscn -- --board=/abs/prefix
##     [--board-stages=0,1] [--board-hubs=0,6] [--board-plain (the prefab alone, no hub: the
##     look before hubs[].variant was read)] [--board-cam=dist,pitch,yaw,fov] [--board-frames=N]
## Saves <prefix>_<site>_<base id>_s<stage>.png for every base in data/planets.json and quits.
## (The sky and suns are site_preview's; --site, --site-cam and --site-lumi are not read here.)


## Framing per variant or prefab: [distance, target x, target z].
const VIEWS: Dictionary = {"hub_stilts": [64.0, 4.0, 0.0], "home": [64.0, 6.0, 0.0], "hill": [66.0, 8.0, 0.0], "quay": [68.0, -12.0, 0.0], "ferry": [66.0, -12.0, 5.0],
	"pier": [68.0, -9.0, 2.0], "wreck": [68.0, -4.0, 0.0], "dredge_rig": [78.0, 0.0, 0.0], "far": [84.0, 0.0, 4.0], "kelp": [66.0, 0.0, 0.0], "rocks": [64.0, 0.0, 0.0]}


func _ready() -> void:
	DevHooks.args["site"] = "buoy_field"  # the cheapest prefab stands in while the sky is set up
	super._ready()
	site.queue_free()
	site = null
	# Clear air for a catalogue picture, and sand where the planet's own ground would be: the
	# stilt yards leave their yard to it (TideSiteLooks.sea_mesh cuts the sea away there).
	for we: Node in find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.fog_enabled = false
		(we as WorldEnvironment).environment.volumetric_fog_enabled = false
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	var gm: StandardMaterial3D = AssetLib.pbr_material("sand_01", 0.25, Color(0.93, 0.87, 0.72), true)
	gm.metallic = 0.0
	ground.material_override = gm
	ground.name = "PlanetGroundStandIn"
	add_child(ground)
	_run.call_deferred()


func _run() -> void:
	var prefix: String = DevHooks.get_s("board", "user://board")
	var stages: PackedStringArray = DevHooks.get_s("board-stages", "0,1").split(",")
	var only: PackedStringArray = DevHooks.get_s("board-hubs", "").split(",", false)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var c: PackedStringArray = DevHooks.get_s("board-cam", "70,31,28,50").split(",")
	var pitch: float = deg_to_rad(float(c[1]))
	var yaw: float = deg_to_rad(float(c[2]))
	cam.fov = float(c[3])
	var hubs: Array = TidewellEnv.entry().get("hubs", [])
	for i: int in hubs.size():
		if not only.is_empty() and not only.has(str(i)):
			continue
		var hub: Dictionary = hubs[i]
		var id: String = str(hub.get("prefab", "hub_raft"))
		var opts: Dictionary = {"water_radius": 420.0}
		if not DevHooks.has("board-plain"):
			opts["hub"] = hub
			opts["seed"] = hash(id) % 100000 + i * 7919  # SiteBuilders.site_opts
		for st: String in stages:
			site = TideSite.place(id, self, int(st), 0.0 if int(st) == 0 else 1.0, opts)
			var view: Array = VIEWS.get(str(hub.get("variant", "")), VIEWS.get(id, [70.0, 0.0, 0.0]))
			var target := Vector3(float(view[1]), 2, float(view[2]))
			var dist: float = float(view[0]) if not DevHooks.has("board-cam") else float(c[0])
			cam.position = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
			cam.look_at(target, Vector3.UP)
			for k: int in int(DevHooks.get_f("board-frames", 4.0)):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s_%02d_%s_%s_s%s.png" % [prefix, i, id, str(hub.get("id", "")), st]
			get_viewport().get_texture().get_image().save_png(path)
			print("[site-board] %s" % path)
			site.free()
			site = null
	get_tree().quit()
