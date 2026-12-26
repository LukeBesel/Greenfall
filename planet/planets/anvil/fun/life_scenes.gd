extends RefCounted
## The scenes of life at Anvil's restored bases: build(kind, opts) gives one ready to stand on the
## ground, +Z to the visitor. Which base gets which: data/planets/anvil/fun/life.json.
## opts: visits  how often Lumi has come here (1 = the first time): what has moved on since
##       used    how often E was answered here, in all
##       step    how many of the base's scenes are there already, 1..4 (the bunting grows with it)
##       robots  [[type, look], ..] of the player's crew
##       and whatever the table's entry says (paint, items, cargo, ..)

const Scene := preload("res://planet/planets/anvil/fun/life_scene.gd")
const P := preload("res://planet/planets/anvil/fun/life_props.gd")
## Scenes that show something new at every return.
const MOVES_ON: Array[String] = ["gong", "belt", "mugs", "cairn", "boats", "barge", "brazier", "chimes", "easel", "marbles",
	"drips", "potter", "fishing", "phone", "kites", "mirror", "train", "press", "chess", "signal", "washing", "stall", "fence", "polish"]


static func build(kind: String, opts: Dictionary) -> Scene:
	var s := Scene.new()
	s.name = "Life" + kind.to_pascal_case()
	s.kind = kind
	s.opts = opts
	var made: Dictionary = {
		"gong": _gong, "belt": _belt, "mugs": _mugs, "signal": _signal, "cairn": _cairn, "boats": _boats, "barge": _barge,
		"brazier": _brazier, "chimes": _chimes, "easel": _easel, "marbles": _marbles, "drips": _drips, "potter": _potter,
		"fishing": _fishing, "phone": _phone, "kites": _kites, "mirror": _mirror, "train": _train, "press": _press, "chess": _chess,
		"cart": _cart, "washing": _washing, "stall": _stall, "bunting": _bunting, "hut": _hut, "sleeper": _sleeper,
		"polish": _polish, "fence": _fence, "bench": _bench,
	}
	(made[kind] as Callable).call(s, opts)
	return s


static func _n(opts: Dictionary, key: String, least: int = 1) -> int:
	return maxi(least, int(opts.get(key, least)))


static func _touch(s: Scene, at: Vector3, answer: Callable, reach_m: float = 2.6) -> void:
	s.answer_at = s.pivot(at)
	s.reach_m = reach_m
	s.answer = answer


# --- What answers him: one at each base ---------------------------------------------------------

## The lunch gong. Two robots wait by the pot; one more bowl stands ready at every return.
static func _gong(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(1)
	for x: float in [-0.85, 0.85]:
		P.post(b, Vector3(x, 0, 0), 2.15)
		b.rod(P.TIMBER, Vector3(x, 0.05, 0.42), Vector3(x, 0.8, 0.02), 0.04, 6)
		b.rod(P.TIMBER, Vector3(x, 0.05, -0.42), Vector3(x, 0.8, -0.02), 0.04, 6)
	b.box(P.TIMBER, Vector3(2.2, 0.15, 0.17), P.at(0, 2.2, 0), 0.02)
	b.box("paint:#b5452f", Vector3(1.0, 0.24, 0.05), P.at(0, 2.42, 0.03), 0.015)
	P.table(b, P.at(-2.35, 0, -0.35), Vector2(1.5, 0.75), 0.6)
	b.cyl(P.DARK, 0.25, 0.3, P.at(-2.7, 0.6, -0.4), 0.03, 18)
	b.cyl("paint:#8a5a2a", 0.22, 0.02, P.at(-2.7, 0.885, -0.4), 0.005, 16)
	for k: int in mini(2 + _n(o, "visits"), 9):
		b.add(P.ENAMEL[k % 5], KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 1), Vector3(0.13, 0.06, 1), Vector3(0.12, 0.065, 1), Vector3(0.04, 0.02, 1), Vector3(0, 0.02, 0)]), 14), P.at(-2.02, 0.6 + k * 0.034, -0.25))
	s.mesh(b)
	s.steam(Vector3(-2.7, 0.95, -0.4), 0.3)
	var hang: Node3D = s.pivot(Vector3(0, 2.12, 0))
	var g := Scene.builder(2)
	var disc := PackedVector3Array([Vector3(0, 0.05, 0), Vector3(0.12, 0.05, 1), Vector3(0.16, 0.02, 0), Vector3(0.52, 0.0, 0), Vector3(0.58, -0.02, 1), Vector3(0.58, -0.08, 1), Vector3(0.54, -0.08, 1), Vector3(0.5, -0.02, 0), Vector3(0, 0.0, 0)])
	g.add("paint:#b98a3c", KitMesh.lathe(disc, 32), KitMesh.xf(Vector3(0, -0.86, 0), Vector3(90, 0, 0)))
	for x: float in [-0.3, 0.3]:
		g.rod("rubber", Vector3(x, 0, 0), Vector3(x, -0.4, 0), 0.012, 5)
	s.mesh(g, hang)
	var beat: Node3D = s.pivot(Vector3(0.98, 1.5, 0.1))
	var m := Scene.builder(3)
	m.rod(P.PLANK, Vector3(0, 0, 0), Vector3(0, -0.6, 0), 0.02, 6)
	m.cyl(P.CREAM, 0.075, 0.15, KitMesh.xf(Vector3(0.075, -0.62, 0), Vector3(0, 0, 90)), 0.03, 12)
	s.mesh(m, beat)
	var swing: Dictionary = s.sway(hang, 0.012, 0.35, Vector3.RIGHT)
	s.robot(0, Vector3(-1.7, 0, 0.75), 20)
	s.robot(1, Vector3(-3.1, 0, 0.65), 35)
	s.solid(Vector3(1.5, 0.9, 0.75), Vector3(-2.35, 0, -0.35))
	_touch(s, Vector3(0, 0, 0.5), func() -> void:
		var tw: Tween = s.create_tween()
		tw.tween_property(beat, "rotation", Vector3(0.5, -0.9, 0), 0.22)
		tw.tween_property(beat, "rotation", Vector3(-0.2, 0.5, 0.5), 0.12)
		tw.tween_callback(func() -> void:
			swing["kick"] = 0.3
			s.sound("gong", "ding", 0.32, 0.0)
			s.wave_all())
		tw.tween_property(beat, "rotation", Vector3.ZERO, 0.7)
		s.busy = 3.0)


## One bale on a round belt, for ever. It has a label more at every return.
static func _belt(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(4)
	b.add("paint:#2f62a0", AnvilHubs.ring(0.86, 1.82, -0.25, 0.42, 36), Transform3D.IDENTITY)
	b.add("hazard", AnvilHubs.ring(1.80, 1.9, 0.36, 0.47, 36), Transform3D.IDENTITY)
	b.add("steel", AnvilHubs.ring(0.8, 0.92, 0.36, 0.47, 28), Transform3D.IDENTITY)
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.box(P.DARK, Vector3(0.07, 0.42, 0.05), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 1.83, 0.14, sin(a) * 1.83)), 0.01)
	b.cyl("paint:#2f62a0", 0.42, 0.75, P.at(0, -0.1, 0), 0.05, 20)
	b.rod("steel", Vector3(0, 0.6, 0), Vector3(0, 1.9, 0), 0.05, 8)
	b.cyl("trim:#ff9a3c", 0.09, 0.14, P.at(0, 1.9, 0), 0.03, 12)
	b.box(P.DARK, Vector3(0.3, 0.85, 0.24), P.at(2.35, 0.35, 0.9), 0.03)
	s.mesh(b)
	var top: Node3D = s.pivot(Vector3(0, 0.43, 0))
	var r := Scene.builder(5)
	r.add("rubber", AnvilHubs.ring(0.92, 1.8, -0.03, 0.0, 36), Transform3D.IDENTITY)
	for k: int in 24:
		var a: float = TAU * k / 24.0
		r.box("paint:#55504c", Vector3(0.84, 0.012, 0.03), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 1.36, 0.004, sin(a) * 1.36)), 0.002)
	P.bale(r, P.at(1.36, 0.01, 0, 8), 0.62)
	for k: int in mini(_n(o, "visits"), 12):
		var face: Transform3D = P.at(1.36, 0, 0, 8) * KitMesh.xf(Vector3(-0.2 + 0.2 * (k % 3), 0.12 + 0.11 * (k / 3), 0.375), Vector3(0, 0, 11.0 * sin(k * 2.3)))
		r.box(P.ENAMEL[k % 5], Vector3(0.16, 0.09, 0.012), face, 0.003)
		r.box(P.DARK, Vector3(0.1, 0.012, 0.014), face, 0.001)
	s.mesh(r, top)
	var bale_at: Node3D = s.pivot(Vector3(1.36, 0.4, 0), top)
	var turn: Dictionary = s.spin(top, 0.42)
	var lever: Node3D = s.pivot(Vector3(2.35, 0.75, 0.9))
	var l := Scene.builder(6)
	l.rod("steel", Vector3.ZERO, Vector3(0, 0.5, 0), 0.022, 6)
	l.add("paint:#b5452f", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3.ONE * 0.07), Vector3(0, 0.52, 0)))
	s.mesh(l, lever)
	lever.rotation.z = -0.5
	Scene.watch(s.robot(0, Vector3(-2.75, 0, 0.7), -75), bale_at)
	s.solid(Vector3(3.0, 0.45, 3.0), Vector3.ZERO)
	_touch(s, Vector3(2.35, 0, 1.0), func() -> void:
		var way: float = -signf(float(turn["speed"]))
		var tw: Tween = s.create_tween()
		tw.tween_property(lever, "rotation:z", 0.5 * -way, 0.25)
		tw.tween_callback(func() -> void: s.sound("belt", "clunk", 0.8, -3.0))
		tw.tween_method(func(v: float) -> void: turn["speed"] = v, float(turn["speed"]), way * 0.42, 1.6)
		s.busy = 2.0)


