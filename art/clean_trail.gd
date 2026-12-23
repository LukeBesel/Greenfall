class_name CleanTrail
extends Node
## [fx] The clean trail: the ground turns clean exactly where junk was taken, so a sweep leaves a
## visible path behind Lumi (and behind a robot), and the dirt that is left lies where junk still
## lies. (Before: a hex's dirt thinned out in noise blotches that had nothing to do with the work.)
##
## A small map round Lumi (SIZE_M square on the local tangent plane, TEX px, RG8). Red is the
## swept strip, green is contact shade under remaining pieces. Both share one filtered sample.
## A reload restores discs round removed pieces from SphereField.piece_alive. The strip Lumi
## brushed between pieces also survives changes of map centre during play. No new save data.
## A cell whose junk left changed is looked at again, whoever cleared it.
## When Lumi nears the map's edge a new map is drawn round him over a few frames (BUDGET_US a frame)
## and swapped in whole.
##
## A hex that counts as clean (EventBus.hex_cleaned) loses its last dirt in one wipe outward from
## Lumi (reveal_* uniforms): the quiet event of a finished hex.

const TEX: int = 256
const SIZE_M: float = 76.8  ## 0.3 m a texel
const KEEP_M: float = 24.0  ## re-centre when less than this is left to the map's edge
const RINGS: int = 5        ## cells round Lumi that are looked at (10 m cells)
const BUDGET_US: int = 1200
const WIPE_M_S: float = 9.0
const WIPE_EDGE_M: float = 1.6

## A sweep can pass under an appliance or graze another piece across a border.
## Keep their contributions separate until upload, including values above 255.
## Each map has a different tangent plane, so it needs its own positions.
class Footprints:
	var removed: Dictionary[int, bool] = {}
	var pieces: Dictionary[int, PackedInt32Array] = {}
	var at: Dictionary[int, PackedVector3Array] = {}
	var weight := PackedInt32Array()

	func _init() -> void:
		weight.resize(TEX * TEX)


var patch: Node3D
var _field: SphereField
var _mat: ShaderMaterial
var _tex: ImageTexture
var _data := PackedByteArray()
var _dir := Vector3.ZERO      # the map's centre (unit); ZERO = no map yet
var _ax := Vector3.RIGHT
var _az := Vector3.BACK
var _cells := PackedInt32Array()
var _left: Dictionary = {}    # cell -> junk left when last looked at
var _feet := Footprints.new()
var _dirty: bool = false
var _scan: int = 0
# The next map, while it is drawn.
var _n_data := PackedByteArray()
var _n_dir := Vector3.ZERO
var _n_ax := Vector3.RIGHT
var _n_az := Vector3.BACK
var _n_cells := PackedInt32Array()
var _n_feet: Footprints
var _n_left: Dictionary = {}
# Hold about a street of overlapping brush marks in world space. This
# includes the gaps between pieces where no removal can rebuild the strip.
const BRUSH_LIMIT := 320
var _path := PackedVector4Array()
var _n_path := PackedVector4Array()
var _n_brush := 0
var _n_i: int = -1            # index into _n_cells; -1 = not drawing
var _wipe_cell := -1
var _wipe_origin := Vector3.ZERO
var _wipe_center := Vector3.ZERO
var _wipe_r: float = -1.0
var _wipe_max: float = 0.0
var stamps: int = 0           # (for checks) discs drawn since the start
## Other ground materials that show the trail (paving, litter): add the trail_* uniforms of
## sphere_ground.gdshader to the shader and register the material here.
static var extra_mats: Array[ShaderMaterial] = []


static func register(m: ShaderMaterial) -> void:
	if m != null and not extra_mats.has(m):
		extra_mats.append(m)
		# A streamed street or a newly repaired lot can appear after the
		# current map was uploaded. Bind it now, even while Lumi stands still.
		if live != null and live._dir != Vector3.ZERO and live._tex != null:
			live._bind_surface(m)


## The trail of the Lumi in play (null before the world is up): CleanTrail.sweep() draws into it.
static var live: CleanTrail
var _dust_t: float = 0.0


func _ready() -> void:
	EventBus.hex_cleaned.connect(_on_hex_cleaned)
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


