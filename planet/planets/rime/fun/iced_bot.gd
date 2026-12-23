extends "res://planet/planets/rime/fun/piece.gd"
## A robot of the crew stood still too long at the edge of the clean ground and is frosted over, one arm still
## up. Lumi is a heater robot: he steps up, E, and the ice cracks and melts off it. It shakes itself, nods and
## drives home rather quickly. Left alone it is thawed by a colleague after some minutes; nothing is lost.
##
## It is one more robot of a kind the base has, not one of its crew: a real one standing in the ice for
## minutes would be missed at work. It drives with the crew's own body and roads, and is gone when nobody looks.
##
## state: {"n": how many Lumi has met, "said": how many lines Juno has spoken}

const Ground := preload("res://planet/planets/rime/fun/bot_ground.gd")
const Errand := preload("res://planet/planets/rime/fun/bot_errand.gd")
const SHELL_SHADER := preload("res://planet/planets/rime/fun/ice_shell.gdshader")
const SHELL: String = "res://planet/planets/rime/fun/shapes/shell_%s_%s.res"

const TYPES: Array[String] = ["scoopie", "multibot", "finder"]  # what has an arm to leave up
const ARM_UP: float = 0.95  # the shells are made for it (tools/rime_snow_bake.gd)
const MOST: int = 5
const CREW_AT_LEAST: int = 3
const NEAR_M := Vector2(20.0, 62.0)
const MET_M: float = 14.0
const LEFT_M: float = 140.0
const ALONE_S: float = 210.0   # then a colleague comes
const HELP_S: float = 60.0     # and when none can, the ice gives in by itself
const HURRY: float = 1.55
const HURRY_S: float = 6.0

enum { NONE, ICE, CRACK, SHAKE, HOME }

var phase: int = NONE

var _bot: SphereBot
var _shell: MeshInstance3D
var _ice: ShaderMaterial
var _t: float = 0.0
var _by_lumi: bool = false
var _met: bool = false
var _errand: Errand
var _shiver_in: float = 6.0
var _spot: Array = []  # [ground point, facing] found by can_start
var _spot_ms: int = -100000
var _site: int = -1
var _speed: float = 3.0
var _kicks: int = 0
var _tier: int = 0
var _role: String = "clean"


func _init() -> void:
	event = true


# --- When and where -----------------------------------------------------------------------------------

func can_start() -> bool:
	if phase != NONE or int(state.get("n", 0)) >= MOST:
		return false
	_site = site_near(230.0)
	if _site < 0 or not woken(_site) or Ground.crew_at(self, _site).size() < CREW_AT_LEAST or _kind(_site).is_empty():
		return false
	_spot = _find_edge()
	_spot_ms = Time.get_ticks_msec()
	return not _spot.is_empty()


## A robot of the base to look like: {type, tier, role}.
func _kind(site: int) -> Dictionary:
	for type_id: String in TYPES:
		for u: Dictionary in Ground.crew_at(self, site):
			if str(u["type"]) == type_id:
				return u
	return {}


## On clean ground, looking at the trash it was on its way to: [ground point, facing], [] when there is none.
func _find_edge() -> Array:
	var here: Vector3 = lumi().global_position
	var edge: Array[int] = []
	for c: int in grid.cells_within(here.normalized(), NEAR_M.y):
		if cells.state[c] == 5 or cells.is_dirty(c):
			continue
		for o: int in grid.neighbors(c):
			if cells.is_dirty(o) and cells.state[o] != 5:
				edge.append(c)
				break
	edge.shuffle()
	for k: int in mini(edge.size(), 8):
		var mid: Vector3 = grid.centers[edge[k]]
		for o: int in grid.neighbors(edge[k]):
			if not cells.is_dirty(o) or cells.state[o] == 5:
				continue
			var at: Vector3 = ground(mid.lerp(grid.centers[o], 0.3))
			var far: float = at.distance_to(here)
			if far > NEAR_M.x and far < NEAR_M.y and _fits(at):
				return [at, (grid.centers[o] - mid).slide(mid).normalized()]
	return []


