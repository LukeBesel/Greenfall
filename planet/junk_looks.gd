class_name JunkLooks
extends RefCounted
## [art3] How a junk piece LOOKS (the art overhaul's junk part; data/junk_looks.json). Nothing here
## changes what a piece is: its model id, type, volume, place, seat and pose stay SphereField's. A
## "look" is only the mesh and material the view draws for it:
## - a junk model can show as a piece of the junk kit (art/models/junk/junk_kit.glb, built by
##   build_junk.py: CRT monitor, open PC case, keyboard, boxes, a crate of parts, ...; and
##   junk_kit_b.glb, the colony's own hardware: power cell, hull plate, drone, ...) for a share
##   of its pieces, fitted into the model's own box so it sits where the model sat;
## - scans and imported kits use junk_piece.gdshader for aged colour, dirt and
##   contact darkening, with junk_far.gdshader for distant vertex colours.
## - built-up finds such as the radio and returns sack keep their shared
##   salvage_models.gdshader, including the contents, as one draw per band.
## - the art partner's litter (assets/litter: cans, bottles, torn bags, a split tyre) is named the
##   same way. Its hand-built reductions are kept, and its one atlas goes in the piece shader, so
##   it gets the same dirt, sink and seat as everything round it.
## A look id is "" (the model itself) or "<model>#<k>" (the model's k-th kit variant).

const DATA: String = "res://data/junk_looks.json"
const MAX_SIZE: float = 0.5  # metres (size as StartArea.junk_props measures it) a small model's look may reach
## The kits (build_junk.py, one atlas each): "junk_kit" is the old world's leavings (monitors, boxes,
## bottles), "junk_kit_b" the colony's own hardware (power cells, hull plates, a downed drone).
const KITS: Array[String] = ["junk_kit", "junk_kit_b"]
const KIT_DIR: String = "res://art/models/junk/"
## The litter set (docs/ART_LOG.md "Production art"): one mesh file each, one shared atlas. The .glb
## files beside them have worse automatic reductions: never load those.
const LITTER: Array[String] = ["can_01", "can_02", "can_03", "bottle_01", "bottle_02", "bottle_03", "bag_01", "bag_02", "bag_03", "tyre_01",
	"tyre_02", "tyre_03", "drum_01", "drum_02", "drum_03", "cardboard_01", "cardboard_02", "cardboard_03", "glass_01", "glass_02", "glass_03",
	"food_01", "food_02", "food_03", "scrap_01", "scrap_02", "scrap_03"]
## Litter named differently here from its file: the vendor catalogue has its own barrel_03 and Barrel_01.
const LITTER_FILES: Dictionary = {"drum_01": "barrel_01", "drum_02": "barrel_02", "drum_03": "barrel_03"}
## Thin litter keeps only this much of itself under a street's surface, or its folds and shards vanish.
const THIN: Array[String] = ["can_", "bottle_", "cardboard_", "glass_", "food_", "scrap_"]
const THIN_OVERLAP_M: float = 0.003
## Hand-sized litter, and the plain boxes of monitors and computers: little to see where the far band
## starts, so they take the next preset's far mesh.
const SMALL: Array[String] = ["can_", "bottle_", "glass_", "food_", "crt", "tower"]
const LITTER_DIR: String = "res://assets/litter/"
const LITTER_NEAR_TRIS: Array[int] = [320, 500, 500, 500]  # by quality preset; far uses JunkLod.FAR_TRIS
## Large junk (docs/ART_LOG.md "Large junk"): a folder each, with its own maps. True size, and its
## mesh also holds the reductions for landmarks (JunkLod.LANDMARK_TRIS).
const LARGE: Array[String] = ["car", "cart", "washer", "fridge", "dumpster", "tangle", "crt", "tower", "hatch"]
const LARGE_DIR: String = "res://assets/junk/"
const LARGE_NEAR_TRIS: Array[int] = [320, 500, 500, 700]
const PIECE_SHADER: String = "res://art/shaders/junk_piece.gdshader"
const FAR_SHADER: String = "res://art/shaders/junk_far.gdshader"
const QuayProps := preload("res://art/quay_props.gd")
const Salvage := preload("res://art/salvage_models.gd")
# Shared by both distance bands. A finish is selected by the actual mesh,
# so a battery substituted for a food tin never gets a paper food label.
enum Finish { ORIGINAL, SACK, TARP, DRINK, TIN, PET, CARTON, CRATE, MONITOR, TOWER, PARCEL }
const FINISHES := {
	"trashbag": Finish.SACK, "tarp_heap": Finish.TARP,
	"can_crushed": Finish.DRINK, "can_rusted": Finish.TIN, "bottle_pet": Finish.PET,
	"box_open": Finish.CARTON, "box_crushed": Finish.CARTON, "crate_parts": Finish.CRATE,
	"crt_monitor": Finish.MONITOR, "pc_case": Finish.TOWER, "cardboard_box_01": Finish.PARCEL,
}
const INKS := {
	"can_rusted": Color("aa3826"), "lubricant_spray": Color("395967"),
	"bleach_bottle": Color("2f617f"), "multi_cleaner_bottle": Color("377c76"),
	"all_purpose_cleaner": Color("9c6138"), "plastic_bottle_gallon": Color("4a728e"),
}

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _kit: Dictionary = {}       # "<name>_lod0" -> Mesh (as exported)
static var _litter: Dictionary = {}    # litter piece -> its full Mesh (kept: AssetLib.lite caches by RID)
static var _kit_of: Dictionary = {}    # piece name -> the kit it comes from
static var _fit: Dictionary = {}       # "look id|lod" -> Mesh fitted into its host's box
static var _fit_box: Dictionary = {}   # look id -> AABB of the fitted lod0
static var _large: Dictionary = {}     # "piece@triangles" -> Mesh
static var _landmarks: Dictionary = {}  # "look|triangles|quality" -> landmark()
static var _feet: Dictionary = {}      # "model|look" -> PackedVector3Array: its outermost points
static var _mats: Dictionary = {}      # key -> ShaderMaterial
static var _near: Dictionary = {}      # "model@tris" -> Mesh (scan with the piece material)
static var _piece_shader: Shader
static var _far_shader: Shader


