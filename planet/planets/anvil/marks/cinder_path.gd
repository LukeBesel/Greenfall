extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 30%, Cinder Gate: a raked path of cinders from the base to the gateposts, with bricks along its edges. Lumi rakes it.

const FROM_Z: float = 6.45        # its end on the base's side
const LONG: float = 5.75
const PIECES: int = 4
const HALF_W: float = 0.85

var _pieces: Array[Node3D] = []
var _rake: Node3D
var _busy: bool = false


func plan() -> void:
	at = yard(0.0, FROM_Z)
	claim("path", at.translated_local(Vector3(0, 0, -LONG * 0.5)), Vector2(1.9, LONG * 0.5))


func make() -> void:
	_pieces.clear()
	for k: int in PIECES:
		var n: Node3D = joint(Vector3(0.0, 0.0, -(k + 0.5) * LONG / PIECES))
		part(80 + k, _piece.bind(k), n, false)
		_pieces.append(n)
	_rake = joint(Vector3(1.45, 0.0, -0.9))
	part(87, func(b: KitMesh.Builder) -> void:
		b.rod(Parts.TIMBER, Vector3(0, 0, 0), Vector3(0, 1.75, 0), 0.022, 7)
		b.box("steel", Vector3(0.56, 0.04, 0.04), KitMesh.xf(Vector3(0, 1.75, 0)), 0.006)
		for k: int in 7:
			b.rod("steel", Vector3(-0.24 + 0.08 * k, 1.75, 0), Vector3(-0.24 + 0.08 * k, 1.75, 0.1), 0.008, 4), _rake)
	part(88, func(b: KitMesh.Builder) -> void:  # a stand of two sticks for the rake
		b.rod(Parts.RUST, Vector3(1.3, -0.3, -1.12), Vector3(1.6, 1.1, -1.12), 0.025, 6)
		b.rod(Parts.RUST, Vector3(1.6, -0.3, -1.12), Vector3(1.3, 1.1, -1.12), 0.025, 6))
	press(Vector3(1.0, 0.0, -0.8), tr("%s   rake the path"), _raked, 2.2)
	after()


static func _piece(b: KitMesh.Builder, k: int) -> void:
	var long: float = LONG / PIECES
	b.add("cinder", AnvilOutskirts.plain_box(Vector3(HALF_W * 2.0, 0.1, long + 0.02)))
	for i: int in 5:  # the rake's lines
		b.add(Parts.DARK, AnvilOutskirts.plain_box(Vector3(0.035, 0.012, long + 0.02)), KitMesh.xf(Vector3(-0.56 + 0.28 * i, 0.052, 0), Vector3(0, 1.4 * sin(k * 2.1) if i == 4 else 0.0, 0)))
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			b.box("brick", Vector3(0.13, 0.17, long / 3.0 - 0.05), KitMesh.xf(Vector3(side * (HALF_W + 0.07), 0.05, (i - 1) * long / 3.0), Vector3(0, 2.0 * sin(i * 2.1 + k), 5.0 * sin(k * 1.7 + i))), 0.01)


func before() -> void:
	for n: Node3D in _pieces:
		n.scale = Vector3(1.0, 1.0, 0.01)
		n.visible = false
	_rake.rotation = _leaning()


func _leaning() -> Vector3:
	return Vector3(-0.13, 0.4, 0.0)


## Laid from the base to the gate, a rake's length at a time.
func come() -> void:
	for k: int in PIECES:
		var n: Node3D = _pieces[k]
		n.visible = true
		knock("sweep", 0.62 + 0.04 * k, -5.0, n.position)
		dust(n.position, 0.7)
		var tw: Tween = create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		await rest(0.45)
	await rest(0.4)


func after() -> void:
	for n: Node3D in _pieces:
		n.visible = true
		n.scale = Vector3.ONE
	_rake.rotation = _leaning()


func _raked() -> void:
	used(tr("One crooked line. I'll blame the rake."))
	if Settings.reduced_motion:
		knock("sweep")
		return
	if _busy:
		return
	_busy = true
	var tw: Tween = create_tween()
	for i: int in 3:
		tw.tween_callback(knock.bind("sweep", 0.7 + 0.08 * i, -5.0, Vector3(0, 0, -0.8 - i)))
		tw.tween_callback(dust.bind(Vector3(0, 0.1, -0.8 - i), 0.5))
		tw.tween_property(_rake, "rotation:x", 0.1, 0.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_rake, "rotation:x", -0.13, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _busy = false)
