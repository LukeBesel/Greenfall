class_name OrbitSave
extends RefCounted
## [orbB] The walkable globe's save (GameState.orbit), next to the flat district state, which an
## orbit run never rewrites until phase F. Layout (schema 2):
##   schema      int (this file's SCHEMA)
##   planet_id   "verdance" | "ochre" | ... (GlobeSpec), freq: grid subdivision frequency
##   seed        survey / terrain seed
##   cells_n     cell count (10·freq²+2)
##   planet      PlanetData.to_dict() (survey junk/state, packed)
##   cells       SphereCells.to_dict() (junk, state, level, flags, packed bytes)
##   field       SphereField.to_dict() (found parts, unlocked cells)
##   sites       [{cell, index}] the hub pads, in order (index 0 = start site)
##   hubs        {site index (str): {"level": int}} per-hub state (hub level for now)
##   hub_worlds  {site index (str): dict} GameState.world of each hub site (systems' per-hub state:
##               hub_level, hub_scrubbers, camp, trash_bin, ...), the flat game's district dict
##   hexes_paid  {cell (str): true} first-clean bonuses paid
##   hex_levels  HexLevels.persist() (sparse on the globe)
##   day_t       seconds of planet rotation
##   lumi        {at: [dx, dy, dz, h], fwd: [x, y, z], cargo: Patch cargo dict}
##   cubes       [JunkCube dict + at: [dx, dy, dz, h], basis: 9 floats]
##   migrated    "flat_v<N>" when it came from a flat save (OrbitMigrate)
## Every position is a unit direction plus height above the ground there (OrbitPlanet.to_dirh),
## never a flat x/z: it survives terrain and site changes and any planet size.

const SCHEMA: int = 2


## A field owns its last immutable save text and a copy of the packed bytes.
## Compare the actual bytes because streaming, restoration and crew catch-up
## can write directly into a packed array without sending dirty events.
class PackedField:
	# A whole number of 3-byte groups can be replaced without any '='
	# padding between runs. Only the final block can contain a remainder.
	const BYTES := 3 * 1024
	const CHARS := 4 * 1024
	var _raw := PackedByteArray()
	var _text := ""

	func encode(data: PackedByteArray) -> String:
		if data == _raw:
			return _text
		if data.is_empty():
			_text = ""  # raw_to_base64 reports an engine error on an empty buffer.
		elif data.size() != _raw.size() or data.size() <= BYTES:
			_text = Marshalls.raw_to_base64(data)
		else:
			_text = _update(data)
		_raw = data.duplicate()
		return _text

	func _update(data: PackedByteArray) -> String:
		var pieces := PackedStringArray()
		var start := 0
		for i: int in ceili(float(data.size()) / BYTES):
			var part := data.slice(i * BYTES, (i + 1) * BYTES)
			if part == _raw.slice(i * BYTES, (i + 1) * BYTES):
				continue
			if start < i:
				pieces.append(_text.substr(start * CHARS, (i - start) * CHARS))
			pieces.append(Marshalls.raw_to_base64(part))
			start = i + 1
		if start * CHARS < _text.length():
			pieces.append(_text.substr(start * CHARS))
		return "".join(pieces)


## Upgrades an older orbit dict in place, one step at a time. Returns it.
static func migrate(od: Dictionary) -> Dictionary:
	var v: int = int(od.get("schema", 0))
	if od.is_empty():
		return od
	if v < 2:
		# schema 1 (B1 skeleton): Verdance only, no site list, no hub states. Sites are re-derived
		# from the survey (same seed and size give the same pads).
		if not od.has("planet_id"):
			od["planet_id"] = "verdance"
		if not od.has("freq"):
			od["freq"] = GlobeSpec.VERDANCE_FREQ
		if not od.has("hubs"):
			od["hubs"] = {}
		if not od.has("hub_worlds"):
			od["hub_worlds"] = {}
		v = 2
	od["schema"] = v
	return od


static func sites_to_array(sites: Array[Dictionary]) -> Array:
	var out: Array = []
	for s: Dictionary in sites:
		out.append({"cell": int(s["cell"]), "index": int(s.get("index", out.size()))})
	return out


## The saved pad cells in order, or [] (re-derive).
static func site_cells(od: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e: Variant in od.get("sites", []):
		if e is Dictionary:
			out.append(int((e as Dictionary).get("cell", -1)))
	return out


static func hub_level(od: Dictionary, site_index: int) -> int:
	var h: Variant = (od.get("hubs", {}) as Dictionary).get(str(site_index))
	return int((h as Dictionary).get("level", 1)) if h is Dictionary else 1
