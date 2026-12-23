extends WakeAct
## An old vehicle tries to start: two coughs, the lamps come up, it catches, rocks on its springs,
## wipes its windows and beeps. Then its door folds open and rubber ducks slide out, which stay in a
## row on the ground. What moves is a shell of its own over the vehicle (wagon_props.gd): the
## landmark itself is not touched.
##   "car"    "bus" or "cat"; left out, the shared bus landmark is found by itself
##   "stands"  [x, height, z] in the base's own space: where a vehicle that is part of its base's model
##            stands, height over the ground there; "yaw" its turn in degrees, "paint" its colour
##   "ducks"  how many (6)
##   "way"    [[along, ahead], ...] in metres from the foot of the slide: corners on the ducks' way to
##            their row (the bus: round the wake console, to queue at the stop)
##   "turn"   1 or -1: which way the row goes along the vehicle from there
## Without a vehicle to start, nothing happens.

const STAYS: bool = true
const LASTS_S: float = 8.9
const Props := preload("res://planet/sites/wake/wagon_props.gd")
const DUCK := "rubber_duck_toy"
const COUGH_S: Array[float] = [0.35, 1.2]
const CATCH_S: float = 2.05
const HORN_S: float = 3.1
const DOOR_S: float = 3.5
const FIRST_S: float = 4.35    # the first duck
const EVERY_S: float = 0.34
const SHUT_S: float = 7.3
const GAP_M: float = 0.56
const SLIDE_WIDE: float = 0.62
const PACE: float = 3.1         # metres a second, for a duck in a hurry
const BUS_WAY: Array = [[-1.5, 0.0], [-1.5, 2.3]]

var _car: Dictionary = {}
var _at := Transform3D.IDENTITY   # where the vehicle stands (world)
var _kind: String = ""
var _state: String = "repaired"
var _side: float = 1.0
var _slide: MeshInstance3D
var _slide_deg: float = 30.0
var _sill := Vector3.ZERO         # the slide's hinge and its foot (world)
var _landing := Vector3.ZERO
var _ducks: Array[MeshInstance3D] = []
var _row: Array[Transform3D] = []
var _corners := PackedVector3Array()
var _beams: Array[SpotLight3D] = []
var _smoke: CPUParticles3D
var _said: Dictionary = {}
var _gone: bool = false


func seconds() -> float:
	return float(opt("seconds", LASTS_S))


func done() -> bool:
	return _kind == "" or t >= seconds()


func begin() -> void:
	if not _find():
		return
	_car = Props.car(_kind, str(opt("paint", "#c9772e")), _side, _state)
	var root: Node3D = _car["root"]
	add_child(root)
	root.global_transform = _at
	_way_out()
	_slide = Props.slide(_sill.distance_to(_landing) + 0.05, SLIDE_WIDE)
	add_child(_slide)
	_slide.visible = false
	for l: Transform3D in _car["lamps"]:
		var s := SpotLight3D.new()
		s.light_color = Props.WARM
		s.light_energy = 0.0
		s.spot_range = 13.0
		s.spot_angle = 44.0
		s.spot_angle_attenuation = 2.2
		s.spot_attenuation = 1.2
		s.shadow_enabled = false
		(_car["body"] as Node3D).add_child(s)
		s.transform = l * KitMesh.xf(Vector3(0, 0, 0.1), Vector3(-24, 180, 0))
		_beams.append(s)
	_smoke = Props.smoke()
	(_car["body"] as Node3D).add_child(_smoke)
	_smoke.position = _car["exhaust"]
	_see_through(1.0)
	_hold_view(seconds() - 1.3)


func rest() -> void:
	await get_tree().physics_frame  # the base's floors have just been put in the world
	if not _find():
		return
	_car = Props.car(_kind, "#c9772e", _side, _state)  # only for where its door is
	_way_out()
	(_car["root"] as Node3D).free()
	_car = {}
	_make_ducks()
	for k: int in _ducks.size():
		_ducks[k].global_transform = _row[k]


