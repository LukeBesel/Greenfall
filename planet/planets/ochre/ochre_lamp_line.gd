class_name OchreLampLine
extends Node3D
## Sam's lamp line, the second act of Ochre's story (docs/planets/OCHRE.md "The lamp line").
## A lamp stands every 40 m along the haul roads between the eight bases (OchreHinter.roads). They
## have been dark since the mine closed. Once all eight bases are awake, Lumi walks the roads and
## each lamp wakes as he passes; every eighth one is under the trash until its hex is clean. The
## rocket meets him at the far end. With every road lit he throws the switch at the depot's signal
## tower (_switch): the whole line comes up, road by road, and every base gets a light of its own.
##
## The card's steps are in route.json with "trail": "road" (key = the road's stat, `road_key`),
## "trail": "lamp" (any first lamp) or "trail": "switch"; "haul" steps go to OchreLastHaul (_haul). This node counts the lamps in
## GameState.stats and tells the card where to go (PlanetSteps.trail).
## Saved: GameState.flags[LIT] = {road key: "0110..."}, one digit a lamp.
## Dev: --ochre-lamps=all|<n roads> lights that many roads at the start.

const DRAWINGS: String = "drawings"  # a step to the late works' boards on the depot's pad
const LIT: String = "ochre_lamps"
const DONE: String = "ochre_line_lit"      # the switch was thrown
const TOTAL: String = "ochre_lamps_lit"    # stat: lamps awake on the planet
const FIRST_STEP: String = "ochre_lamp_1"  # the act starts here: before it the lamps stay dark
const EVERY: int = 10          # road points (OchreHinter.SEG_M apart) from lamp to lamp
const FIRST: int = 4
const SIDE_M: float = OchreHinter.ROAD_W * 0.5 + 1.1
const WAKE_M: float = 13.0
const BURIED_EVERY: int = 8
const SEE_M: float = 420.0
const REFILL_M: float = 50.0
const GLOW_M: float = 2.6
const LIGHTS: int = 3
const WARM := Color(1.0, 0.62, 0.24)

var land: OchreHinter
var ready_: bool = false
## Per road: its two bases, its stat, its lamps (index range) and where its first one is along the line.
var roads: Array[Dictionary] = []

var _dir := PackedVector3Array()   # unit direction of each lamp's foot
var _xf: Array[Transform3D] = []
var _head := PackedVector3Array()  # the light itself
var _hex := PackedInt32Array()
var _road := PackedInt32Array()
var _lit := PackedByteArray()
var _wave := PackedFloat32Array()  # metres along the roads from the depot
var _posts: MultiMeshInstance3D
var _glow: MultiMeshInstance3D
var _glow_mat: ShaderMaterial
var _glow_of := PackedInt32Array() # the lamps the glow shows, in order
var _lights: Array[OmniLight3D] = []
var _at := Vector3.INF
var _t: float = 0.0
var _built: int = 0
var _switch: OchreLampSwitch
var _haul: OchreLastHaul           # the chapter after the switch
var moments: OchreMoments          # the side moments: "trail": "moment" goals go to them


func _init() -> void:
	name = "OchreLampLine"
	add_to_group("planet_trail")


static func road_key(ends: Vector2i) -> String:
	return "ochre_road_%d_%d" % [ends.x, ends.y]


func _process(delta: float) -> void:
	if land == null or not land.is_planned() or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	if not ready_:
		_build(12)
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	var pos: Vector3 = land.focus.global_position
	if open():
		_wake_near(pos)
	if _at == Vector3.INF or pos.distance_to(_at) > REFILL_M:
		_refill(pos)
	_light_near(pos)


# --- The lamps ---------------------------------------------------------------------------------

