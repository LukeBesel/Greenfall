extends "res://planet/planets/anvil/fun/events_unit.gd"
## The works' weather balloon comes down with its report, forty years late. Read it, and it goes back
## up to go on measuring. Unread, it goes back up all the same.

var _ball: Node3D
var _t: float = 0.0
var _state: String = "down"  # down, wait, up


func start() -> void:
	_ball = Props.balloon()
	add_child(_ball)
	_pose()
	part.on_use(self, 2.2, func() -> String: return tr(str(cfg["prompt"])), _read, func() -> bool: return _state == "wait")
	sound("an_fun_balloon", "tidewell_still", global_position, 1.0, -8.0)
	talk("hello")


## How high it is and how far off to the side, from how far down it has come.
func _pose() -> void:
	var k: float = 1.0
	if _state == "down":
		k = ease(clampf(_t / float(cfg["fall_s"]), 0.0, 1.0), 0.6)
	elif _state == "up":
		k = 1.0 - pow(clampf(_t / float(cfg["rise_s"]), 0.0, 1.0), 1.8)
	_ball.position = Vector3(-9.0, float(cfg["high_m"]), -6.0) * (1.0 - k)
	_ball.rotation.y = _t * 0.12
	var bag: Node3D = _ball.get_node("Bag")
	bag.position.x = 0.12 * sin(_t * 0.8)
	bag.rotation.z = -0.05 * sin(_t * 0.8)


func _process(delta: float) -> void:
	_t += delta
	_pose()
	match _state:
		"down":
			if _t >= float(cfg["fall_s"]):
				_state = "wait"
				_t = 0.0
				Audio.play_at("thunk", global_position, 0.9, -8.0)
				Vfx.burst("dust", global_position, Color(0.6, 0.4, 0.3, 0.5), 0.4)
		"wait":
			if _t > float(cfg["wait_s"]):
				_go_up(false)
		"up":
			if _t >= float(cfg["rise_s"]):
				_ball.visible = false
				set_process(false)
				end(handled)


func _read() -> void:
	fun.read(cfg["paper"])
	_go_up(true)


func _go_up(read_it: bool) -> void:
	_state = "up"
	_t = 0.0
	handled = read_it
	sound("an_fun_balloon", "air_out", global_position, 1.2, -8.0)
	if read_it:
		get_tree().create_timer(2.5, false).timeout.connect(talk.bind("read", true))


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	await wait(float(cfg["fall_s"]) * 0.8)
	await shoot(snap, "balloon_falls", Vector3(6.0, 1.6, 11.0), Vector3(-1.0, 4.0, 0))
	for k: int in 60:
		if _state == "wait":
			break
		await wait(0.5)
	await go_to(global_position, 1.3)
	await shoot(snap, "balloon", Vector3(2.4, 1.8, 6.6), Vector3(0, 1.8, 0))
	if not pressed_e():
		bad.append("no report to read")
	var paper: DocumentView = world.get("doc_view") as DocumentView
	if not paper.is_open:
		bad.append("the paper did not open")
	else:
		await snap.call("balloon_report")
		paper.close_doc()
		(world.get("orbit") as Node).call("on_modal_closed")
	return bad
