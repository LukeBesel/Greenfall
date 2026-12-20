extends Node
## [X026] Two (or n) full five-world tours on the loaded game: Verdance -> Ochre -> Tidewell -> Rime
## -> Anvil -> Verdance, each leg a real Homeward.travel_to_planet (the scene is replaced; a world
## already made is a CradleMode.switch_world under it). After every settled arrival: RSS, static
## memory, field pieces, the retained-object sample of O053's sampler (static containers by script),
## and a state hash of the world. On the first visit of tour 1 the probe changes each world (scoops
## half the pieces of Lumi's cell, cleans a neighbour cell outright) and hashes it just before
## leaving; every later arrival must hash the same (same junk, same cleaned cells, same robots).
## Args (after --): --x026-n=2 (tours) --x026-out=/abs/file.json --x026-settle=200 --x026-wait=2
##   --x026-hop (one base hop per world visit and back: streams ground under a flight)

const S := preload("res://systems/opus/x026/retain_sampler.gd")
const WORLDS: Array[int] = [1, 2, 3, 4, 0]

var done: bool = false
var out: Dictionary = {}
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")
var legs: Array = []
var _prev_containers: Dictionary = {}
## planet -> {"at_leave": hashes, "cell": int, "clean_cell": int, "cells": PackedInt32Array}
var _marks: Dictionary = {}
var _prim_hash: Dictionary = {}  # KitMesh._prims key -> hash of its arrays when first seen


static func _arr_hash(a: Variant) -> int:
	var hs := PackedInt64Array()
	if a is Array:
		for e: Variant in a:
			if e is PackedVector3Array or e is PackedVector2Array or e is PackedColorArray or e is PackedInt32Array or e is PackedFloat32Array:
				hs.append(hash(e.to_byte_array()))
			else:
				hs.append(hash(var_to_str(e)))
	return hash(hs.to_byte_array())


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x026-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	return str(_args.get("--x026-" + k, d))


func _settle(old_id: int = 0) -> void:
	var settle := int(_arg("settle", "200"))
	var quiet := 0
	var guard := 0
	while quiet < settle and guard < 400000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			quiet += 1
	await get_tree().create_timer(float(_arg("wait", "2"))).timeout
	await get_tree().process_frame
	await get_tree().process_frame


func _find_script(top: Node, file: String) -> Node:
	if top == null:
		return null
	var stack: Array[Node] = [top]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var sc: Script = n.get_script() as Script
		if sc and sc.resource_path.ends_with(file):
			return n
		stack.append_array(n.get_children())
	return null


func _field() -> Object:
	var jv := _find_script(get_tree().current_scene, "sphere_junk_view.gd")
	return jv.get("sfield") if jv else null


func _h(v: Variant) -> String:
	return str(hash(var_to_str(v)))


## Hashes of the world as it stands: save sections (as GameState writes them), the globe's cells
## (junk left, state, level, flags, green), the field's live pieces in `cells`, robots.
func _state_hash(cells_set: PackedInt32Array) -> Dictionary:
	get_tree().call_group("persist", "persist_save")
	var d: Dictionary = GameState.to_dict()
	var h: Dictionary = {}
	for k: String in ["world", "orbit", "planet_state", "districts", "parts", "upgrades", "currencies"]:
		h["save." + k] = _h(d.get(k))
	var fl: Dictionary = d.get("flags", {}).duplicate()
	for k: String in ["arrived_from_rocket", "home_arrived_planet", "home_first_orbit", "patch_cargo"]:
		fl.erase(k)
	h["save.flags*"] = _h(fl)
	var sf: Object = _field()
	if sf:
		var c: Object = sf.get("cells")
		h["cells.junk"] = _h(c.get("junk"))
		h["cells.state"] = _h([c.get("state"), c.get("level"), c.get("flags"), c.get("green")])
		h["hex_clean"] = _h(sf.get("hex_clean"))
		var rows: Array = []
		var counts: Array = []
		var m: Dictionary = _marks.get(Homeward.current_planet(), {})
		for cell: int in cells_set:
			if (sf.get("materialized") as PackedByteArray)[cell] == 0:
				sf.call("materialize", cell)
			var ps: Array = []
			for p: int in sf.call("pieces_in", cell):
				if (sf.get("piece_alive") as PackedByteArray)[p] == 1:
					ps.append([str((sf.get("piece_pos") as PackedVector3Array)[p].snapped(Vector3.ONE * 0.01)), (sf.get("piece_model") as PackedStringArray)[p], (sf.get("piece_pose") as PackedByteArray)[p]])
			counts.append([cell, ps.size()])
			if cell != int(m.get("cell", -1)):
				rows.append([cell, ps])
			else:
				h["field.pos_scooped_cell"] = _h(ps)
		h["field.counts"] = _h(counts)
		h["field.pos_other_cells"] = _h(rows)
		h["field.alive_in_cells"] = counts.reduce(func(a: int, r: Array) -> int: return a + int(r[1]), 0)
	if sf:
		var g: SphereGrid = sf.get("grid")
		h["grid"] = str(hash(g.centers.to_byte_array())) + "/" + str(hash(g.nbr.to_byte_array())) + "/" + str(g.cell_count())
	var fleet: Object = get_tree().current_scene.get("fleet") if get_tree().current_scene else null
	h["robots"] = int(fleet.call("robot_total")) if fleet and fleet.has_method("robot_total") else -1
	h["robots.save"] = _h(d.get("world", {}).get("robots", d.get("orbit", {}).get("robots")))
	return h


