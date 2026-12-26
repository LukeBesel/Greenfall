extends OchreFunPart
## What Ochre's machines do when they answer Lumi: one act_<key>(m: Dictionary) each, on its own.
## m = {key, at, up, front, site, node}. Who answers, when and how often: ochre_fun_machines.gd.
## An act puts what it needs under _stage and says in _undo how to put back what it borrowed.

const Props: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_machines_props.gd")
const Events: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_events_base.gd")

var _stage: Node3D               # what an answer puts up
var _undo: Array[Callable] = []


## Puts back what an answer borrowed and clears what it put up.
func end_act() -> void:
	for back: Callable in _undo:
		back.call()
	_undo.clear()
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	fun.end_turn(id, OchreFun.SMALL_GAP_S)


func cut() -> void:
	end_act()


# --- Tools of the answers -------------------------------------------------------------------------------

func _tw() -> Tween:
	return _stage.create_tween()


func _later(s: float, do: Callable) -> void:
	_tw().tween_callback(do).set_delay(s)


func _snd(at: Vector3, own: String, or_else: String, pitch: float = 1.0, db: float = 0.0) -> void:
	Events.call("sound", at, own, or_else, pitch, db)


func _dust(at: Vector3, much: float = 0.5) -> void:
	Vfx.burst("dust", at, FxPalette.dust(0.4), much)


## Its lines, each once in a save.
func say_new(act: String, lines: Array[Array]) -> void:
	var said: Dictionary = state()["said"]
	for i: int in lines.size():
		var key: String = "%s%d" % [act, i]
		if not said.has(key):
			if chat(lines[i]):
				said[key] = true
			return


## A smoke ring that rises from `at` (world), from radius r0 to r1.
func _smoke_ring(at: Vector3, r0: float, r1: float, rise: float, secs: float) -> void:
	var ring: MeshInstance3D = Props.call("ring", Color(0.62, 0.56, 0.52))
	_stage.add_child(ring)
	ring.global_position = at
	var mat: ShaderMaterial = ring.material_override
	var up: Vector3 = _stage.global_basis.y
	var draw := func(k: float) -> void:
		var e: float = 1.0 - pow(1.0 - k, 2.0)
		ring.global_position = at + up * rise * e
		ring.scale = Vector3.ONE * lerpf(r0, r1, e)
		mat.set_shader_parameter("on", smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.55, 1.0, k)))
	draw.call(0.0)
	var tw: Tween = _tw()
	tw.tween_method(draw, 0.0, 1.0, secs)
	tw.tween_callback(ring.queue_free)


## A part of a landmark turns at `times` its pace for a while and settles again.
func _turn_faster(part: OchreMotion, times: float, up_s: float, hold_s: float, down_s: float) -> void:
	var was: float = part.speed
	var ref: WeakRef = weakref(part)  # its base may be built anew meanwhile
	var set_it := func(k: float) -> void:
		var it: OchreMotion = ref.get_ref()
		if it != null:
			it.speed = was * k
	_undo.append(set_it.bind(1.0))
	var tw: Tween = _tw()
	tw.tween_method(set_it, 1.0, times, up_s).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(hold_s)
	tw.tween_method(set_it, times, 1.0, down_s).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(end_act)


## A knock from inside something: three taps and a little dust off its top.
func _knock(at: Vector3, times: int, from_s: float, pitch: float) -> void:
	for k: int in times:
		_later(from_s + 0.34 * k, func() -> void:
			_snd(at, "knock", "thunk", pitch, -4.0)
			_dust(at, 0.25))


# --- The answers -----------------------------------------------------------------------------------------

## A big load: a moment later the incinerator brings up a smoke ring. It is not ashamed.
func act_bin_burp(m: Dictionary) -> void:
	var bin: Depot = m["node"]
	var mouth: Vector3 = bin.mouth_world()
	_later(1.3, func() -> void:
		_snd(mouth, "burp", "groan", 1.7, -7.0)
		_smoke_ring(mouth + _stage.global_basis.y * 0.1, 0.3, 0.95, 2.6, 3.6))
	_later(2.6, say_new.bind("bin_burp", [
		[{"juno": tr("Excuse him.")}],
		[{"lumi": tr("He ate that too fast.")}]] as Array[Array]))
	_later(6.5, end_act)


## He stands beside it with nothing to give: its fire comes up, sees, and goes down again.
func act_bin_hungry(m: Dictionary) -> void:
	var bin: Depot = m["node"]
	var mouth: Vector3 = bin.mouth_world()
	var ref: WeakRef = weakref(bin)
	for s: float in [0.2, 1.7]:
		_later(s, func() -> void:
			_snd(mouth, "stomach", "groan", 0.75, -12.0)
			var it: Depot = ref.get_ref()
			if it != null and is_instance_valid(it._fire):
				it._fire.burn())
	_later(2.2, say_new.bind("bin_hungry", [
		[{"lumi": tr("I have nothing with me.")}, {"juno": tr("It is looking at your lunch tin.")}]] as Array[Array]))
	_later(6.0, end_act)


