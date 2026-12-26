extends Node3D
## One favour of the islands (fun_favours.gd makes it when Lumi is on its island and it was asked for,
## and frees it when he leaves). A play keeps its state in st(), JSON-safe, and writes each step down
## the moment it is taken: he may leave at any second, also in the middle of lay_out(), and finds it as
## it was. When is_done() it only puts up what stays for good.

const Fun := preload("res://planet/planets/tidewell/fun.gd")
const Props := preload("res://planet/planets/tidewell/fun_favours_props.gd")
const CARRY_UP_M: float = 1.25

var host: Node3D  # fun_favours.gd
var fun: Fun
var id: String = ""
var site: int = -1
var cfg: Dictionary = {}
var at := Vector3.ZERO    # its place, saved by the host
var lumi: Patch
var stands: bool = false  # set by the host: all of it is up
var _load: Node3D


func st() -> Dictionary:
	return host.call("state_of", id)


func is_done() -> bool:
	return bool(st().get("done", false))


## Puts up what stands there, with an await between big steps.
func lay_out() -> void:
	pass


## False after lay_out() when a part of it found no room. The host then looks for another place.
func has_room() -> bool:
	return true


## The keys in st() that only hold for this place: the host drops them when it needs another one.
func place_keys() -> Array[String]:
	return []


## Something moves by itself for some seconds (the horn plays, a pile falls): no other small surprise
## begins meanwhile and nobody chats. It must end by itself.
func moment() -> bool:
	return false


## About twice a second.
func poll(_dt: float) -> void:
	pass


## Plays it from where it stands to the end, for tools/tw_fun_preview.gd.
func demo(_p: Node) -> void:
	pass


## A few steps of it, and whether they are still there after a flight or a load.
func half(_p: Node) -> void:
	pass


func half_ok() -> bool:
	return true


func _exit_tree() -> void:
	drop()


# --- Places -----------------------------------------------------------------------------------------

## Upright at a point, +Z toward another.
static func facing(p: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = p.normalized()
	var ahead: Vector3 = (toward - p).slide(up)
	if ahead.length() < 0.05:
		ahead = SphereGrid.frame(up).z
	ahead = ahead.normalized()
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), p)


func ground(p: Vector3) -> Vector3:
	return (fun.get("field") as SphereField).terrain.ground(p.normalized())


## A point on the ground x to the right and z to the front of a frame, turned as the frame is.
func beside(xf: Transform3D, x: float, z: float, turn: float = 0.0) -> Transform3D:
	var p: Vector3 = ground(xf * Vector3(x, 0, z))
	return facing(p, p + (xf.basis * Basis(Vector3.UP, turn)).z)


## Dry, open ground that Lumi can stand on.
func is_open(p: Vector3) -> bool:
	return bool(host.call("open_ground", p))


func put(n: Node3D, xf: Transform3D) -> Node3D:
	add_child(n)
	n.global_transform = xf
	return n


func anchor(xf: Transform3D) -> Node3D:
	return put(Node3D.new(), xf)


func flat_m(a: Vector3, b: Vector3) -> float:
	return (a - b).slide(b.normalized()).length()


# --- Interaction and what Lumi carries ------------------------------------------------------------------------

## An interactable. words() is the text after the prompt glyph. Until the favour is done it comes before a
## bale lying there. Afterwards it is only to be looked at, and the bale comes first.
func usable(n: Node3D, reach_m: float, words: Callable, on_use: Callable, open: Callable = Callable()) -> void:
	var use := func() -> void:
		host.call("touch", id)
		on_use.call()
	var can := func() -> bool: return stands and not bool(host.call("elsewhere")) and (not open.is_valid() or bool(open.call()))
	fun.usable(n, reach_m, words, use, can, func() -> bool: return not is_done())


func carry(n: Node3D, up_m: float = CARRY_UP_M) -> void:
	drop()
	_load = n
	lumi.add_child(n)
	n.position = Vector3(0, up_m, 0)


func drop() -> void:
	if is_instance_valid(_load):
		_load.queue_free()
	_load = null


func carries() -> bool:
	return is_instance_valid(_load)


## A race, a boat or a film has Lumi now: what he carries is back where it lay.
func put_away() -> void:
	drop()


# --- Sounds ------------------------------------------------------------------------------------------

## The first of these names that the game has.
static func sound(names: Array, pitch: float = 1.0, db: float = 0.0, jitter: float = 0.03) -> void:
	for n: String in names:
		if Audio.has_sound(n):
			Audio.play(n, pitch, db, jitter)
			return


## A note exactly at its pitch: always the same take, no spread. It comes from the place of `from`.
func tone(names: Array, pitch: float, db: float, from: Node3D) -> void:
	for n: String in names:
		var takes: Array = Audio.streams_of(n)
		if takes.is_empty():
			continue
		var q := AudioStreamPlayer3D.new()
		q.stream = takes[0]
		q.pitch_scale = pitch
		q.volume_db = db
		q.unit_size = 7.0
		q.max_distance = 90.0
		q.bus = SoundCfg.bus_of(n)
		from.add_child(q)
		q.finished.connect(q.queue_free)
		q.play()
		return


## After so many seconds, unless the play is gone by then.
func later(s: float, what: Callable) -> void:
	create_tween().tween_callback(what).set_delay(s)


## Juno thinks aloud: a hint. The same words on the message line when a chat has no room.
func hint(name_: String, text: String) -> void:
	if not fun.chat("favour_" + name_, [{"juno": text}]):
		fun.note(text)
