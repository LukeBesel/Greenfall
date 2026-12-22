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
var _hidden_xf := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
var piles := TrashPileView.new()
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
var _g_mmi: Array[MultiMeshInstance3D] = []
var _g_cast: Dictionary = {}       # group -> MultiMeshInstance3D: the near pieces again as light meshes that only cast shadows
var _g_pids: Array[PackedInt32Array] = []
var _where := PackedByteArray()    # pid -> 0 hidden, 1 near, 2 far
var _slot := PackedInt32Array()    # pid -> index in its buffer
var _grp := PackedInt32Array()     # pid -> group
var _street_lift := PackedFloat32Array()  # cached visual offset in metres, INF until first draw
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
const ROLL_S: float = 0.62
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
		if DevHooks.has("pile-shots"):
			add_child(load("res://tools/pile_shots.gd").new())
	if DevHooks.has("no-junk-lod"):
		near_radius = 1e9
		heavy_radius = 1e9


func _process(delta: float) -> void:
	var h: int = Hitch.t()
	_pump(budget, PUMP_US)
	Hitch.mark("junk pump", h)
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
	for k: int in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = near_mesh if k == 0 else far_mesh
		mm.instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Junk_%s%s" % [gkey.replace("#", "_"), "" if k == 0 else "_far"]
		mmi.multimesh = mm
		mmi.extra_cull_margin = 4.0
		mmi.material_overlay = _coat_material()  # [planet-looks] null on Verdance
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = false
		add_child(mmi)
		_g_mm.append(mm)
		_g_mmi.append(mmi)
		_g_pids.append(PackedInt32Array())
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
		_street_lift.resize(n)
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
	var overlap := clampf(drawn.size.y * 0.1, 0.002, 0.018)
	if _g_look[g] == "":
		overlap = clampf(drawn.size.y * 0.15, 0.002, 0.046)
	var sink := 0.012 if JunkLooks.enabled() else 0.0
	return clampf(h + sink - overlap - drawn.position.y, 0.0, 0.12)


## [art3] Where a piece is DRAWN: its own transform, except a lying piece of a kit look, which is
## set down on the ground (the kit piece is not as deep as the model it stands in for) and, for a
## flat look (keyboard, paper), laid on its base again. The piece itself (SphereField) is untouched.
func _xf(pid: int) -> Transform3D:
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
	if _rolls.has(pid):
		xf = _rolling(xf, _rolls[pid])
	var k: float = _draw_scale(pid)
	return xf if k == 1.0 else _scaled_on_ground(xf, g, k, false)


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
			_rolls[p] = [old[p], -0.09 * n, ROLL_S]
			n += 1
	if n > 0:
		Audio.pile(str(heap.spec()["sound"]), clampf(heap.shape.w / 3.0, 0.1, 1.0), at)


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


func _append(pid: int, where: int) -> void:
	var g: int = _grp[pid]
	var b: int = g * 2 + where - 1
	var mm: MultiMesh = _g_mm[b]
	var list: PackedInt32Array = _g_pids[b]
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
	_draw_at(b, i, _xf(pid))
	_draw_count(b, i + 1)
	_g_pids[b] = list
	_where[pid] = where
	_slot[pid] = i


func _remove(pid: int) -> void:
	if pid >= _where.size() or _where[pid] == 0:
		return
	var b: int = _grp[pid] * 2 + _where[pid] - 1
	var list: PackedInt32Array = _g_pids[b]
	var i: int = _slot[pid]
	var last: int = list.size() - 1
	if i != last:
		var moved: int = list[last]
		list[i] = moved
		_slot[moved] = i
		_draw_at(b, i, _xf(moved))
	_draw_at(b, last, _hidden_xf)
	list.resize(last)
	_draw_count(b, last)
	_g_pids[b] = list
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


## [v5load] rebuild() + flush() behind the loading screen, yielding between cells, plus the far
## meshes the first live frames would otherwise build one a frame (JunkLod.far_mesh is slow).
func rebuild_async(near: PackedInt32Array) -> void:
	_queue_ring(near)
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
			var fm: Mesh = JunkLod.far_mesh(m, JunkLod.FAR_TRIS[q] * (4 if JunkLod._tris(nm) > JunkLod.HEAVY_TRIS else 1))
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
				var fm2: Mesh = JunkLod.far_mesh(m, JunkLod.FAR_TRIS[q] * (4 if JunkLod._tris(nm2) > JunkLod.HEAVY_TRIS else 1))
				if not DevHooks.has("no-far-single"):
					JunkLooks.far(JunkFarSingle.single(fm2), m)
				await BuildBudget.check("junk looks")
			for look: String in JunkLooks.all_looks():
				if AssetLib.has_model(JunkLooks.host(look)):
					JunkLooks.look_mesh(look, 0)
					JunkLooks.look_mesh(look, 1)
				await BuildBudget.check("junk looks")
		AssetLib.tracing = was_tracing
	while not _queue.is_empty() or not _reseat.is_empty():
		_pump(40)
		await BuildBudget.check("junk pieces")
	while not _far_todo.is_empty():
		_build_far(_far_todo.pop_front())
		await BuildBudget.check("junk far mesh")