## Changes the world the way play does, before it is left the first time: half of the pieces of the
## cell Lumi stands on are scooped (remove_piece), the next land cell is cleaned outright.
func _perturb(planet: int) -> Dictionary:
	var sf: Object = _field()
	var patch: Node3D = get_tree().current_scene.get("patch") if get_tree().current_scene else null
	if sf == null or patch == null:
		return {}
	var at: int = sf.call("hex_at", patch.global_position)
	var near: Array = sf.call("hexes_near", patch.global_position, 2)
	var cells_set := PackedInt32Array(near)
	var alive: Array = []
	for c: int in near:
		if sf.call("is_water", c) or sf.get("hex_hub")[c] == 1 or sf.get("hex_clean")[c] == 1:
			continue
		if sf.get("materialized")[c] == 0:
			sf.call("materialize", c)
		alive.clear()
		for p: int in sf.call("pieces_in", c):
			if sf.get("piece_alive")[p] == 1:
				alive.append(p)
		if alive.size() >= 4:
			at = c
			break
	var took := 0
	for i: int in range(0, alive.size(), 2):
		sf.call("remove_piece", alive[i])
		took += 1
	var cleaned := -1
	for c: int in near:
		if c != at and not sf.call("is_water", c) and sf.get("hex_clean")[c] == 0 and sf.get("hex_hub")[c] == 0:
			if sf.call("force_clean", c):
				cleaned = c
				break
	# write the cells back as play does (OrbitCrews.work_cell / StartJunkTidy: OrbitPlanet.write_cell)
	var globe := _find_script(get_tree().current_scene, "orbit_planet.gd")
	if globe:
		globe.call("write_cell", at)
		if cleaned >= 0:
			globe.call("write_cell", cleaned)
	print("[x026] perturb planet %d: scooped %d pieces of cell %d, cleaned cell %d" % [planet, took, at, cleaned])
	return {"cell": at, "took": took, "clean_cell": cleaned, "cells": cells_set}


func _leg_sample(tour: int, planet: int, dt_ms: int) -> Dictionary:
	var s := S.sample(get_tree(), "p%d" % planet)
	var sf: Object = _field()
	var row: Dictionary = {"tour": tour, "planet": planet, "name": Homeward.planet_name(planet), "load_ms": dt_ms,
		"rss_mb": float(s["rss"]) / 1048576.0, "static_mb": float(s["mem_static"]) / 1048576.0,
		"objects": s["objects"], "nodes": s["nodes"], "resources": s["resources"], "orphans": s["orphans"],
		"listeners": s["listeners_total"]}
	if sf:
		row["field_pieces"] = (sf.get("piece_pos") as PackedVector3Array).size()
		var nm := 0
		for v: int in sf.get("materialized"):
			nm += 1 if v != 0 else 0
		row["cells_materialized"] = nm
	# SphereGrid._mem holds objects (the sampler counts them as entries only): their arrays' bytes
	var gm: Dictionary = {}
	for key: Variant in SphereGrid._mem:
		var g: SphereGrid = SphereGrid._mem[key]
		var b := 0
		for f: String in ["centers", "nbr_count", "nbr", "cell_tri", "tris", "tri_center", "cell_chunk", "chunk_start", "chunk_cells", "chunk_radius", "chunk_center", "_bucket"]:
			var a: Variant = g.get(f)
			if a is PackedVector3Array:
				b += (a as PackedVector3Array).size() * 12
			elif a is PackedInt32Array or a is PackedFloat32Array:
				b += a.size() * 4
			elif a is PackedByteArray:
				b += (a as PackedByteArray).size()
		gm[str(key)] = [g.cell_count(), b]
	row["grid_mem"] = gm
	var gtot := 0
	for k: String in gm:
		gtot += int(gm[k][1])
	row["grid_mem_mb"] = float(gtot) / 1048576.0
	var mism := 0
	var checked := 0
	for key: Variant in KitMesh._prims:
		var hv := _arr_hash(KitMesh._prims[key])
		if _prim_hash.has(key):
			checked += 1
			if _prim_hash[key] != hv:
				mism += 1
		else:
			_prim_hash[key] = hv
	row["kit_prims"] = KitMesh._prims.size()
	row["kit_prims_rechecked"] = checked
	row["kit_prims_mismatch"] = mism
	var cb: Dictionary = s["container_bytes"]
	var ce: Dictionary = s["container_elems"]
	var tot := 0
	for k: String in cb:
		tot += int(cb[k])
	row["static_containers_mb"] = float(tot) / 1048576.0
	var delta: Array = []
	if not _prev_containers.is_empty():
		for k: String in ce:
			var de := int(ce[k]) - int(_prev_containers.get("e", {}).get(k, 0))
			var db := int(cb[k]) - int(_prev_containers.get("b", {}).get(k, 0))
			if de != 0 or absi(db) > 65536:
				delta.append([k, de, db])
		delta.sort_custom(func(x: Array, y: Array) -> bool: return absi(int(x[2])) > absi(int(y[2])))
	row["container_delta"] = delta.slice(0, 25)
	row["containers_elems"] = ce
	row["containers_bytes"] = cb
	_prev_containers = {"e": ce, "b": cb}
	print("[x026] leg t%d %-9s load %6d ms rss %7.1f MB static %7.1f MB objs %d nodes %d res %d orph %d listeners %d pieces %s cells %s containers %.1f MB grids %d %.1f MB" % [
		tour, row["name"], dt_ms, row["rss_mb"], row["static_mb"], row["objects"], row["nodes"], row["resources"], row["orphans"], row["listeners"],
		str(row.get("field_pieces", "-")), str(row.get("cells_materialized", "-")), row["static_containers_mb"], gm.size(), row["grid_mem_mb"]])
	print("[x026]   kit prims %d, rebuilt-or-kept checked %d, differing %d; grid %s" % [row["kit_prims"], checked, mism, str(sf.get("grid").cell_count()) if sf else "-"])
	print("[x026]   container delta %s" % str(row["container_delta"].slice(0, 12)))
	return row


