class_name SphereLitter
extends LitterView
## [orbD] Ground litter on the walkable globe: the flat LitterView's carpet (crumpled paper,
## wrappers, film, cardboard scraps and tiny real items, the same meshes and colours) on junk cells,
## built only for the cells in the streamer's near ring and freed when they leave it. Same API, so
## Patch's scoop (sweep) and the slice's refresh calls work unchanged: the scoop sweeps a swath,
## partial cleaning thins a cell (each piece has a threshold), a clean cell has none. Any change to
## a cell (Lumi, robots, far crews) re-thins it through SphereCells.cell_changed.
## Per cell: one Node3D in the cell's surface frame with a MultiMesh per mesh, pieces seated on
## the terrain. Budget: PER_M2_Q pieces a square metre by quality (x density_mult). [v1world]

const PER_M2: float = 2.6  # [v1world] was the density for every preset; now PER_M2_Q
## [v1world] Pieces a square metre by quality (Low .. Ultra). The flat carpet lays ~20.
const PER_M2_Q: Array[float] = [8.0, 11.0, 14.0, 14.0]
const ITEM_RANGE: Array[float] = [35.0, 50.0, 60.0, 60.0]  # [v5load] metres, Low .. Ultra
const CARPET_RANGE: Array[float] = [60.0, 90.0, 90.0, 90.0]
const HG_N: int = 9  # height grid samples a side over the cell (2.25 m apart)
const BIN_M: float = 2.0  # [v1world] sweep bins (cell-frame metres)
const CELL_R: float = 9.0  # placement radius round the cell centre (10 m hexes overlap a little)

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var sfield: SphereField
## cell -> {node, mms, pos, thr, mm, slot, alive (per piece, packed), bins (2 m -> piece ids), inv, n}
var _cell: Dictionary = {}
var _pending: Array[int] = []
var _ready_meshes: bool = false
var build_max_ms: float = 0.0  # [v1world] slowest main-thread apply of a job (--litter-report)
const JOB_CELLS: int = 4  # [v1world] cells laid per worker job
var _near_now: Dictionary = {}  # [v1world] cells in the near ring now
var _job_cells := PackedInt32Array()
var _job_ctx: Dictionary = {}
var _job_out: Dictionary = {}

# [art3] The carpet as drifts of real litter (art overhaul, junk part). Same pieces in the same
# places with the same thresholds (sweep, thinning and counts are untouched); what changed is how
# they are drawn:
# - the four tinted paper quads are ONE mesh under art/shaders/litter_carpet.gdshader, each piece a
#   kind from a painted atlas (art/models/junk/build_litter.py: paper, newspaper, cardboard, film,
#   leaves, grit ...) with a torn outline in the alpha, so a cell is 4 draws, not 13;
# - kinds follow a slow noise over the ground: drifts of paper and cardboard, and between them
#   small dark stuff (leaves, grit, bits) so the ground shows;
# - the nine tiny scans are three meshes (the junk kit's bottle and can, a rusty tin);
# - with distance pieces drop out one by one while the rest grow and lean to the mean colour, so
#   the far carpet is a calm drift, not sparkle, and its range ends without a line.
## Kinds, in atlas order (4 x 4): [width m, length m, weight in a drift, weight in a gap].
const KINDS: Array = [
	[0.21, 0.30, 3.0, 0.25], [0.22, 0.22, 2.0, 0.3], [0.34, 0.44, 1.6, 0.1], [0.40, 0.34, 2.2, 0.15],
	[0.62, 0.50, 1.5, 0.04], [0.20, 0.16, 1.6, 0.5], [0.42, 0.36, 1.5, 0.15], [0.38, 0.32, 0.8, 0.12],
	[0.16, 0.11, 0.9, 0.5], [0.30, 0.30, 0.8, 2.4], [0.11, 0.08, 0.6, 2.6], [0.12, 0.07, 0.8, 0.5],
	[0.26, 0.26, 1.0, 2.2], [0.36, 0.28, 0.5, 0.08], [0.09, 0.24, 0.8, 0.3], [0.24, 0.22, 0.4, 0.7],  # [junk2] the grit clump was 0.5 m and common in the gaps: dark discs like manhole covers
]
const ITEM_SLOTS: Array[int] = [1, 2, 1, 2, 3, 2, 2, 3, 1]  # the nine tiny-item draws -> bottle, can, tin
const LOGIC_MESHES: int = 13  # the piece stream still draws among 4 sheets + 9 items
# The four triangles of a sheet meet at a fold. Receipts lie flat, scrunched
# paper and packaging have volume. In the same order as the painted atlas.
const FOLDS: Array[float] = [
	0.65, 3.6, 0.8, 1.1, 0.7, 1.3, 1.9, 2.2,
	1.4, 0.6, 0.7, 2.8, 1.6, 1.4, 0.5, 0.35,
]
var _art: bool = false
var _litter_mat: ShaderMaterial
var _item_mats: Dictionary = {}
var _pair: bool = false  # Low: a hex's bottles and cans share slot 1 (litter_item.gdshader)
var _seats := PackedVector2Array()  # upright and sideways mesh lifts, before scaling
var _sites: SiteManager

