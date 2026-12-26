extends "res://planet/planets/rime/jobs/rime_job.gd"
## Mess Hall: the cook's menu once more. The chalk board by the hall door gives the recipe the way a cook
## thinks of it. Lumi lights the field stove, works out what each line means, gets the things from round the
## yard (each comes loose in its own way), carries them one at a time and drops them in the pot. A wrong
## thing is fished out again and laid on the kitchen bench. The last line is smudged: the word for it is
## scratched into the long table under the snow, and pinned up by the spice shelf. Then he rings for dinner.
## What may happen when: soup_rules.gd. Models: soup_props.gd, soup_food.gd.
##
## Everything stands in the base's own space (plain metres round the yard), under _yard.

const Rules := preload("res://planet/planets/rime/jobs/soup_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/soup_props.gd")
const Food := preload("res://planet/planets/rime/jobs/soup_food.gd")

## x, z and turn (degrees) of each thing.
const PLACES: Dictionary = {
	"pot": [-5.2, -14.2, 0.0], "board": [-2.75, -15.3, -6.0], "bench": [-7.6, -16.55, 0.0],
	"pile": [-11.6, -15.6, 8.0], "herring": [-15.2, -15.2, 38.0], "potatoes": [-8.2, -11.6, 0.0],
	"onions": [-12.6, 1.2, 30.0], "carrots": [12.4, 9.6, -20.0], "water": [11.3, -12.3, -35.0],
	"shelf": [5.5, -16.6, 0.0], "note": [3.3, -16.45, 0.0], "table": [6.7, -12.75, -15.0], "bell": [4.2, -14.6, 0.0],
}
const REACH: Dictionary = {"pot": 2.6, "board": 2.1, "bench": 2.0, "pile": 2.4, "herring": 2.3, "potatoes": 2.2,
	"onions": 2.4, "carrots": 2.7, "water": 2.3, "note": 1.9, "table": 2.9, "bell": 2.0}
## The broth after each thing: [colour, deep colour, height, radius, fat].
const BROTHS: Array = [
	[Color("#3a2618"), Color("#2a1a10"), 0.85, 0.7, 0.0],
	[Color("#7a4a1e"), Color("#50300f"), 0.862, 0.72, 0.9],
	[Color("#96621f"), Color("#5f3a12"), 0.866, 0.72, 1.0],
	[Color("#b06a22"), Color("#7a4210"), 1.02, 0.795, 0.8],
	[Color("#b98740"), Color("#875a22"), 1.045, 0.8, 0.6],
	[Color("#a96d20"), Color("#754512"), 1.06, 0.805, 0.9],
	[Color("#b87c24"), Color("#805012"), 1.07, 0.805, 1.0],
]
const IN_HAND: Dictionary = {
	"carrots": [Vector3(0, 1.62, -0.05), Vector3.ZERO], "onions": [Vector3(0.52, 1.78, -0.05), Vector3(0, 0, -PI * 0.5)],
	"water": [Vector3(0, 1.6, 0), Vector3.ZERO], "potatoes": [Vector3(0, 1.62, 0), Vector3.ZERO],
	"herring": [Vector3(0, 2.05, 0), Vector3.ZERO], "jar": [Vector3(0, 1.62, 0), Vector3.ZERO], "log": [Vector3(0, 1.62, 0), Vector3.ZERO],
}
const NEAR_M: float = 60.0
const DROP_M: float = 48.0  # further from the stove than this he has put it down
const HALL := Vector3(0, 0, -21.5)

var rules: Rules
var _yard: Node3D
var _at: Dictionary = {}  # place -> Node3D
var _busy: bool = false
var _poll: float = 0.0
var _near: bool = false

var _broth: MeshInstance3D
var _floats: Node3D
var _ladle: Node3D
var _steam: CPUParticles3D
var _smoke: CPUParticles3D
var _fire: MeshInstance3D
var _light: OmniLight3D
var _spin: float = 0.0
var _turned: float = 0.0
var _boil: float = 0.0
var _boil_to: float = 0.0

var _writing: Node3D
var _on_bench: Node3D
var _held: Node3D
var _jars: Array[Node3D] = []
var _carrots: Array[Node3D] = []
var _lid: Node3D
var _onions: Node3D
var _rime_on: Array[Node3D] = []
var _swing: Vector2 = Vector2.ZERO  # angle and speed of the onions on their hook
var _swing_axis := Vector3.RIGHT
var _handle: Node3D
var _pail: Node3D
var _spill: MeshInstance3D
var _wedges: Array[Node3D] = []
var _dish: Node3D
var _crack: Node3D
var _ice_body: StaticBody3D  # gone with the ice
var _door: Node3D
var _fish: Node3D
var _snow: Array[Node3D] = []
var _rope: Node3D
var _feast: Node3D
var _panes: Array[MeshInstance3D] = []
var _chimney: CPUParticles3D


# --- Where it stands -------------------------------------------------------------------------------

func plan() -> Array:
	var out: Array = []
	for id: String in ["carrots", "onions", "water", "potatoes", "herring", "shelf", "bell"]:
		var p: Vector3 = _point(id)
		out.append([p.x, p.y, p.z, 0])
	return out


func _point(id: String) -> Vector3:
	return base_point(PLACES[id][0], PLACES[id][1])


func lay_out() -> void:
	rules = Rules.new(state(), {"hint_after": step.get("hint_after", 2), "right": _right_jar()})
	if all_done():
		_as_if_done()
	_yard = Node3D.new()
	_yard.name = "Kitchen"
	add_child(_yard)
	_yard.global_transform = base().global_transform
	for id: String in PLACES:
		var n := Node3D.new()
		n.name = id.capitalize()
		_yard.add_child(n)
		var x: float = PLACES[id][0]
		var z: float = PLACES[id][1]
		n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(PLACES[id][2])), Vector3(x, base().ground_y(x, z), z))
		_at[id] = n
		make_room(n.global_position, 4.0 if id in ["table", "pot", "carrots"] else 3.2)
	_build_stove()
	_build_board()
	_build_bench()
	_build_shelf()
	if not await _base_frame():
		return
	_build_sources()
	if not await _base_frame():
		return
	_build_table()
	_build_hall()
	_dress_pot()
	_dress_board()
	_dress_bench()
	_dress_hand()
	if all_done():
		_serve(true)


## An older save whose hall was already awake, or all of it cooked: everything stands as after the dinner.
func _as_if_done() -> void:
	rules.s.merge({"read": true, "fire": true, "stir": Rules.STIRS, "swept": Rules.SWEEPS, "note": true, "hand": "", "bench": [],
		"jar": _right_jar(), "pot": Array(Rules.ORDER), "work": Rules.WORK.duplicate()}, true)


func _exit_tree() -> void:
	if is_instance_valid(_held):
		_held.queue_free()


func _right_jar() -> String:
	return str(step.get("right", "dill"))


func _food(id: String) -> Dictionary:
	for f: Dictionary in step["food"]:
		if f["id"] == id:
			return f
	return {}


func _model() -> PatchModel:
	return lumi() as PatchModel if on_stage() else lumi().get("model") as PatchModel