## The canteen's break wall: two robots, a kettle, mugs of warm oil; the empties are never washed.
static func _mugs(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(7)
	P.low_wall(b, P.at(0, 0, -0.75), 3.8, 0.72)
	P.kettle(b, P.at(-0.25, 0.72, -0.75))
	for k: int in mini(1 + _n(o, "visits"), 9):
		P.mug(b, P.at(0.25 + k * 0.19, 0.72, -0.78 + 0.07 * sin(k * 2.2), k * 70.0), k + 1, false)
	P.mug(b, P.at(-0.75, 0.72, -0.7, 30), 2)
	P.drum_table(b, P.at(0, -0.02, 0.15), 0.42, 0.42)
	P.mug(b, P.at(0.2, 0.4, 0.05, 200), 0)
	b.box("paint:#6b4a33", Vector3(0.34, 0.09, 0.26), P.at(-1.45, 0.76, -0.75, 15), 0.03, 2)
	s.mesh(b)
	s.steam(Vector3(0.0, 0.98, -0.75), 0.2)
	s.steam(Vector3(0.2, 0.6, 0.05), 0.14)
	var offer: Node3D = s.pivot(Vector3(-0.14, 0.4, 0.25))
	var m := Scene.builder(8)
	P.mug(m, P.at(0, 0, 0, 40), 4)
	s.mesh(m, offer)
	var warm: CPUParticles3D = s.steam(Vector3(0, 0.2, 0), 0.16, offer)
	s.robot(0, Vector3(-1.1, 0, 0.15), 28)
	s.robot(1, Vector3(1.1, 0, 0.1), -28)
	s.solid(Vector3(3.8, 0.7, 0.4), Vector3(0, 0, -0.75))
	s.solid(Vector3(0.6, 0.4, 0.6), Vector3(0, 0, 0.15))
	_touch(s, Vector3(0, 0, 0.6), func() -> void:
		Scene.wave(s.robots[0])
		var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(offer, "position", Vector3(-0.1, 0.62, 0.78), 0.7)
		tw.tween_callback(func() -> void: s.sound("mug", "tick", 0.7, -4.0))
		tw.tween_interval(1.1)
		tw.tween_callback(func() -> void: s.sound("sip", "steam", 1.7, -12.0))
		tw.tween_property(offer, "rotation:x", 0.7, 0.35)
		tw.tween_interval(0.7)
		tw.tween_property(offer, "rotation:x", 0.0, 0.3)
		tw.tween_property(offer, "position", Vector3(-0.14, 0.4, 0.25), 0.6)
		tw.tween_callback(func() -> void: Scene.wave(s.robots[1]))
		warm.restart()
		s.busy = 5.0)


## A tub on its own rail with a signal that it obeys; the heap by the track is one load bigger.
static func _signal(s: Scene, o: Dictionary) -> void:
	var ride: Dictionary = _railway(s, o, 2.0, 1.15, 0.42)
	var b := Scene.builder(9)
	P.cargo(b, P.at(0, -0.03, 0), str(o.get("cargo", "ore")), Vector2(1.0 + 0.12 * mini(_n(o, "visits"), 6), 0.8 + 0.1 * mini(_n(o, "visits"), 6)), 12 + 5 * mini(_n(o, "visits"), 7))
	var mast := Vector3(0.35, 0, 1.75)
	P.post(b, mast, 1.9, P.CREAM, 0.05)
	b.cyl(P.DARK, 0.07, 0.16, KitMesh.xf(mast + Vector3(0, 1.9, 0)), 0.03, 10)
	b.box(P.DARK, Vector3(0.24, 0.5, 0.2), KitMesh.xf(mast + Vector3(0.45, 0.22, 0)), 0.02)
	s.mesh(b)
	var arm: Node3D = s.pivot(mast + Vector3(0, 1.72, 0.09))
	var a := Scene.builder(10)
	a.box("paint:#b5302a", Vector3(0.68, 0.15, 0.025), P.at(0.32, 0, 0), 0.006)
	a.box(P.CREAM, Vector3(0.07, 0.152, 0.028), P.at(0.52, 0, 0), 0.003)
	a.cyl("trim:#58c860", 0.055, 0.03, KitMesh.xf(Vector3(-0.07, 0, 0), Vector3(90, 0, 0)), 0.008, 12)
	s.mesh(a, arm)
	arm.rotation.z = 0.7
	var lever: Node3D = s.pivot(mast + Vector3(0.45, 0.45, 0))
	var l := Scene.builder(11)
	l.rod("steel", Vector3.ZERO, Vector3(0, 0.45, 0), 0.02, 6)
	s.mesh(l, lever)
	lever.rotation.z = 0.4
	s.mem["go"] = true
	s.robot(0, Vector3(-1.5, 0, 2.15), 12)
	s.on_step = func(delta: float) -> void:
		var here: Vector3 = (ride["node"] as Node3D).position
		var stop: bool = not bool(s.mem["go"]) and here.z > 0.9 and absf(here.x + 0.25) < 0.45
		ride["speed"] = move_toward(float(ride["speed"]), 0.0 if stop else 0.75, delta * (2.4 if stop else 0.6))
	_touch(s, mast + Vector3(0.45, 0, 0.3), func() -> void:
		s.mem["go"] = not bool(s.mem["go"])
		s.sound("signal", "clunk", 1.2, -4.0)
		var tw: Tween = s.create_tween().set_parallel()
		tw.tween_property(lever, "rotation:z", 0.4 if s.mem["go"] else -0.4, 0.2)
		tw.tween_property(arm, "rotation:z", 0.7 if s.mem["go"] else 0.0, 0.4).set_trans(Tween.TRANS_BACK)
		Scene.wave(s.robots[0]))


## Flat stones, one on the other. A robot adds one between two visits, and Lumi may add his own.
static func _cairn(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(12)
	b.cyl("concrete", 0.62, 0.3, P.at(0, -0.2, 0), 0.04, 18)
	for k: int in 9:
		b.add("paint:#54494a", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.4).scaled(Vector3(0.2, 0.08, 0.15)), Vector3(1.15 + 0.3 * sin(k * 2.0), 0.04 + 0.05 * (k % 3), 0.35 + 0.28 * cos(k * 1.7))))
	for k: int in 3:
		var x: float = -1.5 + k * 0.42
		for q: int in 2 + (k + _n(o, "visits")) % 3:
			b.add("paint:#6a5a56", KitMesh.pebble(q % 4), Transform3D(Basis(Vector3.UP, q * 1.3).scaled(Vector3(0.13 - q * 0.02, 0.05, 0.11 - q * 0.018)), Vector3(x, 0.05 + q * 0.085, 0.75 - k * 0.12)))
	s.mesh(b)
	var stones: int = 2 + mini(_n(o, "visits") + int(o.get("used", 0)), 9)
	var top: Node3D = s.pivot(Vector3(0, 0.1, 0))
	var c := Scene.builder(13)
	for k: int in stones:
		_stone(c, k)
	s.mesh(c, top)
	var rock: Dictionary = s.sway(top, 0.003, 0.3)
	s.mem["n"] = stones
	s.robot(0, Vector3(-0.95, 0, -0.4), 40)
	s.solid(Vector3(0.7, 1.0, 0.7), Vector3.ZERO)
	_touch(s, Vector3(0, 0, 0.6), func() -> void:
		var n: int = s.mem["n"]
		if n >= 12:
			# High enough: it leans, everybody holds still, and it stays up.
			rock["kick"] = 0.05
			s.sound("stone", "thunk", 0.8, -9.0)
			s.robots[0].nod()
			return
		var one: Node3D = s.pivot(Vector3(0.7, 0.5, 0.8), top)
		var d := Scene.builder(14)
		_stone(d, n)
		s.mesh(d, one)
		var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(one, "position", Vector3(0, 0.35, 0), 0.8)
		tw.tween_property(one, "position", Vector3.ZERO, 0.5)
		tw.tween_callback(func() -> void:
			s.sound("stone", "thunk", 1.3, -5.0)
			rock["kick"] = 0.02
			Scene.wave(s.robots[0]))
		s.mem["n"] = n + 1
		s.busy = 2.2)


static func _stone(b: KitMesh.Builder, k: int) -> void:
	var r: float = 0.4 * pow(0.9, k)
	var y: float = 0.0
	for q: int in k:
		y += 0.24 * pow(0.93, q) * 0.62
	b.add(["paint:#6a5a56", "paint:#7d6a5e", "paint:#54494a"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 2.2).scaled(Vector3(r, 0.12 * pow(0.93, k), r * 0.82)), Vector3(0.025 * sin(k * 2.6), y + 0.1, 0.02 * cos(k * 1.9))))


## Tin boats with rag sails on a round basin; there is one more of them every time.
static func _boats(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(15)
	b.add("concrete", AnvilHubs.ring(1.5, 1.75, -0.3, 0.42, 32), Transform3D.IDENTITY)
	b.add(P.CREAM, AnvilHubs.ring(1.46, 1.8, 0.4, 0.47, 32), Transform3D.IDENTITY)
	b.cyl("paint:#2c4a4d", 1.52, 0.1, P.at(0, 0.05, 0), 0.01, 32)
	b.cyl("water", 1.5, 0.03, P.at(0, 0.3, 0), 0.0, 32)
	b.rod("steel", Vector3(0, 0.1, 0), Vector3(0, 0.62, 0), 0.05, 10)
	b.cyl("steel", 0.13, 0.04, P.at(0, 0.6, 0), 0.01, 14)
	s.mesh(b)
	var fleet: Array[Dictionary] = []
	for k: int in mini(2 + _n(o, "visits"), 8):
		var hub: Node3D = s.pivot(Vector3(0, 0.325, 0))
		hub.rotation.y = k * 2.4
		var boat: Node3D = s.pivot(Vector3(0.45 + 0.26 * (k % 4), 0, 0), hub)
		var c := Scene.builder(16 + k)
		_tin_boat(c, k)
		s.mesh(c, boat)
		s.sway(boat, 0.06, 0.32 + 0.05 * k, Vector3.BACK, k * 1.1)
		fleet.append(s.spin(hub, (0.24 - 0.035 * (k % 4)) * (1.0 if k % 2 == 0 else 0.8)))
	s.mem["push"] = 0.0
	s.mem["speeds"] = fleet.map(func(f: Dictionary) -> float: return f["speed"])
	s.on_step = func(delta: float) -> void:
		s.mem["push"] = move_toward(float(s.mem["push"]), 0.0, delta * 0.5)
		for k: int in fleet.size():
			fleet[k]["speed"] = float((s.mem["speeds"] as Array)[k]) * (1.0 + float(s.mem["push"]))
	Scene.watch(s.robot(0, Vector3(-1.6, 0, 1.75), 140), s.pivot(Vector3(0, 0.3, 0)))
	s.solid(Vector3(2.7, 0.45, 2.7), Vector3.ZERO)
	_touch(s, Vector3(0.6, 0, 1.9), func() -> void:
		s.mem["push"] = 4.0
		s.sound("splash", "whoosh", 1.5, -10.0)
		Scene.wave(s.robots[0])
		s.busy = 2.0)


static func _tin_boat(b: KitMesh.Builder, k: int) -> void:
	var hull: String = P.ENAMEL[k % 5]
	b.add(hull, AnvilHubs.prism(PackedVector2Array([Vector2(-0.05, -0.02), Vector2(0.05, -0.02), Vector2(0.085, 0.07), Vector2(-0.085, 0.07)]), 0.24))
	for z: float in [-1.0, 1.0]:
		b.add(hull, AnvilHubs.prism(PackedVector2Array([Vector2(-0.085, 0), Vector2(0.085, 0), Vector2(0, 0.13)]), 0.05), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * z), Vector3(0, 0.045, 0.12 * z)))
	b.rod(P.TIMBER, Vector3(0, 0.05, -0.02), Vector3(0, 0.42, -0.02), 0.008, 5)
	b.add(P.CREAM if k % 2 == 0 else P.CLOTH[k % 5], AnvilHubs.prism(PackedVector2Array([Vector2(0, 0.1), Vector2(0.2, 0.12), Vector2(0, 0.4)]), 0.01), KitMesh.xf(Vector3(0, 0, -0.01), Vector3(0, -70, 0)))


## A short cut of canal with a tunnel at one end: a little barge comes out, ties up, and goes again.
static func _barge(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(30)
	for z: float in [-0.95, 0.95]:
		b.box("concrete", Vector3(7.2, 0.95, 0.24), P.at(0.2, 0.08, z), 0.03)
		b.box(P.CREAM, Vector3(7.3, 0.07, 0.32), P.at(0.2, 0.56, z), 0.015)
	b.box("concrete", Vector3(0.24, 0.95, 2.1), P.at(3.75, 0.08, 0), 0.03)
	b.box("paint:#20302f", Vector3(7.0, 0.1, 1.75), P.at(0.2, 0.05, 0), 0.01)
	b.box("water", Vector3(7.0, 0.03, 1.72), P.at(0.2, 0.36, 0), 0.0)
	# The tunnel: a brick block with a dark mouth, grown over.
	b.box("brick", Vector3(2.7, 0.55, 2.4), P.at(-2.45, 1.62, 0), 0.03)
	for z: float in [-0.95, 0.95]:
		b.box("brick", Vector3(2.7, 1.5, 0.5), P.at(-2.45, 0.7, z), 0.02)
	b.box("paint:#0d0b0a", Vector3(0.1, 1.0, 1.5), P.at(-2.2, 0.86, 0), 0.0)
	b.add(P.CREAM, AnvilHubs.ring(0.74, 0.92, 0.0, 0.08, 20, 180), Transform3D(Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI * 0.5), Vector3(-1.12, 0.62, 0)))
	b.box("concrete", Vector3(2.85, 0.1, 2.55), P.at(-2.45, 1.93, 0), 0.02)
	for k: int in 6:
		KitProps.bush(b, P.at(-3.5 + k * 0.42, 1.95, 0.7 * sin(k * 2.0)), 0.26)
	b.cyl(P.DARK, 0.08, 0.26, P.at(1.2, 0.58, 1.0), 0.02, 12)
	b.cyl(P.DARK, 0.11, 0.05, P.at(1.2, 0.8, 1.0), 0.02, 12)
	P.post(b, Vector3(2.9, 0, 1.45), 1.35, P.TIMBER, 0.05)
	b.box(P.TIMBER, Vector3(0.34, 0.07, 0.07), P.at(2.76, 1.36, 1.45), 0.01)
	s.mesh(b)
	var kinds: Array = ["coal", "flowers", "bricks", "apples", "pots", "coils"]
	var boat: Node3D = s.pivot(Vector3(1.2, 0.3, 0))
	var c := Scene.builder(31)
	c.add("paint:#a8452a", AnvilHubs.prism(PackedVector2Array([Vector2(-0.42, 0), Vector2(0.42, 0), Vector2(0.54, 0.32), Vector2(-0.54, 0.32)]), 1.9), KitMesh.xf(Vector3.ZERO, Vector3(0, 90, 0)))
	for x: float in [-1.0, 1.0]:
		c.add("paint:#a8452a", AnvilHubs.prism(PackedVector2Array([Vector2(-0.54, 0), Vector2(0.54, 0), Vector2(0, 0.42)]), 0.2), Transform3D(Basis(Vector3.UP, -PI * 0.5 * x) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.94 * x, 0.2, 0)))
	for z: float in [-0.52, 0.52]:
		c.box(P.CREAM, Vector3(1.95, 0.05, 0.07), P.at(0, 0.33, z), 0.01)
	c.box("paint:#3d6b63", Vector3(0.44, 0.42, 0.7), P.at(0.62, 0.48, 0), 0.03)
	c.box("trim:#ffb45a", Vector3(0.2, 0.14, 0.72), P.at(0.62, 0.54, 0), 0.01)
	c.box(P.CREAM, Vector3(0.52, 0.05, 0.8), P.at(0.62, 0.71, 0), 0.015)
	c.cyl(P.DARK, 0.05, 0.24, P.at(0.74, 0.72, 0.18), 0.01, 10)
	P.cargo(c, P.at(-0.3, 0.28, 0, 90), str(kinds[posmod(_n(o, "visits") - 1, kinds.size())]), Vector2(0.9, 1.15), 22)
	s.mesh(c, boat)
	var rope := Scene.builder(32)
	rope.tube("rubber", PackedVector3Array([Vector3(1.2, 0.72, 0.98), Vector3(1.0, 0.6, 0.75), Vector3(0.8, 0.66, 0.52)]), 0.018, 5)
	var line: MeshInstance3D = s.mesh(rope)
	var bell: Node3D = s.pivot(Vector3(2.62, 1.32, 1.45))
	var d := Scene.builder(33)
	d.add("paint:#b98a3c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, -0.02, 0), Vector3(0.07, -0.12, 0), Vector3(0.1, -0.16, 1), Vector3(0.08, -0.16, 1), Vector3(0, -0.05, 0)]), 14))
	s.mesh(d, bell)
	var ring: Dictionary = s.sway(bell, 0.03, 0.9)
	Scene.watch(s.robot(0, Vector3(0.2, 0, 1.75), 15), boat)
	s.mem["wait"] = 16.0  # tied up; then out of sight and back
	s.mem["way"] = 0.0
	s.on_step = func(delta: float) -> void:
		var way: float = s.mem["way"]
		var x: float = boat.position.x
		if way == 0.0:
			s.mem["wait"] = float(s.mem["wait"]) - delta
			if float(s.mem["wait"]) <= 0.0:
				s.mem["way"] = -1.0 if x > 0.0 else 1.0
		else:
			var left: float = (x + 2.9) if way < 0.0 else (1.2 - x)
			boat.position.x = x + way * delta * clampf(minf(left, absf(4.1 - left)) * 0.6, 0.06, 0.42)
			if left < 0.02:
				s.mem["way"] = 0.0
				s.mem["wait"] = 18.0 if way > 0.0 else 5.0
				if way > 0.0:
					s.sound("barge", "thunk", 0.8, -10.0)
		boat.position.y = 0.3 + sin(s.t * 1.3) * 0.012
		boat.rotation.x = sin(s.t * 0.9) * 0.018
		line.visible = float(s.mem["way"]) == 0.0 and boat.position.x > 0.0
	s.solid(Vector3(7.4, 0.6, 2.1), Vector3(0.2, 0, 0))
	s.solid(Vector3(2.7, 1.9, 2.4), Vector3(-2.45, 0, 0))
	_touch(s, Vector3(2.5, 0, 1.75), func() -> void:
		ring["kick"] = 0.6
		s.sound("barge_bell", "ding", 0.9, -3.0)
		s.mem["wait"] = 0.6
		Scene.wave(s.robots[0])
		s.busy = 2.5)


## A fire basket two robots warm their wheels at. On the plank: small castings, one more each time.
static func _brazier(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(34)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod(P.DARK, Vector3(cos(a) * 0.42, -0.08, sin(a) * 0.42), Vector3(cos(a) * 0.26, 0.4, sin(a) * 0.26), 0.03, 6)
	for y: float in [0.38, 0.58, 0.8]:
		b.add(P.DARK, AnvilHubs.ring(0.3 + y * 0.12, 0.335 + y * 0.12, y, y + 0.045, 20), Transform3D.IDENTITY)
	for k: int in 14:
		var a: float = TAU * k / 14.0
		b.rod(P.DARK, Vector3(cos(a) * 0.34, 0.38, sin(a) * 0.34), Vector3(cos(a) * 0.425, 0.84, sin(a) * 0.425), 0.014, 5)
	b.cyl(P.DARK, 0.34, 0.04, P.at(0, 0.37, 0), 0.01, 18)
	P.drum_table(b, P.at(1.65, 0, -0.75), 0.36, 0.36)
	P.cargo(b, P.at(-1.75, 0, -0.75), "coal", Vector2(0.8, 0.7), 18)
	P.table(b, P.at(0, 0, -1.55), Vector2(2.4, 0.42), 0.75)
	for k: int in mini(_n(o, "visits") + 1, 8):
		_casting(b, P.at(-1.02 + k * 0.29, 0.75, -1.55, 12.0 * sin(k * 2.0)), k)
	s.mesh(b)
	var fire: Node3D = s.pivot(Vector3(0, 0.42, 0))
	var c := Scene.builder(35)
	for k: int in 22:
		var a: float = k * 2.4
		var r: float = 0.075 * sqrt(float(k))
		c.add(["trim:#ff5a14", "trim:#ff8a2a", "paint:#2a2321"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.1, 0.085, 0.1)), Vector3(cos(a) * r, 0.3 - r * 0.35, sin(a) * r)))
	c.cyl("trim:#c23408", 0.33, 0.22, P.at(0, 0.0, 0), 0.03, 16)
	s.mesh(c, fire)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.omni_range = 5.0
	glow.light_energy = 1.0
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 40.0
	glow.position = Vector3(0, 1.1, 0)
	s.add_child(glow)
	s.steam(Vector3(0, 0.95, 0), 0.34, null, 4)
	s.mem["heat"] = 0.0
	s.on_step = func(delta: float) -> void:
		s.mem["heat"] = move_toward(float(s.mem["heat"]), 0.0, delta * 0.12)
		glow.light_energy = 1.0 + 1.1 * float(s.mem["heat"]) + 0.08 * sin(s.t * 3.1) + 0.05 * sin(s.t * 7.3)
	Scene.watch(s.robot(0, Vector3(-1.05, 0, 0.3), 70), fire)
	Scene.watch(s.robot(1, Vector3(1.1, 0, 0.25), -65), fire)
	s.solid(Vector3(0.75, 0.85, 0.75), Vector3.ZERO)
	_touch(s, Vector3(0, 0, 0.75), func() -> void:
		var lump: Node3D = s.pivot(Vector3(0.1, 0.7, 1.0))
		var d := Scene.builder(36)
		d.add("paint:#262322", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3.ONE * 0.1), Vector3.ZERO))
		s.mesh(d, lump)
		var tw: Tween = s.create_tween()
		tw.tween_property(lump, "position", Vector3(0.05, 1.25, 0.4), 0.3)
		tw.tween_property(lump, "position", Vector3(0, 0.72, 0), 0.25)
		tw.tween_callback(func() -> void:
			lump.queue_free()
			s.sound("coal", "crunch", 0.8, -5.0)
			s.mem["heat"] = 1.0
			s.wave_all())
		s.busy = 2.5)


