extends "res://planet/planets/rime/jobs/rime_job.gd"
## The Borehole: read the marks down the shaft. Lumi stands at the winder's lever by the rail (E takes it,
## E lets go) and the walking keys work the lamp: back lets it down, forward winds it up, left and right turn
## its shutter. The view goes down with it (shaft_set.gd). Five marks hang on the wall; the light has to rest
## on one before it can be read (shaft_rules.gd has all of that without the world). When the last is read
## the lamp stays down there, and what warmth is left comes up the shaft for good.

const Rules := preload("res://planet/planets/rime/jobs/shaft_rules.gd")
const ShaftSet := preload("res://planet/planets/rime/jobs/shaft_set.gd")
const DIR := "res://planet/planets/rime/jobs/"
const LEVER_M: float = 8.9  # from the middle of the shaft
const STAND_M: float = 1.35  # Lumi from the lever
const HOLE_R: float = 5.72
const HOLE_Y: float = 0.62
const LEAN_S: float = 1.5  # over the rail, before it gets dark
const DARK_S: float = 0.35
const RISE_S: float = 8.5

enum { AWAY, LEAN, DOWN, UP, END }

var rules: Rules
var mode: int = AWAY
var _o: Node3D  # the middle of the shaft; its z looks at the winder house, as the headframe does
var _stand: Node3D
var _lever: Node3D
var _wheel: Node3D
var _hole: ShaderMaterial
var _haze: ShaderMaterial
var _haze_mesh: MeshInstance3D
var _glow: OmniLight3D
var _set: ShaftSet
var _view: Camera3D  # leaning over the rail
var _view_from: Transform3D
var _view_fov: float = 60.0
var _was: Camera3D
var _dark: ColorRect
var _t: float = 0.0
var _warm: float = 0.0
var _keys_held: bool = false
var _bot: bool = false
var _lock_was: bool = false
var _wait_page: int = -1
var _end_from: float = 0.0
var _hold_shot: bool = false  # the picture stage keeps its own camera otherwise


func plan() -> Array:
	var at: Vector3 = _lever_at()
	var out: Array = []
	for k: int in int(step["count"]):
		out.append([at.x, at.y, at.z, 0])
	return out


static func _middle(b: RimeHubSite) -> Vector3:
	return RimeBases.L(b, 2.0, -23.0)


static func _way(b: RimeHubSite) -> Vector3:
	var to: Vector3 = RimeBases.G(b, -17.0, -6.0) - _middle(b)
	return Vector3(to.x, 0, to.z).normalized()


func _lever_at() -> Vector3:
	var p: Vector3 = _middle(base()) + _way(base()) * LEVER_M
	return base_point(p.x, p.z)


func lay_out() -> void:
	rules = Rules.new(step)
	rules.read_state(state(), all_done())
	var b: RimeHubSite = base()
	var way: Vector3 = _way(b)
	_o = Node3D.new()
	_o.name = "Shaft"
	add_child(_o)
	_o.global_transform = b.global_transform * Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), _middle(b))
	make_room(_lever_at(), 3.2)
	_build_hole()
	if not await _base_frame():
		return
	_build_stand()
	_warm = 1.0 if all_done() else 0.0
	_show_warm()
	usable(_stand, 2.5, _words, _use, _can)


# --- What stands there -----------------------------------------------------------------------------

## The base's snow runs on under the headframe; this lid over it looks like the way down.
func _build_hole() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = HOLE_R
	disc.bottom_radius = HOLE_R
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	disc.cap_bottom = false
	var lid := MeshInstance3D.new()
	lid.name = "Hole"
	lid.mesh = disc
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hole = ShaderMaterial.new()
	_hole.shader = load(DIR + "shaft_hole.gdshader")
	_hole.set_shader_parameter("radius", HOLE_R)
	_hole.set_shader_parameter("lamp_rope", Vector3(0, 0, LEVER_M - 4.69))
	lid.material_override = _hole
	_o.add_child(lid)
	lid.position.y = HOLE_Y
	var column := CylinderMesh.new()
	column.top_radius = 4.0
	column.bottom_radius = 5.2
	column.height = 9.0
	column.radial_segments = 32
	column.rings = 1
	column.cap_top = false
	column.cap_bottom = false
	_haze_mesh = MeshInstance3D.new()
	_haze_mesh.name = "Haze"
	_haze_mesh.mesh = column
	_haze_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze = ShaderMaterial.new()
	_haze.shader = load(DIR + "shaft_haze.gdshader")
	_haze_mesh.material_override = _haze
	_o.add_child(_haze_mesh)
	_haze_mesh.position.y = HOLE_Y + 4.5
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.62, 0.34)
	_glow.omni_range = 11.0
	_glow.shadow_enabled = false
	_o.add_child(_glow)
	_glow.position.y = 2.2