## A thing with E. words: a Callable that says what E does, translated.
func _offer(id: String, node: Node3D, reach: float, words: Callable, on_use: Callable, can: Callable = Callable()) -> void:
	node.set_meta("soup", id)
	usable(node, reach, words, on_use, func() -> bool: return due() and not _busy and not all_done() and (not can.is_valid() or bool(can.call())))


func _wren(text: String) -> void:
	if text != "":
		Subtitles.say(tr(text), "wren")


func _solid(id: String, at: Vector3, size: Vector3) -> StaticBody3D:
	return TideProps.solid_box(_at[id], Vector3.ZERO, Basis(), at, size)


# --- Building ---------------------------------------------------------------------------------------

func _build_stove() -> void:
	var at: Node3D = _at["pot"]
	at.add_child(Props.stove())
	TideProps.solid_cyl(at, Vector3.ZERO, Basis(), Vector3.ZERO, Vector3(0, 1.2, 0), 1.12)
	_fire = Props.shine(Vector2(0.64, 0.38), 1.0, 1.5)
	_fire.position = Vector3(0, 0.44, 0.915)
	at.add_child(_fire)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.28)
	_light.omni_range = 5.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 0.8, 1.7)
	at.add_child(_light)
	_broth = Props.broth()
	at.add_child(_broth)
	_floats = Node3D.new()
	at.add_child(_floats)
	_ladle = Props.ladle()
	_ladle.rotation.y = -0.6
	at.add_child(_ladle)
	_steam = Props.steam(14, 0.4, 1.5, Color(0.97, 0.96, 0.93, 0.55))
	_steam.position.y = 1.2
	at.add_child(_steam)
	_smoke = Props.steam(8, 0.05, 1.3, Color(0.72, 0.74, 0.78, 0.36))
	_smoke.position = Vector3(0, 3.25, -1.06)
	at.add_child(_smoke)
	_offer("pot", at, REACH["pot"], _pot_words, _use_pot, func() -> bool: return rules.s.get("read", false) and rules.at_pot() != "")
	var pile: Node3D = _at["pile"]
	pile.add_child(Props.log_rack())
	_solid("pile", Vector3(0, 0.8, 0), Vector3(2.1, 1.6, 1.0))
	_solid("pile", Vector3(1.55, 0.25, 0.35), Vector3(0.5, 0.5, 0.5))
	_offer("pile", pile, REACH["pile"], func() -> String: return tr("take a log") if rules.hand() == "" else tr("put the log back"), _use_pile,
		func() -> bool: return rules.s.get("read", false) and (rules.hand() == Rules.LOG or rules.hand() == "" and not rules.burning()))


func _build_board() -> void:
	var at: Node3D = _at["board"]
	at.add_child(Props.board())
	_solid("board", Vector3(0, 1.0, -0.35), Vector3(1.65, 2.0, 0.8))
	_offer("board", at, REACH["board"], func() -> String: return tr("read the cook's board"), _use_board)
	_writing = Node3D.new()
	at.add_child(_writing)


func _build_bench() -> void:
	_at["bench"].add_child(Props.bench())
	_solid("bench", Vector3(0, 0.4, 0), Vector3(2.7, 0.8, 0.75))
	_on_bench = Node3D.new()
	_at["bench"].add_child(_on_bench)
	_offer("bench", _at["bench"], REACH["bench"], _bench_words, _use_bench,
		func() -> bool: return rules.hand() not in ["", Rules.LOG] or rules.hand() == "" and not rules.bench().is_empty())


func _build_shelf() -> void:
	var jars: Array = step["jars"]
	var at: Node3D = _at["shelf"]
	at.add_child(Props.shelf(jars.size()))
	_solid("shelf", Vector3(0, 0.45, 0), Vector3(jars.size() * Props.JAR_GAP + 0.3, 0.9, 0.5))
	for k: int in jars.size():
		var spot := Node3D.new()
		at.add_child(spot)
		spot.position = Props.jar_at(k, jars.size())
		var jar: Node3D = Props.jar(Color(str(jars[k]["tint"])))
		spot.add_child(jar)
		_jars.append(jar)
		# TRANSLATORS: %s is a standalone ingredient, e.g. dill or dried raspberries. Avoid a preposition that would change its grammatical case.
		_offer("jar", spot, 1.9, func() -> String: return tr("take this jar of %s") % tr(str(jars[k]["name"])), _use_jar.bind(str(jars[k]["id"])),
			func() -> bool: return rules.s.get("read", false) and "jar" not in rules.pot() and rules.hand() != Rules.LOG and not _jar_is_out(str(jars[k]["id"])))
	_at["note"].add_child(Props.note())
	_offer("note", _at["note"], REACH["note"], func() -> String: return tr("read the note on the shelf"), _use_note)


func _build_sources() -> void:
	# The cold frame.
	var bed: Node3D = _at["carrots"]
	bed.add_child(Props.bed())
	_solid("carrots", Vector3(0, 0.35, 0), Vector3(Props.BED_W, 0.7, 1.3))
	_lid = Props.bed_lid()
	_lid.position = Vector3(0, 0.72, -0.64)
	bed.add_child(_lid)
	_lid.rotation.x = 0.17 if rules.work("carrots") == 0 else -1.15
	for k: int in 3:
		var c: Node3D = Food.node("carrot")
		c.position = Props.carrot_at(k)
		c.visible = rules.work("carrots") < 2 + k
		c.scale = Vector3.ONE * 1.35
		bed.add_child(c)
		_carrots.append(c)
	_offer("carrots", bed, REACH["carrots"], _source_words.bind("carrots"), _use_carrots, _can_toil.bind("carrots"))
	# The onions on their post, frozen stiff.
	var post: Node3D = _at["onions"]
	post.add_child(Props.onion_post())
	TideProps.solid_cyl(post, Vector3.ZERO, Basis(), Vector3.ZERO, Vector3(0, 2.3, 0), 0.16)
	_onions = Node3D.new()
	_onions.position = Vector3(0.75, 2.05, 0)
	post.add_child(_onions)
	if rules.at_source("onions"):
		_onions.add_child(Food.node("onions"))
		for k: int in 8:
			var ice := MeshInstance3D.new()
			ice.mesh = _icicle()
			ice.material_override = base()._ice_mat("clear")
			var a: float = k * 2.4
			var ln: float = 0.2 + 0.05 * (k % 4)
			ice.transform = Transform3D(Basis.from_scale(Vector3(0.07, ln, 0.07)), Vector3(cos(a) * 0.15, -0.36 - k * 0.09, sin(a) * 0.15))
			_onions.add_child(ice)
			_rime_on.append(ice)
			ice.visible = k >= rules.work("onions") * 2
	_offer("onions", post, REACH["onions"], _source_words.bind("onions"), _use_onions, _can_toil.bind("onions"))
	# The pump, its pail under the spout.
	var pump: Node3D = _at["water"]
	pump.add_child(Props.pump())
	_solid("water", Vector3(0, 0.6, 0.1), Vector3(0.9, 1.2, 1.2))
	_handle = Props.pump_handle()
	_handle.position = Vector3(0, 1.34, -0.1)
	pump.add_child(_handle)
	_pail = Props.bucket()
	_pail.position = Vector3(0, 0.2, 0.47)
	_pail.visible = rules.at_source("water")
	Props.fill(_pail, maxf(rules.work("water") - 2, 0) / 3.0)
	pump.add_child(_pail)
	_spill = MeshInstance3D.new()
	var jet := CylinderMesh.new()
	jet.top_radius = 0.035
	jet.bottom_radius = 0.025
	jet.height = 0.5
	jet.radial_segments = 8
	jet.rings = 0
	_spill.mesh = jet
	_spill.material_override = (_pail.get_node("Water") as MeshInstance3D).material_override
	_spill.position = Vector3(0, 0.53, 0.46)
	_spill.visible = false
	pump.add_child(_spill)
	_offer("water", pump, REACH["water"], _source_words.bind("water"), _use_pump, _can_toil.bind("water"))
	# The potatoes, frozen into a block with their dish.
	var block: Node3D = _at["potatoes"]
	_dish = Food.node("potatoes")
	_dish.scale = Vector3.ONE * 1.25
	_dish.visible = rules.at_source("potatoes")
	block.add_child(_dish)
	for k: int in 3:
		var w := MeshInstance3D.new()
		w.mesh = _wedge(k)
		w.material_override = _clear_ice()
		w.visible = _dish.visible and k >= rules.work("potatoes")
		block.add_child(w)
		_wedges.append(w)
	_ice_body = _solid("potatoes", Vector3(0, 0.25, 0), Vector3(0.95, 0.5, 0.95))
	_crack = MeshInstance3D.new()
	(_crack as MeshInstance3D).mesh = _crack_mesh()
	block.add_child(_crack)
	_dress_block()
	_offer("potatoes", block, REACH["potatoes"], _source_words.bind("potatoes"), _use_block.bind(false), _can_toil.bind("potatoes"))
	# The smokehouse.
	var house: Node3D = _at["herring"]
	house.add_child(Props.smokehouse())
	_solid("herring", Vector3(0, 1.1, 0), Vector3(1.5, 2.2, 1.1))
	_door = Props.smoke_door()
	_door.position = Vector3(-0.56, 0.27, 0.5)
	_door.rotation.y = -1.9 if rules.work("herring") > 0 else 0.0
	house.add_child(_door)
	for k: int in 2:
		var row: Node3D = Food.node("herring")
		row.position = Vector3(0, 1.85, 0.24 - k * 0.32)
		house.add_child(row)
		if k == 0:
			_fish = row
			_fish.visible = rules.at_source("herring")
	_offer("herring", house, REACH["herring"], _source_words.bind("herring"), _use_smoke, _can_toil.bind("herring"))


