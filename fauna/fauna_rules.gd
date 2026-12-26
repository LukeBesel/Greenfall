class_name FaunaRules
extends RefCounted
## [wild] Who lives where (pure rules, unit-tested in tests/test_fauna.gd). Data: data/fauna.json.
## A district is described per hex by a context: {hex, level (-1 = none), hub, water, shore, clean,
## removed (0..1 junk cleared), locked (ice), edge (Sustained+ at the edge of the restored area),
## near_level (best level of a land neighbour)}. plan() turns the contexts into the animals the
## district should have now: Array of {sp, hex, n}, nearest hexes first, capped per species and
## for the district. Counts are stable (seeded by district, hex and species), so animals don't
## flicker as the plan is re-made.
## [wildlife] On the globe a context also says sea (a water cell of the sea, FaunaSea), sea_far (a sea
## cell FaunaSea.FAR_RINGS or more rings from land), sea_clean (the sea cell's floating junk is gone,
## or the shore near it is mostly clean), sea_shore (land next to the sea) and lake_shore (land next to
## other water; "fresh" species want it when on the sea's shore). Fauna adds the region
## "coast" when its hub region holds sea.

const PATH: String = "res://data/fauna.json"
## [fauna-area] How far (grid rings) a hex looks around itself for its "area" share: the cleaned
## share of the land nearby, base yards and water left out. A species' "min_area" gates on it, so one
## cleaned hex in a junked town (or the start yard) no longer draws birds or cats.
const AREA_RINGS: int = 2
const MIN_PATCH: int = 7  # at least a full hex and its six neighbours in area
const FULL_WINDOW: int = 19  # hexes within AREA_RINGS of open land

static var _cfg: Dictionary = {}
static var _by_id: Dictionary = {}
static var _off: Dictionary = {}  # planet tag -> the species that never come there
## Clean share of the planet Lumi is on ("min_planet" waits for it); 1 away from the globe and in tests.
static var planet_clean: float = 1.0

## Kinds planned as one group per hex (one entry, n members), not n animals.
const GROUP_KINDS: Array[String] = ["swarm", "school", "drift"]  # [wildlife] drift: driftbells


static func is_group(kind: String) -> bool:
	return kind in GROUP_KINDS


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
		_add_planets()
		for d: Dictionary in _cfg.get("species", []):
			_by_id[str(d["id"])] = d
	return _cfg


## Each planet's own animals (data/planets/<id>/fauna.json), on top of the shared file:
##   regions / bases   its tags, as in "planets" there      not_here  species that never come to this planet
##   looks             {species: {tint "#rrggbb", amount, model}}: a shared species in this planet's colours,
##                     or in another model (Anvil's lizard)
##   species           animals of its own, as in the shared list. More fields a species may have:
##                     model (another's model), like (another's habits), rig (a skinned model), look,
##                     life (fauna/fauna_life.gd), voice (a sound id), wet, girth, min_planet (the share
##                     of the whole planet that must be clean), codex {hint, desc}, photo {name, desc}
static func _add_planets() -> void:
	var tags: Dictionary = _cfg.get_or_add("planets", {})
	for pid: String in PlanetCfg.ids(true):
		var own: Dictionary = PlanetFiles.read(pid, "fauna.json")
		if own.is_empty():
			continue
		for d: Dictionary in own.get("species", []):
			d["planet"] = pid  # its Codex page waits until that planet is open (OnePlanet)
		(_cfg["species"] as Array).append_array(own.get("species", []))
		own.erase("species")
		PlanetCfg.deep_merge(tags.get_or_add(pid, {}) as Dictionary, own)
		if own.has("not_here"):
			_off[planet_tag(pid)] = own["not_here"]


static func planet_tag(planet: String) -> String:
	return "planet:" + planet


## How a species is coloured on a planet: the planet's own look for it, else the species' own.
static func look(id: String, planet: String) -> Dictionary:
	var own: Dictionary = ((cfg().get("planets", {}) as Dictionary).get(planet, {}) as Dictionary).get("looks", {})
	return own.get(id, def(id).get("look", {}))