## [fx] The continuous sweep (track G9 calls it each physics tick while the scoop is taking): the
## strip between two scoop centres, `half_width_m` to each side, is swept at once, so the path
## behind Lumi is one strip as wide as the scoop, not a row of blobs round pieces. `took`: pieces
## went in this tick (a low puff of dust at the leading edge, at most every DUST_GAP_S).
## Not saved: after a load the map is the dead pieces' discs again.
const DUST_GAP_S: float = 0.35
const LAG_S: float = 0.2
var _pending: Array = []  # [due time, from, to, half width]
var _clock: float = 0.0

static func sweep(from: Vector3, to: Vector3, half_width_m: float = 1.1, took: bool = false) -> void:
	var t: CleanTrail = live
	if t == null or t._dir == Vector3.ZERO or to.dot(t._dir) <= 0.0:
		return
	# Laid down LAG_S behind the scoop (a hard front under his feet read as a switch, not a sweep).
	t._pending.append([t._clock + LAG_S, from, to, half_width_m])
	if took and t._dust_t <= 0.0:
		t._dust_t = DUST_GAP_S
		Vfx.burst("dust", to + to.normalized() * 0.06, FxPalette.dust(0.35), 0.3)


## Real crew bodies can work hundreds of metres away. Keep their brush
## marks local so off-screen work cannot evict the street Lumi just swept.
func covers_pickup(field: SphereField, at: Vector3) -> bool:
	return field == _field and patch != null and at.dot(_dir) > 0.0 \
			and patch.global_position.distance_squared_to(at) <= KEEP_M * KEEP_M and _edge_room(at) >= 1.0


func _bind() -> bool:
	if _mat != null:
		return true
	var w: Node = patch.get("world") if patch else null
	var so: Node = w.get("orbit") if w else null
	var globe: Node = so.get("globe") if so else null
	if globe == null or globe.get("streamer") == null or globe.get("field") == null:
		return false
	var m: ShaderMaterial = globe.streamer.material as ShaderMaterial
	if m == null or (w.get("building") != null and bool(w.get("building"))):
		return false
	_field = globe.field as SphereField
	_mat = m
	_data.resize(TEX * TEX * 2)
	_tex = ImageTexture.create_from_image(Image.create_from_data(TEX, TEX, false, Image.FORMAT_RG8, _data))
	return true


func _process(delta: float) -> void:
	if patch == null or not _bind():
		return
	var pos: Vector3 = patch.global_position
	if _n_i < 0 and (_dir == Vector3.ZERO or _edge_room(pos) < KEEP_M):
		_begin(pos)
	var started: int = Time.get_ticks_usec()
	if _dir != Vector3.ZERO:
		_look()
	if _n_i >= 0 and Time.get_ticks_usec() - started < BUDGET_US:
		_budget_us = FrameShare.take(&"trail", BUDGET_US)
		if _budget_us > 0:
			_draw_next(Time.get_ticks_usec())
	FrameShare.used(&"trail", Time.get_ticks_usec() - started)
	_dust_t = maxf(0.0, _dust_t - delta)
	_clock += delta
	while not _pending.is_empty() and float(_pending[0][0]) <= _clock:
		var seg: Array = _pending.pop_front()
		_lay(seg[1], seg[2], seg[3])
	if _dirty:
		_dirty = false
		_tex.update(Image.create_from_data(TEX, TEX, false, Image.FORMAT_RG8, _data))
	if _wipe_cell >= 0:
		_advance_wipe(delta)


func _advance_wipe(delta: float) -> void:
	_wipe_r += WIPE_M_S * delta
	if _wipe_r > _wipe_max or Settings.reduced_motion:
		_wipe_cell = -1
		_wipe_r = -1.0
		_mat.set_shader_parameter("reveal_cell", -1.0)
		for m in extra_mats:
			m.set_shader_parameter("reveal_cell", -1.0)
		return
	_mat.set_shader_parameter("reveal_r", _wipe_r)
	for m in extra_mats:
		m.set_shader_parameter("reveal_r", _wipe_r)



## Metres from `pos` to the nearest edge of the map.
func _edge_room(pos: Vector3) -> float:
	return SIZE_M * 0.5 - maxf(absf(pos.dot(_ax)), absf(pos.dot(_az)))


