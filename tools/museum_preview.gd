extends Node3D
## The Museum's hall on a plain yard, without loading a planet:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     res://tools/museum_preview.tscn -- --out=screenshots/museum/a [--shots=front,aisle] [--fill=all|some|none] [--night] [--far]
## --quality=0 shows the Low meshes, --far the Far ones up close. Writes <out>_<shot>.png and prints what the hall costs to build and draw. The save is not touched.

## Hall-local camera and target: the front edge is z 0 and the back wall is at -z.
const SHOTS: Dictionary = {
	"front": [Vector3(9.0, 4.2, 15.0), Vector3(0.0, 2.0, -3.0)],
	"door": [Vector3(0.0, 2.6, 7.5), Vector3(0.0, 1.6, -5.0)],
	"aisle": [Vector3(0.0, 2.9, 2.2), Vector3(0.0, 1.1, -7.0)],
	"left": [Vector3(-1.0, 2.2, -2.0), Vector3(-8.0, 1.4, -6.5)],
	"right": [Vector3(1.0, 2.2, -2.0), Vector3(8.0, 1.4, -6.5)],
	"row": [Vector3(4.0, 2.0, 1.0), Vector3(4.0, 0.9, -2.4)],
	"nell": [Vector3(-3.6, 1.9, -2.6), Vector3(-3.6, 0.9, -5.4)],
	"back": [Vector3(0.0, 2.4, -7.0), Vector3(0.0, 1.9, -13.0)],
	"play": [Vector3(0.0, 4.6, 1.5), Vector3(0.0, 0.8, -4.5)],
	"above": [Vector3(11.0, 12.0, 11.0), Vector3(0.0, 0.0, -6.0)],
	"rear": [Vector3(-13.0, 5.0, -24.0), Vector3(0.0, 2.0, -6.0)],
	"wall": [Vector3(15.0, 2.2, 3.0), Vector3(8.5, 1.8, -5.0)],
	"plinth": [Vector3(-2.5, 1.55, -0.5), Vector3(-1.75, 0.75, -2.15)],
	"up": [Vector3(0.0, 1.5, -0.6), Vector3(0.0, 4.2, -8.0)],
	"canopy": [Vector3(6.5, 1.7, 4.0), Vector3(2.0, 2.7, 0.0)],
	"yard": [Vector3(0.0, 9.5, 14.0), Vector3(0.0, 1.0, -3.0)],
}

var _shots: PackedStringArray
var _out: String
var _cam: Camera3D
var _hall: Museum


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/museum/preview")
	_shots = DevHooks.get_s("shots", ",".join(PackedStringArray(SHOTS.keys()))).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out.get_base_dir()))
	var night: bool = DevHooks.has("night")
	_light(night)
	GameState.flags = {"museum_built": true}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	_fill(DevHooks.get_s("fill", "some"))
	var t0: int = Time.get_ticks_usec()
	_hall = Museum.new()
	_hall.name = "Museum"
	add_child(_hall)
	_hall._build_hall(false)
	print("[museum] shell built in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	_hall.fill_all()
	print("[museum] finds set out in %.1f ms, the longest piece of it %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0, _hall.longest_job / 1000.0])
	_heavy()
	if DevHooks.has("far"):  # the far meshes, close enough to judge
		for n: Node in _hall.find_children("Shell", "MeshInstance3D", true, false):
			var far := n.get_child(0) as MeshInstance3D
			var show := MeshInstance3D.new()
			show.mesh = far.mesh
			n.add_sibling(show)
			(n as Node3D).visible = false
	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_cam.current = true
	_shoot()


func _light(night: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.05, 0.07, 0.14) if night else Color(0.42, 0.58, 0.82)
	sm.sky_horizon_color = Color(0.15, 0.16, 0.22) if night else Color(0.85, 0.8, 0.72)
	sm.ground_horizon_color = Color(0.6, 0.55, 0.48)
	sm.ground_bottom_color = Color(0.4, 0.35, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35 if night else 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_energy = 0.1 if night else 2.2
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	ground.material_override = AssetLib.pbr_material("concrete_floor_worn_001", 0.25, Color(0.6, 0.57, 0.52), true)
	add_child(ground)


## A collection in memory only: "none", "some" (about half of Verdance) or "all".
func _fill(how: String) -> void:
	if how == "none":
		return
	var all: bool = how == "all"
	var part := func(ids: Array) -> Array: return ids if all else ids.filter(func(id: Variant) -> bool: return ids.find(id) % 5 < 3)
	GameState.flags["egg_gnomes_parts"] = [0, 1, 2, 3, 4] if all else [0, 1, 3]
	GameState.flags["museum_eggs"] = part.call(Codex.egg_defs().map(func(e: Dictionary) -> String: return str(e["id"])))
	GameState.flags["trinkets"] = part.call(Collection.defs().map(func(d: Dictionary) -> String: return str(d["id"])))
	GameState.flags["shards_found"] = part.call((Economy.read_json("res://data/shards.json")["shards"] as Array).map(func(d: Dictionary) -> String: return str(d["id"])))
	GameState.flags["visions_found"] = part.call(VisionTvs.visions().map(func(d: Dictionary) -> String: return str(d["id"])))
	for id: Variant in part.call(Tunes.listed()):
		if not Tunes.is_found(str(id)):
			(Tunes.st()["found"] as Array).append(str(id))
	for id: String in (["lenses", "fare", "echo", "ferry_blue"] if all else ["lenses", "fare"]):
		Codex.unlock("relics:" + id)
	for planet: String in Treasures.planets():
		if all or planet == "verdance":
			for d: Dictionary in Treasures.list(planet).slice(0, 99 if all else 4):
				Treasures.keep(str(d["id"]))
	if all:
		for x: Dictionary in Museum.exhibits():
			if str(x["kind"]) == "relic":
				Homeward.relics().append(str(x["ref"]))


func _shoot() -> void:
	for s: String in _shots:
		if not SHOTS.has(s):
			continue
		_cam.look_at_from_position(SHOTS[s][0], SHOTS[s][1])
		var roof: Node3D = _hall._roof
		if roof:
			roof.visible = s in ["front", "door", "above", "rear", "wall", "up", "canopy", "yard"]
		for i: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, s])
		print("[museum] %s: %d draw calls, %d triangles" % [s,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


## The ten meshes with the most triangles.
func _heavy() -> void:
	var list: Array = []
	for n: Node in _hall.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (n as MeshInstance3D).mesh
		var tris: int = 0
		for s: int in (m.get_surface_count() if m else 0):
			var a: Array = m.surface_get_arrays(s)
			tris += int(((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3.0)
		list.append([tris, m.get_surface_count() if m else 0, str(_hall.get_path_to(n))])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in list.slice(0, 10):
		print("[museum] %6d triangles, %d surfaces: %s" % e)
