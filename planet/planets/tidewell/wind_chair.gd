extends Node3D
## Grandad's chair on Pim's Hill. Aunt Tilde turned it to the harbour, so that somebody is always
## watching for the boats. Lumi carries it out of the wind, under the porch of the lookout hut
## (wind_shutters.gd). Out of hand by flying off or walking far away, it is back in its old place.
## After the storm it stands on the hill again, looking at the sea, and nobody says how.
## A job of wind_work.gd, one unit. The chair and the tree are built in wind_hut_props.gd.

const Props := preload("res://planet/planets/tidewell/wind_hut_props.gd")
const LIFT_S: float = 0.55
const LEAVE_M: float = 40.0
## Where the tree stands from the chair's old place: up the wind, its crown reaches over the chair.
const TREE_AT := Vector3(-1.45, 0, 1.15)
const TURN_MAX: float = 0.7
const FRONT_M: float = 0.8
## On the hill's top from its middle (metres, the base's own axes), beside the bench and the flag pole.
const HILL_AT := Vector2(1.0, -3.0)
## His antenna stands up between the chair's legs.
const SINK_M: float = 0.2

var run: Node3D
var site: int
var id: String
var _home: Transform3D
var _chair: MeshInstance3D
var _solid: CollisionShape3D
var _tree: Node3D
var _pick: Node3D
var _put: Node3D
var _held: bool = false
var _from: Transform3D
var _to: Transform3D
var _way: float = 1.0     # 0 to 1: from _from into Lumi's hands or to _to
var _lean: float = 0.0
var _time: float = 0.0


func setup(p_run: Node3D, p_site: int, p_id: String, _spec: Dictionary, at: Array[Transform3D]) -> void:
	run = p_run
	site = p_site
	id = p_id
	process_priority = 10  # after Lumi and his model: the chair rides on both
	process_physics_priority = 10
	var hill: Vector3 = _hill(at[0].origin)
	var up: Vector3 = hill.normalized()
	_home = Transform3D(SphereMath.basis_from_up_fwd(up, _harbour(hill)), hill)
	_tree = Props.tree()
	add_child(_tree)
	var wind := Transform3D(SphereMath.basis_from_up_fwd(up, run.sky.wind_dir(hill)), hill)
	_tree.global_transform = Transform3D(wind.basis, _ground(wind * TREE_AT))
	_tree.add_child(_body(0.16, 3.0))
	_chair = Props.chair()
	add_child(_chair)
	var body: StaticBody3D = _body(0.32, 1.0)
	_solid = body.get_child(0) as CollisionShape3D
	_chair.add_child(body)
	_pick = _spot(_home * Vector3(0, 0, -FRONT_M), tr("%s   pick up Grandad's chair") % "E", _take,
		func() -> bool: return not _held and _open())
	_stand(_home)
	_settle.call_deferred()  # the hut is laid out after the chair