## The winder's stand by the rail: a frame with the depth wheel and the lever, and an arm that carries the
## lamp's rope out over the shaft.
func _build_stand() -> void:
	var at: Vector3 = _lever_at()
	var mid: Vector3 = _o.global_position
	_stand = Node3D.new()
	_stand.name = "Winder"
	add_child(_stand)
	# Its z looks away from the shaft, at Lumi; so his back is not in the way of anything.
	_stand.global_transform = stand(at, at + (at - mid))
	var b := KitMesh.Builder.new(505, TideProps.PALETTES["rime"], "repaired")
	var o := Vector3.ZERO
	var bs := Basis()
	const PAINT := "paint:#a5692f"
	TideProps.box(b, o, bs, Vector3(0, 0.06, 0), Vector3(1.5, 0.24, 0.9), "concrete", Vector3.ZERO, 0.05)
	for s: float in [-0.5, 0.5]:
		TideProps.box(b, o, bs, Vector3(s, 0.72, 0), Vector3(0.12, 1.2, 0.5), PAINT, Vector3.ZERO, 0.03)
	TideProps.pipe(b, o, bs, Vector3(-0.46, 0.78, 0), Vector3(0.46, 0.78, 0), 0.24, "wood:#77573a", 18)  # the drum
	for s: float in [-0.42, 0.42]:
		TideProps.pipe(b, o, bs, Vector3(s - 0.025, 0.78, 0), Vector3(s + 0.025, 0.78, 0), 0.36, "steel", 20)
	for k: int in 14:
		TideProps.pipe(b, o, bs, Vector3(-0.35 + k * 0.05, 0.78, 0), Vector3(-0.31 + k * 0.05, 0.78, 0), 0.265, "paint:#a08a60", 16)
	# The post on the right with the depth wheel, and the arm over the rail.
	TideProps.box(b, o, bs, Vector3(-0.72, 1.35, -0.1), Vector3(0.16, 2.5, 0.16), PAINT, Vector3.ZERO, 0.03)
	TideProps.box(b, o, bs, Vector3(0, 2.62, -2.1), Vector3(0.16, 0.18, 5.0), PAINT, Vector3.ZERO, 0.03)
	TideProps.box(b, o, bs, Vector3(-0.36, 2.52, -0.1), Vector3(0.86, 0.14, 0.16), PAINT, Vector3.ZERO, 0.03)
	TideProps.pipe(b, o, bs, Vector3(-0.72, 1.75, -0.16), Vector3(0, 2.52, -1.5), 0.05, "steel", 8)
	TideProps.pipe(b, o, bs, Vector3(0.62, 0.2, -0.1), Vector3(0, 2.56, -0.7), 0.05, "steel", 8)
	TideProps.pipe(b, o, bs, Vector3(-0.05, 2.42, -4.5), Vector3(0.05, 2.42, -4.5), 0.2, "steel", 18)
	TideProps.pipe(b, o, bs, Vector3(-0.09, 2.42, -4.5), Vector3(0.09, 2.42, -4.5), 0.05, "dark_steel", 8)
	TideProps.pipe(b, o, bs, Vector3(0, 1.02, -0.1), Vector3(0, 2.62, -4.5), 0.018, "paint:#5c4d33", 5)
	TideProps.pipe(b, o, bs, Vector3(0, 2.42, -4.69), Vector3(0, -1.0, -4.69), 0.022, "paint:#3a3022", 5)
	TideProps.box(b, o, bs, Vector3(0.72, 0.62, 0.1), Vector3(0.18, 0.9, 0.3), "steel", Vector3.ZERO, 0.03)
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired", true)
	_stand.add_child(mi)
	_wheel = Node3D.new()
	_stand.add_child(_wheel)
	_wheel.position = Vector3(-0.72, 1.72, 0.05)
	b = KitMesh.Builder.new(506, TideProps.PALETTES["rime"], "repaired")
	TideProps.pipe(b, o, bs, Vector3(0, 0, -0.03), Vector3(0, 0, 0.02), 0.36, "paint:#e4dcc6", 28)
	for k: int in 28:
		var a: float = TAU * k / 28.0
		var a2: float = TAU * (k + 1) / 28.0
		TideProps.pipe(b, o, bs, Vector3(cos(a), sin(a), 0) * 0.37, Vector3(cos(a2), sin(a2), 0) * 0.37, 0.03, "paint:#a8792f", 6)
		if k % 3 == 0:
			TideProps.pipe(b, o, bs, Vector3(cos(a), sin(a), 0) * 0.25 + Vector3(0, 0, 0.022), Vector3(cos(a), sin(a), 0) * 0.33 + Vector3(0, 0, 0.022), 0.012, "dark_steel", 5)
	TideProps.pipe(b, o, bs, Vector3(0, 0, 0), Vector3(0, 0, 0.09), 0.06, "paint:#a8792f", 12)
	_wheel.add_child(KitMesh.instance(b, "repaired", true))
	b = KitMesh.Builder.new(507, TideProps.PALETTES["rime"], "repaired")
	TideProps.box(b, o, bs, Vector3(-0.72, 2.02, 0.09), Vector3(0.05, 0.16, 0.05), "paint:#8f2f1d", Vector3(0, 0, 45), 0.01)
	_stand.add_child(KitMesh.instance(b, "repaired", true))
	_lever = Node3D.new()
	_stand.add_child(_lever)
	_lever.position = Vector3(0.72, 0.95, 0.12)
	b = KitMesh.Builder.new(508, TideProps.PALETTES["rime"], "repaired")
	TideProps.pipe(b, o, bs, Vector3.ZERO, Vector3(0, 0.62, 0), 0.032, "steel", 8)
	TideProps.pipe(b, o, bs, Vector3(0, 0.58, 0), Vector3(0, 0.76, 0), 0.055, "paint:#8f2f1d", 10)
	_lever.add_child(KitMesh.instance(b, "repaired", true))
	_lever.rotation.x = -0.5
	TideProps.solid_box(_stand, o, bs, Vector3(0, 0.9, -0.05), Vector3(1.7, 1.8, 0.8))


