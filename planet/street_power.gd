class_name StreetPower
extends Node3D
## [world3] Owner rule: "When you land there can't be working things like streetlamps. Only
## broken-down things you fix with parts and cubes." Every street light of the district starts
## dead: street lamp heads are cold glass, neon shop signs are dark tubes (several hang askew off
## one bracket), string lights across the streets are dark bulbs. They come back through progress
## you pay for, each with a little moment (the sign swings level, a few stutters, then on):
##   - a light on a hex whose HexLevels reach Sustained (4) comes on (the district's own grid),
##   - the block round a base comes on with that base at hub level 3 ("Restored": its own feed).
## The yard's own lights are Hub builds (the "Yard Lamps", data/camp.json) and hub-level layers in
## planet/street_dressing.gd; they flicker on with PowerFx too. Nothing is saved here: the state is
## derived from hex levels and the hub level, so old saves keep what they had earned.
##
## A group is one light (or a few bits that share a hex): {at, hex, node, mats, lights, tilt, on}.
## mats use a shared `power` uniform, lights are Light3Ds (shown when on),
## node (optional) gets `tilt` while dead and swings back to its home transform when powered.

const StreetLantern := preload("res://planet/street_lantern.gd")
const SUSTAINED: int = 4
const HUB_LEVEL: int = 3
const HUB_RADIUS: float = 30.0

var field: HexField
var hex_levels: HexLevels
var hub_level: int = 1
var _groups: Array[Dictionary] = []
var _wave: int = 0


## Registers lights collected by a builder (CityView.power_groups, StreetDressing.power_groups).
func add_groups(list: Array) -> void:
	for g: Dictionary in list:
		if not g.has("hex"):
			g["hex"] = field.owner_hex(g["at"]) if field else -1
		g["on"] = false
		g["init"] = false  # the first apply() puts it in its real state, whatever that is
		_groups.append(g)


## Lamp heads ([Transform3D, Color], e.g. CityView.lamp_bulbs): one dead-bulb MultiMesh per hex.
func add_bulbs(list: Array) -> void:
	var by: Dictionary = {}
	for it: Array in list:
		var h: int = field.owner_hex((it[0] as Transform3D).origin) if field else -1
		if not by.has(h):
			by[h] = []
		(by[h] as Array).append(it)
	var mesh: Mesh = StreetLantern.panes()
	for h: int in by:
		var items: Array = by[h]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = items.size()
		var c := Vector3.ZERO
		for i: int in items.size():
			mm.set_instance_transform(i, items[i][0])
			mm.set_instance_color(i, items[i][1])
			c += (items[i][0] as Transform3D).origin
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/street_glass.gdshader")
		m.set_shader_parameter("energy", 3.0)
		m.set_shader_parameter("power", 0.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "LampHeads%d" % h
		mmi.multimesh = mm
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 200.0
		mmi.visibility_range_end_margin = StreetDressing.VIS_MARGIN  # [v8bld]
		mmi.set_meta("street_power", true)
		add_child(mmi)
		# [a2] A working lamp lights the ground: a warm pool under each head (lamp_pool.gdshader, one
		# MultiMesh a hex), switched with the heads; the nearest few also get a real light (_process).
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		pm.mesh = _pool_mesh()
		pm.instance_count = items.size()
		var spots: Array[Vector3] = []
		for i: int in items.size():
			var o: Vector3 = (items[i][0] as Transform3D).origin
			spots.append(o)
			pm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(POOL_R, 1.0, POOL_R)), Vector3(o.x, POOL_Y, o.z)))
		var pmat := ShaderMaterial.new()
		pmat.shader = preload("res://art/shaders/lamp_pool.gdshader")
		pmat.set_shader_parameter("power", 0.0)
		var pmi := MultiMeshInstance3D.new()
		pmi.name = "LampPools%d" % h
		pmi.multimesh = pm
		pmi.material_override = pmat
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.visibility_range_end = 120.0
		pmi.visibility_range_end_margin = StreetDressing.VIS_MARGIN
		pmi.visible = false
		add_child(pmi)
		_pool_mats.append(pmat)
		_last_sheen = -1.0
		add_groups([{"at": c / float(items.size()), "hex": h, "mats": [m, pmat], "lights": [], "lamps": spots, "heads": mmi, "pool": pmi, "bulbs": items}])
	_split_heads()