static func _icicle() -> Mesh:
	return KitMesh.cached("soup:icicle", func() -> Resource:
		var c := CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 0.05
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 1
		return c) as Mesh


## Ice to look through: the potatoes in it are the point.
static func _clear_ice() -> Material:
	return KitMesh.cached("soup:clear_ice", func() -> Resource:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.62, 0.83, 0.95, 0.5)
		m.roughness = 0.14
		m.metallic_specular = 0.7
		m.rim_enabled = true
		m.rim = 0.6
		m.rim_tint = 0.3
		return m) as Material


## A third of the ice round the dish: a chunk with a ragged outer edge.
static func _wedge(k: int) -> Mesh:
	return KitMesh.cached("soup:wedge%d" % k, func() -> Resource:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + k
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var foot: Array[Vector3] = [Vector3.ZERO]
		var top: Array[Vector3] = [Vector3(0, 0.27, 0)]
		for j: int in 6:
			var a: float = TAU / 3.0 * (k + j / 5.0)
			var r: float = rng.randf_range(0.58, 0.72) if j % 5 else 0.62
			foot.append(Vector3(cos(a) * r, -0.05, sin(a) * r))
			top.append(Vector3(cos(a) * r * 0.84, rng.randf_range(0.36, 0.5) if j % 5 else 0.42, sin(a) * r * 0.84))
		for j: int in range(1, 6):
			for t: Array in [[top[0], top[j], top[j + 1]], [top[j], foot[j], top[j + 1]], [top[j + 1], foot[j], foot[j + 1]]]:
				for p: Vector3 in t:
					st.add_vertex(p)
		for t: Array in [[top[0], foot[0], top[1]], [top[1], foot[0], foot[1]], [top[0], top[6], foot[0]], [top[6], foot[6], foot[0]]]:
			for p: Vector3 in t:
				st.add_vertex(p)
		st.generate_normals()
		return st.commit()) as Mesh


## Where the ice gives: a white star of cracks over a chunk's edge.
static func _crack_mesh() -> Mesh:
	return KitMesh.cached("soup:crack", func() -> Resource:
		var d := Food.Dish.new(21)
		var white := Color("#f4fbff")
		var mid: float = TAU / 6.0
		var out := Vector3(cos(mid), 0, sin(mid))
		var side := Vector3(-out.z, 0, out.x)
		var hub: Vector3 = out * 0.575 + Vector3(0, 0.44, 0)
		for ray: Array in [[-0.2, -0.3, 0.1], [0.16, -0.32, 0.12], [-0.26, 0.02, -0.12], [0.27, 0.0, -0.1], [0.02, -0.02, -0.26], [0.03, -0.36, 0.13]]:
			var to: Vector3 = hub + side * float(ray[0]) + Vector3(0, ray[1], 0) + out * float(ray[2])
			var bend: Vector3 = hub.lerp(to, 0.5) + side * 0.035
			d.add(KitMesh.sweep(PackedVector3Array([hub, bend, to]), 0.013, 4), Transform3D.IDENTITY, white, white, 0.0)
		return d.mesh()) as Mesh


func _build_table() -> void:
	var at: Node3D = _at["table"]
	at.add_child(Props.table())
	at.add_child(Props.scratches())
	_solid("table", Vector3(0, 0.4, 0), Vector3(Props.TABLE_L, 0.8, 1.95))
	for k: int in Rules.SWEEPS:
		var heap: Node3D = Props.table_snow(k)
		heap.position.x = (k - 1) * 1.65
		heap.visible = k >= rules.num("swept")
		at.add_child(heap)
		_snow.append(heap)
	_offer("table", at, REACH["table"], func() -> String: return tr("sweep the snow off the table") if rules.num("swept") < Rules.SWEEPS else tr("read what is scratched in the table"), _use_table)
	_rope = Props.bell_rope()
	_rope.position.y = 2.36 + base().ground_y(3.6, -14.6) - _at["bell"].position.y
	_at["bell"].add_child(_rope)
	_offer("bell", _at["bell"], REACH["bell"], func() -> String: return tr("ring the dinner bell"), _use_bell, func() -> bool: return rules.next() == "")


## Warm light for the hall's windows while it stands ruined (awake it has its own), and its chimney's smoke.
func _build_hall() -> void:
	var o := Vector3(HALL.x, base().ground_y(HALL.x, HALL.z), HALL.z)
	for k: int in 7:
		if k == 3:
			continue
		var pane: MeshInstance3D = Props.shine(Vector2(1.96, 2.18), 0.0, 1.3)
		pane.position = o + Vector3(-8.3 + (k + 0.5) * 2.371, 2.6, 4.05)
		pane.visible = false
		_yard.add_child(pane)
		_panes.append(pane)
	_chimney = Props.steam(12, 0.25, 3.4, Color(0.8, 0.82, 0.86, 0.4))
	_chimney.lifetime = 6.0
	_chimney.position = o + Vector3(-9.05, 10.1, -1.2)
	_chimney.emitting = false
	_yard.add_child(_chimney)