## The model a species wears on that planet instead of its own ("" its own): Anvil's lizard has markings.
static func look_model(id: String, planet: String) -> String:
	return str(look(id, planet).get("model", ""))


static func look_color(lk: Dictionary) -> Vector3:
	var c := Color.html(str(lk.get("tint", "#ffffff")))
	return Vector3(c.r, c.g, c.b)


## The skinned model a species wears ("" none). stag: every third deer is a buck.
static func rig_of(id: String, stag: bool) -> String:
	var r: String = str(def(id).get("rig", id if id in ["deer", "fox", "fennec", "arctic_fox"] else ""))
	return "stag" if r == "deer" and stag else r


static func defs() -> Array:
	return cfg().get("species", [])


static func def(id: String) -> Dictionary:
	cfg()
	return _by_id.get(id, {})


static func ids() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in defs():
		out.append(str(d["id"]))
	return out


## Region tags for a district biome: "" (city) -> [city]; ordinary wild biomes -> [wild, wild_*];
## frontier biome ids stay as they are.
static func regions(biome: String) -> Array[String]:
	match biome:
		"":
			return ["city"]
		"dust_dunes":
			return ["wild", "wild_dust"]
		"frostcap":
			return ["wild", "wild_frost"]
		"neon_coast":
			return ["wild", "wild_coast"]
		"rustlands", "fungal_marsh":
			return ["wild"]
	return [biome]


## The animals a planet of the campaign adds to its ground's own (data/fauna.json "planets"): the tags
## its bases share, and the ones a single base adds. A globe's junk set names its ground after the
## planet ("tidewell", "rime"), a tag no species knows, so without this only its coast had animals.
static func planet_regions(planet: String, hub: int) -> Array[String]:
	var own: Dictionary = (cfg().get("planets", {}) as Dictionary).get(planet, {})
	var out: Array[String] = []
	out.assign(own.get("regions", []))
	out.append_array((own.get("bases", {}) as Dictionary).get(str(hub), []))
	return out


static func in_region(d: Dictionary, regs: Array) -> bool:
	for t: Variant in regs:
		if _off.has(t) and d["id"] in _off[t]:
			return false
	for r: Variant in d.get("regions", []):
		if str(r) in regs:
			return true
	return false


static func time_ok(d: Dictionary, night: bool) -> bool:
	match str(d.get("time", "any")):
		"night":
			return night
		"day":
			return not night
	return true


## A junk animal (the rat) that comes out on clean ground after dark ("clean_nights" in the data).
static func on_clean_night(d: Dictionary, ctx: Dictionary, regs: Array, night: bool) -> bool:
	if not night or not d.has("clean_nights") or not bool(ctx.get("clean", false)):
		return false
	for k: String in ["water", "hub", "locked"]:
		if bool(ctx.get(k, false)):
			return false
	return (d["clean_nights"]["regions"] as Array).any(func(r: Variant) -> bool: return r in regs)