func _show_warm() -> void:
	_hole.set_shader_parameter("warm", _warm)
	_haze.set_shader_parameter("warm", _warm)
	_haze_mesh.visible = _warm > 0.0
	var lit_by_base: bool = base() != null and int(base().get("stage")) > 0 and not on_stage()  # it has a warm lamp of its own there once awake
	_glow.visible = _warm > 0.0 and not lit_by_base
	_glow.light_energy = 1.6 * _warm
	_hole.set_shader_parameter("lamp_depth", rules.y)
	_wheel.rotation.z = -rules.y * 0.55


# --- E -----------------------------------------------------------------------------------------------

func _can() -> bool:
	match mode:
		AWAY:
			return due() or all_done()
		DOWN:  # while the light is just finding something a hasty E must not let go
			return rules.mark < 0 or rules.caught >= 1.0 or _known(rules.mark)
	return mode == END and _t > 1.0 and _t < RISE_S - 0.8


func _guide(what: String, key: String = "text") -> String:
	return str(step["guide"][what][key])


func _words() -> String:
	match mode:
		AWAY:
			return tr(_guide("again" if all_done() else "take", "prompt"))
		DOWN:
			if rules.mark >= 0 and rules.caught >= 1.0:
				return tr(str(rules.marks()[rules.mark]["prompt"]))
			if rules.mark < 0 or _known(rules.mark):
				return tr(_guide("leave", "prompt"))
		END:
			return tr(_guide("back", "prompt"))
	return ""