func step(dt: float) -> void:
	if _kind == "" or _gone:
		return
	if _ducks.is_empty():
		_make_ducks()
	_see_through(1.0 - smoothstep(0.0, 0.3, t) if t < 1.0 else smoothstep(seconds() - 0.35, seconds() - 0.05, t))
	_rock()
	_lights()
	_wipe()
	_open_up()
	for k: int in _ducks.size():
		_walk(k, t - FIRST_S - EVERY_S * k, dt)
	_sounds()
	if t >= seconds() - 0.04:
		_gone = true
		for k: int in _ducks.size():
			_ducks[k].global_transform = _row[k]
		(_car["root"] as Node3D).queue_free()
		_slide.queue_free()
		_beams.clear()
		_smoke = null


# --- Where ---------------------------------------------------------------------------------------------

func _find() -> bool:
	var base: Node3D = _base()
	if base == null:
		return false
	var at: Variant = opt("stands", null)
	if at is Array:
		_kind = str(opt("car", "cat"))
		var p := Vector3(at[0], 0, at[2])
		if base.has_method("ground_y"):
			p.y = float(base.call("ground_y", p.x, p.z))
		p.y += float(at[1])
		_at = base.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(opt("yaw", 0.0)))), p)
	else:
		for n: Node in base.find_children("Landmark*", "", true, false):
			var lm: HubLandmarkNode = n as HubLandmarkNode
			if lm and lm.kind == "old_bus" and lm.global_position.distance_to(foot) < 25.0:
				_kind = "bus"
				_state = lm.state if lm.powered else "repaired"
				_at = lm.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.6))
	if _kind == "":
		return false
	# A snowcat has a door on either side: the one toward where Lumi stands.
	_side = 1.0 if (foot - _at.origin).dot(_at.basis.x) >= 0.0 else -1.0
	return true


## The node of the base whose own space its landmark's numbers are in (HubPurpose.landmark()).
func _base() -> Node3D:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p and p.content:
		for c: Node in p.content.get_children():
			if c is Node3D and c.get("dressing") is StreetDressing:
				return c.get("dressing") as Node3D
			if c is Node3D and c.has_method("landmark_info"):
				return c as Node3D
	return null


## The slide from the sill to the ground, and the places of the row beside the vehicle.
func _way_out() -> void:
	var door: Transform3D = _at * (_car["door"] as Transform3D)
	var ahead: Vector3 = door.basis.z.normalized()
	var along: Vector3 = door.basis.x.normalized()
	_sill = door * Vector3(0, 0.06, 0.12)
	var high: float = (_sill - _floor(_sill + ahead * 1.2)).dot(up)
	var run: float = clampf(high * 1.15, 0.8, 4.5)
	_landing = _floor(_sill + ahead * run) + up * 0.04
	_slide_deg = rad_to_deg(atan2((_sill - _landing).dot(up), run))
	_row.clear()
	_corners.clear()
	_corners.append(_landing)
	for c: Array in opt("way", BUS_WAY if _kind == "bus" else []):
		_corners.append(_floor(_landing + along * float(c[0]) + ahead * float(c[1])))
	var last: Vector3 = _corners[-1]
	along *= 1.0 if float(opt("turn", -1 if _kind == "bus" else 1)) >= 0.0 else -1.0
	var n: int = clampi(int(opt("ducks", 6)), 1, 12)
	for k: int in n:  # the first out goes farthest
		var size: float = 2.3 if k == 0 else 1.55 + 0.12 * ((k * 5) % 3)
		var p: Vector3 = last + ahead * (0.35 + 0.05 * sin(k * 2.1)) + along * (0.45 + GAP_M * (n - 1 - k) + (0.12 if k == 0 else 0.0))
		var face: Vector3 = along.rotated(up, 0.16 * sin(k * 1.7))
		_row.append(Transform3D(SphereMath.basis_from_up_fwd(up, -face).scaled(Vector3.ONE * size), _floor(p)))


