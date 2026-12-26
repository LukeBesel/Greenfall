class_name GlimScan
extends Node3D
## [buddy] Glim's hex scanner pulse: a thin ring sweeps out over the scanned hexes and every piece
## still lying in them gets a small floating marker (one MultiMesh, per-instance colour) that
## pops in as the ring passes, bobs for a few seconds and fades. Pieces too big for Lumi's lift
## right now get an amber marker instead of cyan (see GlimScan.too_big).
## With shapes beside colours (Settings.show_shapes) a too-heavy piece gets two wide flat caps, one over
## the other, so it does not lean on amber alone.
## For early Parts shortfalls and metal requests, manual scans use purple diamonds.

const MAX_MARKERS: int = 512
const HOLD_S: float = 4.5
const RING_SPEED: float = 9.0  # m/s
const COL_OK := Color(0.35, 0.95, 1.0)
const COL_BIG := Color(1.0, 0.62, 0.22)
const COL_METAL := Color(0.86, 0.32, 1.0)
const GEM_HEIGHT := 0.22
## The too-heavy mark with shapes on: the cone made wide and flat, twice, this far apart (metres).
const HEAVY_FLAT := Vector3(2.1, 0.42, 2.1)
const HEAVY_GAP: float = 0.15

var field: HexField
var world: Node
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _pids := PackedInt32Array()
var _delay := PackedFloat32Array()
var _big := PackedByteArray()
var _metal := PackedByteArray()
var _t: float = -1.0
var _origin := Vector3.ZERO
var _reach: float = 0.0
var last_count: int = 0
var last_big: int = 0
var hold_for_shot: bool = false  # --glim-scan-hold
var asked: bool = true  # the player asked for this pulse; false: Juno's own Auto-Scan

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float radius = 1.0;
uniform float width = 0.35;
uniform float fade = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz; }
void fragment() {
	float d = length(wp);
	float band = 1.0 - smoothstep(0.0, width, abs(d - radius));
	float trail = smoothstep(radius - width * 6.0, radius, d) * step(d, radius) * 0.18;
	float a = (band * 0.9 + trail) * fade;
	ALBEDO = tint.rgb * a;
	ALPHA = a;
}
"""

## Adding the colour of both faces over bright ground washes every tip white.
const MARK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
"""


func _ready() -> void:
	_ring_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RING_SHADER
	_ring_mat.shader = sh
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	_ring.mesh = pm
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	# One cone for a chevron, two for a diamond.
	var gem := CylinderMesh.new()
	gem.top_radius = 0.0
	gem.bottom_radius = 0.11
	gem.height = GEM_HEIGHT
	gem.radial_segments = 4
	gem.rings = 1
	var mm_mat := ShaderMaterial.new()
	var msh := Shader.new()
	msh.code = MARK_SHADER
	mm_mat.shader = msh
	gem.material = mm_mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = gem
	_mm.instance_count = MAX_MARKERS
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)


## Can Lumi lift this piece right now? Pace's Lift Strength rule (core/pace.gd: the piece's size
## class against Lumi's lift tier).
static func too_big(_world: Node, f: HexField, pid: int) -> bool:
	return not Pace.can_lift(f, pid)


## The pieces still lying in `hexes` (alive, not locked), for the markers.
static func remaining(f: HexField, hexes: Array[int], limit: int = 0) -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in hexes:
		if h < 0 or f.is_clean(h) or f.locked.has(h):
			continue
		for pid: int in f.hex_pieces[h]:
			if f.piece_alive[pid] == 1:
				out.append(pid)
				if out.size() == limit:
					return out
	return out


## Never promise a metal mark outside the current ring or marker budget.
func can_mark_metal(hexes: Array[int], kind: int) -> bool:
	for pid: int in remaining(field, hexes, MAX_MARKERS):
		if field.piece_type[pid] == kind and not too_big(world, field, pid):
			return true
	return false


## Start a pulse from `origin` over `hexes`. Returns how many pieces were marked.
func pulse(origin: Vector3, hexes: Array[int], metal_kind: int = -1) -> int:
	if field == null:
		return 0
	_origin = origin
	_pids = remaining(field, hexes, MAX_MARKERS)
	_delay.resize(_pids.size())
	_big.resize(_pids.size())
	_metal.resize(_pids.size())
	var instances := _pids.size()
	_reach = 0.0
	last_big = 0
	for i: int in _pids.size():
		var d := OrbitUp.ground_dist(origin, field.piece_pos[_pids[i]])
		_delay[i] = d / RING_SPEED
		_reach = maxf(_reach, d)
		_big[i] = 1 if too_big(world, field, _pids[i]) else 0
		last_big += _big[i]
		_metal[i] = 1 if metal_kind >= 0 and _big[i] == 0 and field.piece_type[_pids[i]] == metal_kind else 0
		instances += _metal[i] + _big[i]  # both can take two (a piece is never both)
	if instances > _mm.instance_count:
		_mm.instance_count = MAX_MARKERS * 2
		_mm.visible_instance_count = 0
	for h: int in hexes:  # the ring covers the scanned hexes even when they're empty
		if h >= 0:
			_reach = maxf(_reach, OrbitUp.ground_dist(origin, field.hex_center(h)) + field.hex_size)  # [orbB]
	_reach = clampf(_reach, field.hex_size, 60.0)
	_t = 0.0
	_ring.visible = true
	if OrbitUp.on_globe():  # [orbB] the ring lies on the local ground
		_ring.global_transform = Transform3D(SphereGrid.frame(origin.normalized()).scaled(Vector3(_reach + 1.0, 1.0, _reach + 1.0)), origin + origin.normalized() * 0.06)
	else:
		_ring.global_position = Vector3(origin.x, origin.y + 0.06, origin.z)
		_ring.scale = Vector3(_reach + 1.0, 1.0, _reach + 1.0)
	last_count = _pids.size()
	return last_count