static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		_data = Economy.read_json(DATA) if FileAccess.file_exists(DATA) else {}
		if DevHooks.has("no-junk-looks"):  # A/B: the scans as they were
			_data = {}
	return _data


static func enabled() -> bool:
	return not data().is_empty()


## The kit variants of a model: Array of {mesh, share, rot? | quat?, yaw?, scale? | size?, flat?, pivot?,
## split?, room?, works?, landmark?, wall?, rare?, land?, land_low?} (what each means: data/junk_looks.json "_doc").
static func variants(model: String) -> Array:
	return (data().get("looks", {}) as Dictionary).get(model, [])


## The look of one piece: `key` is any number that stays the same for the piece from run to run
## (the view uses cell * 4096 + its index in the cell). landmark: also the looks only landmarks wear.
static func pick(model: String, key: int, offset: float = 0.0, landmark: bool = false) -> String:
	var vs: Array = variants(model)
	if vs.is_empty():
		return ""
	var r := fposmod(float(hash([model, key, 9173]) % 100000) / 100000.0 + offset, 1.0)
	for k: int in vs.size():
		r -= float((vs[k] as Dictionary).get("share", 0.0))
		if r < 0.0:
			return "%s#%d" % [model, k] if landmark or not (vs[k] as Dictionary).has("landmark") else ""
	return ""


## The same draw for a place with no room for a trolley or a fridge: the next look that needs none.
static func pick_small(model: String, key: int, offset: float = 0.0) -> String:
	for k: int in 24:
		var look: String = pick(model, key, offset + k * 0.381966)
		if not spec(look).has("room"):
			return look
	return ""


static func host(look: String) -> String:
	return look.get_slice("#", 0)


static func spec(look: String) -> Dictionary:
	if not look.contains("#"):
		return {}
	var vs: Array = variants(host(look))
	var k: int = int(look.get_slice("#", 1))
	return vs[k] if k < vs.size() else {}


## True for a look that should never stand on its side (a keyboard, a paper pile): the view
## lays a "lying" piece of it flat again.
static func is_flat(look: String) -> bool:
	return bool(spec(look).get("flat", false))


## Every look id the field can show (for warm-up behind the loading screen).
static func all_looks() -> PackedStringArray:
	var out := PackedStringArray()
	for model: String in data().get("looks", {}):
		for k: int in variants(model).size():
			out.append("%s#%d" % [model, k])
	return out


static func is_litter(piece: String) -> bool:
	return LITTER.has(piece)


## A look seen so seldom that two in one district would read as a copy.
static func is_rare(look: String) -> bool:
	return bool(spec(look).get("rare", false))


static func is_large(piece: String) -> bool:
	return LARGE.has(piece)