## Small things somebody casts for the pleasure of it: anvil, star, bell, cog, boat, heart, key, moon.
static func _casting(b: KitMesh.Builder, t: Transform3D, k: int) -> void:
	var metal: String = ["paint:#8d9296", "paint:#b98a3c", "paint:#a0603a"][k % 3]
	match k % 8:
		0:
			b.box(metal, Vector3(0.14, 0.03, 0.1), t * P.at(0, 0.015, 0), 0.006)
			b.box(metal, Vector3(0.07, 0.07, 0.06), t * P.at(0, 0.06, 0), 0.006)
			b.box(metal, Vector3(0.2, 0.05, 0.085), t * P.at(-0.01, 0.115, 0), 0.01)
		1, 3, 5, 7:
			var n: int = {1: 10, 3: 24, 5: 18, 7: 20}[k % 8]
			var hull := PackedVector2Array()
			for q: int in n:
				var a: float = TAU * q / n + PI * 0.5
				var r: float = 0.1
				if k % 8 == 1:
					r = 0.1 if q % 2 == 0 else 0.045
				elif k % 8 == 3:
					r = 0.1 if (q / 2) % 2 == 0 else 0.075
				elif k % 8 == 5:
					r = 0.055 + 0.05 * absf(cos(a))
				hull.append(Vector2(cos(a) * r, sin(a) * r + 0.11))
			b.add(metal, AnvilHubs.prism(hull, 0.03), t)
			b.box(P.TIMBER, Vector3(0.11, 0.03, 0.07), t * P.at(0, 0.012, 0), 0.005)
		2:
			b.add(metal, KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0, 1), Vector3(0.06, 0.05, 0), Vector3(0.05, 0.12, 0), Vector3(0.02, 0.15, 0), Vector3(0.02, 0.18, 1), Vector3(0, 0.18, 0)]), 14), t)
		_:
			P.pot(b, t, k, metal, 0.5)


## Scrap pipes on a frame; every E plays the next one. A pipe more at every return.
static func _chimes(s: Scene, o: Dictionary) -> void:
	var n: int = mini(3 + _n(o, "visits"), 9)
	var b := Scene.builder(40)
	for x: float in [-1.35, 1.35]:
		P.post(b, Vector3(x, 0, 0), 2.2, P.OLD_PLANK, 0.06)
	b.rod(P.TIMBER, Vector3(-1.6, 2.22, 0), Vector3(1.6, 2.22, 0), 0.065, 8)
	b.rod(P.TIMBER, Vector3(-1.35, 1.6, 0), Vector3(-0.85, 2.18, 0), 0.03, 6)
	b.rod(P.TIMBER, Vector3(1.35, 1.6, 0), Vector3(0.85, 2.18, 0), 0.03, 6)
	s.mesh(b)
	var pipes: Array[Dictionary] = []
	for k: int in n:
		var long: float = 1.35 - k * 0.1
		var hang: Node3D = s.pivot(Vector3(-1.08 + k * 0.27, 2.15, 0))
		var c := Scene.builder(41 + k)
		c.rod("rubber", Vector3.ZERO, Vector3(0, -0.2, 0), 0.008, 4)
		c.add(["paint:#8d9296", "paint:#b98a3c", "paint:#a0603a", "paint:#5f7f86"][k % 4], KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0, 1), Vector3(0.045, long, 1), Vector3(0.036, long, 1), Vector3(0.036, 0, 1), Vector3(0.045, 0, 1)]), 12), P.at(0, -0.2 - long, 0))
		c.box(P.DARK, Vector3(0.1, 0.02, 0.02), P.at(0, -0.24, 0), 0.004)
		s.mesh(c, hang)
		pipes.append(s.sway(hang, 0.018, 0.4 + 0.03 * k, Vector3.RIGHT, k * 0.9))
	s.mem["next"] = 0
	s.mem["breeze"] = 7.0
	var strike: Callable = func(k: int, db: float) -> void:
		pipes[k]["kick"] = 0.2 if db > -8.0 else 0.05
		s.sound("chime", "chime" if not Audio.has_sound("ding") else "ding", 0.55 * pow(2.0, [0, 2, 4, 7, 9, 12, 14, 16, 19][k] / 12.0), db)
	s.on_step = func(delta: float) -> void:
		s.mem["breeze"] = float(s.mem["breeze"]) - delta
		if float(s.mem["breeze"]) <= 0.0:
			s.mem["breeze"] = randf_range(9.0, 18.0)
			strike.call(randi() % n, -16.0)
	s.robot(0, Vector3(1.9, 0, 0.75), -35)
	_touch(s, Vector3(0, 0, 0.55), func() -> void:
		var k: int = s.mem["next"]
		strike.call(k, -4.0)
		s.mem["next"] = (k + 1) % n
		if k + 1 == n:
			Scene.wave(s.robots[0])
		s.busy = 0.35)


## A robot paints the tall stack from life. The picture is a little further every time.
static func _easel(s: Scene, o: Dictionary) -> void:
	var done: int = mini(_n(o, "visits"), 8)
	var b := Scene.builder(50)
	for x: float in [-0.42, 0.42]:
		b.rod(P.TIMBER, Vector3(x * 1.3, -0.08, 0.12), Vector3(x * 0.4, 1.95, -0.14), 0.03, 6)
	b.rod(P.TIMBER, Vector3(0, -0.08, -0.75), Vector3(0, 1.85, -0.16), 0.03, 6)
	b.box(P.TIMBER, Vector3(1.1, 0.05, 0.14), P.at(0, 0.62, 0.06), 0.01)
	var lean := KitMesh.xf(Vector3(0, 1.22, 0.02), Vector3(-7, 0, 0))
	b.box(P.CREAM, Vector3(1.0, 1.15, 0.045), lean, 0.008)
	# Sky, ground, then the stack course by course, its bands, smoke, and at last a small robot below.
	if done >= 2:
		b.box("paint:#d9b48c", Vector3(0.9, 0.78, 0.008), lean * P.at(0, 0.13, 0.024), 0.002)
	b.box("paint:#8a4a30", Vector3(0.9, 0.24, 0.01), lean * P.at(0, -0.4, 0.025), 0.002)
	for k: int in mini(done, 6):
		b.box("paint:#5b4c44" if k % 2 else "paint:#6b5a50", Vector3(0.2 - k * 0.018, 0.122, 0.012), lean * P.at(0.05, -0.24 + k * 0.12, 0.028), 0.002)
	if done >= 6:
		b.box("paint:#c4461c", Vector3(0.13, 0.03, 0.014), lean * P.at(0.05, 0.3, 0.03), 0.002)
	if done >= 7:
		for k: int in 4:
			b.add("paint:#e9e2d5", KitMesh.pebble(k), lean * Transform3D(Basis.from_scale(Vector3(0.07 + k * 0.01, 0.045, 0.006)), Vector3(0.09 + k * 0.075, 0.45 + k * 0.012, 0.03)))
	if done >= 8:
		b.box("paint:#e9b23c", Vector3(0.07, 0.06, 0.012), lean * P.at(-0.26, -0.32, 0.031), 0.004)
		b.box("paint:#3f6f8f", Vector3(0.05, 0.02, 0.014), lean * P.at(-0.26, -0.31, 0.032), 0.002)
	P.drum_table(b, P.at(1.0, 0, 0.35), 0.3, 0.5)
	for k: int in 5:
		b.cyl(P.DARK, 0.05, 0.09, P.at(1.0 + cos(k * 1.26) * 0.18, 0.5, 0.35 + sin(k * 1.26) * 0.18), 0.008, 10)
		b.cyl(["paint:#8a4a30", "paint:#d9b48c", "paint:#5b4c44", "paint:#c4461c", "paint:#e9e2d5"][k], 0.042, 0.012, P.at(1.0 + cos(k * 1.26) * 0.18, 0.585, 0.35 + sin(k * 1.26) * 0.18), 0.002, 10)
	s.mesh(b)
	var brush: Node3D = s.pivot(Vector3(-0.32, 1.0, 0.42))
	var c := Scene.builder(51)
	c.rod(P.PLANK, Vector3(-0.25, -0.2, 0.3), Vector3(0, 0, 0), 0.013, 5)
	c.cyl("paint:#5b4c44", 0.022, 0.08, KitMesh.look_y(Vector3.ZERO, Vector3(0.25, 0.2, -0.3)), 0.006, 8)
	s.mesh(c, brush)
	s.mem["paint"] = 0.0
	var artist: RobotVisual = s.robot(0, Vector3(-0.85, 0, 0.75), 152)
	Scene.watch(artist, s.pivot(Vector3(0, 1.2, 0)))
	s.on_step = func(delta: float) -> void:
		s.mem["paint"] = float(s.mem["paint"]) + delta
		var u: float = float(s.mem["paint"])
		var dab: float = 1.0 if fmod(u, 9.0) < 5.5 else 0.0
		brush.position = brush.position.lerp(Vector3(-0.1 + 0.12 * sin(u * 1.7), 1.15 + 0.16 * sin(u * 0.6) + 0.04 * sin(u * 5.0), 0.12) if dab > 0.0 else Vector3(-0.42, 0.95, 0.5), minf(1.0, delta * 3.0))
	_touch(s, Vector3(0.35, 0, 1.1), func() -> void:
		s.mem["paint"] = 5.6
		Scene.wave(artist)
		s.sound("brush", "servo", 1.4, -10.0)
		s.busy = 2.5)