func _known(k: int) -> bool:
	return done(k)


func _use() -> void:
	match mode:
		AWAY:
			if _can():
				_take()
		DOWN:
			if rules.mark >= 0 and rules.caught >= 1.0:
				_read(rules.mark)
			elif rules.mark < 0 or _known(rules.mark):
				_go(UP)
		END:
			if _t < RISE_S - 0.8:
				_t = RISE_S - 0.8  # seen enough of it


func _read(k: int) -> void:
	var m: Dictionary = rules.marks()[k]
	var fresh: bool = not done(k)
	_bot = false
	read(tr(str(m["header"])), tr(str(m["title"])), tr(str(m["body"])))
	if not fresh:
		return
	rules.idle = 0.0
	finish(k)
	sound("ri_shaft_mark", "ding", 0.9, -9.0)
	_wait_page = k
	_save()


## The page is put away again: WREN's word on it, and after the last one the end.
func _page_closed() -> void:
	var k: int = _wait_page
	_wait_page = -1
	_speak(str(rules.marks()[k]["text"]))
	if all_done() and mode == DOWN:
		_go(END)


func _speak(text: String) -> void:
	StoryArc.speak(world, [tr(text)] as Array[String])


# --- At the lever ------------------------------------------------------------------------------------

func _motor() -> SphereMotor:
	return lumi().get("sphere_motor") as SphereMotor if is_instance_valid(lumi()) else null


func _take() -> void:
	var m: SphereMotor = _motor()
	if m != null:
		if lumi().global_position.distance_to(_stand.global_position) > 4.5:
			return
		m.hv = Vector3.ZERO
		m.fwd = (_o.global_position - lumi().global_position).slide(lumi().global_position.normalized()).normalized()
	_hold(true)
	_was = get_viewport().get_camera_3d()
	if _view == null:
		_view = Camera3D.new()
		_view.near = 0.1
		_view.far = 3000.0
		_o.add_child(_view)
		var layer := CanvasLayer.new()
		layer.layer = 1
		add_child(layer)
		_dark = ColorRect.new()
		_dark.color = Color(0, 0, 0, 0)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_dark)
	_view_from = _was.global_transform if _was != null else _over_rail()
	_view_fov = _was.fov if _was != null else 60.0
	_view.global_transform = _view_from
	_view.fov = _view_fov
	_view.make_current()
	_go(LEAN)
	sound("ri_shaft_lever", "clunk", 0.8, -6.0)
	if _set == null:
		_set = ShaftSet.new()
		_set.visible = false
		_o.add_child(_set)
		_set.build(step)


## Lumi keeps still while he works the lever; everything as it was afterwards.
func _hold(on: bool) -> void:
	if on == _keys_held or not is_instance_valid(lumi()):
		return
	_keys_held = on
	var m: SphereMotor = _motor()
	if m == null:
		return
	m.speed_mult = 0.0 if on else 1.0
	m.set("_jump_lock", 1.0e9 if on else 0.2)
	if on:
		lumi().set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	elif lumi().has_meta("aboard"):
		lumi().remove_meta("aboard")


## Over the rail beside Lumi, looking down into the dark.
func _over_rail() -> Transform3D:
	var eye: Vector3 = _o.to_global(Vector3(2.4, 6.4, 7.2))
	return Transform3D(Basis.looking_at(_o.to_global(Vector3(0, -2.5, 0.4)) - eye, _o.global_basis.y), eye)


func _go(to: int) -> void:
	mode = to
	_t = 0.0
	if to == END:
		_end_from = rules.y
	elif to == UP:
		sound("ri_shaft_lever", "clunk", 0.7, -8.0)