## Where every lamp stands, `n` a frame (each is fitted to the ground), then what the save had lit.
func _build(n: int) -> void:
	if roads.is_empty():
		for r: int in land.roads.size():
			var line: PackedVector3Array = land.roads[r]
			var from: int = _dir.size()
			for i: int in range(FIRST, line.size() - 2, EVERY):
				var along: Vector3 = (line[i + 1] - line[i - 1]).normalized()
				_dir.append(land._off(line[i], line[i].cross(along).normalized() * SIDE_M))
				_road.append(r)
			var ends: Vector2i = land.road_ends[r]
			var key: String = road_key(ends)
			while roads.any(func(o: Dictionary) -> bool: return o["key"] == key):
				key += "b"  # a second road between the same two bases (the ground of old saves)
			roads.append({"ends": ends, "key": key, "from": from, "n": _dir.size() - from})
	var stop: int = mini(_built + n, _dir.size())
	for k: int in range(_built, stop):
		var line2: PackedVector3Array = land.roads[_road[k]]
		var i2: int = FIRST + (k - int(roads[_road[k]]["from"])) * EVERY
		var xf: Transform3D = land._frame(_dir[k], line2[i2] - _dir[k])
		xf.origin = land.mesh_ground(_dir[k])
		var gate: bool = k == int(roads[_road[k]]["from"]) or k == int(roads[_road[k]]["from"]) + int(roads[_road[k]]["n"]) - 1
		if gate:  # the first and last of a road stand taller
			xf.basis = xf.basis.scaled_local(Vector3.ONE * 1.5)
		_xf.append(xf)
		_head.append(xf * OchreHinterProps.LAMP_AT)
		_hex.append(land.grid.cell_at(_dir[k]))
	_built = stop
	if _built < _dir.size():
		return
	_lit.resize(_dir.size())
	_plan_wave()
	_make_nodes()
	_switch = OchreLampSwitch.new()
	_switch.line = self
	add_child(_switch)
	_load()
	_haul = OchreLastHaul.new()
	add_child(_haul)
	_haul.setup(self)
	ready_ = true


func _make_nodes() -> void:
	_posts = MultiMeshInstance3D.new()
	_posts.multimesh = _multimesh(OchreHinterProps.mesh("lamp", true), false)
	_posts.set_meta("no_collide", true)
	add_child(_posts)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * GLOW_M
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = preload("res://planet/planets/ochre/ochre_lamp_glow.gdshader")
	_glow_mat.set_shader_parameter("warm", WARM)
	quad.material = _glow_mat
	_glow = MultiMeshInstance3D.new()
	_glow.multimesh = _multimesh(quad, true)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.set_meta("no_collide", true)
	add_child(_glow)
	for i: int in LIGHTS:
		var l := OmniLight3D.new()
		l.light_color = WARM
		l.omni_range = 15.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lights.append(l)