func _fits(at: Vector3) -> bool:
	var up: Vector3 = up_at(at)
	if keep_out != null and keep_out.blocks(up):
		return false
	var under: Dictionary = Ground.floor_at(self, at)
	if under.is_empty() or (under["normal"] as Vector3).dot(up) < 0.93:
		return false
	return not Ground.in_sight(self, under["pos"], 1.4, NEAR_M.x) and Ground.open_air(self, under["pos"], 0.9) \
			and Ground.no_station(self, under["pos"], 4.0)


func start() -> bool:
	if phase != NONE:
		return false
	if _spot.is_empty() or Time.get_ticks_msec() - _spot_ms > 1500:
		if not can_start():
			return false
	_freeze(_spot[0], _spot[1], _kind(_site))
	_spot = []
	return true


func _freeze(at: Vector3, facing: Vector3, like: Dictionary) -> void:
	var type_id: String = str(like.get("type", "scoopie"))
	_tier = int(like.get("tier", 0))
	_role = str(like.get("role", "clean"))
	var crew: SphereCrew = Ground.crew(self)
	var surface: SphereSurface = crew.surface if crew != null else _plain_surface()
	_bot = SphereBot.new()
	_bot.name = "IcedBot"
	add_child(_bot)
	_bot.setup(surface, at.normalized(), facing)
	var looks: Array = Economy.robot_tiers
	var look: String = str(looks[clampi(_tier, 0, looks.size() - 1)].get("look", "salvage")) if not looks.is_empty() else "salvage"
	_bot.add_visual(type_id, look)
	SphereRobotKinds.apply(_bot, type_id, _tier)
	SphereCrew.dress(_bot, type_id, _tier)
	_speed = _bot.speed
	if crew != null and crew.swarm != null:
		_bot.swarm = crew.swarm
		crew.swarm.add(_bot)
	# It takes its place on the drawn ground, then nothing on it moves any more.
	var rv: RobotVisual = _bot.visual
	rv.animate(0.0, false, 0.05)
	_bot.set_process(false)
	if rv._arm != null:
		rv._arm.rotation.x = ARM_UP
	_dim(rv, 0.25)
	_shell = MeshInstance3D.new()
	_shell.name = "Ice"
	_shell.mesh = load(SHELL % [type_id, "restored" if look == "modern" else look])
	_ice = ShaderMaterial.new()
	_ice.shader = SHELL_SHADER
	_shell.material_override = _ice
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rv.add_child(_shell)
	phase = ICE
	_t = 0.0
	_met = false
	_by_lumi = false
	_kicks = 0
	_shiver_in = 5.0
	usable(_bot, 2.5, tr("thaw it out"), _thaw, func() -> bool: return phase == ICE and not quiet())


func _plain_surface() -> SphereSurface:
	var s := SphereSurface.new(terrain.R)
	s.height_fn = terrain.height
	return s


## Its lights, the glow under it too: all of them are its own materials, and its own animation sets them again once it moves.
func _dim(rv: RobotVisual, k: float) -> void:
	if rv._ground != null:
		rv._ground.visible = k >= 1.0
	for m: StandardMaterial3D in rv._glow_mats:
		m.emission_energy_multiplier = float(m.get_meta("base", 1.0)) * k
		if not m.has_meta("lit"):
			m.set_meta("lit", m.albedo_color)
		m.albedo_color = (m.get_meta("lit") as Color) * Color(k, k, k, 1.0) if k < 1.0 else m.get_meta("lit")


func stop() -> void:
	if _errand != null:
		_errand.let_go()
		_errand = null
	if is_instance_valid(_bot):
		if world.get("interactables") != null:
			unusable(_bot)
		if _bot.swarm != null:
			_bot.swarm.remove(_bot)
		_bot.queue_free()
	_bot = null
	_shell = null
	phase = NONE


# --- What happens -------------------------------------------------------------------------------------

