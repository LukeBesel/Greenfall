class_name JunkMeshes
## The meshes of the junk behind the loading screen: every junk model, every look it can take (JunkLooks) and
## the landmarks, each made light for near and lighter for far, so that none is made in play. Making one light
## takes 20 to 200 ms and there are over two hundred. AssetLib, JunkLod, JunkFarSingle and JunkLooks keep them in
## tables that only the main thread may write now, so the slow part is cut out of each of them: a worker gets
## plain arrays and gives plain arrays back, several at once, and the main thread makes the meshes from those.
## Asked for three times: while the scripts compile (TitleAhead), beside the shaders (SliceOrbit), and before the
## junk is laid (SphereJunkView). Each time makes what is still missing.

static var _busy: bool = false


## The junk models every planet shares, and the landmarks of them all.
static func shared_models() -> Array[String]:
	var out: Array[String] = []
	for id: String in Array(OrbitPreload._junk_ids()) + ["trashbag"] + SphereField.FLOATERS.map(func(fl: Array) -> String: return str(fl[1])):
		if not out.has(id) and AssetLib.has_model(id):
			out.append(id)
	return out


static func landmarks() -> Array[String]:
	var out: Array[String] = []
	var sets: Array = [Economy.landmarks]
	for biome: Variant in Economy.biome_sets:
		sets.append((Economy.biome_sets[biome] as Dictionary).get("landmarks", []))
	for list: Array in sets:
		for d: Variant in list:
			var id: String = str((d as Dictionary).get("id", "")) if d is Dictionary else ""
			if id != "" and not out.has(id) and AssetLib.has_model(id):
				out.append(id)
	return out


## `more`: a planet's own junk (its surfaces are with AssetLib already where it is made in code).
static func make(more: Array[String] = [], looks: PackedStringArray = JunkLooks.all_looks()) -> void:
	await over()
	if not BuildBudget.active():
		return
	_busy = true
	var models: Array[String] = shared_models()
	for id: String in more:
		if not models.has(id):
			models.append(id)
	await _make(models, landmarks(), looks if JunkLooks.enabled() else PackedStringArray())
	_busy = false


## Until no other caller's make() writes to AssetLib's tables.
static func over() -> void:
	while _busy and BuildBudget.active():
		await BuildBudget.pause("junk meshes")


static func _make(models: Array[String], marks: Array[String], looks: PackedStringArray) -> void:
	var q: int = clampi(Settings.quality, 0, 3)
	# The main thread's part: the surfaces, and the pictures that colour a model far away.
	var jobs: Array = []
	for id: String in models:
		if not Model.made(id, q):
			await OrbitPreload.snapshot(id)
			jobs.append(Model.new(id, q))
			await BuildBudget.check("junk meshes")
	for id: String in marks:
		if not AssetLib._lite.has("%s@%d" % [id, JunkLod.LANDMARK_TRIS[q]]):
			await OrbitPreload.snapshot(id)
			jobs.append(Thin.new(_model(id), AssetLib._surfaces(_model(id)), JunkLod.LANDMARK_TRIS[q], id))
			await BuildBudget.check("junk meshes")
	if not looks.is_empty():
		await JunkLooks.fetch()
	var read: Dictionary[Mesh, Array] = {}
	for part: Array in JunkLooks.reductions(marks) if not looks.is_empty() else []:
		var full: Mesh = JunkLooks._litter_full(part[0])
		if full and not AssetLib._lite_by_rid.has(AssetLib._lite_key(full, part[1])):
			if not read.has(full):
				read[full] = AssetLib._surfaces(full)
			jobs.append(Thin.new(full, read[full], part[1]))
			await BuildBudget.check("junk meshes")
	await _run(jobs)
	# The looks are cut from those.
	jobs = []
	for look: String in looks:
		if AssetLib.has_model(JunkLooks.host(look)):
			for lod: int in 2:
				var job: Dictionary = JunkLooks.fit_job(look, lod)
				if not job.is_empty():
					jobs.append(Look.new(job))
				await BuildBudget.check("junk looks")
	await _run(jobs)
	for look: String in looks:
		if marks.has(JunkLooks.host(look)):
			JunkLooks.landmark(look, JunkLod.LANDMARK_TRIS[q])
			await BuildBudget.check("junk looks")


## All of them on half the processor's threads, the largest first. Shaders and files need the others.
static func _run(jobs: Array) -> void:
	if jobs.is_empty():
		return
	jobs.sort_custom(func(a: Object, b: Object) -> bool: return a.points > b.points)
	@warning_ignore("integer_division")
	var threads: int = maxi(1, OS.get_processor_count() / 2)
	await BuildBudget.join_group(BuildBudget.add_group_task(func(i: int) -> void: jobs[i].work(), jobs.size(), "junk meshes", threads))
	for job: Object in jobs:
		job.keep()
		await BuildBudget.check("junk meshes")


