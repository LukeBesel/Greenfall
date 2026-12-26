class_name OchreLampSwitch
extends Node3D
## The end of Ochre's second act: with every road of Sam's lamp line awake, Lumi throws the line's
## switch at the depot's signal tower. The evening falls, the depot's lamps come up, and the light
## runs out along the roads from base to base; each base it reaches answers with a light of its own,
## which stays. WREN says story.json "lamps". Part of OchreLampLine (`line`).
## Dev: --ochre-switch[=DIR] (tools/ochre_switch_preview.gd).

const STEP: String = "ochre_switch"
const DUSK: float = 0.79        # the hour of the film (SkyDirector.time_of_day)
const RUN_M: float = 5200.0     # the longest way along the roads, and a little more
const RUN_S: float = 15.0
const HIGH_M: float = 1700.0     # the camera at the end: the whole mine in the picture
const BEAM_M: float = 260.0
const BEAM_R: float = 6.0

var line: OchreLampLine

var _wait: float = 0.0
var _tower: SignalTower
var _busy: bool = false
var _beams: Array[MeshInstance3D] = []


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	if GameState.flags.get(OchreLampLine.DONE, false):
		if _beams.is_empty() and not _busy:
			_raise_beams(true)
			set_process(false)
		return
	if is_instance_valid(_tower):
		return
	var world: Node = line.get_parent()
	var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
	var use: Interactables = world.get("interactables") as Interactables
	if tower != null and use != null:  # built after the land, and again when the yard changes
		_tower = tower
		use.mark_build(use.register(tower, 2.2, _prompt, throw_switch, open), true)  # before a bale at its foot


func spot() -> Variant:
	return _tower.global_position if is_instance_valid(_tower) else null


func open() -> bool:
	if GameState.flags.get(OchreLampLine.DONE, false):
		return false
	var steps: Objectives = line.get_parent().get("objectives") as Objectives
	return steps != null and steps.step < steps.chain.size() and steps.chain[steps.step].get("id") == STEP


func _prompt() -> String:
	return "" if _busy else tr("%s   light every road") % "E"


## The flag comes with the end of the film: a quit on the way leaves the switch still to be thrown.
func throw_switch() -> void:
	if _busy or not open():
		return
	_busy = true
	var world: Node = line.get_parent()
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.cam.far = 7000.0
	var hour: Array = await _evening(film, world)
	await _show(film)
	line.set_wave(-1.0)
	GameState.flags[OchreLampLine.DONE] = true
	line._show_glow()
	_raise_beams(true)
	if hour.size() == 1:
		(world.get("sky_director") as SkyDirector).frozen = hour[0]
	EventBus.toast.emit(tr("Sam's lamp line is whole."), "reward")
	await film.end()
	_busy = false


## Fade out, let the evening come, fade in. Returns what the sky was ([frozen]) for the way back.
func _evening(film: Cine, world: Node) -> Array:
	Audio.play("beep", 0.8, -6.0)
	film.fade_to(1.0, 0.7)
	await film.hold(0.8)
	var out: Array = []
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky != null:
		out = [sky.frozen]
		sky.time_of_day = DUSK
		sky.spin = sky.phase_for(DUSK, _tower.global_position)
		sky.frozen = true
	line.set_wave(0.0)
	_raise_beams(false)
	_frame_yard(film.cam)
	await film.hold(0.6)
	film.fade_to(0.0, 1.2)
	return out


## From the yard past the tower, away from the silo and the roof: the mast on the left, the open pit behind it.
func _frame_yard(cam: Camera3D) -> void:
	var at: Vector3 = _tower.global_position
	var up: Vector3 = at.normalized()
	var out: Vector3 = (up - line.land.hub_dirs[0]).slide(up).normalized()
	var side: Vector3 = out.cross(up)
	cam.fov = 60.0
	var from: Vector3 = at - out * 17.0 + side * 5.0 + up * 5.0
	cam.look_at_from_position(from, at + out * 40.0 + side * 9.0 + up * 6.0, up)
	if not Settings.reduced_motion:
		cam.create_tween().tween_property(cam, "global_position", from + out * 2.5 + up * 0.8, 4.6).set_trans(Tween.TRANS_SINE)


## The middle of the eight bases.
func _middle() -> Vector3:
	var sum := Vector3.ZERO
	for d: Vector3 in line.land.hub_dirs:
		sum += d
	return sum.normalized()