## A steel ball rolls down a small switchback and is lifted up again; at every return one leg longer.
static func _marbles(s: Scene, o: Dictionary) -> void:
	var legs: int = clampi(2 + _n(o, "visits"), 3, 7)
	var drop: float = 0.3
	var high: float = 0.35 + legs * drop
	var b := Scene.builder(52)
	for x: float in [-1.15, 1.15]:
		P.post(b, Vector3(x, 0, -0.12), high + 0.25, P.TIMBER, 0.05)
	b.box(P.TIMBER, Vector3(2.5, 0.09, 0.09), P.at(0, high + 0.24, -0.12), 0.015)
	var path := PackedVector3Array()
	for k: int in legs:
		var way: float = 1.0 if k % 2 == 0 else -1.0
		var a := Vector3(-0.98 * way, high - k * drop, 0)
		var c := Vector3(0.98 * way, high - k * drop - drop * 0.62, 0)
		for z: float in [-0.045, 0.045]:
			b.rod("steel", a + Vector3(0, -0.035, z), c + Vector3(0, -0.035, z), 0.012, 5)
		for x: float in [-0.7, 0.0, 0.7]:
			var p: Vector3 = a.lerp(c, 0.5 + x * 0.5)
			b.box(P.PLANK, Vector3(0.05, 0.02, 0.16), KitMesh.xf(p + Vector3(0, -0.055, -0.03)), 0.004)
		b.box(["paint:#d0661e", "paint:#3f6f8f", "paint:#d9a441"][k % 3], Vector3(0.04, 0.24, 0.2), KitMesh.xf(c + Vector3(0.12 * way, 0.0, 0)), 0.01)
		path.append_array([a, c, c + Vector3(0.05 * way, -0.05, 0)])
	var foot: Vector3 = path[-1]
	var side: float = signf(foot.x) * 1.45
	b.box(P.DARK, Vector3(0.18, high + 0.3, 0.2), P.at(side, (high + 0.3) * 0.5 - 0.05, 0), 0.02)
	b.cyl(P.YELLOW, 0.13, 0.05, KitMesh.xf(Vector3(side, high + 0.22, 0.1), Vector3(90, 0, 0)), 0.01, 16)
	path.append_array([Vector3(side, 0.32, 0.14), Vector3(side, high + 0.2, 0.14), Vector3(side * 0.5, high + 0.3, 0.1), Vector3(-0.98, high + 0.06, 0)])
	s.mesh(b)
	var balls: Array[Dictionary] = []
	var add: Callable = func(offset: float) -> void:
		var ball: Node3D = s.pivot(Vector3.ZERO)
		var c := Scene.builder(53)
		c.add(["steel", "paint:#b98a3c", "paint:#b5452f", "paint:#3f6f8f"][balls.size() % 4], ProcSphere.ball(0.05))
		s.mesh(c, ball)
		balls.append(s.run(ball, path, 0.8, offset))
	add.call(0.0)
	var click: Array = [0.0]
	s.on_step = func(delta: float) -> void:
		click[0] = float(click[0]) - delta
		for ball: Dictionary in balls:
			var on: float = float(ball["at"]) / float(ball["long"])
			var leg: int = int(on * float(ball["long"]) / 2.05)
			ball["speed"] = 0.62 if leg >= legs else 0.55 + 0.5 * fmod(float(ball["at"]), 2.05) / 2.05
			if leg != int(ball.get("leg", leg)) and leg <= legs and float(click[0]) <= 0.0:
				click[0] = 0.12
				s.sound("marble", "tick", 1.0 + 0.09 * leg, -12.0)
			ball["leg"] = leg
	Scene.watch(s.robot(0, Vector3(-1.95, 0, 0.75), 115), balls[0]["node"])
	s.solid(Vector3(2.6, 1.0, 0.35), Vector3.ZERO)
	_touch(s, Vector3(0.2, 0, 0.8), func() -> void:
		if balls.size() < 5:
			add.call(0.0)
		else:
			for ball: Dictionary in balls:
				ball["at"] = fposmod(float(ball["at"]) + 0.5, float(ball["long"]))
		s.sound("marble", "tick", 0.8, -5.0)
		Scene.wave(s.robots[0])
		s.busy = 1.4)


class ProcSphere:
	## A smooth ball for the builder.
	static func ball(r: float) -> Array:
		var line := PackedVector3Array()
		for q: int in 9:
			var a: float = -PI * 0.5 + PI * q / 8.0
			line.append(Vector3(cos(a) * r, sin(a) * r, 0))
		return KitMesh.lathe(line, 14)


## Tins under a leaking pipe: the drops play. A robot waits under an umbrella for the real thing.
static func _drips(s: Scene, o: Dictionary) -> void:
	var n: int = clampi(2 + _n(o, "visits"), 3, 8)
	var b := Scene.builder(60)
	P.table(b, P.at(0, 0, 0), Vector2(2.5, 0.5), 0.5)
	for x: float in [-1.4, 1.4]:
		P.post(b, Vector3(x, 0, -0.1), 1.95, P.IRON, 0.05)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-1.75, 1.95, 0), Vector3(1.75, 1.95, 0)]), 0.075, "paint:#4a7f93")
	b.cyl("paint:#4a7f93", 0.3, 0.55, P.at(-1.7, 1.95, 0), 0.04, 16)
	for k: int in n:
		var r: float = 0.07 + 0.012 * ((k * 3) % 4)
		var h: float = 0.32 - k * 0.028
		var x: float = -1.02 + k * 0.29
		b.add(["steel", "paint:#b98a3c", "paint:#b5452f", "paint:#8d9296", "paint:#5f7d4a"][k % 5], KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r, h, 1), Vector3(r - 0.01, h, 1), Vector3(r - 0.01, 0.03, 1), Vector3(0, 0.03, 0)]), 14), P.at(x, 0.5, 0))
		b.cyl("paint:#7fa6ae", r - 0.012, 0.01, P.at(x, 0.5 + h * 0.7, 0), 0.002, 12)
		b.cyl(P.DARK, 0.02, 0.05, P.at(x, 1.83, 0), 0.005, 8)
	# The umbrella: an old one, mended.
	P.post(b, Vector3(1.75, 0, 1.0), 1.75, P.TIMBER, 0.03)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var c: float = TAU * (k + 1) / 8.0
		var tip := Vector3(1.75, 1.95, 1.0)
		var pa: Vector3 = tip + Vector3(cos(a) * 0.95, -0.36, sin(a) * 0.95)
		var pc: Vector3 = tip + Vector3(cos(c) * 0.95, -0.36, sin(c) * 0.95)
		b.add(["paint:#3f6f8f", "paint:#c9bfa6"][k % 2] if k != 5 else "paint:#a8553d", _tri(tip, pa, pc))
		b.rod(P.DARK, tip + Vector3(0, -0.02, 0), pa + Vector3(0, -0.02, 0), 0.01, 4)
	s.mesh(b)
	var drops: Array[Node3D] = []
	for k: int in n:
		var drop: Node3D = s.pivot(Vector3(-1.02 + k * 0.29, 1.82, 0))
		var c := Scene.builder(61)
		c.add("paint:#bfe0e6", ProcSphere.ball(0.022))
		s.mesh(c, drop, Vector3.ZERO, false)
		drop.visible = false
		drops.append(drop)
	s.mem["next"] = 1.0
	s.mem["tune"] = []
	var fall: Array = []
	s.on_step = func(delta: float) -> void:
		s.mem["next"] = float(s.mem["next"]) - delta
		if float(s.mem["next"]) <= 0.0:
			var tune: Array = s.mem["tune"]
			var k: int = int(tune.pop_front()) % n if not tune.is_empty() else randi() % n
			s.mem["next"] = 0.3 if not tune.is_empty() else randf_range(0.8, 2.0)
			if not drops[k].visible:
				drops[k].visible = true
				drops[k].position.y = 1.82
				fall.append([k, 0.0])
		for f: Array in fall.duplicate():
			f[1] = float(f[1]) + 9.0 * delta
			var drop: Node3D = drops[f[0]]
			drop.position.y -= float(f[1]) * delta
			if drop.position.y < 0.5 + (0.32 - int(f[0]) * 0.028) * 0.7:
				drop.visible = false
				fall.erase(f)
				s.sound("drip", "tick", 0.8 * pow(2.0, [0, 2, 4, 7, 9, 12, 14, 16][f[0]] / 12.0), -11.0)
	s.robot(0, Vector3(1.75, 0, 1.0) + Vector3(-0.1, 0, 0.12), 10)
	s.solid(Vector3(2.5, 0.5, 0.5), Vector3.ZERO)
	_touch(s, Vector3(-0.2, 0, 0.75), func() -> void:
		s.mem["tune"] = [0, 1, 2, 3, 2, 1, 2, 4, 5, 6, 4, 2, 1, 0]
		s.mem["next"] = 0.25
		s.sound("pipe", "clunk", 1.5, -6.0)
		Scene.wave(s.robots[0])
		s.busy = 5.0)


static func _tri(a: Vector3, c: Vector3, d: Vector3) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var nrm: Vector3 = (c - a).cross(d - a).normalized()
	nrm = nrm if nrm.y > 0.0 else -nrm
	var idx := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for p: Vector3 in [a, c, d]:
			v.append(p + nrm * 0.006 * side)
			nn.append(nrm * side)
		KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], nrm * side)
	var cc := PackedColorArray()
	cc.resize(6)
	cc.fill(Color(0.0, 1.0, 0.5))
	var uv := PackedVector2Array()
	uv.resize(6)
	return [v, nn, cc, uv, idx]


## A potter's wheel that is always turning. The shelf fills by one pot between two visits.
static func _potter(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(64)
	P.table(b, P.at(0, 0, 0), Vector2(1.05, 0.85), 0.42)
	b.cyl(P.OLD_PLANK, 0.36, 0.07, P.at(0, 0.06, 0), 0.01, 20)
	b.rod("steel", Vector3(0, 0.1, 0), Vector3(0, 0.46, 0), 0.03, 8)
	b.add("paint:#8f4a2d", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.12, 0.09, 0.1)), Vector3(0.38, 0.47, 0.25)))
	b.cyl(P.DARK, 0.09, 0.12, P.at(-0.38, 0.42, 0.25), 0.01, 12)
	b.cyl("paint:#8a6a50", 0.08, 0.01, P.at(-0.38, 0.53, 0.25), 0.002, 12)
	P.shelf(b, P.at(1.75, 0, -0.55, -22), 1.5, 3)
	for k: int in mini(1 + _n(o, "visits"), 12):
		P.pot(b, P.at(1.75, 0, -0.55, -22) * P.at(-0.55 + (k % 4) * 0.36, 0.47 + 0.45 * (k / 4), 0), k, [P.Props.CLAY, "paint:#d8c9a8", P.Props.CLAY_DARK, "paint:#4f7f86"][(k * 3) % 4], 0.78)
	s.mesh(b)
	var wheel: Node3D = s.pivot(Vector3(0, 0.44, 0))
	var c := Scene.builder(65)
	c.cyl("steel", 0.27, 0.035, Transform3D.IDENTITY, 0.008, 24)
	s.mesh(c, wheel)
	var forms: Array[MeshInstance3D] = []
	for k: int in 4:
		var d := Scene.builder(66 + k)
		P.pot(d, P.at(0.008, 0.03, 0), k, "paint:#a0583a", 1.1)
		d.add("paint:#7d4028", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(0.03, 0.015, 0.015)), Vector3(0.17, 0.12, 0)))
		forms.append(s.mesh(d, wheel))
		forms[k].visible = false
	s.mem["form"] = _n(o, "visits") % 4
	forms[s.mem["form"]].visible = true
	var turn: Dictionary = s.spin(wheel, 5.0)
	s.on_step = func(delta: float) -> void: turn["speed"] = move_toward(float(turn["speed"]), 5.0, delta * 3.0)
	Scene.watch(s.robot(0, Vector3(-0.15, 0, -1.0), 0), wheel)
	s.solid(Vector3(1.05, 0.5, 0.85), Vector3.ZERO)
	s.solid(Vector3(1.5, 1.4, 0.4), Vector3(1.75, 0, -0.55), -22)
	_touch(s, Vector3(0, 0, 0.75), func() -> void:
		turn["speed"] = 16.0
		s.sound("wheel", "whoosh", 0.8, -10.0)
		var now: int = s.mem["form"]
		var next: int = (now + 1) % 4
		s.mem["form"] = next
		# The clay sinks to a lump and comes up again as another pot.
		var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(forms[now], "scale", Vector3(1.25, 0.2, 1.25), 0.8)
		tw.tween_callback(func() -> void:
			forms[now].visible = false
			forms[now].scale = Vector3.ONE
			forms[next].scale = Vector3(1.25, 0.2, 1.25)
			forms[next].visible = true)
		tw.tween_property(forms[next], "scale", Vector3.ONE, 1.3)
		tw.tween_callback(func() -> void: Scene.wave(s.robots[0]))
		s.busy = 3.5)


