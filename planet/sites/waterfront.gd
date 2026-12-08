class_name Waterfront
extends Node3D
## [water] front: where a town meets the water its old waterfront has drowned. Along the shores
## round every hub town (past its own quay, out to the edge of its outskirts) the shallows keep:
## - loose rows of old timber piles and square concrete posts, some leaning, some broken short,
##   a few sunk to the waterline; each wears a dark wet foot, a ragged band of weed at and just
##   above the water, and on murky water a grimy brown scum line;
## - a few rusty railing segments standing off the bank, some half-sunk, weed hanging off them;
## - now and then a faded orange buoy bobbing a little way out;
## - on murky water a plastic bag snagged on a pile here and there (gone once the water is clean).
## Polluted vs clean: the weed band and the hanging weed go from slimy brown to fresh green with
## the cell's clarity (followed from SphereWater as it eases), the wood and concrete from grimy to
## clean-wet. The ocean shore by a town (Garden Row's) gets the fuller stretch.
## Built per water cell of the streamer's near ring, like WaterLife (same lifetime: built and freed
## with the ring), seeded from the cell id so a cell looks the same every time. One MultiMesh per
## kind (5 draws, one shared material), no shadows, small low-poly pieces. Nothing stands on land
## and nothing has a collider (Lumi stops at the bank; with Hover Jets he floats past them, as past
## the outskirts' piles and the shore rocks). --no-waterfront turns it off.

enum { PILE, POST, RAIL, BUOY, BAG }
const KIND_COUNT: int = 5
const QUAY_M: float = 150.0  # inside this of a town's centre is its own quay, piers and boats (StreetFurniture._waterfront: town_r + 12)
const TOWN_M: float = 320.0  # out to here the town's outskirts (TownOutskirts.R_OUT 330)
const SEA_MORE: float = 0.6  # the ocean shore by a town gets this much more (Garden Row's waterfront)
const FADE_S: float = 1.5  # a cell coming into the ring: its pieces dither in over this
const OUT_MIN: float = 2.4  # metres from a land-facing edge where the water shows (WaterLife.BANK_CLEAR)
const MIN_SCALE_Y: float = 0.45  # piles and posts keep at least this of their 0.9 m foot (under the bed, 0.35 m down)

## One piece at the waterfront.
class Piece:
	var kind: int
	var slot: int = -1
	var xf: Transform3D
	var col: Color = Color.WHITE  # a: 1 - metres its origin sits under the waterline (the shader's band)
	var ph: float = 0.0
	var amp: float = 0.0  # bob (buoys, bags)

## A cell's pieces, how far they have dithered in and the clarity they show.
class Front:
	var pcs: Array = []
	var p: float = 1.0
	var cl: float = 0.0

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var water: SphereWater
var _towns: Array[Vector3] = []  # each hub town's centre (unit direction)
var _mm: Array[MultiMesh] = []
var _free: Array = []
var _top := PackedInt32Array()
var _cell: Dictionary = {}  # water cell -> Front (only cells with pieces)
var _seen: Dictionary = {}  # water cell in the ring -> true (with pieces or not)
var _active: Dictionary = {}  # cell -> true while fading in or its clarity is moving
var _done := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _on: bool = false


## Hooks onto SphereWater (after its setup_globe) and the globe's streamer and sites.
func setup(w: SphereWater, g: Node) -> void:
	if DevHooks.has("no-waterfront"):  # A/B
		return
	var spec: Variant = g.get("spec")
	if spec is Dictionary and not PlanetCfg.uses_towns(str((spec as Dictionary).get("id", "verdance"))):
		return  # no towns on this planet: no old waterfront
	water = w
	grid = w.grid
	terrain = w.terrain
	cells = w.cells
	var sites: Variant = g.get("sites")
	if sites is Array:
		for s: Variant in sites:
			if s is Dictionary and (s as Dictionary).has("dir"):
				_towns.append(((s as Dictionary)["dir"] as Vector3).normalized())
	if _towns.is_empty():
		return
	_build_kit()
	_on = true
	var st: SphereStreamer = g.get("streamer")
	if st:
		st.near_changed.connect(_on_near)
	cells.cell_changed.connect(_on_changed)
	for c: Variant in w.get("_cell"):
		add_cell(int(c), false)
	if (DevHooks.has("sea-view") or DevHooks.has("lake-view") or DevHooks.has("waterfront-log")) and is_inside_tree():
		_report_later()


## Dev: what stands at the waterfront near Lumi, a few times in a --sea-view / --lake-view run.
func _report_later() -> void:
	for wait_s: float in [40.0, 90.0, 150.0]:
		await get_tree().create_timer(wait_s, false).timeout
		if not is_inside_tree():
			return
		var n := PackedInt32Array([0, 0, 0, 0, 0])
		for c: int in _cell:
			for pc: Piece in (_cell[c] as Front).pcs:
				n[pc.kind] += 1
		print("[waterfront] %d cells dressed of %d in the ring: %d piles, %d posts, %d rails, %d buoys, %d bags" % [_cell.size(), _seen.size(), n[PILE], n[POST], n[RAIL], n[BUOY], n[BAG]])