const POOL_R: float = 9.0   # metres across (the art-light track's night: a lamp reaches 8-10 m)
const POOL_Y: float = 0.037  # 7 mm above the asphalt, below flattened packets and cans
## Real lights for the nearest working lamps, by quality (Low .. Ultra): the perf track's budget for
## street lamps (all tracks together 16 on High, 4 on Low; engine limits, not yet measured on a Mac).
const OMNIS_Q: Array[int] = [2, 6, 12, 12]
const OMNI_ENERGY: float = 2.4
var _dead: MultiMeshInstance3D = null
var _dead_groups := PackedInt32Array()  # the groups whose heads it holds
var _pool_mats: Array[ShaderMaterial] = []
var _last_sheen: float = -1.0
var _omnis: Array[OmniLight3D] = []
var _omni_t: float = 0.0
var _sky: Variant = null
var _sky_looked: bool = false
static var _pool_quad: ArrayMesh


static func _pool_mesh() -> ArrayMesh:
	if _pool_quad == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Array in [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(q[0]) + 0.5, float(q[1]) + 0.5))
			st.add_vertex(Vector3(float(q[0]), 0.0, float(q[1])))
		_pool_quad = st.commit()
	return _pool_quad


## How much the lamps show: 0 by day, 1 at night (the sky director's daylight; 1 where there is none).
func _night() -> float:
	if not _sky_looked:
		_sky_looked = true
		var found: Array[Node] = get_tree().root.find_children("*", "SkyDirector", true, false) if is_inside_tree() else []
		_sky = found[0] if not found.is_empty() else null
	if is_instance_valid(_sky) and _sky is SkyDirector:
		return 1.0 - smoothstep(0.15, 0.6, (_sky as SkyDirector).daylight)
	return 1.0


## The lamps' light: the pools follow day and night, and a few real lights sit at the working
## lamps nearest the camera, moved as it moves and eased so the hand-over does not pop.
func _process(delta: float) -> void:
	if _pool_mats.is_empty():
		return
	var night: float = _night()
	# At sunset the second sun can still register full daylight. Let the reflection
	# appear with the shop windows while real lights continue to follow daylight.
	var sheen := night
	if is_instance_valid(_sky) and _sky is SkyDirector:
		sheen = maxf(night, TownLife.dusk((_sky as SkyDirector).time_of_day) * 0.64)
	if sheen != _last_sheen:
		_last_sheen = sheen
		for m: ShaderMaterial in _pool_mats:
			m.set_shader_parameter("night", sheen)
		_show_pools()
	var omnis: int = OMNIS_Q[clampi(Settings.quality, 0, 3)]
	_omni_t -= delta
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if _omni_t <= 0.0 and cam != null:
		_omni_t = 0.4
		var cp: Vector3 = to_local(cam.global_position)
		var near: Array = []
		for g: Dictionary in _groups:
			if g["on"] and g.has("lamps"):
				for o: Vector3 in g["lamps"]:
					var d: float = o.distance_squared_to(cp)
					if d < 60.0 * 60.0:
						near.append([d, o])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		while _omnis.size() < mini(omnis, near.size()):
			var l := OmniLight3D.new()
			l.light_color = Color("ffc98a")
			l.omni_range = 9.0
			l.omni_attenuation = 1.5
			l.shadow_enabled = false
			l.distance_fade_enabled = true
			l.distance_fade_begin = 40.0
			l.distance_fade_length = 10.0
			l.light_energy = 0.0
			l.set_meta("want", 0.0)
			add_child(l)
			_omnis.append(l)
		var taken: Dictionary = {}
		# a light that already stands at one of the nearest lamps stays; the others move
		for l: OmniLight3D in _omnis:
			l.set_meta("want", 0.0)
			for k: int in mini(omnis, near.size()):
				if not taken.has(k) and l.position.distance_squared_to((near[k][1] as Vector3) - Vector3(0, 0.25, 0)) < 0.01:
					taken[k] = true
					l.set_meta("want", 1.0)
					break
		for k: int in mini(omnis, near.size()):
			if taken.has(k):
				continue
			for l: OmniLight3D in _omnis:
				if float(l.get_meta("want")) == 0.0 and l.light_energy < 0.02:
					l.position = (near[k][1] as Vector3) - Vector3(0, 0.25, 0)
					l.set_meta("want", 1.0)
					break
	for l: OmniLight3D in _omnis:
		l.light_energy = move_toward(l.light_energy, OMNI_ENERGY * night * float(l.get_meta("want")), delta * OMNI_ENERGY * 2.0)
		l.visible = l.light_energy > 0.01