func _hop_once() -> void:
	var st := OrbitSites.of(get_tree().current_scene)
	if st == null or st.sm == null:
		return
	var planet: String = st.sm.planet_id
	var home := -1
	var far := -1
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			home = int(e["site"])
		elif int(e.get("order", -1)) == 2:
			far = int(e["site"])
	if far < 0 or home < 0:
		return
	if await st.hop_to(far):
		await _settle()
		if await st.hop_to(home):
			await _settle()


func _run() -> void:
	var n := int(_arg("n", "2"))
	await _settle()
	if Homeward.world_of(1) < 0:
		# as O053/F130: Ochre's record first, so the first planet flight is allowed on a fresh game
		Homeward.make_planet_world(1)
		CradleMode.save_profile()
	var row0 := _leg_sample(0, Homeward.current_planet(), 0)
	legs.append(row0)
	for tour: int in range(1, n + 1):
		for k: int in WORLDS:
			var here := Homeward.current_planet()
			if not _marks.has(here):
				var m := _perturb(here)
				if not m.is_empty():
					_marks[here] = m
					m["at_leave"] = _state_hash(m["cells"])
			else:
				_marks[here]["at_leave"] = _state_hash(_marks[here]["cells"])
			var old_id: int = get_tree().current_scene.get_instance_id()
			var t0 := Time.get_ticks_msec()
			if not Homeward.travel_to_planet(k, get_tree()):
				print("[x026] travel_to_planet(%d) refused" % k)
				out["error"] = "travel refused to %d" % k
				_end()
				return
			await _settle(old_id)
			var dt := Time.get_ticks_msec() - t0
			var row := _leg_sample(tour, Homeward.current_planet(), dt)
			if _marks.has(k):
				var m: Dictionary = _marks[k]
				var now := _state_hash(m["cells"])
				var diff: Array = []
				for key: String in m["at_leave"]:
					if str(m["at_leave"][key]) != str(now.get(key)):
						diff.append([key, m["at_leave"][key], now.get(key)])
				row["return_same"] = diff.is_empty()
				row["return_diff"] = diff
				row["state_hash"] = now
				print("[x026]   return to %s: %s %s" % [Homeward.planet_name(k), "SAME" if diff.is_empty() else "DIFFERENT", str(diff)])
			if _args.has("--x026-hop"):
				await _hop_once()
				var hr := _leg_sample(tour, Homeward.current_planet(), -1)
				hr["after_hop"] = true
				legs.append(row)
				row = hr
			legs.append(row)
	_end()


func _end() -> void:
	var slim: Array = []
	for r: Dictionary in legs:
		var c := r.duplicate()
		slim.append(c)
	out["legs"] = slim
	out["marks"] = {}
	for k: int in _marks:
		out["marks"][str(k)] = {"cell": _marks[k]["cell"], "took": _marks[k]["took"], "clean_cell": _marks[k]["clean_cell"]}
	var path := _arg("out", "")
	if path != "":
		var fa := FileAccess.open(path, FileAccess.WRITE)
		if fa:
			fa.store_string(JSON.stringify(out, "\t"))
	print("[x026] done")
	SaveManager.finish_write()
	done = true
