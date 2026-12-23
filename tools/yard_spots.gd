class_name YardSpots
extends RefCounted
## Dev: --yard-spots (a headless run): builds everything a start yard can hold and measures the
## ground each thing takes from its own triangles below head height. Prints a plan of the yard, a
## line per pair of machines that share ground, a line per machine Lumi can't walk up to with all
## of them standing, and exits 1 if there is any.
##   godot --headless --path . -- --fresh --orbit --no-intro --yard-spots [--orbit-planet=ochre] --save-dir=yard_spots
##   --yard-spots=loaded   (without --fresh) measures a save as it stands instead of building, and
##                         checks that Lumi is not inside a machine and the bales on the belts are kept
##   --yard-spots-inside  also stands Lumi in the middle of each machine, as an old save can, and checks
##                         that SliceOrbit._step_out_of_machines gets him out
##   --yard-spots-tree   also prints which nodes were counted for each machine

const TAG: String = "[yard-spots]"
const CELL: float = 0.1
const HALF: float = 16.0
const YARD_EDGE: float = 10.5  # the frame drawn on the plan
## Signs, canopies and lamp heads above this are over Lumi's head: they take no ground.
const HEAD_M: float = 1.9
## Paint, plates, kerbs and the feeder pad's bale guides below this are hovered over.
const FLOOR_M: float = 0.36
## Pairs that stand together on purpose: the lean-to over the bench, the belt into the recycler.
const TOGETHER: Array = [["workbench", "shack"], ["conveyor", "recycler"]]
## The town or camp round the yard ("site" in the plan): its own walls and props.
const SITE: String = "site"
## Shared ground up to this (m2) is a foot on a plate's edge, not a clash.
const SHARE_OK: float = 0.05
## Half of Lumi's width with a little to spare: how near a machine's edge the middle of him gets.
const LUMI_R: float = 0.6


static func run_dev(so: SliceOrbit) -> void:
	_run.call_deferred(so)


static func _run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.get_tree()
	await Loader.wait_done()
	await tree.create_timer(3.0).timeout
	var w: Node = so.w
	var os_: OrbitSites = OrbitSites.of(w)
	var loaded: bool = DevHooks.get_s("yard-spots", "") == "loaded"
	if not loaded:
		for st: int in 6:
			await BaseShots._stage(w, os_, st)
		build_all(w)
		await tree.create_timer(1.5).timeout  # the radio drops onto its stand first
		so.reseat_yard()
	else:
		_belts(w, "at the start")
	await tree.create_timer(5.0).timeout
	var p: SitePrefab = os_.sm.prefab(0)
	var marks: Dictionary = ground_of(w, p)
	var pad: Transform3D = p.anchor_local("rocket_pad")
	var bad: PackedStringArray = shared(marks)
	var start: Vector3 = pad * Vector3(4.5, 0, 3.0)
	if maxf(absf(start.x), absf(start.z)) >= HALF:
		# A landing deck off the plan (Tidewell's berth, 20 m north): he starts where its ramp meets the
		# yard. The sand bund between them is over FLOOR_M; --site-reach walks him across it.
		start = pad.origin * (YARD_EDGE / maxf(absf(pad.origin.x), absf(pad.origin.z)))
	var walked: Dictionary = walk(marks, start)
	bad.append_array(cut_off(marks, walked))
	bad.append_array(spots_cut(w, p, marks, walked))
	if loaded:
		bad.append_array(_loaded(so, p))
	if DevHooks.has("yard-spots-inside"):
		bad.append_array(await _inside(so, p, marks))
	print(plan(marks))
	for nm: String in marks:
		var r: Rect2 = bounds(marks[nm])
		print("%s %-14s x %.1f to %.1f, z %.1f to %.1f" % [TAG, nm, r.position.x, r.end.x, r.position.y, r.end.y])
	for l: String in bad:
		print("%s FAIL %s" % [TAG, l])
	print("%s %s: %d machines, %d problems" % [TAG, os_.sm.planet_id, marks.size(), bad.size()])
	SaveManager.finish_write()
	tree.quit(0 if bad.is_empty() else 1)