## Everything back to Lumi at once, whatever was going on.
func _let_go() -> void:
	if mode == AWAY:
		return
	mode = AWAY
	_bot = false
	Audio.loop("ri_shaft_winch", 0.0)
	if all_done():
		rules.y = float(step["bottom"])  # it was left down there
		_warm = 1.0  # also when the map cut the last ride short
	_save()
	_hold(false)
	if is_instance_valid(_set):
		_set.visible = false
	if is_instance_valid(_dark):
		_dark.color.a = 0.0
	_give_view_back()
	if is_instance_valid(_lever):
		_lever.rotation.x = -0.5
		_show_warm()


func _mine(c: Camera3D) -> bool:
	return c != null and (c == _view or is_instance_valid(_set) and c == _set.cam)


## Also after he has let go: the map or a film that opened over the shaft let go of the lamp, and when it closes it
## gives the screen back to the view it found, the one down there. Nothing but black was left of the game.
func _give_view_back() -> void:
	if is_inside_tree() and _mine(get_viewport().get_camera_3d()) and is_instance_valid(_was):
		_was.make_current()


func _exit_tree() -> void:
	_let_go()


func _save() -> void:
	if rules != null:
		rules.write_state(state())


func _reads() -> Array:
	return state().get("done", []).map(func(v: Variant) -> int: return int(v)) if not (all_done() and mode != END and _wait_page < 0) else range(int(step["count"]))


# --- Each frame --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if mode == AWAY or rules == null:
		_give_view_back()
		if _glow != null and _glow.visible:
			_t += delta
			if _t > 1.0:  # the base's own lamps take over once it is awake
				_t = 0.0
				_show_warm()
		return
	delta = minf(delta, 0.1)
	if not is_instance_valid(lumi()):
		return
	var here: Camera3D = get_viewport().get_camera_3d()
	var busy: bool = bool(world.get("launching")) if world.get("launching") != null else false
	if not on_stage() and (busy or not _mine(here) or lumi().global_position.distance_to(_stand.global_position) > 6.0):
		return _let_go()  # flown off, carried off, or a film has the screen
	_t += delta
	match mode:
		LEAN:
			_lean(delta)
		DOWN:
			_work(delta)
		UP:
			_leave(delta)
		END:
			_end(delta)


func _lean(delta: float) -> void:
	var k: float = smoothstep(0.0, 1.0, _t / LEAN_S)
	_view.global_transform = _view_from.interpolate_with(_over_rail(), k)
	_view.fov = lerpf(_view_fov, 58.0, k)
	_lever.rotation.x = lerpf(-0.5, 0.35, k)
	_hole.set_shader_parameter("lamp_depth", rules.y)
	_dark.color.a = smoothstep(LEAN_S - DARK_S, LEAN_S, _t)
	if _t >= LEAN_S and _set.ready_:
		_open_view()
		_go(DOWN)
		_work(delta)


func _open_view() -> void:
	_set.visible = true
	_set.start()
	_set.cam.make_current()
	_set.show_state(_reads(), -1, 0.0, rules.ice)
	_set.show_warm(_warm * 0.55, 0.0)


func _work(delta: float) -> void:
	_dark.color.a = 1.0 - smoothstep(0.05, 0.5, _t)
	if _wait_page >= 0 and not reading():
		_page_closed()
		if mode != DOWN:
			return
	var known: Array = _reads()
	var keys: Vector2 = _keys()
	if _bot and keys == Vector2.ZERO:
		keys = rules.steer(known)
	for what: String in rules.tick(delta, keys, known):
		_heard(what)
	_winch(keys)
	_set.show_at(delta, rules.y, rules.turn, Vector2(rules.vt, rules.vy))
	_set.show_state(known, rules.mark, rules.caught, rules.ice)


## The walking keys and the stick, as they lie: x to the right, y back.
func _keys() -> Vector2:
	var input: Object = lumi().get("input") as Object
	if input == null or not input.has_method("get_world_move") or input.get("world_space") == true:
		return Vector2.ZERO
	var v: Vector3 = input.call("get_world_move", 0.0)
	var out := Vector2(v.x, v.z)
	# One thing at a time: a stick pushed a little askew does not turn the lamp while it goes down.
	if absf(out.x) < absf(out.y) * 0.35:
		out.x = 0.0
	elif absf(out.y) < absf(out.x) * 0.35:
		out.y = 0.0
	return out


