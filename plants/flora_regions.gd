class_name FloraRegions
extends RefCounted
## Each part of the planet grows its own plant community (data/life.json "flora"). A clean cell takes
## the community of its nearest base (by the base's id, else by its town look), and where the land is
## marsh, dust or frost, that biome's community over it. Nothing has a hard border: two bases'
## communities blend over `blend_m` either side of the line halfway between them, and a biome's
## comes in over its share of the cells round it (`edge_rings`). CellVerdure (plants/cell_verdure.gd)
## asks a cell's weights once, picks a community per plant spot from them through a slow noise (so
## a border is a ragged mix of patches, not dots), and scales the cell's spot counts by the blend.
## The look only: nothing here is saved, and the hex levels, money and wildlife are not touched.

## Numbers every community has (1 = as the kit was before regions; see data/life.json flora._doc).
const KEYS: Array[String] = ["tree_k", "bush_k", "flower_k", "grass_h", "grass_k", "tall_k", "fern_k", "moss_k", "dry"]
const DEFAULTS: Dictionary = {"tree_k": 1.0, "bush_k": 1.0, "flower_k": 1.0, "grass_h": 1.0, "grass_k": 1.0, "tall_k": 1.0,
	"fern_k": 1.0, "moss_k": 1.0, "dry": 0.0}

## Parsed communities: {name, trees: PackedInt32Array (FloraKit.TREES indices, weighted), bushes:
## PackedStringArray (weighted), flowers: Array of [kind index, Color] (weighted), bush_petal: Color, k...}.
var comms: Array[Dictionary] = []
var index: Dictionary = {}  # name -> index in comms
var fallback: int = 0
var blend_m: float = 320.0
var edge_rings: int = 3
var radius: float = 1840.0
var hub_dirs: Array[Vector3] = []
var hub_comm: PackedInt32Array = PackedInt32Array()
var biome_comm: Dictionary = {}  # PlanetData biome index -> community index
var _by_hub: Dictionary = {}
var _by_town: Dictionary = {}


## From the "flora" section of data/life.json (LifeCfg.section("flora")).
static func from_cfg(sec: Dictionary) -> FloraRegions:
	var r := FloraRegions.new()
	r.blend_m = maxf(1.0, float(sec.get("blend_m", 320.0)))
	r.edge_rings = clampi(int(sec.get("edge_rings", 3)), 0, 6)
	var cs: Variant = sec.get("communities", {})
	if cs is Dictionary:
		var names: Array = (cs as Dictionary).keys()
		names.sort()  # a fixed order, whatever the file's
		for nm: Variant in names:
			if str(nm).begins_with("_") or not ((cs as Dictionary)[nm] is Dictionary):
				continue
			r.index[str(nm)] = r.comms.size()
			r.comms.append(parse_community(str(nm), (cs as Dictionary)[nm]))
	if r.comms.is_empty():
		r.index["meadow"] = 0
		r.comms.append(parse_community("meadow", {}))
	r.fallback = int(r.index.get(str(sec.get("default", "meadow")), 0))
	for key: String in ["hubs", "towns"]:
		var m: Variant = sec.get(key, {})
		if m is Dictionary:
			for k: Variant in m:
				if r.index.has(str(m[k])):
					(r._by_hub if key == "hubs" else r._by_town)[str(k)] = int(r.index[str(m[k])])
	var bm: Variant = sec.get("biomes", {})
	if bm is Dictionary:
		for k: Variant in bm:
			var bi: int = PlanetData.BIOMES.find(str(k))
			if bi >= 0 and r.index.has(str(bm[k])):
				r.biome_comm[bi] = int(r.index[str(bm[k])])
	return r


static func parse_community(nm: String, d: Dictionary) -> Dictionary:
	var c: Dictionary = {"name": nm}
	for k: String in KEYS:
		var v: Variant = d.get(k, DEFAULTS[k])
		c[k] = float(v) if (v is float or v is int) else float(DEFAULTS[k])
	var trees := PackedInt32Array()
	for e: Array in _weighted(d.get("trees", {"oak": 2, "birch": 2, "pine": 2, "blossom": 1})):
		var sp: int = FloraKit.TREES.find(str(e[0]))
		if sp >= 0:
			for n: int in int(e[1]):
				trees.append(sp)
	c["trees"] = trees if not trees.is_empty() else PackedInt32Array([1])
	var bushes := PackedStringArray()
	for e: Array in _weighted(d.get("bushes", {"bush_a": 1, "bush_b": 1, "bush_c": 1})):
		if FloraKit.BUSHES.has(str(e[0])):
			for n: int in int(e[1]):
				bushes.append(str(e[0]))
	c["bushes"] = bushes if not bushes.is_empty() else PackedStringArray(["bush_a"])
	var flowers: Array = []
	var fl: Variant = d.get("flowers", [])
	for f: Variant in fl if fl is Array else []:
		if not (f is Array) or (f as Array).size() < 2:
			continue
		var kind: int = FloraKit.FLOWERS.find("flower_" + str(f[0]))
		if kind < 0:
			continue
		var col: Color = Color.from_string(str(f[1]), Color(0.95, 0.93, 0.86))
		for n: int in clampi(int(round(float(f[2]) if (f as Array).size() > 2 else 1.0)), 1, 12):
			flowers.append([kind, col])
	if flowers.is_empty():
		flowers.append([0, Color(0.95, 0.93, 0.86)])
	c["flowers"] = flowers
	c["bush_petal"] = Color.from_string(str(d.get("bush_petal", "#e9d3d2")), Color(0.91, 0.83, 0.82))
	return c