# --- How it looks now ----------------------------------------------------------------------------------

func _dress_pot() -> void:
	var n: int = rules.pot().size()
	for c: Node in _floats.get_children():
		c.queue_free()
	for id: String in rules.pot():
		if id == "water":
			continue
		var golden: bool = id == "onions" and rules.num("stir") >= 2
		var bits: Node3D = Food.node("in_golden" if golden else "in_" + id)
		bits.rotation.y = n * 0.7 + id.length()
		_floats.add_child(bits)
	_set_broth(_look_of(n))
	_ladle.position.y = _broth.position.y
	_set_fire(1.0 if rules.burning() else 0.0)
	_dress_fire()


func _look_of(n: int) -> Array:
	var look: Array = (BROTHS[n] as Array).duplicate()
	if n == 2:
		look[0] = (look[0] as Color).lerp(Color("#b57a26"), rules.num("stir") / float(Rules.STIRS))
	return look


func _set_broth(look: Array) -> void:
	var m := _broth.material_override as ShaderMaterial
	m.set_shader_parameter("broth", look[0])
	m.set_shader_parameter("deep", look[1])
	m.set_shader_parameter("fat", look[4])
	_broth.position.y = look[2]
	_broth.scale = Vector3(look[3], 1, look[3])
	_broth.visible = not rules.pot().is_empty()
	_floats.position.y = float(look[2]) + 0.006
	_floats.scale = Vector3(float(look[3]) / 0.72, 1.15, float(look[3]) / 0.72)


## From one broth to the next, slowly enough to watch.
func _pour_broth(from: Array, to: Array, secs: float) -> void:
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void:
		_set_broth([(from[0] as Color).lerp(to[0], k), (from[1] as Color).lerp(to[1], k), lerpf(from[2], to[2], k), lerpf(from[3], to[3], k), lerpf(from[4], to[4], k)])
		_ladle.position.y = _broth.position.y, 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)


func _set_fire(k: float) -> void:
	_fire.set_instance_shader_parameter("lit", k)
	_light.light_energy = 1.5 * k
	_light.visible = k > 0.01


func _dress_fire() -> void:
	var on: bool = rules.burning()
	_smoke.emitting = on
	_steam.emitting = on and not rules.pot().is_empty()
	_boil_to = (0.3 + rules.pot().size() * 0.09) if on and not rules.pot().is_empty() else 0.0


func _dress_board() -> void:
	for c: Node in _writing.get_children():
		c.queue_free()
	var x: float = -Props.BOARD_W * 0.5 + 0.14
	_writing.add_child(Props.chalk_line(tr(str(step["title"])), x, 1.6, 0.13, 1.34, 0.008))
	var lines: Array = step["lines"]
	for k: int in lines.size():
		_writing.add_child(Props.chalk_line(tr(str(lines[k])), x, Props.SLOTS[k], 0.083, 1.26, [0.012, -0.009, 0.006, -0.012, 0.004][k]))
	var n: int = rules.pot().size()
	for k: int in 5:
		if n >= [1, 2, 3, 5, 6][k]:
			_writing.add_child(Props.tick(k))
	if all_done():
		_writing.add_child(Props.chalk_line(tr(str(step["label"])), x, 0.2, 0.1, 1.26, 0.02))


func _dress_bench() -> void:
	for c: Node in _on_bench.get_children():
		c.queue_free()
	for id: String in rules.bench():
		var n: Node3D = _thing(id)
		n.position = Props.bench_slot(id)
		if id == "onions":
			n.position += Vector3(-0.02, 0.09, 0.3)
			n.rotation = Vector3(PI * 0.5, 0, 0)
			n.scale = Vector3.ONE * 0.62
		elif id == "herring":
			n.position.y += 0.05
			n.rotation = Vector3(PI * 0.5, 0, 0)
			n.scale = Vector3(0.5, 0.75, 0.75)
			n.position.z += 0.15
		elif id != "jar":
			n.scale = Vector3.ONE * 0.72
		_on_bench.add_child(n)
	for k: int in _jars.size():
		_jars[k].visible = not _jar_is_out(str(step["jars"][k]["id"]))


func _jar_is_out(id: String) -> bool:
	return rules.jar() == id and not rules.at_source("jar")


## A thing as he carries it.
func _thing(id: String) -> Node3D:
	match id:
		"water":
			var pail: Node3D = Props.bucket()
			Props.fill(pail, 1.0)
			return pail
		"jar":
			for j: Dictionary in step["jars"]:
				if j["id"] == rules.jar():
					return Props.jar(Color(str(j["tint"])))
			return Node3D.new()
	return Food.node(id)


func _dress_hand() -> void:
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null
	var id: String = rules.hand()
	if id == "":
		return
	_held = Node3D.new()
	var n: Node3D = _thing(id)
	n.position = IN_HAND[id][0]
	n.rotation = IN_HAND[id][1]
	_held.add_child(n)
	lumi().add_child(_held)


func _dress_block() -> void:
	var k: int = rules.work("potatoes")
	_crack.visible = _dish.visible and k < 3
	_crack.rotation.y = -TAU / 3.0 * k
	_ice_body.process_mode = Node.PROCESS_MODE_INHERIT if _dish.visible else Node.PROCESS_MODE_DISABLED


# --- Every frame, near only -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _chimney == null:
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.4
		var far: float = lumi().global_position.distance_to(_at["pot"].global_position)
		_near = far < NEAR_M
		if far > DROP_M and rules.hand() != "" and not _busy:
			rules.park()
			_dress_hand()
			_dress_bench()
		_light.visible = _near and rules.burning()
		var ruined: bool = base() != null and base().stage == 0
		for p: MeshInstance3D in _panes:
			p.visible = ruined and all_done()
		_chimney.emitting = ruined and all_done()
	if not _near:
		return
	_boil = move_toward(_boil, _boil_to, delta * 0.4)
	_spin = move_toward(_spin, 0.0, delta * (0.7 + _spin * 0.6))
	_turned += delta * (_spin + 0.06 * _boil)
	_floats.rotation.y = -_turned
	var soup := _broth.material_override as ShaderMaterial
	soup.set_shader_parameter("stir", _turned)
	soup.set_shader_parameter("boil", _boil)
	if _swing != Vector2.ZERO:
		_swing.y -= (_swing.x * 14.0 + _swing.y * 0.55) * delta
		_swing.x += _swing.y * delta
		if absf(_swing.x) + absf(_swing.y) < 0.01:
			_swing = Vector2.ZERO
		_onions.basis = Basis(_swing_axis, _swing.x)
	if rules.hand() == "" or rules.hand() == "jar":
		_lift_jar(delta)


## The jar E would take stands a little forward.
func _lift_jar(delta: float) -> void:
	var at: Vector3 = lumi().global_position
	var best: int = -1
	var best_d: float = 1.9
	for k: int in _jars.size():
		var d: float = _ground_gap(_jars[k].get_parent() as Node3D, at)
		if d < best_d and _jars[k].visible:
			best_d = d
			best = k
	for k: int in _jars.size():
		_jars[k].position = _jars[k].position.move_toward(Vector3(0, 0.05, 0.08) if k == best else Vector3.ZERO, delta * 0.5)