## The looks a landmark of this model can take, "" for the model itself, when one of them is large
## junk (else none): neighbours then take different ones.
static func large_choices(model: String) -> PackedStringArray:
	var out := PackedStringArray()
	var large: bool = false
	var left: float = 1.0
	for k: int in variants(model).size():
		var sp: Dictionary = variants(model)[k]
		large = large or is_large(str(sp["mesh"]))
		left -= float(sp.get("share", 0.0))
		if float(sp.get("share", 0.0)) > 0.0:
			out.append("%s#%d" % [model, k])
	if left > 0.001:
		out.append("")
	return out if large else PackedStringArray()


## The look of one large thing: its own pick, or the next one that no neighbour in `taken` wears.
## A rare look only ever comes from its own pick.
static func pick_apart(model: String, key: int, taken: PackedStringArray) -> String:
	var own: String = pick(model, key, 0.0, true)
	var all: PackedStringArray = large_choices(model)
	for k: int in all.size():
		var look: String = all[(maxi(all.find(own), 0) + k) % all.size()]
		if not taken.has(look) and (look == own or not is_rare(look)):
			return look
	return own


## Triangle budget of a litter or large piece for this quality preset: lod 0 near, 1 far.
static func litter_tris(piece: String, lod: int) -> int:
	var q: int = clampi(Settings.quality, 0, 3)
	if lod == 1:
		return JunkLod.FAR_TRIS[maxi(q - 1, 0) if SMALL.any(func(kind: String) -> bool: return piece.begins_with(kind)) else q]
	return LARGE_NEAR_TRIS[q] if is_large(piece) else LITTER_NEAR_TRIS[q]


static func litter_path(piece: String) -> String:
	if is_large(piece):
		return "%s%s/%s.res" % [LARGE_DIR, piece, piece]
	return LITTER_DIR + str(LITTER_FILES.get(piece, piece)) + ".res"


static func _litter_full(piece: String) -> Mesh:
	if not _litter.has(piece):
		_litter[piece] = load(litter_path(piece))
	return _litter[piece]


## A large piece at a field budget with only the points that reduction draws: its file shares 30,000
## between eleven of them, and points of the others would spoil every measure taken here.
static func _large_mesh(name: String, tris: int) -> Mesh:
	var key: String = "%s@%d" % [name, tris]
	if _large.has(key):
		return _large[key]
	var arr: Array = MeshData.arrays(AssetLib.lite(_litter_full(name), tris), 0)
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var place: Dictionary = {}  # old point -> new point
	var keep := PackedInt32Array()
	for i: int in index.size():
		if not place.has(index[i]):
			place[index[i]] = keep.size()
			keep.append(index[i])
		index[i] = place[index[i]]
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = index
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	for old: int in keep:
		points.append(arr[Mesh.ARRAY_VERTEX][old])
		normals.append(arr[Mesh.ARRAY_NORMAL][old])
		uvs.append(arr[Mesh.ARRAY_TEX_UV][old])
		for k: int in 4:
			tangents.append(arr[Mesh.ARRAY_TANGENT][old * 4 + k])
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	MeshData.note(mesh, [out])
	_large[key] = mesh
	return mesh


static func kit_mesh(name: String, lod: int) -> Mesh:
	if Salvage.has_item(name):
		return Salvage.new().mesh(name, 1 - lod)
	if is_litter(name):
		return AssetLib.lite(_litter_full(name), litter_tris(name, lod))
	if is_large(name):
		return _large_mesh(name, litter_tris(name, lod))
	if _kit.is_empty():
		for kit: String in KITS:
			var path: String = KIT_DIR + kit + ".glb"
			var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
			if ps == null:
				continue
			var root: Node = ps.instantiate()
			for n: Node in root.find_children("*", "MeshInstance3D", true, false):
				_kit[String(n.name)] = (n as MeshInstance3D).mesh
				_kit_of[String(n.name).get_slice("_lod", 0)] = kit
			root.free()
		_kit["_"] = null
	return _kit.get("%s_lod%d" % [name, lod])


## All that fetch() opens.
static func files() -> PackedStringArray:
	var out := PackedStringArray()
	if not enabled():
		return out
	for kit: String in KITS:
		out.append(KIT_DIR + kit + ".glb")
		for t: String in ["albedo", "orm", "normal"]:
			out.append("%s%s_%s.png" % [KIT_DIR, kit, t])
	for t: String in ["color", "orm", "normal"]:
		out.append("%slitter_%s.png" % [LITTER_DIR, t])
	for piece: String in LARGE:
		for t: String in ["color", "orm", "normal"]:
			out.append("%s_%s.png" % [LARGE_DIR + piece + "/" + piece, t])
	for piece: String in LITTER + LARGE:
		out.append(litter_path(piece))
	return out


