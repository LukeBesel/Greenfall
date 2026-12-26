class_name BotSpeech
extends ThoughtBubble
## What a robot says when Lumi stands by it (CrewTalk.look_text), in a small bubble over that robot
## or at its side: never over the robot, and never over Lumi. (It was drawn on the key prompt's line,
## in the middle of the picture, across the robot itself.)
## planet/orbit/orbit_crews.gd speak() calls tell() every frame it is true; it goes by itself.

const HOLD_S: float = 0.2
const LUMI_M := Vector2(0.75, 1.75)  # half his width and his height, with a little air
const GAP: float = 18.0  # px between the robot and its bubble
const KEEP_TOP: float = 0.27  # the share of the screen the counters, their note and the goal card use
const KEEP_BOTTOM: float = 0.2

var _bot: SphereBot
var _lumi: Node3D
var _top: float = 1.0
var _left: float = 0.0


func tell(line: String, bot: SphereBot, lumi: Node3D) -> void:
	if BotCharacter.story_busy(lumi):
		_cut()
		return
	_left = HOLD_S
	_lumi = lumi
	if _on and _bot == bot and _label.text == line:
		return
	if _bot != bot:
		_bot = bot
		_top = BotBadge.top_of(bot) + 0.55  # over its lamp and "!"
	if _on:  # the same talk goes on with another line: no new fade
		_of = bot
		_label.text = line
		_restyle()
		_place()
	else:
		show_line(line, "robot", bot)


func _restyle() -> void:
	super()
	_label.add_theme_color_override("font_color", Color.WHITE)
	_glass.light = BotBadge.AMBER


## A film can start during HOLD_S or even after hide_line() has begun its fade.
func _cut() -> void:
	if _fade:
		_fade.kill()
		_fade = null
		_glass.modulate.a = 0.0
	_left = 0.0
	_on = false
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_bot) or not is_instance_valid(_lumi) or BotCharacter.story_busy(_lumi):
		_cut()
		return
	_left -= delta
	if _left <= 0.0:
		hide_line()
	_place()


## The bubble's corner: over the robot, else beside it, else over it higher up. `bot` and `lumi` are
## their boxes on the screen. Pure (tested).
static func spot(bot: Rect2, lumi: Rect2, box: Vector2, view: Vector2) -> Vector2:
	var area := Rect2(MARGIN, view.y * KEEP_TOP, view.x - MARGIN * 2.0, view.y * (1.0 - KEEP_TOP - KEEP_BOTTOM))
	var mid: Vector2 = bot.get_center()
	var away: float = -1.0 if mid.x < lumi.get_center().x else 1.0  # the side Lumi is not on
	var over: float = bot.position.y - GAP - box.y
	var tries: Array[Vector2] = [Vector2(mid.x - box.x * 0.5, over),
		Vector2(mid.x - box.x * (0.85 if away < 0.0 else 0.15), over)]
	for side: float in [away, -away]:
		tries.append(Vector2(bot.end.x + GAP if side > 0.0 else bot.position.x - GAP - box.x, mid.y - box.y * 0.5))
	tries.append(Vector2(mid.x - box.x * 0.5, minf(over, lumi.position.y - GAP - box.y)))
	for at: Vector2 in tries:
		var held := Vector2(clampf(at.x, area.position.x, maxf(area.position.x, area.end.x - box.x)), clampf(at.y, area.position.y, maxf(area.position.y, area.end.y - box.y)))
		var r := Rect2(held, box)
		if not r.intersects(lumi) and not r.intersects(bot):
			return held
	return Vector2(-1.0, -1.0)  # no room: better silent than over them


func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(_bot) or not _bot.is_inside_tree() or not is_instance_valid(_lumi) \
			or cam.is_position_behind(_bot.global_position) or cam.is_position_behind(_lumi.global_position):
		_glass.visible = false
		return
	var body: Rect2 = _on_screen(cam, _bot, Vector2(0.6, _top))
	var at: Vector2 = spot(body, _on_screen(cam, _lumi, LUMI_M), _glass.size, _glass.get_viewport_rect().size)
	_glass.visible = at.x >= 0.0
	if not _glass.visible:
		return
	_glass.position = at.round()
	var tip: Vector2 = (Vector2(body.get_center().x, clampf(at.y + _glass.size.y * 0.5, body.position.y, body.end.y)) - _glass.position).round()
	if tip != _glass.tip:
		_glass.tip = tip
		_glass.queue_redraw()


## The box on the screen of a body standing at `n`: `half` is half its width and its height, in metres.
static func _on_screen(cam: Camera3D, n: Node3D, half: Vector2) -> Rect2:
	var up: Vector3 = n.global_basis.y.normalized()
	var side: Vector3 = cam.global_basis.x * half.x
	var r := Rect2(cam.unproject_position(n.global_position), Vector2.ZERO)
	for p: Vector3 in [side, -side, up * half.y + side, up * half.y - side]:
		r = r.expand(cam.unproject_position(n.global_position + p))
	return r