## Does this hex suit the species at all (ignoring chance and caps)?
static func suits(d: Dictionary, ctx: Dictionary, regs: Array, night: bool) -> bool:
	if not in_region(d, regs) or not time_ok(d, night) or planet_clean < float(d.get("min_planet", 0.0)):
		return false
	var where: String = str(d.get("where", "land"))
	if where in ["district", "own"]:
		return false  # handled per district; "own": the planet's own code puts it somewhere (Tidewell's sea)
	if on_clean_night(d, ctx, regs, night):
		return true
	var lv: Array = d.get("levels", [0, 5])
	if where == "sea":  # [wildlife] the sea's own animals: back once its junk is gone or the shore near it is mostly clean
		if not bool(ctx.get("sea", false)):
			return false
		if not bool(ctx.get("clean", false)) and not bool(ctx.get("sea_clean", false)):
			return false
		return not bool(d.get("open_sea", false)) or bool(ctx.get("sea_far", false))
	if where == "water":
		if not bool(ctx.get("water", false)):
			return false
		if bool(ctx.get("sea", false)):  # [wildlife] lake fish and ducks keep to the lakes; a turtle also swims off a clean shore
			return bool(d.get("sea_ok", false)) and not bool(ctx.get("sea_far", false)) and (bool(ctx.get("clean", false)) or bool(ctx.get("sea_clean", false)))
		if not bool(ctx.get("clean", false)):
			return false
		return not d.has("near_level") or int(ctx.get("near_level", 0)) >= int(d["near_level"])
	if bool(ctx.get("water", false)):
		return false
	if bool(ctx.get("locked", false)) and not bool(d.get("ice_ok", false)):
		return false
	if where == "shore" and not bool(ctx.get("shore", false)):
		return false
	if bool(d.get("sea_shore_on_coast", false)) and "coast" in regs and not bool(ctx.get("sea_shore", false)):
		return false  # [wildlife] in a coast hub gulls and seals keep to the sea's shore, not a lake's
	if bool(d.get("fresh", false)) and bool(ctx.get("sea_shore", false)) and not bool(ctx.get("lake_shore", true)):
		return false  # [wildlife] frogs: fresh water only (a shore on the sea alone won't do)
	if float(ctx.get("area", 1.0)) < float(d.get("min_area", 0.0)):
		return false  # [fauna-area] the land around isn't restored enough yet
	var level: int = int(ctx.get("level", -1))
	if bool(ctx.get("hub", false)):
		if not bool(d.get("hub_ok", false)):
			return false
		level = int(ctx.get("near_level", -1))  # [fauna-area] a base yard is as green as the land beside it (no free level 1)
	if level < 0:
		return false
	if level < int(lv[0]) or level > int(lv[1]):
		return false
	if bool(d.get("junk", false)):
		return not bool(ctx.get("clean", false)) and float(ctx.get("removed", 0.0)) < 0.92
	if bool(d.get("edge", false)) and not bool(ctx.get("edge", false)) and not d.has("inland"):
		return false
	return true


## How many of the species this hex gets now (0 when it doesn't suit). Rats thin out as their
## hex is cleaned; fish grow with lake clarity.
static func count_for(d: Dictionary, ctx: Dictionary, regs: Array, night: bool, district_seed: int, clarity: float = 0.0) -> int:
	if not suits(d, ctx, regs, night):
		return 0
	var r := RandomNumberGenerator.new()
	r.seed = hash([district_seed, int(ctx.get("hex", 0)), str(d["id"])])
	if on_clean_night(d, ctx, regs, night):
		return 1 if r.randf() < float(d["clean_nights"]["chance"]) else 0
	# "inland": the chance away from the edge, once there is no edge left near (a wholly restored land).
	if r.randf() >= float(d.get("chance" if bool(ctx.get("edge", false)) or not d.has("inland") else "inland", 1.0)):
		return 0
	var ph: Array = d.get("per_hex", [1, 1])
	var n: int = r.randi_range(int(ph[0]), int(ph[1]))
	if bool(d.get("junk", false)):
		n = int(ceil(float(n) * (1.0 - float(ctx.get("removed", 0.0)))))
	if str(d.get("kind", "")) == "school":
		n = int(round(float(n) * (0.7 + 0.3 * clampf(clarity, 0.0, 1.0)) + clampf(clarity, 0.0, 1.0) * 2.0))
	return maxi(n, 0)


## Young ones that come along with a group on this hex ("young" in its life data); the same every time.
static func young_for(d: Dictionary, h: int, district_seed: int) -> int:
	var y: Dictionary = (d.get("life", {}) as Dictionary).get("young", {})
	if y.is_empty():
		return 0
	var r := RandomNumberGenerator.new()
	r.seed = hash([district_seed, h, str(d["id"]), "young"])
	return r.randi_range(int(y["n"][0]), int(y["n"][1])) if r.randf() < float(y.get("chance", 0.5)) else 0


## Share of the land in these contexts that is clean (base yards left out; 1 when there is none).
static func clean_share(contexts: Array) -> float:
	var land: int = 0
	var clean: int = 0
	for c: Dictionary in contexts:
		if bool(c.get("water", false)) or bool(c.get("hub", false)):
			continue
		land += 1
		if bool(c.get("clean", false)):
			clean += 1
	return float(clean) / float(land) if land > 0 else 1.0