func _tend() -> void:
	if phase == NONE:
		return
	if not is_instance_valid(_bot):
		stop()
		ended.emit(false)
		return
	var far: float = _bot.global_position.distance_to(lumi().global_position)
	var sites: OrbitSites = Ground.sites(self)
	if far > LEFT_M or (sites != null and sites.hop != null and sites.hop.flying):
		var over: bool = phase == HOME
		stop()
		if not over:
			ended.emit(false)
		return
	match phase:
		ICE:
			if not _met and far < MET_M:
				_meet()
			if _t > ALONE_S and _errand == null:
				_call_colleague()
				if _errand == null and _t > ALONE_S + HELP_S:
					_break(false)
		HOME:
			# Home or not: when nobody looks it is one of the crew again.
			if _t > 4.0 and not Ground.in_sight(self, _bot.global_position, 1.2, 12.0):
				stop()


func _meet() -> void:
	_met = true
	state["n"] = int(state.get("n", 0)) + 1
	keep()


func _live(delta: float) -> void:
	if phase == NONE or not is_instance_valid(_bot):
		return
	RobotVisual.NearCrew.tick()  # it picks the detail of its body like any other robot
	_t += delta
	var rv: RobotVisual = _bot.visual
	match phase:
		ICE:
			_shiver_in -= delta
			var on: bool = _shiver_in < 0.0
			_ice.set_shader_parameter("shiver", 1.0 if on and not Settings.reduced_motion else 0.0)
			if on and _shiver_in + delta >= 0.0:
				_hear("ri_ice_rattle", "", -12.0)
				_dim(rv, 0.45)
			if _shiver_in < -0.55:
				_shiver_in = randf_range(7.0, 13.0)
				_dim(rv, 0.25)
			var on_way: Errand = _errand
			if on_way != null and not on_way.tick(delta):
				_errand = null  # it did not get there: another one tries
		CRACK:
			_ice.set_shader_parameter("crack", clampf(_t / 1.7, 0.0, 1.0))
			_ice.set_shader_parameter("melt", smoothstep(1.5, 4.2, _t))
			if _t > 0.95 and not _bot.is_processing():
				_dim(rv, 1.0)
				_bot.set_process(true)
				if _by_lumi:
					rv.attend = lumi().global_position + up_at(lumi().global_position) * 0.55
			# It shakes the rest off: its own springs do it.
			if _t > 1.15 and _kicks < 9 and _t > 1.15 + _kicks * 0.09:
				_kicks += 1
				if not Settings.reduced_motion:
					rv._roll_v += 2.6 * (1.0 if _kicks % 2 == 0 else -1.0) * (1.0 - _kicks / 12.0)
			if _t > 2.5 and _kicks < 100:
				_kicks = 100
				rv.nod(1.0)
				_hear("ri_iced_thanks", "robot_start", -13.0)
			if _t > 3.5:
				_go_home()
		HOME:
			_melt_on(delta)
			_bot.speed = _speed * (HURRY if _t < HURRY_S else 1.0)


## The last puddles of its shell stay where they fell.
func _melt_on(_delta: float) -> void:
	if _shell != null:
		_ice.set_shader_parameter("melt", smoothstep(-2.0, 0.7, _t))
		if _t > 0.8:
			_shell.queue_free()
			_shell = null


func _hear(ours: String, old: String, db: float) -> void:
	var far: float = _bot.global_position.distance_to(lumi().global_position)
	if far < 26.0:
		sound(ours, old, randf_range(0.96, 1.04), db - far * 0.6)


func _thaw() -> void:
	if phase != ICE:
		return
	if not _met:
		_meet()
	var model: Node = lumi().get("model") as Node
	if model != null and model.has_method("pet_reach"):
		model.call("pet_reach", 1.4)
	if _errand != null:
		_errand.let_go()
		_errand = null
	_break(true)


func _break(by_lumi: bool) -> void:
	_by_lumi = by_lumi
	_errand = null  # a colleague's "hello" ends by itself
	phase = CRACK
	_t = 0.0
	_ice.set_shader_parameter("shiver", 0.0)
	_dim(_bot.visual, 0.45)
	_hear("ri_ice_shell_crack", "ice_crack", -9.0)
	_steam()