## What one stands on at p: a deck, a slab or the ground, near the height of the landmark's foot.
func _floor(p: Vector3) -> Vector3:
	var level: Vector3 = p - up * (p - foot).dot(up)
	var q := PhysicsRayQueryParameters3D.create(level + up * 1.6, level - up * 1.6, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	var field: SphereField = world.get("field") as SphereField
	if field == null or field.terrain == null:
		return level
	var g: Vector3 = field.terrain.ground(level.normalized())
	var h: float = (g - level).dot(up)
	return g if h > -0.7 and h < 1.5 else level  # farther down is the sea bed under a deck


func _make_ducks() -> void:
	for k: int in _row.size():
		var d := MeshInstance3D.new()
		d.mesh = AssetLib.model_mesh(DUCK)
		d.visibility_range_end = 160.0
		add_child(d)
		d.global_transform = _row[k]
		d.visible = t <= 0.0
		_ducks.append(d)


# --- Moving it -----------------------------------------------------------------------------------------

func _see_through(k: float) -> void:
	for g: Node in (_car["root"] as Node3D).find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).transparency = k


## A push at each cough and when it catches, then a small idle that calms as the engine settles.
func _rock() -> void:
	var a: float = 0.0
	var lift: float = 0.0
	for c: float in COUGH_S:
		var u: float = t - c
		if u > 0.0:
			a += 0.022 * sin(u * 11.0) * exp(-3.6 * u) * smoothstep(0.0, 0.08, u)
	var e: float = t - CATCH_S
	if e > 0.0:
		a += 0.026 * sin(e * 8.5) * exp(-1.5 * e) * smoothstep(0.0, 0.1, e)
		var idle: float = smoothstep(0.0, 0.5, e) * lerpf(1.0, 0.35, smoothstep(1.0, 4.0, e)) * (1.0 - smoothstep(seconds() - 0.9, seconds() - 0.3, t))
		a += 0.0035 * sin(t * 19.0) * idle
		lift = 0.006 * sin(t * 23.0) * idle
	(_car["body"] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.75, 0)) \
		* Transform3D(Basis(_car["roll"], a), Vector3(0, lift - 0.75, 0))


func _lights() -> void:
	var k: float = 0.35 * smoothstep(0.4, 1.0, t) + 0.65 * smoothstep(CATCH_S - 0.1, CATCH_S + 0.9, t)
	k *= 1.0 - smoothstep(seconds() - 0.7, seconds() - 0.1, t)
	(_car["glow"] as StandardMaterial3D).emission_energy_multiplier = 2.6 * k
	for s: SpotLight3D in _beams:
		s.light_energy = 2.2 * k


func _wipe() -> void:
	var u: float = t - CATCH_S - 0.35
	var w: float = 0.0
	if u > 0.0 and u < 3.6:
		w = 0.5 - 0.5 * cos(u * TAU / 1.2)
	for n: Node3D in _car["wipers"]:
		n.basis = (n.get_meta("home") as Basis) * Basis(Vector3.BACK, deg_to_rad(lerpf(68.0, -52.0, w)))


func _open_up() -> void:
	Props.fold(_car, smoothstep(DOOR_S, DOOR_S + 0.6, t) - smoothstep(SHUT_S + 0.3, SHUT_S + 0.9, t))
	var k: float = smoothstep(DOOR_S + 0.4, DOOR_S + 0.95, t) - smoothstep(SHUT_S, SHUT_S + 0.5, t)
	_slide.visible = k > 0.001
	if not _slide.visible:
		return
	var ahead: Vector3 = (_landing - _sill).slide(up).normalized()
	var b: Basis = SphereMath.basis_from_up_fwd(up, -ahead)
	# It lies folded inside and comes out over the sill as it swings down.
	_slide.global_transform = Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(lerpf(-74.0, _slide_deg, k))) * Basis.from_scale(Vector3(1, 1, lerpf(0.12, 1.0, k))), _sill)