## Behind the loading screen: the kit and its maps on a loader thread.
static func fetch() -> void:
	if not enabled():
		return
	var keep: Array = []
	BuildBudget.ahead(files())
	for path: String in files():
		keep.append(await BuildBudget.fetch(path))
	for piece: String in LITTER + LARGE:
		_litter_full(piece)
	kit_mesh("", 0)
	for kit: String in KITS:
		_kit_material("", AABB(), false, kit)
	keep.clear()


## A kit variant fitted into its host model's box: turned (rot, degrees), scaled to fit (times
## `scale`), its base on the host's base and centred on the host or its pickup
## pivot, so the piece's own transform and seat hold. lod 0 near, 1 far.
static func look_mesh(look: String, lod: int) -> Mesh:
	var key: String = _fit_key(look, lod)
	if not _fit.has(key):
		var job: Dictionary = fit_job(look, lod)
		fit(job)
		keep_fit(job)
	return _fit[key]


static func _far_off(look: String, lod: int) -> float:
	return JunkLod.FAR_OFF_M[clampi(Settings.quality, 0, 3)] if lod == 1 and not is_large(str(spec(look).get("mesh", ""))) else 0.0


static func _fit_key(look: String, lod: int) -> String:
	var key: String = "%s|%d" % [look, lod]
	var piece: String = str(spec(look).get("mesh", ""))
	if is_large(piece) or is_litter(piece):
		key += "|%d" % litter_tris(piece, lod)  # its reductions follow the quality preset
	return key + "|light" if _far_off(look, lod) > 0.0 else key


## look_mesh() in three parts, so that a worker thread can do the slow one, fit() (JunkMeshes). This one, and
## keep_fit() after it, are for the main thread. Empty: made already, or no such piece.
static func fit_job(look: String, lod: int) -> Dictionary:
	var sp: Dictionary = spec(look)
	var key: String = _fit_key(look, lod)
	if _fit.has(key):
		return {}
	var large: bool = is_large(str(sp.get("mesh", "")))
	var src0: Mesh = kit_mesh(str(sp.get("mesh", "")), 0)
	var src: Mesh = kit_mesh(str(sp.get("mesh", "")), lod)
	if src0 == null or src == null:
		_fit[key] = null
		return {}
	var hb: AABB = AssetLib.model_aabb(host(look))
	var b: Basis = _turn(sp, "quat")
	var vb: AABB = _turned_box(src0, b, sp.has("quat"))
	var s: float = minf(hb.size.x / maxf(vb.size.x, 0.001), minf(hb.size.y / maxf(vb.size.y, 0.001), hb.size.z / maxf(vb.size.z, 0.001)))
	s = float(sp["size"]) if sp.has("size") else s * float(sp.get("scale", 1.0))
	# Never drawn bigger than the model it stands in for (or half a metre): the start area's rule
	# that nothing junk-looking there is over 0.6 m (StartArea.junk_props) reads the drawn mesh.
	var cap: float = maxf(hb.size.length(), MAX_SIZE / 0.577) / maxf((vb.size * s).length(), 0.001)
	if not large:  # its hosts never lie in the start area (test_large_junk_stays_out_of_the_start_area)
		s *= minf(1.0, cap)
	var xf := Transform3D(b.scaled(Vector3.ONE * s), Vector3.ZERO)
	var fb := AABB(vb.position * s, vb.size * s)
	# The wine scan's origin is the first bottle, 302 mm off centre. A
	# compact replacement there would sit entirely outside its aim cue.
	var hc: Vector3 = Vector3.ZERO if sp.get("pivot", false) else hb.get_center()
	var fc: Vector3 = fb.get_center()
	xf.origin = Vector3(hc.x - fc.x, hb.position.y - fb.position.y, hc.z - fc.z)
	_fit_box[look] = AABB(fb.position + xf.origin, fb.size)
	if large and lod == 1:  # a tipped car's reductions rest on other corners: seat each on its own
		xf.origin.y = hb.position.y - _turned_box(src, b, true).position.y * s
	return {"look": look, "far": lod == 1, "key": key, "src": src, "arrays": MeshData.arrays(src, 0), "xf": xf, "turn": b, "off": _far_off(look, lod)}