func _winch(_k: Vector2) -> void:
	var speed: float = absf(rules.vy) / float(step["speed"])
	if Audio.has_sound("ri_shaft_winch"):
		Audio.loop("ri_shaft_winch", speed * 0.5, 0.85 + 0.2 * speed)


func _heard(what: String) -> void:
	match what.get_slice(" ", 0):
		"caught":
			sound("ri_shaft_glint", "chime", 1.2, -14.0)
		"ice":
			sound("ri_shaft_melt", "ice_crack", 1.1, -10.0)
		"open":
			sound("ri_shaft_through", "ice_crack", 0.8, -6.0)
			_speak(str(step["ice"]["text"]))
		"bump":
			sound("ri_shaft_bump", "clunk", 0.6, -10.0)
		"find":
			rules.idle = 0.0
			_speak(str(step["finds"][int(what.get_slice(" ", 1))]["text"]))
	_save()


func _leave(delta: float) -> void:
	_dark.color.a = smoothstep(0.0, DARK_S, _t)
	_set.show_at(delta, rules.y, rules.turn, Vector2.ZERO)
	if _t >= DARK_S:
		_let_go()
		_fade_in()


func _fade_in() -> void:
	_dark.color.a = 1.0
	_dark.create_tween().tween_property(_dark, "color:a", 0.0, 0.45)


## The lamp stays; the view goes up the shaft before the warmth, looks down the hole once more, and is
## Lumi's again.
func _end(delta: float) -> void:
	const START: float = 1.6
	var bottom: float = float(step["bottom"])
	if _t < RISE_S:
		rules.y = move_toward(rules.y, bottom, delta * 40.0)
		rules.turn = move_toward(rules.turn, 0.0, delta * 25.0)
		var k: float = clampf((_t - START) / (RISE_S - START), 0.0, 1.0)
		var up: float = lerpf(bottom, 4.0, k * k * (1.6 - 0.6 * k))
		_set.show_at(delta, rules.y, rules.turn, Vector2.ZERO, up)
		_set.show_state(range(int(step["count"])), -1, 0.0, rules.ice)
		_set.show_warm(smoothstep(0.0, START + 0.6, _t), minf(up, bottom - _t * 6.0) - 2.0 * k)
		_dark.color.a = smoothstep(RISE_S - 0.5, RISE_S, _t)
		if _t - delta < START and _t >= START:
			sound("ri_shaft_warm", "aurora_shimmer", 0.7, -8.0)
		return
	if _set.visible:
		_set.visible = false
		_view.global_transform = _over_rail()
		_view.fov = 58.0
		_view.make_current()
	var s: float = _t - RISE_S
	_warm = smoothstep(0.2, 2.6, s)
	_show_warm()
	_dark.color.a = 1.0 - smoothstep(0.0, 0.7, s)
	if is_instance_valid(_was) and s > 3.0:
		_view.global_transform = _over_rail().interpolate_with(_was.global_transform, smoothstep(3.0, 4.4, s))
		_view.fov = lerpf(58.0, _was.fov, smoothstep(3.0, 4.4, s))
	if s >= 4.4 or not is_instance_valid(_was) and s > 3.0:
		_warm = 1.0
		_let_go()


# --- The card ----------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if _stand == null or all_done():
		return {}
	var text: String = says(str(step["text"]))
	if mode == AWAY:
		text = says(_guide("lever"))
	elif mode == DOWN:
		var known: Array = _reads()
		match rules.help(known):
			"keys":
				text = tr(_guide("keys"))
			"ice":
				text = tr(_guide("ice"))
			"hint":
				text = tr(str(rules.marks()[rules.next(known)]["hint"]))
	return {"pos": _stand.global_position, "text": text, "dock": true}