func _on_near(added: PackedInt32Array, removed: PackedInt32Array) -> void:
	for c: int in removed:
		remove_cell(c)
	for c: int in added:
		if cells.state[c] == 5:
			add_cell(c)


func count() -> int:
	return _cell.size()


func remove_cell(c: int) -> void:
	_seen.erase(c)
	if not _cell.has(c):
		return
	for pc: Piece in (_cell[c] as Front).pcs:
		var mm: MultiMesh = _mm[pc.kind]
		mm.set_instance_transform(pc.slot, Transform3D(Basis.from_scale(Vector3.ZERO), pc.xf.origin))
		mm.set_instance_custom_data(pc.slot, Color(0, 0, 0, 0))
		(_free[pc.kind] as Array).append(pc.slot)
	_cell.erase(c)
	_active.erase(c)


func _on_changed(c: int) -> void:
	if _cell.has(c):
		_active[c] = true


## The clarity the cell's water shows now (SphereWater eases it after a clean-up).
func _clarity(c: int) -> float:
	var clar: Variant = (water.get("_clar") as Dictionary).get(c) if water else null
	return float(clar) if clar != null else 1.0 - cells.junk[c]


func _process(delta: float) -> void:
	if _active.is_empty():
		return
	_done.clear()
	var flying: Dictionary = water.get("_clar_fly") if water else {}
	for c: int in _active:
		var f: Front = _cell[c]
		f.p = move_toward(f.p, 1.0, delta / FADE_S)
		f.cl = _clarity(c)
		_write_cell(f)
		if f.p >= 1.0 and not flying.has(c) and absf(f.cl - (1.0 - cells.junk[c])) < 0.003:
			_done.append(c)
	for c: int in _done:
		_active.erase(c)


func _write_cell(f: Front) -> void:
	for pc: Piece in f.pcs:
		_mm[pc.kind].set_instance_custom_data(pc.slot, Color(f.cl, pc.ph, f.p, pc.amp))


# --- Slots -------------------------------------------------------------------------------------

func _take(kind: int) -> int:
	var fr: Array = _free[kind]
	if not fr.is_empty():
		return int(fr.pop_back())
	var mm: MultiMesh = _mm[kind]
	if _top[kind] >= mm.instance_count:
		_grow(kind)
	var s: int = _top[kind]
	_top[kind] = s + 1
	mm.visible_instance_count = _top[kind]
	return s


## More room: a MultiMesh loses its data when resized, so every live piece of the kind is written again.
func _grow(kind: int) -> void:
	var mm: MultiMesh = _mm[kind]
	mm.instance_count = maxi(32, mm.instance_count * 2)
	mm.visible_instance_count = _top[kind]
	for c: int in _cell:
		var f: Front = _cell[c]
		for pc: Piece in f.pcs:
			if pc.kind == kind and pc.slot >= 0:
				_write(pc, f)


func _write(pc: Piece, f: Front) -> void:
	var mm: MultiMesh = _mm[pc.kind]
	mm.set_instance_transform(pc.slot, pc.xf)
	mm.set_instance_color(pc.slot, pc.col)
	mm.set_instance_custom_data(pc.slot, Color(f.cl, pc.ph, f.p, pc.amp))


# --- Placement ---------------------------------------------------------------------------------

## 0 away from towns, 1 along a town's drowned outskirts (between its quay and the outskirts' edge).
func _town_weight(dir: Vector3) -> float:
	var d: float = INF
	for t: Vector3 in _towns:
		d = minf(d, t.angle_to(dir) * terrain.R)
	return smoothstep(QUAY_M - 15.0, QUAY_M + 15.0, d) * (1.0 - smoothstep(TOWN_M - 70.0, TOWN_M, d))


