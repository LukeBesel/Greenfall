class_name SphereJunkView
extends FieldView
## [orbit] Phase A: draws SphereField's scoopable pieces in the near ring (one MultiMesh per
## model) and answers the FieldView calls Patch makes (piece_transform, piece_mesh, move_piece,
## hide_piece, set_focus_hex, refresh_hex). Phase B moves JunkLOD (near/far buffers) onto this.
## [orbB] A FieldView subclass, so it is the slice's `view` on the globe (scenes/slice_orbit.gd).
## The flat ground/mound/landmark machinery of FieldView is never built; the calls other systems
## make on it are answered here (no-ops where the globe's ground reads SphereCells instead).

var sfield: SphereField
var stats: Dictionary = {}
var quality: int = 1
var near_radius: float = 32.0   # full meshes inside this (metres to the cell centre), JunkLod's presets
var heavy_radius: float = 16.0  # heavy models (stalled importer LODs) switch closer
var budget: int = 600           # [orbB] pieces shown/hidden per frame when the ring moves
const PUMP_US: int = 2500       # [v5load] and at most this much time a frame
var piles := TrashPileView.new()
var solids := JunkSolids.new()  # big loose junk is solid near Lumi
var _cell_props: Dictionary = {}   # [orbB] cell -> Node3D (its landmark)
# [orbB] JunkLOD on the globe (planet/junk_lod.gd's scheme, for a growing piece set): per model a
# NEAR MultiMesh (the flat game's junk mesh) and a FAR one (JunkLod.far_mesh), instances packed
# at the front and drawn with visible_instance_count. A cell's band follows its distance to the
# camera with hysteresis; ring changes are applied under a per-frame piece budget.
var _groups: Dictionary = {}       # model -> group index
var _g_model: Array[String] = []
var _g_look: Array[String] = []    # [art3] group -> look id ("" = the model's own scan), JunkLooks
var _g_drop := PackedFloat32Array()  # [art3] group -> how far a lying piece of it is drawn lower (scale-1 metres)
var _g_flat := PackedByteArray()   # [art3] group -> 1: a lying piece is drawn flat on its base
var _sacks: Dictionary = {}       # group -> near bounds, same seat in both bands
var _g_heavy := PackedByteArray()
var _g_mm: Array[MultiMesh] = []   # 2 per group: [near, far]
## What is drawn: BUFS a group, [near, far, and the far band's three other quarters]. One far batch a
## model lay all round Lumi, so what was behind the camera was drawn with the rest. The far band is
## cut in four by two of the world's axes through the camera, and the engine leaves out the quarters
## out of sight. A cell that Lumi walked past changes its quarter a little later (update_bands).
const BUFS: int = 5
const QUARTER_SLACK_M: float = 6.0  # a cell this near to a cut keeps its quarter
const TURNS: int = 4                # cells that change their quarter in one update_bands, at most
var _b_mm: Array[MultiMesh] = []
var _b_mmi: Array[MultiMeshInstance3D] = []
var _quarters: bool = true
var _cut_a: int = 0                 # the two axes of the cuts: those that lie flattest here
var _cut_b: int = 2
var _turning: bool = false          # cells are left that wait for their turn
var _side: Dictionary = {}          # shown cell -> its quarter, 0-3
var _quart := PackedByteArray()     # pid -> the quarter it is drawn in while it is far
var _g_cast: Dictionary = {}       # group -> MultiMeshInstance3D: the near pieces again as light meshes that only cast shadows
var _b_pids: Array[PackedInt32Array] = []
var _where := PackedByteArray()    # pid -> 0 hidden, 1 near, 2 far
var _slot := PackedInt32Array()    # pid -> index in its buffer
var _grp := PackedInt32Array()     # pid -> group
var _street_lift := PackedFloat32Array()  # cached visual offset in metres, INF until first draw
var _lay := PackedVector3Array()   # a loose piece's ground as drawn: its slope (ZERO: as good as flat), x INF until first draw
var _lay_up := PackedFloat32Array()  # and how much higher than its seat it is drawn for it (m)
var _fans: Dictionary = {}         # cell -> its ground as drawn (_fan)
var _streets: Dictionary = {}      # cell -> flat town and built walkways
var _reseat: Array[int] = []       # visible cells that predated a streamed town
var _band: Dictionary = {}         # shown cell -> 2 heavy band, 1 near, 0 far
var _shown_cells: Dictionary = {}  # cell -> true once its pieces are in buffers
var _queue: Array = []             # pending [cell, show?]
var _near := PackedInt32Array()
var _t: float = 0.0
var _last_cam := Vector3(INF, INF, INF)
var _far_todo: Array[int] = []  # groups whose far mesh is still the near one (built one per frame)
## [junk2] A heavy piece goes in bites (SphereField.bite): each bite now shows. The piece on the
## ground gets smaller (down to 1 - WEAR_SHRINK of its size just before the last bite), settles
## with a short dip, and what flies to Lumi is a chunk off its top, not the whole piece again.
const WEAR_SHRINK: float = 0.4
const JOLT_S: float = 0.28
const JOLT_DIP: float = 0.07
## [junk2] Swept leftovers (a cell reaching 95%) sink into the ground one after another.
const SINK_S: float = 0.4
const SINK_SPREAD_S: float = 0.5
var _vol0 := PackedFloat32Array()  # pid -> its volume when first drawn (0 = not drawn yet)
var _worn := PackedFloat32Array()  # pid -> share of it taken, as drawn (0 = whole)
var _jolts: Dictionary = {}        # pid -> seconds of the dip left
var _sinks: Dictionary = {}        # pid -> seconds since swept (negative: waiting its turn)
## Pieces rolling down a heap after one under them was taken: pid -> [where it lay, seconds, how long].
const ROLL_S: float = 0.36
const ROLL_AGAIN_S: float = 0.16
var _rolls: Dictionary = {}

## [planet-looks] The planet's junk coat (PlanetLook.junk_coat: dust, frost, salt, rust): rgb and
## amount in alpha. Alpha 0 (Verdance) adds nothing; otherwise one overlay on every junk MultiMesh.
var coat := Color(1, 1, 1, 0)
var _coat_mat: ShaderMaterial
const COAT_SHADER := "res://planet/orbit/junk_coat.gdshader"


func _coat_material() -> ShaderMaterial:
	if coat.a <= 0.0:
		return null
	if _coat_mat == null:
		_coat_mat = ShaderMaterial.new()
		_coat_mat.shader = load(COAT_SHADER)
		_coat_mat.set_shader_parameter("coat", Color(coat.r, coat.g, coat.b))
		_coat_mat.set_shader_parameter("amount", coat.a)
	return _coat_mat


func setup(p_field: HexField) -> void:
	field = p_field
	sfield = p_field as SphereField
	if sfield and not sfield.hex_swept.is_connected(_on_swept):  # [v2feel] 95% clean sweeps the rest
		sfield.hex_swept.connect(_on_swept)
	if sfield and not sfield.landmark_cleared.is_connected(_on_landmark_cleared):  # Codex audit #11
		sfield.landmark_cleared.connect(_on_landmark_cleared)
	quality = clampi(Settings.quality, 0, 3)
	near_radius = JunkLod.NEAR_RADIUS[quality]
	heavy_radius = JunkLod.HEAVY_RADIUS[quality]
	if piles.get_parent() == null:
		piles.name = "Piles"
		add_child(piles)
		piles.setup(sfield, quality)
		solids.setup(self)
		add_child(solids)
	if sfield:
		sfield.heap_settle = settle_pile
		if DevHooks.has("pile-shots"):
			add_child(load("res://tools/pile_shots.gd").new())
		if DevHooks.has("pile-walk"):
			add_child(load("res://tools/pile_walk.gd").new())
	_quarters = not DevHooks.has("no-junk-quarters")
	if DevHooks.has("no-junk-lod"):
		near_radius = 1e9
		heavy_radius = 1e9


func _process(delta: float) -> void:
	var h: int = Hitch.t()
	_pump(budget, PUMP_US)
	Hitch.mark("junk pump", h)
	if not _settle_todo.is_empty() or not _settle_jobs.is_empty():
		h = Hitch.t()
		settle_shown()
		Hitch.mark("junk heap settle", h)
	if not _read_todo.is_empty():
		h = Hitch.t()
		_read_shapes()
		Hitch.mark("junk heap shapes", h)
	if not _far_todo.is_empty():
		h = Hitch.t()
		_build_far(_far_todo.pop_front())
		Hitch.mark("junk far mesh", h)
	if not _jolts.is_empty() or not _sinks.is_empty() or not _rolls.is_empty():
		_animate_pieces(delta)
	_t -= delta
	if _t <= 0.0:
		_t = JunkLod.UPDATE_EVERY
		var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:
			update_bands(cam.global_position)