## A robot fishes in the bend's mud tub. What came out so far hangs on the rack.
static func _fishing(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(70)
	b.add("rusty", AnvilHubs.ring(1.2, 1.28, -0.3, 0.5, 28), Transform3D.IDENTITY)
	b.add(P.DARK, AnvilHubs.ring(1.17, 1.32, 0.47, 0.54, 28), Transform3D.IDENTITY)
	b.cyl("paint:#3a2a1e", 1.2, 0.08, P.at(0, 0.02, 0), 0.01, 28)
	b.cyl("water", 1.2, 0.03, P.at(0, 0.36, 0), 0.0, 28)
	for k: int in 7:
		b.rod(P.Props.LEAF[k % 3], Vector3(-0.85 + 0.09 * (k % 3), 0.2, -0.6 + 0.08 * k), Vector3(-0.95 + 0.12 * (k % 4), 1.0 + 0.09 * (k % 3), -0.65 + 0.09 * k), 0.013, 5)
	for x: float in [1.7, 3.3]:
		P.post(b, Vector3(x, 0, -0.9), 1.6)
	b.rod(P.TIMBER, Vector3(1.55, 1.55, -0.9), Vector3(3.45, 1.55, -0.9), 0.035, 6)
	for k: int in mini(1 + _n(o, "visits"), 7):
		var x: float = 1.88 + k * 0.21
		b.rod("rubber", Vector3(x, 1.55, -0.9), Vector3(x, 1.25 - 0.1 * (k % 2), -0.9), 0.007, 4)
		_catch(b, P.at(x, 1.25 - 0.1 * (k % 2), -0.9), k)
	s.mesh(b)
	var angler: RobotVisual = s.robot(0, Vector3(-1.85, 0, 0.45), 90)
	var rod: Node3D = s.pivot(Vector3(-1.4, 0.75, 0.6))
	rod.rotation_degrees.y = -90.0
	var c := Scene.builder(71)
	c.rod(P.PLANK, Vector3(0, -0.12, 0.25), Vector3(0.12, 0.85, -0.95), 0.018, 6)
	s.mesh(c, rod)
	var bend: Dictionary = s.sway(rod, 0.02, 0.3, Vector3.RIGHT)
	var line: Node3D = s.pivot(Vector3(0.12, 0.85, -0.95), rod)
	var d := Scene.builder(72)
	d.rod(P.CREAM, Vector3.ZERO, Vector3(0, -1.2, 0), 0.005, 4)
	s.mesh(d, line, Vector3.ZERO, false)
	var float_: Node3D = s.pivot(Vector3(0, -1.2, 0), line)
	var e := Scene.builder(73)
	e.add("paint:#b5452f", ProcSphere.ball(0.05))
	e.cyl(P.CREAM, 0.012, 0.12, P.at(0, 0.02, 0), 0.003, 6)
	s.mesh(e, float_)
	var got: Node3D = s.pivot(Vector3(0, -0.08, 0), float_)
	var next: int = 1 + _n(o, "visits") + int(o.get("used", 0))
	s.mem["next"] = next
	got.visible = false
	Scene.watch(angler, float_)
	s.solid(Vector3(2.0, 0.5, 2.0), Vector3.ZERO)
	_touch(s, Vector3(0.0, 0, 1.6), func() -> void:
		for old: Node in got.get_children():
			old.queue_free()
		var f := Scene.builder(74)
		_catch(f, Transform3D.IDENTITY, int(s.mem["next"]))
		s.mesh(f, got)
		s.mem["next"] = int(s.mem["next"]) + 1
		s.sound("splash", "whoosh", 1.4, -8.0)
		var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(line, "scale:y", 1.06, 0.25)
		tw.tween_callback(func() -> void: got.visible = true)
		tw.tween_property(line, "scale:y", 0.45, 0.9)
		tw.tween_callback(func() -> void:
			bend["kick"] = 0.08
			Scene.wave(angler))
		tw.tween_interval(2.6)
		tw.tween_property(line, "scale:y", 1.0, 0.9)
		tw.tween_callback(func() -> void:
			got.visible = false
			s.sound("splash", "whoosh", 1.7, -12.0))
		s.busy = 5.5)


## What the mud gives back: boot, spoon, kettle, cog, horseshoe, mug, key.
static func _catch(b: KitMesh.Builder, t: Transform3D, k: int) -> void:
	match k % 7:
		0:
			b.box("paint:#5a4030", Vector3(0.12, 0.26, 0.13), t * P.at(0, -0.14, 0), 0.03, 2)
			b.box("paint:#5a4030", Vector3(0.22, 0.1, 0.13), t * P.at(0.06, -0.29, 0), 0.03, 2)
			b.box(P.DARK, Vector3(0.23, 0.03, 0.135), t * P.at(0.06, -0.35, 0), 0.006)
		1:
			b.rod("steel", t.origin, t * Vector3(0, -0.24, 0), 0.012, 5)
			b.add("steel", ProcSphere.ball(0.05), t * Transform3D(Basis.from_scale(Vector3(1.0, 1.4, 0.4)), Vector3(0, -0.28, 0)))
		2:
			P.kettle(b, t * KitMesh.xf(Vector3(0, -0.33, 0)), "paint:#7a6a58")
		3:
			b.add("rusty", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 1), Vector3(0.12, 0, 1), Vector3(0.12, 0.04, 1), Vector3(0.05, 0.04, 1), Vector3(0.05, 0, 1)]), 16), t * KitMesh.xf(Vector3(0, -0.13, -0.02), Vector3(90, 0, 0)))
			for q: int in 8:
				b.box("rusty", Vector3(0.05, 0.05, 0.04), t * P.at(0, -0.13, 0) * Transform3D(Basis(Vector3.BACK, TAU * q / 8.0), Vector3.ZERO) * P.at(0.135, 0, 0), 0.006)
		4:
			var bow := PackedVector3Array()
			for q: int in 11:
				var a: float = -0.7 + (PI + 1.4) * q / 10.0
				bow.append(t * Vector3(cos(a) * 0.1, -0.12 + sin(a) * 0.12, 0))
			b.tube("rusty", bow, 0.018, 6)
		5:
			P.mug(b, t * KitMesh.xf(Vector3(0.07, -0.13, 0), Vector3(0, 0, 80)), 1, false)
		_:
			b.add("paint:#b98a3c", KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0, 1), Vector3(0.055, 0, 1), Vector3(0.055, 0.02, 1), Vector3(0.03, 0.02, 1), Vector3(0.03, 0, 1)]), 14), t * KitMesh.xf(Vector3(0, -0.05, -0.01), Vector3(90, 0, 0)))
			b.rod("paint:#b98a3c", t * Vector3(0, -0.1, 0), t * Vector3(0, -0.3, 0), 0.013, 5)
			b.box("paint:#b98a3c", Vector3(0.07, 0.05, 0.02), t * P.at(0.035, -0.27, 0), 0.004)


## Two chimney pots, two tins and a string between them. A robot listens at each end.
static func _phone(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(80)
	for x: float in [-2.1, 2.1]:
		b.box("brick", Vector3(0.62, 1.1, 0.62), P.at(x, 0.3, 0), 0.015)
		b.box(P.CREAM, Vector3(0.74, 0.09, 0.74), P.at(x, 0.88, 0), 0.02)
		b.add(P.Props.CLAY, KitMesh.lathe(PackedVector3Array([Vector3(0.19, 0, 1), Vector3(0.15, 0.34, 0), Vector3(0.19, 0.38, 1), Vector3(0.19, 0.44, 1), Vector3(0.13, 0.44, 1), Vector3(0.11, 0.1, 0), Vector3(0, 0.1, 0)]), 16), P.at(x, 0.92, 0))
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.075, 0, 1), Vector3(0.075, 0.16, 1), Vector3(0.068, 0.16, 1), Vector3(0.068, 0.02, 1), Vector3(0, 0.02, 0)]), 14), KitMesh.xf(Vector3(x * 0.84, 1.2, 0), Vector3(0, 0, -90.0 * signf(x))))
		b.box(P.ENAMEL[1 if x < 0 else 2], Vector3(0.1, 0.152, 0.152), P.at(x * 0.875, 1.2, 0), 0.05, 2)
	s.mesh(b)
	var cord: Node3D = s.pivot(Vector3(0, 1.2, 0))
	var c := Scene.builder(81)
	var line := PackedVector3Array()
	for q: int in 13:
		var f: float = q / 12.0
		line.append(Vector3(lerpf(-1.76, 1.76, f), -0.28 * f * (1.0 - f), 0))
	c.tube(P.CREAM, line, 0.011, 4)
	var bows: int = mini(_n(o, "visits"), 9)
	for k: int in bows:
		var f: float = (k + 1.0) / (bows + 1.0)
		var p := Vector3(lerpf(-1.76, 1.76, f), -0.28 * f * (1.0 - f), 0)
		for side: float in [-1.0, 1.0]:
			c.add(P.CLOTH[k % 5], AnvilHubs.prism(PackedVector2Array([Vector2(0, 0), Vector2(0.11, 0.055), Vector2(0.11, -0.055)]), 0.02), KitMesh.xf(p, Vector3(0, 0 if side > 0 else 180, 0)))
	s.mesh(c, cord)
	var hum: Dictionary = s.sway(cord, 0.012, 0.5, Vector3.RIGHT)
	s.robot(0, Vector3(-1.75, 0, 0.75), 40)
	s.robot(1, Vector3(1.75, 0, 0.75), -40)
	for x: float in [-2.1, 2.1]:
		s.solid(Vector3(0.65, 1.0, 0.65), Vector3(x, 0, 0))
	_touch(s, Vector3(-0.9, 0, 0.6), func() -> void:
		s.sound("tin", "tick", 0.5, -4.0)
		hum["kick"] = 0.16
		var far: RobotVisual = s.robots[1]
		var near: RobotVisual = s.robots[0]
		var tw: Tween = s.create_tween()
		tw.tween_interval(0.9)
		tw.tween_callback(func() -> void:
			Scene.wave(far)
			s.sound("tin_far", "servo", 1.6, -8.0))
		tw.tween_interval(1.5)
		tw.tween_callback(func() -> void:
			hum["kick"] = 0.16
			Scene.wave(near)
			s.sound("tin", "tick", 0.62, -6.0))
		s.busy = 4.0)


## Kites of thin steel strip and cloth on long lines. Their tails get a bow more at every return.
static func _kites(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(84)
	b.box(P.TIMBER, Vector3(1.7, 0.12, 0.5), P.at(0, 0.06, -0.3), 0.02)
	for x: float in [-0.7, 0.0, 0.7]:
		for side: float in [-0.14, 0.14]:
			b.box(P.PLANK, Vector3(0.05, 0.62, 0.12), P.at(x + side, 0.4, -0.3), 0.01)
		b.cyl(P.TIMBER, 0.17, 0.2, KitMesh.xf(Vector3(x + 0.1, 0.62, -0.3), Vector3(0, 0, 90)), 0.02, 16)
		b.cyl(P.CREAM, 0.12, 0.22, KitMesh.xf(Vector3(x + 0.11, 0.62, -0.3), Vector3(0, 0, 90)), 0.02, 14)
	s.mesh(b)
	var highs: Array = [6.2, 8.0, 5.4]
	var kites: Array[Dictionary] = []
	for k: int in 3:
		var foot := Vector3(-0.7 + k * 0.7, 0.74, -0.3)
		var hub: Node3D = s.pivot(foot)
		hub.rotation = Vector3(-0.55 - 0.1 * k, 0, 0.32 * (1 - k))
		var sway: Dictionary = s.sway(hub, 0.06, 0.09 + 0.02 * k, Vector3.BACK, k * 2.0)
		var line: Node3D = s.pivot(Vector3.ZERO, hub)
		var c := Scene.builder(85)
		c.rod(P.CREAM, Vector3.ZERO, Vector3(0, 1, 0), 0.011, 4)
		s.mesh(c, line, Vector3.ZERO, false)
		var kite: Node3D = s.pivot(Vector3(0, float(highs[k]), 0), hub)
		var d := Scene.builder(86 + k)
		var cloth: Array = [["paint:#b5452f", P.CREAM], ["paint:#3f6f8f", "paint:#d9a441"], ["paint:#6f8265", "paint:#c9ced2"]][k]
		for q: int in 4:
			var corner: Array = [Vector3(0, 0.6, 0), Vector3(0.42, 0.12, 0.05), Vector3(0, -0.62, 0), Vector3(-0.42, 0.12, 0.05)]
			d.add(str(cloth[q % 2]), _tri(Vector3(0, 0.12, 0.1), corner[q], corner[(q + 1) % 4]))
		d.rod(P.PLANK, Vector3(0, 0.6, 0), Vector3(0, -0.62, 0), 0.012, 4)
		d.rod(P.PLANK, Vector3(-0.42, 0.12, 0.05), Vector3(0.42, 0.12, 0.05), 0.012, 4)
		s.mesh(d, kite)
		var tail: Node3D = s.pivot(Vector3(0, -0.6, 0), kite)
		var e := Scene.builder(90 + k)
		var at := PackedVector3Array()
		for q: int in 11:
			at.append(Vector3(0.12 * sin(q * 0.9), -0.2 * q, 0.03 * q))
		e.tube(P.CREAM, at, 0.008, 4)
		for q: int in mini(1 + _n(o, "visits"), 9):
			for side: float in [-1.0, 1.0]:
				e.add(str(cloth[q % 2]), AnvilHubs.prism(PackedVector2Array([Vector2(0, 0), Vector2(0.14, 0.06), Vector2(0.14, -0.06)]), 0.012), Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), at[q + 1]))
		s.mesh(e, tail)
		s.sway(tail, 0.3, 0.42 + 0.06 * k, Vector3.BACK, k)
		kites.append({"line": line, "kite": kite, "high": float(highs[k]), "to": float(highs[k]), "sway": sway})
	s.mem["next"] = 0
	s.on_step = func(delta: float) -> void:
		for k: Dictionary in kites:
			k["high"] = lerpf(float(k["high"]), float(k["to"]), minf(1.0, delta * 0.8))
			(k["line"] as Node3D).scale.y = float(k["high"])
			(k["kite"] as Node3D).position.y = float(k["high"])
	Scene.watch(s.robot(0, Vector3(1.5, 0, 0.3), -20), kites[1]["kite"])
	s.solid(Vector3(1.7, 0.75, 0.5), Vector3(0, 0, -0.3))
	_touch(s, Vector3(0, 0, 0.4), func() -> void:
		var one: Dictionary = kites[s.mem["next"]]
		s.mem["next"] = (int(s.mem["next"]) + 1) % 3
		one["to"] = float(one["to"]) + 2.5 if float(one["to"]) < 11.0 else float(one["to"]) - 5.0
		(one["sway"] as Dictionary)["kick"] = 0.12
		s.sound("reel", "servo", 1.2, -8.0)
		Scene.wave(s.robots[0])
		s.busy = 1.5)


