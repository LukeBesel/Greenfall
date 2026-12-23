class_name PixSplit
extends Node
## Dev (`--pix-split[=DIR]`, rendered): what a frame costs and whether it is pixels, triangles, draw
## calls or scripts. From a fixed camera (`--pix-view=yard|street|map`), vsync off, it switches one
## thing at a time: off, on, off, on, and prints the median frame of each state with the frame's
## triangles and draw calls, and the graphics chip's own time where the driver reports it.
##   --pix-scale=F      3D scale while measuring (default: what the game set). 2.0 draws four times
##                      the pixels: a cost that grows with it is paid per pixel.
##   --pix-fsr          with --pix-scale: sharpened up by FSR 1, as the game does below 100%
##   --pix-cases=a,b    only cases whose name holds one of these words
##   --pix-seg=S        seconds a state is held (default 0.9, the first 0.3 not counted)
##   --pix-pairs=N      how often each thing is switched off and on (default 2)
##   --pix-stall=MS     a frame longer than this is the computer's own doing (standby, a scan): it is left out
##                      with the 0.3 s after it, and the state is held that much longer, 8 s at most (default 400)
##   --pix-shots        with DIR: a picture of each case, as the game is (_a) and with the thing switched (_b), and
##                      how far the two are apart (compare with the case "nothing": smoke and clouds move)
## At the end it fits the "hide" cases: ms a 100k triangles and ms a 100 draw calls.

const SETTLE_S: float = 6.0
const HOLD_MAX_S: float = 8.0
const DEPTH_FIRST := "rendering/driver/depth_prepass/enable"

var so: SliceOrbit = null
var _seg: float = 0.9
var _stall_us: int = 400000
var _stalls: int = 0  # frames left out since the last case was printed
var _fit: Array[Array] = []  # [ms saved, triangles less, draws less]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


## Median frame (ms), median chip time (ms), triangles, draws over one held state.
func _hold() -> Array[float]:
	var tree: SceneTree = get_tree()
	var vp: RID = get_viewport().get_viewport_rid()
	var times := PackedFloat32Array()
	var chip := PackedFloat32Array()
	var t0: int = Time.get_ticks_usec()
	var give_up: int = t0 + int(maxf(HOLD_MAX_S, _seg) * 1e6)
	var last: int = t0
	var got: int = 0  # us of frames that count
	while got < int((_seg - 0.3) * 1e6) and last < give_up:
		await tree.process_frame
		var now: int = Time.get_ticks_usec()
		if now - last > _stall_us:
			_stalls += 1
			t0 = now
		elif now - t0 > 300000:
			got += now - last
			times.append((now - last) / 1000.0)
			chip.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		last = now
	times.sort()
	chip.sort()
	var rs := RenderingServer
	return [times[times.size() / 2] if not times.is_empty() else 0.0, chip[chip.size() / 2] if not chip.is_empty() else 0.0,
		float(rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)), float(rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))]


func _shot(label: String, which: String) -> Image:
	var dir: String = DevHooks.get_s("pix-split", "1")
	if dir == "1" or not DevHooks.has("pix-shots"):
		return null
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("%s_%s.png" % [label.left(30).validate_filename().replace(" ", "_").replace("/", "_"), which]))
	return img


static func _mid(list: Array) -> float:
	var v: Array = list.duplicate()
	v.sort()
	return (float(v[(v.size() - 1) / 2]) + float(v[v.size() / 2])) * 0.5


