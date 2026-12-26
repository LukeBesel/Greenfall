extends Node3D
## Throwing trash anywhere: what the first game (Trash Toss) unlocks. With no bale in his hands and trash in
## his chest Lumi holds the drop button, aims and lets go. The piece stays in the chest's count until it goes
## into a trash bin, and is paid there once, at the loose price; anywhere else it comes back to him. So
## nothing is lost and nothing counts twice, whatever happens on the way (a quit, a flight, a pressed bale).
## His longest throw and his longest into a bin are kept, and each has a hidden achievement.

const Thrown := preload("res://planet/games/thrown.gd")
const Arm := preload("res://planet/games/throw_arm.gd")
const Snow := preload("res://planet/games/snow_props.gd")
const STRONG: float = 1.2        # of the speed: 1.44 times as far
const AGAIN_S: float = 0.4
const LIE_S: float = 0.7         # so long it lies there before it comes back
const HOME_S: float = 0.55
const MOUTH_M: float = 1.15      # the bin takes what comes down this near the middle of its mouth
const BIGGEST_VOL: float = 1.6
const TELL_FAR_M: float = 15.0   # a throw shorter than this gets no number
const TELL_BIN_M: float = 6.0
const CURVE_M: float = 4.5       # Gull Drop: a piece that would come down this near a bin bends into it
const CURVE: float = 5.0

var games: YardGames
var lumi: Patch
var arm: Arm
var _air: Array[Thrown] = []
var _again: float = 0.0
var _carried: int = 0


func setup(p_lumi: Patch, cam: SphereCam) -> void:
	lumi = p_lumi
	arm = Arm.new()
	add_child(arm)
	arm.setup(lumi, cam)
	arm.good = func(a: Vector3, b: Vector3) -> bool: return _bin_at(a, b) != null
	arm.mask = PhysLayers.SOLID | PhysLayers.ROBOT


func open() -> bool:
	return YardGames.perk("throw") or snow() or DevHooks.has("throw-open")


## Snowball Fight: on Rime an empty chest is no reason not to throw. A snowball is worth nothing, bursts where it
## lands and is not a throw for the records, which are for trash.
func snow() -> bool:
	return games.planet == "rime" and lumi.compartment.is_empty() and YardGames.perk("snow")


## Whether he may begin to aim now.
func may() -> bool:
	return open() and _again <= 0.0 and games.game == null and _carried == 0 and lumi.carried.is_empty() \
		and lumi.input is PlayerInput and lumi.input.enabled and lumi.can_process() and not lumi.cine_hold \
		and lumi._cubing <= 0.0 and not lumi.has_meta("aboard") and (not lumi.compartment.is_empty() or snow()) \
		and (games.so.cam as SphereCam).view == "follow" and not Races.running(games.world)


func stop() -> void:
	if arm != null and arm.aiming:
		var p: Thrown = arm.piece
		arm.drop()
		if is_instance_valid(p):
			p.queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(lumi) or arm == null:
		return
	_again = maxf(0.0, _again - delta)
	if arm.aiming:
		if lumi.input.get("enabled") == false or lumi.cine_hold or not lumi.can_process() or not lumi.carried.is_empty() or games.game != null:
			stop()
		elif Input.is_action_pressed("drop"):
			arm.aim(delta)
		else:
			arm.power = power()
			_air.append(arm.let_go())
			_again = AGAIN_S
	elif Input.is_action_just_pressed("drop") and may():
		var p: Thrown = _pick()
		if p != null:
			arm.power = power()
			arm.take(p)
	_carried = lumi.carried.size()  # the press that puts his last bale down is not a throw as well
	for p: Thrown in _air.duplicate():
		if not is_instance_valid(p):
			_air.erase(p)
		else:
			_fly(p, delta)


## Can Alley makes his arm stronger. In the games it stays as it is, so that scores compare.
static func power() -> float:
	return STRONG if YardGames.perk("strong") else 1.0


## A piece of what he has in his chest: any kind, one he could hold.
func _pick() -> Thrown:
	if snow():
		return Snow.ball(self, games.so.globe.terrain.ground)
	var kinds: Array = lumi.compartment.contents.keys().filter(func(t: String) -> bool: return float(lumi.compartment.contents[t]) > 0.05)
	if kinds.is_empty():
		return null
	var type_id: String = kinds.pick_random()
	var models: Array = (Economy.junk_types.get(type_id, {}) as Dictionary).get("models", [])
	models = models.filter(func(m: Dictionary) -> bool: return float(m["vol"]) <= BIGGEST_VOL)
	if models.is_empty():
		return null
	var m: Dictionary = models.pick_random()
	var p := Thrown.new()
	add_child(p)
	p.setup(str(m["id"]), type_id, minf(float(m["vol"]), float(lumi.compartment.contents[type_id])), games.so.globe.terrain.ground)
	return p


## The bin whose mouth a piece falls into between two places.
func _bin_at(a: Vector3, b: Vector3) -> Depot:
	if a.length() < b.length():
		return null  # on its way up
	for n: Node in get_tree().get_nodes_in_group("depot"):
		var d := n as Depot
		if d == null or d.bare or not d.standing or not d.is_visible_in_tree():
			continue
		var mouth: Vector3 = d.mouth_world()
		if absf(mouth.x - a.x) > 6.0 or absf(mouth.y - a.y) > 6.0 or absf(mouth.z - a.z) > 6.0:
			continue
		if Geometry3D.get_closest_point_to_segment(mouth, a, b).distance_to(mouth) < MOUTH_M:
			return d
	return null


