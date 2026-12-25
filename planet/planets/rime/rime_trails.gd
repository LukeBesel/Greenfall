extends MultiMeshInstance3D
## Marks in Rime's loose snow: a shallow trough where Lumi has hovered along, a broader one behind the
## sled, two ruts behind the wheels and tracks of robots near him. The wind fills them in over LIFE_S,
## sooner while it snows. They lie on the open snow only: not on the trodden ground of a base, on grown
## ground, on water, or on a sheet of ice.
##
## One draw for all of them: a ring of flat strips, the oldest given up for the newest. Looked at a few
## times a second, one strip every STEP_M for whoever has moved; the fading is one number in the shader.
## Nothing of it is saved: after a load the snow lies fresh.

const SHADER := preload("res://planet/planets/rime/rime_trails.gdshader")
const POLL_S: float = 0.2
const LIFE_S: float = 170.0        # until a mark has gone, in still air
const FLURRY: float = 2.5          # that much sooner while it snows
const STEP_M: float = 0.55
const LONG_M: float = 14.0         # further between two looks: a flight, a film, a load (the sled at full speed: 10)
const MISSED: int = 3              # looks without a sign of somebody: it was put away, its trail ends there
const SEE_M: float = 46.0
const STRIPS: int = 320
const STRIPS_LOW: int = 140
const BOTS: int = 5                # the nearest ones that leave marks
const BOTS_LOW: int = 2
const GROWN: int = 50              # cells.green from which the ground is no longer bare snow
const REBASE_S: float = 700.0      # the shader's clock starts again before a half float gets coarse
const GONE: float = -9000.0

enum {TROUGH, RUTS}
const ON_WHEELS: Array[String] = ["finder", "scoopie", "haulbug", "frost_plow", "sand_sifter", "scrap_cutter"]
const LUMI_HALF_M: float = 0.42
const SLED_HALF_M: float = 0.85

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var focus: Node3D
var strips: int = 0
var marks: int = 0                 # for checks: laid since the start

var _clock: float = 0.0
var _wait: float = 0.0
var _next: int = 0
var _last_mark: float = GONE
var _born := PackedFloat32Array()
var _rest: Array[Color] = []       # each strip's custom data (its first number is _born)
var _where: Array[Transform3D] = []
var _strong: Array[Color] = []     # how strong it is at the start (r) and at the end (g)
var _looks: int = 0
var _who := PackedInt64Array()     # whose strip it is
var _walkers: Dictionary = {}      # instance id -> {p, side, half, along, slot, cell, seen (the look)}
var _mat: ShaderMaterial
var _sky_owner: Node


func setup(ctx: Dictionary) -> void:
	name = "SnowTrails"
	grid = ctx["grid"]
	terrain = ctx["terrain"]
	cells = ctx["cells"]
	focus = ctx.get("focus") as Node3D
	strips = STRIPS_LOW if Settings.quality <= 0 else STRIPS
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = strips
	# The strips lie anywhere on the planet and change all the time: a fixed box, or it is measured again.
	var r: float = terrain.R + 60.0
	mm.custom_aabb = AABB(Vector3.ONE * -r, Vector3.ONE * r * 2.0)
	multimesh = mm
	_born.resize(strips)
	_born.fill(GONE)
	_who.resize(strips)
	_rest.resize(strips)
	_where.resize(strips)
	_strong.resize(strips)
	for i: int in strips:
		_rest[i] = Color(GONE, 0, 0, 0)
		_where[i] = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)
		_strong[i] = Color(0, 0, 0, 0)
		mm.set_instance_transform(i, _where[i])
		mm.set_instance_custom_data(i, _rest[i])
		mm.set_instance_color(i, _strong[i])
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = -1
	_mat.set_shader_parameter("life_s", LIFE_S)
	_mat.set_shader_parameter("reach_m", SEE_M)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	_wait += delta
	if _wait >= POLL_S:
		look(_wait)
		_wait = 0.0


## One look at who has moved. `dt`: seconds since the last one.
func look(dt: float) -> void:
	_looks += 1
	var sky: SkyDirector = _sky()
	_clock += dt * (lerpf(1.0, FLURRY, clampf(sky.snow, 0.0, 1.0)) if sky != null else 1.0)
	if _clock > REBASE_S:
		_rebase()
	# While the world goes up he is still at the planet's middle: no ground under him there.
	if is_instance_valid(focus) and focus.is_inside_tree() and focus.global_position.length() > terrain.R * 0.5:
		_lumi()
		_robots()
	_forget()
	visible = _clock - _last_mark < LIFE_S
	if not visible:
		return
	_mat.set_shader_parameter("now", _clock)
	if sky != null and is_instance_valid(sky.sun) and sky.sun.is_inside_tree():
		_mat.set_shader_parameter("sun", sky.sun.global_basis.z.normalized() * clampf(sky.daylight, 0.0, 1.0))


func _sky() -> SkyDirector:
	if not is_instance_valid(_sky_owner):
		var n: Node = get_parent()
		while n != null and n.get("sky_director") == null:
			n = n.get_parent()
		_sky_owner = n
	return _sky_owner.get("sky_director") as SkyDirector if _sky_owner != null else null


func _lumi() -> void:
	var motor: SphereMotor = focus.get("sphere_motor") as SphereMotor
	if motor == null or not motor.grounded or motor.hopping or bool(focus.get("cine_hold")) or not focus.is_visible_in_tree():
		end(focus.get_instance_id())
		return
	var up: Vector3 = focus.global_position.normalized()
	var p: Vector3 = focus.global_position - up * motor.altitude  # what he hovers over
	if (p - terrain.ground(up)).dot(up) > 0.35:  # a deck, a bridge, a roof
		end(focus.get_instance_id())
		return
	var sledding: bool = motor.speed_mult > 1.5
	walk(focus, p + up * 0.02, TROUGH, SLED_HALF_M if sledding else LUMI_HALF_M, 1.0 if sledding else 0.75)