func _build_far(g: int) -> void:
	_g_mm[g * 2 + 1].mesh = _far_mesh_of(g)
	if _g_cast.has(g):
		(_g_cast[g] as MultiMeshInstance3D).multimesh.mesh = _g_mm[g * 2 + 1].mesh


func _far_mesh_of(g: int) -> Mesh:
	if _g_look[g] != "":  # [art3] a kit piece: its own light mesh, the kit's one material
		return JunkLooks.look_mesh(_g_look[g], 1)
	var fm: Mesh = JunkLod.far_mesh(_g_model[g], JunkLod.FAR_TRIS[quality] * (4 if _g_heavy[g] == 1 else 1))
	return fm if DevHooks.has("no-far-single") else JunkLooks.far(JunkFarSingle.single(fm), _g_model[g])  # [orbE] one draw per far model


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
			var band: int = _band_for(c, cam.global_position, 0) if cam else 2
			_ensure_extras(c, band == 2)  # [orbB] heaps and wrecks of the near ring (made once, kept)
			_band[c] = band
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
					_grp[pid] = _group_for(model, sfield.piece_vol[pid], JunkLooks.pick(model, key, offset))
				_street_lift[pid] = lift
				_append(pid, _want(_grp[pid], band))
				done += 1
		else:
			if not _shown_cells.has(c):
				continue
			_shown_cells.erase(c)
			_band.erase(c)
			_drop_extras(c)  # [O053] made again from the field when the cell comes back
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
	if cam.distance_squared_to(_last_cam) < 0.25:
		return
	_last_cam = cam
	var flips: int = 0
	for c: int in _band:
		var was: int = _band[c]
		var now: int = _band_for(c, cam, was)
		if now == was:
			continue
		_band[c] = now
		piles.set_near(c, now == 2)
		flips += 1
		for pid: int in sfield.pieces_in(c):
			if _where[pid] != 0:
				var w: int = _want(_grp[pid], now)
				if w != _where[pid]:
					_remove(pid)
					_append(pid, w)
	stats["flips"] = flips
	_count()


func _count() -> void:
	var nn: int = 0
	var ff: int = 0
	for b: int in _g_pids.size():
		if b % 2 == 0:
			nn += _g_pids[b].size()
		else:
			ff += _g_pids[b].size()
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
	_set_xf(pid)


func _set_xf(pid: int) -> void:
	if pid < _where.size() and _where[pid] != 0:
		_draw_at(_grp[pid] * 2 + _where[pid] - 1, _slot[pid], _xf(pid))


## Buffer b's copy i, and its shadow when b is a near buffer whose pieces cast one.
func _draw_at(b: int, i: int, xf: Transform3D) -> void:
	_g_mm[b].set_instance_transform(i, xf)
	if b % 2 == 0 and _g_cast.has(b / 2):
		(_g_cast[b / 2] as MultiMeshInstance3D).multimesh.set_instance_transform(i, xf)


func _draw_count(b: int, n: int) -> void:
	_g_mm[b].visible_instance_count = n
	_g_mmi[b].visible = n > 0
	if b % 2 == 0 and _g_cast.has(b / 2):
		var cast: MultiMeshInstance3D = _g_cast[b / 2]
		cast.multimesh.visible_instance_count = n
		cast.visible = n > 0


var focus_cell: int = -1


## [orbB] The cell Lumi is working (a cell id). Like the flat game, no ground ring is drawn: the
## objective outline (story/objective_hex.gd) marks hexes; this keeps the id for whoever asks.
func set_focus_hex(id: int) -> void:
	focus_cell = id


## The ground reads SphereCells' state texture; here the cell's heaps shrink and the pieces on
## them settle (flat FieldView._update_mounds / _resettle).
func refresh_hex(id: int, _flipped_now: bool = false) -> void:
	if sfield == null:
		return
	for pid: int in sfield.resettle(id):
		_set_xf(pid)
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
	mi.mesh = AssetLib.model_mesh_lite(model, LANDMARK_TRIS[clampi(Settings.quality, 0, 3)])
	root.add_child(mi)
	# Solid like the flat props (PhysLayers.PROP): one box from the model's bounds, in its own frame.
	var bb: AABB = AssetLib.model_aabb(model)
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