func _body(radius: float, high: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = radius
	round_.height = high
	shape.shape = round_
	shape.position.y = high * 0.5
	body.add_child(shape)
	return body


func _spot(at: Vector3, words: String, on_use: Callable, enabled: Callable) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = Transform3D(_home.basis, _ground(at))
	run.use_spot(n, float(run.cfg["use_m"]), words, on_use, enabled)
	return n


## The top of the base's hill, which is no part of the planet's own ground; `other` without one.
func _hill(other: Vector3) -> Vector3:
	var base: SitePrefab = run.purpose().sm.prefab(site)
	if base != null:
		for n: Node in base.find_children("*", "Node3D", true, false):
			if n is TideSite and (n as TideSite).variant == "hill":
				var dune: Array = (n as TideSite).land["dunes"][0]
				return _ground((n as TideSite).to_global(Vector3(float(dune[0]) + HILL_AT.x, 0, float(dune[1]) + HILL_AT.y)))
	return other


func _ground(at: Vector3) -> Vector3:
	return Props.ground(self, run.work.terrain(), at)


## The way to the harbour, along the ground.
func _harbour(from: Vector3) -> Vector3:
	var up: Vector3 = from.normalized()
	return ((run.mail.hubs[0] as Vector3) * from.length() - from).slide(up).normalized()


func _done() -> bool:
	return run.unit_done(site, _unit())


func _unit() -> String:
	return "%s:0" % id


func _open() -> bool:
	return run.work.is_now(id) and not _done()


## Its place out of the wind is known once the hut stands. Before the night a chair that was brought
## in is there; afterwards it is back on the hill.
func _settle() -> void:
	var place: Dictionary = _lee()
	_to = place["chair"]
	_put = _spot(place["stand"], tr("%s   set the chair down out of the wind") % "E", _set_down, func() -> bool: return _held and _open())
	if _done() and run.phase() in ["ready", "watch"]:
		_stand(_to)


## {"chair": how it stands there, "stand": where Lumi puts it down}: against the hut's lee wall, turned
## to the harbour as far as the wall allows. Without a hut: down the wind from the tree.
func _lee() -> Dictionary:
	var up: Vector3 = _home.basis.y
	for job: Node3D in run.work.jobs:
		if job.has_method("lee_place"):
			var place: Dictionary = job.call("lee_place")
			var at: Vector3 = place["at"]
			up = at.normalized()
			var out: Vector3 = (place["out"] as Vector3).slide(up).normalized()
			var turn: float = clampf(out.signed_angle_to(_harbour(at), up), -TURN_MAX, TURN_MAX)
			return {"chair": Transform3D(SphereMath.basis_from_up_fwd(up, out.rotated(up, turn)), at), "stand": place["stand"]}
	var spot: Vector3 = _ground(_tree.to_global(Vector3(0, 0, -3.5)))
	return {"chair": Transform3D(_home.basis, spot), "stand": _ground(spot + _home.basis.x * FRONT_M)}


func _stand(at: Transform3D) -> void:
	_held = false
	_way = 1.0
	_lean = 0.0
	_chair.global_transform = at
	_solid.disabled = false


# --- Carrying --------------------------------------------------------------------------------------

func _take() -> void:
	_held = true
	_from = _chair.global_transform
	_way = 0.0
	_solid.set_deferred("disabled", true)
	Audio.play("whoosh", 0.8, -14.0)


func _set_down() -> void:
	_held = false
	_from = _chair.global_transform
	_way = 0.0
	run.finish_unit(site, _unit())


func _physics_process(_delta: float) -> void:
	if _held:
		(run.lumi() as Patch).model.carrying = true  # both arms up, as under a bale


func _process(delta: float) -> void:
	_time += delta
	var gust: float = float(run.sky.gust) * (0.3 if Settings.reduced_motion else 1.0)
	(_tree.get_child(0) as Node3D).rotation.x = -gust * (0.022 + 0.01 * sin(_time * 1.9))
	if _held and _lost():
		_stand(_home)
	if _held:
		_way = minf(_way + delta / LIFT_S, 1.0)
		_lean = lerpf(_lean, gust * (0.2 + 0.09 * sin(_time * 2.3)), minf(delta * 3.0, 1.0))
		_chair.global_transform = _from.interpolate_with(_leaned(_in_hands()), smoothstep(0.0, 1.0, _way))
	elif _way < 1.0:
		_way = minf(_way + delta / LIFT_S, 1.0)
		_chair.global_transform = _from.interpolate_with(_to, smoothstep(0.0, 1.0, _way))
		if _way >= 1.0:
			_stand(_to)
			Audio.play("thud", 1.3, -10.0)


## Over Lumi's head, on top of the bales if he carries some.
func _in_hands() -> Transform3D:
	var lumi: Patch = run.lumi()
	var seat: Transform3D = lumi.global_transform * CarryPoint.frame(lumi.model, lumi)
	var high: float = -CarryPoint.GAP - SINK_M if lumi.carried.is_empty() else lumi._stack_height(lumi.carried.size())
	var on: Vector3 = CarryPoint.of(lumi.model, lumi) + Vector3(0, high, 0)
	return Transform3D(seat.basis.orthonormalized(), seat * on)


## The wind takes hold of the chair and tips it a little its own way.
func _leaned(at: Transform3D) -> Transform3D:
	var up: Vector3 = at.origin.normalized()
	var axis: Vector3 = up.cross(run.sky.wind_dir(at.origin)).normalized()
	return Transform3D(Basis(axis, _lean) * at.basis, at.origin)


func _lost() -> bool:
	if run.mail._hopping() or run.mail.boat.aboard:
		return true
	var span: float = _home.origin.distance_to(_to.origin) + LEAVE_M
	return run.lumi().global_position.distance_to(_to.origin) > span


func _exit_tree() -> void:
	for n: Node3D in [_pick, _put]:
		if n != null:
			run.free_spot(n)


# --- For the card ----------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _done() or _put == null:
		return {}
	return {"pos": (_put if _held else _pick).global_position}