## Duck k, u seconds after its turn: out of the door, down the slide, and a waddle to its place.
func _walk(k: int, u: float, dt: float) -> void:
	var d: MeshInstance3D = _ducks[k]
	d.visible = u > 0.0
	if u <= 0.0:
		return
	var home: Transform3D = _row[k]
	var size: float = home.basis.get_scale().x
	var ahead: Vector3 = (_landing - _sill).slide(up).normalized()
	var down: float = 0.35 + 0.22 * _sill.distance_to(_landing)
	var face: Basis = SphereMath.basis_from_up_fwd(up, -ahead)
	if u < down:
		var s: float = u / down
		var p: Vector3 = (_sill - ahead * 0.3 * (1.0 - minf(s * 4.0, 1.0))).lerp(_landing, s * s)
		var lean: float = deg_to_rad(_slide_deg) * smoothstep(0.05, 0.25, s) * (1.0 - smoothstep(0.92, 1.0, s))
		d.global_transform = Transform3D((face * Basis(Vector3.RIGHT, lean)).scaled_local(Vector3.ONE * size), p + up * 0.03)
		return
	var gone: float = (u - down) * PACE
	var at: Vector3 = _landing
	var left: float = 0.0
	var nr: int = 0
	for i: int in range(1, _corners.size() + 1):  # corner to corner, then its own place
		var to: Vector3 = _corners[i] if i < _corners.size() else home.origin
		var part: float = at.distance_to(to)
		if gone < part:
			left = part - gone
			at = at.lerp(to, gone / part)
			break
		gone -= part
		at = to
		nr = i
	var aim: Vector3 = (_corners[nr + 1] if nr + 1 < _corners.size() else home.origin) if nr < _corners.size() else Vector3.ZERO
	var goal: Basis = SphereMath.basis_from_up_fwd(up, at - aim) if left > 0.05 and nr < _corners.size() else home.basis.orthonormalized()
	var turn: Basis = d.global_basis.orthonormalized() if u - down > dt * 1.5 else face
	turn = Basis(turn.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), 1.0 - exp(-9.0 * dt)))
	var busy: float = 1.0 if nr < _corners.size() else 0.0
	d.global_transform = Transform3D(turn.scaled_local(Vector3.ONE * size), at + up * 0.055 * absf(sin(u * 15.0)) * busy)
	# The waddle is only in the mesh's lean, so that it does not build up in the turn.
	d.rotate_object_local(Vector3.BACK, 0.15 * cos(u * 15.0) * dt * 15.0 * busy)


# --- Sounds --------------------------------------------------------------------------------------------

func _sounds() -> void:
	var p: Vector3 = _at.origin + up
	for c: float in COUGH_S:
		if _once("cough%.1f" % c, c):
			_voice(["wake_starter", "engine_cough"], p, 1.05 if c == COUGH_S[0] else 0.95, -4.0)
			_puff(c)
	if _once("catch", CATCH_S):
		_voice(["wake_engine_catch", "robot_start"], p, 0.6, -2.0)
		_puff(CATCH_S)
	if _smoke and t > CATCH_S + 1.3 and _smoke.emitting:
		_smoke.emitting = false
	if _once("horn", HORN_S):
		_voice(["wake_horn", "beep"], p, 0.75, -3.0)
	if _once("door", DOOR_S):
		_voice(["wake_bus_door", "hydraulic"], p, 1.3, -8.0)
	if _once("slide", DOOR_S + 0.9):
		_voice(["wake_gangway", "clunk"], _landing, 1.2, -9.0)
	for k: int in _ducks.size():
		if _once("duck%d" % k, FIRST_S + EVERY_S * k + 0.3) and k % 2 == 0:
			_voice(["wake_duck", "rubber_duck"], _landing, 0.85 + 0.09 * k, -9.0)
	if _once("shut", SHUT_S + 0.8):
		_voice(["wake_engine_settle", "steam_breath", "steam"], p, 1.0, -12.0)


func _puff(at_s: float) -> void:
	if _smoke:
		_smoke.emitting = at_s >= CATCH_S
		_smoke.one_shot = at_s < CATCH_S
		_smoke.explosiveness = 0.0 if at_s >= CATCH_S else 0.75
		_smoke.restart()


func _once(what: String, when: float) -> bool:
	if t < when or _said.has(what):
		return false
	_said[what] = true
	return true


## The first of these the game has.
func _voice(names: Array, at: Vector3, pitch: float, db: float) -> void:
	for n: String in names:
		if sound(n, at, pitch, db):
			return


## The view stays for the ducks, who come last.
func _hold_view(until_s: float) -> void:
	var v: WakeView = moment.get("view") as WakeView
	if v:
		v._hold = maxf(v._hold, float(moment.get("t")) + until_s - WakeView.OUT_S)