func _multimesh(mesh: Mesh, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	return mm


## How far each lamp is from the depot along the roads: the switch's light runs out in this order.
func _plan_wave() -> void:
	var at := PackedFloat32Array()
	at.resize(land.hub_dirs.size())
	at.fill(INF)
	at[0] = 0.0
	for _pass: int in roads.size():
		for r: Dictionary in roads:
			var e: Vector2i = r["ends"]
			var len_m: float = float(r["n"]) * EVERY * OchreHinter.SEG_M
			at[e.x] = minf(at[e.x], at[e.y] + len_m)
			at[e.y] = minf(at[e.y], at[e.x] + len_m)
	_wave.resize(_dir.size())
	for r2: Dictionary in roads:
		var n: int = r2["n"]
		var ends: Vector2i = r2["ends"]
		for k: int in n:
			var s: float = k * EVERY * OchreHinter.SEG_M
			var back: float = (n - 1 - k) * EVERY * OchreHinter.SEG_M
			_wave[int(r2["from"]) + k] = minf(at[ends.x] + s, at[ends.y] + back)


func base_wave(site: int) -> float:
	var best: float = 0.0 if site == 0 else INF
	for r: Dictionary in roads:
		var ends: Vector2i = r["ends"]
		if ends.x == site:
			best = minf(best, _wave[int(r["from"])])
		if ends.y == site:
			best = minf(best, _wave[int(r["from"]) + int(r["n"]) - 1])
	return best


func _load() -> void:
	var saved: Dictionary = GameState.flags.get(LIT, {})
	var dev: String = DevHooks.get_s("ochre-lamps", "")
	for r: int in roads.size():
		var bits: String = str(saved.get(roads[r]["key"], ""))
		if dev == "all" or (dev != "" and r < int(dev)):
			bits = "1".repeat(int(roads[r]["n"]))
		for k: int in mini(bits.length(), int(roads[r]["n"])):
			_lit[int(roads[r]["from"]) + k] = 1 if bits[k] == "1" else 0
		_count(r)
	_fit_card()
	_show_glow()


## A save from before the planet's own ground lies on other roads: a step whose road is not there
## counts as done, and one that asks for more lamps than its road has is met by all of them.
func _fit_card() -> void:
	for def: Dictionary in PlanetFiles.read("ochre", "route.json").get("objectives", []):
		if def.get("trail") != "road":
			continue
		var r: int = _road_of(def)
		if r < 0 or (_count(r) == int(roads[r]["n"]) and int(def["target"]) > int(roads[r]["n"])):
			GameState.stats[def["key"]] = maxi(int(GameState.stats.get(def["key"], 0)), int(def["target"]))


func _count(r: int) -> int:
	var road: Dictionary = roads[r]
	var from: int = road["from"]
	var n: int = _lit.slice(from, from + int(road["n"])).count(1)
	GameState.stats[road["key"]] = n
	GameState.stats[TOTAL] = _lit.count(1)
	return n


func _store(r: int) -> void:
	var bits: String = ""
	for k: int in int(roads[r]["n"]):
		bits += str(_lit[int(roads[r]["from"]) + k])
	var all: Dictionary = GameState.flags.get(LIT, {})
	all[roads[r]["key"]] = bits
	GameState.flags[LIT] = all


## Whether the story has come to the lamps (the saved step decides, not what the card shows).
func open() -> bool:
	if GameState.flags.get("ochre_line_open", false):
		return true
	var steps: Objectives = get_parent().get("objectives") as Objectives
	if steps == null or steps.chain.is_empty():
		return false
	for i: int in steps.chain.size():
		if steps.chain[i].get("id") == FIRST_STEP:
			if steps.step >= i:
				GameState.flags["ochre_line_open"] = true
				return true
			return false
	return false


## Under the trash until its hex is clean.
func buried(k: int) -> bool:
	return (k - int(roads[_road[k]]["from"])) % BURIED_EVERY == BURIED_EVERY - 4 and land.cells.is_dirty(_hex[k])


func _wake_near(pos: Vector3) -> void:
	for k: int in _dir.size():
		if _lit[k] == 0 and _xf[k].origin.distance_squared_to(pos) < WAKE_M * WAKE_M and not buried(k):
			_wake(k)


func _wake(k: int) -> void:
	_lit[k] = 1
	var r: int = _road[k]
	var n: int = _count(r)
	_fit_card()
	_store(r)
	_show_glow()
	Audio.play("chime", 0.8 + 0.4 * float(n) / float(roads[r]["n"]), -9.0)
	Vfx.burst("sparkle", _head[k], WARM, 0.6)
	if n == int(roads[r]["n"]):
		_road_done(r)
	else:
		_bring_rocket(r)


func _road_done(r: int) -> void:
	var ends: Vector2i = roads[r]["ends"]
	var a: String = HubPlan.hub_name("ochre", ends.x)
	var b: String = HubPlan.hub_name("ochre", ends.y)
	EventBus.toast.emit(tr("Road lit: %s to %s") % [a, b], "reward")
	Audio.play("fanfare", 1.0, -10.0)


## Past the middle of a road the rocket goes on to the base ahead, so nobody walks back for it.
func _bring_rocket(r: int) -> void:
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if sites == null or not sites.rocket_unlocked() or sites.hop.flying:
		return
	var pos: Vector3 = land.focus.global_position
	var ends: Vector2i = roads[r]["ends"]
	var near: int = ends.x if _to_base(pos, ends.x) < _to_base(pos, ends.y) else ends.y
	var from: int = sites.rocket_site()
	if near != from and _to_base(pos, near) > 250.0 and _to_base(pos, from) > 400.0:
		GameState.orbit["rocket_site"] = near


## The rocket waits at base `site` from now on, unless Lumi could see it leave or come.
func rocket_to(site: int) -> void:
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if sites == null or not sites.rocket_unlocked() or sites.hop.flying or sites.rocket_site() == site:
		return
	var pos: Vector3 = land.focus.global_position
	if _to_base(pos, site) > 250.0 and _to_base(pos, sites.rocket_site()) > 400.0:
		GameState.orbit["rocket_site"] = site


func _to_base(pos: Vector3, site: int) -> float:
	return land.hub_dirs[site].angle_to(pos.normalized()) * land.terrain.R


# --- What is seen ------------------------------------------------------------------------------

func _refill(pos: Vector3) -> void:
	_at = pos
	var near: Array[Transform3D] = []
	for k: int in _xf.size():
		if _xf[k].origin.distance_squared_to(pos) < SEE_M * SEE_M:
			near.append(_xf[k])
	_posts.multimesh.instance_count = near.size()
	for i: int in near.size():
		_posts.multimesh.set_instance_transform(i, near[i])


## A glow at every lamp awake. Custom data: x = metres from the depot (the switch's wave).
func _show_glow() -> void:
	_glow_of.clear()
	for k: int in _lit.size():
		if _lit[k] == 1:
			_glow_of.append(k)
	var mm: MultiMesh = _glow.multimesh
	mm.instance_count = _glow_of.size()
	for i: int in _glow_of.size():
		mm.set_instance_transform(i, Transform3D(Basis(), _head[_glow_of[i]]))
		mm.set_instance_custom_data(i, Color(_wave[_glow_of[i]], 0, 0))
	_glow_mat.set_shader_parameter("full", 1.0 if GameState.flags.get(DONE, false) else 0.0)


## The switch: lamps nearer the depot than this many metres are at full light, the rest dark.
func set_wave(m: float) -> void:
	_glow_mat.set_shader_parameter("wave_m", m)


## Real light on the ground from the few lamps nearest Lumi, in the dark hours.
func _light_near(pos: Vector3) -> void:
	var sky: SkyDirector = get_parent().get("sky_director") as SkyDirector
	var dark: float = TownLife.dusk(sky.time_of_day) if sky != null else 0.0
	_glow_mat.set_shader_parameter("dark", dark)
	_switch.set_dark(dark)
	var near: Array = []
	if dark > 0.05:
		for k: int in _glow_of:
			var d: float = _head[k].distance_squared_to(pos)
			if d < 70.0 * 70.0:
				near.append([d, k])
		near.sort()
	for i: int in LIGHTS:
		_lights[i].visible = i < near.size()
		if i < near.size():
			_lights[i].global_position = _head[near[i][1]]
			_lights[i].light_energy = 2.2 * dark


# --- What the card asks (PlanetSteps.trail) ------------------------------------------------------

func _road_of(def: Dictionary) -> int:
	for r: int in roads.size():
		if roads[r]["key"] == def.get("key"):
			return r
	return -1


## The lamp to go to next: the nearest dark one of the road, or of the depot's roads for the first.
func next_lamp(def: Dictionary) -> int:
	if not ready_:
		return -1
	var pos: Vector3 = land.focus.global_position
	var r: int = _road_of(def)
	var best: int = -1
	var best_d: float = INF
	for k: int in _dir.size():
		if _lit[k] == 1 or (r >= 0 and _road[k] != r) or (r < 0 and k != 0):
			continue
		var d: float = _xf[k].origin.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = k
	return best


## The base this step starts from when Lumi is too far away to walk there: "from" in route.json.
func trail_site(def: Dictionary) -> int:
	if not ready_:
		return -1
	if str(def.get("trail")) == "moment":
		return moments.trail_site(def) if moments != null else -1
	if str(def.get("trail")) == "haul":
		return _haul.trail_site(def)
	var site: int = int(def.get("from", 0))
	var pos: Vector3 = land.focus.global_position
	var sites: OrbitSites = OrbitSites.of(get_parent())
	if sites == null or not sites.rocket_unlocked() or _to_base(pos, site) < 320.0:
		return -1
	var k: int = next_lamp(def) if str(def.get("trail")) not in ["switch", DRAWINGS] else -1
	if k >= 0 and _xf[k].origin.distance_to(pos) < 700.0:
		return -1
	return _start_base(def, site)


## The end of the road with a dark lamp near it: `from`, unless Lumi left the road half lit from there.
func _start_base(def: Dictionary, from: int) -> int:
	var r: int = _road_of(def)
	if r < 0:
		return from
	var ends: Vector2i = roads[r]["ends"]
	var other: int = ends.y if ends.x == from else ends.x
	return other if _dark_gap(r, other) < _dark_gap(r, from) - 300.0 else from


func _dark_gap(r: int, site: int) -> float:
	var best: float = INF
	for k: int in range(int(roads[r]["from"]), int(roads[r]["from"]) + int(roads[r]["n"])):
		if _lit[k] == 0:
			best = minf(best, _to_base(_xf[k].origin, site))
	return best


func trail_target(def: Dictionary) -> Variant:
	if not ready_:
		return null
	if trail_site(def) >= 0:
		var sites: OrbitSites = OrbitSites.of(get_parent())
		if sites.rocket_spot.visible:
			return sites.rocket_spot.global_position
	if str(def.get("trail")) == "moment":
		return moments.trail_target(def) if moments != null else null
	if str(def.get("trail")) == "haul":
		return _haul.trail_target(def)
	if str(def.get("trail")) == "switch":
		return _switch.spot()
	if str(def.get("trail")) == DRAWINGS:
		var late: LateWorks = LateWorks.of(get_parent())
		return late.first_board() if late != null else null
	var k: int = next_lamp(def)
	return _xf[k].origin if k >= 0 else null


## The hex to clean when the next lamp is under the trash and Lumi stands by it (-1: none).
func trail_hex(def: Dictionary) -> int:
	if str(def.get("trail")) in ["haul", "moment", DRAWINGS]:
		return -1
	var k: int = next_lamp(def)
	return _hex[k] if k >= 0 and buried(k) and _xf[k].origin.distance_to(land.focus.global_position) < 20.0 else -1


## The test player could not clean that hex: light the lamp for it (tools/autoplay.gd says so in its log).
func skip_hex(def: Dictionary) -> void:
	var k: int = next_lamp(def)
	if k >= 0:
		_wake(k)


# --- Finished for the player (PuzzleHelp) ----------------------------------------------------------

## From anywhere: a road's lamps are all known here, near or far. The switch at the depot is one press
## and a film, so it stays the player's own.
func can_skip_step(def: Dictionary) -> bool:
	if not ready_ or not open():
		return false
	match str(def.get("trail")):
		"haul":
			return _haul.can_skip_drive(def)
		"lamp", "road":
			return not _dark_ones(def).is_empty()
	return false


## As many lamps as the step asks for, on from the base it starts at. The trash over a buried one stays.
func skip_step(def: Dictionary) -> void:
	if not can_skip_step(def):
		return
	if str(def.get("trail")) == "haul":
		_haul.skip_drive(def)
		return
	# One wake at the end counts, saves and shows them all: each one reads route.json and redraws the glow.
	var dark: Array[int] = _dark_ones(def)
	var need: int = clampi(int(def.get("target", 1)) - int(GameState.stats.get(def.get("key"), 0)), 1, dark.size())
	for i: int in need - 1:
		_lit[dark[i]] = 1
	_wake(dark[need - 1])
	_bring_rocket(_road[dark[need - 1]])


func _is_met(def: Dictionary) -> bool:
	return int(GameState.stats.get(def.get("key"), 0)) >= int(def.get("target", 1))


## The dark lamps a step still asks about, in walking order from its base.
func _dark_ones(def: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if _is_met(def):
		return out
	var r: int = _road_of(def)
	if r < 0:  # "light the first lamp": see next_lamp
		if str(def.get("trail")) == "lamp" and not _lit.is_empty() and _lit[0] == 0:
			out.append(0)
		return out
	for k: int in range(int(roads[r]["from"]), int(roads[r]["from"]) + int(roads[r]["n"])):
		if _lit[k] == 0:
			out.append(k)
	if (roads[r]["ends"] as Vector2i).x != int(def.get("from", 0)):
		out.reverse()
	return out


## For the test player: whether E is wanted at the marker (tools/autoplay.gd).
func trail_press(def: Dictionary) -> bool:
	if str(def.get("trail")) == "moment":
		return moments != null and moments.trail_press(def)
	return str(def.get("trail")) == "switch" or (str(def.get("trail")) == "haul" and _haul.trail_press(def))