## How many bales ride the belts and lie loose, and the money: a bale off the belts has been paid for.
static func _belts(w: Node, when: String) -> void:
	var st: Stations = Stations.of(w)
	print("%s %s: %d bales on the belts, %d loose, %s cubes" % [TAG, when,
		st.conveyor.held_dicts().size() if st and st.conveyor else 0, w.get_node("Cubes").get_child_count(),
		str(GameState.get_currency("cubes").to_float())])


## Where Lumi is after Continue, and what rides the belts.
static func _loaded(so: SliceOrbit, p: SitePrefab) -> PackedStringArray:
	var w: Node = so.w
	var out := PackedStringArray()
	var at: Vector3 = p.global_transform.affine_inverse() * (w.get("patch") as Node3D).global_position
	print("%s Lumi at (%.1f, %.1f, %.1f)" % [TAG, at.x, at.y, at.z])
	_belts(w, "after 5 s")
	if so.in_machine(w.get("patch"), (w.get("patch") as Node3D).global_transform):
		out.append("Lumi stands inside a machine")
	return out


static func _inside(so: SliceOrbit, p: SitePrefab, marks: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var lumi := so.w.get("patch") as Patch
	for nm: String in marks:
		if nm in [SITE, "crashsite", "hubhop"]:
			continue
		var mid: Vector2 = bounds(marks[nm]).get_center()
		lumi.place_on_sphere(p.to_global(Vector3(mid.x, 0, mid.y)), lumi.forward(), true)
		await so._step_out_of_machines()
		for k: int in 10:
			await so.get_tree().physics_frame
		var at: Vector3 = p.to_local(lumi.global_position)
		var stuck: bool = so.in_machine(lumi, lumi.global_transform)
		print("%s inside %-14s (%.1f, %.1f) -> (%.1f, %.1f, %.1f)%s" % [TAG, nm, mid.x, mid.y, at.x, at.y, at.z, "  STUCK" if stuck else ""])
		if stuck:
			out.append("Lumi stays inside the %s" % nm)
	return out


## Whose mesh this is: the yard's slot, the machine or the ship it hangs under ("" = not a machine).
static func owner_name(path: String) -> String:
	var e: PackedStringArray = path.split("/")
	var k: int = e.find("YardSite")
	if k >= 0:
		return e[k + 1].trim_prefix("Yard_").to_lower() if k + 1 < e.size() else ""
	k = e.find("StartSite")
	if k >= 0:
		if k + 2 >= e.size():
			return ""
		if e[k + 2] == "Content":
			return SITE
		if e[k + 1] == "Stations":
			return "" if e[k + 2] == "AutoBaler" else e[k + 2].to_lower()  # the baler stands out at the junk
		return (e[k + 2] if e[k + 1].begins_with("Site_") else e[k + 1]).to_lower()
	if e[0] in ["HubHop", "CrashSite", "SignalTower", "Radio", "Nursery", "Telescope", "BotBay", "LockerCabinet", "Locker", "CameraBot", "Composter"]:
		return e[0].to_lower()
	return ""


## machine -> {Vector2i cell: true}: the ground under its triangles between the floor and head height.
static func ground_of(w: Node, p: SitePrefab) -> Dictionary:
	var inv: Transform3D = p.global_transform.affine_inverse()
	var out: Dictionary = {}
	var other: Dictionary = {}
	for m: Node in w.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var c: Vector3 = inv * mi.global_position
		var path: String = str(w.get_path_to(mi))
		var nm: String = owner_name(path)
		if Vector2(c.x, c.z).length() > HALF and nm != SITE:
			continue
		if nm == "":
			other["/".join(path.split("/").slice(0, 3))] = true
			continue
		if not out.has(nm):
			out[nm] = {}
		var had: int = (out[nm] as Dictionary).size()
		_mark(out[nm], inv * mi.global_transform, mi.mesh)
		if DevHooks.has("yard-spots-tree") and (out[nm] as Dictionary).size() > had:
			print("%s %s: %s at (%.1f, %.1f)" % [TAG, nm, path, c.x, c.z])
	if DevHooks.has("yard-spots-tree"):
		print("%s not counted: %s" % [TAG, ", ".join(PackedStringArray(other.keys()))])
	for nm: String in out.keys():
		if (out[nm] as Dictionary).is_empty():
			out.erase(nm)
	return out


static func _mark(cells: Dictionary, xf: Transform3D, mesh: Mesh) -> void:
	var f: PackedVector3Array = xf * mesh.get_faces()
	for i: int in range(0, f.size() - 2, 3):
		var a: Vector3 = f[i]
		var b: Vector3 = f[i + 1]
		var c: Vector3 = f[i + 2]
		if minf(a.y, minf(b.y, c.y)) > HEAD_M or maxf(a.y, maxf(b.y, c.y)) < FLOOR_M:
			continue
		if minf(a.x, minf(b.x, c.x)) > HALF or maxf(a.x, maxf(b.x, c.x)) < -HALF or minf(a.z, minf(b.z, c.z)) > HALF or maxf(a.z, maxf(b.z, c.z)) < -HALF:
			continue
		var n: int = clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (CELL * 0.9)), 1, 400)
		for u: int in n + 1:
			for v: int in n + 1 - u:
				var q: Vector3 = a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
				if q.y >= FLOOR_M and q.y <= HEAD_M and absf(q.x) < HALF and absf(q.z) < HALF:
					cells[Vector2i(floori(q.x / CELL), floori(q.z / CELL))] = true