## By day, and under a dead lamp, a pool adds black to the ground: a draw call each for nothing.
func _show_pools() -> void:
	for g: Dictionary in _groups:
		if g.has("pool"):
			(g["pool"] as MultiMeshInstance3D).visible = g["on"] and _last_sheen > 0.0


## Low: the dead heads of all hexes in one batch, since cold glass is the same everywhere. A hex's
## own batch shows once its lamps have power. The other presets keep a batch a hex.
func _split_heads() -> void:
	var low: bool = Settings.quality == Settings.Quality.LOW
	var dead: Array = []
	var which := PackedInt32Array()
	for i: int in _groups.size():
		var g: Dictionary = _groups[i]
		if g.has("heads"):
			(g["heads"] as MultiMeshInstance3D).visible = g["on"] or not low
			if low and not g["on"]:
				dead.append_array(g["bulbs"])
				which.append(i)
	if which == _dead_groups:
		return
	_dead_groups = which
	if _dead == null:
		_dead = MultiMeshInstance3D.new()
		_dead.name = "DeadHeads"
		_dead.multimesh = MultiMesh.new()
		_dead.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_dead.multimesh.use_colors = true
		_dead.multimesh.mesh = StreetLantern.panes()
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/street_glass.gdshader")
		m.set_shader_parameter("energy", 3.0)
		m.set_shader_parameter("power", 0.0)
		_dead.material_override = m
		_dead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dead.set_meta("street_power", true)
		add_child(_dead)
	_dead.visible = not dead.is_empty()
	_dead.multimesh.instance_count = dead.size()
	for i: int in dead.size():
		_dead.multimesh.set_instance_transform(i, dead[i][0])
		_dead.multimesh.set_instance_color(i, dead[i][1])


func setup(p_field: HexField, p_levels: HexLevels, p_hub_level: int) -> void:
	field = p_field
	hex_levels = p_levels
	hub_level = p_hub_level
	if not Settings.changed.is_connected(_split_heads):
		Settings.changed.connect(_split_heads)
	if not EventBus.hex_level_changed.is_connected(_on_hex_level):
		EventBus.hex_level_changed.connect(_on_hex_level)


func group_count() -> int:
	return _groups.size()


func lit_count() -> int:
	var n: int = 0
	for g: Dictionary in _groups:
		if g["on"]:
			n += 1
	return n


func powered(g: Dictionary) -> bool:
	if hub_level >= HUB_LEVEL and Vector2(g["at"].x, g["at"].z).length() <= HUB_RADIUS:
		return true
	var h: int = int(g["hex"])
	return h >= 0 and hex_levels != null and hex_levels.level_of(h) >= SUSTAINED


func set_hub_level(l: int, animate: bool) -> void:
	hub_level = l
	apply(animate)


func _on_hex_level(_hid: int, _level: int) -> void:
	apply(true)


## Switches every group to its state; live (animate) ones flicker on one after another.
func apply(animate: bool) -> void:
	var k: int = 0
	_wave += 1
	for g: Dictionary in _groups:
		var want: bool = powered(g)
		if want == g["on"] and g["init"]:
			continue
		var live: bool = g["init"]
		g["on"] = want
		g["init"] = true
		if animate and live and want:
			PowerFx.flicker_on(self, g["mats"], g["lights"], 0.25 + k * 0.35 + randf() * 0.2, g.get("node"), g.get("home"), g["at"])
			k += 1
		else:
			PowerFx.set_power(g["mats"], g["lights"], want)
			var n: Variant = g.get("node")
			if n is Node3D and is_instance_valid(n):
				(n as Node3D).transform = g["home"] if want else g.get("tilt", g["home"])
	_split_heads()
	_show_pools()