# [junk3] Litter leaves in motion instead of blinking out. Bookkeeping (alive, counts, thresholds)
# changes at once as before; only the drawing lags a moment:
# - a piece the scoop takes shrinks over SCOOP_S and is drawn a little toward the scoop's mouth;
# - a piece a far robot's work thins out shrinks where it lies (THIN_S);
# - a cell that comes clean drains: what is left shrinks and settles into the ground in a wave
#   that runs out from where the last sweep was (or the cell's middle), WAVE_MPS metres a second.
# Reduced motion, a cell leaving the near ring and a hidden carpet go at once.
const THIN_S: float = 0.4
const DRAIN_S: float = 0.45  # one piece's shrink in the wave
const WAVE_MPS: float = 13.0
const DRAIN_SINK: float = 0.06  # metres a draining piece settles
const LAST_SWEEP_S: float = 3.0  # a sweep this recent near a cell sets where its wave starts
## Running fades: {mm, slots, xfs (start), to (end origins, cell frame), delay (sorted), dur, t,
## lo, hi, node (freed when done, or null)}.
var _fades: Array[Dictionary] = []
var _sweep_pos: Vector3 = Vector3.INF
var _sweep_at: float = -1e9
## `--litter-frames=PREFIX [--litter-frames-n=N]` (rendered, with --fixed-fps): saves N frames from
## the first drain on (PREFIX_01.png ...). Clean Lumi's cell with --life-clean=1 --life-clean-at=S.
var _cap_left: int = 0
var _cap_k: int = 0


## Hooks onto a globe (OrbitPlanet: grid, terrain, cells, field, streamer).
func setup_globe(g: Node) -> void:
	grid = g.get("grid")
	terrain = g.get("terrain")
	cells = g.get("cells")
	sfield = g.get("field")
	_sites = g.get("site_manager") as SiteManager
	field = sfield
	_rng.seed = 4471
	await _build_meshes()
	_ready_meshes = true
	var st: SphereStreamer = g.get("streamer")
	if st:
		st.near_changed.connect(_on_near)
		# [junk2] The ring as it stands now. This used to scan the cells for F_NEAR, a flag nothing
		# sets, so a ring laid while the meshes loaded (a rendered run with `--litter-art`: its few
		# assets load across frames) was missed and no litter appeared until Lumi crossed a cell.
		_on_near(st.near_cells(), PackedInt32Array())
	cells.cell_changed.connect(func(c: int) -> void:
		if _cell.has(c):
			refresh_hex(c))


func _on_near(added: PackedInt32Array, removed: PackedInt32Array) -> void:
	for c: int in removed:
		_drop(c)
		_pending.erase(c)
		_near_now.erase(c)
	for c: int in added:
		_near_now[c] = true
		if not _cell.has(c) and not _pending.has(c):
			_pending.append(c)


## [v1world] Cells are laid on a WorkerThreadPool thread (placement, heights, colours, MultiMesh
## buffers), a few at a time; the main thread only makes the MultiMeshes from the buffers.
func _process(delta: float) -> void:
	if _cap_left > 0:
		_cap_left -= 1
		_cap_k += 1
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("%s_%02d.png" % [DevHooks.get_s("litter-frames", "screenshots/litter"), _cap_k])
	if not _fades.is_empty():
		_step_fades(delta)
	if not _ready_meshes:
		return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var t0: int = Time.get_ticks_usec()
		for c: int in _job_out:
			if _near_now.has(c) and not _cell.has(c):
				_apply_cell(c, _job_out[c])
				refresh_hex(c)  # it may have been cleaned while its litter was laid
		build_max_ms = maxf(build_max_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		Hitch.mark("litter apply", t0 if Hitch.on else 0)
		_job_out = {}
	if _pending.is_empty():
		return
	_job_cells = PackedInt32Array()
	while not _pending.is_empty() and _job_cells.size() < JOB_CELLS:
		var c: int = _pending.pop_front()
		if _near_now.has(c) and not _cell.has(c) and cells.state[c] != 5 and cells.is_dirty(c) and sfield.hex_hub[c] == 0:
			_job_cells.append(c)
	if _job_cells.is_empty():
		return
	var q: int = clampi(Settings.quality, 0, 3)
	_job_ctx = {"q": q, "n_mesh": _meshes.size(), "pair": _pair, "rem": {}}
	if _art and is_instance_valid(_sites):
		_job_ctx["towns"] = _towns()
	for c: int in _job_cells:  # field state read here, so the thread never reads what the game writes
		_job_ctx["rem"][c] = sfield.removed_fraction(c)
	var kob: Object = sfield.keep_out.get_object() if sfield.keep_out.is_valid() else null
	if kob is YardKeepOut:  # [v1world] a copy for the worker (footprints may still be appended on the main thread)
		var yk: YardKeepOut = kob
		_job_ctx["ko"] = {"rects": yk.rects.duplicate(), "discs": yk.discs.duplicate(), "inv": yk.xf_inv, "r": yk.radius,
			"bins": yk._bins.duplicate(true), "bin_m": YardKeepOut.BIN_M}  # [v3city] the town's footprints, binned
	_task = WorkerThreadPool.add_task(_job, false, "litter cells")


## [art3] The new carpet's meshes: one sheet (a shallow tent, 4 triangles) and three small items.
func _build_meshes() -> void:
	# [junk2] On by default now that it has been seen in rendered game frames (docs/art/junk). It
	# never showed before because the near ring was missed (setup_globe), not because of its height.
	# `--no-litter-art`: the old carpet of tinted paper quads.
	if not JunkLooks.enabled() or DevHooks.has("no-litter-art"):
		await super()
		return
	_art = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
	var top := Vector3(0.06, 0.05, -0.04)
	for k: int in 4:
		for p: Vector3 in [pts[k], pts[(k + 1) % 4], top]:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p.x + 0.5, p.z + 0.5))
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	st.generate_tangents()
	_meshes.append(st.commit())
	await JunkLooks.fetch()
	_meshes.append(JunkLooks.kit_item("bottle_pet", 1))
	_meshes.append(JunkLooks.kit_item("can_crushed", 1))
	await AssetLib.fetch_model("can_rusted")
	_meshes.append(JunkLooks.dressed(AssetLib.model_mesh_lite("can_rusted", [24, 90, 140, 140][clampi(Settings.quality, 0, 3)]), "can_rusted"))
	_seats.resize(_meshes.size())
	for slot: int in range(1, _meshes.size()):
		var box: AABB = _meshes[slot].get_aabb()
		_seats[slot] = Vector2(-box.position.y, box.end.z)
		if slot <= 2:
			# Override on the batch only. The source kit and field pickups
			# sharing the kit retain their original materials and LODs.
			var source := _meshes[slot].surface_get_material(0) as ShaderMaterial
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://art/shaders/litter_item.gdshader")
			mat.set_shader_parameter("atlas", source.get_shader_parameter("albedo_tex"))
			mat.set_shader_parameter("bottle", slot == 1)
			mat.set_shader_parameter("bounds", Vector3(box.position.y, box.end.y, box.end.z))
			mat.set_shader_parameter("fade_to", ITEM_RANGE[clampi(Settings.quality, 0, 3)])
			_item_mats[slot] = mat
	if Settings.quality == Settings.Quality.LOW and _item_mats.size() == 2:
		_pair_items()
	for t: String in ["litter_atlas", "litter_normal"]:
		var keep: Resource = await BuildBudget.fetch("res://art/models/junk/%s.png" % t)
		keep = null
	_litter_material()