## fade: dither in (a cell coming into the ring); false for the first fill.
func add_cell(c: int, fade: bool = true) -> void:
	if not _on or _seen.has(c) or cells.state[c] != 5:
		return
	_seen[c] = true
	if cells.has_flag(c, SphereCells.F_SITE) or cells.has_flag(c, SphereCells.F_HUB):
		return  # a site's own water
	var dir: Vector3 = grid.centers[c]
	var w: float = _town_weight(dir)
	if w <= 0.01:
		return
	var land: bool = false
	for k: int in grid.nbr_count[c]:
		if cells.state[grid.nbr[c * SphereGrid.MAX_N + k]] != 5:
			land = true
			break
	if not land:
		return  # only the bank cells: the shallows by the old streets
	_rng.seed = hash(c * 6113 + 2711)
	var origin: Vector3 = dir * (terrain.R + terrain.height(dir) - SphereWater.BELOW_LAND)
	var xf := Transform3D(SphereGrid.frame(dir), origin)
	var inv: Transform3D = xf.affine_inverse()
	# The water surface as SphereWater builds it (a fan over the corners and edge midpoints) and
	# the edges facing land, as WaterLife finds them: [a, b (local, on the surface), may build].
	var corners: PackedVector3Array = grid.corners(c)
	var rim := PackedVector3Array()
	for k: int in corners.size():
		var a0: Vector3 = corners[k].normalized()
		var b0: Vector3 = corners[(k + 1) % corners.size()].normalized()
		for d: Vector3 in [a0, (a0 + b0).normalized()]:
			rim.append(inv * (d * (terrain.R + terrain.height(d) - SphereWater.BELOW_LAND)))
	var banks: Array = []
	for o: int in grid.neighbors(c):
		if cells.state[o] == 5:
			continue
		var od: Vector3 = inv.basis * (grid.centers[o] - dir)
		var best: int = 0
		var bd: float = -INF
		for k: int in corners.size():
			var m: Vector3 = rim[k * 2 + 1]
			var s: float = Vector2(m.x, m.z).dot(Vector2(od.x, od.z))
			if s > bd:
				bd = s
				best = k
		var yard: bool = cells.has_flag(o, SphereCells.F_SITE) or cells.has_flag(o, SphereCells.F_HUB)
		banks.append([rim[best * 2], rim[(best * 2 + 2) % rim.size()], not yard])
	var sea: float = water._sea_of(c) if water else 0.0
	var k_den: float = w * (1.0 + SEA_MORE * sea)
	var f := Front.new()
	for bk: Array in banks:
		if bool(bk[2]):
			_place_edge(f.pcs, xf, rim, banks, bk, k_den)
	_place_buoy(f.pcs, xf, rim, banks, k_den * (0.6 + 0.6 * sea))
	if f.pcs.is_empty():
		return
	f.p = 0.0 if fade else 1.0
	f.cl = _clarity(c)
	_cell[c] = f
	for pc: Piece in f.pcs:
		pc.slot = _take(pc.kind)
		_write(pc, f)
	if fade:
		_active[c] = true


## Along one land-facing edge: a loose row of piles, a railing segment or a lone post (or nothing).
func _place_edge(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array, bk: Array, k: float) -> void:
	var a := Vector2((bk[0] as Vector3).x, (bk[0] as Vector3).z)
	var b := Vector2((bk[1] as Vector3).x, (bk[1] as Vector3).z)
	var along: Vector2 = (b - a).normalized()
	var mid: Vector2 = (a + b) * 0.5
	var into := Vector2(-along.y, along.x)  # off the bank, over the water (the cell's centre is at 0)
	if into.dot(-mid) < 0.0:
		into = -into
	var half: float = a.distance_to(b) * 0.5
	var r0: float = _rng.randf()
	var p_row: float = 0.17 * k
	var p_rail: float = 0.09 * k
	var p_lone: float = 0.1 * k
	if r0 < p_row:
		# A loose row along the bank, 2-4 old piles or posts, gaps and all.
		var n: int = 2 + int(_rng.randf() * 2.6)
		var out0: float = OUT_MIN + 0.2 + _rng.randf() * 1.6
		var step: float = 1.7 + _rng.randf() * 0.8
		var conc: bool = _rng.randf() < 0.3
		var t0: float = -step * (n - 1) * 0.5 + (_rng.randf() - 0.5) * 1.2
		for i: int in n:
			var s_al: float = t0 + step * i + (_rng.randf() - 0.5) * 0.6
			var s_out: float = out0 + (_rng.randf() - 0.5) * 0.9
			var q: Vector2 = mid + along * clampf(s_al, -half - 0.5 * s_out, half + 0.5 * s_out) + into * s_out
			var mixed: bool = _rng.randf() < 0.15  # now and then the other kind in the row
			_post(pcs, xf, rim, banks, q, conc != mixed, _height())
	elif r0 < p_row + p_rail:
		var out_r: float = OUT_MIN + 0.1 + _rng.randf() * 0.8
		var q: Vector2 = mid + along * (_rng.randf() - 0.5) * half * 0.6 + into * out_r
		if WaterLife._bank_dist(q, banks) < OUT_MIN - 0.2:
			return
		var pc := Piece.new()
		pc.kind = RAIL
		pc.ph = _rng.randf()
		var sunk: float = 0.0
		var lean: float = deg_to_rad(-4.0 + 9.0 * _rng.randf())  # about its length, toward the water or the bank
		var roll: float = deg_to_rad(-3.0 + 6.0 * _rng.randf())  # one end a touch lower
		if _rng.randf() < 0.45:  # half-sunk: settled, one end dropped
			sunk = 0.3 + 0.35 * _rng.randf()
			lean = deg_to_rad(8.0 + 16.0 * _rng.randf()) * (1.0 if _rng.randf() < 0.6 else -1.0)
			roll = deg_to_rad(5.0 + 9.0 * _rng.randf()) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var yaw: float = atan2(-along.y, along.x)  # local x along the bank
		var tone: float = _rng.randf()
		pc.col = Color(1.0, 1.0, 1.0).darkened(0.18 * tone)
		pc.col.a = 1.0 - sunk
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, roll)
		pc.xf = xf * Transform3D(bs, Vector3(q.x, WaterLife._surf_y(rim, q) - sunk, q.y))
		pcs.append(pc)
	elif r0 < p_row + p_rail + p_lone:
		# A lone post, or what is left of one: half of these are sunk to the waterline.
		var q: Vector2 = mid + along * (_rng.randf() - 0.5) * half * 1.4 + into * (OUT_MIN + 0.3 + _rng.randf() * 3.0)
		var h: float = _height() if _rng.randf() < 0.5 else -0.06 + 0.2 * _rng.randf()
		_post(pcs, xf, rim, banks, q, _rng.randf() < 0.5, h)