func _robots() -> void:
	var crew: SphereCrew = SphereCrew.active
	if not is_instance_valid(crew):
		return
	var near: Array = []
	for u: Dictionary in crew.near_units():
		var b: SphereBot = u["bot"] as SphereBot
		if not is_instance_valid(b) or not b.is_inside_tree():
			continue
		var d: float = b.global_position.distance_squared_to(focus.global_position)
		if d < SEE_M * SEE_M:
			near.append([d, b, str(u["type"])])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in near.slice(0, BOTS_LOW if strips == STRIPS_LOW else BOTS):
		var b: SphereBot = e[1]
		var wheels: bool = ON_WHEELS.has(e[2])
		walk(b, terrain.ground(b.dir), RUTS if wheels else TROUGH, clampf(b.body_radius, 0.3, 0.6) * (1.0 if wheels else 0.8), 0.9 if wheels else 0.45)


## `who` is now at `p` on the ground. Lays a strip from where it was once it has moved STEP_M.
func walk(who: Node3D, p: Vector3, kind: int, half: float, strength: float) -> void:
	var id: int = who.get_instance_id()
	var up: Vector3 = p.normalized()
	var w: Dictionary = _walkers.get(id, {})
	if not w.is_empty() and (w["p"] as Vector3).distance_to(p) < STEP_M:
		w["seen"] = _looks
		return
	var cell: int = grid.walk(up, int(w["cell"])) if not w.is_empty() else grid.cell_at(up)
	if not takes(cell, p):
		end(who.get_instance_id())
		return
	if w.is_empty() or (w["p"] as Vector3).distance_to(p) > LONG_M:
		end(who.get_instance_id())
		_walkers[id] = {"p": p, "side": Vector3.ZERO, "along": 0.0, "slot": -1, "cell": cell, "seen": _looks}
		return
	var from: Vector3 = w["p"]
	var way: Vector3 = p - from
	var side: Vector3 = way.cross(up).normalized() * half
	var joint: Vector3 = side
	var last: int = w["slot"]
	var joined: bool = last >= 0 and _who[last] == id
	if joined and side.dot(w["side"]) > half * half * 0.2:
		# Both strips end on the line halfway between them: no gap on the outside of a bend, and no dark
		# wedge on its inside where they would lie on each other.
		var mean: Vector3 = (side.normalized() + (w["side"] as Vector3).normalized()).normalized()
		joint = mean * half / maxf(mean.dot(side.normalized()), 0.6)
		_where[last].basis.y = joint
		multimesh.set_instance_transform(last, _where[last])
	else:
		joined = false
	var along: float = w["along"]
	_lay(id, from, way, joint, side, kind, along, strength if joined else 0.0, strength)
	w["slot"] = _last_slot()
	w["p"] = p
	w["side"] = side
	w["along"] = fmod(along + way.length(), 64.0)
	w["cell"] = cell
	w["seen"] = _looks


## Somebody leaves the ground, or the snow: the trail ends there, thinning out.
func end(id: int) -> void:
	if not _walkers.has(id):
		return
	var last: int = _walkers[id]["slot"]
	if last >= 0 and _who[last] == id:
		_strong[last].g = 0.0
		multimesh.set_instance_color(last, _strong[last])
	_walkers.erase(id)


## Loose snow lies on this ground.
func takes(cell: int, p: Vector3) -> bool:
	if cells.state[cell] == 5 or cells.has_flag(cell, SphereCells.F_SITE) or cells.has_flag(cell, SphereCells.F_HUB) or cells.green[cell] > GROWN:
		return false
	if is_inside_tree():
		for group: StringName in [&"rime_sheet", &"rime_finish"]:  # a chapter's ice; the opened water
			for n: Node in get_tree().get_nodes_in_group(group):
				var path: Variant = n.get("_path")
				if path is PackedVector3Array and (path as PackedVector3Array).size() < 2:
					continue  # the water is not laid yet
				if n is Node3D and n.has_method("grows_at") and not bool(n.call("grows_at", (n as Node3D).global_transform.affine_inverse() * p)):
					return false
	return true


func _last_slot() -> int:
	return posmod(_next - 1, strips)


## A strip from `from` along `way`. The transform's columns are the two ends' half widths and the way (the
## shader builds the strip out of them); the colour is how strong it is at either end.
func _lay(id: int, from: Vector3, way: Vector3, side0: Vector3, side1: Vector3, kind: int, along: float, s0: float, s1: float) -> void:
	var i: int = _next
	_next = (_next + 1) % strips
	_who[i] = id
	_born[i] = _clock
	_rest[i] = Color(_clock, float(kind), along, way.length())
	_where[i] = Transform3D(Basis(side0, side1, way), from)
	_strong[i] = Color(s0, s1, 0.0, 0.0)
	multimesh.set_instance_transform(i, _where[i])
	multimesh.set_instance_custom_data(i, _rest[i])
	multimesh.set_instance_color(i, _strong[i])
	_last_mark = _clock
	marks += 1


## Robots that went away or were put away.
func _forget() -> void:
	for id: int in _walkers.keys():
		if _looks - int(_walkers[id]["seen"]) >= MISSED:
			end(id)


## The clock goes back and every mark with it.
func _rebase() -> void:
	var back: float = _clock
	_clock = 0.0
	_last_mark = maxf(_last_mark - back, GONE)
	for i: int in strips:
		if _born[i] <= GONE:
			continue
		_born[i] = _born[i] - back if back - _born[i] < LIFE_S else GONE
		_rest[i].r = _born[i]
		multimesh.set_instance_custom_data(i, _rest[i])