func _pair_items() -> void:
	var both := SurfaceTool.new()
	for slot: int in [1, 2]:
		var a: Array = MeshData.arrays(_meshes[slot], 0)
		var which := PackedVector2Array()
		which.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		which.fill(Vector2(slot - 1, 0))
		a[Mesh.ARRAY_TEX_UV2] = which
		both.append_from(MeshData.of(a), 0, Transform3D.IDENTITY)
	var mat: ShaderMaterial = _item_mats[1]
	var can: ShaderMaterial = _item_mats[2]
	mat.set_shader_parameter("pair", true)
	mat.set_shader_parameter("can_atlas", can.get_shader_parameter("atlas"))
	mat.set_shader_parameter("can_bounds", can.get_shader_parameter("bounds"))
	_meshes[1] = both.commit()
	_pair = true


func _litter_material() -> ShaderMaterial:
	if _litter_mat == null:
		_litter_mat = ShaderMaterial.new()
		_litter_mat.shader = load("res://art/shaders/litter_carpet.gdshader")
		_litter_mat.set_shader_parameter("atlas", load("res://art/models/junk/litter_atlas.png"))
		_litter_mat.set_shader_parameter("normal_atlas", load("res://art/models/junk/litter_normal.png"))
		var r: float = CARPET_RANGE[clampi(Settings.quality, 0, 3)]
		_litter_mat.set_shader_parameter("fade_from", r * 0.4)
		_litter_mat.set_shader_parameter("fade_to", r)
		# [planet-world] The litter wears the planet's coat as its junk does, and reads as the
		# planet's far trash where it thins out.
		var pid: String = PlanetCfg.current_or("verdance")
		var coat: Color = PlanetLook.junk_coat(pid)
		_litter_mat.set_shader_parameter("coat", Color(coat.r, coat.g, coat.b, coat.a * 0.8))
		var far: Variant = (PlanetCfg.look(pid).get("ground", {}) as Dictionary).get("far", {}).get("mid")
		if far != null:
			_litter_mat.set_shader_parameter("far_mean", (PlanetLook.to_color(far) * 0.6).linear_to_srgb())
	return _litter_mat


## Snapshot the street grids on the main thread. Only keys of built blocks
## are needed. A lake or a missing block has no pavement to sit on.
func _towns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prefab: SitePrefab in _sites.prefabs:
		if prefab == null or prefab.content == null:
			continue
		for child: Node in prefab.content.get_children():
			var town := child as VerdanceSite
			if town == null or town.layout == null:
				continue
			out.append(street_grid(town))
	return out


static func street_grid(town: VerdanceSite) -> Dictionary:
	var blocks := {}
	for key: Vector2i in town.layout.blocks:
		blocks[key] = true
	return {"inv": town.global_transform.affine_inverse(), "radius": town.town_r, "blocks": blocks}