## A breath of steam where his warmth meets the ice.
func _steam() -> void:
	var st := CPUParticles3D.new()
	st.name = "Steam"
	st.amount = 14
	st.lifetime = 1.8
	st.one_shot = true
	st.explosiveness = 0.55
	st.local_coords = true
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	st.emission_sphere_radius = 0.35
	st.direction = Vector3.UP
	st.spread = 25.0
	st.gravity = Vector3(0, 0.25, 0)
	st.initial_velocity_min = 0.15
	st.initial_velocity_max = 0.45
	st.scale_amount_min = 0.22
	st.scale_amount_max = 0.5
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st.mesh = _steam_mesh()
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	st.position.y = 0.7
	_bot.visual.add_child(st)
	st.emitting = true
	st.finished.connect(st.queue_free)


static var _puff: QuadMesh


static func _steam_mesh() -> QuadMesh:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.7))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = gt
		m.albedo_color = Color(0.96, 0.98, 1.0, 0.32)
		_puff = QuadMesh.new()
		_puff.size = Vector2.ONE
		_puff.material = m
	return _puff


func _go_home() -> void:
	var rv: RobotVisual = _bot.visual
	rv.attend = Vector3.ZERO
	if _shell != null:  # what is left of the ice does not drive along
		_shell.reparent(self)
	unusable(_bot)
	var badge := BotBadge.new()
	badge.name = "Badge"
	_bot.add_child(badge)
	badge.setup(_role, BotBadge.top_of(rv) + 0.22, _tier)
	badge.set_state(CrewTalk.MOVE)
	var crew: SphereCrew = Ground.crew(self)
	if crew != null and _site >= 0:
		var road: PackedInt32Array = crew.route(grid.cell_at(_bot.dir), Ground.hub_cell(self, _site))
		if road.size() > 1:
			var on: Dictionary = {}
			var dirs: Array[Vector3] = []
			for i: int in road.size():
				on[road[i]] = true
				if i > 0 and i < road.size() - 1:  # not onto the middle of the yard
					dirs.append(grid.centers[road[i]])
			if not dirs.is_empty():
				_bot.go_via(crew.pull_path(_bot.dir, dirs, on, "clean"))
	if not _bot.has_goal():
		_bot.go_to_point(_bot.global_position - _bot.global_basis.x * 25.0)
	phase = HOME
	_t = 0.0
	if _by_lumi:
		_say_line()
	ended.emit(_by_lumi)


func _say_line() -> void:
	if not Glim.is_found():
		return
	var lines: Array[String] = [tr("Juno: I thought it was waving."), tr("Juno: It says it was only resting."),
		tr("Juno: It asks us not to tell the others."), tr("Juno: Frozen solid, and still on duty."),
		tr("Juno: They never look at the weather first.")]
	var k: int = int(state.get("said", 0))
	if k < lines.size():
		state["said"] = k + 1
		keep()
		say(lines[k], "hint")


## Lumi walked past it for minutes: one of the crew with nothing to do comes and knocks on the ice.
func _call_colleague() -> void:
	var crew: SphereCrew = Ground.crew(self)
	if crew == null:
		return
	var at: Vector3 = _bot.global_position - _bot.global_basis.x * 1.5
	var best: Dictionary = {}
	var best_m: float = 45.0
	for u: Dictionary in crew.near_units():
		if Errand.is_free(crew, u):
			var m: float = (u["bot"] as SphereBot).global_position.distance_to(at)
			if m < best_m and Errand.can_reach(crew, u, at):
				best = u
				best_m = m
	if best.is_empty():
		return
	_errand = Errand.new()
	_errand.send(crew, best, at, _bot, _knock, 6.0 + best_m / 1.2)


func _knock() -> void:
	_hear("ri_snow_pat", "", -12.0)
	if phase == ICE and _errand != null and _errand.pats >= 3:
		_break(false)


func _exit_tree() -> void:
	if _errand != null:
		_errand.let_go()
	if is_instance_valid(_bot) and _bot.swarm != null:
		_bot.swarm.remove(_bot)


## --rime-fun=iced_bot: right before Lumi.
func dev_show() -> void:
	stop()
	var here: Vector3 = lumi().global_position
	var up: Vector3 = up_at(here)
	var fwd: Vector3 = (-lumi().global_basis.z).slide(up).normalized()
	_site = site_near(INF)
	var like: Dictionary = _kind(_site) if _site >= 0 else {}
	_freeze(here + fwd * 3.6 + fwd.cross(up) * 0.7, -fwd.rotated(up, 0.6), like)
