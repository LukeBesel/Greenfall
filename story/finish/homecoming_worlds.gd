class_name HomecomingWorlds
extends Node3D
## The way home in the true ending (story/homecoming.gd): the rocket passes each of the five worlds, close.
## A picture opens on the world as it was found, it turns into what it is now, and one thing that belongs to
## it comes to life. Framings and times: data/homecoming.json. Built on a SpaceStage as a set of its own.

const SET := "worlds"
const AT := Vector3(4000, 0, 0)
const R := 100.0
const PATH := "res://data/homecoming.json"

static var _cfg: Dictionary = {}

var stage: SpaceStage
var ship: RocketModel
var globes: Array[PlanetGlobe] = []
var _own: Array[ShaderMaterial] = []  # each world's own thing (its `k` 0..1)


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cfg = d if d is Dictionary else {"worlds": []}
	return _cfg


static func list() -> Array:
	return cfg()["worlds"]


## How far back the world has come at second `t` of its picture: 0 as it was, 1 as it is.
static func healed(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - float(cfg()["before_s"])) / float(cfg()["heal_s"]), 0.0, 1.0))


static func extra(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - float(cfg()["extra_at"])) / float(cfg()["extra_s"]), 0.0, 1.0))


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## An empty set on the stage; then `await raise(...)`.
static func on(st: SpaceStage) -> HomecomingWorlds:
	var w := HomecomingWorlds.new()
	w.stage = st
	st._new_set(SET, AT).add_child(w)
	return w


## Builds the five worlds; `frame`: waited for between two (a null signal: all at once).
func raise(frame: Signal = Signal()) -> void:
	for d: Dictionary in list():
		var g := PlanetGlobe.new()
		g.radius = R
		g.lod_fixed = 2 if Settings.quality >= Settings.Quality.MEDIUM else 1
		g.spin_scale = 0.0 if Settings.reduced_motion else 0.25
		g.visible = false
		var turn: Vector3 = v3(d["turn"])
		g.rotation_degrees = turn
		add_child(g)
		g.setup(str(d["id"]), 0.0)
		var sun: Vector3 = v3(d["sun"]).normalized()
		g.set_sun_dirs(sun, sun.rotated(Vector3.UP, 0.24))
		var light: Dictionary = PlanetGlobe.sun_light(str(d["id"]))
		g.set_sun_colors(light["a"] * float(d["bright"]), light["b"] * float(d["bright"]))
		g.process_mode = PROCESS_MODE_DISABLED
		globes.append(g)
		_own.append(_thing(g, d))
		if not frame.is_null():
			await frame


## Poses picture `i` at its second `t` of `dur`.
func pose(i: int, t: float, dur: float) -> void:
	var d: Dictionary = list()[i]
	for k: int in globes.size():
		globes[k].visible = k == i
		# The others wait with their best side in place instead of turning away unseen.
		globes[k].process_mode = PROCESS_MODE_INHERIT if k == i else PROCESS_MODE_DISABLED
	globes[i].set_restoration(healed(t))
	if _own[i]:
		# Anvil's smoke goes as the world heals; everything else comes a little after.
		_own[i].set_shader_parameter("k", healed(t) if str(d["id"]) == "anvil" else extra(t))
	var u: float = 0.5 if Settings.reduced_motion else clampf(t / dur, 0.0, 1.0)
	var eye: Vector3 = v3(d["eye"][0]).lerp(v3(d["eye"][1]), u)
	var look: Vector3 = v3(d["look"][0]).lerp(v3(d["look"][1]), u)
	stage.aim(AT + eye, AT + look, lerpf(d["fov"][0], d["fov"][1], u))
	stage.set_sun(-v3(d["sun"]))
	if ship:
		var a: Vector3 = v3(d["ship"][0])
		var b: Vector3 = v3(d["ship"][1])
		var up: Vector3 = Vector3(signf(b.x - a.x) * 0.35, 1.0, 0.0).normalized()
		ship.transform = Transform3D(Basis.looking_at((b - a).normalized(), up, true).scaled(Vector3.ONE * float(d["ship_size"])), a.lerp(b, u))


## The one thing that belongs to a world: Verdance's city lights, Ochre's blue thread, Tidewell's lit
## harbours, Rime's northern lights, the smoke that clears from Anvil.
func _thing(g: PlanetGlobe, d: Dictionary) -> ShaderMaterial:
	match str(d["id"]):
		"verdance", "tidewell":
			var m: ShaderMaterial = _shell(g, 1.002, preload("res://story/finish/homecoming_lights.gdshader"))
			m.set_shader_parameter("harbours", str(d["id"]) == "tidewell")
			return m
		"ochre":
			var m: ShaderMaterial = _shell(g, 1.002, preload("res://story/finish/homecoming_river.gdshader"))
			m.set_shader_parameter("spring", v3(d["spring"]))
			m.set_shader_parameter("reach", float(d["reach"]))
			return m
		"rime":
			return _aurora(g)
		"anvil":
			for embers: MultiMeshInstance3D in g._multis:
				embers.visible = false  # one drifted past the camera as a red blur
			return _shell(g, 1.02, preload("res://story/finish/homecoming_smog.gdshader"))
	return null


## A thin shell that turns with the ground. The globe itself hands it the suns, the seed and the detail.
func _shell(g: PlanetGlobe, r: float, shader: Shader) -> ShaderMaterial:
	var mi: MeshInstance3D = g._sphere_node(r, shader)
	mi.mesh = PlanetGlobe._sphere(r, 2)  # fine enough never to dip under the ground
	var m: ShaderMaterial = mi.material_override
	m.render_priority = 1
	m.set_shader_parameter("seed", float(PlanetGlobe.config(g.planet_id).get("seed", 0.0)))
	g._body.add_child(mi)
	m.set_shader_parameter("octaves", PlanetGlobe.OCTAVES[g.lod_fixed])
	g._sync()
	return m


## Three wavering curtains round the pole.
func _aurora(g: PlanetGlobe) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 360
	for ring: int in 3:
		var lat: float = deg_to_rad(64.0 + ring * 5.5)
		for i: int in n:
			for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var u: float = (i + v.x) / n
				var a: float = u * TAU
				var l: float = lat + 0.035 * sin(a * 5.0 + ring * 2.0) + 0.018 * sin(a * 13.0 + ring) + 0.008 * sin(a * 31.0)
				var dir := Vector3(cos(a) * cos(l), sin(l), sin(a) * cos(l))
				st.set_uv(Vector2(u + ring * 0.37, v.y))
				st.add_vertex(dir * (1.012 + v.y * 0.16))
	var mi := MeshInstance3D.new()
	mi.name = "Aurora"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://story/finish/homecoming_aurora.gdshader")
	m.render_priority = 3
	m.set_shader_parameter("still", 1.0 if Settings.reduced_motion else 0.0)
	mi.material_override = m
	g._tilt.add_child(mi)
	return m
