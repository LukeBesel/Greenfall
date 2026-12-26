extends CleanMark
## What Tidewell's marks share. Not a mark itself (it has no row in marks.json). Together they tell one small story:
## the sea sorts lost boots. A left one bends the other way, so wind and water take it to the other side. Round the
## first bases only left ones come ashore, far out only right ones, until somebody carries them together. Some of
## the early places fill up later: they ask seen().
##
## Everything a mark puts up stands under one node at `place` (add(), build(), pivot()): x to the side, y up, z
## to its front, in metres.

const Boots := preload("res://planet/planets/tidewell/marks/boot_props.gd")

var place: Transform3D     # worked out in plan()
var busy: bool = false     # its moment or its toy is on: the next press waits
var _root: Node3D
var _anchor: Node3D


func stand_point() -> Variant:
	return place.origin


# --- Where ------------------------------------------------------------------------------------------

## The deck a mark stands on, in the base's frame. Sandbars carry nobody and trash floats over them: a deck is
## solid, and nothing drifts there. The numbers are those of planet/planets/tidewell/sites.gd.
func deck() -> Transform3D:
	match site():
		0:  # Saltpan Landing: the yard on stilts
			return Transform3D(Basis(Vector3.UP, 0.6), Vector3(-21, 0, -13))
		1, 7:  # the quays of North Quay and the Old Ferry Dock
			return Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO)
		3, 10:  # the rocket's raft at the Ore Barge and the Sunk Pier
			return Transform3D(Basis(Vector3.UP, 0.7), Basis(Vector3.UP, 0.7) * Vector3(16.5, 0, -4))
		4, 8:  # the radio mast's raft at the two reefs
			return _moored(Vector3(17, 0, 18))
		5, 9:  # the lighthouse's raft at Bell Moorings and Tern Rocks
			return _moored(Vector3(4, 0, 30))
	return Transform3D.IDENTITY


func _moored(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-at.x, -at.z)), at)


## A place on that deck, its front turned by `yaw`.
func on_deck(x: float, z: float, yaw: float = 0.0) -> Transform3D:
	var d: Transform3D = deck()
	var p: Vector3 = d * Vector3(x, 0.0, z)
	return on_ground(p.x, p.z, atan2(d.basis.z.x, d.basis.z.z) + yaw)


## Another mark of the story has been there for Lumi to see.
func seen(other: String) -> bool:
	return other in (CleanMarks.st().get("seen", []) as Array)


# --- Building ---------------------------------------------------------------------------------------

func add(n: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Node3D:
	if _root == null:
		_root = put(Node3D.new(), place)
	_root.add_child(n)
	n.transform = xf
	return n


## What never moves, as one mesh.
func build(fill: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(absi(id.hash()) % 9973 + 1, {}, "restored")
	fill.call(b)
	var n: MeshInstance3D = KitMesh.instance(b, "restored", true)
	n.visibility_range_end = Boots.FAR_M
	add(n)
	return n


## A node to turn and move, its own rest being zero: what hangs in it goes under it.
func pivot(at: Vector3, yaw: float = 0.0) -> Node3D:
	var holder: Node3D = add(Node3D.new(), Transform3D(Basis(Vector3.UP, yaw), at))
	var n := Node3D.new()
	holder.add_child(n)
	return n


func hang(n: Node3D, under: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Node3D:
	under.add_child(n)
	n.transform = xf
	return n


## A small thing to do there, as often as one likes. state()["used"] counts.
func toy(words: String, run: Callable, at: Vector3 = Vector3.ZERO) -> Node3D:
	var go := func() -> void:
		if busy or not seen(id):
			return
		busy = true
		state()["used"] = used() + 1
		await run.call()
		busy = false
	# A callable reads the current binding, even if Lumi switched to mouse or pad here.
	var prompt := func() -> String:
		return "" if busy or not seen(id) else words % Settings.glyph("interact")
	_anchor = use_at(place.translated_local(at), prompt, go)
	_anchor.visible = seen(id)
	return _anchor


## An empty prompt alone still takes the player's click away from nearby work.
func tend(_lumi: Vector3) -> void:
	if is_instance_valid(_anchor) and not _anchor.visible and seen(id):
		_anchor.show()


func used() -> int:
	return int(state().get("used", 0))


# --- Moving -----------------------------------------------------------------------------------------

func wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


func sound(what: String, pitch: float = 1.0, db: float = -6.0) -> void:
	Audio.play_at(what, place.origin, pitch, db)


func hop(n: Node3D, high: float = 0.25, s: float = 0.36) -> Tween:
	var y: float = n.position.y
	var tw: Tween = create_tween()
	tw.tween_property(n, "position:y", y + high, s * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position:y", y, s * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tw


## Comes down from `high` metres above its place and gives a little when it lands.
func fall(n: Node3D, high: float = 1.2, s: float = 0.5) -> void:
	var y: float = n.position.y
	n.position.y = y + high
	n.scale = Vector3.ONE * 0.05
	n.show()
	var tw: Tween = create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, s * 0.4)
	tw.tween_property(n, "position:y", y, s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "scale", Vector3(1.035, 0.95, 1.035), 0.07)
	tw.tween_property(n, "scale", Vector3.ONE, 0.16)
	await tw.finished


func grow(n: Node3D, s: float = 0.6) -> Tween:
	n.scale = Vector3.ONE * 0.05
	n.show()
	var tw: Tween = create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, s).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw


## A few drops of sea out of a boot.
func drip(from: Vector3, n: int = 3, down: float = 0.9) -> void:
	for i: int in n:
		var d: MeshInstance3D = Boots.drop()
		add(d, Transform3D(Basis(), from + Vector3((i - 1) * 0.08, 0.0, 0.03 * i)))
		d.hide()
		var tw: Tween = create_tween()
		tw.tween_interval(0.12 * i + 0.01)
		tw.tween_callback(d.show)
		tw.tween_property(d, "position:y", from.y - down, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(d.queue_free)


## tools/mark_preview.gd: go there, press, look again.
func demo(p: Node) -> void:
	await p.go(place.origin, 2.0)
	p.check("there is something to do: %s" % p.prompt(), p.prompt() != "")
	await p.press()
	p.check("it was done", used() > 0)
	await p.wait(1.0)
	await p.picture()
	await p.wait(3.0)
	await p.picture()