## A line per pair of machines standing on the same ground. Outlines are filled in along x first, so
## a machine inside another's hollow counts too.
static func shared(marks: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var solid: Dictionary = {}
	for nm: String in marks:
		solid[nm] = marks[nm] if nm == SITE else _filled(marks[nm])
	var names: Array = marks.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			if [names[i], names[j]] in TOGETHER or [names[j], names[i]] in TOGETHER:
				continue
			var n: int = 0
			for c: Vector2i in solid[names[i]]:
				if (solid[names[j]] as Dictionary).has(c):
					n += 1
			if n * CELL * CELL > SHARE_OK:
				out.append("%s and %s share %.1f m2 of ground" % [names[i], names[j], n * CELL * CELL])
	return out


static func _filled(cells: Dictionary) -> Dictionary:
	var rows: Dictionary = {}  # z -> x range
	var cols: Dictionary = {}
	for c: Vector2i in cells:
		var r: Vector2i = rows.get(c.y, Vector2i(c.x, c.x))
		rows[c.y] = Vector2i(mini(r.x, c.x), maxi(r.y, c.x))
		var k: Vector2i = cols.get(c.x, Vector2i(c.y, c.y))
		cols[c.x] = Vector2i(mini(k.x, c.y), maxi(k.y, c.y))
	var out: Dictionary = {}
	for z: int in rows:
		for x: int in range(rows[z].x, rows[z].y + 1):
			if cols.has(x) and z >= cols[x].x and z <= cols[x].y:  # inside both ways: an L keeps its corner
				out[Vector2i(x, z)] = true
	return out


const S: float = 0.25


## The cells the middle of Lumi gets to from `start` with every machine standing.
static func walk(marks: Dictionary, start: Vector3) -> Dictionary:
	var n: int = int(HALF * 2.0 / S)
	var wall: Dictionary = {}
	for nm: String in marks:
		for c: Vector2i in marks[nm]:
			wall[Vector2i(floori(c.x * CELL / S), floori(c.y * CELL / S))] = true
	var blocked: Dictionary = {}
	var r: int = ceili(LUMI_R / S)
	for c: Vector2i in wall:
		for dx: int in range(-r, r + 1):
			for dz: int in range(-r, r + 1):
				if Vector2(dx, dz).length() * S <= LUMI_R:
					blocked[c + Vector2i(dx, dz)] = true
	var at := Vector2i(floori(start.x / S), floori(start.z / S))
	var seen: Dictionary = {at: true}
	var stack: Array[Vector2i] = [at]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d: Vector2i in SiteReach.NEIGHBOURS:
			var q: Vector2i = c + d
			if absi(q.x) * 2 > n or absi(q.y) * 2 > n or seen.has(q) or blocked.has(q):
				continue
			seen[q] = true
			stack.append(q)
	return seen


## A line per place on the ground Lumi drives onto with bales that he can't get to.
static func spots_cut(w: Node, p: SitePrefab, marks: Dictionary, seen: Dictionary) -> PackedStringArray:
	var inv: Transform3D = p.global_transform.affine_inverse()
	var at: Dictionary = {"scale": p.anchor_local("depot").origin}
	var st: Stations = Stations.of(w)
	if st and st.conveyor:
		at["hopper pad"] = inv * st.conveyor.to_global(st.conveyor.hopper_pos())
	if st and st.recycler:
		at["recycler's hand plate"] = inv * st.recycler.to_global(Recycler.PAD_LOCAL)
	var out := PackedStringArray()
	for nm: String in at:
		var c := Vector2i(floori((at[nm] as Vector3).x / S), floori((at[nm] as Vector3).z / S))
		var ok: bool = false
		for dx: int in range(-2, 3):
			for dz: int in range(-2, 3):
				ok = ok or seen.has(c + Vector2i(dx, dz))
		if not ok:
			out.append("Lumi can't drive onto the %s" % nm)
		if DevHooks.has("yard-spots-near"):  # what stands within 1.4 m of it, 0.1 m a character
			var o: Vector3 = at[nm]
			for z: int in range(-14, 15):
				var row: String = ""
				for x: int in range(-14, 15):
					var g := Vector2i(floori(o.x / CELL) + x, floori(o.z / CELL) + z)
					var ch: String = "."
					for m: String in marks:
						if (marks[m] as Dictionary).has(g):
							ch = m[0]
					row += ch
				print("%s near %s  %s" % [TAG, nm, row])
	return out


## A line per machine Lumi can't get to the edge of.
static func cut_off(marks: Dictionary, seen: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var reach: int = ceili(SiteReach.EDGE_M / S)
	for nm: String in marks:
		if nm == SITE or nm == "binbay" or nm.begins_with("lamps_"):  # nothing to do at a lamp post
			continue
		var ok: bool = false
		for c: Vector2i in marks[nm]:
			var g := Vector2i(floori(c.x * CELL / S), floori(c.y * CELL / S))
			for d: Vector2i in SiteReach.NEIGHBOURS:
				if seen.has(g + d * reach):
					ok = true
		if not ok:
			out.append("Lumi can't walk up to the %s" % nm)
	return out


static func bounds(cells: Dictionary) -> Rect2:
	var r := Rect2()
	var any: bool = false
	for c: Vector2i in cells:
		var q := Rect2(Vector2(c) * CELL, Vector2.ONE * CELL)
		r = r.merge(q) if any else q
		any = true
	return r


## The yard from above, 0.5 m a character, north (-z) up: a letter per machine, # shared ground.
static func plan(marks: Dictionary) -> String:
	const P: float = 0.5
	var at: Dictionary = {}
	var key := PackedStringArray()
	var i: int = 0
	for nm: String in marks:
		var ch: String = "+" if nm == SITE else (char(97 + i) if i < 26 else char(65 + i - 26))
		key.append("%s %s" % [ch, nm])
		i += 1
		for c: Vector2i in marks[nm]:
			var g := Vector2i(floori(c.x * CELL / P), floori(c.y * CELL / P))
			at[g] = ch if at.get(g, ch) == ch else "#"
	var rows := PackedStringArray([TAG + " " + ", ".join(key)])
	for z: int in range(-26, 26):
		var row: String = "%6.1f " % (z * P)
		for x: int in range(-28, 28):
			row += str(at.get(Vector2i(x, z), "|" if absi(x) == 21 and absi(z) <= 21 else ("-" if absi(z) == 21 and absi(x) <= 21 else ("." if x == 0 or z == 0 else " "))))
		rows.append(row)
	return "\n".join(rows)


## Everything Lumi can own in the start yard, as the save keeps it.
static func build_all(w: Node) -> void:
	for id: String in YardBuilds.IDS:
		if not YardBuilds.built(id):
			YardBuilds.mark_built(id)
			YardBuilds.events.built.emit(id)
	Camp.stage_bin(w)
	var hub: Hub = w.get("hub") as Hub
	hub.level = 5
	GameState.world["hub_level"] = 5
	hub.level_changed.emit(5)  # the radio is tidied away, the first level's rubble goes
	GameState.flags["fabricator_unlocked"] = true
	GameState.flags["research"] = {"done": ["conveyor", "auto_baler", "recycler", "observatory"]}
	for c: String in GameState.currencies:
		GameState.currencies[c] = BigNum.from_float(9.0e6)
	var st: Stations = Stations.of(w)
	if st:
		st.build("conveyor")
		st.build("recycler")
	var scope: Telescope = Telescope.of(w)
	if scope:
		scope.build()
	BotFabricator.build(w)
	if hub.has_method("build_scrubber"):
		GameState.world["hub_scrubbers"] = 6
