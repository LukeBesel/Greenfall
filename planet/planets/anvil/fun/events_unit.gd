extends Node3D
## One small event of Anvil's bases (events.gd starts it). Everything a scheduler needs:
##   can_start(site)   whether it fits this base and hour
##   place(kept)       finds its ground, or takes it from what a save kept: a Transform3D, or null
##   start()           it is in the tree at that place: begin
##   finished(handled) once, when it is over; what is left lies about until nobody looks
##   resume_data()     what a save keeps of it: the same place, from the start
## Dev: demo() plays it as a player would and returns what failed.

signal finished(handled: bool)

const Props := preload("res://planet/planets/anvil/fun/events_props.gd")

var id: String = ""
var part: FunPart  # events.gd: find ground, sounds
var fun: AnvilFun
var world: Node
var site: int = -1
var cfg: Dictionary = {}  # its block in data/planets/anvil/fun/events.json
var resumed: bool = false
var over: bool = false
var handled: bool = false


func can_start(_site: int) -> bool:
	return true


## Open ground a few steps from Lumi, where the camera looks if there is room.
func place(kept: Dictionary) -> Variant:
	var spot: Vector3 = _kept_point(kept, "at")
	if spot == Vector3.ZERO:
		var want: Array = cfg.get("away_m", [9.0, 20.0])
		spot = await part.call("open_spot", float(want[0]), float(want[1]), float(cfg.get("room_m", 1.5)))
	if spot == Vector3.ZERO:
		return null
	fun.make_room(spot, float(cfg.get("room_m", 1.5)) + 1.0)
	return AnvilFun.stand(spot, fun.lumi().global_position)


func start() -> void:
	pass


func resume_data() -> Dictionary:
	var p: Vector3 = global_position
	return {"at": [p.x, p.y, p.z]}


## Where its things lie once it is over: they go when none of these is in the picture.
func leftovers() -> Array[Vector3]:
	return [global_position]


func demo(_snap: Callable) -> Array[String]:
	return []


## Over. handled: Lumi took part.
func end(took_part: bool) -> void:
	if over:
		return
	over = true
	handled = took_part
	finished.emit(took_part)


# --- Small things the events share ---------------------------------------------------------------

static func _kept_point(kept: Dictionary, key: String) -> Vector3:
	var v: Array = kept.get(key, [])
	return Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector3.ZERO


func up() -> Vector3:
	return global_position.normalized()


## Metres along the ground from Lumi to a point.
func lumi_m(to: Vector3) -> float:
	return OrbitUp.ground_dist(fun.lumi().global_position, to)


func note(key: String, unasked: bool = false) -> void:
	if cfg.has(key):
		fun.say(tr(str(cfg[key])), unasked)


## An exchange between the two. answer: Lumi set it off, so it need not keep the pause between
## remarks nobody asked for; it only waits until the message bar is free.
func talk(key: String, answer: bool = false) -> void:
	part.call("speak", cfg.get(key, []), answer)


func sound(own: String, stand_in: String, from: Vector3, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play_at(own if Audio.has_sound(own) else stand_in, from, 1.0 if Audio.has_sound(own) else pitch, db, 0.03, "", 14.0, 90.0)


## Semitones up from a sound's own pitch.
static func semi(steps: float) -> float:
	return pow(2.0, steps / 12.0)


## A few Parts, flying to the counter from where they were found.
func pay(from: Vector3) -> void:
	var n: int = int(cfg.get("parts", 0))
	if n <= 0:
		return
	GameState.add_currency("parts", BigNum.from_float(n))
	CoinFlight.fly_parts(from, n)
	Audio.play("ding", 1.15, -8.0)


## Solid for Lumi: a box in this node's own space.
func solid(center: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = PropColliders.body(self, "Solid%d" % get_child_count())
	PropColliders.add_box(body, global_transform * Transform3D(Basis(), center), size)
	return body


func wait(s: float) -> Signal:
	return get_tree().create_timer(s, false).timeout


## Dev: puts Lumi beside a point and gives the world a moment to notice.
func go_to(at: Vector3, off_m: float = 1.4) -> void:
	var him: Patch = fun.lumi()
	var side: Vector3 = (him.global_position - at).slide(at.normalized())
	side = side.normalized() if side.length() > 0.2 else global_basis.x
	him.place_on_sphere(at + side * off_m, -side)
	await wait(0.5)


## Dev: a camera of our own on the event, for one picture.
func shoot(snap: Callable, nm: String, eye: Vector3, look: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	var before: Camera3D = get_viewport().get_camera_3d()
	cam.global_position = global_transform * eye
	cam.look_at(global_transform * look, up())
	cam.make_current()
	await snap.call(nm)
	if is_instance_valid(before):
		before.make_current()
	cam.queue_free()


func pressed_e() -> bool:
	var things: Interactables = world.get("interactables") as Interactables
	return things.try_use(fun.lumi().global_position)