func _ground_gap(n: Node3D, at: Vector3) -> float:
	return (n.global_position - at).slide(_yard.global_basis.y).length()


# --- The board, the note, the table -----------------------------------------------------------------------

func _use_board() -> void:
	var before: bool = rules.hint()
	if rules.s.get("read", false):
		rules.s["asked"] = rules.num("asked") + 1
	rules.s["read"] = true
	var body: PackedStringArray = []
	for l: Variant in step["lines"]:
		body.append(tr(str(l)))
	body[-1] += " ..."  # and there the sleeve went through it
	read(tr(str(step["header"])), tr(str(step["title"])), "\n\n".join(body))
	if not before and rules.hint():
		_hint()


## Too many wrong tries, or he keeps going back to the board: WREN thinks aloud, the marker shows the way.
func _hint() -> void:
	if rules.next() != "" and not (rules.next() == "jar" and rules.knows()):
		_wren(str(_food(rules.next()).get("hint", "")))


func _use_note() -> void:
	rules.s["note"] = true
	var page: Dictionary = step["note"]
	read(tr(str(page["header"])), tr(str(page["title"])), tr(str(page["body"])))


func _use_table() -> void:
	var k: int = rules.num("swept")
	if k >= Rules.SWEEPS:
		var page: Dictionary = step["table"]
		read(tr(str(page["header"])), tr(str(page["title"])), tr(str(page["body"])))
		return
	rules.s["swept"] = k + 1
	# The heap nearest to him goes first.
	var heaps: Array = _snow.filter(func(h: Node3D) -> bool: return h.visible)
	heaps.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _ground_gap(a, lumi().global_position) < _ground_gap(b, lumi().global_position))
	var heap: Node3D = heaps[0]
	sound("ri_soup_sweep", "sweep", 0.9 + 0.08 * k, -4.0)
	_puff("puff", heap.global_position + _yard.global_basis.y * 0.9, Color(0.93, 0.97, 1.0, 0.8), 1.0)
	_busy = true
	var t: Tween = create_tween().set_parallel()
	t.tween_property(heap, "position", heap.position + Vector3(0, -0.45, -1.3), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(heap, "scale", Vector3(0.8, 0.2, 0.4), 0.45).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		heap.visible = false
		_busy = false
		if rules.num("swept") >= Rules.SWEEPS:
			_use_table())


func _puff(kind: String, at: Vector3, tint: Color, size: float) -> void:
	Vfx.burst(kind, at, tint, size)


# --- Getting things ----------------------------------------------------------------------------------------

func _can_toil(id: String) -> bool:
	return bool(rules.s.get("read", false)) and rules.at_source(id)


func _source_words(id: String) -> String:
	if rules.hand() != "":
		return tr("hands full")
	var n: int = rules.work(id)
	match id:
		"carrots":
			return tr("open the glass") if n == 0 else tr("pull a carrot")
		"onions":
			return tr("push the frozen onions")
		"water":
			return tr("work the pump") if n < Rules.WORK["water"] else tr("take the pail")
		"potatoes":
			return tr("hit the crack") if _by_crack() else tr("knock on the ice")
		"herring":
			return tr("open the smokehouse") if n == 0 else tr("take the herring")
	return ""


func _full() -> bool:
	if rules.hand() == "":
		return false
	EventBus.toast.emit(tr("One thing at a time. There is room on the bench by the stove."), "info")
	return true


## It is loose: up into his arms.
func _pick_up(id: String) -> void:
	rules.take(id)
	sound("ri_soup_take", "pop", 0.85, -5.0)
	_model().scoop_take(0.4)
	_dress_hand()


func _use_carrots() -> void:
	if _full():
		return
	if rules.is_ready("carrots"):  # left between the last pull and his arms
		for c: Node3D in _carrots:
			c.visible = false
		_pick_up("carrots")
		return
	var n: int = rules.work("carrots")
	rules.toil("carrots")
	_busy = true
	var t: Tween = create_tween()
	if n == 0:
		sound("ri_soup_lid", "clunk", 1.2, -6.0)
		_puff("puff", _at["carrots"].global_position + _yard.global_basis.y * 0.9, Color(0.95, 0.98, 1.0, 0.7), 1.3)
		t.tween_property(_lid, "rotation:x", -1.15, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(func() -> void: _busy = false)
		return
	var left: Array = _carrots.filter(func(c: Node3D) -> bool: return c.visible)
	left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _ground_gap(a, lumi().global_position) < _ground_gap(b, lumi().global_position))
	var c: Node3D = left[0]
	var up: Vector3 = c.position
	for k: int in 2:  # it wiggles in the earth first
		t.tween_property(c, "rotation:z", 0.24 if k % 2 == 0 else -0.24, 0.09)
	t.tween_property(c, "rotation:z", 0.0, 0.06)
	t.tween_callback(func() -> void:
		sound("ri_soup_pull", "pop", 0.8 + 0.1 * n, -3.0)
		_puff("soil", c.global_position, Color(0.35, 0.25, 0.17), 0.6))
	t.tween_property(c, "position", up + Vector3(0, 1.0, 0.1), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", Vector3.ONE * 0.4, 0.15)
	t.tween_callback(func() -> void:
		c.visible = false
		_busy = false
		if rules.is_ready("carrots"):
			_pick_up("carrots"))


## A push in time with the swing counts double. Any push helps.
func _use_onions() -> void:
	if _full():
		return
	var away: Vector3 = (_onions.global_position - lumi().global_position).slide(_yard.global_basis.y).normalized()
	var axis: Vector3 = _at["onions"].global_basis.inverse() * _yard.global_basis.y.cross(away)
	if _swing == Vector2.ZERO:
		_swing_axis = -axis.normalized()
	var in_time: bool = _swing.y >= -0.05
	var loose: bool = rules.toil("onions", 2 if in_time else 1)
	_swing.y += 1.5 if in_time else 0.5
	sound("ri_soup_onions", "tick", 1.0 + 0.12 * rules.work("onions"), -3.0)
	for k: int in _rime_on.size():
		if _rime_on[k].visible and k < rules.work("onions") * 2:
			_fall(_rime_on[k])
	if not loose:
		return
	_busy = true
	sound("ri_soup_ice", "crunch", 1.4, -5.0)
	_puff("puff", _onions.global_position - _yard.global_basis.y * 0.5, Color(0.88, 0.96, 1.0, 0.8), 1.0)
	var t: Tween = create_tween()
	t.tween_interval(0.35)
	t.tween_property(_onions, "position:y", 1.7, 0.2).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		for c: Node in _onions.get_children():
			c.queue_free()
		_rime_on.clear()
		_busy = false
		_pick_up("onions"))