## [art3] look: the piece's look (JunkLooks.pick): "" draws the model's scan, "<model>#k" a piece of
## the junk kit fitted into the model's box. One group (two MultiMeshes) per look.
func _group_for(model: String, vol: float, look: String = "") -> int:
	var gkey: String = look if look != "" else model
	if _groups.has(gkey):
		return _groups[gkey]
	var g: int = _g_model.size()
	_groups[gkey] = g
	_g_model.append(model)
	var has: bool = model != "" and AssetLib.has_mesh(model)  # [planet-looks] procedural models too
	var kit_mesh: Mesh = JunkLooks.look_mesh(look, 0) if look != "" and has else null
	if kit_mesh == null:
		look = ""
	_g_look.append(look)
	_g_drop.append(JunkLooks.lie_drop(look) if look != "" else 0.0)
	_g_flat.append(1 if look != "" and JunkLooks.is_flat(look) else 0)
	var near_mesh: Mesh = kit_mesh
	if near_mesh == null and has:
		near_mesh = JunkLooks.dressed(AssetLib.model_mesh_lite(model, [320, 500, 700, 700][quality]), model)
	if near_mesh == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.4, 0.4)
		near_mesh = bm
	if model == "trashbag" and has and JunkLooks.enabled():
		_sacks[g] = near_mesh.get_aabb()
	var heavy: bool = JunkLod._tris(near_mesh) > JunkLod.HEAVY_TRIS if has and kit_mesh == null else false
	_g_heavy.append(1 if heavy else 0)
	var far_mesh: Mesh = near_mesh  # until _process builds the light one (JunkLod.far_mesh is slow)
	if has:
		_far_todo.append(g)
	for k: int in BUFS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = near_mesh if k == 0 else far_mesh
		mm.instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Junk_%s%s" % [gkey.replace("#", "_"), "" if k == 0 else ("_far" if k == 1 else "_%d_far" % k)]
		mmi.multimesh = mm
		mmi.extra_cull_margin = 4.0
		mmi.material_overlay = _coat_material()  # [planet-looks] null on Verdance
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = false
		add_child(mmi)
		if k < 2:
			_g_mm.append(mm)
		_b_mm.append(mm)
		_b_mmi.append(mmi)
		_b_pids.append(PackedInt32Array())
	if vol >= 1.2:
		var cast := InstancePool.caster(_g_mm[g * 2 + 1].mesh)
		add_child(cast)
		_g_cast[g] = cast
	return g


func _grow_pid_arrays() -> void:
	var n: int = sfield.piece_pos.size()
	if _where.size() < n:
		var old: int = _where.size()
		_where.resize(n)
		_slot.resize(n)
		_grp.resize(n)
		_quart.resize(n)
		_street_lift.resize(n)
		_lay.resize(n)
		_lay_up.resize(n)
		_vol0.resize(n)
		_worn.resize(n)
		for pid: int in range(old, n):
			_grp[pid] = -1


## Streets sit 20–30 mm above the flat terrain. Use the same surface as the
## loose paper on the sound parts of the road. Keep just a snapshot of
## the street grid so a streamed town can leave without dangling references.
func town_built(_index: int, prefab: SitePrefab) -> void:
	if not prefab.content or not prefab.site.has("cells"):
		return
	for child: Node in prefab.content.get_children():
		var town := child as VerdanceSite
		if town == null or town.layout == null:
			continue
		var street := SphereLitter.street_grid(town)
		var ids: PackedInt32Array = prefab.site["cells"]
		_set_street(ids, street, true)
		town.tree_exiting.connect(_set_street.bind(ids, street, false), CONNECT_ONE_SHOT)


func _set_street(ids: PackedInt32Array, street: Dictionary, adding: bool) -> void:
	for c: int in ids:
		if adding:
			_streets[c] = street
		elif is_same(_streets.get(c), street):
			_streets.erase(c)
		else:
			continue  # a replacement town is already on this pad
		_fans.erase(c)
		if _shown_cells.has(c):
			_reseat.append(c)


## The field buries loose pieces by 20 mm and the piece shaders sink them
## another 12 mm. A bottle on its side could disappear under the asphalt.
## Seat the fitted look in the pad's frame. Retain a sliver of overlap even
## for a thin keyboard. Never raise a heap, floater or a piece on a slope.
func _street_offset(pid: int, g: int, xf: Transform3D) -> float:
	var c := sfield.piece_hex[pid]
	if sfield.hex_water[c] != 0 or sfield.piece_embed[pid] > 0.0:
		return 0.0
	var street: Dictionary = _streets[c]
	var local: Transform3D = street["inv"] * xf
	var radius: float = street["radius"]
	# The final road quads break into holes and then give way to the slope.
	var solid := maxf(0.0, radius - 16.0)
	if local.origin.length_squared() > solid * solid:
		return 0.0
	var h := SphereLitter._street(local.origin, radius, street["blocks"]).x
	if h <= 0.0:
		return 0.0
	var drawn: AABB = local * _g_mm[g * 2].mesh.get_aabb()
	# Scanned LODs can drop a support point (35 mm on the TV's feet).
	# Fitted kits hold their silhouette much closer across both bands.
	var overlap := JunkLooks.street_overlap(_g_look[g], drawn.size.y)
	if _g_look[g] == "":
		overlap = clampf(drawn.size.y * 0.15, 0.002, 0.046)
	var sink := 0.012 if JunkLooks.enabled() else 0.0
	return clampf(h + sink - overlap - drawn.position.y, 0.0, 0.12)


const LAY_MAX_M: float = 0.15    # a piece further than this from the drawn ground does not lie on it
const SUNK_M: float = 0.032      # the field's 20 mm and the shaders' 12
const SUNK_SHARE: float = 0.35   # of its own height: the most of a thin thing that is under


## The field seats a loose piece on the terrain's height, upright. The ground is drawn as triangles
## of about five metres, up to 5 cm off that, and on a slope: a can hung over it, a wide box showed
## air under one side, a keyboard lay wholly under. So it is drawn on the triangle under it,
## leaning with it, and a thin thing keeps most of itself in sight. Worked out once a piece.
func _lie(pid: int, g: int, xf: Transform3D) -> void:
	_lay[pid] = Vector3.ZERO
	_lay_up[pid] = 0.0
	var c: int = sfield.piece_hex[pid]
	if sfield.hex_water[c] != 0 or sfield.piece_embed[pid] > 0.0 or _street_lift[pid] > 0.0:
		return
	var d: Vector3 = xf.origin.normalized()
	var ground: Plane = _face_under(c, d)
	if ground.normal == Vector3.ZERO:
		return
	var up: float = ground.d / ground.normal.dot(d) - (sfield.piece_pos[pid].length() - sfield.piece_lift[pid])
	if absf(up) > LAY_MAX_M:  # carried, thrown or on something else: not lying on the ground
		return
	var tall: float = (xf.basis.transposed() * d).abs().dot(_g_mm[g * 2].mesh.get_aabb().size)
	_lay_up[pid] = up + maxf(0.0, SUNK_M - SUNK_SHARE * tall)
	if ground.normal.dot(d) < 0.9998:
		_lay[pid] = ground.normal


## The triangle of the ground (SphereChunkJob, LOD 0) that direction `d` of cell `c` goes through.
func _face_under(c: int, d: Vector3) -> Plane:
	var grid: SphereGrid = sfield.grid
	var fan: PackedVector3Array = _fans.get(c, PackedVector3Array())
	if fan.is_empty():
		if _fans.size() > 600:
			_fans.clear()
		fan = _fan(c)
		_fans[c] = fan
	var ctr: Vector3 = grid.centers[c]
	var k: int = grid.nbr_count[c]
	for i: int in k:
		var j: int = (i + 1) % k
		var w: Vector3 = Basis(ctr, grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + i]], grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + j]]).inverse() * d
		if w.x < -0.001 or w.y < -0.001 or w.z < -0.001:
			continue
		var half: float = (w.x + w.y + w.z) * 0.5
		var s0: Vector3 = fan[1 + i]
		var s1: Vector3 = fan[1 + j]
		var e: Vector3 = fan[1 + k * 2 + i]
		var p: Plane
		if w.x > half:
			p = Plane(fan[0], s0, s1)
		elif w.y > half:
			p = Plane(s0, fan[1 + k + i], e)
		elif w.z > half:
			p = Plane(s1, e, fan[1 + k + j])
		else:
			p = Plane(s0, e, s1)
		return p if p.normal.dot(d) > 0.0 else -p
	return Plane(Vector3.ZERO, 0.0)


## A cell's ground points: middle, half way to each corner, corners, middle of each edge.
func _fan(c: int) -> PackedVector3Array:
	var grid: SphereGrid = sfield.grid
	var ctr: Vector3 = grid.centers[c]
	var k: int = grid.nbr_count[c]
	var out := PackedVector3Array()
	out.resize(1 + k * 3)
	out[0] = sfield.terrain.ground(ctr)
	for i: int in k:
		var a: Vector3 = grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + i]]
		var b: Vector3 = grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + (i + 1) % k]]
		out[1 + i] = sfield.terrain.ground(ctr + a)
		out[1 + k + i] = sfield.terrain.ground(a)
		out[1 + k * 2 + i] = sfield.terrain.ground(a + b)
	return out


