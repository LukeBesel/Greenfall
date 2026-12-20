extends Node
## [O206] Real flights on the loaded game, a sample of everything retained after each settled
## landing. Base hops go through OrbitSites.hop_to (the rocket's own entry point: launch
## checkpoint, HubHop.hop_with, landing save); planet trips through Homeward.travel_to_planet and
## CradleMode.switch_world (the scene is replaced). Args (after --):
##   --o206-mode=hops|pingpong|planets|idle|mixed   --o206-n=12 (cycles)
##   --o206-far=SITE  --o206-far2=SITE   (default: plan order 3 / order 2)
##   --o206-settle=300 (quiet frames after the loader/budget clear)  --o206-wait=3 (s more)
##   --o206-idle-s=40 (idle mode: seconds between samples)  --o206-out=/abs/file.json
##   --o206-orphans (print Node.print_orphan_nodes at the end)

const S := preload("res://systems/opus/o206/retain_sampler.gd")

var done: bool = false
var out: Dictionary = {}
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")
var samples: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o206-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	return str(_args.get("--o206-" + k, d))


func _sites() -> OrbitSites:
	return OrbitSites.of(get_tree().current_scene)


## Quiet = the scene is not the old one, no BuildBudget, no loader, and `settle` frames in a row.
func _settle(old_id: int = 0) -> void:
	var settle := int(_arg("settle", "300"))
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
	await get_tree().create_timer(float(_arg("wait", "3"))).timeout
	# two more frames so every queue_free of the last frame has run
	await get_tree().process_frame
	await get_tree().process_frame


## [O206] Like _settle, but returns the msec tick at which the new scene first became quiet
## (scene swapped, no BuildBudget, no loader), before the settle frames and the wait.
func _settle_t(old_id: int) -> int:
	var settle := int(_arg("settle", "300"))
	var quiet := 0
	var guard := 0
	var t_quiet := 0
	while quiet < settle and guard < 400000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			if quiet == 0:
				t_quiet = Time.get_ticks_msec()
			quiet += 1
	await get_tree().create_timer(float(_arg("wait", "3"))).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	return t_quiet


## [O206] Bytes held by SphereGrid's per-run cache (one grid per planet level / frequency), from
## the sizes of its packed arrays (the shallow copies share them).
static func grid_census() -> Dictionary:
	var out: Dictionary = {}
	var mem: Dictionary = (SphereGrid as Script).get("_mem")
	for k: Variant in mem:
		var e: Variant = mem[k]
		var g: SphereGrid = (e as WeakRef).get_ref() if e is WeakRef else e  # [O206] the diff keeps WeakRefs
		if g == null:
			out[str(k)] = [0, 0, false]
			continue
		var b: int = g.centers.size() * 12 + g.nbr_count.size() + g.nbr.size() * 4 + g.cell_tri.size() * 4 + g.tris.size() * 4 \
			+ g.tri_center.size() * 12 + g.cell_chunk.size() * 4 + g.chunk_start.size() * 4 + g.chunk_cells.size() * 4 \
			+ g.chunk_radius.size() * 4 + g.chunk_center.size() * 12 + g._bucket.size() * 4
		var co: SphereGrid = g.get("_coarse")
		out[str(k)] = [g.cell_count(), b, co != null]
	return out