func _begin(pos: Vector3) -> void:
	_n_dir = pos.normalized()
	var b: Basis = SphereGrid.frame(_n_dir)
	_n_ax = b.x
	_n_az = b.z
	_n_data = PackedByteArray()
	_n_data.resize(TEX * TEX * 2)
	_n_cells = PackedInt32Array(_field.hexes_near(pos, RINGS))
	_n_feet = Footprints.new()
	_n_left = {}
	# Anything laid after this snapshot goes straight onto both maps
	# in _lay, even if the paint budget takes several frames.
	_n_path = _path.duplicate()
	_n_brush = 0
	_n_i = 0


var _budget_us: int = BUDGET_US  # this frame's part of it (FrameShare)


func _draw_next(t0: int) -> void:
	while _n_i < _n_cells.size():
		var c: int = _n_cells[_n_i]
		_stamp_cell(c, _n_data, _n_ax, _n_az, _n_feet)
		_n_left[c] = _field.hex_left[c] if _field.materialized[c] == 1 else -2.0
		_n_i += 1
		if Time.get_ticks_usec() - t0 > _budget_us:
			return
	# Paint under the same frame budget as the piece discs. Never project
	# the last street onto the other side of the globe after a pod trip.
	while _n_brush < _n_path.size():
		var mark := _n_path[_n_brush]
		_n_brush += 1
		var at := Vector3(mark.x, mark.y, mark.z)
		if at.dot(_n_dir) > 0.0:
			var local := Vector2(at.dot(_n_ax), at.dot(_n_az))
			if maxf(absf(local.x), absf(local.y)) <= SIZE_M * 0.5 + mark.w:
				stamp(_n_data, local, mark.w)
		if Time.get_ticks_usec() - t0 > _budget_us:
			return
	_n_path.clear()
	# Whole: swap it in. Carry the stamp-time snapshot to avoid revisiting
	# every live piece. _look still catches any cells streamed since.
	_data = _n_data
	_dir = _n_dir
	_ax = _n_ax
	_az = _n_az
	_cells = _n_cells
	_feet = _n_feet
	_n_feet = null
	_left = _n_left
	_n_i = -1
	_scan = 0
	_dirty = true
	for m: ShaderMaterial in [_mat] + extra_mats:
		_bind_surface(m)


func _bind_surface(m: ShaderMaterial) -> void:
	m.set_shader_parameter("trail_tex", _tex)
	m.set_shader_parameter("trail_ax", _ax)
	m.set_shader_parameter("trail_az", _az)
	m.set_shader_parameter("trail_dir", _dir)
	m.set_shader_parameter("trail_size", SIZE_M)
	_bind_wipe(m)


func _bind_wipe(m: ShaderMaterial) -> void:
	m.set_shader_parameter("reveal_cell", float(_wipe_cell))
	if _wipe_cell >= 0:
		m.set_shader_parameter("reveal_from", _wipe_origin)
		m.set_shader_parameter("reveal_r", _wipe_r)
		m.set_shader_parameter("reveal_edge", WIPE_EDGE_M)


## Magnet pulls and collider corrections move live junk without changing
## the amount left. Recheck the affected cell once on the next budgeted
## look, even if several physics ticks moved pieces before the next frame.
static func piece_moved(field: SphereField, cell: int) -> void:
	var t := live
	if not t or field != t._field:
		return
	t._left.erase(cell)
	if t._n_i >= 0 and t._n_left.has(cell):
		# Keep this entry present so _look can refresh both maps. For a
		# newly visible cell, its first look after the swap will do it.
		t._n_left[cell] = -1.0


## Cells whose junk left changed since the last look get their new dead pieces stamped.
func _look() -> void:
	var t0: int = Time.get_ticks_usec()
	var n: int = _cells.size()
	for k: int in n:
		var c: int = _cells[(_scan + k) % n]
		var l: float = _field.hex_left[c] if _field.materialized[c] == 1 else -2.0
		if float(_left.get(c, -1.0)) == l:
			continue
		_left[c] = l
		if _stamp_cell(c, _data, _ax, _az, _feet) > 0:
			_dirty = true
		# The scoop keeps working while the map is redrawn. A removal
		# in the overlap must survive the swap without a flash of shade.
		if _n_i >= 0 and _n_left.has(c):
			_stamp_cell(c, _n_data, _n_ax, _n_az, _n_feet)
			_n_left[c] = l
		if Time.get_ticks_usec() - t0 > BUDGET_US:
			_scan = (_scan + k + 1) % n
			return


