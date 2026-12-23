extends Node
## [moments] Back on a planet whose robots cleaned more of it while he was away: once he has climbed
## out of the ship Lumi looks round at it, over one shoulder and the other, with happy eyes and a
## small two-note hum. It is only his standing still (player/lumi_idle.gd) told where to look, so the
## first step or key ends it. No words: the game's own line says what the robots did.

const FIRST_S: float = 1.5
const SECOND_S: float = 1.7
const HAPPY_S: float = 6.0
## Longest wait for the climb out of the ship.
const OUT_MAX_S: float = 5.0

var so: SliceOrbit
var _model: PatchModel
var _was_happy: float = 0.5


static func play(p_so: SliceOrbit) -> Node:
	var g: Node = (load("res://story/finish/moment_glad.gd") as GDScript).new()
	g.name = "MomentGlad"
	g.set("so", p_so)
	p_so.w.add_child(g)
	return g


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var lumi: Patch = so.w.get("patch") as Patch if is_instance_valid(so) and is_instance_valid(so.w) else null
	if lumi == null or not (lumi.model is PatchModel):
		queue_free()
		return
	var hop: HubHop = so.sites.hop if so.sites else null
	var waited: float = 0.0
	while hop and hop._out_tw and waited < OUT_MAX_S:
		await _frame()
		waited += get_process_delta_time()
	_model = lumi.model
	_was_happy = _model._happy_target
	_model.set_happy(0.9)
	_model.sing_to_seeds(false)
	if not Settings.reduced_motion:
		await _look(lumi, 0.95, FIRST_S)
		await _look(lumi, -0.95, SECOND_S)
	var t: float = 0.0
	while t < HAPPY_S:
		await _frame()
		t += get_process_delta_time()
	queue_free()


## Ends with this node: a wait on the tree would wake a script that is gone.
signal frame
func _process(_delta: float) -> void:
	frame.emit()


func _frame() -> void:
	await frame


## Gives his idle gaze a far point to one side, as if he had stood here for a moment already.
func _look(lumi: Patch, side: float, secs: float) -> void:
	var idle: LumiIdle = lumi.idle_life
	if idle.busy:
		return
	var xf: Transform3D = lumi.model.global_transform
	lumi._idle_time = maxf(lumi._idle_time, LumiIdle.ATTEND_FROM + 0.1)
	idle.target = {"kind": "glance", "id": "glad", "at": xf * Vector3(-sin(side) * 14.0, 1.6, -cos(side) * 14.0)}
	idle._look_until = lumi._idle_time + secs
	idle._body_hold = LumiIdle.BODY_DELAY
	var t: float = 0.0
	while t < secs:
		await _frame()
		t += get_process_delta_time()


func _exit_tree() -> void:
	if is_instance_valid(_model):
		_model.set_happy(_was_happy)
