class_name FloraKit
extends RefCounted
## [art7] The regrowth plant kit: the meshes of art/models/flora/flora.glb (built in Blender by
## art/models/flora/build_flora.py) and the one material every plant shares (plants/flora.gdshader
## on art/models/flora/flora_atlas.png). CellVerdure draws them as MultiMeshes.

const GLB: String = "res://art/models/flora/flora.glb"
const ATLAS: String = "res://art/models/flora/flora_atlas.png"
const FLOWERS: Array[String] = ["flower_daisy", "flower_poppy", "flower_umbel", "flower_lupin", "flower_aster"]
const BUSHES: Array[String] = ["bush_a", "bush_b", "bush_c"]
const TREES: Array[String] = ["birch", "oak", "pine", "blossom"]

static var _meshes: Dictionary = {}
static var _mat: ShaderMaterial


## name -> Mesh for every object in the kit (loaded once).
static func meshes() -> Dictionary:
	if _meshes.is_empty():
		_trace(GLB)
		var ps: PackedScene = load(GLB) as PackedScene
		if ps == null:
			push_error("FloraKit: %s is missing (blender -b --python art/models/flora/build_flora.py)" % GLB)
			return _meshes
		var root: Node = ps.instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[str(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	return _meshes


static func mesh(nm: String) -> Mesh:
	return meshes().get(nm) as Mesh


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://plants/flora.gdshader") as Shader
		_trace(ATLAS)
		_mat.set_shader_parameter("atlas", load(ATLAS))
		sways(_mat)
	return _mat


## [regions] The same material for trees and bushes: they thin out (dithered) right in front of the
## camera, so a crown between the camera and Lumi no longer hides him. Their shadows stay whole.
static func material_near_fade() -> ShaderMaterial:
	if _mat_fade == null:
		_mat_fade = material().duplicate() as ShaderMaterial
		_mat_fade.set_shader_parameter("near_fade", 4.5)  # metres: whole from 4.5 m, gone inside about 2 m
		sways(_mat_fade)
	return _mat_fade


static var _mat_fade: ShaderMaterial
static var sight: float = 0.0


## The walk camera says how far off Lumi is (planet/sphere/sphere_cam.gd); 0 in every other view.
static func set_sight(m: float) -> void:
	m = snappedf(m, 0.1)
	if m == sight:
		return
	sight = m
	RenderingServer.global_shader_parameter_set("lumi_sight", m)


# --- Wind ---------------------------------------------------------------------------------------
# Plants and cloth share one wind. Whoever makes a swaying material names it here once; the weather
# (planet/weather/weather_reactions.gd) then turns them all up or down together.

static var _wind: float = 1.0
static var _swaying: Array[Array] = []  # [WeakRef to the material, its number for the sway, that number in a normal breeze]
static var _sway_lock := Mutex.new()    # some sites build their props on a thread


static func sways(mat: ShaderMaterial, param: String = "wind", rest: float = 1.0) -> void:
	_sway_lock.lock()
	_swaying = _swaying.filter(func(s: Array) -> bool: return (s[0] as WeakRef).get_ref() != null)
	_swaying.append([weakref(mat), param, rest])
	if _wind != 1.0:
		mat.set_shader_parameter(param, rest * _wind)
	_sway_lock.unlock()


## 1 is the normal breeze.
static func set_wind(k: float) -> void:
	_sway_lock.lock()
	_wind = k
	for s: Array in _swaying:
		var mat: ShaderMaterial = (s[0] as WeakRef).get_ref() as ShaderMaterial
		if mat:
			mat.set_shader_parameter(s[1], float(s[2]) * k)
	_sway_lock.unlock()


## A tree mesh name: species, age 0..2 (sapling, young, grown), far = its low-detail twin.
static func tree(species: int, age: int, far: bool) -> String:
	var nm: String = "tree_%s_%d" % [TREES[species % TREES.size()], clampi(age, 0, 2)]
	return nm + "_lod" if far and age > 0 else nm


## A blocking load during a traced build goes on the preload list (data/orbit_preload.json, as
## AssetLib's own textures do), so the loader threads read the kit behind the loading screen.
static func _trace(path: String) -> void:
	if AssetLib.tracing and not ResourceLoader.has_cached(path) and not AssetLib.traced.has("tex:" + path):
		AssetLib.traced.append("tex:" + path)
