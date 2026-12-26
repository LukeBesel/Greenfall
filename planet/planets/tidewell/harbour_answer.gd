extends Node3D
## The end of Tidewell's story: Lumi answers the harbour radio from the home base's signal tower.
## The card's last step (route.json tw_answer, a flag step with "at": "tower") puts the marker on the
## tower. This node gives the tower one more thing to do with E while the story stands on that step:
## rings of light climb the mast, a light answers for every island awake, and WREN says
## story.json "answer".

const STEP: String = "tw_answer"
const FLAG: String = "tw_harbour_answered"
const PULSES: int = 3
const PULSE_S: float = 0.9
## A light answers for every island awake: how far off and how high it hangs (metres), and how far to
## each side of the mast (radians).
const REPLY_SPREAD: float = 0.42
const REPLY_M: float = 230.0
const REPLY_UP_M: float = 42.0
const REPLY_GAP_S: float = 0.45
const REPLY_HOLD_S: float = 12.0
const REPLY_GLOW := Color(3.2, 0.95, 0.22)

## Unit direction of each base from the planet's centre, by site (the hook's ctx.hubs).
var hubs: Array[Vector3] = []

var _wait: float = 0.0
var _tower: SignalTower
var _sending: bool = false


func _init() -> void:
	name = "HarbourAnswer"


## The tower is built after the land and can be replaced with the yard, so look again now and then.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	if GameState.flags.get(FLAG, false):
		set_process(false)
		return
	if is_instance_valid(_tower):
		return
	var world: Node = get_parent()
	var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
	var use: Interactables = world.get("interactables") as Interactables
	if tower != null and use != null:
		_tower = tower
		use.mark_build(use.register(tower, 2.2, _prompt, answer, open), true)  # E before a bale lying there


## Whether the story has come to the reply. The saved step decides, not what the card shows: a trip
## home or a side base can hold the card for a while.
func open() -> bool:
	if GameState.flags.get(FLAG, false):
		return false
	var steps: Objectives = get_parent().get("objectives") as Objectives
	return steps != null and steps.step < steps.chain.size() and steps.chain[steps.step].get("id") == STEP


func _prompt() -> String:
	return "" if _sending else tr("%s   answer the harbour radio") % "E"


## The camera steps back and looks out to sea: light climbs the mast, the islands answer one by one
## and WREN has the last word (story/cine.gd: Esc skips it). The flag comes with the end: a quit on
## the way leaves the reply still to be given.
func answer() -> void:
	if _sending or not open():
		return
	_sending = true
	var world: Node = get_parent()
	var story: Dictionary = StoryArc.block(Homeward.planet_index("tidewell"))
	var from: Transform3D = _tower.global_transform.orthonormalized()
	var up: Vector3 = from.origin.normalized()
	var out: Vector3 = _seaward(from.origin, up)
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	_frame(film.cam, from.origin, up, out)
	await _show(film, from, up, out, story.get("answer", []))
	_sending = false
	GameState.flags[FLAG] = true
	EventBus.toast.emit(tr(str(story.get("answer_toast", ""))), "reward")
	film.end()


## From the middle of the home yard out past the tower.
func _seaward(at: Vector3, up: Vector3) -> Vector3:
	var out: Vector3 = (at.normalized() - hubs[0]).slide(up) if not hubs.is_empty() else Vector3.ZERO
	return out.normalized() if out.length() > 0.0001 else up.cross(Vector3.RIGHT).normalized()


## Behind and above the yard's edge, the whole mast on the left third, then a slow move in.
func _frame(cam: Camera3D, at: Vector3, up: Vector3, out: Vector3) -> void:
	var side: Vector3 = out.cross(up).normalized()
	cam.fov = 60.0
	cam.global_position = at - out * 19.0 + side * 5.0 + up * 5.5
	cam.look_at(at + out * 40.0 + side * 9.0 + up * 5.0, up)
	if not Settings.reduced_motion:
		cam.create_tween().tween_property(cam, "global_position", cam.global_position + out * 3.0 + up * 0.8, 16.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show(film: Cine, from: Transform3D, up: Vector3, out: Vector3, lines: Array) -> void:
	Audio.play("beep", 0.8, -6.0)
	if await film.hold(0.8):
		return
	for i: int in PULSES:
		_climb(from)
		Audio.play("chime", 0.8 + i * 0.12, -6.0)
		if await film.hold(PULSE_S):
			return
	Vfx.burst("sparkle", from.origin + up * _mast_m(), SignalTower.GLOW, 2.0)
	var n: int = replying().size()
	for i: int in n:
		if i == 1 and not lines.is_empty():
			film.wren(tr(str(lines[0])))
		# One after the other from the left, all inside the picture.
		var turn: float = lerpf(REPLY_SPREAD, -REPLY_SPREAD * 1.4, (i + 0.5) / n) + 0.035 * sin(i * 5.1)
		_reply(from.origin, out.rotated(up, turn), 1.0 + 0.45 * sin(i * 2.4))
		Audio.play("ding", 0.7 + i * 0.06, -9.0)
		if await film.hold(REPLY_GAP_S):
			return
	if await film.hold(2.0):
		return
	for k: int in range(1, lines.size()):
		film.wren(tr(str(lines[k])))
		if k == lines.size() - 1:
			Audio.play("fanfare", 1.0, -8.0)
		if await film.hold(4.2):
			return


## The bases that answer: every one awake but the home base, whose tower asks.
func replying() -> Array[int]:
	var out: Array[int] = []
	for site: int in range(1, hubs.size()):
		if HubPlan.woken(site):
			out.append(site)
	return out


func _mast_m() -> float:
	return YardModels.TIP_Y[clampi(SignalTower.tier(), 1, YardModels.TIP_Y.size()) - 1]


## One ring of light from the tower's foot to its tip, where it opens and fades.
func _climb(at: Transform3D) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _light_mat(Color(0.35, 1.5, 1.8, 0.9))
	ring.material_override = mat
	add_child(ring)
	ring.global_transform = at.orthonormalized()
	var up: Vector3 = ring.global_basis.y
	ring.scale = Vector3(1.5, 1.5, 1.5)
	ring.global_position += up * 0.3
	var t: Tween = ring.create_tween()
	t.tween_property(ring, "global_position", ring.global_position + up * _mast_m(), 0.8).set_trans(Tween.TRANS_SINE)
	t.tween_property(ring, "scale", Vector3(6.0, 0.8, 6.0), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.4)
	t.tween_callback(ring.queue_free)


## A signal light goes up over the sea (`far`: 0.55 near and low to 1.45 far and high), hangs there and fades.
func _reply(from: Vector3, way: Vector3, far: float) -> void:
	var up: Vector3 = from.normalized()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 26.0
	var flare := MeshInstance3D.new()
	flare.mesh = quad
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _light_mat(REPLY_GLOW)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _soft_dot()
	flare.material_override = mat
	add_child(flare)
	flare.global_position = (from + way * REPLY_M * lerpf(1.0, far, 0.6)).normalized() * from.length()  # on the sea there
	var t: Tween = flare.create_tween()
	t.tween_property(flare, "global_position", flare.global_position + up * REPLY_UP_M * far, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(REPLY_HOLD_S)
	t.tween_property(mat, "albedo_color:a", 0.0, 3.0)
	t.tween_callback(flare.queue_free)


## Mixed, not added: an added light is lost against a bright sky.
func _light_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.albedo_color = col
	return mat


func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.16, 0.3, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