func _fly(p: Thrown, delta: float) -> void:
	if p.has_meta("home"):
		_come_home(p, delta)
		return
	var a: Vector3 = p.global_position
	if YardGames.perk("curve"):
		_bend(p, delta)
	var knocked: bool = p.step(delta)
	var bin: Depot = _bin_at(a, p.global_position) if not p.has_meta("snow") else null
	if bin != null:
		_into(bin, p)
		return
	if knocked:
		p.knock(p.vel.length() / 12.0)
		var bot: Node = p.met as Node
		if bot is CollisionObject3D and (bot as CollisionObject3D).collision_layer & PhysLayers.ROBOT:
			for v: Node in bot.find_children("*", "RobotVisual", true, false):
				(v as RobotVisual).nod(1.2)
	if p.has_meta("snow"):
		if knocked or p.still:
			_air.erase(p)
			Snow.burst(p)
		return
	if p.landed_at != Vector3.INF and not p.has_meta("told"):
		p.set_meta("told", true)
		_measure("far", Thrown.along(p.thrown_at, p.landed_at), p.landed_at)
	if p.still:
		p.set_meta("home", -LIE_S)


## The lucky hand: on its way down a piece that has met nothing yet is drawn to a bin's mouth close by.
func _bend(p: Thrown, delta: float) -> void:
	var up: Vector3 = p.global_position.normalized()
	if p.landed_at != Vector3.INF or p.vel.dot(up) > 0.0:
		return
	for n: Node in get_tree().get_nodes_in_group("depot"):
		var d := n as Depot
		if d == null or d.bare or not d.standing or not d.is_visible_in_tree():
			continue
		var way: Vector3 = d.mouth_world() - p.global_position
		var high: float = -way.dot(up)
		if high <= 0.1 or way.length() > 12.0:
			continue
		var fall: float = -p.vel.dot(up)
		var t: float = (sqrt(fall * fall + 2.0 * Thrown.GRAVITY * high) - fall) / Thrown.GRAVITY  # until it is as low as the mouth
		var side: Vector3 = way.slide(up)
		if (side - p.vel.slide(up) * t).length() < CURVE_M:
			var want: Vector3 = side / maxf(t, 0.05)
			p.vel += (want - p.vel.slide(up)) * (1.0 - exp(-CURVE * delta / maxf(t, 0.12)))
			return


func _measure(kind: String, metres: float, at: Vector3) -> void:
	var best: bool = YardGames.note_throw(kind, metres)
	if metres < (TELL_FAR_M if kind == "far" else TELL_BIN_M):
		return
	var words: String = tr("%.1f m") % metres
	if best:
		words = tr("%.1f m, your longest!") % metres
	Vfx.float_text(at + at.normalized() * 1.2, words, Color(0.7, 1.0, 0.8) if best else Color(1.0, 0.96, 0.84), 0.6, 1.0)


## Down the chute: now it leaves the chest, and is paid.
func _into(bin: Depot, p: Thrown) -> void:
	_air.erase(p)
	var chest: Compartment = lumi.compartment
	var vol: float = minf(p.vol, float(chest.contents.get(p.type_id, 0.0)))
	var mouth: Vector3 = bin.mouth_world()
	var metres: float = Thrown.along(p.thrown_at, mouth)
	p.queue_free()
	if vol > 0.0:
		chest.contents[p.type_id] = float(chest.contents[p.type_id]) - vol
		if float(chest.contents[p.type_id]) < 0.0001:
			chest.contents.erase(p.type_id)
		chest.fill = maxf(0.0, chest.fill - vol)
		var paid: float = Pace.dump_value({p.type_id: vol})
		GameState.add_currency("cubes", BigNum.from_float(paid))
		EventBus.compartment_changed.emit(chest.fill, lumi.capacity())
		lumi._show_chest(lumi.capacity())
		CoinFlight.receipt(mouth, paid)
		CoinFlight.fly(mouth, paid)
	Audio.play("bin_spill", 1.1, -8.0)
	Audio.play("coin", 1.15, -6.0, 0.0)
	if bin._fire:
		bin._fire.burn()
	_measure("far", metres, mouth)
	_measure("bin", metres, mouth)


## It flies back to his chest, where it was counted all along.
func _come_home(p: Thrown, delta: float) -> void:
	var t: float = float(p.get_meta("home")) + delta
	p.set_meta("home", t)
	if t < 0.0:
		return
	if not p.has_meta("start"):
		p.set_meta("start", p.global_position)
	var k: float = clampf(t / HOME_S, 0.0, 1.0)
	var a: Vector3 = p.get_meta("start")
	var b: Vector3 = lumi.model.chest_world()
	k = k * k
	p.global_position = a.lerp(b, k) + lumi.up() * minf(a.distance_to(b) * 0.12, 3.0) * sin(k * PI)
	p.scale = Vector3.ONE * lerpf(1.0, 0.35, k)
	if t >= HOME_S:
		_air.erase(p)
		p.queue_free()
		Audio.play("blip", 1.3, -16.0)
		lumi.model.hopper_pulse(0.4)
