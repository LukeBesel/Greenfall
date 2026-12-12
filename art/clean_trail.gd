class_name CleanTrail
extends Node
## [fx] The clean trail: the ground turns clean exactly where junk was taken, so a sweep leaves a
## visible path behind Lumi (and behind a robot), and the dirt that is left lies where junk still
## lies. (Before: a hex's dirt thinned out in noise blotches that had nothing to do with the work.)
##
## A small map round Lumi (SIZE_M square on the local tangent plane, TEX px, one byte a texel:
## 0 = as it lay, 255 = swept) that planet/sphere/sphere_ground.gdshader reads (trail_* uniforms).
## Nothing is saved: the map is the union of soft discs round the dead pieces of the junk cells in
## reach (SphereField.piece_alive), so it is the same after a load. It follows every way a piece can
## go (Lumi, robots, events) without hooks: a cell whose junk left changed is looked at again.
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
var _done: Dictionary = {}    # pid -> true: stamped into _data
var _dirty: bool = false
var _scan: int = 0
# The next map, while it is drawn.
var _n_data := PackedByteArray()
var _n_dir := Vector3.ZERO
var _n_ax := Vector3.RIGHT
var _n_az := Vector3.BACK
var _n_cells := PackedInt32Array()
var _n_done: Dictionary = {}
var _n_i: int = -1            # index into _n_cells; -1 = not drawing
var _wipe_r: float = -1.0
var _wipe_max: float = 0.0
var stamps: int = 0           # (for checks) discs drawn since the start
## Other ground materials that show the trail (paving, litter): add the trail_* uniforms of
## sphere_ground.gdshader to the shader and register the material here.
static var extra_mats: Array[ShaderMaterial] = []


static func register(m: ShaderMaterial) -> void:
	if m != null and not extra_mats.has(m):
		extra_mats.append(m)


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
	_data.resize(TEX * TEX)
	_tex = ImageTexture.create_from_image(Image.create_from_data(TEX, TEX, false, Image.FORMAT_R8, _data))
	return true


func _process(delta: float) -> void:
	if patch == null or not _bind():
		return
	var pos: Vector3 = patch.global_position
	if _n_i < 0 and (_dir == Vector3.ZERO or _edge_room(pos) < KEEP_M):
		_begin(pos)
	if _n_i >= 0:
		_draw_next()
	elif _dir != Vector3.ZERO:
		_look()
	_dust_t = maxf(0.0, _dust_t - delta)
	_clock += delta
	while not _pending.is_empty() and float(_pending[0][0]) <= _clock:
		var seg: Array = _pending.pop_front()
		_lay(seg[1], seg[2], seg[3])
	if _dirty:
		_dirty = false
		_tex.update(Image.create_from_data(TEX, TEX, false, Image.FORMAT_R8, _data))
	if _wipe_r >= 0.0:
		_wipe_r += WIPE_M_S * delta
		if _wipe_r > _wipe_max:
			_wipe_r = -1.0
			_mat.set_shader_parameter("reveal_cell", -1.0)
		else:
			_mat.set_shader_parameter("reveal_r", _wipe_r)


## Metres from `pos` to the nearest edge of the map.
func _edge_room(pos: Vector3) -> float:
	return SIZE_M * 0.5 - maxf(absf(pos.dot(_ax)), absf(pos.dot(_az)))


func _begin(pos: Vector3) -> void:
	_n_dir = pos.normalized()
	var b: Basis = SphereGrid.frame(_n_dir)
	_n_ax = b.x
	_n_az = b.z
	_n_data = PackedByteArray()
	_n_data.resize(TEX * TEX)
	_n_cells = PackedInt32Array(_field.hexes_near(pos, RINGS))
	_n_done = {}
	_n_i = 0


