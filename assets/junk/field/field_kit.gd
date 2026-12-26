extends RefCounted
## One mesh per old pickup. This is a mesh library, never a second scene in
## the field. PlanetLook calls the planet on the main thread before placement.
## Colours, finish bytes, transfers and wear use the deck salvage shader.
const Salvage := preload("res://art/salvage_models.gd")
const BUDGETS := [[700], [500], [320], [80, 120, 180, 240]]
static var _libraries: Dictionary = {}


static func _library(path: String) -> Dictionary:
	if _libraries.has(path):
		return _libraries[path]
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var root := scene.instantiate()
	var shared := Salvage.new().mesh("wave_radio", 0).surface_get_material(0)
	var parts := {}
	for child: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (child as MeshInstance3D).mesh as ArrayMesh
		if mesh != null and mesh.get_surface_count() == 1:
			mesh.surface_set_material(0, shared)
			parts[str(child.name)] = mesh
	root.free()
	_libraries[path] = parts
	return parts


static func _register(parts: Dictionary, id: String) -> bool:
	var grades: Array[ArrayMesh] = []
	for i: int in BUDGETS.size():
		var mesh := parts.get("%s_lod%d" % [id, i]) as ArrayMesh
		if mesh == null:
			push_error("Missing field mesh %s_lod%d" % [id, i])
			return false
		grades.append(mesh)
	AssetLib._meshes[id] = grades[0]
	AssetLib._aabbs[id] = grades[0].get_aabb()
	for i: int in grades.size():
		# The warmer only snapshots the full procedural model. The three
		# reductions have separate RIDs. Repeat this after surf_clear on travel.
		if BuildBudget.active():
			AssetLib.snapshot(grades[i])
		for budget: int in BUDGETS[i]:
			AssetLib._lite["%s@%d" % [id, budget]] = grades[i]
	return true


## Preserve the flat field's vendor catalogue. The globe receives a copy
## with its own poses and visual IDs. No new rolls or extra pieces.
static func for_globe(source: Dictionary, path: String) -> Dictionary:
	var parts := _library(path)
	var result := source.duplicate(true)
	var ready := {}
	for pool: String in ["models", "shore"]:
		var kinds: Dictionary = result.get(pool, {})
		for kind: String in kinds:
			for row: Dictionary in kinds[kind]:
				var id := str(row.get("field_model", ""))
				if id.is_empty():
					continue
				if not ready.has(id):
					ready[id] = _register(parts, id)
				if ready[id]:
					row["id"] = id
					# A shovel already resting on its blade must not stand on end
					# as often as the upright fuel can that used to fill its slot.
					if row.has("field_lie"):
						row["lie"] = row["field_lie"]
	return result