## The test player: takes the lever, lets the lamp go where the next mark is by the keys a person would
## press, and reads it.
func use_focus() -> void:
	if is_instance_valid(_check):
		return
	if mode == AWAY:
		_use()
	elif mode == DOWN:
		if DevHooks.has("shaft-keys") and not _checked:
			_checked = true
			(load(DIR + "shaft_keys.gd") as GDScript).new().call("run", self)
		elif rules.mark >= 0 and rules.caught >= 1.0 and not done(rules.mark):
			_read(rules.mark)
		else:
			_bot = true


static var _checked: bool = false
var _check: Node


# --- Pictures ----------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var o: Vector3 = _o.global_position
	var at: Vector3 = _stand.global_position
	var up: Vector3 = o.normalized()
	var out: Vector3 = (at - o).slide(up).normalized()
	var side: Vector3 = up.cross(out)
	var list: Array = [
		{"name": "lever", "set": _pose.bind(at + out * STAND_M), "eye": at + out * 6.5 + side * 3.0 + up * 3.6, "look": at + up * 1.0 - out * 2.0},
		{"name": "stand", "eye": at + out * 2.6 + side * 1.6 + up * 2.2, "look": at + up * 1.1},
		{"name": "over", "eye": _over_rail().origin, "look": o - up * 2.5 + out * 0.4},
	]
	for k: int in 5:
		var m: Dictionary = rules.marks()[k]
		list.append(_down_shot("mark%d" % k, float(m["at"]), float(m["angle"]), k, 1.0))
	list.append(_down_shot("frost", 48.6, -40.0, 2, 0.35))
	list.append(_down_shot("top", 5.0, 20.0, -1, 0.0))
	list.append(_down_shot("find0", 21.6, -44.0, -1, 0.0))
	list.append(_down_shot("find1", 39.6, 20.0, -1, 0.0))
	list.append(_down_shot("find2", 75.6, 10.0, -1, 0.0))
	list.append(_down_shot("ice", 57.4, -30.0, -1, 0.0, [0.75, 0.0, 0.0]))
	list.append({"name": "rise", "set": _pose_rise, "eye": o + up * 5.0, "look": o + out, "wait": 0.4})
	list.append({"name": "warm", "set": _pose_done, "eye": at + out * 7.5 - side * 4.0 + up * 4.6, "look": o + up * 1.5})
	list.append({"name": "warm_night", "set": _pose_done, "eye": at + out * 7.5 - side * 4.0 + up * 4.6, "look": o + up * 1.5, "night": true})
	return list


func _pose(lumi_at: Vector3) -> void:
	lumi().global_transform = stand(floor_under(lumi_at), lumi_at + (lumi_at - _o.global_position))


func _down_shot(name_: String, y: float, turn: float, k: int, caught: float, ice: Array = [0.0, 0.0, 0.0]) -> Dictionary:
	return {"name": name_, "eye": _o.global_position, "look": _stand.global_position, "wait": 0.4, "set": func() -> void:
		await _shot_set()
		for j: int in 3:
			rules.ice[j] = float(ice[j])
		_set.start()
		_set.show_warm(0.0, 200.0)
		_shot = func() -> void:
			_set.show_at(get_process_delta_time(), y, turn, Vector2.ZERO)
			_set.show_state([0], k, caught, rules.ice)}


var _shot: Callable = Callable()


func _pose_rise() -> void:
	await _shot_set()
	_set.start()
	_set.show_warm(1.0, 38.0)
	_shot = func() -> void:
		_set.show_at(get_process_delta_time(), 85.0, 0.0, Vector2.ZERO, 44.0)
		_set.show_state(range(5), -1, 0.0, [1.0, 1.0, 1.0] as Array[float])


func _shot_set() -> void:
	if _set == null:
		_set = ShaftSet.new()
		_o.add_child(_set)
		await _set.build(step)
		var keep := Timer.new()
		keep.wait_time = 0.01
		keep.autostart = true
		add_child(keep)
		keep.timeout.connect(func() -> void:
			if _shot.is_valid():
				_shot.call()
				_set.cam.make_current())
	_set.visible = true


func _pose_done() -> void:
	_shot = Callable()
	if _set != null:
		_set.visible = false
	rules.y = 85.0
	_warm = 1.0
	_show_warm()