static func fit(job: Dictionary) -> void:
	if job.is_empty():
		return
	var arr: Array = job["arrays"]
	var xf: Transform3D = job["xf"]
	var b: Basis = job["turn"]
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in v.size():
		v[i] = xf * v[i]
	arr[Mesh.ARRAY_VERTEX] = v
	if arr[Mesh.ARRAY_NORMAL] != null:
		var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i: int in nr.size():
			nr[i] = (b * nr[i]).normalized()
		arr[Mesh.ARRAY_NORMAL] = nr
	if arr[Mesh.ARRAY_TANGENT] != null:
		var tg: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
		for i: int in range(0, tg.size(), 4):
			var t: Vector3 = (b * Vector3(tg[i], tg[i + 1], tg[i + 2])).normalized()
			tg[i] = t.x
			tg[i + 1] = t.y
			tg[i + 2] = t.z
		arr[Mesh.ARRAY_TANGENT] = tg
	var light: Array = JunkLod.lighter_arrays([arr], job["off"])
	job["arrays"] = arr if light.is_empty() else light[0][1]


static func keep_fit(job: Dictionary) -> void:
	if job.is_empty() or _fit.has(job["key"]):
		return
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job["arrays"])
	MeshData.note(out, [job["arrays"]])
	var look: String = job["look"]
	var piece: String = spec(look)["mesh"]
	if Salvage.has_item(piece):
		out.surface_set_material(0, (job["src"] as Mesh).surface_get_material(0))
	else:
		out.surface_set_material(0, _kit_material(look, _fit_box[look], job["far"], kit_of(piece)))
	_fit[job["key"]] = out


## The lighter versions of litter and large pieces that the looks are made of, each once: [piece, triangles].
## `marks`: models that stand as landmarks, which wear a finer one.
static func reductions(marks: Array[String]) -> Array:
	var out: Array = []
	for look: String in all_looks():
		var piece: String = str(spec(look).get("mesh", ""))
		if not (is_litter(piece) or is_large(piece)):
			continue
		var tris: Array[int] = [litter_tris(piece, 0), litter_tris(piece, 1)]
		if marks.has(host(look)) and spec(look).has("size"):
			tris.append(JunkLod.LANDMARK_TRIS[clampi(Settings.quality, 0, 3)])
		for n: int in tris:
			if [piece, n] not in out:
				out.append([piece, n])
	return out


## How a look's piece is turned: "rot" in degrees or the quaternion named by `pose`, then "yaw".
static func _turn(sp: Dictionary, pose: String) -> Basis:
	var rot: Array = sp.get("rot", [0, 0, 0])
	var b := Basis.from_euler(Vector3(deg_to_rad(float(rot[0])), deg_to_rad(float(rot[1])), deg_to_rad(float(rot[2]))))
	if sp.has(pose):
		var q: Array = sp[pose]
		b = Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized())
	return Basis(Vector3.UP, deg_to_rad(float(sp.get("yaw", 0.0)))) * b


## A litter or large look as a landmark: {mesh, xf, box, material}. The mesh keeps the art's own
## points (a car has 30,000) and is turned by xf; box is what it fills, for its collider. {} for
## every other look.
static func landmark(look: String, max_tris: int) -> Dictionary:
	var key: String = "%s|%d|%d" % [look, max_tris, Settings.quality]
	if not _landmarks.has(key):
		_landmarks[key] = _landmark(look, max_tris)
	return _landmarks[key]


static func _landmark(look: String, max_tris: int) -> Dictionary:
	var sp: Dictionary = spec(look)
	var piece: String = str(sp.get("mesh", ""))
	if not (is_litter(piece) or is_large(piece)) or not sp.has("size"):
		return {}
	var pose: String = "land_low" if Settings.quality == 0 and sp.has("land_low") else "land"
	var b: Basis = _turn(sp, pose)
	var s: float = float(sp["size"])
	var box: AABB = _turned_box(kit_mesh(piece, 0), b, true)
	var lift: float = float(sp[pose][4]) if sp.has(pose) else -box.position.y
	var mid: Vector3 = box.get_center()
	var mesh: Mesh = AssetLib.lite(_litter_full(piece), max_tris)
	return {"mesh": mesh, "xf": Transform3D(b.scaled(Vector3.ONE * s), Vector3(-mid.x, lift, -mid.z) * s),
		"box": AABB(Vector3(-box.size.x * 0.5, 0.0, -box.size.z * 0.5) * s, box.size * s),
		"material": _kit_material(look, mesh.get_aabb(), false, kit_of(piece), "land")}


