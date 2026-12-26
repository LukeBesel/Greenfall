extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 15%, Coral Reach: where does the sea take a left boot? Lumi has painted stripes on some and sends them off down a
## small slide. The board counts them. They are all found again at Kelp Shallows (tw_boot_tree).

const TILT: float = 0.344        # the slide's slope
const WATER_Y: float = -0.61     # the raft's deck lies this far above the sea
const FIRST: int = 3             # sent off in its moment

var _count: Label3D


func plan() -> void:
	place = on_deck(-5.6, 5.5, -PI * 0.5)
	keep_free("slide", place, Vector2(1.0, 1.4))


func stand() -> void:
	build(_parts)
	solid(place.translated_local(Vector3(0, 0, -0.35)), Vector3(0.7, 1.0, 1.1))
	_count = Boots.words(str(sent()), 0.24, 0.42)
	add(_count, KitMesh.xf(Vector3(-0.62, 1.24, -0.662), Vector3(0, 180, 0)))
	toy(tr("%s   send a boot off"), _send, Vector3(0, 0, -0.7))


static func sent() -> int:
	return maxi(FIRST, int(CleanMarks.state_of("tw_boot_slide").get("sent", 0)))


func _parts(b: KitMesh.Builder) -> void:
	var t: Transform3D = KitMesh.xf(Vector3(0, 0.6, 0.6), Vector3(rad_to_deg(TILT), 0, 0))
	b.box(Boots.WOOD, Vector3(0.5, 0.05, 2.7), t, 0.01)
	for x: float in [-0.26, 0.26]:
		b.box(Boots.DARK_WOOD, Vector3(0.05, 0.2, 2.7), t.translated_local(Vector3(x, 0.06, 0)), 0.01)
		b.box_on(Boots.DARK_WOOD, Vector3(0.09, 1.0, 0.09), Vector3(x * 0.9, 0, -0.55), Vector3.ZERO, 0.01)
		b.box_on(Boots.DARK_WOOD, Vector3(0.09, 0.52, 0.09), Vector3(x * 0.9, 0, 0.75), Vector3.ZERO, 0.01)
	# The board, its front to whoever comes over the raft: a striped print, and the number under it.
	b.box_on(Boots.DARK_WOOD, Vector3(0.09, 1.9, 0.09), Vector3(-0.62, 0, -0.58), Vector3.ZERO, 0.01)
	b.box("paint:" + Boots.CREAM, Vector3(0.52, 0.86, 0.05), KitMesh.xf(Vector3(-0.62, 1.45, -0.63)), 0.012)
	Boots.print_of(b, Transform3D(Basis(Vector3.UP, PI), Vector3(-0.62, 1.66, -0.655)) * Boots.on_board(Vector3.ZERO), true, Boots.RED, 0.95)


## Where a boot is, `t` 0 (at the top) to 1 (at the end of the slide) to 2 (far out). A left one goes to the left.
func _way(t: float) -> Transform3D:
	if t <= 1.0:
		return Transform3D(Basis(Vector3.RIGHT, TILT), Vector3(0, lerpf(1.13, 0.2, t), lerpf(-0.55, 1.9, t)))
	var u: float = t - 1.0
	return Transform3D(Basis(Vector3.UP, u * 1.5) * Basis(Vector3.RIGHT, 0.14 * sin(u * 26.0)),
		Vector3(4.0 * u * u, lerpf(0.2, WATER_Y - 0.16 + 0.05 * sin(u * 21.0), minf(u * 10.0, 1.0)), 1.9 + 9.0 * u))


## Down the slide; then it drifts off by itself, and the next one may go.
func _launch() -> void:
	var boot: Node3D = add(Boots.node(true, Boots.RED, Boots.SIZE, true), _way(0.0))
	await grow(boot, 0.25).finished
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void: boot.transform = _way(t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sound("whoosh", 1.2, -12.0)
	await tw.finished
	_float_off(boot)


func _float_off(boot: Node3D) -> void:
	sound("pop", 0.6)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void: boot.transform = _way(t), 1.0, 2.0, 9.0)
	tw.tween_property(boot, "scale", Vector3.ONE * 0.05, 0.6)
	tw.tween_callback(boot.queue_free)


func play() -> void:
	busy = true
	var total := sent()
	state()["sent"] = total
	for i: int in FIRST:
		_count.text = str(total - FIRST + i + 1)
		await _launch()
		await wait(0.5)
	busy = false


func _send() -> void:
	state()["sent"] = sent() + 1
	_count.text = str(sent())
	await _launch()