## [art3] Where a piece is DRAWN: its own transform, except a lying piece of a kit look, which is
## set down on the ground (the kit piece is not as deep as the model it stands in for) and, for a
## flat look (keyboard, paper), laid on its base again. The piece itself (SphereField) is untouched.
func _xf(pid: int, still: bool = false) -> Transform3D:
	var xf: Transform3D = sfield.piece_xf[pid]
	var g: int = _grp[pid] if pid < _grp.size() else -1
	if g < 0:
		return xf
	if _g_look[g] != "" and sfield.piece_pose[pid] != 0:
		if _g_flat[g] == 1:
			xf.basis = xf.basis * Basis(Vector3.RIGHT, -PI * 0.5)
		if _g_drop[g] != 0.0:
			xf.origin -= xf.origin.normalized() * (_g_drop[g] * xf.basis.x.length())
	if _sacks.has(g) and sfield.piece_pose[pid] == 0:
		xf = JunkLooks.sack_pose(xf, _sacks[g])
	var lift := _street_lift[pid]
	if lift == INF:
		lift = _street_offset(pid, g, xf)
		_street_lift[pid] = lift
	if lift > 0.0:
		xf.origin += xf.origin.normalized() * lift
	if _lay[pid].x == INF:
		_lie(pid, g, xf)
	if _lay_up[pid] != 0.0:
		xf.origin += xf.origin.normalized() * _lay_up[pid]
	if _lay[pid] != Vector3.ZERO:  # leans about the point it stands on
		var u: Vector3 = xf.origin.normalized()
		var over: float = xf.origin.length() - (sfield.piece_pos[pid].length() - sfield.piece_lift[pid]) - _lay_up[pid]
		var turn := Basis(Quaternion(u, _lay[pid]))
		xf = Transform3D(turn * xf.basis, xf.origin + (_lay[pid] - u) * over)
	if still:  # where it lies, without the tumble, dip or sinking it may be showing
		var w: float = 1.0 - WEAR_SHRINK * _worn[pid]
		return xf if w == 1.0 else _scaled_on_ground(xf, g, w, false)
	if _rolls.has(pid):
		xf = _rolling(xf, _rolls[pid])
	var k: float = _draw_scale(pid)
	return xf if k == 1.0 else _scaled_on_ground(xf, g, k, false)


## [pile-fix] A heap's pieces set down on each other by the meshes they are drawn with (HeapSettle).
## Empty where the heap is not shown: the field then stacks it by discs (TrashPiles.stack).
func settle_pile(p: TrashPiles.Pile, on: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not _shapes_ready(p):
		return out
	HeapSettle.clear(p)
	var n: int = p.pids.size()
	out.resize(n)
	for i: int in n:
		if on[i] == 1:
			var s: HeapSettle.Shape = p.shapes[i]
			out[i] = HeapSettle.drop(p, s) - s.base
	return out


## Reads the drawn shape of every piece of heap `p` that has none yet (new, or bitten smaller).
## False where the heap is not drawn, or where it is not through by `until_us` (0 = no limit).
func _shapes_ready(p: TrashPiles.Pile, until_us: int = 0) -> bool:
	if not _shown_cells.has(p.cell):
		return false
	var n: int = p.pids.size()
	if p.shapes.size() != n:
		if p.ex_n == 0 or not p.shapes.is_empty():
			HeapSettle.size(p)  # one seen before keeps its map, so nothing in it moves
		p.shapes = []
		p.shapes.resize(n)
	var fi: Basis = SphereGrid.frame(sfield.grid.centers[p.cell]).inverse()
	for i: int in n:
		var pid: int = p.pids[i]
		if p.shapes[i] != null or sfield.piece_alive[pid] == 0 or sfield.pile_of(pid) != p:
			continue
		if pid >= _grp.size() or _grp[pid] < 0:
			return false  # not all of it has its mesh yet
		if until_us > 0 and Time.get_ticks_usec() >= until_us:
			_read_more = true
			return false
		var xf: Transform3D = _xf(pid, true)
		var s: HeapSettle.Shape = HeapSettle.shape(p.ex_n, p.ex_half, _in_heap(p, fi, xf), HeapSettle.profile(_g_mm[_grp[pid] * 2].mesh, HeapSettle.lying_axis(fi * xf.basis)))
		s.base = _heap_base(pid, xf)
		p.shapes[i] = s
	return true


const READ_US: int = 800  # of a frame, for reading the shapes of heaps he comes back to
var _read_todo: Array[int] = []
var _read_more: bool = false


## Heaps out of sight let their shapes go. A cell he comes near again has them read a little a frame,
## so that taking its first piece costs no more than any other; then what crews took is stacked.
func _read_shapes(all: bool = false) -> void:
	var until: int = 0 if all else Time.get_ticks_usec() + READ_US
	while not _read_todo.is_empty():
		var c: int = _read_todo[0]
		if _shown_cells.has(c):
			for p: TrashPiles.Pile in sfield.piles_of(c):
				_read_more = false
				if p.spread and not _shapes_ready(p, until) and _read_more:
					return
			if sfield.piles_dirty(c):
				for pid: int in sfield.resettle(c):
					_set_xf(pid)
				piles.refresh(c)
		_read_todo.remove_at(0)


func _read_soon(c: int) -> void:
	if not _read_todo.has(c) and not (sfield.hex_piles[c] as Array).is_empty():
		_read_todo.append(c)


## Where a piece drawn at `xf` lies in its heap's frame (fi: the inverse of its cell's frame).
func _in_heap(p: TrashPiles.Pile, fi: Basis, xf: Transform3D) -> Transform3D:
	var l: Vector2 = sfield.cell_local(p.cell, xf.origin) - Vector2(p.shape.x, p.shape.y)
	return Transform3D(fi * xf.basis, Vector3(l.x, 0.0, l.y))


## A piece's drawn origin over the ground under it when the field holds it at height 0.
func _heap_base(pid: int, xf: Transform3D) -> float:
	return xf.origin.length() - (sfield.piece_pos[pid].length() - sfield.piece_lift[pid])


## The heaps of the cells shown since the last call are set down by their drawn shapes. The work
## for a heap not seen before is done on worker threads; this hands cells out (the nearest first,
## `most` under way at once) and takes in what is ready, one cell a call in play. all = every
## waiting cell, here and now.
func settle_shown(all: bool = false, most: int = SETTLE_JOBS) -> void:
	var one: bool = not all and most == SETTLE_JOBS  # in play: a cell a call
	for j: HeapSettle.Job in _settle_jobs.duplicate():
		if all or j.done():
			_settle_jobs.erase(j)
			j.wait()
			_take_job(j)
			if one:
				return
	while not _settle_todo.is_empty() and (all or _settle_jobs.size() < most):
		var at: int = _settle_todo.size() - 1
		if not all:  # the nearest first: it is the one looked at
			for k: int in _settle_todo.size():
				if sfield.hex_center(_settle_todo[k]).distance_squared_to(_last_cam) < sfield.hex_center(_settle_todo[at]).distance_squared_to(_last_cam):
					at = k
		var c: int = _settle_todo[at]
		_settle_todo.remove_at(at)
		if not _shown_cells.has(c):
			continue
		var job: HeapSettle.Job = _heap_job(c)
		if job.parts.is_empty() or all:
			job.run()
			_take_job(job)
		else:
			job.start(BuildBudget.active())
			_settle_jobs.append(job)
		if one:
			return
	if all:
		_read_shapes(true)


## What a worker needs to set down the cell's heaps that were not seen before (none: no parts).
func _heap_job(c: int) -> HeapSettle.Job:
	var job := HeapSettle.Job.new()
	job.cell = c
	var ctr: Vector3 = sfield.grid.centers[c]
	var fi: Basis = SphereGrid.frame(ctr).inverse()
	for p: TrashPiles.Pile in sfield.piles_of(c):
		if p.spread or p.pids.is_empty():
			continue
		HeapSettle.size(p)
		var n: int = p.pids.size()
		var part := HeapSettle.Part.new()
		part.heap = p
		part.copy.pids = p.pids
		part.copy.at = p.at
		part.copy.foot = p.foot
		part.copy.ex_n = p.ex_n
		part.copy.ex_half = p.ex_half
		part.slide = float(TrashPiles.data().get("slide", 0.5))
		part.limit = minf(p.shape.z, p.ex_half - 0.3)
		part.profs.resize(n)
		part.xfs.resize(n)
		part.bases.resize(n)
		part.worn.resize(n)
		for i: int in n:
			var pid: int = p.pids[i]
			if sfield.piece_alive[pid] == 0 or sfield.pile_of(pid) != p or pid >= _grp.size() or _grp[pid] < 0:
				continue
			var xf: Transform3D = _xf(pid, true)
			var at: Vector3 = fi * (xf.origin.normalized() - ctr) * sfield.grid.radius_m
			part.xfs[i] = Transform3D(fi * xf.basis, Vector3(at.x - p.shape.x, 0.0, at.z - p.shape.y))
			part.profs[i] = HeapSettle.profile(_g_mm[_grp[pid] * 2].mesh, HeapSettle.lying_axis(part.xfs[i].basis))
			part.bases[i] = _heap_base(pid, xf)
			part.worn[i] = _worn[pid]
		job.parts.append(part)
	return job


## The heaps a job set down go to where they lie. Meanwhile Lumi may have taken or bitten pieces,
## or the cell may be out of sight again (it is handed out anew when it comes back).
func _take_job(job: HeapSettle.Job) -> void:
	var c: int = job.cell
	if not _shown_cells.has(c):
		return
	var here: Array[TrashPiles.Pile] = sfield.piles_of(c)
	var again: bool = false
	for part: HeapSettle.Part in job.parts:
		var p: TrashPiles.Pile = part.heap
		if p.spread or not here.has(p):
			continue
		p.shapes = part.copy.shapes
		for i: int in p.pids.size():
			var pid: int = p.pids[i]
			if p.shapes[i] != null and (sfield.piece_alive[pid] == 0 or sfield.pile_of(pid) != p):
				again = true
			elif _worn[pid] != part.worn[i]:
				p.shapes[i] = null  # looked at again, smaller
				again = true
		sfield.set_down(p, part.moved, part.rests)
		p.half = part.copy.half
		p.n = part.copy.n
		p.heights = part.copy.heights
		p.top = part.copy.top
		p.outline = part.hull
	if job.parts.is_empty():  # all seen before: one that nobody touched lies as it did
		for p: TrashPiles.Pile in here:
			p.dirty = p.dirty or not p.exact  # stacked by discs while it was out of sight
		if sfield.piles_dirty(c) or int(_band.get(c, 0)) == 2:
			_read_soon(c)
	elif again or sfield.piles_dirty(c):
		sfield.restack_cell(c)
	for p: TrashPiles.Pile in here:  # all of it at once: some only moved sideways
		for pid: int in p.pids:
			_set_xf(pid)
	piles.refresh(c, true)


## Workers hold nothing of the scene, but a task that nobody waits for is never freed.
func _exit_tree() -> void:
	for j: HeapSettle.Job in _settle_jobs + _ahead.values():
		j.wait()
	_settle_jobs.clear()
	_ahead.clear()


const SETTLE_JOBS: int = 2        # cells under way at once in play
const SETTLE_JOBS_LOAD: int = 64  # and behind the loading screen, where the other cores wait
var _settle_jobs: Array[HeapSettle.Job] = []
var _settle_todo: Array[int] = []


## A piece of a heap is drawn anew (bitten smaller): what lies on it comes down with it.
func _reshape(pid: int) -> void:
	var p: TrashPiles.Pile = sfield.pile_of(pid)
	if p == null or not p.spread:
		return
	var i: int = p.pids.find(pid)
	if i >= 0:
		p.dirty = true
		if i < p.shapes.size():
			p.shapes[i] = null


## [junk2] How big a piece is drawn, times its own size: smaller with every bite taken, a short
## dip while it settles, down to nothing while a swept leftover sinks.
func _draw_scale(pid: int) -> float:
	var k: float = 1.0 - WEAR_SHRINK * _worn[pid]
	if _jolts.has(pid):
		k *= 1.0 - JOLT_DIP * sin(clampf(float(_jolts[pid]) / JOLT_S, 0.0, 1.0) * PI)
	if _sinks.has(pid):
		var u: float = clampf(float(_sinks[pid]) / SINK_S, 0.0, 1.0)
		k *= 1.0 - u * u
	return k


## A piece's transform scaled by k with its lowest point (top = false) or its highest point
## (top = true) left where it was, measured along the planet's up.
func _scaled_on_ground(xf: Transform3D, g: int, k: float, top: bool) -> Transform3D:
	var up: Vector3 = xf.origin.normalized()
	var box: AABB = _g_mm[g * 2].mesh.get_aabb()
	var edge: float = -INF if top else INF
	for c: int in 8:
		var h: float = (xf.basis * box.get_endpoint(c)).dot(up)
		edge = maxf(edge, h) if top else minf(edge, h)
	xf.origin += up * (edge * (1.0 - k))
	xf.basis = xf.basis.scaled(Vector3.ONE * k)
	return xf


## Between where a piece lay and where it comes to rest: it tips over, turns and bounces once.
func _rolling(to: Transform3D, roll: Array) -> Transform3D:
	var from: Transform3D = roll[0]
	var u: float = clampf(float(roll[1]) / float(roll[2]), 0.0, 1.0)
	if u <= 0.0:
		return from
	var up: Vector3 = to.origin.normalized()
	var way: Vector3 = to.origin - from.origin
	var side: Vector3 = up.cross(way)
	var hop: float = absf(sin(u * PI * 1.6)) * (1.0 - u) * 0.22
	var basis := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), u)).scaled_local(to.basis.get_scale())
	if side.length_squared() > 0.0001:
		basis = Basis(side.normalized(), (1.0 - u) * u * 4.0 * 1.2) * basis
	return Transform3D(basis, from.origin + way * (u * u * (1.6 - 0.6 * u)) + up * hop)