## {name: weight} -> [[name, count]] in name order, each weight rounded to a whole count (at least 1).
static func _weighted(v: Variant) -> Array:
	var out: Array = []
	if not (v is Dictionary):
		return out
	var ks: Array = (v as Dictionary).keys()
	ks.sort()
	for k: Variant in ks:
		var w: float = float((v as Dictionary)[k]) if ((v as Dictionary)[k] is float or (v as Dictionary)[k] is int) else 0.0
		if w > 0.0:
			out.append([str(k), clampi(int(round(w)), 1, 12)])
	return out


## A base at direction `dir` (from the globe's centre): its community by id, else by town look.
func add_hub(dir: Vector3, hub_id: String, town: String) -> void:
	hub_dirs.append(dir.normalized())
	hub_comm.append(int(_by_hub.get(hub_id, _by_town.get(town, fallback))))


func community(name: String) -> int:
	return int(index.get(name, -1))


## Weights of the communities at a point: {community index: weight}, summing to 1. `biome_share`:
## {biome index: share 0..1 of the land cells round the point}.
func weights(dir: Vector3, biome_share: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	var d1: float = INF
	var d2: float = INF
	var h1: int = -1
	var h2: int = -1
	var u: Vector3 = dir.normalized()
	for i: int in hub_dirs.size():
		var d: float = u.angle_to(hub_dirs[i]) * radius
		if d < d1:
			d2 = d1
			h2 = h1
			d1 = d
			h1 = i
		elif d < d2:
			d2 = d
			h2 = i
	if h1 < 0:
		out[fallback] = 1.0
	else:
		# halfway between two bases each has half; blend_m further in, only the nearer one
		var w2: float = 0.0 if h2 < 0 else 0.5 * (1.0 - smoothstep(0.0, 1.0, (d2 - d1) / blend_m))
		out[hub_comm[h1]] = 1.0 - w2
		if w2 > 0.0:
			out[hub_comm[h2]] = float(out.get(hub_comm[h2], 0.0)) + w2
	var over: float = 0.0
	var bw: Dictionary = {}
	for b: Variant in biome_share:
		if not biome_comm.has(int(b)):
			continue
		var w: float = smoothstep(0.1, 0.8, float(biome_share[b]))
		if w > 0.0:
			bw[biome_comm[int(b)]] = float(bw.get(biome_comm[int(b)], 0.0)) + w
			over += w
	if over > 1.0:
		for k: Variant in bw:
			bw[k] = float(bw[k]) / over
		over = 1.0
	for k: Variant in out:
		out[k] = float(out[k]) * (1.0 - over)
	for k: Variant in bw:
		out[k] = float(out.get(k, 0.0)) + float(bw[k])
	return out


## A cell's region: ids and cumulative weights for picking, the blended numbers (KEYS).
func region(w: Dictionary) -> Dictionary:
	var ids := PackedInt32Array()
	var cum := PackedFloat32Array()
	var total: float = 0.0
	var keys: Array = w.keys()
	keys.sort()
	for k: Variant in keys:
		if float(w[k]) <= 0.001:
			continue
		total += float(w[k])
		ids.append(int(k))
		cum.append(total)
	if ids.is_empty():
		ids.append(fallback)
		cum.append(1.0)
		total = 1.0
	var k_out: Dictionary = {}
	for key: String in KEYS:
		var v: float = 0.0
		var prev: float = 0.0
		for j: int in ids.size():
			v += float(comms[ids[j]][key]) * (cum[j] - prev)
			prev = cum[j]
		k_out[key] = v / total
	for j: int in cum.size():
		cum[j] /= total
	return {"ids": ids, "cum": cum, "k": k_out}


## The community a spot takes: u in 0..1 against the region's cumulative weights.
static func pick(reg: Dictionary, u: float) -> int:
	var ids: PackedInt32Array = reg["ids"]
	var cum: PackedFloat32Array = reg["cum"]
	for j: int in ids.size():
		if u < cum[j]:
			return ids[j]
	return ids[ids.size() - 1]


## The community with the largest weight (for a report).
static func main_of(reg: Dictionary) -> int:
	var ids: PackedInt32Array = reg["ids"]
	var cum: PackedFloat32Array = reg["cum"]
	var best: int = ids[0]
	var bw: float = cum[0]
	for j: int in range(1, ids.size()):
		if cum[j] - cum[j - 1] > bw:
			bw = cum[j] - cum[j - 1]
			best = ids[j]
	return best