## One strip of the sweep into the live map (a re-centred map takes it too: world points).
func _lay(from: Vector3, to: Vector3, half_width_m: float) -> void:
	_strip(_data, _ax, _az, from, to, half_width_m)
	_remember(from, to, half_width_m)
	if _n_i >= 0:
		_strip(_n_data, _n_ax, _n_az, from, to, half_width_m)
	_dirty = true


## Keep discs, not connected lines. When Lumi jumps, fills the hopper, or
## turns the tool off there must never be a clean shortcut across the gap.
func _remember(from: Vector3, to: Vector3, radius: float) -> void:
	var spacing := clampf(radius * 0.45, 0.15, 0.68)
	var steps := maxi(1, ceili(from.distance_to(to) / spacing))
	for i: int in steps + 1:
		var p := from.lerp(to, float(i) / float(steps))
		if not _path.is_empty():
			var prev := _path[-1]
			if is_equal_approx(radius, prev.w) and p.distance_squared_to(Vector3(prev.x, prev.y, prev.z)) < spacing * spacing * 0.8:
				continue
		_path.append(Vector4(p.x, p.y, p.z, radius))
	if _path.size() > BRUSH_LIMIT:
		_path = _path.slice(_path.size() - BRUSH_LIMIT + 32)


static func _strip(data: PackedByteArray, ax: Vector3, az: Vector3, from: Vector3, to: Vector3, half_width_m: float) -> void:
	var a := Vector2(from.dot(ax), from.dot(az))
	var b := Vector2(to.dot(ax), to.dot(az))
	var n: int = maxi(1, int(ceil(a.distance_to(b) / maxf(half_width_m * 0.5, 0.15))))
	for k: int in n + 1:
		stamp(data, a.lerp(b, float(k) / float(n)), half_width_m)


## On a changed cell, adjust only new, moved or lifted contacts. Piles settle
## and keep-outs can shift an item before it goes into the scoop. Subtract at
## the position we actually drew, even if the item has since moved.
func _stamp_cell(c: int, data: PackedByteArray, ax: Vector3, az: Vector3, feet: Footprints) -> int:
	if _field.materialized[c] == 0 or _field.hex_water[c] == 1:
		return 0
	var ids: PackedInt32Array = _field.hex_pieces[c]
	var alive := _field.piece_alive
	var positions := _field.piece_pos
	var volumes := _field.piece_model_vol
	var placed: PackedVector3Array = feet.at.get(c, PackedVector3Array())
	var n := 0
	var changed := false
	# The collider tidy pass can remove IDs altogether. Rebuild just
	# this cell and leave any overlapping neighbors' contacts intact.
	if placed.size() != ids.size():
		for i: int in placed.size():
			var p := placed[i]
			if p != Vector3.INF:
				_contact(data, feet.weight, Vector2(p.dot(ax), p.dot(az)), volumes[feet.pieces[c][i]], -1)
				changed = true
		placed.resize(ids.size())
		placed.fill(Vector3.INF)
		feet.pieces[c] = ids
		feet.at[c] = placed
	for i: int in ids.size():
		var pid := ids[i]
		var p := positions[pid]
		var old := placed[i]
		if alive[pid] != 0 and old == p:
			continue
		if old != Vector3.INF:
			_contact(data, feet.weight, Vector2(old.dot(ax), old.dot(az)), volumes[pid], -1)
			placed[i] = Vector3.INF
			changed = true
		if alive[pid] != 0:
			placed[i] = p
			if _contact(data, feet.weight, Vector2(p.dot(ax), p.dot(az)), volumes[pid], 1):
				changed = true
		elif not feet.removed.has(pid):
			feet.removed[pid] = true
			stamp(data, Vector2(p.dot(ax), p.dot(az)), 0.85 + 0.3 * float(_field.piece_size[pid]))
			n += 1
	stamps += n
	return n + int(changed)