## A piece of a heap was taken: what rested on it comes loose, one piece after another.
func _loosen(pid: int) -> void:
	var heap: TrashPiles.Pile = sfield.pile_of(pid)
	var cam: Camera3D = get_viewport().get_camera_3d() if heap != null and is_inside_tree() else null
	if cam == null or Settings.reduced_motion or _where[pid] == 0:
		return
	var at: Vector3 = sfield.piece_pos[pid]
	if cam.global_position.distance_to(at) > near_radius:
		return
	var old: Dictionary = {}
	for p: int in sfield.pieces_in(heap.cell):
		if sfield.pile_of(p) == heap and _where[p] != 0:
			old[p] = _xf(p)
	var n: int = 0
	for p: int in sfield.loosen(pid, cam.global_position):
		if old.has(p):
			# Down at once, a hair after each other. It used to wait 0.09 s a piece, and every pickup
			# started all of them again: while Lumi scooped, what had lost its hold stayed in the air.
			if _rolls.has(p):
				_rolls[p] = [old[p], 0.0, ROLL_AGAIN_S]  # on its way already: on from where it is
			else:
				_rolls[p] = [old[p], -minf(0.015 * n, 0.12), ROLL_S]
			n += 1
	if n > 0:
		Audio.pile(str(heap.spec()["sound"]), clampf(heap.top / 2.0, 0.1, 1.0), at)


func _animate_pieces(delta: float) -> void:
	for pid: int in _rolls.keys():
		var roll: Array = _rolls[pid]
		roll[1] = float(roll[1]) + delta
		if float(roll[1]) >= float(roll[2]) or _where[pid] == 0:
			_rolls.erase(pid)
			if _where[pid] != 0 and _rolls.size() < 3:
				Vfx.burst("dust", sfield.piece_pos[pid], Color(0.5, 0.46, 0.38, 0.4), 0.3)
		_set_xf(pid)
	for pid: int in _jolts.keys():
		var left: float = float(_jolts[pid]) - delta
		if left <= 0.0 or _where[pid] == 0:
			_jolts.erase(pid)
		else:
			_jolts[pid] = left
		_set_xf(pid)
	var poofs: int = 0
	for pid: int in _sinks.keys():
		var t: float = float(_sinks[pid]) + delta
		if t >= SINK_S or _where[pid] == 0:
			var shown: bool = _where[pid] != 0
			_sinks.erase(pid)
			_remove(pid)
			if shown and poofs < 2:  # a little dust where it went under, a few a frame at most
				poofs += 1
				var p: Vector3 = sfield.piece_pos[pid]
				Vfx.burst("dust", p + p.normalized() * 0.1, Color(0.75, 0.72, 0.62, 0.45), 0.35)
		else:
			_sinks[pid] = t
			if t > 0.0:
				_set_xf(pid)


## 1 = near buffer, 2 = far, for a piece of group g in a cell of this band.
func _want(g: int, band: int) -> int:
	return 1 if band == 2 or (band == 1 and _g_heavy[g] == 0) else 2


## The batch a shown piece is drawn in.
func _buf(pid: int) -> int:
	return _grp[pid] * BUFS + _where[pid] - 1 + (_quart[pid] if _where[pid] == 2 else 0)


## `at`: where it is drawn, when the caller knows (working it out is most of the work).
func _append(pid: int, where: int, at: Variant = null) -> void:
	var g: int = _grp[pid]
	var q: int = int(_side.get(sfield.piece_hex[pid], 0)) if where == 2 else 0
	var b: int = g * BUFS + where - 1 + q
	var mm: MultiMesh = _b_mm[b]
	var list: PackedInt32Array = _b_pids[b]
	var i: int = list.size()
	if i >= mm.instance_count:  # grow (resizing clears the buffer: write the packed ones back)
		mm.instance_count = maxi(64, mm.instance_count * 2)
		if where == 1 and _g_cast.has(g):
			(_g_cast[g] as MultiMeshInstance3D).multimesh.instance_count = mm.instance_count
		for k: int in i:
			_draw_at(b, k, _xf(list[k]))
	list.append(pid)
	if _vol0[pid] == 0.0:
		_vol0[pid] = sfield.piece_vol[pid]
	_draw_at(b, i, _xf(pid) if at == null else at as Transform3D)
	_draw_count(b, i + 1)
	_b_pids[b] = list
	_where[pid] = where
	_quart[pid] = q
	_slot[pid] = i


func _remove(pid: int) -> void:
	if pid >= _where.size() or _where[pid] == 0:
		return
	var b: int = _buf(pid)
	var list: PackedInt32Array = _b_pids[b]
	var i: int = _slot[pid]
	var last: int = list.size() - 1
	if i != last:
		var moved: int = list[last]
		list[i] = moved
		_slot[moved] = i
		_draw_at(b, i, _b_mm[b].get_instance_transform(last))  # it stands where it stood
	list.resize(last)
	_draw_count(b, last)
	_b_pids[b] = list
	_where[pid] = 0


## The near ring changed: cells that entered are shown, cells that left are hidden, a budget of
## pieces per frame at a time (flush() does it all at once, e.g. after loading).
func rebuild(near: PackedInt32Array) -> void:
	var t0: int = Time.get_ticks_usec()
	_queue_ring(near)
	stats["rebuild_us"] = Time.get_ticks_usec() - t0


