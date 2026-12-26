extends Node3D
## One surprise beside a lamp road (ochre_fun_roads.gd builds it when Lumi comes near, and frees it when
## he has gone). `part` is null on the bench, where it only has to look right.

const P := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props.gd")
const Plan := preload("res://planet/planets/ochre/fun/ochre_fun_roads_plan.gd")

var part: OchreFunPart
var spot: Dictionary = {}
var i: int = 0            # which one of its row
var last: bool = false    # the end of its row: the payoff
var words := Plan.new()

var _uses: Array[Node3D] = []


## Puts the models there, as the save has them.
func make() -> void:
	pass


## About three times a second while Lumi is within 60 m. `at`: Lumi in this thing's own frame.
func near(_dt: float, _at: Vector3) -> void:
	pass


## Lumi is farther off than that: nothing of it runs each frame.
func rest() -> void:
	if is_processing():
		set_process(false)


## It is about to do something for `secs`. True: nothing else is on, and the other surprises wait for it. What it does
## by itself it does only then; what the player asked for with a key press happens anyway.
func begin(secs: float) -> bool:
	return part == null or bool(part.call("begins", get_instance_id(), secs))


## The key press for the test run: whether there is one now.
func has_use() -> bool:
	return not _uses.is_empty()


func close() -> void:
	drop_uses()
	queue_free()


# --- Tools ------------------------------------------------------------------------------------------

func add(key: String, build: Callable, xf: Transform3D = Transform3D.IDENTITY, to: Node3D = null) -> MeshInstance3D:
	var mi: MeshInstance3D = P.part(key, build)
	mi.transform = xf
	(self if to == null else to).add_child(mi)
	return mi


## A key prompt at a place in this thing's frame. `label` is a tr() text with one %s for the key.
func use(at: Vector3, label: String, on_use: Callable, radius: float = 3.2) -> void:
	if part == null:
		return
	_uses.append(part.use_at(global_transform * Transform3D(Basis.IDENTITY, at), label, on_use, radius))


func drop_uses() -> void:
	for n: Node3D in _uses:
		if is_instance_valid(n):
			part.drop_use(n)
			n.queue_free()
	_uses.clear()


## What the save knows of this thing: a whole number, 0 at first.
func got() -> int:
	return int(part.state().get(_key(), 0)) if part != null else 0


func keep(n: int) -> void:
	if part != null:
		part.state()[_key()] = n


func _key() -> String:
	return "%s%d" % [spot.get("kind", ""), i]


func lumi_at() -> Vector3:
	return to_local(part.all.land.focus.global_position) if part != null else Vector3(0, 0, 50)


## Whether the player can see this place now. Without a camera (tests) nobody looks.
func watched(at: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.is_position_in_frustum(to_global(at))


## The road's own sound if the game has it, else one it has had all along.
func sound(own: String, or_else: String, pitch: float = 1.0, db: float = -6.0, at: Vector3 = Vector3.ZERO) -> void:
	if part == null:
		return
	var has: bool = Audio.has_sound(own)
	Audio.play_at(own if has else or_else, to_global(at), pitch, db)


func solid(xf: Transform3D, size: Vector3) -> void:
	if part == null:
		return
	var b: StaticBody3D = part.solid(global_transform * xf, size)
	b.reparent(self)


func talk(key: String, beats: Array) -> void:
	if part != null:
		part.call("talk", key, beats)


func found() -> void:
	if part != null:
		part.call("found", _key())