## The district's animals now. contexts: Array of hex contexts; focus_d: hex id -> distance to
## Lumi (nearest first); regs: region tags. Returns Array of {sp, hex, n} (hex -1 for district-wide).
static func plan(contexts: Array, regs: Array, night: bool, district_seed: int, focus_d: Dictionary = {}, clarity: float = 0.0,
		homes: Array[Vector2i] = []) -> Array:
	var order: Array = contexts.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(focus_d.get(int(a["hex"]), 0.0)) < float(focus_d.get(int(b["hex"]), 0.0)))
	var out: Array = []
	var total: int = 0
	var max_total: int = int(cfg().get("max_agents", 90))
	# A fully repaired street can support a pair even before its gardens
	# reach Growing. Reserve their places in both budgets before rolling.
	var pairs := 0
	if not homes.is_empty() and "city" in regs:
		pairs = mini(homes.size(), mini(max_total, int(def("mossback")["cap"])) >> 1)
		max_total -= pairs * 2
	for d: Dictionary in defs():
		var sid: String = str(d["id"])
		var cap: int = int(d.get("cap", 99))
		if sid == "mossback":
			cap -= pairs * 2
		var used: int = 0
		var strays: int = 0  # of these, the ones out on clean ground
		if str(d.get("where", "")) == "district":
			if in_region(d, regs) and time_ok(d, night) and clean_share(contexts) >= float(d.get("min_area", 0.0)):
				var ph: Array = d.get("per_hex", [1, 1])
				var r := RandomNumberGenerator.new()
				r.seed = hash([district_seed, sid])
				var nd: int = mini(r.randi_range(int(ph[0]), int(ph[1])), cap)
				out.append({"sp": sid, "hex": -1, "n": nd})
				total += nd
			continue
		if not in_region(d, regs) or not time_ok(d, night):
			continue  # suits() no hex (it asks this for each one)
		for ctx: Dictionary in order:
			if used >= cap:
				break
			var group: bool = is_group(str(d.get("kind", "")))  # [wildlife]
			var n: int = count_for(d, ctx, regs, night, district_seed, clarity)
			if not group:
				n = mini(n, cap - used)
			if n <= 0:
				continue
			if on_clean_night(d, ctx, regs, night):
				if strays >= int(d["clean_nights"]["cap"]):
					continue
				strays += n
			var young: int = young_for(d, int(ctx["hex"]), district_seed)
			out.append({"sp": sid, "hex": int(ctx["hex"]), "n": n})
			if young > 0:
				out[-1]["young"] = young
			used += 1 if group else n
			total += 1 if group else n + young
	# District cap: drop the farthest entries first (swarms, schools and driftbells count once).
	if total > max_total:
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(focus_d.get(int(a["hex"]), 0.0)) < float(focus_d.get(int(b["hex"]), 0.0)))
		var kept: Array = []
		var acc: int = 0
		for e: Dictionary in out:
			var w: int = 1 if is_group(str(def(str(e["sp"])).get("kind", ""))) else int(e["n"]) + int(e.get("young", 0))
			if acc + w > max_total:
				continue
			acc += w
			kept.append(e)
		out = kept
	# Block identity survives changes in the nearest cell as Lumi walks.
	# Placement picks the actual cell on that block, in the spawn budget.
	for i: int in range(pairs - 1, -1, -1):
		out.push_front({"sp": "mossback", "hex": -2, "n": 2, "family": homes[i]})
	return out


