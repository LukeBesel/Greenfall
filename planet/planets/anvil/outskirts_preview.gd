class_name AnvilOutskirtsPreview
extends Node3D
## [anvil-outskirts] Light preview of the foundry land between Anvil's bases (AnvilOutskirts) on
## flat ground, without the game world: the same sky, suns and ground as site_preview.gd.
##   godot --path . res://planet/planets/anvil/outskirts_preview.tscn -- --outskirts=MODE,R[,seed[,dist]]
##     --planet-view=x,y,z,lx,ly,lz[,fov] --time=0.4 [--quality=1 --shot=... --shot-delay=S --quit-after=S]
##   MODE  board   every piece on a grid (GRID metres apart); a 4th value a or b shows half of
##                 them closer: --outskirts=board,1,1,a
##         strip   two hub bases `dist` m apart (default 420) with the plan's pieces between them
##         <id>    one piece at the origin
##   R     restoration 0..1 (0 derelict, 0.5 mended, 1 restored)
##   --outskirts-far     draw the far (light) versions
##   --outskirts-stats   print triangles and draws for every piece, look and distance, and quit
##   --outskirts-tour=DIR [--outskirts-only=prefix]   save every board, strip and close look as PNGs
## Properties named like the slice's (_env, _sun, sky_director) so AnvilEnv's sky code works here.

const GRID := Vector2(33.0, 26.0)
const COLS: int = 4
const STRIP_BASE_R: float = 58.0

var _env: Environment
var _sun: DirectionalLight3D
var sky_director: SkyDirector
var _kit: AnvilEnv
var _r: float = 0.0
var _land: Node3D
var _cam: Camera3D


