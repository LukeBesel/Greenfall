class_name GardenSaveJob
extends RefCounted
## [x004] The autosave's garden, built on the save thread (same JSON as today, no format change).
##
## take() runs on the main thread in the frame the autosave is gathered, in the same call as
## GameState.to_dict() reads the stats and the wallet. It keeps copy-on-write copies of the four
## slot arrays (O(1) each: Godot shares the buffer and copies it only when the garden next writes
## to it) and of the cell -> slot-range table (hex_slots.keys()/values(), both done in C++; the
## Garden never edits a range after it makes it, it only adds new cells). Blooms, growth and new
## cells on later frames therefore never reach the job, so the garden, plants_bloomed and the
## payments in the file all belong to the one frame.
##
## build() runs on the worker thread. It touches no Node, no Resource and no Garden state: only
## the copies above, Marshalls and plain containers. It returns exactly what
## Garden.persist_sparse() returned in the frame of take() (same keys, same key order, same
## strings), so the file is byte-identical to the one base writes for that frame.

## The key of the placeholder the hub dict holds until the write lands. A file holding it is never
## written (SaveManager.write_dict refuses it), so a missed splice cannot corrupt a save.
const MARK := "__garden_on_save_thread"

var token: int = 0
## What GameState's hub dict holds from take() until land(): {MARK: token}.
var shell: Dictionary = {}
## The hub dict the garden belongs to (GameState.world on the globe, at take()).
var home: Dictionary = {}
## The garden dict, set by build(); read on the main thread only after the task has completed.
var result: Variant = null

var _keys: Array = []
var _ranges: Array = []
var _sp := PackedInt32Array()
var _st := PackedByteArray()
var _wa := PackedFloat32Array()
var _pr := PackedFloat32Array()
var _saved_keys: Array = []
var _saved_vals: Array = []
var _sowing: Variant = null
var _beds: Array = []
## The previous save's garden dict (100k+ entries late in the game): dropped on the worker in
## build(), so freeing it never lands on the main thread.
var _old: Variant = null


## Main thread, in the save's frame. Cost: a few C++ copies (see the class comment).
static func take(g: Garden, hub: Dictionary) -> GardenSaveJob:
	var j := GardenSaveJob.new()
	j.token = j.get_instance_id()
	j.home = hub
	j._keys = g.hex_slots.keys()
	j._ranges = g.hex_slots.values()  # shared PackedInt32Arrays: the Garden only ever adds new ones
	j._sp = g.slot_species.duplicate()  # copy-on-write: later writes by the Garden copy, not us
	j._st = g.slot_stage.duplicate()
	j._wa = g.slot_water.duplicate()
	j._pr = g.slot_progress.duplicate()
	j._saved_keys = g._saved_cells.keys()
	j._saved_vals = g._saved_cells.values().duplicate(true)  # cells not made yet: empty once loaded
	if g._sow_at < g._sow_cells.size():  # as persist_sparse, made here (small) so it is this frame's
		j._sowing = {"cells": g._sow_cells.slice(g._sow_at), "dt": g._sow_dt, "elapsed": g._auto_t}
	j._beds = g.persist_beds().duplicate(true)  # may be the live _saved_beds: never share it
	j._old = hub.get("garden")
	j.shell = {MARK: j.token}
	return j


## Worker thread. Garden.persist_sparse() of the frame of take(), without its per-cell cache
## (the cache only skipped base64 calls; it lives on the Garden, which the worker must not touch).
func build() -> Dictionary:
	_old = null
	var out: Dictionary = {}
	for i: int in _keys.size():
		var ids: PackedInt32Array = _ranges[i]
		if ids.is_empty():
			continue
		var start := ids[0]
		var stop := start + ids.size()
		var sp := _sp.slice(start, stop)
		if sp.count(-1) == sp.size():
			continue
		var raw := PackedByteArray()
		raw.resize(sp.size())
		for k: int in sp.size():
			raw[k] = sp[k] + 1
		out[str(_keys[i])] = [Marshalls.raw_to_base64(raw), Marshalls.raw_to_base64(_st.slice(start, stop)),
			Marshalls.raw_to_base64(_wa.slice(start, stop).to_byte_array()),
			Marshalls.raw_to_base64(_pr.slice(start, stop).to_byte_array())]
	for i: int in _saved_keys.size():  # planted cells this run never came near: keep them
		var e: Array = _saved_vals[i]
		var row: Array = [Marshalls.raw_to_base64(e[0]), Marshalls.raw_to_base64(e[1]), Marshalls.raw_to_base64((e[2] as PackedFloat32Array).to_byte_array())]
		if e.size() > 3:
			row.append(Marshalls.raw_to_base64((e[3] as PackedFloat32Array).to_byte_array()))
		out[str(_saved_keys[i])] = row
	var r: Dictionary = {"cells": out}
	if _sowing != null:
		r["sowing"] = _sowing
	if not _beds.is_empty():
		r["beds"] = _beds
	result = r
	return r


## Worker thread: build every job and put its garden where to_dict() copied its shell. Assigning
## an existing key keeps its place, so the key order (the file's bytes) is the same as base.
static func finish(d: Dictionary, jobs: Array) -> void:
	var by_token: Dictionary = {}
	for j: GardenSaveJob in jobs:
		j.build()
		by_token[j.token] = j
	var hubs: Array = []
	if d.get("world") is Dictionary:
		hubs.append(d["world"])
	if d.get("districts") is Dictionary:
		hubs.append_array((d["districts"] as Dictionary).values())
	var o: Variant = d.get("orbit")
	if o is Dictionary and (o as Dictionary).get("hub_worlds") is Dictionary:
		hubs.append_array((o["hub_worlds"] as Dictionary).values())
	for h: Variant in hubs:
		if not h is Dictionary:
			continue
		var gd: Variant = (h as Dictionary).get("garden")
		if gd is Dictionary and (gd as Dictionary).has(MARK):
			var j: GardenSaveJob = by_token.get(int(gd[MARK]))
			if j != null:
				h["garden"] = j.result


## [X015] write_dict's guard (SaveManager now writes with json_bytes, not one JSON text, so the
## guard looks where finish() splices instead of searching the text): true while any hub dict
## of d still holds a shell.
static func holds_shell(d: Dictionary) -> bool:
	var hubs: Array = []
	if d.get("world") is Dictionary:
		hubs.append(d["world"])
	if d.get("districts") is Dictionary:
		hubs.append_array((d["districts"] as Dictionary).values())
	var o: Variant = d.get("orbit")
	if o is Dictionary and (o as Dictionary).get("hub_worlds") is Dictionary:
		hubs.append_array((o["hub_worlds"] as Dictionary).values())
	for h: Variant in hubs:
		if h is Dictionary:
			var gd: Variant = (h as Dictionary).get("garden")
			if gd is Dictionary and (gd as Dictionary).has(MARK):
				return true
	return false


## Main thread, after the task has completed (SaveManager.finish_write): the hub dict gets this
## frame's real garden back, as base would have left it after persist_save. Builds it here if the
## worker never ran (it always does; this is only a guard).
func land() -> void:
	if result == null:
		build()
	if is_same(home.get("garden"), shell):
		home["garden"] = result