## Count only the connected patch under the animal. A yard can look
## out onto a patch but cannot connect two separate clean islands.
static func area_share(h: int, nbrs: Callable, counted: Callable, clean: Callable) -> float:
	if counted.call(h) and not clean.call(h):
		return 0.0
	var seen := {h: true}
	var front: Array[int] = [h]
	for ring: int in AREA_RINGS:
		var nxt: Array[int] = []
		for c: int in front:
			for j: int in nbrs.call(c):
				if j >= 0 and not seen.has(j):
					seen[j] = true
					nxt.append(j)
		front = nxt
	var available := {}
	var n := 0
	for c: int in seen:
		if counted.call(c):
			n += 1
			if clean.call(c):
				available[c] = true
	if available.size() < MIN_PATCH:
		return 0.0
	var starts: Array[int] = [h]
	if not available.has(h):
		starts.assign(nbrs.call(h))
	var biggest := 0
	for start: int in starts:
		if not available.erase(start):
			continue
		var todo: Array[int] = [start]
		var i := 0
		while i < todo.size():
			for nb: int in nbrs.call(todo[i]):
				if available.erase(nb):
					todo.append(nb)
			i += 1
		biggest = maxi(biggest, todo.size())
	if biggest < MIN_PATCH:
		return 0.0
	var share: float = float(biggest) / float(n)
	if n >= FULL_WINDOW:
		return share
	# By water or a yard the window holds little land: a tiny cleaned patch would count as a whole
	# habitat. The clean land it belongs to has to be as large as an inland window asks for.
	return minf(share, float(_patch_size(starts, nbrs, counted, clean, FULL_WINDOW)) / float(FULL_WINDOW))


## The largest connected clean land from `starts`, counted no further than `most`.
static func _patch_size(starts: Array[int], nbrs: Callable, counted: Callable, clean: Callable, most: int) -> int:
	var biggest := 0
	var seen := {}
	for start: int in starts:
		if start < 0 or seen.has(start) or not counted.call(start) or not clean.call(start):
			continue
		seen[start] = true
		var todo: Array[int] = [start]
		var i := 0
		while i < todo.size() and todo.size() < most:
			for nb: int in nbrs.call(todo[i]):
				if nb >= 0 and not seen.has(nb) and counted.call(nb) and clean.call(nb):
					seen[nb] = true
					todo.append(nb)
			i += 1
		biggest = maxi(biggest, mini(todo.size(), most))
	return biggest


## Hex contexts for a live district. level_of: Callable(hid) -> int (-1 when untracked).
static func contexts(field: HexField, level_of: Callable, cells := PackedInt32Array()) -> Array:
	if field is SphereField:  # [orbB] the globe: a hub region's cells
		var scan := CellScan.new(field as SphereField, level_of, cells)  # [v6qa] none between hubs (the flat walk below read hex_axial, which the globe has not)
		scan.run()
		return scan.out
	var out: Array = []
	var lv := PackedInt32Array()
	lv.resize(field.hex_count())
	for h: int in field.hex_count():
		lv[h] = int(level_of.call(h))
	var flat_nb: Callable = func(c: int) -> Array:
		var r: Array = []
		for nb: Vector2i in Hex.neighbors(field.hex_axial[c]):
			r.append(int(field.axial_to_id.get(nb, -1)))
		return r
	var counted: Callable = func(c: int) -> bool: return not field.is_water(c) and field.hex_hub[c] == 0
	var cleanf: Callable = func(c: int) -> bool: return field.is_clean(c)
	for h: int in field.hex_count():
		var water: bool = field.is_water(h)
		var hub: bool = field.hex_hub[h] != 0
		var near: int = -1
		var edge: bool = false
		var shore: bool = false
		for nb: Vector2i in Hex.neighbors(field.hex_axial[h]):
			var j: int = int(field.axial_to_id.get(nb, -1))
			if j < 0:
				edge = true
				continue
			if field.is_water(j):
				shore = true
				continue
			if field.hex_hub[j] == 0:  # [fauna-area] a base yard next door lends no level
				near = maxi(near, lv[j])
			if lv[j] < 4 and field.hex_hub[j] == 0:
				edge = true
		out.append({"area": 0.0 if water else area_share(h, flat_nb, counted, cleanf), "hex": h, "level": lv[h], "hub": hub, "water": water, "shore": shore and not water,
			"clean": field.is_clean(h) or hub, "removed": field.removed_fraction(h), "locked": field.locked.has(h),
			"edge": edge and lv[h] >= 4, "near_level": near})
	return out