## Bumped: a spanner slides off the workbench, stops short on its wire, swings, and is reeled in. Somebody
## has thought of this.
func act_bench_spanner(_m_: Dictionary) -> void:
	var hook: Node3D = Node3D.new()
	_stage.add_child(hook)
	hook.position = Vector3(0.02, 0.98, 0.56)
	var tool_: Node3D = Props.call("make", "spanner")
	hook.add_child(tool_)
	tool_.scale = Vector3(1, 0.05, 1)
	_snd(hook.global_position, "spanner", "clunk", 1.5, -6.0)
	var tw: Tween = _tw()
	tw.tween_property(tool_, "scale:y", 1.0, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void:
		hook.rotation = Vector3(0.12 * cos(k * 13.0), 0.7 * sin(k * 5.0), 0.42 * sin(k * 17.0)) * pow(1.0 - k, 1.6), 0.0, 1.0, 4.2)
	tw.tween_callback(func() -> void: _snd(hook.global_position, "reel", "servo", 1.4, -12.0))
	tw.tween_property(tool_, "scale:y", 0.05, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(end_act)


## The tenth, fiftieth, hundredth time he comes to it: a little sign pops up with the number.
func act_bench_flag(m: Dictionary) -> void:
	var n: int = int(state()["visits"].get(str(m["site"]), 0))
	var flag: Node3D = Props.call("make", "flag")
	_stage.add_child(flag)
	flag.position = Vector3(-0.35, 1.7, -0.28)  # on top of its back board
	OchreLandmarks.marking(flag, str(n), KitMesh.xf(Vector3(0, 0.57, 0.018)), 0.2, Color(0.2, 0.1, 0.07), 60.0)
	flag.scale = Vector3(1, 0.02, 1)
	_later(0.5, func() -> void: _snd(flag.global_position, "flag_pop", "ding", 1.5, -10.0))
	var tw: Tween = _tw()
	tw.tween_interval(0.5)
	tw.tween_property(flag, "scale:y", 1.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(6.5)
	tw.tween_property(flag, "scale:y", 0.02, 0.3)
	tw.tween_callback(end_act)
	if n >= 100:
		_later(2.0, say_new.bind("bench_flag", [
			[{"juno": tr("It has been counting.")}, {"lumi": tr("So have I.")}]] as Array[Array]))


## Lumi stands at the Bot Bay for a while: a feather duster on a very long arm comes out and does him.
func act_bay_duster(m: Dictionary) -> void:
	var up: Vector3 = m["up"]
	var foot: Vector3 = (m["at"] as Vector3) + up * 1.75
	var him: Vector3 = all.land.focus.global_position + up * 0.55
	var way: Vector3 = (him - foot).normalized()
	var arm: Node3D = Props.call("make", "duster")
	_stage.add_child(arm)
	var x: Vector3 = up.cross(way).normalized()
	arm.global_basis = Basis(x, way.cross(x).normalized(), way)
	var reach: float = maxf(1.0, foot.distance_to(him) - 0.38)
	var side: Vector3 = x
	var pose := func(k: float) -> void:
		var out: float = smoothstep(0.0, 0.22, k) * (1.0 - smoothstep(0.8, 1.0, k))
		var stroke: float = smoothstep(0.24, 0.3, k) * (1.0 - smoothstep(0.72, 0.78, k))
		arm.scale = Vector3(1, 1, maxf(0.03, out * reach / 2.6))
		arm.global_position = foot + way * reach * out + side * sin((k - 0.24) * 62.0) * 0.26 * stroke + up * sin((k - 0.24) * 31.0) * 0.16 * stroke
	pose.call(0.0)
	arm.visible = false
	_later(0.02, arm.show)
	_snd(foot, "duster_out", "servo", 1.2, -10.0)
	for k: int in 4:
		_later(1.75 + 0.62 * k, func() -> void:
			_snd(him, "duster", "whoosh", 1.9, -16.0)
			_dust(him + up * 0.2, 0.4))
	_later(2.4, say_new.bind("bay_duster", [
		[{"lumi": tr("I was not that dusty.")}, {"juno": tr("You were a little.")}]] as Array[Array]))
	var tw: Tween = _tw()
	tw.tween_method(pose, 0.0, 1.0, 5.6)
	tw.tween_callback(end_act)


## Bumped, the locker knocks back, one knock more than he did.
func act_locker_knock(m: Dictionary) -> void:
	_knock((m["at"] as Vector3) + (m["up"] as Vector3) * 1.3 + (m["front"] as Vector3) * 0.4, 2, 0.9, 1.25)
	_later(2.2, say_new.bind("locker_knock", [
		[{"lumi": tr("Occupied.")}]] as Array[Array]))
	_later(5.0, end_act)


## A machine that has not been woken yet: he waits beside it, and it knocks from inside.
func act_asleep_knock(m: Dictionary) -> void:
	_knock((m["at"] as Vector3) + (m["up"] as Vector3) * 0.9, 3, 0.2, 0.7)
	_later(2.0, say_new.bind("asleep_knock", [
		[{"juno": tr("Something in there knows we are here.")}],
		[{"lumi": tr("Soon.")}]] as Array[Array]))
	_later(5.0, end_act)


## Bumped, the ore silo thinks about it, rattles all the way down, and gives him one pebble.
func act_silo_pebble(m: Dictionary) -> void:
	var up: Vector3 = m["up"]
	var foot: Vector3 = m["at"]
	var out: Vector3 = (all.land.focus.global_position - foot).slide(up).normalized()
	for k: int in 6:
		_later(0.5 + 0.23 * k, func() -> void: _snd(foot + up * (14.0 - 2.2 * k), "rattle", "click", 0.7 + 0.07 * k, -5.0))
	var from: Vector3 = foot + out * 1.0 + up * 3.1
	var land_at: Vector3 = ground_xf((foot + out.rotated(up, 0.5) * 6.2).normalized(), out).origin
	var peb: Node3D = Props.call("make", "pebble")
	_stage.add_child(peb)
	peb.global_position = from
	peb.visible = false
	var tw: Tween = _tw()
	tw.tween_interval(2.0)
	tw.tween_callback(peb.show)
	tw.tween_method(func(k: float) -> void:
		peb.global_position = from.lerp(land_at, k) + up * 2.2 * (k - k * k)
		peb.rotate_object_local(Vector3.RIGHT, 0.2), 0.0, 1.0, 0.8)
	tw.tween_callback(func() -> void:
		_snd(land_at, "", "click", 1.2, -4.0)
		_dust(land_at, 0.25))
	tw.tween_interval(1.0)
	tw.tween_callback(say_new.bind("silo_pebble", [
		[{"juno": tr("Your share.")}]] as Array[Array]))
	tw.tween_interval(14.0)
	tw.tween_property(peb, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(end_act)


## He comes back after a long time: the great wheel stops for a breath, and goes on.
func act_wheel_stops(m: Dictionary) -> void:
	if not m["node"] is OchreMotion:
		end_act()
		return
	_snd((m["node"] as Node3D).global_position, "wheel_brake", "groan", 0.6, -6.0)
	_turn_faster(m["node"], 0.0, 1.6, 3.0, 3.0)
	_later(3.0, say_new.bind("wheel_stops", [
		[{"juno": tr("It stopped. It saw you.")}]] as Array[Array]))


## Under the dome three drops fall, each a note.
func act_dome_drops(m: Dictionary) -> void:
	var p: Vector3 = ground_xf(site_xf(int(m["site"])).origin.normalized(), Vector3.UP).origin
	var up: Vector3 = m["up"]
	for k: int in 3:
		_later(0.4 + 1.1 * k, func() -> void:
			_snd(p, "drop_%d" % (k + 1), "chime", [1.0, 1.26, 0.84][k], -10.0)
			var ripple: MeshInstance3D = Props.call("ring", Color(0.8, 0.95, 0.95))
			_stage.add_child(ripple)
			var at: Vector3 = p + up * 0.14 + _stage.global_basis.x * (1.3 * k - 1.3)
			ripple.global_position = at
			var mat: ShaderMaterial = ripple.material_override
			var tw: Tween = _tw()
			tw.tween_method(func(q: float) -> void:
				ripple.scale = Vector3(lerpf(0.15, 2.6, q), 0.05, lerpf(0.15, 2.6, q))
				mat.set_shader_parameter("on", (1.0 - q) * 0.8), 0.0, 1.0, 2.4)
			tw.tween_callback(ripple.queue_free))
	_later(7.0, end_act)


## The wind pump is glad: it spins itself up, as a dog would, and calms down.
func act_pump_hello(m: Dictionary) -> void:
	if not m["node"] is OchreMotion:
		end_act()
		return
	_snd((m["node"] as Node3D).global_position, "pump_spin", "whoosh", 0.6, -6.0)
	_turn_faster(m["node"], 5.0, 1.8, 2.2, 4.0)
	_later(2.5, say_new.bind("pump_hello", [
		[{"juno": tr("There is no wind today, Lumi. That was for you.")}]] as Array[Array]))


## He stands among the sun mirrors: all of them leave the tower for a moment and look at him.
func act_mirrors_look(m: Dictionary) -> void:
	var field: OchreMotion = m["node"] as OchreMotion
	if field == null or field.heads == null or field.pivots.is_empty():
		end_act()
		return
	var tower: Vector3 = field.aim
	var ref: WeakRef = weakref(field)
	var look := func(k: float) -> void:
		var it: OchreMotion = ref.get_ref()
		if it != null:
			var him: Vector3 = it.to_local(all.land.focus.global_position) + Vector3.UP
			it.aim = tower.lerp(him, k)
			it._aim_heads(it._sun_dir)
	_undo.append(look.bind(0.0))
	_snd(m["at"], "mirrors_turn", "servo", 0.6, -5.0)
	var tw: Tween = _tw()
	tw.tween_method(look, 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)
	tw.tween_method(look, 1.0, 1.0, 5.0)
	tw.tween_callback(func() -> void: _snd(m["at"], "mirrors_turn", "servo", 0.55, -7.0))
	tw.tween_method(look, 1.0, 0.0, 2.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(end_act)
	_later(3.6, say_new.bind("mirrors_look", [
		[{"lumi": tr("They are all looking at me.")}, {"juno": tr("Stand up straight.")}]] as Array[Array]))


## OH-7's own frame at his truck stop: +X is where he looks (OchreHubs.truck_stop, twice the depot trucks' size).
func _oh7() -> Transform3D:
	return site_xf(5) * Transform3D(Basis(Vector3.UP, -0.55) * Basis.from_scale(Vector3.ONE * 2.1), Vector3(-19.0, 0, -18.0))


## OH-7 has been parked for years. When Lumi comes back his headlamps warm up a little, as eyes do.
func act_oh7_lamps(_m_: Dictionary) -> void:
	var t: Transform3D = _oh7()
	var mats: Array[ShaderMaterial] = []
	for z: float in [-2.08, -1.68, 1.68, 2.08]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 2.6)
		mi.mesh = q
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://planet/planets/ochre/fun/ochre_fun_machines_lamp.gdshader")
		mat.set_shader_parameter("on", 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(mi)
		mi.global_position = t * Vector3(5.8, 2.12, z)
		mats.append(mat)
	_snd(t * Vector3(5.5, 1.5, 0), "oh7_wake", "engine_cough", 0.6, -10.0)
	var glow := func(k: float) -> void:
		for mat: ShaderMaterial in mats:
			mat.set_shader_parameter("on", k)
	var tw: Tween = _tw()
	tw.tween_method(glow, 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(3.5)
	tw.tween_method(glow, 1.0, 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(end_act)
	_later(3.0, say_new.bind("oh7_lamps", [
		[{"juno": tr("He knows your treads by now.")}]] as Array[Array]))


## Bumped, he answers from very deep down.
func act_oh7_horn(_m_: Dictionary) -> void:
	var t: Transform3D = _oh7()
	_later(0.5, func() -> void:
		_snd(t * Vector3(4.0, 3.0, 0), "oh7_horn", "groan", 0.5, -4.0)
		_dust(t * Vector3(3.6, 0.3, 3.0), 0.8)
		_dust(t * Vector3(3.6, 0.3, -3.0), 0.8))
	_later(2.0, say_new.bind("oh7_horn", [
		[{"lumi": tr("Sorry. Go back to sleep.")}]] as Array[Array]))
	_later(5.0, end_act)


## A big load at Slag Dunes: the old stack has not blown a ring like that since the last shift.
func act_stack_ring(m: Dictionary) -> void:
	var up: Vector3 = m["up"]
	var top: Vector3 = (m["top"] as Vector3) - up * 1.6
	_later(1.0, func() -> void:
		_snd(all.land.focus.global_position, "stack_puff", "steam", 0.5, -10.0)
		_smoke_ring(top, 1.9, 7.5, 16.0, 11.0))
	_later(4.0, func() -> void: _smoke_ring(top, 1.5, 4.6, 14.0, 9.0))
	_later(4.5, say_new.bind("stack_ring", [
		[{"juno": tr("Look up.")}, {"lumi": tr("Two.")}]] as Array[Array]))
	_later(14.0, end_act)


## The survey mast's cups whirl: he is worth writing down.
func act_mast_hello(m: Dictionary) -> void:
	if not m["node"] is OchreMotion:
		end_act()
		return
	_snd((m["node"] as Node3D).global_position, "mast_tick", "tick", 1.4, -6.0)
	_turn_faster(m["node"], 6.0, 1.2, 2.5, 3.0)
	_later(2.0, say_new.bind("mast_hello", [
		[{"juno": tr("The mast has you on its list. You are between a hill and a hill.")}]] as Array[Array]))