## A 30 cm texel is wider than a can. Keep its contact tucked under the
## base, with a broader penumbra for sacks and appliances. One bilinear
## sample of the sweep map shades all of them, with no extra geometry.
static func _contact(data: PackedByteArray, weight: PackedInt32Array, at: Vector2, volume: float, sign_i: int) -> bool:
	var px: float = at.x * (float(TEX) / SIZE_M) + TEX * 0.5 - 0.5
	var py: float = at.y * (float(TEX) / SIZE_M) + TEX * 0.5 - 0.5
	var ix: int = floori(px)
	var iy: int = floori(py)
	if ix < 0 or iy < 0 or ix >= TEX - 1 or iy >= TEX - 1:
		return false
	var strength := clampf(86.0 + volume * 95.0, 128.0, 255.0)
	var falloff := strength * (1.0 if volume < 0.65 else 0.7)
	var dx := px - ix
	var dy := py - iy
	# The other three taps differ only by the step in squared distance.
	# Compute it once per axis when rebuilding a whole street of contacts.
	var value := strength - falloff * (dx * dx + dy * dy)
	var right := falloff * (2.0 * dx - 1.0)
	var down := falloff * (2.0 * dy - 1.0)
	var i := iy * TEX + ix
	weight[i] += sign_i * maxi(0, int(value))
	weight[i + 1] += sign_i * maxi(0, int(value + right))
	data[i * 2 + 1] = mini(255, weight[i])
	data[i * 2 + 3] = mini(255, weight[i + 1])
	i += TEX
	weight[i] += sign_i * maxi(0, int(value + down))
	weight[i + 1] += sign_i * maxi(0, int(value + down + right))
	data[i * 2 + 1] = mini(255, weight[i])
	data[i * 2 + 3] = mini(255, weight[i + 1])
	return true


## A soft disc of radius r (m) at map point `at` (m from the centre), kept with max.
static func stamp(data: PackedByteArray, at: Vector2, r: float) -> void:
	var stride: int = 2 if data.size() == TEX * TEX * 2 else 1
	var k: float = float(TEX) / SIZE_M
	var cx: float = at.x * k + TEX * 0.5
	var cy: float = at.y * k + TEX * 0.5
	var rp: float = r * k
	var x0: int = maxi(0, int(floor(cx - rp - 1.0)))
	var x1: int = mini(TEX - 1, int(ceil(cx + rp + 1.0)))
	var y0: int = maxi(0, int(floor(cy - rp - 1.0)))
	var y1: int = mini(TEX - 1, int(ceil(cy + rp + 1.0)))
	var out2: float = (rp + 0.75) * (rp + 0.75)  # nothing is drawn from here out
	for y: int in range(y0, y1 + 1):
		var dy: float = float(y) + 0.5 - cy
		var dy2: float = dy * dy
		if dy2 >= out2:
			continue
		var idx: int = (y * TEX + x0) * stride
		for x: int in range(x0, x1 + 1):
			if data[idx] < 255:
				var dx: float = float(x) + 0.5 - cx
				var d2: float = dx * dx + dy2
				if d2 < out2:
					var v: int = int(minf((rp - sqrt(d2)) / 1.5 + 0.5, 1.0) * 255.0)
					if v > data[idx]:
						data[idx] = v
			idx += stride


## How swept the map says a world point is (0..1); -1 outside the map. For checks.
func swept_at(p: Vector3) -> float:
	if _dir == Vector3.ZERO or p.dot(_dir) <= 0.0:
		return -1.0
	var k: float = float(TEX) / SIZE_M
	var x: int = int(floor(p.dot(_ax) * k + TEX * 0.5))
	var y: int = int(floor(p.dot(_az) * k + TEX * 0.5))
	if x < 0 or y < 0 or x >= TEX or y >= TEX:
		return -1.0
	var stride: int = 2 if _data.size() == TEX * TEX * 2 else 1
	return float(_data[(y * TEX + x) * stride]) / 255.0


func _on_hex_cleaned(hid: int, center: Vector3, _bonus: BigNum) -> void:
	if _mat == null or patch == null or Settings.reduced_motion:
		return
	var hs: float = _field.hex_size
	var at := patch.global_position
	var distance := at.distance_to(center)
	# Every working crew emits hex_cleaned, even on the other side of
	# the planet. Keep the nearby finish visible as crews work elsewhere.
	if distance > SIZE_M * 0.5:
		return
	if _wipe_cell >= 0 and distance > hs and distance > at.distance_to(_wipe_center):
		return
	_wipe_cell = hid
	_wipe_center = center
	_wipe_origin = at if distance <= hs * 1.5 else center
	_wipe_max = _wipe_origin.distance_to(center) + hs * 1.3 + WIPE_EDGE_M
	_wipe_r = 0.0
	_bind_wipe(_mat)
	for m in extra_mats:
		_bind_wipe(m)