## [orbB] contexts() over a globe region (cell ids, grid neighbours; a cell outside the region is
## the region's edge, like a hex outside the flat field). run() reads it in one go or a slice a
## frame: in one frame it was the largest part of a replan's hitch.
class CellScan:
	extends RefCounted
	var out: Array = []
	var field: SphereField
	var cells: PackedInt32Array
	var inr: Dictionary = {}
	var lv: Dictionary = {}
	var _i: int = 0


	func _init(p_field: SphereField, level_of: Callable, p_cells: PackedInt32Array) -> void:
		field = p_field
		cells = p_cells
		for h: int in cells:
			inr[h] = true
			lv[h] = int(level_of.call(h))


	## Reads on, for at most budget_us (0: to the end). True when every cell is read.
	func run(budget_us: int = 0) -> bool:
		if _i >= cells.size():
			return true
		var t0: int = Time.get_ticks_usec()
		var i0: int = _i
		# [wildlife] The sea (FaunaSea: cached per field; a shore counts clean like the contexts' own "clean").
		var sea := FaunaSea.of(field)
		var wf: Callable = field.is_water
		var nf: Callable = field.grid.neighbors
		var land_clean: Callable = func(c: int) -> bool: return field.is_clean(c) or field.hex_hub[c] != 0
		var counted: Callable = func(c: int) -> bool: return not field.is_water(c) and field.hex_hub[c] == 0  # [fauna-area]
		var cleanf: Callable = func(c: int) -> bool: return field.is_clean(c)
		while _i < cells.size():
			if BuildBudget.slice_over(t0, budget_us, _i - i0):
				return false
			var h: int = cells[_i]
			_i += 1
			var water: bool = field.is_water(h)
			var hub: bool = field.hex_hub[h] != 0
			var near: int = -1
			var edge: bool = false
			var shore: bool = false
			var sea_shore: bool = false
			var lake_shore: bool = false
			for j: int in field.grid.neighbors(h):
				if not water and field.is_water(j):  # [wildlife] (outside the region too: water is water)
					if sea.is_sea(j, wf, nf):
						sea_shore = true
					else:
						lake_shore = true
				if not inr.has(j):
					edge = true
					continue
				if field.is_water(j):
					shore = true
					continue
				if field.hex_hub[j] == 0:  # [fauna-area] a base yard next door lends no level
					near = maxi(near, int(lv[j]))
				if int(lv[j]) < 4 and field.hex_hub[j] == 0:
					edge = true
			var c: Dictionary = {"area": 0.0 if water else FaunaRules.area_share(h, nf, counted, cleanf), "hex": h, "level": int(lv[h]), "hub": hub, "water": water, "shore": (shore or sea_shore) and not water,
				"clean": field.is_clean(h) or hub, "removed": field.removed_fraction(h), "locked": field.locked.has(h),
				"edge": edge and int(lv[h]) >= 4, "near_level": near, "sea_shore": sea_shore, "lake_shore": lake_shore}
			if water and sea.is_sea(h, wf, nf):  # [wildlife]
				c["sea"] = true
				c["sea_far"] = sea.land_rings(h, wf, nf) >= FaunaSea.FAR_RINGS
				c["sea_clean"] = bool(c["clean"]) or sea.shore_clean(h, wf, nf, land_clean)
			out.append(c)
		return true


## A point an animal may stand on: inside the field, no junk piece within r, not a building
## footprint, and (unless junk_ok) not on a hex that still has junk mounds under it.
static func spot_ok(field: HexField, p: Vector3, r: float, junk_ok: bool = false) -> bool:
	var h: int = field.hex_at(p)
	if h < 0:
		return false
	if field.layout and field.layout.surface_at(p.x, p.z) == CityLayout.Surface.BUILDING:
		return false
	if not junk_ok and not field.is_clean(h) and field.hex_hub[h] == 0:
		return false
	if field.ground_height(h, p) > 0.04:
		return false
	var seen: Dictionary = {}
	for o: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		var hh: int = field.hex_at(p + o)
		if hh < 0 or seen.has(hh):
			continue
		seen[hh] = true
		var r2: float = r * r
		for pid: int in field.hex_pieces[hh]:
			if field.piece_alive[pid] == 1:
				var d: Vector3 = field.piece_pos[pid] - p
				if field is SphereField:  # [orbB] along the local ground
					d -= p.normalized() * d.dot(p.normalized())
					if d.length_squared() < r2:
						return false
				elif d.x * d.x + d.z * d.z < r2:
					return false
	return true