## A long thing set down on uneven ground: turned to the slope under its four corners and put on
## their mean height. ground: Callable(direction) -> the surface point there.
static func on_slope(xf: Transform3D, box: AABB, ground: Callable) -> Transform3D:
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var at: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		at.append(ground.call((xf * (foot + Vector3(c.x * box.size.x, 0.0, c.y * box.size.z) * 0.4)).normalized()))
	var up: Vector3 = xf.basis.y.normalized()
	var normal: Vector3 = (at[2] - at[0]).cross(at[3] - at[1]).normalized()
	if normal.dot(up) < 0.0:
		normal = -normal
	var b: Basis = Basis(Quaternion(up, normal)) * xf.basis
	return Transform3D(b, (at[0] + at[1] + at[2] + at[3]) * 0.25 - b * foot)


## The box of a mesh turned by b. A slanted pose is measured on its points: the box of a turned box
## is too big, and the piece would float.
static func _turned_box(mesh: Mesh, b: Basis, slanted: bool) -> AABB:
	if not slanted:
		return Transform3D(b, Vector3.ZERO) * mesh.get_aabb()
	var points: PackedVector3Array = MeshData.arrays(mesh, 0)[Mesh.ARRAY_VERTEX]
	var out := AABB(b * points[0], Vector3.ZERO)
	for v: Vector3 in points:
		out = out.expand(b * v)
	return out


## How deep a piece of this look, `height` metres tall as drawn, may sit in a street's surface.
static func street_overlap(look: String, height: float) -> float:
	var piece: String = str(spec(look).get("mesh", ""))
	if is_litter(piece) and THIN.any(func(kind: String) -> bool: return piece.begins_with(kind)):
		return THIN_OVERLAP_M
	return clampf(height * 0.1, 0.002, 0.018)


## The outermost points of a drawn piece (at most 64), to find its lowest point in any pose without
## reading the whole mesh again.
static func feet(model: String, look: String) -> PackedVector3Array:
	var key: String = model + "|" + look
	if _feet.has(key):
		return _feet[key]
	var mesh: Mesh = look_mesh(look, 0) if look != "" else AssetLib.model_mesh_lite(model, 320)
	var points := PackedVector3Array()
	for s: int in mesh.get_surface_count() if mesh else 0:
		points.append_array(MeshData.arrays(mesh, s)[Mesh.ARRAY_VERTEX])
	var out := PackedVector3Array()
	for k: int in 64 if not points.is_empty() else 0:
		var y: float = 1.0 - (k + 0.5) / 32.0
		var side: Vector2 = Vector2.from_angle(k * 2.39996) * sqrt(1.0 - y * y)
		var way := Vector3(side.x, y, side.y)
		var best: Vector3 = points[0]
		for v: Vector3 in points:
			if v.dot(way) > best.dot(way):
				best = v
		if not out.has(best):
			out.append(best)
	_feet[key] = out
	return out


## The fitted box of a look (the host's box for "").
static func look_aabb(look: String, model: String) -> AABB:
	if look.contains("#"):
		if not _fit_box.has(look):
			look_mesh(look, 0)
		if _fit_box.has(look):
			return _fit_box[look]
	return AssetLib.model_aabb(model)


## How far a "lying" piece of this look must drop (in its own scale-1 metres, along the planet's
## up) to touch the ground: a lying piece is seated on half its host's depth.
static func lie_drop(look: String) -> float:
	if not look.contains("#"):
		return 0.0
	var hb: AABB = AssetLib.model_aabb(host(look))
	if is_flat(look):
		return hb.size.z * 0.5 + hb.position.y  # back on its base: lying seat minus upright seat
	var drop: float = (hb.size.z - look_aabb(look, "").size.z) * 0.5
	# A litter bottle is rounder than the flask it stands in for: seat its own side on the ground
	# (a negative drop), or half of it would lie under the soil.
	var piece: String = str(spec(look).get("mesh", ""))
	return drop if is_litter(piece) or is_large(piece) else maxf(0.0, drop)


## A loose sack slumps, a tightly packed one stands tall and narrow. Its
## existing scale jitter supplies the variation, independent of load order,
## LOD and how many bites have already been taken. Never enlarge the mesh.
static func sack_pose(xf: Transform3D, box: AABB) -> Transform3D:
	var bottom := box.get_center()
	bottom.y = box.position.y
	var seat := xf * bottom
	var fullness := fposmod(xf.basis.x.length() * 19.7, 1.0)
	xf.basis.y *= lerpf(0.54, 1.0, fullness)
	xf.basis.z *= lerpf(1.0, 0.78, fullness)
	xf.origin = seat - xf.basis * bottom
	return xf