## [v5load] Queues the ring's changes; _pump does the work under a budget. Two fixes:
## - A cell whose pieces are not laid yet (the planet's deferred fill) is left out until they are.
##   It used to be marked shown while still empty, and its junk was then never drawn (about a fifth
##   of the ring's pieces after a short walk: scoopable, solid for robots, invisible).
## - A cell's heaps and wreck (_ensure_extras) are made when its turn comes in _pump, not all at
##   once here (30-50 ms frames when the ring moved).
func _queue_ring(near: PackedInt32Array) -> void:
	var want: Dictionary = {}
	var last: Dictionary = {}  # cell -> its latest queued op (show?)
	for op: Array in _queue:
		last[op[0]] = op[1]
	for c: int in near:
		want[c] = true
		if sfield and sfield.materialized[c] == 0:
			continue
		if not bool(last.get(c, _shown_cells.has(c))):
			_queue.append([c, true])
	for c: int in _shown_cells:
		if not want.has(c) and bool(last.get(c, true)):
			_queue.append([c, false])
	for c: int in last:  # queued to show, never shown, and out of the ring again
		if bool(last[c]) and not want.has(c) and not _shown_cells.has(c):
			_queue.append([c, false])
	_near = near


func flush() -> void:
	_pump(1 << 30)
	settle_shown(true)


## [v5load] rebuild() + flush() behind the loading screen, yielding between cells, plus the far
## meshes the first live frames would otherwise build one a frame (JunkLod.far_mesh is slow).
func rebuild_async(near: PackedInt32Array) -> void:
	await prepare_async()
	_queue_ring(near)
	for op: Array in _queue:
		if op[1]:
			settle_ahead(op[0])
			await BuildBudget.check("junk heaps")
	while not _queue.is_empty() or not _reseat.is_empty():
		_pump(40)
		settle_shown(false, SETTLE_JOBS_LOAD)
		await BuildBudget.check("junk pieces")
	while not _far_todo.is_empty():
		_build_far(_far_todo.pop_front())
		settle_shown(false, SETTLE_JOBS_LOAD)
		await BuildBudget.check("junk far mesh")
	while not _settle_todo.is_empty() or not _settle_jobs.is_empty():  # nothing slides into place once he can see it
		settle_shown(false, SETTLE_JOBS_LOAD)
		if not _settle_jobs.is_empty():
			await BuildBudget.pause("junk heaps")
	for c: int in _ahead:  # made ready, and out of the ring again
		(_ahead[c] as HeapSettle.Job).wait()
	_ahead.clear()


var _prepared: int = 0  # 1 under way, 2 done

## The meshes rebuild_async() needs. The build starts this while it waits for the ground's chunks.
func prepare_async() -> void:
	if _prepared > 0:
		while _prepared == 1 and BuildBudget.active():
			await BuildBudget.pause("junk meshes")
		return
	_prepared = 1
	# The ring's models: their near (lite) and far meshes are mesh simplification, 50-200 ms each
	# and not divisible. One worker task makes them all while the loader keeps drawing (nothing
	# else builds meanwhile: the caller awaits this); the groups and _build_far below then find
	# them cached.
	if BuildBudget.active():
		# Every junk model, not only the first ring's: a model first met while walking made its
		# lite mesh in that frame and its far mesh in the next (30-150 ms each). Landmarks too.
		var todo: Array[String] = []
		var marks: Array[String] = []
		for tid: Variant in Economy.junk_types:
			for md: Variant in (Economy.junk_types[tid] as Dictionary).get("models", []):
				var m: String = str((md as Dictionary).get("id", "")) if md is Dictionary else str(md)
				if m != "" and not todo.has(m) and not _groups.has(m) and AssetLib.has_model(m):
					todo.append(m)
		if sfield and not sfield.biome_set.is_empty():  # [planet-looks] the planet's own junk set (Verdance: none)
			for tid2: Variant in (sfield.biome_set.get("models", {}) as Dictionary):
				for md2: Variant in (sfield.biome_set["models"][tid2] as Array):
					var m2: String = str((md2 as Dictionary).get("id", "")) if md2 is Dictionary else str(md2)
					if m2 != "" and not todo.has(m2) and not _groups.has(m2) and AssetLib.has_mesh(m2):
						todo.append(m2)
						if not AssetLib.has_model(m2):  # procedural: its surfaces for the worker below
							AssetLib.snapshot_model(m2)
		if not todo.has("trashbag") and AssetLib.has_model("trashbag"):
			todo.append("trashbag")
		for fl: Array in SphereField.FLOATERS:  # the lakes' floating junk
			if not todo.has(str(fl[1])) and not _groups.has(str(fl[1])) and AssetLib.has_model(str(fl[1])):
				todo.append(str(fl[1]))
		var sets: Array = [Economy.landmarks]
		for bk: Variant in Economy.biome_sets:
			sets.append((Economy.biome_sets[bk] as Dictionary).get("landmarks", []))
		for lst: Variant in sets:
			for d: Variant in (lst as Array):
				var lid: String = str((d as Dictionary).get("id", "")) if d is Dictionary else ""
				if lid != "" and not marks.has(lid) and AssetLib.has_model(lid):
					marks.append(lid)
		# Main thread first: the models' surfaces and their materials' average colours (texture
		# reads), so the worker below never asks the rendering server for anything.
		var was_tracing: bool = AssetLib.tracing
		AssetLib.tracing = false  # warmed here, not blocking loads
		for m: String in todo + marks:
			await OrbitPreload.snapshot(m)
		for m: String in todo:
			var fm0: Mesh = AssetLib.model_mesh(m)  # a cache hit for every model on the preload list
			for s: int in fm0.get_surface_count():
				JunkFarSingle.average_color(fm0.surface_get_material(s))
			await BuildBudget.check("junk colours")
		var q: int = quality
		var lm_tris: int = LANDMARK_TRIS[clampi(Settings.quality, 0, 3)]
		var warm_one := func(m: String) -> void:
			var nm: Mesh = AssetLib.model_mesh_lite(m, [320, 500, 700, 700][q])
			var fm: Mesh = JunkLod.far_for(m, q, JunkLod._tris(nm) > JunkLod.HEAVY_TRIS)
			if not DevHooks.has("no-far-single"):
				JunkFarSingle.single(fm)
		if BuildBudget.threads_ok():
			var warm := func() -> void:
				for m: String in todo:
					warm_one.call(m)
				for m: String in marks:
					AssetLib.model_mesh_lite(m, lm_tris)
			await BuildBudget.run_mesh_task(warm, "junk meshes")
		else:  # [perf] headless: on this thread (v12load), a model at a time so the frame stays short
			for m: String in todo:
				warm_one.call(m)
				await BuildBudget.check("junk meshes")
			for m: String in marks:
				AssetLib.model_mesh_lite(m, lm_tris)
				await BuildBudget.check("junk meshes")
		# [art3] The looks, on the main thread (materials and small meshes): the scans in the piece
		# shader, near and far, and the junk kit's pieces, so a model first met in play costs nothing.
		if JunkLooks.enabled():
			await JunkLooks.fetch()
			for m: String in todo:
				var nm2: Mesh = AssetLib.model_mesh_lite(m, [320, 500, 700, 700][q])
				JunkLooks.dressed(nm2, m)
				var fm2: Mesh = JunkLod.far_for(m, q, JunkLod._tris(nm2) > JunkLod.HEAVY_TRIS)
				if not DevHooks.has("no-far-single"):
					JunkLooks.far(JunkFarSingle.single(fm2), m)
				await BuildBudget.check("junk looks")
			for look: String in JunkLooks.all_looks():
				if AssetLib.has_model(JunkLooks.host(look)):
					JunkLooks.look_mesh(look, 0)
					JunkLooks.look_mesh(look, 1)
				if marks.has(JunkLooks.host(look)):
					JunkLooks.landmark(look, lm_tris)
				await BuildBudget.check("junk looks")
		AssetLib.tracing = was_tracing
	_prepared = 2


func _build_far(g: int) -> void:
	var mesh: Mesh = _far_mesh_of(g)
	for k: int in range(1, BUFS):
		_b_mm[g * BUFS + k].mesh = mesh
	if _g_cast.has(g):
		(_g_cast[g] as MultiMeshInstance3D).multimesh.mesh = mesh


func _far_mesh_of(g: int) -> Mesh:
	if _g_look[g] != "":  # [art3] a kit piece: its own light mesh, the kit's one material
		return JunkLooks.look_mesh(_g_look[g], 1)
	var fm: Mesh = JunkLod.far_for(_g_model[g], quality, _g_heavy[g] == 1)
	return fm if DevHooks.has("no-far-single") else JunkLooks.far(JunkFarSingle.single(fm), _g_model[g])  # [orbE] one draw per far model


## Picks the look (the mesh) of every live piece of cell c.
func _dress(c: int) -> void:
	var lift := INF if _streets.has(c) else 0.0
	# Count collected slots too. A partially swept street must keep
	# the same models when streamed back in or loaded from a save.
	var stride: Dictionary = JunkLooks.data().get("street_stride", {}) if sfield.biome_set.is_empty() else {}
	var offsets := {}
	var k: int = -1
	for pid: int in sfield.pieces_in(c):
		k += 1
		var model: String = sfield.piece_model[pid]
		var key := c * 4096 + k
		var offset := 0.0
		if stride.has(model):
			key = c * 4096
			offset = offsets.get(model, 0.0)
			offsets[model] = offset + float(stride[model])
		if sfield.piece_alive[pid] == 0:
			continue
		if _grp[pid] < 0:
			_grp[pid] = _group_for(model, sfield.piece_vol[pid], _loose_look(pid, key, offset))
		_street_lift[pid] = lift
		_lay[pid] = Vector3(INF, 0, 0)


var _ahead: Dictionary = {}  # cell -> HeapSettle.Job: not drawn yet, its heaps being set down