## --load-report lists the models the build loads one by one. Not these.
static func _model(id: String) -> Mesh:
	var was: bool = AssetLib.tracing
	AssetLib.tracing = false
	var full: Mesh = AssetLib.model_mesh(id)
	AssetLib.tracing = was
	return full


static func _points(surfaces: Array) -> int:
	var n: int = 0
	for s: Array in surfaces:
		n += (s[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


## AssetLib._thin() writes into the list of arrays it is given (not into the arrays).
static func _thin(surfaces: Array, tris: int) -> Array:
	return AssetLib._thin(surfaces.map(func(s: Array) -> Array: return [(s[0] as Array).duplicate(), s[1]]), tris)


## A junk model: near, far, and far in one surface.
class Model:
	var id: String
	var quality: int
	var points: int
	var surfaces: Array
	var colors: Array = []  # per surface: a Color, or JunkFarSingle.picture()
	var near: Array
	var light: Array
	var far: Array
	var lighter: Array
	var one: Array = []
	var far_tris: int

	static func made(p_id: String, q: int) -> bool:
		var key: String = "%s@%d" % [p_id, JunkLod.NEAR_TRIS[q]]
		if not AssetLib._lite.has(key):
			return false
		var tris: int = _far_tris(AssetLib._lite[key], q)
		return JunkLod._far.has("%s@%d%s" % [p_id, tris, " light" if JunkLod.FAR_OFF_M[q] > 0.0 else ""])

	static func _far_tris(near_mesh: Mesh, q: int) -> int:
		return JunkLod.FAR_TRIS[q] * (4 if JunkLod._tris(near_mesh) > JunkLod.HEAVY_TRIS else 1)

	func _init(p_id: String, q: int) -> void:
		id = p_id
		quality = q
		var full: Mesh = JunkMeshes._model(id)
		surfaces = AssetLib._surfaces(full)
		points = JunkMeshes._points(surfaces)
		for s: int in surfaces.size() if surfaces.size() > 1 else 0:
			var m: Material = full.surface_get_material(s)
			colors.append(JunkFarSingle.average_color(m) if JunkFarSingle.knows(m) else JunkFarSingle.picture(m))

	func work() -> void:
		for s: int in colors.size():
			if colors[s] is Array:
				colors[s] = JunkFarSingle.averaged(colors[s])
		var full: Array = surfaces.map(func(s: Array) -> Array: return s[0])
		near = JunkMeshes._thin(surfaces, JunkLod.NEAR_TRIS[quality])
		far_tris = JunkLod.FAR_TRIS[quality] * (4 if JunkLod.count(full if near.is_empty() else near) > JunkLod.HEAVY_TRIS else 1)
		light = JunkMeshes._thin(surfaces, far_tris)
		var now: Array = full if light.is_empty() else light
		var tints: Array = colors
		if not JunkLod.light_enough(now, far_tris):
			far = JunkLod.far_arrays(full, now, far_tris)
			if not far.is_empty():
				now = JunkLod.plain(far)
				tints = far.map(func(m: Array) -> Color: return colors[m[0]]) if now.size() > 1 else []
		lighter = JunkLod.lighter_arrays(now, JunkLod.FAR_OFF_M[quality])
		if not lighter.is_empty():
			now = JunkLod.plain(lighter)
		if now.size() > 1:
			one = JunkFarSingle.one_surface(now, tints)

	func keep() -> void:
		var full: Mesh = JunkMeshes._model(id)
		for s: int in colors.size():
			JunkFarSingle.know(full.surface_get_material(s), colors[s])
		var near_mesh: Mesh = AssetLib.keep_lite(id, JunkLod.NEAR_TRIS[quality], near)
		AssetLib.keep_lite(id, far_tris, light)
		var far_mesh: Mesh = JunkLod.keep_far_for(id, quality, far_tris, far, lighter)
		if not one.is_empty() and not JunkFarSingle.has(far_mesh):
			JunkFarSingle.keep(far_mesh, one)
		if JunkLooks.enabled():  # in the piece shader
			JunkLooks.dressed(near_mesh, id)
			if not DevHooks.has("no-far-single"):
				JunkLooks.far(JunkFarSingle.single(far_mesh), id)


## A landmark (id), or a piece of litter: lighter, nothing else.
class Thin:
	var mesh: Mesh
	var tris: int
	var id: String
	var points: int
	var surfaces: Array
	var made: Array

	func _init(p_mesh: Mesh, p_surfaces: Array, p_tris: int, p_id: String = "") -> void:
		mesh = p_mesh
		surfaces = p_surfaces
		tris = p_tris
		id = p_id
		points = JunkMeshes._points(surfaces)

	func work() -> void:
		made = JunkMeshes._thin(surfaces, tris)

	func keep() -> void:
		if id != "":
			AssetLib.keep_lite(id, tris, made)
		else:
			AssetLib.keep_thin(mesh, tris, made)


class Look:
	var points: int = 0
	var job: Dictionary

	func _init(p_job: Dictionary) -> void:
		job = p_job

	func work() -> void:
		JunkLooks.fit(job)

	func keep() -> void:
		JunkLooks.keep_fit(job)