## Off, on, off, on: both orders, and a drift of the machine shows as the pairs disagreeing.
func _case(label: String, kind: String, apply: Callable, hide: bool = false) -> void:
	var only: String = DevHooks.get_s("pix-cases", "")
	if only != "":
		var hit: bool = false
		for word: String in only.split(","):
			hit = hit or label.to_lower().contains(word.to_lower())
		if not hit:
			return
	var off: Array[Array] = [[], []]  # frame, chip: as the game is
	var on: Array[Array] = [[], []]   # the same with the thing switched
	var saves: Array[Array] = [[], []]
	var a: Array[float] = []
	var b: Array[float] = []
	var pic: Image = null
	_stalls = 0
	for i: int in maxi(1, int(DevHooks.get_f("pix-pairs", 2.0))):
		a = await _hold()
		if i == 0:
			pic = _shot(label, "a")
		var undo: Callable = apply.call()
		b = await _hold()
		if i == 0 and pic:
			var m: Dictionary = pic.compute_image_metrics(_shot(label, "b"), false)
			print("[pix] %-44s pictures apart: mean %.3f, most %.0f of 255" % [label.left(44), float(m["mean"]), float(m["max"])])
		undo.call()
		if a[0] == 0.0 or b[0] == 0.0:
			continue  # nothing but stalls
		for k: int in 2:
			off[k].append(a[k])
			on[k].append(b[k])
			saves[k].append(a[k] - b[k])
	if off[0].is_empty():
		print("[pix] %-44s %-7s nothing measured: %d stalls" % [label.left(44), kind, _stalls])
		return
	var pairs: String = ", ".join(saves[0].map(func(v: float) -> String: return "%.2f" % v))
	var save: float = _mid(saves[0])
	print("[pix] %-44s %-7s frame %6.2f -> %6.2f ms (saves %5.2f; pairs %s)  chip %5.2f -> %5.2f (saves %5.2f)  tris %5dk -> %5dk  draws %4d -> %4d  stalls %d" % [
		label.left(44), kind, _mid(off[0]), _mid(on[0]), save, pairs, _mid(off[1]), _mid(on[1]), _mid(saves[1]),
		int(a[2] / 1000.0), int(b[2] / 1000.0), int(a[3]), int(b[3]), _stalls])
	if hide:
		_fit.append([save, a[2] - b[2], a[3] - b[3]])


static func _with(o: Object, p: StringName, v: Variant) -> Callable:
	return func() -> Callable:
		var was: Variant = o.get(p)
		o.set(p, v)
		return func() -> void: o.set(p, was)