static func _tone(model: String) -> Dictionary:
	var t: Dictionary = (data().get("tone", {}) as Dictionary)
	var out: Dictionary = (t.get("default", {}) as Dictionary).duplicate()
	out.merge(t.get(model, {}), true)
	return out


static func _shader(far: bool) -> Shader:
	if far:
		if _far_shader == null:
			_far_shader = load(FAR_SHADER)
		return _far_shader
	if _piece_shader == null:
		_piece_shader = load(PIECE_SHADER)
	return _piece_shader


static func _apply_tone(m: ShaderMaterial, model: String, box: AABB) -> void:
	var t: Dictionary = _tone(model)
	m.set_shader_parameter("box_center", box.get_center())
	m.set_shader_parameter("box_half", box.size * 0.5)
	m.set_shader_parameter("sat", float(t.get("sat", 0.8)))
	m.set_shader_parameter("val", float(t.get("val", 0.9)))
	m.set_shader_parameter("dust_amt", float(t.get("dust", 0.12)))
	var g: Dictionary = data().get("ground", {})
	if g.has("dirt"):
		m.set_shader_parameter("dirt", Color(float(g["dirt"][0]), float(g["dirt"][1]), float(g["dirt"][2])))
	if g.has("dust"):
		m.set_shader_parameter("dust", Color(float(g["dust"][0]), float(g["dust"][1]), float(g["dust"][2])))
	# the dirt climbs a share of the piece's height, within sensible limits
	m.set_shader_parameter("dirt_h", clampf(minf(box.size.y, box.size.z) * float(g.get("dirt_share", 0.3)), 0.025, float(g.get("dirt_max", 0.14))))


## The kit a piece comes from ("litter" for the litter set, "junk_kit" for a name no kit has).
static func kit_of(piece: String) -> String:
	if is_litter(piece):
		return "litter"
	if is_large(piece):
		return piece
	kit_mesh("", 0)
	return _kit_of.get(piece, KITS[0])


## The tone entry of a kit in junk_looks.json: "kit" for the first, "kit_b" for junk_kit_b,
## "litter" for the litter set, "large" for large junk.
static func _kit_tone(kit: String) -> String:
	if is_large(kit):
		return "large"
	return "kit" if kit == KITS[0] else kit.trim_prefix("junk_")


static func _kit_material(look: String, box: AABB, far: bool = false, kit: String = "junk_kit", use: String = "") -> ShaderMaterial:
	var key: String = "kit:%s:%s:%s:%s" % [look, far, kit, use]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var item := look.trim_prefix("item:") if look.begins_with("item:") else ""
	if not far and QuayProps.PROFILES.has(item):
		m.shader = QuayProps.SHADER
		m.set_shader_parameter("profile", QuayProps.PROFILES[item])
	else:
		m.shader = _shader(false)
	var own: bool = kit == "litter" or is_large(kit)  # the art partner's maps
	var maps: String = (LARGE_DIR + kit + "/" if is_large(kit) else (LITTER_DIR if own else KIT_DIR)) + kit
	m.set_shader_parameter("albedo_tex", load(maps + ("_color.png" if own else "_albedo.png")))
	m.set_shader_parameter("orm_tex", load(maps + "_orm.png"))
	m.set_shader_parameter("normal_tex", load(maps + "_normal.png"))
	m.set_shader_parameter("ao_mix", 1.0)
	if far:
		m.set_shader_parameter("normal_scale", 0.4)
	if look != "":
		_apply_tone(m, _kit_tone(kit), box)
		var sp: Dictionary = spec(look)
		if item == "":
			m.set_shader_parameter("finish", FINISHES.get(sp.get("mesh", ""), Finish.ORIGINAL))
			if INKS.has(host(look)):
				m.set_shader_parameter("ink", INKS[host(look)])
		if sp.has("val"):
			m.set_shader_parameter("val", float(sp["val"]))
		if sp.has("tint"):
			m.set_shader_parameter("albedo", Color(float(sp["tint"][0]), float(sp["tint"][1]), float(sp["tint"][2])))
	_mats[key] = m
	return m