## A bit of ice comes off, falls and is gone.
func _fall(n: Node3D) -> void:
	var at: Transform3D = n.global_transform
	n.reparent(_yard)
	n.global_transform = at
	var t: Tween = n.create_tween().set_parallel()
	t.tween_property(n, "position:y", _at["onions"].position.y, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(n, "rotation:x", 1.6, 0.4)
	t.chain().tween_property(n, "scale", Vector3.ONE * 0.01, 0.25)
	t.chain().tween_callback(func() -> void: n.visible = false)


func _use_pump() -> void:
	if _full():
		return
	if rules.is_ready("water"):
		_pail.visible = false
		_pick_up("water")
		return
	rules.toil("water")
	var n: int = rules.work("water")
	_busy = true
	var t: Tween = create_tween()
	t.tween_property(_handle, "rotation:x", -0.62, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		if n <= 2:  # it has not run for years: a cough, and a cough
			sound("ri_soup_pump_dry", "engine_cough", 1.5 + 0.2 * n, -10.0)
			_puff("puff", _spill.global_position + _yard.global_basis.y * 0.2, Color(0.8, 0.86, 0.9, 0.6), 0.4)
			return
		sound("ri_soup_pump", "lake_lap", 1.0 + 0.06 * n, -4.0)
		_spill.visible = true)
	t.tween_method(func(k: float) -> void: Props.fill(_pail, k), maxf(n - 3, 0) / 3.0, maxf(n - 2, 0) / 3.0, 0.4)
	t.parallel().tween_property(_handle, "rotation:x", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_spill.visible = false
		_busy = false)


func _by_crack() -> bool:
	var here: Vector3 = _at["potatoes"].global_transform.affine_inverse() * lumi().global_position
	var mid: float = TAU / 3.0 * rules.work("potatoes") + TAU / 6.0
	return absf(Vector2(here.x, here.z).angle_to(Vector2.from_angle(mid))) < 0.95


## The block gives only where it is cracked, so he goes round it.
func _use_block(anyhow: bool) -> void:
	if _full():
		return
	if rules.is_ready("potatoes"):
		_dish.visible = false
		_dress_block()
		_pick_up("potatoes")
		return
	if not anyhow and not _by_crack():
		sound("ri_soup_knock", "thunk", 1.5, -6.0)
		_crack.scale = Vector3.ONE * 1.12
		create_tween().tween_property(_crack, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_SINE)
		return
	var k: int = rules.work("potatoes")
	var loose: bool = rules.toil("potatoes")
	var w: Node3D = _wedges[k]
	var a: float = TAU / 3.0 * k + TAU / 6.0
	var out := Vector3(cos(a), 0, sin(a))
	_busy = true
	_crack.visible = false
	sound("ri_soup_ice", "ice_crack" if k < 2 else "crunch", 1.2 + 0.1 * k, -3.0)
	_model().land(0.3)
	_puff("bits", w.global_position + _yard.global_basis.y * 0.4 + _yard.global_basis * out * 0.5, Color(0.8, 0.93, 1.0), 0.8)
	var t: Tween = create_tween()
	t.tween_property(w, "position", out * 0.42 + Vector3(0, -0.06, 0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(w, "quaternion", Quaternion(Vector3.UP.cross(out), 0.55), 0.3)
	t.tween_interval(0.12)
	t.tween_property(w, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		w.visible = false
		_busy = false
		_dress_block()
		if loose:
			_dish.visible = false
			_dress_block()
			_pick_up("potatoes"))


func _use_smoke() -> void:
	if _full():
		return
	if rules.is_ready("herring"):
		_fish.visible = false
		_pick_up("herring")
		return
	rules.toil("herring")
	_busy = true
	sound("ri_soup_door", "groan", 1.7, -9.0)
	var t: Tween = create_tween()
	t.tween_property(_door, "rotation:y", -1.9, 0.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_callback(func() -> void: _puff("steam", _at["herring"].global_position + _yard.global_basis.y * 1.6, Color(0.72, 0.68, 0.64, 0.7), 1.4)).set_delay(0.3)
	t.tween_callback(func() -> void: _busy = false)


func _use_jar(id: String) -> void:
	if rules.hand() not in ["", "jar"]:
		_full()
		return
	rules.shelve()
	rules.take("jar", id)
	sound("ri_soup_jar", "clunk", 1.9, -8.0)
	_dress_hand()
	_dress_bench()


func _use_pile() -> void:
	if rules.hand() == Rules.LOG:
		rules.park()
	else:
		rules.take(Rules.LOG)
	sound("ri_soup_log", "thud", 1.4, -7.0)
	_dress_hand()


func _bench_words() -> String:
	if rules.hand() != "":
		return tr("put it on the bench")
	return tr("take %s") % tr(str(_food(_bench_pick()).get("name", "")))


## What E takes from the bench: the thing nearest to him.
func _bench_pick() -> String:
	var best: String = ""
	var best_d: float = INF
	var here: Vector3 = _at["bench"].global_transform.affine_inverse() * lumi().global_position
	for id: String in rules.bench():
		var d: float = absf(Props.bench_slot(id).x - here.x)
		if d < best_d:
			best_d = d
			best = id
	return best


func _use_bench() -> void:
	if rules.hand() != "":
		rules.park()
		sound("ri_soup_put", "thud", 1.6, -8.0)
	elif not rules.bench().is_empty():
		rules.take(_bench_pick())
		sound("ri_soup_take", "pop", 0.85, -5.0)
	_dress_hand()
	_dress_bench()


# --- The pot ---------------------------------------------------------------------------------------------------

func _pot_words() -> String:
	match rules.at_pot():
		"log":
			return tr("put the log in the stove")
		"stir":
			return tr("stir")
	if rules.hand() == "":
		return tr("look at the cold stove")
	if rules.hand() == "jar":
		return tr("add a pinch from the jar")
	return tr("put %s in the pot") % tr(str(_food(rules.hand()).get("name", "")))


func _use_pot() -> void:
	match rules.at_pot():
		"log":
			_feed()
		"cold":
			EventBus.toast.emit(tr(str(step["cards"]["pile"]["text"])), "info")
		"stir":
			_stir()
		"stir first":
			EventBus.toast.emit(tr("Stir first, says the board. The bench by the stove has room."), "info")
		"right":
			_add()
		"wrong":
			_refuse()


func _feed() -> void:
	var was: bool = rules.burning()
	rules.feed_fire()
	_busy = true
	_dress_hand()
	var wood: Node3D = Food.node("log")
	_at["pot"].add_child(wood)
	wood.position = Vector3(0, 0.6, 1.9)
	wood.rotation.y = PI * 0.5
	wood.scale = Vector3.ONE * 0.8
	var t: Tween = create_tween()
	t.tween_property(wood, "position", Vector3(0, 0.32, 0.9), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		wood.queue_free()
		sound("ri_soup_fire", "whoosh", 0.7, -8.0))
	t.tween_method(_set_fire, 1.0 if was else 0.0, 1.0, 1.1)
	t.tween_callback(func() -> void:
		_busy = false
		_dress_fire()
		_wren(str(step["fire_lines"]["first" if rules.pot().is_empty() else "again"]["text"])))


func _stir() -> void:
	rules.s["stir"] = rules.num("stir") + 1
	var n: int = rules.num("stir")
	_busy = true
	_spin = minf(_spin + 1.6, 3.2)
	sound("ri_soup_stir", "sweep", 0.7 + 0.06 * n, -7.0)
	if n == 2:
		_dress_pot()
	_pour_broth(_look_of(2), _look_of(2), 0.1)
	var t: Tween = create_tween()
	t.tween_property(_ladle, "rotation:y", _ladle.rotation.y - TAU * 0.8, 0.95).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_busy = false
		if n >= Rules.STIRS:
			_wren(str(step["fire_lines"]["sunday"]["text"])))


## Tips the thing from his arms into the pot.
func _throw(id: String) -> Node3D:
	_busy = true
	var n: Node3D = _thing(id)
	_at["pot"].add_child(n)
	var from: Vector3 = _at["pot"].global_transform.affine_inverse() * (lumi().global_position + _yard.global_basis.y * 1.3)
	var over := Vector3(0, 1.75, 0)
	if id == "water" or id == "jar":
		over = Vector3(from.x, 0, from.z).normalized() * 0.75 + Vector3(0, 1.6, 0)
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void: n.position = from.lerp(over, k) + Vector3(0, sin(k * PI) * 0.35, 0), 0.0, 1.0, 0.45)
	if id == "water" or id == "jar":
		var tip := Quaternion(Vector3.UP.cross(-Vector3(from.x, 0, from.z)).normalized(), 1.9)
		t.tween_property(n, "quaternion", tip, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		t.tween_property(n, "position", Vector3(0, 0.95, 0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(n, "scale", Vector3.ONE * 0.6, 0.25)
	return n


func _plop() -> void:
	var wet: bool = rules.pot().size() > 2
	sound("ri_soup_plop" if wet else "ri_soup_sizzle", "steam" if not wet else "pop", 0.7 if wet else 1.4, -8.0)
	_puff("steam", _at["pot"].global_position + _yard.global_basis.y * 1.3, Color(1, 0.98, 0.95, 0.6), 1.2)
	_spin = minf(_spin + 0.5, 2.5)


func _add() -> void:
	var before: Array = _look_of(rules.pot().size())
	var id: String = rules.hand()
	var n: Node3D = _throw(id)
	rules.add()
	_dress_hand()
	finish(Rules.ORDER.find(id))
	var after: Callable = func() -> void:
		_plop()
		_dress_pot()
		_dress_board()
		_dress_bench()
		_pour_broth(before if rules.pot().size() > 1 else _look_of(1), _look_of(rules.pot().size()), 1.6)
		if id == "water":
			create_tween().tween_method(_set_fire, 1.0, 0.0, 1.8)
		_model().set_happy(0.7)
		_wren(str(_food(id)["line"]))
	var t: Tween = create_tween()
	t.tween_interval(0.95 if id not in ["water", "jar"] else 1.15)
	t.tween_callback(after)
	t.tween_interval(0.35)
	t.tween_callback(n.queue_free)
	t.tween_property(_ladle, "rotation:y", _ladle.rotation.y - TAU * 0.6, 1.0).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_model().set_happy(0.0)
		_busy = false)


func _refuse() -> void:
	var id: String = rules.hand()
	var jar: String = rules.jar()
	var hinted: bool = rules.hint()
	var n: Node3D = _throw(id)
	rules.refuse()
	_dress_hand()
	var t: Tween = create_tween()
	t.tween_interval(0.8)
	t.tween_callback(func() -> void:
		_plop()
		if id != "water" and id != "jar":
			n.visible = false)
	t.tween_property(_ladle, "rotation:y", _ladle.rotation.y - TAU * 0.7, 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		n.visible = true
		n.scale = Vector3.ONE * 0.7
		sound("ri_soup_ladle", "clunk", 1.5, -7.0)
		if id != "jar":
			_wren(str(_food(id)["desc"]))
		for j: Dictionary in step["jars"]:
			if id == "jar" and j["id"] == jar:
				_wren(str(j["desc"] if jar != _right_jar() else _food("jar")["desc"])))
	# Out over the rim and across to the bench.
	var to: Vector3 = _at["pot"].global_transform.affine_inverse() * (_at["bench"].global_transform * Props.bench_slot(id))
	t.tween_method(func(k: float) -> void: n.position = Vector3(0, 1.3, 0).lerp(to, k) + Vector3(0, sin(k * PI) * 0.9, 0), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(n, "quaternion", Quaternion.IDENTITY, 0.5)
	t.tween_callback(func() -> void:
		n.queue_free()
		_dress_bench()
		_busy = false
		if not hinted and rules.hint():
			_hint())


# --- Dinner ----------------------------------------------------------------------------------------------------

func _use_bell() -> void:
	_busy = true
	var t: Tween = create_tween()
	for k: int in 3:
		t.tween_property(_rope, "rotation:z", 0.3, 0.16).set_trans(Tween.TRANS_SINE)
		t.tween_callback(func() -> void: sound("ri_soup_bell", "tidewell_bell", 1.35, -3.0 - k * 2.0))
		t.tween_property(_rope, "rotation:z", -0.16, 0.28).set_trans(Tween.TRANS_SINE)
	t.tween_property(_rope, "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void: _busy = false)
	finish(Rules.BELL)
	_dress_board()
	_serve(false)


## The long table laid, a bowl at every place, the hall's windows warm, its chimney smoking.
func _serve(at_once: bool) -> void:
	for h: Node3D in _snow:
		h.visible = false
	_feast = Props.laid()
	_at["table"].add_child(_feast)
	var bowls: Array[Node3D] = []
	for k: int in 10:
		var b: Node3D = Food.node("bowl")
		b.position = Props.seat(k)
		b.rotation.y = k * 1.7
		_feast.add_child(b)
		bowls.append(b)
	for x: float in [-1.4, 1.4]:
		var mist: CPUParticles3D = Props.steam(9, 0.5, 0.7, Color(1, 0.99, 0.96, 0.3))
		mist.emission_box_extents = Vector3(1.1, 0.01, 0.3)
		mist.position = Vector3(x, 0.95, 0)
		_feast.add_child(mist)
	for p: MeshInstance3D in _panes:
		p.set_instance_shader_parameter("lit", 1.0 if at_once else 0.0)
	if at_once:
		return
	_poll = 0.0
	_model().set_happy(1.0)
	var t: Tween = create_tween().set_parallel()
	for k: int in bowls.size():
		var b: Node3D = bowls[k]
		b.scale = Vector3.ONE * 0.01
		t.tween_property(b, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.7 + k * 0.16)
		t.tween_callback(func() -> void: sound("ri_soup_bowl", "clunk", 1.7 + 0.04 * k, -10.0)).set_delay(0.75 + k * 0.16)
	for k: int in _panes.size():
		var p: MeshInstance3D = _panes[k]
		t.tween_method(func(v: float) -> void: p.set_instance_shader_parameter("lit", v), 0.0, 1.0, 0.8).set_delay(1.0 + k * 0.4)
	t.chain().tween_interval(1.0)
	t.chain().tween_callback(func() -> void:
		_model().set_happy(0.0)
		_wren(str(step["fire_lines"]["served"]["text"])))


# --- The card, and the test player --------------------------------------------------------------------------------

func focus() -> Dictionary:
	if rules == null or all_done() or _chimney == null:
		return {}
	var goal: String = rules.goal()
	var text: String = ""
	var cards: Dictionary = step["cards"]
	if not rules.s.get("read", false):
		text = cards["board"]["text"]
	elif goal == "bell":
		text = cards["bell"]["text"]
	elif not rules.burning():
		text = cards["stove" if rules.hand() == Rules.LOG else "pile"]["text"]
	elif rules.wants_stir():
		text = cards["stir"]["text"]
	elif rules.next() == "jar" and rules.knows():
		text = cards["shelf"]["text"]
	else:
		text = str(_food(rules.next())["text"])
	return {"pos": (_at[goal] as Node3D).global_position if goal != "shelf" else (_at["shelf"] as Node3D).global_position,
		"text": "%s  %d / %d" % [tr(text), done_count(), int(step["count"])], "goal": goal}


func use_focus() -> void:
	if _busy or not due() or all_done():
		return
	if DevHooks.has("soup-keys"):
		_press_e()
		return
	match rules.goal():
		"board": _use_board()
		"pile": _use_pile()
		"pot": _use_pot()
		"table": _use_table()
		"note": _use_note()
		"shelf": _use_jar(_right_jar())
		"bell": _use_bell()
		"bench":
			if rules.hand() == "":
				rules.take(rules.next())
				_dress_hand()
				_dress_bench()
			else:
				_use_bench()
		"carrots": _use_carrots()
		"onions": _use_onions()
		"water": _use_pump()
		"potatoes": _use_block(true)
		"herring": _use_smoke()


## Dev (--soup-keys): the test player goes the way a person's E goes, through the prompts in reach, from
## a place a person would stand at. Says so when another thing had the key.
func _press_e() -> void:
	if rules.burning() and rules.hand() == "" and rules.num("wrong") == 0 and rules.next() in ["onions", "jar"]:
		# One wrong thing at each of two moments, as a person would try it.
		if rules.next() == "jar":
			rules.take("jar", "sugar")
		else:
			rules.toil("herring")
			rules.take("herring")
		_dress_hand()
		_use_pot()
		print("[soup] tried %s: on the bench %s, wrong %d" % [rules.jar() + " herring", rules.bench(), rules.num("wrong")])
		return
	var goal: String = rules.goal()
	var up: Vector3 = _yard.global_basis.y
	var to: Vector3 = (_at[goal] as Node3D).global_position
	var side: Vector3 = _yard.global_basis.z
	match goal:
		"shelf":
			for k: int in _jars.size():
				if step["jars"][k]["id"] == _right_jar():
					to = (_jars[k].get_parent() as Node3D).global_position
		"potatoes":
			var a: float = TAU / 3.0 * (rules.work("potatoes") + 0.5)
			side = _at["potatoes"].global_basis * Vector3(cos(a), 0, sin(a))
		"bench":
			to = _at["bench"].to_global(Props.bench_slot(rules.next()) * Vector3(1, 0, 1))
	lumi().global_position = to + side * (1.6 if goal != "pot" else 1.9) + up * 0.3
	var use: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = use.nearest(lumi().global_position)
	var got: String = str((e.get("node") as Node).get_meta("soup", "?")) if not e.is_empty() else "nothing"
	if got != ("jar" if goal == "shelf" else goal):
		print("[soup] FAIL E at the %s goes to %s" % [goal, got])
	use.try_use(lumi().global_position)


# --- Pictures ------------------------------------------------------------------------------------------------------

func _eye(x: float, y: float, z: float) -> Vector3:
	return _yard.to_global(Vector3(x, y, z))


## The state as after so many things, for a picture.
func _pose(n: int, hand: String = "", stir: int = 3) -> void:
	rules.s.merge({"read": true, "fire": true, "stir": stir, "pot": Array(Rules.ORDER.slice(0, n)), "hand": hand, "bench": [], "jar": "dill"}, true)
	state()["done"] = range(n)
	_dress_pot()
	_dress_board()
	_dress_bench()
	_dress_hand()


func _stand_lumi(x: float, z: float, face: float = 0.0) -> void:
	lumi().global_transform = _yard.global_transform * Transform3D(Basis(Vector3.UP, face), Vector3(x, base().ground_y(x, z), z))


func stage_shots() -> Array:
	return [
		{"name": "start", "set": func() -> void: _stand_lumi(-3.6, -11.6), "eye": _eye(-2.6, 4.6, -4.8), "look": _eye(-3.8, 1.2, -15)},
		{"name": "yard_w", "set": func() -> void: _stand_lumi(-9.5, -9.0), "eye": _eye(-8.0, 4.6, -3.0), "look": _eye(-11.5, 1.0, -14)},
		{"name": "yard_e", "set": func() -> void: _stand_lumi(6.5, -9.8), "eye": _eye(6.0, 4.6, -3.6), "look": _eye(7.2, 1.0, -14)},
		{"name": "bed", "set": func() -> void: _stand_lumi(11.0, 12.2), "eye": _eye(9.0, 4.0, 16.4), "look": _eye(12.6, 0.6, 9.0)},
		{"name": "onions", "set": func() -> void: _stand_lumi(-11.4, 3.4), "eye": _eye(-9.4, 3.4, 7.4), "look": _eye(-12.4, 1.2, 1.0)},
		{"name": "pot2", "set": func() -> void:
			_pose(2, "", 1)
			_stand_lumi(-4.4, -12.0), "eye": _eye(-4.6, 3.6, -11.6), "look": _eye(-5.2, 0.9, -14.4), "wait": 3.0},
		{"name": "pot4", "set": _pose.bind(4, "herring"), "eye": _eye(-3.4, 4.2, -8.6), "look": _eye(-5.0, 1.0, -14.4), "wait": 3.0},
		{"name": "pot6", "set": _pose.bind(6), "eye": _eye(-4.9, 3.0, -12.3), "look": _eye(-5.2, 1.0, -14.2), "wait": 3.0},
		{"name": "carry", "set": func() -> void:
			_pose(1, "onions")
			_stand_lumi(-6.6, -11.4, -0.5), "eye": _eye(-8.4, 3.0, -7.4), "look": _eye(-6.2, 1.1, -12.6), "wait": 2.0},
		{"name": "ice", "eye": _eye(-7.8, 2.2, -8.7), "look": _eye(-8.2, 0.3, -11.6)},
		{"name": "board", "eye": _eye(-2.5, 1.9, -12.9), "look": _eye(-2.75, 1.05, -15.3)},
		{"name": "bench", "set": func() -> void:
			rules.s["bench"] = Array(Rules.ORDER)
			rules.s["pot"] = []
			_dress_bench(), "eye": _eye(-7.4, 2.4, -14.2), "look": _eye(-7.6, 0.7, -16.6)},
		{"name": "shelf", "eye": _eye(5.0, 2.2, -13.6), "look": _eye(5.2, 0.8, -16.6)},
		{"name": "feast", "set": func() -> void:
			_pose(6)
			state()["done"] = range(7)
			_dress_board()
			_serve(true)
			_stand_lumi(2.4, -10.2, -0.8), "eye": _eye(0.6, 4.4, -4.6), "look": _eye(2.0, 1.6, -15), "wait": 3.0},
		{"name": "table", "eye": _eye(5.0, 2.3, -9.6), "look": _eye(6.2, 0.7, -12.2)},
		{"name": "feast_night", "eye": _eye(1.4, 4.6, -3.2), "look": _eye(0.6, 2.0, -16), "night": true, "wait": 3.0},
	]
