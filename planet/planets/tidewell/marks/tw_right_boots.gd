extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 50%, Far Rig, the last base out: a raft of driftwood with a wall of boots on it, and every one is a right one.
## The rig has no deck of its own that carries Lumi, so this one brings its own.

const TOP_Y: float = 0.48      # over the base's zero; the sea there is at 0.14
const DECK := Vector3(5.0, 0.3, 4.2)

var _loose: Array[Node3D] = []


func plan() -> void:
	var s: Transform3D = site_xf()
	var up: Vector3 = s.basis.y.normalized()
	place = Transform3D(s.basis.rotated(up, 0.39).orthonormalized(), s * Vector3(-8.0, TOP_Y, -19.5))
	keep_free("raft", place, Vector2(3.4, 3.0))


func stand() -> void:
	build(_raft)
	build(_wall)
	var body: StaticBody3D = solid(place.translated_local(Vector3.DOWN * DECK.y), DECK)
	body.collision_layer = PhysLayers.WORLD
	solid(place.translated_local(Vector3(0, 0, -1.72)), Vector3(3.7, 1.9, 0.3))
	for i: int in 4:
		var n: Node3D = pivot(_hook(i * 3 + 1), 0.0)
		hang(Boots.node(false, Boots.COLORS[(i * 2 + 1) % 5]), n)
		_loose.append(n)
	toy(tr("%s   knock on the boards"), _knock, Vector3(0, 0, -0.6))


## Two rows of six. Each boot hangs with its back to the boards.
func _hook(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3((i % 6 - 2.5) * 0.56, 0.42 if i / 6 == 0 else 1.14, -1.36)


func _raft(b: KitMesh.Builder) -> void:
	for i: int in 9:
		b.box(Boots.WOOD if i % 3 != 1 else Boots.DARK_WOOD, Vector3(0.52, 0.12, DECK.z + 0.16 * (i % 3 - 1)),
			KitMesh.xf(Vector3((i - 4) * 0.555, -0.06, 0)), 0.02)
	for z: float in [-1.6, 0.0, 1.6]:
		b.cyl(Boots.DARK_WOOD, 0.2, DECK.x + 0.5, KitMesh.xf(Vector3(-DECK.x * 0.5 - 0.25, -0.3, z), Vector3(0, 0, -90)), 0.03, 10)


func _wall(b: KitMesh.Builder) -> void:
	for x: float in [-1.78, 0.0, 1.78]:
		b.box_on(Boots.DARK_WOOD, Vector3(0.12, 2.0, 0.12), Vector3(x, 0, -1.78), Vector3.ZERO, 0.015)
	for i: int in 6:
		b.box_on(Boots.WOOD, Vector3(3.7, 0.26, 0.05), Vector3(0.04 * (i % 2), 0.18 + i * 0.29, -1.69), Vector3.ZERO, 0.012)
	for i: int in 12:
		var h: Vector3 = _hook(i)
		# The steel catch reaches over the cuff and down inside, even on the loose row.
		var bend := h + Vector3(0, 0.6, Boots.SHAFT_Z * Boots.SIZE)
		b.rod("dark_steel", h + Vector3(0, 0.6, -0.35), bend, 0.016, 6)
		b.rod("dark_steel", bend, bend - Vector3.UP * 0.09, 0.016, 6)
		if i % 3 != 1:
			Boots.boot(b, KitMesh.xf(h, Vector3(0, 6.0 * (i % 5 - 2), 0)), false, Boots.COLORS[(i * 3 + 2) % 5])


func play() -> void:
	busy = true
	for n: Node3D in _loose:
		n.hide()
	await wait(0.8)
	for i: int in _loose.size():
		await fall(_loose[i], 0.7, 0.35)
		sound("squeak", 1.2 - 0.08 * i, -8.0)
	busy = false


func _knock() -> void:
	sound("thunk", 0.9, -6.0)
	for i: int in _loose.size():
		var tw: Tween = create_tween()
		tw.tween_interval(0.07 * i + 0.01)
		for a: float in [-0.35, 0.12, -0.05, 0.0]:
			tw.tween_property(_loose[i], "rotation:x", a, 0.14).set_trans(Tween.TRANS_SINE)
	await wait(0.95)
	sound("squeak", 1.15, -9.0)
	tell(tr("Right, right, right, and so on."))
