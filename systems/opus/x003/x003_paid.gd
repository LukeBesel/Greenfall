class_name X003Paid
extends RefCounted
## [X003] Prototype (nothing in the game calls it): GameState.orbit["hexes_paid"] ({"<cell>": true}
## x ~117k on a clean planet) as a zstd bitset for the save file. Keys that are not cell ids, and
## any value other than true, are kept as they are in "rest".

static func encode(paid: Dictionary) -> Array:
	var hi: int = -1
	for k: Variant in paid:
		var s: String = str(k)
		if s.is_valid_int():
			hi = maxi(hi, int(s))
	var bits := PackedByteArray()
	bits.resize((hi + 8) / 8 if hi >= 0 else 0)
	var rest: Dictionary = {}
	for k: Variant in paid:
		var s: String = str(k)
		var v: Variant = paid[k]
		if v is bool and v and s.is_valid_int() and int(s) >= 0 and str(int(s)) == s:
			var i: int = int(s)
			bits[i >> 3] |= 1 << (i & 7)
		else:
			rest[k] = v
	var z: String = Marshalls.raw_to_base64(bits.compress(FileAccess.COMPRESSION_ZSTD)) if not bits.is_empty() else ""
	return [1, bits.size(), z, rest]


static func decode(e: Variant) -> Dictionary:
	if e is Dictionary:  # the old format
		return e
	var out: Dictionary = {}
	if not e is Array or (e as Array).size() != 4:
		return out
	var n: int = int(e[1])
	var bits: PackedByteArray = Marshalls.base64_to_raw(str(e[2])).decompress(n, FileAccess.COMPRESSION_ZSTD) if n > 0 else PackedByteArray()
	for b: int in bits.size():
		var v: int = bits[b]
		if v == 0:
			continue
		for j: int in 8:
			if v & (1 << j):
				out[str(b * 8 + j)] = true
	var rest: Dictionary = e[3]
	out.merge(rest)
	return out