## k 0: low over the depot, looking the way the roads go. k 1: high over the middle of the mine, straight down.
func _frame_mine(cam: Camera3D, home: Vector3, mid: Vector3, k: float) -> void:
	var ground_m: float = line.land.terrain.R
	# The high view shows all eight replies while the light travels.
	var e: float = 1.0 if Settings.reduced_motion else smoothstep(0.0, 1.0, k)
	var way: Vector3 = (mid - home).slide(home).normalized()
	var start: Vector3 = (home * ground_m - way * 330.0).normalized()
	var over: Vector3 = start.slerp(mid, e)
	var ahead: Vector3 = (mid - over).slide(over)
	ahead = ahead.normalized() if ahead.length() > 0.02 else way.slide(over).normalized()
	var at: Vector3 = over * (ground_m + lerpf(300.0, HIGH_M, pow(e, 1.4)))
	var look: Vector3 = (home * ground_m + way * 120.0).lerp(mid * ground_m * 0.4, e)
	cam.fov = lerpf(56.0, 50.0, e)
	cam.look_at_from_position(at, look, way.slide(over).normalized())


func _show(film: Cine) -> void:
	var lines: Array = PlanetFiles.read("ochre", "story.json").get("lamps", [])
	if await film.hold(1.6):
		return
	Audio.play("chime", 0.7, -4.0)
	line.set_wave(150.0)
	_light_beam(0)
	_say(film, lines, 0)
	if await film.hold(3.2):
		return
	# Up over the depot and out until the whole mine lies below: the light runs out along the roads.
	var home: Vector3 = _tower.global_position.normalized()
	var mid: Vector3 = _middle()
	var lit: Dictionary = {0: true}
	_thin_air(film)
	var t: float = 0.0
	while t < RUN_S:
		var k: float = t / RUN_S
		_frame_mine(film.cam, home, mid, k)
		var run: float = lerpf(150.0, RUN_M, k * k * (3.0 - 2.0 * k) if k < 1.0 else 1.0)
		line.set_wave(run)
		for site: int in line.land.hub_dirs.size():
			if not lit.has(site) and line.base_wave(site) < run:
				lit[site] = true
				_light_beam(site)
				Audio.play("ding", 0.7 + 0.07 * lit.size(), -8.0)
		await film.frame
		if film.skipped:
			return
		var before: float = t
		t += get_process_delta_time()
		if before < 5.0 and t >= 5.0:
			_say(film, lines, 1)
	Audio.play("fanfare", 1.0, -8.0)
	_say(film, lines, 2)
	await film.hold(5.0)


## From this high the evening's haze lies over the whole planet: the film's own camera sees through a third of it.
func _thin_air(film: Cine) -> void:
	var sky: SkyDirector = line.get_parent().get("sky_director") as SkyDirector
	if sky == null or sky.env == null:
		return
	film.cam.environment = sky.env.duplicate()
	film.cam.environment.fog_density *= 0.35


func _say(film: Cine, lines: Array, i: int) -> void:
	if i < lines.size():
		film.wren(tr(str(lines[i])))


# --- The bases' own lights ---------------------------------------------------------------------

func _raise_beams(lit: bool) -> void:
	for b: MeshInstance3D in _beams:
		b.queue_free()
	_beams.clear()
	var tube := CylinderMesh.new()
	tube.top_radius = BEAM_R * 1.8
	tube.bottom_radius = BEAM_R
	tube.height = BEAM_M
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	for site: int in line.land.hub_dirs.size():
		var beam := MeshInstance3D.new()
		beam.mesh = tube
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.set_meta("no_collide", true)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://planet/planets/ochre/ochre_lamp_beam.gdshader")
		mat.set_shader_parameter("on", 1.0 if lit else 0.0)
		beam.material_override = mat
		add_child(beam)
		var up: Vector3 = line.land.hub_dirs[site]
		beam.global_transform = Transform3D(SphereGrid.frame(up), line.land.terrain.ground(up) + up * BEAM_M * 0.5)
		_beams.append(beam)


func set_dark(dark: float) -> void:
	for b: MeshInstance3D in _beams:
		(b.material_override as ShaderMaterial).set_shader_parameter("dark", dark)


func _light_beam(site: int) -> void:
	var mat: ShaderMaterial = _beams[site].material_override as ShaderMaterial
	_beams[site].create_tween().tween_method(func(v: float) -> void: mat.set_shader_parameter("on", v), 0.0, 1.0, 1.6)
