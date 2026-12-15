extends RefCounted
## [F082 / F087 / F090] The ledger of buried robot parts of a SphereField by their stable key
## (cell * 4 + slot, what the save stores), not by array index. A part's index is the order its
## cell happened to be made in this session: it differs after a Continue or a return trip.
## Read-only helpers plus one claim that pays exactly once. Not wired into the game.


static func key_of(field: SphereField, index: int) -> int:
	return field._part_key[index]


## This session's index of a saved key, or -1 while its cell is not made yet.
static func index_of(field: SphereField, key: int) -> int:
	for i: int in field.parts_in(key >> 2):
		if field._part_key[i] == key:
			return i
	return -1


static func is_claimed(field: SphereField, key: int) -> bool:
	if field._found_keys.has(key):
		return true
	var i := index_of(field, key)
	return i >= 0 and field.part_found[i] == 1


## Every part of the made cells among `cells`: key -> {value, claimed, pos, index}.
static func ledger(field: SphereField, cells: PackedInt32Array) -> Dictionary:
	var out := {}
	for c: int in cells:
		for i: int in field.parts_in(c):
			var key: int = field._part_key[i]
			if out.has(key):
				out[key]["copies"] = int(out[key]["copies"]) + 1
				continue
			out[key] = {"value": RobotParts.value(field.part_rarity[i]), "claimed": field.part_found[i] == 1,
				"pos": field.part_pos[i], "index": i, "copies": 1, "type": field.part_type[i], "rarity": field.part_rarity[i]}
	return out


static func total(book: Dictionary, claimed: Variant = null) -> float:
	var t := 0.0
	for key: int in book:
		if claimed == null or bool(book[key]["claimed"]) == bool(claimed):
			t += float(book[key]["value"])
	return t


## What differs between two ledgers of the same cells ("" when they agree on every key's
## worth and claim; positions and indexes may differ).
static func differences(a: Dictionary, b: Dictionary) -> String:
	for key: int in a:
		if not b.has(key):
			return "part %d is missing after the reload" % key
		if float(a[key]["value"]) != float(b[key]["value"]) or int(a[key]["type"]) != int(b[key]["type"]):
			return "part %d changed (%.0f to %.0f Parts)" % [key, a[key]["value"], b[key]["value"]]
		if bool(a[key]["claimed"]) != bool(b[key]["claimed"]):
			return "part %d was %s and is now %s" % [key, "claimed" if a[key]["claimed"] else "unclaimed", "claimed" if b[key]["claimed"] else "unclaimed"]
	for key: int in b:
		if not a.has(key):
			return "part %d appeared after the reload" % key
		if int(b[key]["copies"]) != 1:
			return "part %d exists %d times" % [key, int(b[key]["copies"])]
	return ""


## Pays a part once, whoever asks (Lumi's dig, or a crew that is one day allowed to salvage):
## the Parts paid, 0 when it was claimed already or its cell is not made.
static func claim(field: SphereField, key: int, announce: bool = false) -> float:
	var i := index_of(field, key)
	if i < 0 or is_claimed(field, key):
		return 0.0
	field.part_found[i] = 1
	return RobotParts.salvage(field.part_type[i], field.part_rarity[i], announce)