## Local height, drift bias and street heading. Match VerdanceSite._road_quad
## (30 mm, 20 cm overlap) and CityView's 20 mm flush globe pavements. The
## road breaks up before the town runs out, so lose its lift with it.
static func _street(p: Vector3, radius: float, blocks: Dictionary) -> Vector3:
	var q := Vector2(p.x, p.z)
	var k := Vector2i((q / CityLayout.PITCH).round())
	var local := (q - Vector2(k) * CityLayout.PITCH).abs()
	var edge := maxf(local.x, local.y) - (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5
	var paving := edge <= 0.0 and edge > -CityLayout.WALK_W and blocks.has(k)
	var road := 1.0 - smoothstep(radius - 12.0, radius - 2.0, q.length())
	var h := 0.02 if paving else 0.0
	if edge > -0.2:
		h = maxf(h, 0.03 * road)
	var bank := (1.0 - smoothstep(0.12, 1.35, absf(edge))) * road
	var lane := smoothstep(1.1, 3.8, edge) * road
	return Vector3(h, bank * 0.62 - lane * 0.48, 0.0 if local.x > local.y else PI * 0.5)


## The maintenance lane is painted on the terrain, with a 4.5 m carriageway
## and two wheel ruts. Keep scraps in the ruts small, larger at the verges.
static func _lane_bias(across: float) -> float:
	var verge := smoothstep(1.1, 2.2, across) * (1.0 - smoothstep(2.4, 3.6, across))
	return verge * 0.65 - (1.0 - smoothstep(1.0, 1.75, across)) * 0.60


## [art3] Integer-hash value noise over world metres (thread-safe; the drifts cross cell borders).
static func _vn(p: Vector3) -> float:
	var i := Vector3i(floori(p.x), floori(p.y), floori(p.z))
	var f: Vector3 = p - Vector3(i)
	f = f * f * (Vector3.ONE * 3.0 - 2.0 * f)
	var v: Array[float] = []
	for k: int in 8:
		v.append(float(hash(Vector3i(i.x + (k & 1), i.y + ((k >> 1) & 1), i.z + ((k >> 2) & 1))) & 0xffff) / 65535.0)
	return lerpf(lerpf(lerpf(v[0], v[1], f.x), lerpf(v[2], v[3], f.x), f.y), lerpf(lerpf(v[4], v[5], f.x), lerpf(v[6], v[7], f.x), f.y), f.z)


## [art3] How much of a drift each height-grid point of a cell is in (0 gap .. 1 drift).
func _zone_grid(dir: Vector3, f: Basis) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(HG_N * HG_N)
	var step: float = CELL_R * 2.0 / float(HG_N - 1)
	for j: int in HG_N:
		for i: int in HG_N:
			var w: Vector3 = (dir + (f.x * (-CELL_R + i * step) + f.z * (-CELL_R + j * step)) / terrain.R).normalized() * terrain.R
			out[j * HG_N + i] = _vn(w * 0.17) * 0.75 + _vn(w * 0.45 + Vector3(31.0, 7.0, 13.0)) * 0.25
	return out


## Lays every cell of the current job (worker thread: no scene-tree access).
func _job() -> void:
	var out: Dictionary = {}
	for c: int in _job_cells:
		out[c] = _compute_cell(c)
	_job_out = out


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _drop(c: int, drain: bool = false) -> void:
	if _cell.has(c):
		var cd: Dictionary = _cell[c]
		_cell.erase(c)
		if drain and _animate() and int(cd["n"]) > 0 and (cd["node"] as Node3D).is_visible_in_tree():
			_drain(cd)
		else:
			(cd["node"] as Node).queue_free()


## One cell's carpet: its frame and, per mesh, a MultiMesh buffer and the pieces' world points
## and thresholds. Worker-thread safe (reads the grid, terrain and _job_ctx only).
func _compute_cell(c: int) -> Dictionary:
	var rem: float = float(_job_ctx["rem"][c])
	var dir: Vector3 = grid.centers[c]
	var f: Basis = SphereGrid.frame(dir)
	var origin: Vector3 = terrain.ground(dir)
	var xf := Transform3D(f, origin)
	var to_town := Transform3D.IDENTITY
	var radius := 0.0
	var blocks: Dictionary = {}
	for town: Dictionary in _job_ctx.get("towns", []):
		var t: Transform3D = town["inv"] * xf
		if t.origin.length() <= float(town["radius"]) + CELL_R:
			to_town = t
			radius = float(town["radius"])
			blocks = town["blocks"]
			break
	var street_basis := to_town.basis.transposed()
	var in_town := radius > 0.0 and to_town.origin.length() + CELL_R <= radius
	var service := _art and terrain.on_service_road(dir, CELL_R)
	var heading := 0.0
	if service:
		var along := terrain.service_normal.cross(dir)
		heading = atan2(along.dot(f.x), along.dot(f.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c, 4471])
	# [v1world] The flat carpet's density (LitterView: ~20 a square metre, landfill x2.2), in the
	# quality budget. Heights come from a small grid of terrain samples (bilinear), not one terrain
	# lookup a piece, and cell ownership from the neighbours' centres, so a dense cell stays cheap.
	var q: int = int(_job_ctx["q"])
	var n_mesh: int = LOGIC_MESHES if _art else int(_job_ctx["n_mesh"])
	var n_slot: int = int(_job_ctx["n_mesh"])
	var zg: PackedFloat32Array = _zone_grid(dir, f) if _art else PackedFloat32Array()
	var lr := RandomNumberGenerator.new()  # [art3] looks draw from their own stream: the piece stream is as it was
	lr.seed = hash([c, 9911])
	var w_drift: float = 0.0
	var w_gap: float = 0.0
	for kd: Array in KINDS:
		w_drift += float(kd[2])
		w_gap += float(kd[3])
	# Litter lies on the ground under the heaps too (TrashPileView draws those), so it shows as they go.
	var n: int = int(PI * CELL_R * CELL_R * PER_M2_Q[q] * density_mult)
	# A flat town has its exact surface plane. Skip all 81 noise samples there.
	var hg := PackedFloat32Array() if in_town else _height_grid(dir, f, origin)
	var bank: BankSeat = BankSeat.new() if _art and not in_town else null
	var nb := PackedVector3Array()
	for o: int in grid.neighbors(c):
		nb.append(grid.centers[o])
	var ko: Dictionary = _job_ctx.get("ko", {})
	var raw := PackedFloat32Array()  # 16 floats a piece (3x4 transform, colour), all meshes
	var raw_m := PackedInt32Array()
	var raw_p := PackedVector3Array()
	var raw_t := PackedFloat32Array()
	var pair: bool = _job_ctx.get("pair", false)
	var items_share: float = 0.88 if q == 0 else 0.82
	var lim: float = rem * 0.9
	for i: int in n:
		var r: float = CELL_R * sqrt(rng.randf())
		var a: float = rng.randf() * TAU
		var lx: float = cos(a) * r
		var lz: float = sin(a) * r
		var d: Vector3 = (dir + (f.x * lx + f.z * lz) / terrain.R).normalized()
		var dc: float = d.dot(dir)
		var mine: bool = true
		for qc: Vector3 in nb:
			if d.dot(qc) > dc:
				mine = false  # only on this cell (its neighbours lay their own)
				break
		if mine and not ko.is_empty() and _ko_blocks(ko, d):  # [v1world] the yard keep-out, from a main-thread snapshot
			mine = false  # [v1yard] none on the start yard's pad
		if not mine:
			continue
		var m: int = rng.randi() % 4 if rng.randf() < items_share else 4 + rng.randi() % maxi(1, n_mesh - 4)
		var thr: float = rng.randf()
		# Consume the entire candidate before testing its threshold. A cell
		# re-entering the ring half clean must keep the same survivors.
		var yaw: float = rng.randf() * TAU
		var tilt: float = rng.randf_range(-0.25, 0.25)
		var scl: float = rng.randf_range(0.7, 1.3) if m < 4 else rng.randf_range(0.8, 1.0)
		var col: Color = _color(rng) if m < 4 else Color.WHITE
		var paint := Vector3(lr.randf(), lr.randf_range(0.62, 1.0), lr.randf_range(-0.05, 0.05)) if _art and m < 4 else Vector3.ZERO
		if thr < lim:
			continue
		var gh: float = 0.0 if in_town else _grid_h(hg, lx, lz, bank)
		var layer := float(i) / float(n)
		var y: float = gh if _art else gh + 0.01 + layer * 0.05
		var street := Vector3.ZERO
		var ground := bank.basis if bank != null else Basis.IDENTITY
		if radius > 0.0:
			var local: Vector3 = to_town * Vector3(lx, gh, lz)
			if in_town or Vector2(local.x, local.z).length_squared() <= radius * radius:
				street = _street(local, radius, blocks)
				y += (street.x - local.y) / to_town.basis.y.y
				ground = street_basis
		if service and street.x == 0.0 and d.dot(terrain.service_mid) >= terrain.service_limit:
			street.y = _lane_bias(absf(d.dot(terrain.service_normal)) * terrain.R)
			street.z = heading
		if street.y > 0.0:
			# Long wrappers catch in a broken line along the gutter.
			yaw += sin(2.0 * (street.z - yaw)) * street.y
		var bas := ground * Basis(Vector3.UP, yaw)
		if _art and m < 4:
			# [art3] a kind for this spot: paper and cardboard in the drifts, small dark stuff between
			var drift: float = smoothstep(0.44, 0.60, _grid_h(zg, lx, lz) + street.y * 0.17)
			var pick: float = paint.x * lerpf(w_gap, w_drift, drift)
			var kind: int = KINDS.size() - 1
			for ki: int in KINDS.size():
				pick -= lerpf(float(KINDS[ki][3]), float(KINDS[ki][2]), drift)
				if pick <= 0.0:
					kind = ki
					break
			var kd2: Array = KINDS[kind]
			var grow: float = scl * lerpf(0.8, 1.05, drift) * (1.0 + street.y * 0.23)
			var size := Vector2(float(kd2[0]), float(kd2[1])) * grow
			var roll: float = tilt * 0.25
			# Seat the low edge and lift the opposite side a few mm.
			y += 0.004 + layer * 0.009 + absf(sin(roll)) * size.y * 0.5
			bas = bas * Basis(Vector3.RIGHT, roll) * Basis.from_scale(Vector3(size.x, (size.x + size.y) * 0.5 * FOLDS[kind], size.y))
			var v: float = paint.y * lerpf(0.8, 1.0, drift)
			var warm: float = paint.z
			col = Color(v * (1.0 + warm), v, v * (1.0 - warm), (float(kind) + 0.5) / 16.0)
			m = 0
		elif _art:
			m = ITEM_SLOTS[m - 4]
			var upright := tilt < -0.244 and street.y >= 0.0  # about one in a hundred still stands
			if not upright:
				bas *= Basis(Vector3.RIGHT, PI * 0.5)
			scl *= 1.0 + street.y * 0.23
			bas = bas.scaled(Vector3.ONE * scl)
			y += (_seats[m].x if upright else _seats[m].y) * scl
			# The scanned tin's shared piece shader has a 12 mm sink.
			y += 0.009 if m == 3 else -0.002
			if pair and m == 2:
				m = 1
				col = Color(1.0, 0.0, 0.0, 0.0)  # custom data: a can
			elif pair and m == 1:
				col = Color(0.0, 0.0, 0.0, 0.0)
		else:
			if m >= 4:
				bas *= Basis(Vector3.RIGHT, PI * 0.5)
				y += 0.04
			bas = bas.rotated(Vector3.RIGHT, tilt)
			bas = bas.scaled(Vector3.ONE * scl)
			col.a = 1.0
		raw.append_array([bas.x.x, bas.y.x, bas.z.x, lx, bas.x.y, bas.y.y, bas.z.y, y, bas.x.z, bas.y.z, bas.z.z, lz, col.r, col.g, col.b, col.a])
		raw_m.append(m)
		raw_p.append(xf * Vector3(lx, y, lz))
		raw_t.append(thr)
	# Split per mesh (each buffer filled once: no copies of shared packed arrays).
	var n_cols: int = (2 if pair else 1) if _art else 4  # slots that carry a colour, or custom data
	n_mesh = n_slot
	var counts := PackedInt32Array()
	counts.resize(n_mesh)
	for m: int in raw_m:
		counts[m] += 1
	var bufs: Array = []
	var pts: Array = []
	var thr_m: Array = []
	for m: int in n_mesh:
		var stride: int = 16 if m < n_cols else 12
		var buf := PackedFloat32Array()
		buf.resize(counts[m] * stride)
		var pp := PackedVector3Array()
		pp.resize(counts[m])
		var tt := PackedFloat32Array()
		tt.resize(counts[m])
		var k: int = 0
		for i: int in raw_m.size():
			if raw_m[i] != m:
				continue
			for j: int in stride:
				buf[k * stride + j] = raw[i * 16 + j]
			pp[k] = raw_p[i]
			tt[k] = raw_t[i]
			k += 1
		bufs.append(buf)
		pts.append(pp)
		thr_m.append(tt)
	# Sweep bins over the pieces in the order _apply_cell lists them (mesh by mesh).
	var bins: Dictionary = {}
	var idx: int = 0
	for m: int in n_mesh:
		var stride: int = 16 if m < n_cols else 12
		var buf: PackedFloat32Array = bufs[m]
		for k: int in counts[m]:
			var key := Vector2i(floori(buf[k * stride + 3] / BIN_M), floori(buf[k * stride + 11] / BIN_M))
			if not bins.has(key):
				bins[key] = PackedInt32Array()
			var lst: PackedInt32Array = bins[key]
			lst.append(idx)
			bins[key] = lst
			idx += 1
	return {"xf": xf, "bufs": bufs, "pts": pts, "thr": thr_m, "bins": bins}


static func _ko_blocks(ko: Dictionary, dir: Vector3) -> bool:
	var p: Vector3 = (ko["inv"] as Transform3D) * (dir.normalized() * float(ko["r"]))
	if p.y < -float(ko["r"]):
		return false  # the other half of the globe (YardKeepOut.local)
	var q := Vector2(p.x, p.z)
	for r: Rect2 in ko["rects"]:
		if r.has_point(q):
			return true
	var bins: Dictionary = ko.get("bins", {})
	if not bins.is_empty():  # [v3city]
		var bm: float = float(ko["bin_m"])
		var bin: Variant = bins.get(Vector2i(floori(q.x / bm), floori(q.y / bm)))
		if bin != null:
			for r2: Rect2 in bin:
				if r2.has_point(q):
					return true
	for dd: Vector3 in ko["discs"]:
		if q.distance_squared_to(Vector2(dd.x, dd.y)) < dd.z * dd.z:
			return true
	return false


const _PAL: Array[Color] = [
	Color(0.84, 0.82, 0.74), Color(0.78, 0.74, 0.62), Color(0.6, 0.46, 0.31), Color(0.5, 0.39, 0.27),
	Color(0.7, 0.71, 0.7), Color(0.12, 0.12, 0.13), Color(0.32, 0.45, 0.62), Color(0.72, 0.24, 0.18),
	Color(0.86, 0.7, 0.22), Color(0.28, 0.5, 0.32), Color(0.92, 0.92, 0.9), Color(0.3, 0.6, 0.72),
]
const _PAL_CUM: Array[float] = [4.0, 7.0, 11.0, 14.0, 16.5, 19.0, 19.8, 20.6, 21.4, 21.9, 23.4, 23.9]


## LitterView._litter_color with a given rng (thread-safe): faded, grimy, dusty trash colours.
static func _color(rng: RandomNumberGenerator) -> Color:
	var x: float = rng.randf() * _PAL_CUM[_PAL_CUM.size() - 1]
	var c: Color = _PAL[0]
	for i: int in _PAL_CUM.size():
		if x <= _PAL_CUM[i]:
			c = _PAL[i]
			break
	var l: float = c.get_luminance()
	c = c.lerp(Color(l, l, l), rng.randf_range(0.1, 0.4))
	c = c.darkened(rng.randf_range(0.05, 0.4))
	return c.lerp(Color(0.48, 0.43, 0.37), rng.randf_range(0.0, 0.35))


## Main thread: the cell's node and MultiMeshes from a computed carpet.
func _apply_cell(c: int, data: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "Litter%d" % c
	node.transform = data["xf"]
	add_child(node)
	var mms: Array[MultiMesh] = []
	var wpos := PackedVector3Array()
	var thrs := PackedFloat32Array()
	var mmi_of := PackedInt32Array()
	var slots := PackedInt32Array()
	var bins: Dictionary = data["bins"]
	for m: int in _meshes.size():
		var pp: PackedVector3Array = data["pts"][m]
		if pp.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = m < (1 if _art else 4)
		mm.use_custom_data = _pair and m == 1
		mm.mesh = _meshes[m]
		mm.instance_count = pp.size()
		mm.buffer = data["bufs"][m]
		wpos.append_array(pp)
		thrs.append_array(data["thr"][m])
		var base: int = mmi_of.size()
		mmi_of.resize(base + pp.size())
		slots.resize(base + pp.size())
		for k: int in pp.size():
			mmi_of[base + k] = mms.size()
			slots[base + k] = k
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# [v5load] Draw cost: the litter is a third of the scene's draws. Tiny items (5-15 cm) are
		# about a pixel at 50 m, so they stop there on Medium (60 m before) and at 35 m on Low; the
		# paper carpet keeps its 90 m (60 m on Low). `--no-litter-range`: the old 60 / 90 m.
		var ql: int = clampi(Settings.quality, 0, 3)
		mmi.visibility_range_end = ITEM_RANGE[ql] if not mm.use_colors else CARPET_RANGE[ql]
		if DevHooks.has("no-litter-range"):
			mmi.visibility_range_end = 90.0 if mm.use_colors else 60.0
		mmi.visibility_range_end_margin = 4.0
		if mm.use_colors:
			mmi.material_override = _litter_material() if _art else _carpet()
		elif _item_mats.has(m):
			mmi.material_override = _item_mats[m]
		node.add_child(mmi)
		mms.append(mm)
	var alive := PackedByteArray()
	alive.resize(wpos.size())
	alive.fill(1)
	_cell[c] = {"node": node, "mms": mms, "pos": wpos, "thr": thrs, "mm": mmi_of, "slot": slots,
		"alive": alive, "bins": bins, "inv": node.transform.affine_inverse(), "n": wpos.size()}


## [v1world] Terrain heights over the cell (cell-frame metres above the origin's tangent plane),
## HG_N x HG_N samples spanning +-CELL_R.
func _height_grid(dir: Vector3, f: Basis, origin: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(HG_N * HG_N)
	var step: float = CELL_R * 2.0 / float(HG_N - 1)
	for j: int in HG_N:
		for i: int in HG_N:
			var lx: float = -CELL_R + i * step
			var lz: float = -CELL_R + j * step
			var d: Vector3 = (dir + (f.x * lx + f.z * lz) / terrain.R).normalized()
			out[j * HG_N + i] = (terrain.ground(d) - origin).dot(f.y)
	return out


## Only the bank uses this output. Reuse it for a whole cell and keep
## the original scalar height at full precision for the scoop and drift.
class BankSeat:
	var basis := Basis.IDENTITY


static func _grid_h(hg: PackedFloat32Array, lx: float, lz: float, bank: BankSeat = null) -> float:
	var step: float = CELL_R * 2.0 / float(HG_N - 1)
	var u: float = clampf((lx + CELL_R) / step, 0.0, HG_N - 1.001)
	var v: float = clampf((lz + CELL_R) / step, 0.0, HG_N - 1.001)
	var i: int = int(u)
	var j: int = int(v)
	var fu: float = u - i
	var fv: float = v - j
	var k := j * HG_N + i
	var a0 := hg[k]
	var a1 := hg[k + 1]
	var b0 := hg[k + HG_N]
	var b1 := hg[k + HG_N + 1]
	var a := lerpf(a0, a1, fu)
	var b := lerpf(b0, b1, fu)
	if bank != null:
		# The four heights also give both slopes. Rotate the entire pose,
		# including a rolled tin. Ignore the globe's slight curvature.
		var dx := lerpf(a1 - a0, b1 - b0, fv)
		var dz := b - a
		if dx * dx + dz * dz < 0.0001 * step * step:
			bank.basis = Basis.IDENTITY
		else:
			bank.basis = Basis(Quaternion(Vector3.UP, Vector3(-dx, step, -dz).normalized()))
	return lerpf(a, b, fv)


func _carpet() -> StandardMaterial3D:
	if _carpet_mat:
		return _carpet_mat
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.albedo_texture = AssetLib.tex("dirty_concrete", "diff")
	mat.albedo_color = Color(1.35, 1.35, 1.35)  # [v1world] was 1.7: under the globe's open sun the sheets read as white confetti
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.normal_enabled = true  # [v1world] the flat carpet's crinkle
	mat.normal_texture = AssetLib.tex("rubble", "nor_gl")
	mat.normal_scale = 0.4
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 3.0
	_carpet_mat = mat
	return mat


## Only Lumi's scoop sets the origin of the next finishing wave.
func sweep(pos: Vector3, radius: float) -> int:
	if grid == null:
		return 0
	_sweep_pos = pos
	_sweep_at = _now()
	return sweep_lane(pos, pos, radius)


## Both ends of a worker's short pass lie in the same hex. Visit its
## overlapping bins once and pull each scrap towards the nearest brush point.
func sweep_lane(start: Vector3, pos: Vector3, radius: float) -> int:
	if grid == null or _cell.is_empty():
		return 0
	var n := 0
	var r2 := radius * radius
	var lane := start != pos
	var reach := radius + start.distance_to(pos) * 0.5
	var c0: int = grid.cell_at(pos)
	var batch: Dictionary = {}
	for c: int in grid.cells_around(c0, 1):
		if not _cell.has(c):
			continue
		var cd: Dictionary = _cell[c]
		var inv: Transform3D = cd["inv"]
		var lp := inv * pos
		var first := inv * start if lane else lp
		var mid := (first + lp) * 0.5
		if absf(mid.y) > reach + 3.0 or Vector2(mid.x, mid.z).length() > CELL_R + reach + 1.0:
			continue
		var bins: Dictionary = cd["bins"]
		var wpos: PackedVector3Array = cd["pos"]
		var alive: PackedByteArray = cd["alive"]
		var b0 := Vector2i(floori((minf(first.x, lp.x) - radius) / BIN_M), floori((minf(first.z, lp.z) - radius) / BIN_M))
		var b1 := Vector2i(floori((maxf(first.x, lp.x) + radius) / BIN_M), floori((maxf(first.z, lp.z) + radius) / BIN_M))
		for bz: int in range(b0.y, b1.y + 1):
			for bx: int in range(b0.x, b1.x + 1):
				var key := Vector2i(bx, bz)
				if not bins.has(key):
					continue
				for i: int in bins[key]:
					if alive[i] == 0:
						continue
					var mouth := Geometry3D.get_closest_point_to_segment(wpos[i], start, pos) if lane else pos
					if wpos[i].distance_squared_to(mouth) <= r2:
						_hide(cd, i, SCOOP_S, inv * mouth if lane else lp, batch)
						alive[i] = 0
						n += 1
	return n


## Takes piece i off the cell's books at once; draws it shrinking over dur seconds (0: gone now),
## drawn toward mouth (cell frame) when one is given.
## Pieces hidden in one call share one fade per MultiMesh through batch (MultiMesh -> fade).
func _hide(cd: Dictionary, i: int, dur: float = 0.0, mouth: Vector3 = Vector3.INF, batch: Dictionary = {}) -> void:
	var alive: PackedByteArray = cd["alive"]
	alive[i] = 0
	cd["alive"] = alive
	cd["n"] = int(cd["n"]) - 1
	var mm: MultiMesh = (cd["mms"] as Array)[(cd["mm"] as PackedInt32Array)[i]]
	var slot: int = (cd["slot"] as PackedInt32Array)[i]
	if dur <= 0.0 or not _animate() or not (cd["node"] as Node3D).is_visible_in_tree():
		_set_xf(mm, slot, _hidden())
		return
	var xf: Transform3D = _get_xf(mm, slot)
	var to: Vector3 = xf.origin
	if mouth != Vector3.INF:
		to = xf.origin.lerp(mouth, SCOOP_PULL)
	var f: Dictionary = batch.get(mm, {})
	if f.is_empty():
		f = {"mm": mm, "slots": PackedInt32Array(), "xfs": [], "to": PackedVector3Array(),
			"paper": mouth != Vector3.INF and mm.use_colors,
			"delay": PackedFloat32Array(), "dur": dur, "t": 0.0, "lo": 0, "hi": 0, "node": null}
		batch[mm] = f
		_fades.append(f)
	_fade_add(f, slot, xf, to, 0.0)


## [junk3] A cell came clean: its last pieces shrink and settle in a wave from where the last
## sweep was (or its middle), then the node goes.
func _drain(cd: Dictionary) -> void:
	var node: Node3D = cd["node"]
	var inv: Transform3D = cd["inv"]
	var origin := Vector3.ZERO
	if _now() - _sweep_at < LAST_SWEEP_S and _sweep_pos != Vector3.INF:
		var lp: Vector3 = inv * _sweep_pos
		if Vector2(lp.x, lp.z).length() < CELL_R + 4.0:
			origin = Vector3(lp.x, 0.0, lp.z)
	var alive: PackedByteArray = cd["alive"]
	var mmi: PackedInt32Array = cd["mm"]
	var slots: PackedInt32Array = cd["slot"]
	var mms: Array = cd["mms"]
	var per: Array = []  # per mesh: [[delay, slot], ...]
	per.resize(mms.size())
	for m: int in mms.size():
		per[m] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = node.get_instance_id()
	for i: int in alive.size():
		if alive[i] != 1:
			continue
		var m: int = mmi[i]
		var xf: Transform3D = _get_xf((mms[m] as MultiMesh), slots[i])
		var d: float = Vector2(xf.origin.x - origin.x, xf.origin.z - origin.z).length()
		(per[m] as Array).append([d / WAVE_MPS + rng.randf_range(0.0, 0.12), slots[i]])
	var longest: float = 0.0
	for m: int in mms.size():
		var list: Array = per[m]
		if list.is_empty():
			continue
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var mm: MultiMesh = mms[m]
		var f := {"mm": mm, "slots": PackedInt32Array(), "xfs": [], "to": PackedVector3Array(),
			"delay": PackedFloat32Array(), "dur": DRAIN_S, "t": 0.0, "lo": 0, "hi": 0, "node": null}
		for e: Array in list:
			var xf: Transform3D = _get_xf(mm, e[1])
			_fade_add(f, e[1], xf, xf.origin - xf.basis.y.normalized() * DRAIN_SINK, e[0])
		longest = maxf(longest, float(list[-1][0]))
		_fades.append(f)
	if DevHooks.has("litter-frames") and _cap_left == 0:  # dev: the drain as a frame sequence
		_cap_left = int(DevHooks.get_f("litter-frames-n", 24.0))
	# one more entry that only frees the node once the last piece is down
	_fades.append({"mm": null, "slots": PackedInt32Array(), "xfs": [], "to": PackedVector3Array(),
		"delay": PackedFloat32Array(), "dur": longest + DRAIN_S, "t": 0.0, "lo": 0, "hi": 0, "node": node})


## Packed arrays are values: append to a copy and put it back.
static func _fade_add(f: Dictionary, slot: int, xf: Transform3D, to: Vector3, delay: float) -> void:
	var sl: PackedInt32Array = f["slots"]
	sl.append(slot)
	f["slots"] = sl
	(f["xfs"] as Array).append(xf)
	var tp: PackedVector3Array = f["to"]
	tp.append(to)
	f["to"] = tp
	var dl: PackedFloat32Array = f["delay"]
	dl.append(delay)
	f["delay"] = dl


func _step_fades(delta: float) -> void:
	var k: int = 0
	while k < _fades.size():
		var f: Dictionary = _fades[k]
		var t: float = float(f["t"]) + delta
		f["t"] = t
		var mm: MultiMesh = f["mm"]
		var dur: float = f["dur"]
		var done: bool
		if mm == null:
			done = t >= dur
		else:
			var slots: PackedInt32Array = f["slots"]
			var delay: PackedFloat32Array = f["delay"]
			var xfs: Array = f["xfs"]
			var to: PackedVector3Array = f["to"]
			var paper: bool = f.get("paper", false)
			var hi: int = f["hi"]
			while hi < slots.size() and delay[hi] <= t:
				hi += 1
			var lo: int = f["lo"]
			for j: int in range(lo, hi):
				var u: float = clampf((t - delay[j]) / dur, 0.0, 1.0)
				if u >= 1.0:
					_set_xf(mm, slots[j], _hidden())
					if j == lo:
						lo += 1
					continue
				var xf: Transform3D = xfs[j]
				if paper:
					_set_xf(mm, slots[j], swept_sheet(xf, to[j], u))
					continue
				var e: float = u * u * (3.0 - 2.0 * u)
				_set_xf(mm, slots[j], Transform3D(xf.basis.scaled(Vector3.ONE * (1.0 - e)),
					xf.origin.lerp(to[j], e)))
			f["lo"] = lo
			f["hi"] = hi
			done = lo >= slots.size()
		if done:
			var node: Node = f["node"]
			if node != null and is_instance_valid(node):
				node.queue_free()
			_fades.remove_at(k)
		else:
			k += 1


## The drawn transform of a piece (a seam: the headless renderer does not keep MultiMesh buffers).
func _get_xf(mm: MultiMesh, slot: int) -> Transform3D:
	return mm.get_instance_transform(slot)


func _set_xf(mm: MultiMesh, slot: int, xf: Transform3D) -> void:
	mm.set_instance_transform(slot, xf)


func _animate() -> bool:
	return not Settings.reduced_motion and is_inside_tree()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Thins a cell's litter as it gets cleaner; a clean cell (or a hub cell) has none.
func refresh_hex(hid: int) -> void:
	if not _cell.has(hid):
		return
	if not cells.is_dirty(hid) or sfield.hex_clean[hid] == 1:
		_drop(hid, true)
		return
	var lim: float = sfield.removed_fraction(hid) * 0.9
	var cd: Dictionary = _cell[hid]
	var thr: PackedFloat32Array = cd["thr"]
	var alive: PackedByteArray = cd["alive"]
	var batch: Dictionary = {}
	for i: int in thr.size():
		if alive[i] == 1 and thr[i] < lim:
			_hide(cd, i, THIN_S, Vector3.INF, batch)
			alive = cd["alive"]


func _hidden() -> Transform3D:
	return Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)


## Pieces currently laid (for checks).
func piece_count() -> int:
	var n: int = 0
	for c: int in _cell:
		n += int(_cell[c]["n"])
	return n