func _ready() -> void:
	if DevHooks.has("outskirts-stats"):
		print_stats()
		get_tree().quit()
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PhysicalSkyMaterial.new()
	sm.rayleigh_coefficient = 2.4
	sm.mie_eccentricity = 0.82
	sm.turbidity = 6.0
	sm.sun_disk_scale = 1.2
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 220.0
	_sun.light_angular_distance = 0.6
	add_child(_sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(_sun)
	sky_director = SkyDirector.new()
	add_child(sky_director)
	sky_director.setup(env, _sun)
	sky_director.time_of_day = DevHooks.get_f("time", 0.4)
	sky_director.frozen = true
	_kit = AnvilEnv.kit()
	_kit.world = self
	add_child(_kit)
	_kit._sky()
	var back := MeshInstance3D.new()
	back.name = "Backdrop"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	back.mesh = pm
	back.position.y = -0.02
	back.material_override = _kit.terrain_mat
	add_child(back)
	_cam = Camera3D.new()
	_cam.far = 2600.0
	add_child(_cam)
	_cam.current = true
	if DevHooks.has("outskirts-tour"):
		_tour(DevHooks.get_s("outskirts-tour", "/tmp"))
		return
	show_land(DevHooks.get_s("outskirts", "board,0").split(","), DevHooks.get_s("planet-view", ""))


## Builds one view: a = [mode, restoration, seed, extra], view = "x,y,z,lx,ly,lz[,fov]" ("" = the mode's own).
func show_land(a: PackedStringArray, view: String = "") -> void:
	if _land:
		_land.free()
	_land = Node3D.new()
	_land.name = "Land"
	add_child(_land)
	var land: Node3D = _land
	_r = clampf(float(a[1]) if a.size() > 1 else 0.0, 0.0, 1.0)
	var seed_v: int = int(a[2]) if a.size() > 2 else 1
	_kit.terrain_mat.set_shader_parameter("restore", _r * 0.88)
	var opts: Dictionary = {"far": DevHooks.has("outskirts-far")}
	var own: String = "0,26,48,0,2,0,55"
	match a[0]:
		"board":
			# All pieces, or half of them closer up (part a: the first eight, b: the rest).
			var part: String = a[3] if a.size() > 3 else ""
			var ids: Array[String] = AnvilOutskirts.PIECES.duplicate()
			if part == "a":
				ids = ids.slice(0, 8)
			elif part == "b":
				ids = ids.slice(8)
			var rows: int = ceili(ids.size() / float(COLS))
			for i: int in ids.size():
				var n: Node3D = AnvilOutskirts.build(land, ids[i], seed_v + AnvilOutskirts.PIECES.find(ids[i]), _r, opts)
				n.position = Vector3((i % COLS - (COLS - 1) * 0.5) * GRID.x, 0, (i / COLS - (rows - 1) * 0.5) * GRID.y)
			own = "0,96,120,0,0,6,44" if part == "" else "0,60,96,0,0,2,40"
		"strip":
			var dist: float = float(a[3]) if a.size() > 3 else 420.0
			var pa := Vector3(-dist * 0.5, 0, 0)
			var pb := Vector3(dist * 0.5, 0, 0)
			var stage: int = 1 + roundi(_r * 4.0)
			var ends: Array = [[pa, "rail_depot"], [pb, "furnace_row"]]
			for k: int in ends.size():
				var hub := Node3D.new()
				hub.position = ends[k][0]
				land.add_child(hub)
				AnvilSites.build(hub, ends[k][1], stage, _r, {"hub_index": k + seed_v})
			var plan: Array[Dictionary] = AnvilOutskirts.plan(dist, seed_v, STRIP_BASE_R, STRIP_BASE_R)
			var tris: int = 0
			for e: Dictionary in plan:
				var n2: Node3D = AnvilOutskirts.build(land, e["piece"], e["seed"], _r, opts)
				n2.transform = AnvilOutskirts.place(pa, pb, e)
				tris += int(AnvilOutskirts.cost(e["piece"], e["seed"], _r, opts["far"])["tris"])
			print("[anvil-outskirts] strip %.0f m seed %d: %d pieces, %d triangles" % [dist, seed_v, plan.size(), tris])
			own = "0,120,%.0f,0,0,8,46" % (dist * 0.62)
		_:
			AnvilOutskirts.build(land, a[0], seed_v, _r, opts)
	var v: PackedStringArray = (view if view != "" else own).split(",")
	_cam.fov = float(v[6]) if v.size() > 6 else 55.0
	_cam.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
	_cam.look_at(Vector3(float(v[3]), float(v[4]), float(v[5])))
	print("[anvil-outskirts] preview %s restoration %.2f" % [a[0], _r])


## --outskirts-tour=DIR: every picture in one run (the render queue is the slow part): the two
## boards in halves, the strip both ways, and close looks, saved as PNGs in DIR; then quits.
func _tour(dir: String) -> void:
	var shots: Array = [
		["board0a", "board,0,1,a", ""], ["board0b", "board,0,1,b", ""],
		["board1a", "board,1,1,a", ""], ["board1b", "board,1,1,b", ""],
		["boardmid_a", "board,0.5,1,a", ""], ["boardmid_b", "board,0.5,1,b", ""],
		["close0a", "board,0,1,a", "-20,9,12,-34,1,-13,42"], ["close1a", "board,1,1,a", "-20,9,12,-34,1,-13,42"],
		["close0b", "board,0,1,a", "22,10,36,34,2,13,42"], ["close1b", "board,1,1,a", "22,10,36,34,2,13,42"],
		["close0c", "board,0,1,b", "-34,10,10,-50,2,-13,42"], ["close1c", "board,1,1,b", "-34,10,10,-50,2,-13,42"],
		["close0d", "board,0,1,b", "30,10,12,18,2,-13,42"], ["close1d", "board,1,1,b", "30,10,12,18,2,-13,42"],
		["close0e", "board,0,1,b", "-30,10,38,-34,2,13,42"], ["close1e", "board,1,1,b", "-30,10,38,-34,2,13,42"],
		["strip0", "strip,0,3,360", ""], ["strip1", "strip,1,3,360", ""],
		["walk0", "strip,0,3,360", "-118,16,6,20,0,-6,50"], ["walk1", "strip,1,3,360", "-118,16,6,20,0,-6,50"],
		["way0", "strip,0,3,360", "-170,52,44,-30,0,-4,50"], ["way1", "strip,1,3,360", "-170,52,44,-30,0,-4,50"],
	]
	# Every piece on its own, derelict and restored, framed by its footprint.
	for r: int in 2:
		for id: String in AnvilOutskirts.PIECES:
			var fp: Vector2 = AnvilOutskirts.footprint(id)
			var tall: float = float({"pylon_row": 14.0, "chimney_stump": 9.5, "cottage_row": 10.5, "signal_box": 8.5, "pump_shed": 6.5, "slag_heap": 6.0,
				"viaduct": 12.0, "gasholder": 19.0, "tall_stack": 34.0, "headframe": 21.0, "ore_bunker": 16.0, "ropeway": 16.0, "steam_shovel": 9.0, "basalt_crag": 10.0}.get(id, 3.0))
			var span: float = maxf(maxf(fp.x, fp.y * 1.5), maxf(tall * 2.3, 9.0))
			shots.append(["piece%d_%s" % [r, id], "%s,%d,%d" % [id, r, 1 + AnvilOutskirts.PIECES.find(id)],
				"%.1f,%.1f,%.1f,0,%.1f,0,40" % [-0.3 * span, 0.16 * span + 1.5, 0.9 * span + 3.0, tall * 0.42]])
	DirAccess.make_dir_recursive_absolute(dir)
	var only: String = DevHooks.get_s("outskirts-only", "")
	for sh: Array in shots:
		if only != "" and not str(sh[0]).begins_with(only):
			continue
		show_land(str(sh[1]).split(","), sh[2])
		var until: int = Time.get_ticks_msec() + 4000
		var frames: int = 0
		while frames < 10 or Time.get_ticks_msec() < until:
			await get_tree().process_frame
			frames += 1
		await RenderingServer.frame_post_draw
		var err: Error = get_viewport().get_texture().get_image().save_png(dir.path_join(str(sh[0]) + ".png"))
		print("[anvil-outskirts] shot %s -> %s" % [sh[0], error_string(err)])
	get_tree().quit()


func _process(_delta: float) -> void:
	if sky_director == null:
		return
	# After SkyDirector (tree order): Anvil's grade for this restoration, its suns and night floor.
	sky_director.grade = _kit.sky_grade(_r)
	sky_director.grade_amt = 1.0
	sky_director.clear_bonus = 0.85 * _r
	_kit._update_suns()
	var daylight := smoothstep(-0.05, 0.2, _sun.global_basis.z.y)
	_env.ambient_light_sky_contribution = lerpf(1.0, 0.72, daylight)
	_env.ambient_light_color = Color(0.63, 0.54, 0.48).lerp(Color(0.52, 0.59, 0.68), _r)
	var sk: Dictionary = _kit.entry.get("sky", {})
	(_env.sky.sky_material as PhysicalSkyMaterial).rayleigh_coefficient = lerpf(float(sk.get("rayleigh_coef", 1.4)), float((_kit.entry.get("restored", {}) as Dictionary).get("rayleigh_coef", 2.6)), smoothstep(0.1, 0.95, _r))


## Triangles (near / far) and draws per piece for the three looks, worst variant.
static func print_stats() -> void:
	print("[anvil-outskirts] piece: derelict | mended | restored as near tris / far tris / draws / boxes")
	for p: String in AnvilOutskirts.PIECES:
		var cols: PackedStringArray = []
		for r: float in [0.0, 0.5, 1.0]:
			var worst: Dictionary = {"tris": 0, "far": 0, "surfaces": 0, "boxes": 0}
			for v: int in AnvilOutskirts.VARIANTS:
				var n: Dictionary = AnvilOutskirts.cost(p, v, r, false)
				var f: Dictionary = AnvilOutskirts.cost(p, v, r, true)
				worst["tris"] = maxi(worst["tris"], n["tris"])
				worst["far"] = maxi(worst["far"], f["tris"])
				worst["surfaces"] = maxi(worst["surfaces"], n["surfaces"])
				worst["boxes"] = maxi(worst["boxes"], n["boxes"])
			cols.append("%5d /%5d /%2d /%d" % [worst["tris"], worst["far"], worst["surfaces"], worst["boxes"]])
		print("[anvil-outskirts] %-15s %s" % [p, " | ".join(cols)])