func active() -> bool:
	return _t >= 0.0


## A scan the player asked for keeps Juno's guidance quiet until its marks fade. His own Auto-Scan
## must not: at its last tier the next pulse starts the moment the one before it ends, so he never
## spoke or pointed anywhere in a block with junk left.
func holds_guide() -> bool:
	return active() and asked


## A precise empty-chest press can aim past scrap at the side of the scoop.
## If a diamond competes with a different material, a direct aim wins
## either way. Keep the usual reach, spread, locks and lift limits.
func marked_sort_target(ordinary: int, origin: Vector3, aim: Vector3, reach: float, width: float, lift: int) -> int:
	if not active() or not _metal.has(1) or not Contracts.metal_request_active():
		return ordinary
	var pid := Pace.find_scoop_target(field, origin, aim, reach, minf(width, 0.16), lift)
	if pid < 0 or pid == ordinary or (field.piece_pos[pid] - origin).dot(aim) <= 0.0:
		return ordinary
	return pid if _visible_diamond(pid) or _visible_diamond(ordinary) else ordinary


func _visible_diamond(pid: int) -> bool:
	var index := _pids.find(pid)
	if index < 0 or _metal[index] == 0:
		return false
	var age := _t - _delay[index]
	return age > 0.0 and age < HOLD_S


## The gem's tip points down along the local up axis, including on the
## equator. Flip the cone before rotating it into the surface frame.
static func marker_transform(p: Vector3, top: float, pid: int, age: float, t: float, still: bool) -> Transform3D:
	var pop := 1.0 if still else 1.0 + 0.6 * exp(-age * 7.0)
	var bob := 0.0 if still else sin(t * 3.0 + float(pid) * 0.7) * 0.06
	var angle := 0.0 if still else t * 2.2 + float(pid)
	var up := OrbitUp.up(p)
	var axes := Basis(Vector3.UP, angle).scaled(Vector3(pop, -pop, pop))
	if OrbitUp.on_globe():
		axes = SphereGrid.frame(up) * axes
	return Transform3D(axes, p + up * (top + bob))


## The wide flat cap of the too-heavy mark, in the marker's own frame.
static func heavy_pose(pose: Transform3D) -> Transform3D:
	return Transform3D(pose.basis * Basis.from_scale(HEAVY_FLAT), pose.origin)


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += minf(delta, 0.1)
	var sweep: float = _reach / RING_SPEED
	if hold_for_shot:  # dev (slow software renders): park the ring at 65% with markers up
		_t = clampf(_t, sweep * 0.65, sweep * 0.65 + 0.3)
	var r: float = _t * RING_SPEED
	_ring.visible = r < _reach + 1.5
	if _ring.visible:
		_ring_mat.set_shader_parameter("radius", r)  # world metres (the shader measures world offsets)
		_ring_mat.set_shader_parameter("width", 0.35)
		_ring_mat.set_shader_parameter("fade", 1.0 - smoothstep(_reach * 0.75, _reach + 1.5, r))
	var shown: int = 0
	var shapes: bool = Settings.show_shapes()
	var big_color: Color = FxPalette.shown(COL_BIG)
	var metal_color := UITheme.OKABE_PURPLE if UITheme.colorblind() else COL_METAL
	for i: int in _pids.size():
		var pid: int = _pids[i]
		var age: float = _t - _delay[i]
		if age < 0.0 or field.piece_alive[pid] != 1:
			continue
		var life: float = HOLD_S
		var a: float = minf(1.0, age * 5.0) * (1.0 - smoothstep(life - 1.0, life, age))
		if a <= 0.0:
			continue
		var p: Vector3 = field.piece_pos[pid]
		var top: float = 0.55 + clampf(field.visual_vol(pid), 0.0, 2.0) * 0.5  # [orbB] how big it looks
		var pose := marker_transform(p, top, pid, age, _t, Settings.reduced_motion)
		var c: Color = big_color if _big[i] == 1 else COL_OK
		if shapes and _big[i] == 1:
			var twin: Transform3D = heavy_pose(pose)
			twin.origin -= pose.basis.y * HEAVY_GAP  # the cone hangs tip down: this is up
			_mm.set_instance_transform(shown, twin)
			_mm.set_instance_color(shown, Color(c, a))
			shown += 1
			pose = heavy_pose(pose)
		if _metal[i] == 1:
			# Mirror the tipped cone across its base for a taller diamond.
			# Its silhouette works without colour and follows the local up.
			pose.basis = pose.basis.scaled(Vector3.ONE * 1.35)
			var cap := pose
			cap.origin -= pose.basis.y * GEM_HEIGHT
			cap.basis.y = -pose.basis.y
			_mm.set_instance_transform(shown, cap)
			_mm.set_instance_color(shown, Color(metal_color.lightened(0.28), a))
			shown += 1
			c = metal_color
		_mm.set_instance_transform(shown, pose)
		c.a = a
		_mm.set_instance_color(shown, c)
		shown += 1
	_mm.visible_instance_count = shown
	if _t > sweep + HOLD_S + 0.2:
		_t = -1.0
		_ring.visible = false
		_mm.visible_instance_count = 0