## A slab of black glass, polished a bit further every time, and the robot that likes what it sees.
static func _mirror(s: Scene, o: Dictionary) -> void:
	var k_done: float = clampf(0.2 + 0.13 * _n(o, "visits"), 0.3, 1.0)
	var wide: float = 1.5
	var tall: float = 1.7
	var b := Scene.builder(94)
	for x: float in [-1.0, 1.0]:
		b.box(P.TIMBER, Vector3(0.12, tall + 0.35, 0.14), P.at(x * (wide * 0.5 + 0.06), tall * 0.5 + 0.12, 0), 0.02)
		b.rod(P.TIMBER, Vector3(x * wide * 0.5, -0.05, -0.8), Vector3(x * wide * 0.5, tall * 0.8, -0.08), 0.04, 6)
	b.box(P.TIMBER, Vector3(wide + 0.3, 0.12, 0.14), P.at(0, tall + 0.26, 0), 0.02)
	b.box(P.TIMBER, Vector3(wide + 0.3, 0.12, 0.18), P.at(0, 0.16, 0), 0.02)
	if k_done < 1.0:  # still under its crust
		var from: float = -wide * 0.5 + wide * k_done
		b.box("paint:#3a3230", Vector3(wide * (1.0 - k_done), tall, 0.05), P.at(from + wide * (1.0 - k_done) * 0.5, tall * 0.5 + 0.2, 0.01), 0.015)
		for q: int in 9:
			b.add("paint:#4a3f3b", KitMesh.pebble(q % 4), Transform3D(Basis(Vector3.BACK, q * 1.1).scaled(Vector3(0.12, 0.16, 0.04)), Vector3(from + 0.03 + 0.02 * sin(q * 3.0), 0.3 + q * 0.18, 0.03)))
	b.cyl(P.DARK, 0.15, 0.2, P.at(1.15, 0, 0.45), 0.02, 14)
	b.cyl("paint:#7fa6ae", 0.135, 0.01, P.at(1.15, 0.17, 0.45), 0.002, 14)
	b.box("paint:#c9bfa6", Vector3(0.24, 0.03, 0.18), P.at(1.17, 0.21, 0.42, 20), 0.012)
	s.mesh(b)
	var g := MeshInstance3D.new()
	var pane := BoxMesh.new()
	pane.size = Vector3(wide * k_done, tall, 0.03)
	g.mesh = pane
	g.material_override = AnvilHubs.mat("blackglass")
	g.position = Vector3(-wide * 0.5 + wide * k_done * 0.5, tall * 0.5 + 0.2, 0)
	g.visibility_range_end = Scene.SEE_M
	s.add_child(g)
	# Its eyes in the glass, a little dim, moving as it moves.
	var eyes: Node3D = s.pivot(Vector3(-0.42, 0.86, 0.022))
	var e := Scene.builder(95)
	for x: float in [-0.055, 0.055]:
		e.cyl("trim:#8a5a1c", 0.028, 0.004, KitMesh.xf(Vector3(x, 0, 0), Vector3(90, 0, 0)), 0.001, 12)
	s.mesh(e, eyes, Vector3.ZERO, false)
	var v: RobotVisual = s.robot(0, Vector3(-0.42, 0, 1.3), 180)
	Scene.watch(v, s.pivot(Vector3(-0.42, 0.95, 0)))
	var stand: Node3D = v.get_parent()
	s.on_step = func(_delta: float) -> void:
		stand.position.x = -0.42 + 0.07 * sin(s.t * 0.7)
		stand.rotation.y = 0.16 * sin(s.t * 0.45)
		eyes.position.x = stand.position.x + 0.05 * sin(s.t * 0.45)
		eyes.scale.y = 0.15 if fmod(s.t, 4.3) < 0.13 else 1.0
	s.solid(Vector3(wide + 0.2, 1.9, 0.25), Vector3.ZERO)
	_touch(s, Vector3(0.55, 0, 0.95), func() -> void:
		s.sound("polish", "sweep", 1.4, -8.0)
		Scene.wave(v)
		s.busy = 2.5)


## A railway for a table top, run by a robot stoker. The train has a wagon more at every return.
static func _train(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(100)
	var h: float = 0.62
	P.table(b, P.at(0, 0, 0), Vector2(3.3, 1.75), h)
	b.box("paint:#5f7044", Vector3(3.14, 0.02, 1.6), P.at(0, h + 0.004, 0), 0.004)
	P.rails(b, 1.5, 0.6, 0.11, h + 0.014, false)
	# A hill with a tunnel through it at the back, a shed, three trees.
	for x: float in [-0.42, 0.42]:
		b.box("brick", Vector3(0.05, 0.26, 0.28), P.at(x, h + 0.13, -0.6), 0.01)
		b.box("paint:#141110", Vector3(0.056, 0.2, 0.17), P.at(x, h + 0.11, -0.6), 0.005)
	for k: int in 7:
		b.add(["paint:#6b7a48", "paint:#5f7044", "paint:#7a6a4a"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.5).scaled(Vector3(0.2, 0.18 + 0.03 * (k % 3), 0.2)), Vector3(-0.3 + 0.1 * k, h + 0.2 + 0.04 * (k % 2), -0.6 + 0.05 * sin(k * 2.0))))
	b.box("paint:#8c4632", Vector3(0.34, 0.2, 0.24), P.at(0.35, h + 0.1, 0.05), 0.01)
	b.add("paint:#4a4744", AnvilHubs.prism(PackedVector2Array([Vector2(-0.16, 0), Vector2(0.16, 0), Vector2(0, 0.13)]), 0.4), P.at(0.35, h + 0.2, 0.05, 90))
	b.box("trim:#ffb45a", Vector3(0.08, 0.08, 0.01), P.at(0.35, h + 0.11, 0.172), 0.002)
	for k: int in 3:
		var p := Vector3(-0.65 + k * 0.3, h, 0.12 * (k % 2) - 0.05)
		b.rod("paint:#6b4a33", p, p + Vector3(0, 0.12, 0), 0.012, 5)
		b.add(P.Props.LEAF[k], KitMesh.pebble(k), Transform3D(Basis.from_scale(Vector3(0.09, 0.12, 0.09)), p + Vector3(0, 0.2, 0)))
	s.mesh(b)
	var path: PackedVector3Array = P.oval(1.5, 0.6, h + 0.032)
	var cars: Array[Dictionary] = []
	var n: int = 1 + mini(_n(o, "visits"), 7)
	for k: int in n:
		var car: Node3D = s.pivot(Vector3.ZERO)
		var c := Scene.builder(101 + k)
		if k == 0:
			_engine(c)
		else:
			P.tub(c, 0.11, P.ENAMEL[k % 5])
			P.cargo(c, P.at(0, 0.125, 0), ["coal", "ore", "flowers", "bricks"][k % 4], Vector2(0.12, 0.16), 6)
		s.mesh(c, car)
		cars.append(s.run(car, path, 0.42, 4.0 - k * 0.235))
	var puff: CPUParticles3D = s.steam(Vector3(0, 0.2, -0.09), 0.13, cars[0]["node"], 7)
	puff.local_coords = false
	s.mem["fast"] = 0.0
	s.on_step = func(delta: float) -> void:
		s.mem["fast"] = move_toward(float(s.mem["fast"]), 0.0, delta * 0.2)
		for car: Dictionary in cars:
			car["speed"] = 0.42 + 0.5 * float(s.mem["fast"])
	Scene.watch(s.robot(0, Vector3(0.2, 0, -1.55), 0), cars[0]["node"])
	s.solid(Vector3(3.3, 0.65, 1.75), Vector3.ZERO)
	_touch(s, Vector3(0, 0, 1.25), func() -> void:
		s.sound("toot", "steam", 1.9, -4.0)
		s.mem["fast"] = 1.0
		Scene.wave(s.robots[0])
		s.busy = 2.0)


static func _engine(b: KitMesh.Builder) -> void:
	b.box(P.DARK, Vector3(0.1, 0.02, 0.24), P.at(0, 0.055, 0), 0.004)
	b.cyl("paint:#2f5d4e", 0.043, 0.14, KitMesh.xf(Vector3(0, 0.11, 0.02), Vector3(-90, 0, 0)), 0.006, 14)
	b.cyl("paint:#b98a3c", 0.045, 0.012, KitMesh.xf(Vector3(0, 0.11, -0.06), Vector3(-90, 0, 0)), 0.002, 14)
	b.box("paint:#2f5d4e", Vector3(0.11, 0.12, 0.09), P.at(0, 0.125, 0.075), 0.006)
	b.box("trim:#ffb45a", Vector3(0.114, 0.035, 0.04), P.at(0, 0.15, 0.07), 0.002)
	b.box(P.DARK, Vector3(0.13, 0.014, 0.115), P.at(0, 0.19, 0.075), 0.004)
	b.cyl(P.DARK, 0.016, 0.07, P.at(0, 0.14, -0.09), 0.004, 10)
	b.cyl("paint:#b98a3c", 0.021, 0.014, P.at(0, 0.2, -0.09), 0.003, 10)
	for x: float in [-0.055, 0.055]:
		for z: float in [-0.07, 0.0, 0.07]:
			b.cyl("paint:#b5302a", 0.034, 0.012, KitMesh.xf(Vector3(x + 0.006, 0.035, z), Vector3(0, 0, 90)), 0.003, 14)


## The orchard's press: apples in, juice out, a row of jars that gets longer.
static func _press(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(110)
	b.box(P.TIMBER, Vector3(1.0, 0.14, 0.75), P.at(0, 0.42, 0), 0.02)
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.28, 0.28]:
			b.box(P.TIMBER, Vector3(0.09, 0.46, 0.09), P.at(x, 0.16, z), 0.01)
		b.box(P.TIMBER, Vector3(0.1, 1.35, 0.12), P.at(x, 1.1, 0), 0.015)
	b.box(P.TIMBER, Vector3(1.0, 0.17, 0.2), P.at(0, 1.72, 0), 0.02)
	for k: int in 14:
		var a: float = TAU * k / 14.0
		b.box(P.PLANK, Vector3(0.055, 0.44, 0.018), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.28, 0.74, sin(a) * 0.28)), 0.004)
	for y: float in [0.58, 0.9]:
		b.add(P.IRON, AnvilHubs.ring(0.285, 0.305, y, y + 0.04, 20), Transform3D.IDENTITY)
	P.cargo(b, P.at(0, 0.8, 0), "apples", Vector2(0.4, 0.4), 16)
	b.box(P.IRON, Vector3(0.1, 0.03, 0.26), KitMesh.xf(Vector3(0, 0.47, 0.45), Vector3(12, 0, 0)), 0.006)
	P.veg_crate(b, P.at(-0.8, 0, 0.95, 15), 2)
	P.cargo(b, P.at(-0.8, 0.15, 0.95, 105), "apples", Vector2(0.4, 0.55), 18)
	P.shelf(b, P.at(1.6, 0, -0.4, -20), 1.35, 2, 0.5)
	for k: int in mini(2 * _n(o, "visits") + 1, 12):
		_jar(b, P.at(1.6, 0, -0.4, -20) * P.at(-0.52 + (k % 6) * 0.21, 0.52 + 0.5 * (k / 6), 0.03), 1.0)
	b.box(P.OLD_PLANK, Vector3(0.3, 0.2, 0.3), P.at(0, 0.1, 0.62), 0.01)
	s.mesh(b)
	var screw: Node3D = s.pivot(Vector3(0, 1.35, 0))
	var c := Scene.builder(111)
	c.rod("steel", Vector3(0, -0.35, 0), Vector3(0, 0.7, 0), 0.04, 10)
	c.rod(P.TIMBER, Vector3(-0.5, 0.62, 0), Vector3(0.5, 0.62, 0), 0.03, 7)
	c.cyl(P.TIMBER, 0.25, 0.08, P.at(0, -0.4, 0), 0.01, 18)
	s.mesh(c, screw)
	var jar := Scene.builder(112)
	_jar(jar, P.at(0, 0.2, 0.62), 0.0)
	s.mesh(jar)
	var juice: Node3D = s.pivot(Vector3(0, 0.215, 0.62))
	var j := Scene.builder(113)
	j.cyl("paint:#c98a2a", 0.057, 0.15, Transform3D.IDENTITY, 0.006, 12)
	s.mesh(j, juice)
	juice.scale.y = 0.15
	var drop: Node3D = s.pivot(Vector3(0, 0.42, 0.6))
	var d := Scene.builder(114)
	d.add("paint:#c98a2a", ProcSphere.ball(0.018))
	s.mesh(d, drop, Vector3.ZERO, false)
	s.on_step = func(_delta: float) -> void:
		var u: float = fmod(s.t, 1.3)
		drop.visible = u < 0.2
		drop.position.y = 0.43 - 4.9 * u * u
	s.robot(0, Vector3(-1.35, 0, -0.35), 40)
	s.solid(Vector3(1.0, 1.4, 0.8), Vector3.ZERO)
	s.solid(Vector3(1.4, 1.1, 0.4), Vector3(1.6, 0, -0.4), -20)
	_touch(s, Vector3(0.1, 0, 0.95), func() -> void:
		s.sound("press", "groan", 1.5, -8.0)
		var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(screw, "rotation:y", screw.rotation.y - TAU, 1.8)
		tw.parallel().tween_property(screw, "position:y", 1.27, 1.8)
		tw.parallel().tween_property(juice, "scale:y", 1.0, 1.8)
		tw.tween_callback(func() -> void: Scene.wave(s.robots[0]))
		tw.tween_interval(1.6)
		tw.tween_property(screw, "position:y", 1.35, 0.8)
		tw.parallel().tween_property(juice, "scale:y", 0.15, 0.8)
		s.busy = 4.6)