func _take(label: String, cycle: int) -> Dictionary:
	_trace_new_cells()
	var s := S.sample(get_tree(), label)
	s["grid_mem"] = grid_census()
	var gt := 0
	for k: String in s["grid_mem"]:
		gt += int(s["grid_mem"][k][1])
	s["grid_mem_total"] = gt
	print("[o206]        SphereGrid._mem %s total %.1f MB" % [str(s["grid_mem"]), float(gt) / 1048576.0])
	s["cycle"] = cycle
	var st := _sites()
	if st and st.sm:
		s["site"] = st.sm.nearest
		s["planet"] = st.sm.planet_id
		var loaded := 0
		for i: int in st.sm.sites.size():
			if st.sm.prefab(i) != null:
				loaded += 1
		s["prefabs_loaded"] = loaded
	var jv := _find_script(get_tree().current_scene, "sphere_junk_view.gd")
	if jv:
		s["junk_mounds"] = jv.call("mound_count")
		s["junk_landmarks"] = jv.call("landmark_count")
		s["junk_mound_cells"] = (jv.get("_cell_mounds") as Dictionary).size()
		s["junk_shown_cells"] = (jv.get("_shown_cells") as Dictionary).size()
		var sf: Object = jv.get("sfield")
		if sf:
			var with_piles := 0
			for c: int in (sf.get("hex_piles") as Array).size():
				if not (sf.get("hex_piles")[c] as Array).is_empty():
					with_piles += 1
			s["cells_with_piles"] = with_piles
			s["field_pieces"] = (sf.get("piece_pos") as Variant).size() if sf.get("piece_pos") != null else -1
			var mat: Variant = sf.get("materialized")
			var nm := 0
			if mat is PackedByteArray:
				for v: int in mat:
					nm += 1 if v != 0 else 0
			s["cells_materialized"] = nm
	samples.append(s)
	print("[o206]        junk mounds %s landmarks %s mound cells %s shown cells %s (materialized cells %s, with piles %s, field pieces %s)" % [s.get("junk_mounds"), s.get("junk_landmarks"), s.get("junk_mound_cells"), s.get("junk_shown_cells"), s.get("cells_materialized"), s.get("cells_with_piles"), s.get("field_pieces")])
	for mc: String in s["mesh_caches"]:
		var e: Dictionary = s["mesh_caches"][mc]
		print("[o206]        cache %s: %d entries, %d meshes, %d held only by the cache (%.2f MB of arrays)" % [mc, e["entries"], e["meshes"], e["held_only_by_cache"], float(e["their_array_bytes"]) / 1048576.0])
	print("[o206] %-6s c%02d objs %d nodes %d res %d orph %d tree %d static %.1f MB rss %.1f MB tweens %d listeners %d prefabs %s" % [
		label, cycle, s["objects"], s["nodes"], s["resources"], s["orphans"], s["tree_total"],
		float(s["mem_static"]) / 1048576.0, float(s["rss"]) / 1048576.0, s["tweens"], s["listeners_total"], str(s.get("prefabs_loaded", "-"))])
	return s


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


## The heaps and wrecks of the cells now shown, in a form that compares equal when rebuilt.
func _extras_sig(jv: Node) -> Dictionary:
	var shown: Dictionary = jv.get("_shown_cells")
	var mounds: Dictionary = jv.get("_cell_mounds")
	var props: Dictionary = jv.get("_cell_props")
	var heaps: Array = []
	var wrecks: Array = []
	var cells: Array = shown.keys()
	cells.sort()
	for c: int in cells:
		for e: Array in mounds.get(c, []):
			var mi: MeshInstance3D = e[0]
			var body: StaticBody3D = e[1]
			var cs: CollisionShape3D = body.get_child(0) if body and body.get_child_count() > 0 else null
			var pts: int = (cs.shape as ConvexPolygonShape3D).points.size() if cs and cs.shape is ConvexPolygonShape3D else -1
			heaps.append([c, str(e[2]), mi.visible, str(mi.scale.snapped(Vector3.ONE * 0.001)), str(mi.global_position.snapped(Vector3.ONE * 0.01)), cs.disabled if cs else null, pts])
		if props.has(c) and is_instance_valid(props[c]):
			var n: Node3D = props[c]
			var look := ""
			for ch: Node in n.get_children():
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh:
					look = str((ch as MeshInstance3D).mesh.get_aabb())
			wrecks.append([c, look, str(n.global_position.snapped(Vector3.ONE * 0.01)), n.get_child_count()])
	return {"heaps": heaps, "wrecks": wrecks}


func _site_of_order(planet: String, order: int) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if int(e.get("order", -1)) == order:
			return int(e["site"])
	return -1


func _home_site(planet: String) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			return int(e["site"])
	return 0


var _pending_trace: Dictionary = {}
var _visited: Dictionary = {}


func _hop(to: int) -> bool:
	var st := _sites()
	if st == null:
		return false
	var jv := _find_script(get_tree().current_scene, "sphere_junk_view.gd")
	var before: Dictionary = (jv.get("_cell_mounds") as Dictionary).duplicate() if jv else {}
	var from_i: int = st.sm.nearest if st.sm.nearest >= 0 else 0
	var a: Vector3 = st.sm.pad_xf(from_i).origin
	var b: Vector3 = st.sm.pad_xf(to).origin
	var t0 := Time.get_ticks_msec()
	var ok: bool = await st.hop_to(to)
	print("[o206] hop %d -> %d %s in %d ms" % [from_i, to, "ok" if ok else "REFUSED", Time.get_ticks_msec() - t0])
	if jv:
		_pending_trace = {"jv": jv, "before": before, "a": a, "b": b, "from": from_i, "to": to}
	return ok