func _run() -> void:
	var w: Node = get_parent()
	var tree: SceneTree = get_tree()
	while bool(w.get("building")) or Loader.busy():
		await tree.process_frame
	await DevHooks.wait_wall_for(DevHooks.get_f("pix-settle", SETTLE_S))
	_seg = DevHooks.get_f("pix-seg", 0.9)
	_stall_us = int(DevHooks.get_f("pix-stall", 400.0) * 1000.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp: Viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	print("[pix] as the game set it: preset %s, 3D scale %.2f mode %d, MSAA %d, screen AA %d, renderer %s %s, window %s, load %s" % [
		QualityDetect.preset_name(Settings.quality), vp.scaling_3d_scale, vp.scaling_3d_mode, vp.msaa_3d, vp.screen_space_aa,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), DisplayServer.window_get_size(), _load()])
	if DevHooks.has("pix-scale"):
		vp.scaling_3d_scale = DevHooks.get_f("pix-scale", 1.0)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if DevHooks.has("pix-fsr") else Viewport.SCALING_3D_MODE_BILINEAR
	var env: Environment = vp.world_3d.environment
	if env == null:
		for we: Node in w.find_children("*", "WorldEnvironment", true, false):
			if we.get_viewport() == vp:
				env = (we as WorldEnvironment).environment
	var sun: DirectionalLight3D = null
	var lights: int = 0
	var shadowed: int = 0
	for l: Node in w.find_children("*", "Light3D", true, false):
		if (l as Light3D).is_visible_in_tree() and l.get_viewport() == vp:
			lights += 1
			shadowed += 1 if (l as Light3D).shadow_enabled else 0
			if sun == null and l is DirectionalLight3D:
				sun = l
	var decals: Array[Node] = w.find_children("*", "Decal", true, false)
	var parts: Array[Node] = w.find_children("*", "GPUParticles3D", true, false) + w.find_children("*", "CPUParticles3D", true, false)
	if env:
		print("[pix] environment: fog %s (density %.4f) volumetric %s glow %s ssao %s ssil %s ssr %s sdfgi %s adjust %s, tonemap %d, background %d, ambient source %d, reflected %d" % [
			env.fog_enabled, env.fog_density, env.volumetric_fog_enabled, env.glow_enabled, env.ssao_enabled, env.ssil_enabled, env.ssr_enabled, env.sdfgi_enabled,
			env.adjustment_enabled, env.tonemap_mode, env.background_mode, env.ambient_light_source, env.reflected_light_source])
	print("[pix] lights %d (%d with shadows), sun mode %d to %.0f m, decals %d, particle nodes %d, 3D scale now %.2f" % [
		lights, shadowed, sun.directional_shadow_mode if sun else -1, sun.directional_shadow_max_distance if sun else 0.0, decals.size(), parts.size(), vp.scaling_3d_scale])
	if DevHooks.get_s("pix-view", "yard") == "street" and so:
		var p: SitePrefab = so.globe.site_manager.prefab(0)
		var frame := Transform3D(p.global_basis.orthonormalized(), p.global_position)
		var eye := Vector3(-30.0, 2.2, 40.0)
		var wp: Vector3 = frame * Vector3(eye.x, 0.0, eye.z)
		eye.y += (frame.affine_inverse() * so.globe.terrain.ground(wp.normalized())).y
		var cam := Camera3D.new()
		cam.fov = 55.0
		cam.far = 4000.0
		w.add_child(cam)
		cam.make_current()
		cam.global_transform = frame * Transform3D(Basis.IDENTITY, eye)
		cam.look_at(frame * Vector3(10.0, 1.6, 0.0), frame.basis.y)
	if DevHooks.get_s("pix-view", "yard") == "map" and so and so.layers and so.layers.survey:
		so.layers.survey.open_view()
		await DevHooks.wait_wall_for(1.0)
		var own: SubViewport = so.layers.survey.get("_vp")
		RenderingServer.viewport_set_measure_render_time(own.get_viewport_rid(), true)
		await DevHooks.wait_wall_for(1.0)
		print("[pix] map open: in Lumi's hands %s, its own stage drawn %s (%.2f ms on the chip)" % [so.layers.survey.get("_handheld"), (own.get_parent() as Control).is_visible_in_tree(), RenderingServer.viewport_get_measured_render_time_gpu(own.get_viewport_rid())])
	await DevHooks.wait_wall_for(2.0)
	var dir: String = DevHooks.get_s("pix-split", "1")
	if dir != "1":
		DirAccess.make_dir_recursive_absolute(dir)
		vp.get_texture().get_image().save_png(dir.path_join("%s.png" % DevHooks.get_s("pix-view", "yard")))
	var nothing := func() -> Callable: return func() -> void: pass
	await _case("nothing (noise)", "-", nothing)
	# --- pixels: the whole screen
	var scale: float = vp.scaling_3d_scale
	await _case("3D scale x0.75", "pixel", _with(vp, &"scaling_3d_scale", scale * 0.75))
	await _case("3D scale x0.5", "pixel", _with(vp, &"scaling_3d_scale", scale * 0.5))
	await _case("3D scale x0.75 with FSR 1", "pixel", func() -> Callable:
		var mode: int = vp.scaling_3d_mode
		vp.scaling_3d_scale = scale * 0.75
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		return func() -> void:
			vp.scaling_3d_scale = scale
			vp.scaling_3d_mode = mode as Viewport.Scaling3DMode)
	await _case("no screen AA (FXAA off)", "pixel", _with(vp, &"screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED))
	if vp.msaa_3d != Viewport.MSAA_DISABLED:
		await _case("no MSAA", "pixel", _with(vp, &"msaa_3d", Viewport.MSAA_DISABLED))
	# Every solid thing is drawn twice: first its depth alone, then its colour where it is in front. The
	# colour pass is made for one of the two when the game starts, so switching it off here would leave
	# solid things out of the picture. Start with it off (override.cfg) to have it switched ON here.
	if not bool(ProjectSettings.get_setting(DEPTH_FIRST)):
		print("[pix] started without a depth pass first")
		await _case("WITH a depth pass first", "vert", func() -> Callable:
			ProjectSettings.set_setting(DEPTH_FIRST, true)
			return func() -> void: ProjectSettings.set_setting(DEPTH_FIRST, false))
	for k: float in [2.0, 4.0]:
		await _case("simpler shapes: LOD threshold x%d" % int(k), "vert", _with(vp, &"mesh_lod_threshold", vp.mesh_lod_threshold * k))
	await _case("no 3D at all", "all", _with(vp, &"disable_3d", true))
	await _case("game paused (scripts, physics)", "script", _with(tree, &"paused", true))
	await _case("unshaded (no lights, no shadows read)", "pixel", _with(vp, &"debug_draw", Viewport.DEBUG_DRAW_UNSHADED))
	if sun:
		await _case("no sun shadow", "both", _with(sun, &"shadow_enabled", false))
	await _case("shadows hard (no soft filter)", "pixel", func() -> Callable:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		return func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW))
	await _case("shadow map 1024", "pixel", func() -> Callable:
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
		return func() -> void: RenderingServer.directional_shadow_atlas_set_size(2048, true))
	if env:
		for prop: StringName in [&"fog_enabled", &"adjustment_enabled", &"glow_enabled", &"ssao_enabled", &"volumetric_fog_enabled"]:
			if bool(env.get(prop)):
				await _case("no " + str(prop).trim_suffix("_enabled"), "pixel", _with(env, prop, false))
		await _case("plain colour for sky light and reflections", "pixel", func() -> Callable:
			var a: int = env.ambient_light_source
			var r: int = env.reflected_light_source
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			return func() -> void:
				env.ambient_light_source = a as Environment.AmbientSource
				env.reflected_light_source = r as Environment.ReflectionSource)
	if env and env.sky:
		# A sky whose values change is drawn again into its light map: whole in each frame, or a layer at a time.
		await _case("sky light a layer at a time", "pixel", _with(env.sky, &"process_mode", Sky.PROCESS_MODE_INCREMENTAL))
		await _case("sky not drawn behind it all", "pixel", _with(env, &"background_mode", Environment.BG_COLOR))
		for d: Node in w.find_children("*", "Node", true, false):
			if d is SkyDirector:
				if d.get("sky_every") != null:
					await _case("sky light map in EVERY frame", "pixel", _with(d, &"sky_every", 0.0))
				await _case("sky and lights stand still", "pixel", _with(d, &"process_mode", Node.PROCESS_MODE_DISABLED))
	var clear: Array[Node] = _see_through(w)
	await _case("hide see-through things (%d)" % clear.size(), "pixel", _all(clear, &"visible", false))
	await _case("no decals (%d)" % decals.size(), "pixel", _all(decals, &"visible", false))
	await _case("no particles (%d nodes)" % parts.size(), "pixel", _all(parts, &"visible", false))
	var small: Array[Node] = []
	for l: Node in w.find_children("*", "Light3D", true, false):
		if not l is DirectionalLight3D:
			small.append(l)
	await _case("no lamps (%d lights but the sun)" % small.size(), "pixel", _all(small, &"visible", false))
	# --- surfaces: every thing a shader draws, drawn plain instead
	await _shaders(w)
	# --- groups: hidden, and with their scripts stopped
	for path: String in ["Globe/Sites", "Globe/Junk", "Litter", "Globe/Streamer", "Hinterland", "HubFrame", "CrashSite", "Patch", "CellVerdure", "SurveyHologram", "MapShade"]:
		var n := w.get_node_or_null(path) as Node3D
		if n:
			await _case("hide " + path, "vert+dc", _with(n, &"visible", false), true)
	# Scripts: every part of the world and every autoload stopped by itself (what a pause adds up from).
	var stoppable: Array[Node] = []
	for c: Node in w.get_children() + (w.get_node("Globe").get_children() if w.has_node("Globe") else []) + tree.root.get_children():
		if c != self and c != w and c != DevHooks and not c is Window and c.name != &"Globe":
			stoppable.append(c)
	for c: Node in stoppable:
		await _case("scripts off %s%s" % ["autoload " if c.get_parent() == tree.root else "", c.name], "script", _with(c, &"process_mode", Node.PROCESS_MODE_DISABLED))
	await _case("physics off (no steps)", "script", func() -> Callable:
		var space: RID = get_viewport().find_world_3d().space
		PhysicsServer3D.space_set_active(space, false)
		return func() -> void: PhysicsServer3D.space_set_active(space, true))
	await _case("time frozen (scripts run, nothing moves)", "script", _with(Engine, &"time_scale", 0.0))
	var patch: Node = w.get_node_or_null("Patch")
	if patch:
		for c: Node in patch.get_children():
			await _case("scripts off Patch/%s" % c.name, "script", _with(c, &"process_mode", Node.PROCESS_MODE_DISABLED))
		var skels: Array[Node] = patch.find_children("*", "Skeleton3D", true, false)
		var players: Array[Node] = patch.find_children("*", "AnimationMixer", true, false)
		print("[pix] Patch: %d skeletons, %d animation players, %d mesh parts" % [skels.size(), players.size(), patch.find_children("*", "MeshInstance3D", true, false).size()])
		await _case("scripts off Patch animation (%d players)" % players.size(), "script", _all(players, &"process_mode", Node.PROCESS_MODE_DISABLED))
	var anim: Array[Node] = w.find_children("*", "AnimationMixer", true, false)
	await _case("scripts off all animation (%d players)" % anim.size(), "script", _all(anim, &"process_mode", Node.PROCESS_MODE_DISABLED))
	var town: Node = w.find_child("VerdanceSite_start_yard", true, false)
	if town:
		for c: Node in town.get_children():
			if c is Node3D and (c as Node3D).visible and not c.find_children("*", "GeometryInstance3D", true, false).is_empty():
				await _case("hide town/" + str(c.name), "vert+dc", _with(c, &"visible", false), true)
	var junk: Node = w.get_node_or_null("Globe/Junk")
	if junk:
		if junk.has_method("set_quarters"):  # behind the camera too, as it was before the far band was cut in four
			await _case("far trash in ONE batch a model", "vert+dc", func() -> Callable:
				junk.call("set_quarters", false)
				return func() -> void: junk.call("set_quarters", true))
			var behind: Array[Node] = _out_of_sight(junk)
			await _case("hide far quarters out of sight (%d batches)" % behind.size(), "vert+dc", _all(behind, &"visible", false))
		var far: Array[Node] = []
		var near: Array[Node] = []
		for c: Node in junk.get_children():
			if c is MultiMeshInstance3D and (c as Node3D).visible:
				(far if str(c.name).ends_with("_far") else near).append(c)
		await _case("hide junk far band (%d batches)" % far.size(), "vert+dc", _all(far, &"visible", false), true)
		await _case("hide junk near band (%d batches)" % near.size(), "vert+dc", _all(near, &"visible", false), true)
		var piles := junk.get_node_or_null("Piles") as Node3D
		if piles:
			await _case("hide trash heaps", "vert+dc", _with(piles, &"visible", false), true)
	_solve()
	print("[pix] done, load %s" % _load())
	tree.quit()


## Things drawn with a blend: they are never hidden by what stands behind them, and each layer is paid.
static func _see_through(w: Node) -> Array[Node]:
	var out: Array[Node] = []
	var known: Dictionary = {}  # shader -> whether it blends
	var blend := RegEx.create_from_string("\\bALPHA\\s*[*+-]?=")
	for n: Node in w.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mat: Material = g.material_override
		if mat == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
			mat = (g as MeshInstance3D).get_active_material(0)
		elif mat == null and g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh and (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count() > 0:
			mat = (g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			out.append(g)
		elif mat is ShaderMaterial and (mat as ShaderMaterial).shader:
			var s: Shader = (mat as ShaderMaterial).shader
			if not known.has(s):
				known[s] = blend.search(s.code) != null and not s.code.contains("ALPHA_SCISSOR_THRESHOLD")
			if known[s]:
				out.append(g)
	return out


## The far trash batches of the quarters that have no cell in sight from here.
func _out_of_sight(junk: Node) -> Array[Node]:
	var out: Array[Node] = []
	var planes: Array[Plane] = get_viewport().get_camera_3d().get_frustum()
	var seen: Dictionary = {}
	for c: int in junk._side:
		if int(junk._band.get(c, 0)) == 2:
			continue  # near trash only
		var at: Vector3 = junk.sfield.hex_center(c)
		if planes.all(func(p: Plane) -> bool: return p.distance_to(at) < 14.0):
			seen[int(junk._side[c])] = int(seen.get(int(junk._side[c]), 0)) + 1
	print("[pix] far trash: cells in sight by quarter %s" % seen)
	for b: int in junk._b_mmi.size():
		var k: int = b % int(junk.BUFS)
		if k > 0 and not seen.has(k - 1) and (junk._b_mmi[b] as Node3D).visible:
			out.append(junk._b_mmi[b])
	return out


static func _all(nodes: Array[Node], p: StringName, v: Variant) -> Callable:
	return func() -> Callable:
		var was: Array = []
		for n: Node in nodes:
			was.append(n.get(p))
			n.set(p, v)
		return func() -> void:
			for i: int in nodes.size():
				if is_instance_valid(nodes[i]):
					nodes[i].set(p, was[i])


## Each shader's things drawn with one plain lit material: what the shader costs over that.
func _shaders(w: Node) -> void:
	var groups: Dictionary = {}  # shader file -> Array[GeometryInstance3D]
	var weight: Dictionary = {}
	for n: Node in w.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or g.material_override is StandardMaterial3D:
			continue
		var mat: Material = g.material_override
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
			if mat == null and mesh and mesh.get_surface_count() > 0:
				mat = (g as MeshInstance3D).get_active_material(0)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
			if mat == null and mesh and mesh.get_surface_count() > 0:
				mat = mesh.surface_get_material(0)
		if mesh == null:
			continue
		var key: String = "standard material"
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
			key = (mat as ShaderMaterial).shader.resource_path.get_file()
			if key == "":
				key = "shader made in code"
		elif mat == null:
			continue
		if not groups.has(key):
			groups[key] = []
			weight[key] = 0.0
		groups[key].append(g)
		weight[key] += (g.global_transform * g.get_aabb()).size.length()
	var keys: Array = groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return float(weight[a]) > float(weight[b]))
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.4, 0.38, 0.35)
	plain.roughness = 0.9
	for key: String in keys.slice(0, int(DevHooks.get_f("pix-shaders", 16.0))):
		var list: Array[Node] = []
		list.assign(groups[key])
		await _case("plain: %s (%d things)" % [key, list.size()], "pixel", _all(list, &"material_override", plain))


## Least squares through the hide cases: ms = a x triangles + b x draws.
func _solve() -> void:
	var stt: float = 0.0
	var sdd: float = 0.0
	var std: float = 0.0
	var smt: float = 0.0
	var smd: float = 0.0
	for r: Array in _fit:
		var t: float = float(r[1]) / 100000.0
		var d: float = float(r[2]) / 100.0
		stt += t * t
		sdd += d * d
		std += t * d
		smt += float(r[0]) * t
		smd += float(r[0]) * d
	var det: float = stt * sdd - std * std
	if _fit.size() < 3 or absf(det) < 0.0001:
		return
	print("[pix] fit over %d hide cases: %.3f ms a 100k triangles, %.3f ms a 100 draw calls" % [_fit.size(), (smt * sdd - smd * std) / det, (smd * stt - smt * std) / det])


static func _load() -> String:
	var out: Array = []
	OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	return str(out[0]).strip_edges() if not out.is_empty() else "?"
