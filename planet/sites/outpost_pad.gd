class_name OutpostPad
extends RefCounted
## [art4] The start yard's pad: a raised concrete quay (owner's world target: "a raised stone and
## concrete quay with a worn kerb and hazard paint at its edge, wet and stained, not a clean pale
## slab"). The mesh and its painted maps are made in code and kept next to their build scripts:
##   art/models/outpost/build_pad_maps.py   colour / normal / occlusion-roughness-metal + micro tile
##   art/models/outpost/build_pad.py        36 settled slabs with open joints, drain channel, kerb
##                                          stones, ramp plate, light lenses -> outpost_pad.glb
## Two draw calls (deck, lenses), no shadow pass, no collider (the walk surface is the site's own).
##   var pad := OutpostPad.build()                    # Node3D "YardPad" > MeshInstance3D "CleanPad"
##   OutpostPad.set_powered(tree, on)                 # the deck-edge lights: dark until the yard has power

const GLB: String = "res://art/models/outpost/outpost_pad.glb"
const DIR: String = "res://art/models/outpost/"
const SHADER: Shader = preload("res://art/models/outpost/outpost_pad.gdshader")
const GROUP: StringName = &"outpost_pad"
const LIGHT_ON := Color(1.0, 0.74, 0.42)

const HALF_M: float = 10.5
const SLAB_M: float = 0.07   # the slabs' top in the mesh
const KERB_M: float = 0.125  # the kerb stones'

static var _mesh: Mesh
static var _deck: Dictionary = {}  # variant -> ShaderMaterial
static var _lens: Dictionary = {}  # powered -> StandardMaterial3D


static func mesh() -> Mesh:
	if _mesh == null:
		var ps: PackedScene = load(GLB) as PackedScene
		if ps:
			var inst: Node = ps.instantiate()
			var found: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
			if inst is MeshInstance3D:
				found.push_front(inst)
			if not found.is_empty():
				_mesh = (found[0] as MeshInstance3D).mesh
			inst.free()
	return _mesh


## variant: "start" (the start yard: wet asphalt repairs, bin and bench bays; 2048 px) or
## "generic" (any far base: the same quay without those marks; 1024 px, the micro tile carries the close-up).
static func deck_material(variant: String = "start") -> ShaderMaterial:
	if not _deck.has(variant):
		var pre: String = "quay_" if variant == "generic" else "pad_"
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.resource_name = "pad_deck:" + variant
		m.set_shader_parameter("alb_tex", load(DIR + pre + "albedo.png"))
		m.set_shader_parameter("nrm_tex", load(DIR + pre + "normal.png"))
		m.set_shader_parameter("orm_tex", load(DIR + pre + "orm.png"))
		m.set_shader_parameter("detail_tex", load(DIR + "pad_detail.png"))
		m.set_shader_parameter("patched_apron", variant == "start")
		_deck[variant] = m
	return _deck[variant]


## The river sky lights loaded decks. No need to load the other map here.
static func loaded_decks() -> Array:
	return _deck.values()


## The lenses' glass: dark and glossy without power, a warm glow with it.
static func lens_material(on: bool) -> StandardMaterial3D:
	if not _lens.has(on):
		var m := StandardMaterial3D.new()
		m.resource_name = "pad_lights:%s" % on
		m.albedo_color = Color(0.9, 0.8, 0.65) if on else Color(0.07, 0.075, 0.08)
		m.roughness = 0.22
		if on:
			m.emission_enabled = true
			m.emission = LIGHT_ON
			m.emission_energy_multiplier = 2.4
		_lens[on] = m
	return _lens[on]


## `lot`: which base it is (0 = as painted): the far bases share the mesh and the maps, so every
## second one is laid mirrored and each has its own wet and dry slabs.
static func build(variant: String = "start", lot: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "YardPad"
	var mi := MeshInstance3D.new()
	mi.name = "CleanPad"
	mi.mesh = mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	mi.set_meta("pad_powered", false)
	mi.set_meta("pad_variant", variant)
	mi.add_to_group(GROUP)
	if lot > 0:
		mi.set_instance_shader_parameter("lot", float(lot))
		if lot % 2 == 0:
			mi.scale.x = -1.0
	root.add_child(mi)
	_apply(mi, false)
	return root


## How far the drawn slabs (or the kerb round them) stand over the walk surface at a world spot, 0 off
## every pad. Lumi hovers over that; an animal's feet would be in the concrete.
static func stand_height(tree: SceneTree, at: Vector3) -> float:
	for n: Node in tree.get_nodes_in_group(GROUP):
		var mi := n as MeshInstance3D
		if mi == null or not mi.is_visible_in_tree():
			continue
		var p: Vector3 = mi.to_local(at)
		var d: float = maxf(absf(p.x), absf(p.z))
		if d < HALF_M and absf(p.y) < 0.6:
			return maxf((KERB_M if d > HALF_M - 0.6 else SLAB_M) - p.y, 0.0)
	return 0.0


static func _apply(mi: MeshInstance3D, on: bool) -> void:
	if mi.mesh == null:
		return
	for s: int in mi.mesh.get_surface_count():
		var nm: String = (mi.mesh as ArrayMesh).surface_get_name(s) if mi.mesh is ArrayMesh else ""
		var mat: Material = mi.mesh.surface_get_material(s)
		if nm == "" and mat:
			nm = mat.resource_name
		mi.set_surface_override_material(s, lens_material(on) if nm.begins_with("pad_lights") else deck_material(str(mi.get_meta("pad_variant", "start"))))
	mi.set_meta("pad_powered", on)


## [art-bases] One pad's deck-edge lenses (a far base's pad, lit once its workbench is awake: from where
## the rocket stands a woken base then looks alive; lenses only, no light sources).
static func power_pad(mi: MeshInstance3D, on: bool) -> void:
	if mi and bool(mi.get_meta("pad_powered", false)) != on:
		_apply(mi, on)


## Lights (or kills) the deck-edge lenses of every pad in the tree. Cheap to call again.
static func set_powered(tree: SceneTree, on: bool) -> void:
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(GROUP):
		if n is MeshInstance3D and str(n.get_meta("pad_variant", "start")) == "start" and bool(n.get_meta("pad_powered", false)) != on:  # far bases stay dark: this switch is the start yard's generator
			_apply(n as MeshInstance3D, on)