## Behind the loading screen: a cell just made gets its looks, and a worker sets its heaps down
## while the next cells are made. _pump draws it once, where everything lies.
func settle_ahead(c: int) -> void:
	if _shown_cells.has(c) or _ahead.has(c) or sfield.materialized[c] == 0:
		return
	_grow_pid_arrays()
	_dress(c)
	var job: HeapSettle.Job = _heap_job(c)
	if not job.parts.is_empty():
		job.start(true)
	_ahead[c] = job


## budget_us > 0 [v5load]: also stop once this call has used that much time (play: 2.5 ms a frame).
func _pump(max_pieces: int, budget_us: int = 0) -> void:
	if _queue.is_empty() and _reseat.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	_grow_pid_arrays()
	var done: int = 0
	while not _reseat.is_empty() and done < max_pieces:
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			break
		var cell: int = _reseat.pop_back()
		if not _shown_cells.has(cell):
			continue
		for pid: int in sfield.pieces_in(cell):
			_reseat_piece(pid)
			done += 1
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	while not _queue.is_empty() and done < max_pieces:
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			break
		var op: Array = _queue.pop_front()
		var c: int = op[0]
		if op[1]:
			if _shown_cells.has(c):
				continue
			_shown_cells[c] = true
			var ready: HeapSettle.Job = _ahead.get(c)
			if ready != null:  # its heaps lie right before a piece of them is drawn
				_ahead.erase(c)
				ready.wait()
				_take_job(ready)
			else:
				_dress(c)
			var band: int = _band_for(c, cam.global_position, 0) if cam else 2
			_ensure_extras(c, band == 2)  # [orbB] heaps and wrecks of the near ring (made once, kept)
			_band[c] = band
			if cam and _quarters:
				_turn_cuts(cam.global_position.normalized())
				_side[c] = _quarter(c, cam.global_position, -1)
			for pid: int in sfield.pieces_in(c):
				if sfield.piece_alive[pid] == 1:
					_append(pid, _want(_grp[pid], band))
					done += 1
			if ready == null and not (sfield.hex_piles[c] as Array).is_empty():
				_settle_todo.append(c)
		else:
			if not _shown_cells.has(c):
				continue
			_shown_cells.erase(c)
			_band.erase(c)
			_side.erase(c)
			_drop_extras(c)  # [O053] made again from the field when the cell comes back
			for p: TrashPiles.Pile in sfield.piles_of(c):
				p.shapes = []  # read again when a piece of it goes; its height map stays, its body is made from it
			for pid: int in sfield.pieces_in(c):
				_remove(pid)
				done += 1
	_count()
	stats["pump_us"] = Time.get_ticks_usec() - t0


func _band_for(c: int, cam: Vector3, was: int) -> int:
	var d: float = sfield.hex_center(c).distance_to(cam)
	var now: int = 2 if d < heavy_radius else (1 if d < near_radius else 0)
	if now < was:  # moving outwards: hold the inner band a little longer (JunkLod.band_for)
		var edge: float = heavy_radius if was == 2 else near_radius
		if d <= edge + JunkLod.HYSTERESIS:
			now = was if was - now == 1 else (1 if d <= near_radius + JunkLod.HYSTERESIS else 0)
	return now


## Re-sort shown cells into near / far around the camera (only cells that cross move pieces).
func update_bands(cam: Vector3) -> void:
	if cam.distance_squared_to(_last_cam) < 0.25 and not _turning:
		return
	_last_cam = cam
	if _quarters:
		_turn_cuts(cam.normalized())
	var turns: int = 0
	var flips: int = 0
	for c: int in _band:
		var was: int = _band[c]
		var now: int = _band_for(c, cam, was)
		var side: int = _side.get(c, 0)
		var q: int = _quarter(c, cam, side) if _quarters else 0
		if now == was:
			if q != side and turns < TURNS:
				turns += 1
				_side[c] = q
				_change_quarter(c)
			continue
		_side[c] = q
		_band[c] = now
		if now == 2 or (now == 1 and sfield.piles_dirty(c)):  # robots took pieces while it was far: stack what is left
			_read_soon(c)
		piles.set_near(c, now == 2)
		flips += 1
		for pid: int in sfield.pieces_in(c):
			if _where[pid] != 0:
				var w: int = _want(_grp[pid], now)
				if w != _where[pid] or (w == 2 and _quart[pid] != q):
					var at: Transform3D = _b_mm[_buf(pid)].get_instance_transform(_slot[pid])
					_remove(pid)
					_append(pid, w, at)
	stats["flips"] = flips
	stats["turns"] = turns
	_turning = turns == TURNS
	_count()


## The two of the world's axes that lie flattest on the ground at `up`. Kept while they are nearly
## as good, so that the whole band does not change its quarters to and fro.
func _turn_cuts(up: Vector3) -> void:
	var tall: Vector3 = up.abs()
	if maxf(tall[_cut_a], tall[_cut_b]) < tall[3 - _cut_a - _cut_b] * 1.15:
		return
	var skip: int = tall.max_axis_index()
	_cut_a = 1 if skip == 0 else 0
	_cut_b = 1 if skip == 2 else 2


## Which quarter around the camera a cell lies in. was: the one it is in now (-1: none yet).
func _quarter(c: int, cam: Vector3, was: int) -> int:
	var d: Vector3 = sfield.hex_center(c) - cam
	var a: int = 1 if d[_cut_a] > 0.0 else 0
	var b: int = 2 if d[_cut_b] > 0.0 else 0
	if was >= 0:
		if absf(d[_cut_a]) < QUARTER_SLACK_M:
			a = was & 1
		if absf(d[_cut_b]) < QUARTER_SLACK_M:
			b = was & 2
	return a + b


## The cell's far pieces go to the batch of its quarter as they are drawn now.
func _change_quarter(c: int) -> void:
	var q: int = _side.get(c, 0)
	for pid: int in sfield.pieces_in(c):
		if _where[pid] == 2 and _quart[pid] != q:
			var at: Transform3D = _b_mm[_buf(pid)].get_instance_transform(_slot[pid])
			_remove(pid)
			_append(pid, 2, at)


## Dev (tools/pix_split.gd): the far band in quarters, or in one batch a model as before.
func set_quarters(on: bool) -> void:
	_quarters = on
	for c: int in _band:
		_side[c] = _quarter(c, _last_cam, -1) if on else 0
		_change_quarter(c)


func _count() -> void:
	var nn: int = 0
	var ff: int = 0
	for b: int in _b_pids.size():
		if b % BUFS == 0:
			nn += _b_pids[b].size()
		else:
			ff += _b_pids[b].size()
	stats["pieces"] = nn + ff
	stats["near"] = nn
	stats["far"] = ff
	stats["pending"] = _queue.size()


func counts() -> Vector2i:
	_count()
	return Vector2i(int(stats["near"]), int(stats["far"]))


## Where a pickup starts. After a bite that is not the piece's last (SphereField.bite took volume
## and piece_bitten has not drawn it yet) this is the chunk that comes off: a smaller copy at the
## piece's top. Otherwise the piece as drawn.
func piece_transform(pid: int) -> Transform3D:
	var xf: Transform3D = _xf(pid)
	var g: int = _grp[pid] if pid < _grp.size() else -1
	if g < 0 or _vol0[pid] <= 0.0:
		return xf
	var taken: float = (1.0 - sfield.piece_vol[pid] / _vol0[pid]) - _worn[pid]
	if taken <= 0.01:
		return xf
	return _scaled_on_ground(xf, g, clampf(pow(taken, 1.0 / 3.0), 0.4, 0.75), true)


## [junk2] A bite came off this piece (slice_orbit.piece_bitten): draw it smaller, with a dip.
func piece_bitten(pid: int) -> void:
	if pid < 0 or pid >= _where.size() or _where[pid] == 0 or _vol0[pid] <= 0.0:
		return
	_worn[pid] = clampf(1.0 - sfield.piece_vol[pid] / _vol0[pid], 0.0, 1.0)
	_reshape(pid)
	if not Settings.reduced_motion:
		_jolts[pid] = JOLT_S
	_set_xf(pid)


func piece_mesh(pid: int) -> Mesh:
	var m: String = sfield.piece_model[pid]
	var g: int = _grp[pid] if pid < _grp.size() else -1
	if g >= 0 and _g_look[g] != "":  # [art3] the piece flies off as what it was drawn as
		return JunkLooks.look_mesh(_g_look[g], 0)
	if g >= 0 and (JunkLooks.FINISHES.has(m) or _street_lift[pid] > 0.0) and JunkLooks.enabled():
		return _g_mm[g * 2].mesh  # keep the painted scan and its shader's exact seat during pickup
	return AssetLib.model_mesh(m) if m != "" and AssetLib.has_mesh(m) else BoxMesh.new()


## [v2feel] The leftovers of a cell that just counted as clean. [junk2] They no longer vanish in
## one frame: each sinks into the ground and shrinks, one after another over about a second (in
## the order they were laid, so the tidy-up runs across the cell), with a little dust where it
## went under. Pieces off screen, the far band and reduced motion go at once.
func _on_swept(_cell: int, pids: PackedInt32Array) -> void:
	var n: int = 0
	for pid: int in pids:
		var shown: bool = pid < _where.size() and _where[pid] != 0
		if not shown or _where[pid] != 1 or Settings.reduced_motion or not is_inside_tree():
			_remove(pid)
			continue
		_jolts.erase(pid)
		_sinks[pid] = -SINK_SPREAD_S * float(n) / float(maxi(pids.size(), 1))
		n += 1


