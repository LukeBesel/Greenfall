class_name BotSign
extends MeshInstance3D
## The dot over a robot's head: a small lens of smoky glass in a thin ring (Lucas's pick of three, 26 Dec 2026:
## "I lean towards the new dots"). Its colour and the shape of the light in it say what type of bot this is, and
## stay the same whatever the bot does. Only when the bot needs the player it turns into a "!".
## Nothing flashes: at work the ring opens into three arcs that turn slowly, a waiting bot's light is low, and
## every change is a soft one.

const SHADER := preload("res://robots/sphere/bot_sign.gdshader")
const DOT_M := 0.36
const HELP_M := 1.7     # a "!" is this much larger
const HELP_UP := 0.13    # and this much higher, clear of the pips below it
const TURN := 0.7       # rad/s of the ring at work
const SOFT := 5.0       # how quickly it changes
const PROBLEM := Color(1.0, 0.47, 0.22)
## The light in the lens for each type of job (the shader's `heart`), so no type is told by colour alone.
const HEART := {"clean": 0, "haul": 1, "find": 2, "plant": 3, "water": 4, "skim": 5, "any": 6}

var tint := Color.WHITE
var _mat: ShaderMaterial
var _turn := 0.0
## What each value of the shader is now, and where it goes.
var _now := {"open": 0.0, "level": 0.0, "core": 0.0, "mark": 0.0}
var _to := {"open": 0.0, "level": 0.5, "core": 0.4, "mark": 0.0}


func _init() -> void:
	name = "Lamp"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * DOT_M
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material_override = _mat


## `job`: the type's own ("any" for a Multibot). `color` as the player's eyes need it.
func show_as(job: String, state: int, color: Color) -> void:
	tint = color
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("heart", int(HEART.get(job, 0)))
	var rests: bool = state == CrewTalk.IDLE
	_to["mark"] = 1.0 if state == CrewTalk.HELP else 0.0
	_to["open"] = 1.0 if state == CrewTalk.WORK else 0.0
	_to["core"] = 0.65 if rests else 1.0
	_to["level"] = 0.7 if rests else (1.0 if state != CrewTalk.MOVE else 0.75)


## One step of its slow change. `delta` large: at once.
func step(delta: float) -> void:
	var k := 1.0 - exp(-SOFT * delta)
	for key: String in _now:
		var v: float = lerpf(_now[key], _to[key], k)
		if absf(v - float(_to[key])) < 0.004:
			v = _to[key]
		if v != float(_now[key]):
			_now[key] = v
			_mat.set_shader_parameter(key, v)
	scale = Vector3.ONE * lerpf(1.0, HELP_M, _now["mark"])
	position.y = BotBadge.LAMP_UP + HELP_UP * float(_now["mark"])
	if float(_now["open"]) > 0.0 and not Settings.reduced_motion:
		_turn = fmod(_turn + TURN * float(_now["open"]) * delta, TAU)
		_mat.set_shader_parameter("turn", _turn)