static func _jar(b: KitMesh.Builder, t: Transform3D, full: float) -> void:
	# Painted, not see-through: a row of glass is dark and dear. An open one is a cup with a rim.
	if full > 0.0:
		b.add("paint:#c98a2a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.064, 0, 1), Vector3(0.066, 0.15, 0), Vector3(0.045, 0.18, 1)]), 12), t)
		b.cyl(P.CREAM, 0.05, 0.035, t * P.at(0, 0.178, 0), 0.006, 12)
	else:
		for y: float in [0.0, 0.17]:
			b.add("paint:#cfd8d4", AnvilHubs.ring(0.058, 0.066, y, y + 0.014, 14), t)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.4
			b.rod("paint:#cfd8d4", t * Vector3(cos(a) * 0.062, 0, sin(a) * 0.062), t * Vector3(cos(a) * 0.062, 0.18, sin(a) * 0.062), 0.004, 4)


## A game of chess that two robots have been at for years: one move further at every visit.
static func _chess(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(120)
	P.drum_table(b, P.at(0, -0.02, 0), 0.62, 0.56)
	b.box(P.OLD_PLANK, Vector3(0.94, 0.04, 0.94), P.at(0, 0.56, 0), 0.01)
	for k: int in 64:
		@warning_ignore("integer_division")
		var y: int = k / 8
		b.box("paint:#d8c9a8" if (k % 8 + y) % 2 else "paint:#4a3a30", Vector3(0.108, 0.012, 0.108), KitMesh.xf(_square(k % 8, y) - Vector3(0, 0.006, 0)), 0.001)
	P.mug(b, P.at(0.52, 0.54, 0.42, 30), 2)
	P.post(b, Vector3(0.0, 0, -1.15), 1.75, P.DARK, 0.04)
	b.rod(P.DARK, Vector3(0, 1.72, -1.15), Vector3(0, 1.8, -0.55), 0.02, 6)
	b.cyl("trim:#ff9a4a", 0.12, 0.24, P.at(0, 1.44, -0.55), 0.04, 12)
	b.cyl("paint:#b3372c", 0.16, 0.05, P.at(0, 1.68, -0.55), 0.015, 12)
	b.cyl("paint:#b3372c", 0.13, 0.03, P.at(0, 1.42, -0.55), 0.01, 12)
	s.mesh(b)
	s.steam(Vector3(0.52, 0.74, 0.42), 0.13)
	var moves: Array = o.get("moves", ["e2e4", "e7e5", "g1f3", "b8c6"])
	var holder: Node3D = s.pivot(Vector3.ZERO)
	# used: moves the robots made because Lumi came to look; one a visit.
	s.mem["ply"] = posmod(_n(o, "visits") - 1 + int(o.get("used", 0)), moves.size() + 1)
	_set_board(s, holder, moves)
	var white: RobotVisual = s.robot(0, Vector3(-1.2, 0, 0.05), 78)
	var black: RobotVisual = s.robot(1, Vector3(1.2, 0, 0.05), -78)
	var board: Node3D = s.pivot(Vector3(0, 0.5, 0))
	Scene.watch(white, board)
	Scene.watch(black, board)
	s.solid(Vector3(0.95, 0.58, 0.95), Vector3.ZERO)
	_touch(s, Vector3(0, 0, 0.9), func() -> void:
		if s.mem.get("moved", false):
			s.sound("hush", "servo", 0.9, -12.0)  # they are thinking
			(white if int(s.mem["ply"]) % 2 == 0 else black).nod(0.6)
			return
		s.mem["moved"] = true
		var ply: int = int(s.mem["ply"])
		if ply >= moves.size():
			s.mem["ply"] = 0
			_set_board(s, holder, moves)
			s.wave_all()
			return
		var mover: RobotVisual = white if ply % 2 == 0 else black
		Scene.wave(mover)
		_play_move(s, holder, moves, ply)
		s.busy = 2.0)


static func _square(file: int, rank: int) -> Vector3:
	return Vector3((rank - 3.5) * 0.112, 0.592, (file - 3.5) * 0.112)


static func _where(name_: String) -> Vector2i:
	return Vector2i(name_.unicode_at(0) - 97, int(name_.substr(1, 1)) - 1)


## The pieces after so many moves: Vector2i(file, rank) -> letter, capitals are white.
static func board_after(moves: Array, ply: int) -> Dictionary:
	var out: Dictionary = {}
	for f: int in 8:
		out[Vector2i(f, 0)] = "RNBQKBNR"[f]
		out[Vector2i(f, 1)] = "P"
		out[Vector2i(f, 6)] = "p"
		out[Vector2i(f, 7)] = "rnbqkbnr"[f]
	for k: int in mini(ply, moves.size()):
		var from: Vector2i = _where(str(moves[k]).substr(0, 2))
		var to: Vector2i = _where(str(moves[k]).substr(2, 2))
		var piece: String = str(out.get(from, ""))
		out.erase(from)
		out[to] = piece
		if piece.to_lower() == "k" and absi(to.x - from.x) == 2:  # castling takes the rook along
			var corner := Vector2i(7 if to.x > from.x else 0, from.y)
			out[Vector2i((from.x + to.x) / 2, from.y)] = out[corner]
			out.erase(corner)
	return out


static func _set_board(s: Scene, holder: Node3D, moves: Array, without: Vector2i = Vector2i(-1, -1)) -> void:
	for old: Node in holder.get_children():
		holder.remove_child(old)
		old.queue_free()
	var b := Scene.builder(121)
	var men: Dictionary = board_after(moves, int(s.mem["ply"]))
	for at: Vector2i in men:
		if at != without:
			_man(b, KitMesh.xf(_square(at.x, at.y)), str(men[at]))
	s.mesh(b, holder)


static func _play_move(s: Scene, holder: Node3D, moves: Array, ply: int) -> void:
	var from: Vector2i = _where(str(moves[ply]).substr(0, 2))
	var to: Vector2i = _where(str(moves[ply]).substr(2, 2))
	var letter: String = str(board_after(moves, ply)[from])
	_set_board(s, holder, moves, from)
	var man: Node3D = s.pivot(_square(from.x, from.y), holder)
	var b := Scene.builder(122)
	_man(b, Transform3D.IDENTITY, letter)
	s.mesh(b, man)
	s.mem["ply"] = ply + 1
	var over: Vector3 = _square(from.x, from.y).lerp(_square(to.x, to.y), 0.5) + Vector3(0, 0.22, 0)
	var tw: Tween = s.create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(man, "position", over, 0.6)
	tw.tween_property(man, "position", _square(to.x, to.y), 0.45)
	tw.tween_callback(func() -> void:
		s.sound("chess", "tick", 0.7, -4.0)
		_set_board(s, holder, moves))


## Chessmen turned from bolts, nuts and rod.
static func _man(b: KitMesh.Builder, t: Transform3D, letter: String) -> void:
	var paint: String = "paint:#e4d8bc" if letter == letter.to_upper() else "paint:#7a2f22"
	var h: float = {"p": 0.075, "r": 0.095, "n": 0.105, "b": 0.12, "q": 0.14, "k": 0.155}[letter.to_lower()]
	b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.038, 0, 1), Vector3(0.036, 0.018, 1), Vector3(0.02, 0.03, 0), Vector3(0.016, h * 0.72, 0), Vector3(0.027, h * 0.76, 1), Vector3(0, h * 0.78, 0)]), 10), t)
	match letter.to_lower():
		"p":
			b.add(paint, ProcSphere.ball(0.021), t * P.at(0, h * 0.94, 0))
		"r":
			b.cyl(paint, 0.029, 0.03, t * P.at(0, h * 0.76, 0), 0.002, 6)
		"n":
			b.box(paint, Vector3(0.05, 0.032, 0.022), t * KitMesh.xf(Vector3(0.008, h * 0.92, 0), Vector3(0, 0, -24)), 0.006)
		"b":
			b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0.022, 0, 0), Vector3(0.018, 0.025, 0), Vector3(0, 0.048, 0)]), 10), t * P.at(0, h * 0.76, 0))
		"q":
			b.add(paint, KitMesh.lathe(PackedVector3Array([Vector3(0.016, 0, 0), Vector3(0.032, 0.03, 1), Vector3(0, 0.03, 0)]), 8), t * P.at(0, h * 0.76, 0))
			b.add(paint, ProcSphere.ball(0.012), t * P.at(0, h, 0))
		"k":
			b.cyl(paint, 0.026, 0.026, t * P.at(0, h * 0.76, 0), 0.002, 6)
			b.box(paint, Vector3(0.01, 0.04, 0.01), t * P.at(0, h * 1.02, 0), 0.001)
			b.box(paint, Vector3(0.03, 0.01, 0.01), t * P.at(0, h * 1.04, 0), 0.001)


# --- What just goes on: shared by the bases, each with its own things -----------------------------

static func _railway(s: Scene, o: Dictionary, straight: float, r: float, gauge: float) -> Dictionary:
	var b := Scene.builder(130)
	P.rails(b, straight, r, gauge)
	s.mesh(b)
	var car: Node3D = s.pivot(Vector3.ZERO)
	var c := Scene.builder(131)
	P.tub(c, gauge, str(o.get("paint", "paint:#c4461c")))
	P.cargo(c, P.at(0, gauge * 1.15, 0), str(o.get("cargo", "ore")), Vector2(gauge * 1.15, gauge * 1.6), 18)
	s.mesh(c, car)
	return s.run(car, P.oval(straight, r, 0.0), 0.75)


## A tub trundles round and round on its own rail, and nobody asked it to.
static func _cart(s: Scene, o: Dictionary) -> void:
	_railway(s, o, 1.5, 1.05, 0.42)
	var b := Scene.builder(132)
	P.cargo(b, P.at(0, -0.02, 0, 30), str(o.get("cargo", "ore")), Vector2(1.1, 0.9), 16)
	if o.has("sign"):
		P.post(b, Vector3(1.4, 0, 1.55), 0.9, P.TIMBER, 0.04)
	s.mesh(b)