## How tall a pile stands over the water: tall, middling or broken short.
func _height() -> float:
	var r: float = _rng.randf()
	var t: float = _rng.randf()
	return (1.1 + 0.7 * t) if r < 0.45 else ((0.6 + 0.4 * t) if r < 0.8 else (0.22 + 0.25 * t))


## One timber pile (or concrete post) at local q, top h metres over the water; now and then a bag snagged on it.
func _post(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array, q: Vector2, concrete: bool, h: float) -> void:
	var yaw: float = _rng.randf() * TAU
	var tilt: float = deg_to_rad(_rng.randf() * (14.0 if _rng.randf() < 0.3 else 5.0))
	var tilt_dir: float = _rng.randf() * TAU
	var sx: float = 0.85 + 0.35 * _rng.randf()
	var tone: float = _rng.randf()
	var ph: float = _rng.randf()
	var bag: float = _rng.randf()
	var bag_tone: float = _rng.randf()
	if WaterLife._bank_dist(q, banks) < OUT_MIN - 0.3 or q.length() > 5.4:
		return  # on the bank, or over the cell's edge
	var y: float = WaterLife._surf_y(rim, q)
	var lean := Basis(Vector3(cos(tilt_dir), 0.0, sin(tilt_dir)), tilt)
	# A short one is a whole post sunk deeper (its foot stays in the bed), not a squashed one.
	var sy: float = maxf(h, MIN_SCALE_Y)
	var sink: float = sy - h
	var pc := Piece.new()
	pc.kind = POST if concrete else PILE
	pc.ph = ph
	# Weathered timber from silver-brown to near black (tarred); concrete from pale to stained.
	pc.col = Color(1.0, 0.97, 0.93).darkened(0.35 * tone) if not concrete else Color(1.0, 1.0, 0.98).darkened(0.25 * tone)
	pc.col.a = 1.0 - sink
	var foot := Vector3(q.x, y, q.y) - lean.y * sink
	pc.xf = xf * Transform3D(lean * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, sy, sx)), foot)
	pcs.append(pc)
	if bag < (0.2 if not concrete else 0.12) and h > 0.2:
		var b := Piece.new()
		b.kind = BAG
		b.ph = ph
		b.amp = 0.35
		b.col = [Color(0.86, 0.85, 0.8), Color(0.62, 0.7, 0.76), Color(0.7, 0.72, 0.62)][mini(int(bag_tone * 3.0), 2)]
		var bsx: float = sx * (1.0 if not concrete else 1.25)
		b.xf = xf * Transform3D(lean * Basis(Vector3.UP, yaw + 1.7 * bag_tone) * Basis.from_scale(Vector3(bsx, 1.0, bsx)), foot + lean.y * sink)
		pcs.append(b)


## Now and then a faded orange buoy a little way out from the bank (the far side of the cell).
func _place_buoy(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array, k: float) -> void:
	if _rng.randf() > 0.07 * k:
		return
	var away := Vector2.ZERO
	for bk: Array in banks:
		var m: Vector3 = ((bk[0] as Vector3) + (bk[1] as Vector3)) * 0.5
		away -= Vector2(m.x, m.z).normalized()
	if away.length() < 0.2:
		return  # land all round: no room
	var q: Vector2 = away.normalized() * (2.4 + 1.2 * _rng.randf()) + Vector2(_rng.randf() - 0.5, _rng.randf() - 0.5) * 1.2
	if WaterLife._bank_dist(q, banks) < 5.0:
		return
	var pc := Piece.new()
	pc.kind = BUOY
	pc.ph = _rng.randf()
	pc.amp = 1.0
	pc.col = Color(1.0, 1.0, 1.0).darkened(0.2 * _rng.randf())
	var s: float = 0.85 + 0.3 * _rng.randf()
	pc.xf = xf * Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s), Vector3(q.x, WaterLife._surf_y(rim, q), q.y))
	pcs.append(pc)


# --- Meshes and material -----------------------------------------------------------------------