## After the landing settled: the cells that gained kept heaps/wrecks during this flight, by
## distance (m) from the take-off pad, the landing pad and the great circle between them.
func _trace_new_cells() -> void:
	if _pending_trace.is_empty():
		return
	var jv: Node = _pending_trace["jv"]
	if not is_instance_valid(jv):
		_pending_trace = {}
		return
	var sf: Object = jv.get("sfield")
	var before: Dictionary = _pending_trace["before"]
	var a: Vector3 = _pending_trace["a"]
	var b: Vector3 = _pending_trace["b"]
	var R := a.length()
	var axis := a.normalized().cross(b.normalized()).normalized()
	var rows: Array = []
	var near_a := 0
	var near_b := 0
	var on_path := 0
	var off := 0
	for c: int in (jv.get("_cell_mounds") as Dictionary):
		if before.has(c):
			continue
		var p: Vector3 = sf.call("hex_center", c)
		var da := a.normalized().angle_to(p.normalized()) * R
		var db := b.normalized().angle_to(p.normalized()) * R
		var dp := absf(asin(clampf(p.normalized().dot(axis), -1.0, 1.0))) * R
		rows.append([c, int(da), int(db), int(dp)])
		if da < 150.0:
			near_a += 1
		elif db < 150.0:
			near_b += 1
		elif dp < 150.0:
			on_path += 1
		else:
			off += 1
	var piles_total := 0
	var hp: Array = sf.get("hex_piles")
	for c: int in rows.map(func(r: Array) -> int: return r[0]):
		piles_total += (hp[c] as Array).size()
	print("[o206] flight %d->%d kept %d new cells (%d heaps): near take-off %d, near landing %d, under the route %d, elsewhere %d; pads %.0f m apart" % [
		_pending_trace["from"], _pending_trace["to"], rows.size(), piles_total, near_a, near_b, on_path, off, a.normalized().angle_to(b.normalized()) * R])
	if _args.has("--o206-cells"):
		print("[o206]   cells [id, m from take-off, m from landing, m off route] %s" % str(rows))
	_pending_trace = {}