func _draw_next() -> void:
	var t0: int = Time.get_ticks_usec()
	while _n_i < _n_cells.size():
		_stamp_cell(_n_cells[_n_i], _n_data, _n_ax, _n_az, _n_done)
		_n_i += 1
		if Time.get_ticks_usec() - t0 > BUDGET_US:
			return
	# Whole: swap it in. Every cell is looked at once more (a piece may have gone meanwhile).
	_data = _n_data
	_dir = _n_dir
	_ax = _n_ax
	_az = _n_az
	_cells = _n_cells
	_done = _n_done
	_left.clear()
	_n_i = -1
	_scan = 0
	_dirty = true
	for m: ShaderMaterial in [_mat] + extra_mats:
		m.set_shader_parameter("trail_tex", _tex)
		m.set_shader_parameter("trail_ax", _ax)
		m.set_shader_parameter("trail_az", _az)
		m.set_shader_parameter("trail_dir", _dir)
		m.set_shader_parameter("trail_size", SIZE_M)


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
		if _stamp_cell(c, _data, _ax, _az, _done) > 0:
			_dirty = true
		if Time.get_ticks_usec() - t0 > BUDGET_US:
			_scan = (_scan + k + 1) % n
			return


## One strip of the sweep into the live map (a re-centred map takes it too: world points).
func _lay(from: Vector3, to: Vector3, half_width_m: float) -> void:
	var a := Vector2(from.dot(_ax), from.dot(_az))
	var b := Vector2(to.dot(_ax), to.dot(_az))
	var n: int = maxi(1, int(ceil(a.distance_to(b) / maxf(half_width_m * 0.5, 0.15))))
	for k: int in n + 1:
		stamp(_data, a.lerp(b, float(k) / float(n)), half_width_m)
	_dirty = true


## Stamps the dead pieces of a cell that are not in `done` yet. Returns how many.
func _stamp_cell(c: int, data: PackedByteArray, ax: Vector3, az: Vector3, done: Dictionary) -> int:
	if _field.materialized[c] == 0 or _field.hex_water[c] == 1:
		return 0
	var n: int = 0
	for pid: int in _field.hex_pieces[c]:
		if _field.piece_alive[pid] != 0 or done.has(pid):
			continue
		done[pid] = true
		var p: Vector3 = _field.piece_pos[pid]
		stamp(data, Vector2(p.dot(ax), p.dot(az)), 0.85 + 0.3 * float(_field.piece_size[pid]))
		n += 1
	stamps += n
	return n


## A soft disc of radius r (m) at map point `at` (m from the centre), kept with max.
static func stamp(data: PackedByteArray, at: Vector2, r: float) -> void:
	var k: float = float(TEX) / SIZE_M
	var cx: float = at.x * k + TEX * 0.5
	var cy: float = at.y * k + TEX * 0.5
	var rp: float = r * k
	var x0: int = maxi(0, int(floor(cx - rp - 1.0)))
	var x1: int = mini(TEX - 1, int(ceil(cx + rp + 1.0)))
	var y0: int = maxi(0, int(floor(cy - rp - 1.0)))
	var y1: int = mini(TEX - 1, int(ceil(cy + rp + 1.0)))
	for y: int in range(y0, y1 + 1):
		var dy: float = float(y) + 0.5 - cy
		var row: int = y * TEX
		for x: int in range(x0, x1 + 1):
			var dx: float = float(x) + 0.5 - cx
			var v: int = int(clampf((rp - sqrt(dx * dx + dy * dy)) / 1.5 + 0.5, 0.0, 1.0) * 255.0)
			if v > data[row + x]:
				data[row + x] = v


## How swept the map says a world point is (0..1); -1 outside the map. For checks.
func swept_at(p: Vector3) -> float:
	if _dir == Vector3.ZERO or p.dot(_dir) <= 0.0:
		return -1.0
	var k: float = float(TEX) / SIZE_M
	var x: int = int(floor(p.dot(_ax) * k + TEX * 0.5))
	var y: int = int(floor(p.dot(_az) * k + TEX * 0.5))
	if x < 0 or y < 0 or x >= TEX or y >= TEX:
		return -1.0
	return float(_data[y * TEX + x]) / 255.0


func _on_hex_cleaned(hid: int, center: Vector3, _bonus: BigNum) -> void:
	if _mat == null or patch == null:
		return
	var hs: float = _field.hex_size
	var from: Vector3 = patch.global_position
	if from.distance_to(center) > hs * 3.0:
		from = center  # a robot's hex: from its middle
	_wipe_max = from.distance_to(center) + hs * 1.3 + WIPE_EDGE_M
	_wipe_r = 0.0
	_mat.set_shader_parameter("reveal_cell", float(hid))
	_mat.set_shader_parameter("reveal_from", from)
	_mat.set_shader_parameter("reveal_r", 0.0)
	_mat.set_shader_parameter("reveal_edge", WIPE_EDGE_M)
