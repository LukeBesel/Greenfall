extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 3%, Coilworks: the crew keeps six iron bars back from the scrap and hangs them up side by side, each a little longer
## than the last. Lumi runs along them, the short ones ring high. When the first half of the gate hangs at Cinder Gate
## (first_wing, 40%) its bars come from here, and copper pipes hang in their place.

const BARS: int = 6
const GAP: float = 0.5
const TOP: float = 2.28

var _bars: Array[Node3D] = []
var _tunes: Array[Tween] = []
var _pipes: bool = false
var _back: bool = false          # the next run goes the other way


func plan() -> void:
	round_base(24.0, Vector2(2.4, 1.6))


func make() -> void:
	part(20, _rack)
	_pipes = done("first_wing") and not waits(id) and marks.playing_id != id
	_hang()
	for side: float in [-1.0, 1.0]:
		wall(Vector3(side * 1.85, 0.0, 0.0), Vector3(0.3, 2.5, 1.1))
	press(Vector3(0.0, 0.0, 0.9), tr("%s   tap the rack"), _run, 2.6)


static func _rack(b: KitMesh.Builder) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.5]:
			b.rod(Parts.RUST, Vector3(side * 1.95, -0.4, z), Vector3(side * 1.8, TOP + 0.16, 0.0), 0.05, 7)
		b.rod(Parts.RUST, Vector3(side * 1.9, 0.7, -0.35), Vector3(side * 1.9, 0.7, 0.35), 0.03, 6)
	b.rod(Parts.IRON, Vector3(-2.0, TOP + 0.12, 0.0), Vector3(2.0, TOP + 0.12, 0.0), 0.06, 9)
	for k: int in BARS:
		b.rod(Parts.BRASS, Vector3(_x(k) - 0.04, TOP + 0.12, 0.0), Vector3(_x(k) + 0.04, TOP + 0.12, 0.0), 0.085, 9)


static func _x(k: int) -> float:
	return (k - (BARS - 1) * 0.5) * GAP


static func _long(k: int) -> float:
	return 0.95 + 0.17 * k


func _hang() -> void:
	for tw: Tween in _tunes:
		if tw != null:
			tw.kill()
	for n: Node3D in _bars:
		n.queue_free()
	_bars.clear()
	_tunes.clear()
	for k: int in BARS:
		var n: Node3D = joint(Vector3(_x(k), TOP, 0.0))
		part(21 + k, _bar.bind(_long(k), _pipes), n)
		_bars.append(n)
		_tunes.append(null)


static func _bar(b: KitMesh.Builder, long: float, pipe: bool) -> void:
	for x: float in [-0.03, 0.03]:
		b.rod("dark_steel", Vector3(x, 0.02, 0.0), Vector3(x * 0.4, -0.24, 0.0), 0.009, 5)
	if pipe:
		b.cyl(Parts.COPPER, 0.062, long, KitMesh.xf(Vector3(0, -0.24 - long, 0)), 0.01, 12)
		return
	b.box(Parts.IRON, Vector3(0.062, long, 0.062), KitMesh.xf(Vector3(0, -0.24 - long * 0.5, 0)), 0.008)
	b.box(Parts.IRON, Vector3(0.078, 0.26, 0.078), KitMesh.xf(Vector3(0, -0.24 - long * 0.5, 0), Vector3(0, 45, 0)), 0.008)  # a twist in the middle
	b.add(Parts.IRON, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0.05, 0.0, 1), Vector3(0, 0.02, 0)]), 6), KitMesh.xf(Vector3(0, -0.24 - long, 0)))


func before() -> void:
	for n: Node3D in _bars:
		n.visible = false


func come() -> void:
	for k: int in BARS:
		_bars[k].visible = true
		_bars[k].position.y = TOP + 0.5
		var tw: Tween = create_tween()
		tw.tween_property(_bars[k], "position:y", TOP, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_swing(k, 0.12)
		note(BARS - 1 - k, -6.0, Vector3(_x(k), 1.5, 0.0))
		await rest(0.42)
	await rest(0.5)


func after() -> void:
	for n: Node3D in _bars:
		n.visible = true
		n.position.y = TOP


func tend(lumi: Vector3) -> void:
	super(lumi)
	if not _pipes and not _old and marks.playing_id != id and done("first_wing"):
		_pipes = true
		_hang()


func _run() -> void:
	used()
	if _pipes and not state().has("pipes"):
		state()["pipes"] = 1
		tell(tr("The crew missed the sound of the bars. They hung up pipes instead."))
	var tw: Tween = create_tween()
	for i: int in BARS:
		var k: int = BARS - 1 - i if _back else i
		tw.tween_callback(_hit.bind(k))
		tw.tween_interval(0.13)
	_back = not _back


func _hit(k: int) -> void:
	note(BARS - 1 - k, -5.0, Vector3(_x(k), 1.5, 0.0))
	if not Settings.reduced_motion:
		_swing(k, 0.2)


func _swing(k: int, much: float) -> void:
	if _tunes[k] != null and _tunes[k].is_running():
		_tunes[k].kill()
	var tw: Tween = create_tween()
	for i: int in 6:
		tw.tween_property(_bars[k], "rotation:x", much * (1.0 - i / 6.0) * (1.0 if i % 2 == 0 else -1.0), 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_bars[k], "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	_tunes[k] = tw
