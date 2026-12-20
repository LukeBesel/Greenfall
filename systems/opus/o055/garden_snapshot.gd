class_name O055GardenSnapshot
extends RefCounted
## [O055] Incremental (dirty-block) replacement for Garden.persist_sparse(). Produces the same
## dictionary (same keys, same strings) as the full pass, but re-encodes only the cells whose
## slots changed since the previous snapshot. Change detection needs no hooks in the Garden:
## the four slot arrays are compared against the copies kept from the last snapshot block by
## block in C++ (PackedArray ==), and only cells inside a changed block are looked at in GDScript.
##
## The returned dictionary and every per-cell array in it are READ-ONLY. A new outer dictionary
## is made each call (a shallow C++ copy of the last one plus the changed cells), so a dictionary
## handed to a save thread is never changed afterwards and can be shared, not deep-copied.
##
## Headless prototype: nothing in the game calls this (docs/opus/O055.md has the proposed diff).

const BLOCK := 1024  # slots per compared block

var _sp := PackedInt32Array()  # slot arrays as of the last snapshot
var _st := PackedByteArray()
var _wa := PackedByteArray()  # water / progress as raw bytes: exact (-0.0, NaN) like the base64
var _pr := PackedByteArray()
var _cells: Dictionary = {}  # str(cell) -> read-only [species, stage, water, progress] strings
var _range: Dictionary = {}  # cell -> Vector2i(start, stop) of its contiguous slot range
var _known: int = 0  # how many hex_slots keys are in _range (hex_slots only ever gains keys)
var _last_key: int = -1
var stats: Dictionary = {}  # last call: blocks, dirty_blocks, cells_encoded, full


func reset() -> void:
	_sp = PackedInt32Array()
	_st = PackedByteArray()
	_wa = PackedByteArray()
	_pr = PackedByteArray()
	_cells = {}
	_range = {}
	_known = 0
	_last_key = -1


func persist(g: Garden) -> Dictionary:
	if not g.sparse:
		return g.persist()
	stats = {"blocks": 0, "dirty_blocks": 0, "cells_encoded": 0, "full": false}
	var keys: Array = g.hex_slots.keys()
	if keys.size() < _known or (_known > 0 and int(keys[_known - 1]) != _last_key):
		reset()  # a cell left hex_slots (never happens in play): start over
		stats["full"] = true
	var wa: PackedByteArray = g.slot_water.to_byte_array()
	var pr: PackedByteArray = g.slot_progress.to_byte_array()
	var n: int = g.slot_species.size()
	var dirty: Dictionary = {}  # cell -> true
	# New cells (hex_slots gained keys): always look at them.
	for i: int in range(_known, keys.size()):
		var h: int = keys[i]
		var ids: PackedInt32Array = g.hex_slots[h]
		_range[h] = Vector2i(ids[0], ids[0] + ids.size()) if not ids.is_empty() else Vector2i(-1, -1)
		dirty[h] = true
	_known = keys.size()
	_last_key = int(keys[-1]) if not keys.is_empty() else -1
	# Changed blocks of the slot arrays.
	var old_n: int = _sp.size()
	var b: int = 0
	while b < n:
		var e: int = mini(b + BLOCK, n)
		stats["blocks"] += 1
		var same: bool = e <= old_n \
			and g.slot_species.slice(b, e) == _sp.slice(b, e) \
			and g.slot_stage.slice(b, e) == _st.slice(b, e) \
			and wa.slice(b * 4, e * 4) == _wa.slice(b * 4, e * 4) \
			and pr.slice(b * 4, e * 4) == _pr.slice(b * 4, e * 4)
		if not same:
			stats["dirty_blocks"] += 1
			_mark_block(g, b, e, old_n, wa, pr, dirty)
		b = e
	_sp = g.slot_species.duplicate()
	_st = g.slot_stage.duplicate()
	_wa = wa
	_pr = pr
	# Re-encode the dirty cells exactly as Garden.persist_sparse does.
	for h: int in dirty:
		var r: Vector2i = _range.get(h, Vector2i(-1, -1))
		var key: String = str(h)
		if r.x < 0:
			_cells.erase(key)
			continue
		var sp := g.slot_species.slice(r.x, r.y)
		if sp.count(-1) == sp.size():
			_cells.erase(key)
			continue
		var raw := PackedByteArray()
		raw.resize(sp.size())
		for i: int in sp.size():
			raw[i] = sp[i] + 1
		var enc := [Marshalls.raw_to_base64(raw), Marshalls.raw_to_base64(g.slot_stage.slice(r.x, r.y)),
			Marshalls.raw_to_base64(wa.slice(r.x * 4, r.y * 4)), Marshalls.raw_to_base64(pr.slice(r.x * 4, r.y * 4))]
		enc.make_read_only()
		_cells[key] = enc
		stats["cells_encoded"] += 1
	var out: Dictionary = _cells.duplicate(false)
	for h: int in g._saved_cells:  # planted cells this run never came near: as persist_sparse
		var e2: Array = g._saved_cells[h]
		var a := [Marshalls.raw_to_base64(e2[0]), Marshalls.raw_to_base64(e2[1]), Marshalls.raw_to_base64((e2[2] as PackedFloat32Array).to_byte_array())]
		if e2.size() > 3:
			a.append(Marshalls.raw_to_base64((e2[3] as PackedFloat32Array).to_byte_array()))
		a.make_read_only()
		out[str(h)] = a
	out.make_read_only()
	var res: Dictionary = {"cells": out}
	if g._sow_at < g._sow_cells.size():
		res["sowing"] = {"cells": g._sow_cells.slice(g._sow_at), "dt": g._sow_dt, "elapsed": g._auto_t}
	var beds: Array = g.persist_beds()
	if not beds.is_empty():
		res["beds"] = beds.duplicate(true)
	res.make_read_only()
	return res


## Which cells own a slot of a changed block: narrowed to 64-slot sub-blocks first.
func _mark_block(g: Garden, b: int, e: int, old_n: int, wa: PackedByteArray, pr: PackedByteArray, dirty: Dictionary) -> void:
	var s: int = b
	while s < e:
		var t: int = mini(s + 64, e)
		var same: bool = t <= old_n \
			and g.slot_species.slice(s, t) == _sp.slice(s, t) \
			and g.slot_stage.slice(s, t) == _st.slice(s, t) \
			and wa.slice(s * 4, t * 4) == _wa.slice(s * 4, t * 4) \
			and pr.slice(s * 4, t * 4) == _pr.slice(s * 4, t * 4)
		if not same:
			var last: int = -1
			for i: int in range(s, t):
				var h: int = g.slot_hex[i]
				if h != last:
					last = h
					if g.hex_slots.has(h):  # bed slots and the like belong to no cell
						dirty[h] = true
		s = t