const SHADER: String = """shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
// [water] front: old piles, concrete posts, railings, buoys and snagged bags at a town's waterfront.
// INSTANCE_CUSTOM: r the cell's clarity (0 murky .. 1 clean), g its beat, b presence (dithered in
// as the cell comes into the ring), a bob (buoys, bags).
// COLOR.rgb paint (vertex colour x the piece's tone); COLOR.a 1 - metres the piece's origin sits under
// the waterline (a half-sunk railing), so the weed band stays at the water.
// UV.y what a face is: 0 timber, concrete or iron (wet foot, weed band, scum line), 1 weed hanging
// off a rail (sways; UV.x 0 at its hold .. 1 at its tip), 2 a plastic bag (only while murky), 3 a buoy.
uniform float range_m = 190.0;  // past this from the camera it dithers away (the coast view sees the shore at ~170 m)
varying float v_h;
varying float v_vis;
varying float v_cl;
varying float v_ph;
varying vec3 v_loc;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float ph = cu.g * 6.2832;
	float cls = UV.y;
	vec3 v = VERTEX;
	float vis = clamp(cu.b, 0.0, 1.0);
	if (cls > 0.5 && cls < 1.5) {
		// Weed: a slow drift below its hold.
		float s = UV.x * UV.x;
		v.x += sin(TIME * 0.83 + ph + v.x * 2.1) * 0.035 * s;
		v.z += sin(TIME * 0.61 + ph * 1.7 + v.x * 1.3) * 0.05 * s;
	}
	if (cls > 1.5 && cls < 2.5) {
		// A bag: there while the water is murky; as it clears the bag slips under and is gone.
		float k = 1.0 - smoothstep(0.5, 0.85, cu.r);
		vis *= k;
		v.y -= (1.0 - k) * 0.12;
		v.xz += vec2(sin(TIME * 0.5 + ph), sin(TIME * 0.37 + ph * 2.0)) * 0.015 * UV.x;
	}
	// Metres over the waterline along the piece (the paint's waterline rides a bobbing buoy).
	v_h = v.y * length(MODEL_MATRIX[1].xyz) - (1.0 - COLOR.a);
	v_loc = v;
	if (cu.a > 0.0) {
		// Afloat: a lazy bob and roll on its own beat.
		float rx = sin(TIME * 0.71 + ph * 2.3) * 0.07 * cu.a;
		float rz = sin(TIME * 0.57 + ph * 3.1) * 0.07 * cu.a;
		vec3 w = v;
		w.y += v.x * rz - v.z * rx;
		w.z += v.y * rx;
		w.x -= v.y * rz;
		w.y += (sin(TIME * 0.9 + ph) * 0.03 + sin(TIME * 0.53 + ph * 1.9) * 0.018) * cu.a;
		v = w;
	}
	VERTEX = v;
	v_cl = cu.r;
	v_ph = cu.g;
	float dist = length(MODEL_MATRIX[3].xyz - INV_VIEW_MATRIX[3].xyz);
	v_vis = vis * (1.0 - smoothstep(range_m - 25.0, range_m, dist));
}
float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
void fragment() {
	if (v_vis < 0.999 && v_vis <= ign(FRAGCOORD.xy)) {
		discard;
	}
	float clean = smoothstep(0.15, 0.85, v_cl);
	float murk = 1.0 - clean;
	float cls = UV.y;
	float h = v_h;
	vec3 col = COLOR.rgb;
	float rough = 0.85;
	float spec = 0.3;
	float wet = 1.0 - smoothstep(0.0, 0.8, h);  // the splash zone, darker and damp
	float under = 1.0 - smoothstep(-0.08, 0.01, h);
	if (cls < 0.5) {
		// The weed band: from under the water to a ragged line 0.12-0.36 m up; slimy brown on
		// murky water, fresh green (yellow-green at its top) on clean.
		vec3 p = v_loc;
		float rag = 0.5 + 0.28 * sin(p.x * 13.0 + p.z * 9.0 + v_ph * 6.3) + 0.22 * sin(p.z * 23.0 - p.x * 17.0 + v_ph * 11.0 + p.y * 4.0);
		float top = 0.12 + 0.24 * rag;
		float band = 1.0 - smoothstep(top - 0.035, top + 0.015, h);
		vec3 hi = mix(vec3(0.25, 0.2, 0.11), vec3(0.2, 0.29, 0.07), clean);
		vec3 lo = mix(vec3(0.1, 0.085, 0.05), vec3(0.05, 0.12, 0.04), clean);
		vec3 moss = mix(lo, hi, smoothstep(-0.06, top, h));
		col = mix(col, col * vec3(0.8, 0.76, 0.66), murk * 0.55);  // grime on everything over murky water
		col *= mix(1.0, 0.58, wet);
		col = mix(col, moss, band);
		// Murky: a pale-brown line of dirty foam caught at the water.
		float scum = (1.0 - smoothstep(0.012, 0.055, abs(h - 0.025))) * murk;
		col = mix(col, vec3(0.38, 0.33, 0.22), scum * 0.85);
		rough = mix(0.9, mix(0.62, 0.32, clean), max(wet, band));
		spec = mix(0.25, 0.5, max(wet, band));
	} else if (cls < 1.5) {
		col = mix(vec3(0.19, 0.16, 0.08), vec3(0.12, 0.24, 0.06), clean) * (0.7 + 0.5 * col.g);
		rough = 0.45;
		spec = 0.45;
	} else if (cls < 2.5) {
		col *= mix(1.0, 0.75, wet * 0.5);
		rough = 0.4;
		spec = 0.5;
	} else {
		// The buoy: faded paint, a grimy waterline, and below it dark.
		col *= mix(1.0, 0.7, (1.0 - smoothstep(0.0, 0.12, h)) * (0.4 + 0.6 * murk));
		rough = 0.55;
		spec = 0.4;
	}
	// Under the water: dark, and tinted by it.
	col = mix(col, col * mix(vec3(0.42, 0.38, 0.26), vec3(0.3, 0.4, 0.38), clean), under);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""


func _build_kit() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	var meshes: Array[Mesh] = [_pile_mesh(), _post_mesh(), _rail_mesh(), _buoy_mesh(), _bag_mesh()]
	_free.clear()
	_top.resize(KIND_COUNT)
	for k: int in KIND_COUNT:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[k]
		mm.instance_count = 32
		mm.visible_instance_count = 0
		var big: float = terrain.R * 1.2  # pieces lie all over the ring: a fixed box round the globe
		mm.custom_aabb = AABB(Vector3.ONE * -big, Vector3.ONE * big * 2.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = ["Piles", "Posts", "Rails", "Buoys", "Bags"][k]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mm.append(mm)
		_free.append([])
		_top[k] = 0


## A triangle with a flat normal facing `out`, wound for Godot's front face; uv per vertex (UV.x, UV.y).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, out: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	var fwd: bool = n.dot(out) > 0.0
	var fn: Vector3 = n.normalized() if fwd else -n.normalized()
	var pts: Array = [[a, ca, ua], [c, cc, uc], [b, cb, ub]] if fwd else [[a, ca, ua], [b, cb, ub], [c, cc, uc]]
	for e: Array in pts:
		st.set_normal(fn)
		st.set_color(e[1])
		st.set_uv(e[2])
		st.add_vertex(e[0])


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3, uv := Vector2.ZERO) -> void:
	_tri(st, a, b, c, col, col, col, out, uv, uv, uv)
	_tri(st, a, c, d, col, col, col, out, uv, uv, uv)


## A four-sided bar from p0 to p1 (no ends), for railings and rebar. 8 triangles.
static func _bar(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float, c0: Color, c1: Color, uv := Vector2.ZERO) -> void:
	var ax: Vector3 = (p1 - p0).normalized()
	var s: Vector3 = ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var t: Vector3 = ax.cross(s).normalized() * r
	var ring: Array[Vector3] = [s, t, -s, -t]
	for i: int in 4:
		var d0: Vector3 = ring[i]
		var d1: Vector3 = ring[(i + 1) % 4]
		var col: Color = c0 if i % 2 == 0 else c1
		_quad(st, p0 + d0, p0 + d1, p1 + d1, p1 + d0, col, d0 + d1, uv)


## A timber pile: six weathered faces tapering a little, the top broken off ragged. Unit height over
## the waterline (y 0; scaled per pile), 0.9 under it. 18 triangles.
static func _pile_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 6
	var tops: Array[float] = [1.0, 0.88, 0.95, 0.8, 0.92, 0.85]
	var face: Array[Color] = [Color(0.4, 0.34, 0.27), Color(0.35, 0.3, 0.24), Color(0.38, 0.32, 0.25), Color(0.33, 0.28, 0.22), Color(0.37, 0.31, 0.24), Color(0.36, 0.31, 0.25)]
	var grain := Color(0.5, 0.44, 0.35)
	var cap := Vector3(0.02, 0.86, -0.01)
	for i: int in n:
		var j: int = (i + 1) % n
		var d0 := Vector3(cos(TAU * i / n), 0.0, sin(TAU * i / n))
		var d1 := Vector3(cos(TAU * j / n), 0.0, sin(TAU * j / n))
		var b0: Vector3 = d0 * 0.17 + Vector3(0.0, -0.9, 0.0)
		var b1: Vector3 = d1 * 0.17 + Vector3(0.0, -0.9, 0.0)
		var t0: Vector3 = d0 * 0.145 + Vector3(0.0, tops[i], 0.0)
		var t1: Vector3 = d1 * 0.145 + Vector3(0.0, tops[j], 0.0)
		_quad(st, b0, b1, t1, t0, face[i], d0 + d1)
		_tri(st, t0, t1, cap, grain, grain, grain.darkened(0.15), Vector3.UP + (d0 + d1) * 0.3)
	return st.commit()


## A square concrete post, one top corner broken away and two bent rebar ends showing. Top ~0.95
## over the waterline (scaled per post), 0.9 under it. 36 triangles.
static func _post_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = 0.15
	var cs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var tops: Array[float] = [0.95, 0.92, 0.68, 0.9]  # corner 2 broken away
	var side: Array[Color] = [Color(0.6, 0.59, 0.55), Color(0.54, 0.53, 0.5), Color(0.57, 0.56, 0.52), Color(0.51, 0.5, 0.47)]
	var top_c := Color(0.64, 0.62, 0.58)
	var cap := Vector3(-0.02, 0.9, -0.02)
	for i: int in 4:
		var j: int = (i + 1) % 4
		var b0 := Vector3(cs[i].x * hw, -0.9, cs[i].y * hw)
		var b1 := Vector3(cs[j].x * hw, -0.9, cs[j].y * hw)
		var t0 := Vector3(cs[i].x * hw, tops[i], cs[i].y * hw)
		var t1 := Vector3(cs[j].x * hw, tops[j], cs[j].y * hw)
		var out := Vector3(cs[i].x + cs[j].x, 0.0, cs[i].y + cs[j].y)
		_quad(st, b0, b1, t1, t0, side[i], out)
		var broken: bool = i == 1 or i == 2
		_tri(st, t0, t1, cap, top_c if not broken else top_c.darkened(0.12), top_c if not broken else top_c.darkened(0.12), top_c, Vector3.UP + out * 0.2)
	var rust := Color(0.34, 0.18, 0.1)
	var rust2 := Color(0.27, 0.15, 0.09)
	for rb: Array in [[Vector3(0.09, 0.66, 0.08), Vector3(0.12, 0.86, 0.1), Vector3(0.2, 0.95, 0.06)], [Vector3(0.05, 0.7, 0.11), Vector3(0.06, 0.92, 0.13), Vector3(0.04, 1.02, 0.2)]]:
		_bar(st, rb[0], rb[1], 0.011, rust, rust2)
		_bar(st, rb[1], rb[2], 0.011, rust2, rust)
	return st.commit()


## A rusty railing segment 2.4 m long (along x): two posts, a sagging top rail, a mid rail, and
## strands of weed hanging off the rails. Posts reach 0.9 under the waterline. 68 triangles.
static func _rail_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rust := Color(0.36, 0.2, 0.12)
	var rust_d := Color(0.28, 0.16, 0.1)
	var paint := Color(0.2, 0.33, 0.33)  # what is left of the quay's teal paint
	for x: float in [-1.1, 1.1]:
		_bar(st, Vector3(x, -0.9, 0.0), Vector3(x, 1.0, 0.0), 0.028, rust, rust_d)
	var top0 := Vector3(-1.22, 0.99, 0.0)
	var top1 := Vector3(0.25, 0.9, 0.0)  # bent down where something hit it
	var top2 := Vector3(1.22, 0.97, 0.0)
	_bar(st, top0, top1, 0.026, paint, rust)
	_bar(st, top1, top2, 0.026, rust, paint.lerp(rust, 0.5))
	_bar(st, Vector3(-1.15, 0.52, 0.0), Vector3(1.15, 0.5, 0.0), 0.02, rust_d, paint.lerp(rust, 0.6))
	# Weed: [hold, length, width, tone]; hung from the rails, flat ribbons that taper and curl.
	var strands: Array = [
		[Vector3(-0.85, 0.97, 0.0), 0.62, 0.07, 0.9], [Vector3(-0.55, 0.95, 0.0), 0.34, 0.05, 1.0],
		[Vector3(0.1, 0.91, 0.0), 0.72, 0.08, 0.8], [Vector3(0.75, 0.93, 0.0), 0.45, 0.06, 0.95],
		[Vector3(-0.3, 0.51, 0.0), 0.5, 0.07, 0.85], [Vector3(0.4, 0.5, 0.0), 0.42, 0.06, 1.0],
		[Vector3(0.95, 0.5, 0.0), 0.3, 0.05, 0.9],
	]
	for s: Array in strands:
		var hold: Vector3 = s[0]
		var ln: float = s[1]
		var wd: float = s[2]
		var tone := Color(float(s[3]), float(s[3]), float(s[3]))
		var m: Vector3 = hold + Vector3(0.03, -ln * 0.5, 0.025)
		var tip: Vector3 = hold + Vector3(-0.02, -ln, 0.05)
		var a0: Vector3 = hold + Vector3(-wd * 0.5, 0.0, 0.0)
		var a1: Vector3 = hold + Vector3(wd * 0.5, 0.0, 0.0)
		var m0: Vector3 = m + Vector3(-wd * 0.35, 0.0, 0.0)
		var m1: Vector3 = m + Vector3(wd * 0.35, 0.0, 0.0)
		var face := Vector3(0.0, 0.0, 1.0)
		_tri(st, a0, a1, m1, tone, tone, tone, face, Vector2(0.0, 1.0), Vector2(0.0, 1.0), Vector2(0.5, 1.0))
		_tri(st, a0, m1, m0, tone, tone, tone, face, Vector2(0.0, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0))
		_tri(st, m0, m1, tip, tone, tone, tone, face, Vector2(0.5, 1.0), Vector2(0.5, 1.0), Vector2(1.0, 1.0))
	return st.commit()


## A mooring buoy, sun-faded orange with a paler top and a grimy lower half, a small iron eye on
## top. Radius 0.32, its middle a little over the waterline. 56 triangles.
static func _buoy_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 8
	var r: float = 0.32
	var cy: float = 0.06
	var lats: Array[float] = [90.0, 48.0, 8.0, -34.0, -90.0]
	var cols: Array[Color] = [Color(0.84, 0.55, 0.35), Color(0.8, 0.41, 0.17), Color(0.72, 0.35, 0.14), Color(0.42, 0.24, 0.12)]
	var uv := Vector2(0.0, 3.0)
	for band: int in 4:
		var la0: float = deg_to_rad(lats[band])
		var la1: float = deg_to_rad(lats[band + 1])
		for i: int in n:
			var o0: float = TAU * i / n
			var o1: float = TAU * (i + 1) / n
			var p00 := Vector3(cos(o0) * cos(la0), sin(la0), sin(o0) * cos(la0)) * r + Vector3(0.0, cy, 0.0)
			var p01 := Vector3(cos(o1) * cos(la0), sin(la0), sin(o1) * cos(la0)) * r + Vector3(0.0, cy, 0.0)
			var p10 := Vector3(cos(o0) * cos(la1), sin(la1), sin(o0) * cos(la1)) * r + Vector3(0.0, cy, 0.0)
			var p11 := Vector3(cos(o1) * cos(la1), sin(la1), sin(o1) * cos(la1)) * r + Vector3(0.0, cy, 0.0)
			var out: Vector3 = (p00 + p01 + p10 + p11) * 0.25 - Vector3(0.0, cy, 0.0)
			var col: Color = cols[band] if i % 2 == 0 else cols[band].darkened(0.05)
			if band == 0:
				_tri(st, p00, p10, p11, col, col, col, out, uv, uv, uv)
			elif band == 3:
				_tri(st, p00, p01, p10, col, col, col, out, uv, uv, uv)
			else:
				_quad(st, p00, p01, p11, p10, col, out, uv)
	var eye := Color(0.22, 0.14, 0.1)
	_bar(st, Vector3(0.0, cy + r - 0.02, 0.0), Vector3(0.0, cy + r + 0.11, 0.0), 0.025, eye, eye.darkened(0.2), uv)
	return st.commit()


## A plastic bag caught round a pile at the waterline: a crumpled sleeve over most of the way round
## and a flap trailing on the water. Fits a pile of radius ~0.16 (scaled per post). 14 triangles.
static func _bag_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 6
	var lo: Array[float] = [-0.05, -0.03, -0.07, -0.02, -0.06, -0.04, -0.05]
	var hi: Array[float] = [0.12, 0.2, 0.15, 0.24, 0.17, 0.1, 0.06]
	var rr: Array[float] = [0.18, 0.195, 0.175, 0.2, 0.185, 0.19, 0.2]
	var c0 := Color(0.95, 0.95, 0.93)
	var c1 := Color(0.82, 0.81, 0.78)
	var span: float = deg_to_rad(230.0)
	var last := Vector3.ZERO
	for i: int in n:
		var a0: float = span * i / n
		var a1: float = span * (i + 1) / n
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var u := Vector2(0.0, 2.0)
		_quad(st, d0 * rr[i] + Vector3(0.0, lo[i], 0.0), d1 * rr[i + 1] + Vector3(0.0, lo[i + 1], 0.0), d1 * rr[i + 1] + Vector3(0.0, hi[i + 1], 0.0), d0 * rr[i] + Vector3(0.0, hi[i], 0.0), c0 if i % 2 == 0 else c1, d0 + d1, u)
		last = d1 * rr[i + 1]
	# The flap: from the sleeve's end out over the water, lying on it.
	var tang := Vector3(-last.z, 0.0, last.x).normalized()
	var f0: Vector3 = last + Vector3(0.0, 0.05, 0.0)
	var f1: Vector3 = last + Vector3(0.0, -0.02, 0.0)
	var f2: Vector3 = last + tang * 0.3 + last.normalized() * 0.12 + Vector3(0.0, 0.0, 0.0)
	_tri(st, f0, f1, f2, c1, c1, c0, Vector3.UP, Vector2(0.0, 2.0), Vector2(0.0, 2.0), Vector2(1.0, 2.0))
	_tri(st, f0, f2, last + tang * 0.18 + Vector3(0.0, 0.01, 0.0), c1, c0, c0, Vector3.UP, Vector2(0.0, 2.0), Vector2(1.0, 2.0), Vector2(0.6, 2.0))
	return st.commit()