## A scan's surface material as the piece shader (same maps), with the model's tone and box.
## Transparent or odd materials are kept as they are.
static func piece_material(src: Material, model: String, box: AABB) -> Material:
	if src == null or not (src is BaseMaterial3D):
		return src
	var bm: BaseMaterial3D = src
	if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return src
	var key: String = "scan:%s:%d" % [model, src.get_instance_id()]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = _shader(false)
	m.set_shader_parameter("finish", FINISHES.get(model, Finish.ORIGINAL))
	if bm.albedo_texture:
		m.set_shader_parameter("albedo_tex", bm.albedo_texture)
	m.set_shader_parameter("albedo", bm.albedo_color)
	if bm.normal_enabled and bm.normal_texture:
		m.set_shader_parameter("normal_tex", bm.normal_texture)
		m.set_shader_parameter("normal_scale", bm.normal_scale)
	else:
		m.set_shader_parameter("normal_scale", 0.0)
	var orm: Texture2D = bm.roughness_texture if bm.roughness_texture else bm.metallic_texture
	if orm:
		m.set_shader_parameter("orm_tex", orm)
		m.set_shader_parameter("roughness_mul", bm.roughness if bm.roughness_texture else 1.0)
		m.set_shader_parameter("metallic_mul", bm.metallic if bm.metallic_texture else 0.0)
		m.set_shader_parameter("ao_mix", 1.0 if bm.ao_enabled and bm.ao_texture == orm else 0.0)
	else:
		m.set_shader_parameter("roughness_mul", bm.roughness)
		m.set_shader_parameter("metallic_mul", bm.metallic)
	_apply_tone(m, model, box)
	_mats[key] = m
	return m


## The far band's material for a model (vertex colours; JunkFarSingle).
static func far_material(model: String, box: AABB) -> ShaderMaterial:
	var key: String = "far:%s" % model
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = _shader(true)
	_apply_tone(m, model, box)
	var g: Dictionary = data().get("ground", {})
	if g.has("far_mean"):
		m.set_shader_parameter("far_mean", Color(float(g["far_mean"][0]), float(g["far_mean"][1]), float(g["far_mean"][2])))
	m.set_shader_parameter("far_amt", float(g.get("far_amt", 0.45)))
	_mats[key] = m
	return m


## A copy of a scan mesh (any LOD of `model`) wearing the piece shader. Main thread or worker:
## reads surfaces through AssetLib's snapshots.
static func dressed(mesh: Mesh, model: String) -> Mesh:
	if mesh == null or not enabled() or not (mesh is ArrayMesh):
		return mesh
	var key: String = "%d" % mesh.get_rid().get_id()
	if _near.has(key):
		return _near[key]
	var box: AABB = AssetLib.model_aabb(model)
	var out := ArrayMesh.new()
	var made: Array = []
	for s: int in mesh.get_surface_count():
		var arr: Array = AssetLib.surf_arrays(mesh, s)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		made.append(arr)
		out.surface_set_material(s, piece_material(mesh.surface_get_material(s), model, box))
	AssetLib.surf_note(out, made)
	_near[key] = out
	return out


## The far band's mesh for a model: JunkFarSingle's one-surface mesh (vertex colours) under the far
## shader; a model that was one surface anyway keeps its maps, in the piece shader.
static func far(mesh: Mesh, model: String) -> Mesh:
	if mesh == null or not enabled() or not (mesh is ArrayMesh):
		return mesh
	if mesh.surface_get_material(0) == JunkFarSingle.material():
		mesh.surface_set_material(0, far_material(model, AssetLib.model_aabb(model)))
		return mesh
	if mesh.surface_get_material(0) is ShaderMaterial:
		return mesh  # dressed already
	return dressed(mesh, model)


## Standalone kit pieces. The landing deck uses LOD 0 and the litter carpet
## uses LOD 1. Host-fitted field pickups use look_mesh and keep their budget.
static func kit_item(name: String, lod: int) -> Mesh:
	if Salvage.has_item(name):
		return Salvage.new().mesh(name, 2 if lod == 0 else 0)
	var key: String = "item:%s|%d" % [name, lod]
	if _fit.has(key):
		return _fit[key]
	var src: Mesh = kit_mesh(name, lod)
	var out: Mesh = src
	if src != null:
		out = ArrayMesh.new()
		var arrays := MeshData.arrays(src, 0)
		if lod == 0 and QuayProps.PROFILES.has(name):
			QuayProps.dress(name, arrays)
		(out as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m: ShaderMaterial = _kit_material("item:" + name, src.get_aabb(), lod == 1, kit_of(name))
		_apply_tone(m, _kit_tone(kit_of(name)), src.get_aabb())
		out.surface_set_material(0, m)
	_fit[key] = out
	return out