func hide_piece(pid: int) -> void:
	if pid < _where.size():
		_loosen(pid)
	_remove(pid)


func move_piece(pid: int, pos: Vector3) -> void:
	sfield.piece_pos[pid] = pos
	var xf: Transform3D = sfield.piece_xf[pid]
	xf.origin = pos
	sfield.piece_xf[pid] = xf
	CleanTrail.piece_moved(sfield, sfield.piece_hex[pid])
	_reseat_piece(pid)


func _reseat_piece(pid: int) -> void:
	if pid >= _where.size() or _where[pid] == 0:
		return
	_street_lift[pid] = INF if _streets.has(sfield.piece_hex[pid]) else 0.0
	_lay[pid] = Vector3(INF, 0, 0)
	_set_xf(pid)


func _set_xf(pid: int) -> void:
	if pid < _where.size() and _where[pid] != 0:
		_draw_at(_buf(pid), _slot[pid], _xf(pid))


## Buffer b's copy i, and its shadow when b is a near buffer whose pieces cast one.
func _draw_at(b: int, i: int, xf: Transform3D) -> void:
	_b_mm[b].set_instance_transform(i, xf)
	if b % BUFS == 0 and _g_cast.has(b / BUFS):
		(_g_cast[b / BUFS] as MultiMeshInstance3D).multimesh.set_instance_transform(i, xf)


func _draw_count(b: int, n: int) -> void:
	_b_mm[b].visible_instance_count = n
	_b_mmi[b].visible = n > 0
	if b % BUFS == 0 and _g_cast.has(b / BUFS):
		var cast: MultiMeshInstance3D = _g_cast[b / BUFS]
		cast.multimesh.visible_instance_count = n
		cast.visible = n > 0


var focus_cell: int = -1


## [orbB] The cell Lumi is working (a cell id). Like the flat game, no ground ring is drawn: the
## objective outline (story/objective_hex.gd) marks hexes; this keeps the id for whoever asks.
func set_focus_hex(id: int) -> void:
	focus_cell = id


## The ground reads SphereCells' state texture; here what lay on a piece that went comes down
## (SphereField.resettle). Only where it is seen close: a far heap is stacked again when Lumi
## comes near (update_bands), so crews working out of sight cost nothing here.
func refresh_hex(id: int, _flipped_now: bool = false) -> void:
	if sfield == null:
		return
	if int(_band.get(id, 0)) >= 1 or sfield.hex_clean[id] == 1:
		for pid: int in sfield.resettle(id):
			_set_xf(pid)
	elif _shown_cells.has(id) and sfield.piles_dirty(id) and not _settle_todo.has(id):
		_settle_todo.push_front(id)  # seen from afar: stacked again within a few frames
	piles.refresh(id)


## [v8fix] A cell lost heaps or its wreck (SphereField.clear_piles_near): its pieces were
## re-seated on the ground, its mounds and wreck go.
func piles_changed(id: int) -> void:
	if sfield == null:
		return
	for pid: int in sfield.pieces_in(id):
		_reseat_piece(pid)
	piles.refresh(id)
	if _cell_props.has(id) and not sfield._cell_landmark.has(id):  # its wreck went too
		var n: Node = _cell_props[id]
		if is_instance_valid(n):
			n.queue_free()
		_cell_props.erase(id)


## A junk landmark went with its hex's cleaning (SphereField.clear_junk_landmark): drop its prop.
func _on_landmark_cleared(id: int) -> void:
	if _cell_props.has(id):
		var n: Node = _cell_props[id]
		if is_instance_valid(n):
			n.queue_free()
		_cell_props.erase(id)


# --- [orbB] Heaps and landmarks --------------------------------------------------------------

func _ensure_extras(c: int, near: bool) -> void:
	piles.show_cell(c, near)
	if not _cell_props.has(c) and sfield._cell_landmark.has(c):
		_cell_props[c] = _build_landmark(sfield.landmarks[sfield._cell_landmark[c]])


## [O053] A cell left the near ring: its heaps and wreck go with its pieces. They used to be kept
## for the rest of the visit, so every cell a flight or a walk ever streamed held 4 nodes per heap
## and per wreck, with a collider each (one tour of Verdance's bases: about 2,400 cells, 7,000 nodes,
## a second tour 3,000 more). _ensure_extras makes them again, as they stand, from the field.
func _drop_extras(c: int) -> void:
	piles.drop_cell(c)
	if _cell_props.has(c):
		var n: Node = _cell_props[c]
		if is_instance_valid(n):
			n.queue_free()
		_cell_props.erase(c)


## [orbE] Landmark triangle budget per quality preset (Low, Medium, High, Ultra).
const LANDMARK_TRIS: Array[int] = [3000, 6000, 12000, 24000]
const LANDMARK_APART_M: float = 80.0
const ROOM_TRIES: int = 36
const ROOM_REACH_M: float = 8.0  # how far a wreck may move from where it was rolled
const LOOSE_GAP_M: float = 0.22    # half of a small piece beside a trolley, a fridge, a dumpster
const WALL_REACH_M: float = 16.0   # how far a dumpster may move from where it was rolled to a wall
const WALL_GAP_M: float = 0.38     # behind it: a plinth stands 0.3 m out of a wall
const WALL_END_M: float = 0.5      # from the building's corner
const WALL_FRONT_M: float = 0.6    # with the metre a footprint is grown: Lumi gets by in front
const WALL_MIN_M: float = 7.0      # smaller footprints are sheds, tanks, cars and fences
const WALL_STEP_M: float = 0.35    # the most its corners may differ in height
const ROOM_GAP_M: float = 0.4    # on top of the metre the keep-out leaves round walls: Lumi fits by