func _run() -> void:
	var mode := _arg("mode", "hops")
	var n := int(_arg("n", "12"))
	var st := _sites()
	if st == null or st.sm == null:
		out["error"] = "no OrbitSites in the loaded scene"
		_end()
		return
	var planet: String = st.sm.planet_id
	var home := _home_site(planet)
	var far := int(_arg("far", str(_site_of_order(planet, 3))))
	var far2 := int(_arg("far2", str(_site_of_order(planet, 2))))
	out["mode"] = mode
	out["planet"] = planet
	out["home"] = home
	out["far"] = far
	out["far2"] = far2
	await _settle()
	_take("start", 0)
	match mode:
		"hops":
			for c: int in range(1, n + 1):
				if not await _hop(far):
					break
				await _settle()
				_take("far", c)
				if not await _hop(home):
					break
				await _settle()
				_take("home", c)
		"pingpong":
			if not await _hop(far):
				_end()
				return
			await _settle()
			_take("far", 0)
			for c: int in range(1, n + 1):
				if not await _hop(far2):
					break
				await _settle()
				_take("far2", c)
				if not await _hop(far):
					break
				await _settle()
				_take("far", c)
		"tour":
			# Every base of the planet in plan order and back home, twice: the ground a campaign's
			# flights stream, and whether a second tour of the same routes keeps anything more.
			var order: Array = HubPlan.entries(planet).duplicate()
			order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("order", 99)) < int(y.get("order", 99)))
			for c: int in range(1, n + 1):
				for e: Dictionary in order:
					var site := int(e["site"])
					if site == home:
						continue
					if not await _hop(site):
						continue
					await _settle()
					_take("stop", c)
				if await _hop(home):
					await _settle()
				_take("home", c)
		"awayback":
			# Fixture move (not a walk): Lumi is set 600 m off and back, so the junk ring streams the
			# cells round the spot out and in again through the production path. The heaps and wrecks
			# shown before and after must match (scale, visibility, collider state, wreck model).
			var jv := _find_script(get_tree().current_scene, "sphere_junk_view.gd")
			var patch: Node3D = get_tree().current_scene.get("patch") if get_tree().current_scene else null
			if jv == null or patch == null:
				out["error"] = "no junk view or no Lumi"
			else:
				var sig0 := _extras_sig(jv)
				var p0: Vector3 = patch.global_position
				var axis := p0.normalized().cross(Vector3.UP if absf(p0.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
				for c: int in range(1, n + 1):
					patch.global_position = p0.rotated(axis, 600.0 / p0.length())
					await _settle()
					_take("off", c)
					patch.global_position = p0
					await _settle()
					_take("back", c)
					var sig1 := _extras_sig(jv)
					var same := JSON.stringify(sig0) == JSON.stringify(sig1)
					out["awayback_same_%d" % c] = same
					out["awayback_sig_%d" % c] = [sig0, sig1]
					print("[o206] awayback %d: %d heaps / %d wrecks before, %d / %d after, %s" % [c, sig0["heaps"].size(), sig0["wrecks"].size(), sig1["heaps"].size(), sig1["wrecks"].size(), "SAME" if same else "DIFFERENT"])
					if not same:
						print("[o206]   before %s" % JSON.stringify(sig0).left(1500))
						print("[o206]   after  %s" % JSON.stringify(sig1).left(1500))
		"idle":
			for c: int in range(1, n + 1):
				await get_tree().create_timer(float(_arg("idle-s", "40"))).timeout
				await _settle()
				_take("idle", c)
		"fiveworld":
			# [O206] Verdance -> Ochre -> Tidewell -> Rime -> Anvil -> Verdance, n loops, through the
			# production entry points (Homeward.travel_to_planet for each planet, CradleMode.switch_world
			# for home). Loop 1 makes each world (fresh); later loops reload saved worlds (warm).
			# As O053: Ochre's world record is made first (the dev path of the first launch; the
			# gate itself is O001's subject). Tidewell, Rime and Anvil are made by travel_to_planet.
			if Homeward.world_of(1) < 0:
				Homeward.make_planet_world(1)
				CradleMode.save_profile()
			var home_world: int = CradleMode.current_index()
			var order: Array = _arg("order", "1,2,3,4").split(",")
			for c: int in range(1, n + 1):
				for ks: String in order:
					var k := int(ks)
					var old_id: int = get_tree().current_scene.get_instance_id()
					var fresh := not _visited.has(k)
					_visited[k] = true
					var t0 := Time.get_ticks_msec()
					if not Homeward.travel_to_planet(k, get_tree()):
						print("[o206] travel_to_planet(%d) refused" % k)
						out["error"] = "travel_to_planet(%d) refused in loop %d" % [k, c]
						_end()
						return
					var t_settle := await _settle_t(old_id)
					print("[o206] to planet %d (%s) loaded+quiet in %d ms (wall incl. settle %d ms)" % [Homeward.current_planet(), "fresh" if fresh else "warm", t_settle - t0, Time.get_ticks_msec() - t0])
					var s := _take("p%d" % k, c)
					s["load_ms"] = t_settle - t0
					s["fresh"] = fresh
				var old_h: int = get_tree().current_scene.get_instance_id()
				var th := Time.get_ticks_msec()
				if not CradleMode.switch_world(home_world, get_tree()):
					print("[o206] switch_world home refused")
					break
				var th2 := await _settle_t(old_h)
				print("[o206] back to planet %d loaded+quiet in %d ms" % [Homeward.current_planet(), th2 - th])
				var sh := _take("home", c)
				sh["load_ms"] = th2 - th
				sh["fresh"] = false
		"planets", "mixed":
			if Homeward.world_of(1) < 0:
				Homeward.make_planet_world(1)
				CradleMode.save_profile()
			var home_world: int = CradleMode.current_index()
			for c: int in range(1, n + 1):
				var old_id: int = get_tree().current_scene.get_instance_id()
				var t0 := Time.get_ticks_msec()
				if not Homeward.travel_to_planet(1, get_tree()):
					print("[o206] travel_to_planet refused")
					break
				await _settle(old_id)
				print("[o206] out to planet %d in %d ms" % [Homeward.current_planet(), Time.get_ticks_msec() - t0])
				_take("away", c)
				if mode == "mixed":
					var asite := _sites()
					if asite and asite.sm:
						var af := _site_of_order(asite.sm.planet_id, 2)
						var ah := _home_site(asite.sm.planet_id)
						if af >= 0 and await _hop(af):
							await _settle()
							await _hop(ah)
							await _settle()
				old_id = get_tree().current_scene.get_instance_id()
				t0 = Time.get_ticks_msec()
				if not CradleMode.switch_world(home_world, get_tree()):
					print("[o206] switch_world home refused")
					break
				await _settle(old_id)
				print("[o206] back to planet %d in %d ms" % [Homeward.current_planet(), Time.get_ticks_msec() - t0])
				_take("home", c)
	_end()


func _series(label: String) -> Array:
	return samples.filter(func(s: Dictionary) -> bool: return s["label"] == label)


func _end() -> void:
	var labels: Dictionary = {}
	for s: Dictionary in samples:
		labels[s["label"]] = true
	var fits: Dictionary = {}
	for lb: String in labels:
		var ser := _series(lb)
		if ser.size() < 3:
			continue
		var f: Dictionary = {}
		for k: String in ["objects", "nodes", "resources", "orphans", "tree_total", "mem_static", "rss", "tweens", "listeners_total", "phys3d_active", "junk_mounds", "junk_landmarks", "junk_mound_cells"]:
			var ys: Array = ser.map(func(s: Dictionary) -> float: return float(s.get(k, 0)))
			f[k] = S.fit(ys)
			f[k]["first"] = ys[0]
			f[k]["last"] = ys[-1]
		f["by_script_delta"] = S.hist_delta(ser[0]["by_script"], ser[-1]["by_script"])
		f["by_class_delta"] = S.hist_delta(ser[0]["by_class"], ser[-1]["by_class"])
		f["orphan_delta"] = S.hist_delta(ser[0]["orphan_census"], ser[-1]["orphan_census"])
		f["listener_delta"] = S.hist_delta(ser[0]["autoload_listeners"], ser[-1]["autoload_listeners"])
		f["script_climbers"] = S.monotone_climbers(ser, "by_script")
		f["orphan_climbers"] = S.monotone_climbers(ser, "orphan_census")
		f["listener_climbers"] = S.monotone_climbers(ser, "autoload_listeners")
		f["listener_detail_delta"] = S.hist_delta(ser[0]["listener_detail"], ser[-1]["listener_detail"], 40)
		print("[o206]   listener detail delta %s" % str(f["listener_detail_delta"]))
		f["container_elem_delta"] = S.hist_delta(ser[0]["container_elems"], ser[-1]["container_elems"], 30)
		f["container_byte_delta"] = S.hist_delta(ser[0]["container_bytes"], ser[-1]["container_bytes"], 30)
		f["container_climbers"] = S.monotone_climbers(ser, "container_elems")
		print("[o206]   container elems delta %s" % str(f["container_elem_delta"]))
		print("[o206]   container bytes delta %s" % str(f["container_byte_delta"].slice(0, 15)))
		print("[o206]   container climbers %s" % str(f["container_climbers"]))
		fits[lb] = f
		print("[o206] fit %-6s n=%d objs %+.1f/cycle nodes %+.1f res %+.1f orph %+.1f tree %+.1f static %+.3f MB rss %+.2f MB listeners %+.2f" % [lb, ser.size(),
			f["objects"]["slope"], f["nodes"]["slope"], f["resources"]["slope"], f["orphans"]["slope"], f["tree_total"]["slope"],
			f["mem_static"]["slope"] / 1048576.0, f["rss"]["slope"] / 1048576.0, f["listeners_total"]["slope"]])
		print("[o206]   script delta first->last %s" % str(f["by_script_delta"].slice(0, 12)))
		print("[o206]   class delta first->last %s" % str(f["by_class_delta"].slice(0, 12)))
		f["class_climbers"] = S.monotone_climbers(ser, "by_class")
		f["by_anchor_delta"] = S.hist_delta(ser[0]["by_anchor"], ser[-1]["by_anchor"])
		f["anchor_climbers"] = S.monotone_climbers(ser, "by_anchor")
		print("[o206]   anchor delta first->last %s" % str(f["by_anchor_delta"].slice(0, 12)))
		print("[o206]   anchor climbers %s" % str(f["anchor_climbers"].slice(0, 12)))
		print("[o206]   class climbers %s" % str(f["class_climbers"].slice(0, 12)))
		print("[o206]   orphan delta %s" % str(f["orphan_delta"].slice(0, 12)))
		print("[o206]   listener delta %s" % str(f["listener_delta"]))
		print("[o206]   climbers script %s orphan %s listeners %s" % [str(f["script_climbers"].slice(0, 12)), str(f["orphan_climbers"].slice(0, 12)), str(f["listener_climbers"])])
	out["fits"] = fits
	var slim: Array = []
	for s: Dictionary in samples:
		var c := s.duplicate()
		slim.append(c)
	out["samples"] = slim
	var path := _arg("out", "")
	if path != "":
		var fa := FileAccess.open(path, FileAccess.WRITE)
		if fa:
			fa.store_string(JSON.stringify(out, "\t"))
	if _args.has("--o206-orphans"):
		Node.print_orphan_nodes()
	print("[o206] done")
	SaveManager.finish_write()
	done = true