## A washing line; there is something else on it every time, and more as the base wakes up.
static func _washing(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(140)
	for x: float in [-2.2, 2.2]:
		P.post(b, Vector3(x, 0, 0), 2.1, P.TIMBER, 0.055)
		b.box(P.TIMBER, Vector3(0.09, 0.09, 0.9), P.at(x, 2.05, 0), 0.012)
	for z: float in [-0.38, 0.38]:
		KitProps.cable(b, Transform3D.IDENTITY, Vector3(-2.2, 2.08, z), Vector3(2.2, 2.08, z), 0.12, 0.012)
	b.add(P.PLANK, AnvilHubs.ring(0.24, 0.3, 0.0, 0.3, 14), P.at(1.3, 0, 1.0))
	b.cyl(P.CLOTH[2], 0.23, 0.2, P.at(1.3, 0.04, 1.0), 0.08, 12)
	s.mesh(b)
	var items: Array = o.get("items", ["overalls", "shirt", "towel", "sock", "sock"])
	var turn: int = _n(o, "visits") - 1
	for k: int in 8:
		var x: float = -1.72 + (k % 4) * 1.15
		var hang: Node3D = s.pivot(Vector3(x + (0.2 if k > 3 else 0.0), 2.08 - 0.12 * (1.0 - pow(x / 2.2, 2.0)), 0.38 if k < 4 else -0.38))
		var c := Scene.builder(141 + k)
		P.washing(c, str(items[(k + turn) % items.size()]), k + turn)
		s.mesh(c, hang)
		s.sway(hang, 0.09, 0.27 + 0.03 * (k % 3), Vector3.RIGHT, k * 0.8)


## A market stall. Which vegetables lie in the crates changes from visit to visit.
static func _stall(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(150)
	for x: float in [-1.15, 1.15]:
		P.post(b, Vector3(x, 0, 0.45), 1.95, P.TIMBER, 0.05)
		P.post(b, Vector3(x, 0, -0.5), 2.2, P.TIMBER, 0.05)
	P.awning(b, P.at(0, 2.13, 0.05), 2.7, 1.5, str(o.get("paint", "paint:#b5452f")), P.CREAM)
	b.box(P.PLANK, Vector3(2.3, 0.05, 0.62), KitMesh.xf(Vector3(0, 0.66, 0.2), Vector3(12, 0, 0)), 0.01)
	b.box(P.OLD_PLANK, Vector3(2.3, 0.56, 0.05), P.at(0, 0.33, 0.44), 0.01)
	var goods: Array = o.get("goods", [0, 1, 2, 3])
	var turn: int = _n(o, "visits") - 1
	for k: int in 3:
		P.veg_crate(b, KitMesh.xf(Vector3(-0.74 + k * 0.74, 0.68, 0.2), Vector3(12, 0, 0)), int(goods[(k + turn) % goods.size()]))
	P.veg_crate(b, P.at(-1.55, 0, 0.75, 20), int(goods[(3 + turn) % goods.size()]))
	b.box(P.DARK, Vector3(0.42, 0.3, 0.03), KitMesh.xf(Vector3(1.55, 0.36, 0.75), Vector3(-14, -15, 0)), 0.01)
	b.box(P.OLD_PLANK, Vector3(0.48, 0.36, 0.02), KitMesh.xf(Vector3(1.55, 0.36, 0.73), Vector3(-14, -15, 0)), 0.01)
	for k: int in 3:
		b.box(P.CREAM, Vector3(0.24 - 0.05 * k, 0.018, 0.034), KitMesh.xf(Vector3(1.55, 0.36, 0.752), Vector3(-14, -15, 0)) * P.at(-0.03, 0.08 - k * 0.07, 0.002), 0.001)
	b.cyl("trim:#ffb45a", 0.06, 0.12, P.at(0, 1.72, 0.1), 0.02, 10)
	b.rod(P.DARK, Vector3(0, 1.84, 0.1), Vector3(0, 2.1, 0.1), 0.006, 4)
	s.mesh(b)
	s.solid(Vector3(2.4, 0.8, 0.7), Vector3(0, 0, 0.2))


## Cloth flags between poles: a string more each time the base has come a step further.
static func _bunting(s: Scene, o: Dictionary) -> void:
	var step: int = clampi(_n(o, "step"), 1, 4)
	var b := Scene.builder(160)
	var poles: Array[Vector3] = [Vector3(-2.7, 0, 0.5), Vector3(0, 0, -0.5), Vector3(2.7, 0, 0.5), Vector3(0, 0, 2.6)]
	var links: Array = [[0, 1], [1, 2], [2, 3], [3, 0]]
	for p: Vector3 in poles:
		P.post(b, p, 2.5, P.CREAM, 0.045)
		b.add(P.YELLOW, ProcSphere.ball(0.09), KitMesh.xf(p + Vector3(0, 2.55, 0)))
	s.mesh(b)
	var paints: Array = o.get("paints", P.CLOTH)
	for k: int in 4:
		var line: Array = links[k]
		var a: Vector3 = poles[line[0]] + Vector3(0, 2.42, 0)
		var c: Vector3 = poles[line[1]] + Vector3(0, 2.42, 0)
		var hang: Node3D = s.pivot(a)
		var f := Scene.builder(161 + k)
		# What isn't hung yet waits half done: the last line has only its first few.
		P.flags(f, Vector3.ZERO, c - a, 0.35, 7 if k < step else (2 if k == step else 0), 7, paints)
		s.mesh(f, hang)
		s.sway(hang, 0.045, 0.2 + 0.03 * k, (c - a).normalized(), k * 1.3)


## A hut with a light on: a kettle on the sill (it steams) or a radio (it plays).
static func _hut(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(170)
	P.hut(b, Transform3D.IDENTITY, str(o.get("paint", "paint:#8a5a44")))
	var what: String = str(o.get("sill", "kettle"))
	if what == "radio":
		P.radio(b, P.at(-0.12, 0.99, 0.92))
		P.mug(b, P.at(0.42, 0.99, 0.95, 20), 1)
	else:
		P.kettle(b, P.at(-0.2, 0.99, 0.93), str(o.get("kettle", "paint:#3f6f8f")))
		P.mug(b, P.at(0.25, 0.99, 0.95, 20), 2)
		P.mug(b, P.at(0.43, 0.99, 0.92, 100), 3)
	KitProps.planter(b, P.at(0, 0, 1.4), 1.5)
	s.mesh(b)
	s.steam(Vector3(-0.7, 3.2, -0.35), 0.4, null, 6)
	if what == "radio":
		var player := AudioStreamPlayer3D.new()
		player.bus = "SFX"
		player.unit_size = 2.0
		player.max_distance = 16.0
		player.volume_db = -11.0
		player.attenuation_filter_cutoff_hz = 2600.0
		player.position = Vector3(-0.1, 1.2, 0.9)
		s.add_child(player)
		s.mem["pause"] = 3.0
		s.on_step = func(delta: float) -> void:
			if player.playing:
				return
			s.mem["pause"] = float(s.mem["pause"]) - delta
			if float(s.mem["pause"]) <= 0.0:
				s.mem["pause"] = 25.0
				player.stream = StorySfx.music_box()
				player.play()
	else:
		s.steam(Vector3(0.07, 1.24, 0.93), 0.24)
	var glass: Node3D = s.pivot(Vector3(0, 1.9, 0.76))
	var c := Scene.builder(171)
	for x: float in [-0.36, 0.36]:
		c.box(str(o.get("curtain", "paint:#b5452f")), Vector3(0.26, 0.66, 0.025), P.at(x, -0.33, 0), 0.01)
	s.mesh(c, glass)
	s.sway(glass, 0.03, 0.22, Vector3.RIGHT)
	s.solid(Vector3(2.2, 2.3, 1.8), Vector3.ZERO)


## A robot asleep on its wheels under a tin roof, a blanket over its back.
static func _sleeper(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(180)
	for x: float in [-0.95, 0.95]:
		P.post(b, Vector3(x, 0, 0.65), 1.65, P.TIMBER, 0.05)
		P.post(b, Vector3(x, 0, -0.75), 1.95, P.TIMBER, 0.05)
	b.box("roofing", Vector3(2.3, 0.05, 1.8), KitMesh.xf(Vector3(0, 1.88, -0.05), Vector3(12, 0, 0)), 0.01)
	b.box(P.OLD_PLANK, Vector3(1.95, 1.1, 0.05), P.at(0, 0.6, -0.78), 0.01)
	b.box(P.PLANK, Vector3(1.6, 0.1, 1.3), P.at(0, 0.02, -0.05), 0.015)
	b.box(P.TIMBER, Vector3(0.4, 0.34, 0.34), P.at(0.72, 0.2, 0.2), 0.02)
	P.mug(b, P.at(0.72, 0.37, 0.2, 60), int(o.get("mug", 1)), false)
	b.add("trim:#ffb45a", ProcSphere.ball(0.07), P.at(-0.7, 1.5, 0.45))
	b.rod(P.DARK, Vector3(-0.7, 1.55, 0.45), Vector3(-0.7, 1.8, 0.45), 0.006, 4)
	s.mesh(b)
	var v: RobotVisual = s.robot(0, Vector3(-0.1, 0.07, 0.0), 8, true)
	var quilt: Node3D = s.pivot(Vector3(0, 0, 0.32), v)
	var c := Scene.builder(181)
	for k: int in 12:
		var paint: String = P.CLOTH[(k * 2 + int(o.get("mug", 1))) % 5]
		c.box(paint, Vector3(0.23, 0.03, 0.2), P.at(-0.23 + (k % 3) * 0.23, 0.79, -0.12 + (k / 3) * 0.12), 0.012)
	for x: float in [-1.0, 1.0]:
		c.box(P.CLOTH[int(o.get("mug", 1)) % 5], Vector3(0.03, 0.34, 0.5), KitMesh.xf(Vector3(x * 0.37, 0.64, 0.05), Vector3(0, 0, x * 7)), 0.01)
	s.mesh(c, quilt)
	s.sway(quilt, 0.012, 0.22, Vector3.RIGHT)
	s.steam(Vector3(-0.1, 1.05, 0.3), 0.13, null, 2)


## A robot goes over the same length of rail for ever. The bright part is longer at every return.
static func _polish(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(190)
	var long: float = 4.2
	var bright: float = clampf(0.18 + 0.12 * _n(o, "visits"), 0.3, 1.0) * long
	for k: int in 6:
		b.box(P.OLD_PLANK, Vector3(0.24, 0.14, 1.3), P.at(-long * 0.5 + 0.3 + k * 0.72, 0.02, -0.45), 0.02)
	b.box("rusty", Vector3(long, 0.16, 0.08), P.at(0, 0.16, -0.05), 0.012)
	b.box("paint:#d5dade", Vector3(bright, 0.162, 0.082), P.at((bright - long) * 0.5, 0.16, -0.85), 0.012)
	if bright < long - 0.05:
		b.box("rusty", Vector3(long - bright, 0.158, 0.078), P.at(bright * 0.5, 0.16, -0.85), 0.012)
	b.cyl(P.DARK, 0.14, 0.2, P.at(1.7, 0, 0.55), 0.02, 14)
	b.cyl("paint:#c9b27c", 0.12, 0.01, P.at(1.7, 0.18, 0.55), 0.002, 12)
	b.box("paint:#c9bfa6", Vector3(0.28, 0.03, 0.2), P.at(1.35, 0.02, 0.6, 25), 0.01)
	s.mesh(b)
	var v: RobotVisual = s.robot(0, Vector3(-0.6, 0, -1.62), 0)
	var stand: Node3D = v.get_parent()
	var rag: Node3D = s.pivot(Vector3(0, 0.27, -0.85))
	var c := Scene.builder(191)
	c.box("paint:#b5452f", Vector3(0.3, 0.06, 0.18), Transform3D.IDENTITY, 0.025, 2)
	s.mesh(c, rag)
	Scene.watch(v, rag)
	s.on_step = func(_delta: float) -> void:
		var mid: float = (bright - long) * 0.5
		var x: float = mid + sin(s.t * 0.28) * maxf(0.0, bright * 0.5 - 0.3)
		stand.position.x = x
		rag.position = Vector3(x + 0.16 * sin(s.t * 5.0), 0.265, -0.85)
		rag.rotation.y = 0.2 * sin(s.t * 5.0)


## A plank fence that is being painted, a few planks between two visits.
static func _fence(s: Scene, o: Dictionary) -> void:
	var n: int = 14
	var done: int = mini(2 + 2 * _n(o, "visits"), n)
	var fresh: String = str(o.get("paint", "paint:#4a7f93"))
	var b := Scene.builder(200)
	for y: float in [0.35, 0.95]:
		b.box(P.TIMBER, Vector3(4.3, 0.09, 0.05), P.at(0, y, -0.05), 0.01)
	for k: int in n:
		var t: Transform3D = KitMesh.xf(Vector3(-2.0 + k * 0.305, 0.62 + 0.02 * sin(k * 2.1), 0), Vector3(0, 0, 1.2 * sin(k * 1.7)))
		var paint: String = P.OLD_PLANK if k >= done else fresh
		b.box(paint, Vector3(0.25, 1.32, 0.035), t, 0.008)
		b.add(paint, AnvilHubs.prism(PackedVector2Array([Vector2(-0.125, 0), Vector2(0.125, 0), Vector2(0, 0.14)]), 0.035), t * P.at(0, 0.655, 0))
	var at: float = -2.0 + mini(done, n - 1) * 0.305
	b.cyl(P.DARK, 0.12, 0.2, P.at(at + 0.5, 0, 0.5), 0.015, 14)
	b.cyl(fresh, 0.105, 0.012, P.at(at + 0.5, 0.18, 0.5), 0.002, 12)
	s.mesh(b)
	s.solid(Vector3(4.3, 1.3, 0.15), Vector3.ZERO)
	var v: RobotVisual = s.robot(0, Vector3(at - 0.1, 0, 0.98), 180)
	var brush: Node3D = s.pivot(Vector3(at, 0.7, 0.1))
	var c := Scene.builder(201)
	c.rod(P.PLANK, Vector3(0, -0.05, 0.3), Vector3(0, 0, 0.06), 0.015, 5)
	c.box(P.CREAM, Vector3(0.12, 0.05, 0.09), P.at(0, 0, 0.04), 0.01)
	c.box(fresh, Vector3(0.121, 0.051, 0.03), P.at(0, 0, 0.005), 0.006)
	s.mesh(c, brush)
	Scene.watch(v, brush)
	s.on_step = func(_delta: float) -> void:
		brush.position.y = 0.72 + 0.36 * sin(s.t * 1.5)


## A bench under a lamp, with something growing beside it.
static func _bench(s: Scene, o: Dictionary) -> void:
	var b := Scene.builder(210)
	P.bench(b, P.at(0, 0, 0), 1.9, str(o.get("paint", "paint:#c4461c")))
	P.post(b, Vector3(1.35, 0, -0.2), 2.6, P.DARK, 0.05)
	b.rod(P.DARK, Vector3(1.35, 2.58, -0.2), Vector3(0.95, 2.72, 0.0), 0.025, 6)
	b.add(P.DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.22, 0, 1), Vector3(0.19, 0.05, 0), Vector3(0.05, 0.16, 0), Vector3(0, 0.17, 0)]), 16), P.at(0.95, 2.56, 0.0))
	b.add("trim:#ffc06a", ProcSphere.ball(0.08), P.at(0.95, 2.55, 0.0))
	KitProps.planter(b, P.at(-1.75, 0, -0.1, 90), 1.2)
	match str(o.get("left", "mug")):  # what somebody left on the seat
		"book":
			b.box("paint:#2f466b", Vector3(0.24, 0.045, 0.17), P.at(-0.45, 0.48, 0.02, 24), 0.008)
			b.box(P.CREAM, Vector3(0.22, 0.03, 0.172), P.at(-0.448, 0.48, 0.022, 24), 0.002)
		"flowers":
			P.cargo(b, P.at(-0.4, 0.46, 0.0), "flowers", Vector2(0.24, 0.3), 5)
		"tin":
			b.box("paint:#d9a441", Vector3(0.28, 0.13, 0.18), P.at(-0.45, 0.525, 0.0, 14), 0.02)
		_:
			P.mug(b, P.at(-0.45, 0.46, 0.0, 40), 0)
	s.mesh(b)
	s.solid(Vector3(1.9, 0.5, 0.45), Vector3.ZERO)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.76, 0.42)
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.position = Vector3(0.95, 2.3, 0.1)
	s.add_child(lamp)
