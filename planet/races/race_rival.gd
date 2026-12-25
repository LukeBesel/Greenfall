extends Node3D
## The robot Lumi races (races.gd). It follows the course at a pace of its own: slower in the bends,
## the whole way in exactly `total_s` seconds. It never waits for Lumi and never catches up by magic.

const Way := preload("res://planet/races/race_way.gd")
const Reg := preload("res://planet/planets/tidewell/fun_regatta_props.gd")
const WAKE := preload("res://planet/planets/tidewell/fun_regatta_wake.gdshader")
const STEP_M: float = 2.0
const START_S: float = 2.2      # it gathers speed for so long

var way: Way
var total_s: float = 60.0
var height: Callable             # unit direction -> the place it stands on there
var ride: String = "foot"
var name_: String = ""
var _at_s := PackedFloat32Array()   # the clock at every STEP_M of the way
var _robot: RobotVisual
var _body: Node3D
var _foam: ShaderMaterial
var _side: float = -2.2
var _look := Vector3.ZERO
var _t: float = 0.0
var _bank: float = 0.0
var speed: float = 0.0


func setup(p_way: Way, p_ride: String, def: Dictionary, p_height: Callable) -> void:
	way = p_way
	ride = p_ride
	height = p_height
	total_s = float(def.get("rival_s", 60.0))
	_plan()
	_body = Node3D.new()
	add_child(_body)
	var bot: Array = def.get("robot", ["scoopie", "modern"])
	if ride == "boat":
		var k: int = int(def.get("boat", 0))
		var boat: Node3D = Reg.boat(k)
		boat.scale = Vector3.ONE * 1.35
		_body.add_child(boat)
		_robot = RobotVisual.new()
		_robot.build(Reg.CREW[k][0], Reg.CREW[k][1])
		_robot.position = Reg.CREW[k][2]
		boat.add_child(_robot)
		var wake := MeshInstance3D.new()
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(9, 15)
		sheet.center_offset = Vector3(0, 0, 4.5)
		wake.mesh = sheet
		_foam = ShaderMaterial.new()
		_foam.shader = WAKE
		_foam.render_priority = 1
		_foam.set_shader_parameter("size", sheet.size)
		wake.material_override = _foam
		wake.position.y = 0.12
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wake)
	else:
		if ride == "sled":
			_body.add_child(_sled())
		_robot = RobotVisual.new()
		_robot.build(bot[0], bot[1])
		_robot.position.y = 0.42 if ride == "sled" else 0.0
		_robot.scale = Vector3.ONE * (0.9 if ride == "sled" else 1.0)
		_body.add_child(_robot)
	if _robot._ground != null:
		_robot._ground.visible = false
	stand(0.0)


## A sled like Lumi's own, made for the parked look; its model does nothing by itself.
func _sled() -> Node3D:
	var s := HoverSled.new()
	var m: Node3D = s._build_model()
	s.free()
	m.position.y = 0.35
	return m


## How fast it goes everywhere: slower where the way bends. Stretched so that the clock fits.
func _plan() -> void:
	var n: int = int(way.length_m() / STEP_M) + 1
	var pace := PackedFloat32Array()
	for i: int in n + 1:
		var a: Vector3 = way.ahead(maxf(i * STEP_M - 5.0, 0.0))
		var b: Vector3 = way.ahead(minf(i * STEP_M + 5.0, way.length_m()))
		pace.append(lerpf(1.0, 0.6, clampf(a.angle_to(b) / 1.2, 0.0, 1.0)) * lerpf(1.1, 0.92, float(i) / n))  # it sets off fast and tires a little
	var sum: float = 0.0
	_at_s = PackedFloat32Array([0.0])
	for i: int in n:
		sum += STEP_M / pace[i]
		_at_s.append(sum)
	var k: float = (total_s - START_S * 0.5) / (_at_s[-1] - (STEP_M * n - way.length_m()) / pace[-1])
	for i: int in _at_s.size():
		_at_s[i] = _at_s[i] * k


## The clock when it passes `m` metres.
func clock_at(m: float) -> float:
	var f: float = clampf(m / STEP_M, 0.0, _at_s.size() - 1.001)
	var s: float = lerpf(_at_s[int(f)], _at_s[int(f) + 1], f - int(f))
	# Its start: at an even gain of speed for START_S, so that it loses half of that.
	return s + START_S * 0.5 if s > START_S * 0.5 else sqrt(2.0 * START_S * s)


func metres_at(t: float) -> float:
	var s: float = t - START_S * 0.5 if t > START_S else t * t / (2.0 * START_S)
	var hi: int = clampi(_at_s.bsearch(s), 1, _at_s.size() - 1)
	return minf((hi - 1 + clampf((s - _at_s[hi - 1]) / maxf(_at_s[hi] - _at_s[hi - 1], 0.0001), 0.0, 1.0)) * STEP_M, way.length_m())


func stand(t: float) -> void:
	_put(metres_at(t), 1.0)


## One frame. `lumi`: it steers round him.
func run(t: float, delta: float, lumi: Vector3) -> void:
	_t += delta
	var m: float = metres_at(t)
	speed = (m - metres_at(maxf(t - 0.1, 0.0))) / 0.1
	var near: Vector3 = lumi - global_position
	var want: float = -1.4 if ride != "boat" else -2.4
	if near.length() < (9.0 if ride == "boat" else 4.0):
		var right: float = near.dot(global_basis.x)
		want = -3.0 if right > 0.0 else 3.0
		if ride == "boat":
			want *= 1.15
	_side = move_toward(_side, want, delta * 3.0)
	_put(m, 1.0 - exp(-7.0 * delta))
	_robot.animate(speed if ride == "foot" else 0.0, false, delta)


func _put(m: float, k: float) -> void:
	var up: Vector3 = way.at(m)
	var on: Vector3 = way.ahead(m)
	var was: Vector3 = _look
	_look = on if _look == Vector3.ZERO else _look.slide(up).normalized().slerp(on, k).normalized()
	var turn: float = was.signed_angle_to(_look, up) if was != Vector3.ZERO else 0.0
	_bank = lerpf(_bank, clampf(turn * 6.0, -0.22, 0.22), 0.15)
	up = (up * way.radius + on.cross(up).normalized() * _side).normalized()
	var at: Vector3 = height.call(up)
	global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, _look.slide(up).normalized()), at)
	_body.rotation = Vector3(0, 0, _bank if ride != "foot" else 0.0)
	if ride == "sled":
		_body.position.y = 0.05 * sin(_t * 3.0)
	elif ride == "boat":
		_body.position.y = 0.06 * sin(_t * 1.6)
		_body.rotation.x = 0.05 * minf(speed / 14.0, 1.0) + 0.02 * sin(_t * 2.3)
		if _foam != null:
			_foam.set_shader_parameter("fast", clampf(speed / 12.0, 0.0, 1.0))
			_foam.set_shader_parameter("run", m)


func cheer() -> void:
	_robot.nod(1.4)