func _build_landmark(lm: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Landmark_%s" % str(lm["model"])
	add_child(root)
	root.global_transform = Transform3D(lm["basis"], lm["pos"])
	var model: String = str(lm["model"])
	if not AssetLib.has_model(model):
		return root
	var mi := MeshInstance3D.new()
	# [orbE] perf: a landmark's mesh within a triangle budget per preset, using the model's own
	# import LODs (AssetLib.lite): Anvil's concrete road barriers were 61k triangles each (8 in view).
	var tris: int = LANDMARK_TRIS[clampi(Settings.quality, 0, 3)]
	var art: Dictionary = JunkLooks.landmark(_landmark_look(lm), tris)
	if JunkLooks.spec(lm["look"]).has("wall") and not _find_wall(lm, art["box"]):
		lm["look"] = ""
		art = {}
	# Solid like the flat props (PhysLayers.PROP): one box from the model's bounds, in its own frame.
	var bb: AABB = art.get("box", AssetLib.model_aabb(model))
	if not JunkLooks.large_choices(model).is_empty():
		if not _find_room(lm, bb):
			mi.free()
			return root
		root.global_transform = lm["stand"]
	if art.is_empty():
		mi.mesh = AssetLib.model_mesh_lite(model, tris)
	else:
		mi.mesh = art["mesh"]
		mi.material_override = art["material"]
		mi.transform = art["xf"]
		root.global_transform = JunkLooks.on_slope(root.global_transform, art["box"], sfield.terrain.ground)
	root.add_child(mi)
	if bb.size.y >= 0.35:
		var b := StaticBody3D.new()
		b.name = "PropBody"
		b.collision_layer = PhysLayers.PROP
		b.collision_mask = 0
		b.add_to_group("prop_body")
		root.add_child(b)
		var cs := CollisionShape3D.new()
		cs.shape = PropColliders.box_shape(bb.size * 0.92)
		cs.position = bb.get_center()
		b.add_child(cs)
	return root


## Moves a wreck off buildings, doorways and the lanes Lumi and the robots use, within its hex. False
## where there is no room (SphereField rolls wrecks before the buildings round them are decided).
func _find_room(lm: Dictionary, box: AABB) -> bool:
	if not lm.has("room"):
		var c: int = lm["hex"]
		var base: Vector3 = lm["pos"]
		var b: Basis = lm["basis"]
		lm["room"] = false
		for k: int in ROOM_TRIES:
			var off: Vector2 = Vector2.from_angle(k * 2.39996) * ROOM_REACH_M * sqrt(float(k) / ROOM_TRIES)
			var at := Transform3D(b, sfield.terrain.ground((base + b.x * off.x + b.z * off.y).normalized()))
			if _is_clear(at, box, k > 0, c):
				lm["stand"] = at
				lm["room"] = true
				break
	return lm["room"]


func _is_clear(at: Transform3D, box: AABB, moved: bool, cell: int) -> bool:
	if moved and sfield._clear_hit(at.origin.normalized(), Vector2(box.size.x, box.size.z).length() * 0.5):
		return false
	for k: int in 15 if sfield.keep_out.is_valid() else 0:
		var share := Vector2(k % 3 * 0.5, floorf(k / 3.0) * 0.25) - Vector2.ONE * 0.5
		var foot := box.get_center() + Vector3(share.x * (box.size.x + ROOM_GAP_M * 2.0), 0.0, share.y * (box.size.z + ROOM_GAP_M * 2.0))
		if sfield.keep_out.call((at * foot).normalized()):
			return false
	return not moved or _off_heaps(at, box, cell)


func _off_heaps(at: Transform3D, box: AABB, cell: int) -> bool:
	for c: int in sfield.grid.cells_around(cell, 1):
		for pile: Vector4 in sfield.hex_piles[c]:
			if sfield.pile_transform(c, pile).origin.distance_to(at.origin) < pile.z + box.size.z * 0.5:
				return false
	return true


## Stands a dumpster at the end of a building's side wall, its back to it: near the street corner,
## clear of the front (where the doors are), of lanes, heaps and loose junk. False: no such wall near.
func _find_wall(lm: Dictionary, box: AABB) -> bool:
	if lm.has("wall"):
		return lm["wall"]
	lm["wall"] = false
	var ko: YardKeepOut = _yard_keep_out()
	if ko == null:
		return false
	var base: Vector3 = lm["pos"]
	var near: Array = _footprints(ko, base)
	var spots: Array[Array] = []
	for e: Array in near:
		var wall: Rect2 = (e[1] as Rect2).grow(-YardKeepOut.FOOT_GROW_M)
		if e[3] or minf(wall.size.x, wall.size.y) < WALL_MIN_M:
			continue
		var home: Transform3D = (e[0] as Transform3D).affine_inverse()
		var along: int = _front_axis(wall)
		for k: int in 4 if along >= 0 else 0:
			var out := Vector2.ZERO
			out[along] = 1.0 if k < 2 else -1.0
			var to_end := Vector2.ZERO
			to_end[1 - along] = 1.0 if k % 2 == 0 else -1.0
			var q: Vector2 = wall.get_center() + out * (wall.size * 0.5 + Vector2.ONE * (WALL_GAP_M + box.size.z * 0.5)) \
				+ to_end * (wall.size * 0.5 - Vector2.ONE * (WALL_END_M + box.size.x * 0.5))
			var at: Vector3 = sfield.terrain.ground((home * Vector3(q.x, 0.0, q.y)).normalized())
			var up: Vector3 = at.normalized()
			var front: Vector3 = home.basis * Vector3(out.x, 0.0, out.y)
			front = (front - up * front.dot(up)).normalized()
			spots.append([at.distance_to(base), Transform3D(Basis(up.cross(front), up, front), at), e])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for spot: Array in spots:
		if spot[0] <= WALL_REACH_M and _wall_is_clear(spot[1], box, ko, near, spot[2]):
			lm["stand"] = spot[1]
			lm["room"] = true
			lm["wall"] = true
			break
	return lm["wall"]


## Every footprint round a point: YardKeepOut's [frame inverse, grown rect, radius, soft].
static func _footprints(ko: YardKeepOut, at: Vector3) -> Array:
	var out: Array = []
	var mid: Vector3i = ko._wkey(at.normalized(), ko.radius)
	for k: int in 27:
		for e: Array in ko._world.get(mid + Vector3i(k % 3, int(k / 3.0) % 3, int(k / 9.0)) - Vector3i.ONE, []):
			if not out.any(func(o: Array) -> bool: return o[0] == e[0] and o[1] == e[1]):
				out.append(e)
	return out


## The axis (0 x, 1 z) a building's doorless side walls face. A hinterland building stands in the
## middle of its own frame with its front on z; a town's front is a whole number of 3 m bays wide.
static func _front_axis(wall: Rect2) -> int:
	if wall.get_center().length() < 0.01:
		return 0
	var bays := (wall.size - Vector2.ONE * 0.6) / BuildingDetail.BAY
	var whole := (bays - bays.round()).abs()
	if (whole.x < 0.01) == (whole.y < 0.01):
		return -1  # no telling: leave it alone
	return 0 if whole.x < 0.01 else 1


func _wall_is_clear(at: Transform3D, box: AABB, ko: YardKeepOut, near: Array, own: Array) -> bool:
	var cell: int = sfield.grid.cell_at(at.origin.normalized())
	if sfield.hex_water[cell] != 0 or sfield.small_only.has(cell) or sfield._clear_hit(at.origin.normalized(), box.size.x * 0.5):
		return false
	var low: float = INF
	var high: float = -INF
	for k: int in 15:
		var foot := Vector3((k % 3 - 1) * (box.size.x * 0.5 + 0.1), 0.0, lerpf(-box.size.z * 0.5, box.size.z * 0.5 + WALL_FRONT_M, floorf(k / 3.0) * 0.25))
		var d: Vector3 = (at * foot).normalized()
		var h: float = sfield.terrain.ground(d).length()
		low = minf(low, h)
		high = maxf(high, h)
		if ko.blocks_local(ko.local(d)):
			return false
		for e: Array in near:
			var lp: Vector3 = (e[0] as Transform3D) * (d * float(e[2]))
			if not is_same(e, own) and (e[1] as Rect2).has_point(Vector2(lp.x, lp.z)):
				return false
	return high - low < WALL_STEP_M and _off_heaps(at, box, cell) and not _piece_within(at, box, cell, -1)


func _yard_keep_out() -> YardKeepOut:
	return sfield.keep_out.get_object() as YardKeepOut if sfield.keep_out.is_valid() else null


## Whether another loose piece, taken or not, lies where this box would stand.
func _piece_within(at: Transform3D, box: AABB, cell: int, own: int) -> bool:
	var inv: Transform3D = at.affine_inverse()
	var mid: Vector3 = box.get_center()
	var far: float = box.size.length() + 1.0
	for c: int in sfield.grid.cells_around(cell, 1):
		for pid: int in sfield.pieces_in(c):
			if pid == own or sfield.piece_pos[pid].distance_squared_to(at.origin) > far * far:
				continue
			var gap := Vector2.ONE * LOOSE_GAP_M
			var g: int = _grp[pid] if pid < _grp.size() else -1
			if g >= 0 and JunkLooks.spec(_g_look[g]).has("room"):  # another large one
				var other: Vector3 = JunkLooks.look_aabb(_g_look[g], _g_model[g]).size
				gap = Vector2.ONE * maxf(other.x, other.z) * 0.5
			var p: Vector3 = inv * sfield.piece_pos[pid]
			if absf(p.x - mid.x) < box.size.x * 0.5 + gap.x and absf(p.z - mid.z) < box.size.z * 0.5 + gap.y:
				return true
	return false


## The look of a piece of junk where it lies. A trolley, a washing machine, a fridge or tangled metal
## wants a wide heap or free ground of its own size, some only near a works: else a small look.
func _loose_look(pid: int, key: int, offset: float) -> String:
	var model: String = sfield.piece_model[pid]
	var look: String = JunkLooks.pick(model, key, offset)
	var sp: Dictionary = JunkLooks.spec(look)
	if not sp.has("room"):
		return look
	var heap: TrashPiles.Pile = sfield.pile_of(pid)
	var fits: bool
	if heap != null:
		fits = false  # a heap is stacked by its pieces' own sizes (TrashPiles.stack): no trolley standing in for a bottle
	else:
		var at: Transform3D = sfield.piece_xf[pid]
		if sfield.piece_pose[pid] != 0:
			at.basis = at.basis * Basis(Vector3.RIGHT, -PI * 0.5)  # drawn flat on its base (_xf)
		fits = sfield.hex_water[sfield.piece_hex[pid]] == 0 and _near_works(at.origin, sp) \
			and not _piece_within(at, JunkLooks.look_aabb(look, model), sfield.piece_hex[pid], pid)
	return look if fits else JunkLooks.pick_small(model, key, offset)


## Whether a look that belongs round the works (its "works" metres) is near an industrial base.
func _near_works(at: Vector3, sp: Dictionary) -> bool:
	if not sp.has("works"):
		return true
	var ko: YardKeepOut = _yard_keep_out()
	for hub: int in ko.pads if ko != null else {}:
		if hub < VerdanceSite.KIND_BY_HUB.size() and VerdanceSite.KIND_BY_HUB[hub] == "industrial" \
				and (ko.pads[hub] as Transform3D).affine_inverse().origin.distance_to(at) < float(sp["works"]):
			return true
	return false


## The look of a landmark. Large ones (cars) differ from the others within LANDMARK_APART_M where
## they can. Kept on the landmark, so it is the same when Lumi comes back.
func _landmark_look(lm: Dictionary) -> String:
	if not lm.has("look"):
		var taken := PackedStringArray()
		for c: int in _cell_props:
			var other: Dictionary = sfield.landmarks[sfield._cell_landmark[c]] if sfield._cell_landmark.has(c) else {}
			if other.get("model") == lm["model"] and other.has("look") and (other["pos"] as Vector3).distance_to(lm["pos"]) < LANDMARK_APART_M:
				taken.append(other["look"])
		var look: String = JunkLooks.pick_apart(str(lm["model"]), int(lm["hex"]), taken)
		if JunkLooks.is_rare(look) and piles.rare_near(look, lm["pos"]):
			taken.append(look)
			look = JunkLooks.pick_apart(str(lm["model"]), int(lm["hex"]), taken)
		lm["look"] = look if _near_works(lm["pos"], JunkLooks.spec(look)) else ""
	return lm["look"]


func mound_count() -> int:
	return piles.count()


func landmark_count() -> int:
	return _cell_props.size()


# --- [orbB] FieldView calls the globe answers without a flat ground ----------------------

func set_junk_overlay(_m: Material) -> void:
	pass


func set_life(_id: int, _life: float) -> void:
	pass


func set_level(id: int, lvl: int) -> void:
	if sfield and sfield.cells:
		sfield.cells.set_level(id, clampi(lvl, 0, 15))


func set_rows(_id: int, _angle01: float) -> void:
	pass


func set_grid_visible(_v: float) -> void:
	pass


func state_texture() -> ImageTexture:
	return sfield.cells.texture if sfield and sfield.cells else null


func life_texture() -> ImageTexture:
	return null
