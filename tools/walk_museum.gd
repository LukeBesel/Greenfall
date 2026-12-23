extends Node
## Plays a planet's Museum on the real globe (systems/museum_guide.gd loads it):
##   godot [--headless] --path . -- --fresh --orbit --no-intro --walk-museum --museum-guide --save-dir=walk_museum
##     [--orbit-planet=ochre|tidewell|rime|anvil]
## First nothing may offer it. Then it sets up a save that has been to the next planet, with a part of the
## collection and the money for it: the note about the planet before, WREN's
## lines, the goal card, its row at the workbench, the purchase, the walk in through the door on the
## real keys, E at a plaque, a find that comes in later, and the save. Prints [walk-museum] lines and
## exits 1 on a failure. Its save, loaded again without --fresh and with --walk-museum=reload, checks that
## the hall and its finds came back. Rendered with --walk-museum-shots=/abs/dir it saves a picture at each step
## (--walk-museum-list=inside,wall for some of them).

var _w: Node
var _fails: Array[String] = []
var _dir: String


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_w = get_parent()
	_dir = DevHooks.get_s("walk-museum-shots", "")
	_run()


func _run() -> void:
	while Loader.busy() or _w.get("patch") == null or _w.get("objectives") == null:
		await get_tree().process_frame
	await _wait(3.0)
	var ob: Objectives = _w.get("objectives")
	var orbit: SliceOrbit = _w.get("orbit")
	if DevHooks.get_s("walk-museum", "") == "reload":
		await _reloaded(ob)
		return
	var guide: MuseumGuide = _w.get_node_or_null("MuseumGuide")
	_check(guide != null, "the guide is in the world")
	_check(Museum.whole() or (not HubBuilds.listed(_w, "museum") and not MuseumGuide.due()), "no word of it before the next planet")
	_stage(ob)
	if _dir != "":  # a software-rendered run is too slow to wait for WREN's quiet moment
		GameState.flags[MuseumGuide.TOLD] = true
		GameState.flags[MuseumGuide.NOTED] = true
	_check(not Museum.built() and HubBuilds.listed(_w, "museum"), "now the Build list offers the Museum")
	if Museum.here() != "verdance" and _dir == "":
		_check(await _until(func() -> bool: return bool(GameState.flags.get(MuseumGuide.NOTED, false)), 120.0), "a note says the planet before can have one")
	_check(await _until(func() -> bool: return bool(GameState.flags.get(MuseumGuide.TOLD, false)), 120.0), "WREN speaks of it in a quiet moment")
	_check(await _until(func() -> bool: return MuseumGuide.offer and str(ob.current().get("id", "")) == "museum", 20.0), "the goal card offers it")
	var to: Dictionary = ob.step_target(ob.current())
	_check(to.get("row") == ["build", "museum"] and to.get("pos") is Vector3, "the beam stands on the workbench: %s" % str(to))
	await _shot("card", 6.0)
	_check(HubBuilds.build(_w, "museum"), "bought from the Build list")
	_check(not HubBuilds.listed(_w, "museum"), "and only once")
	_check(await _until(func() -> bool: return str(ob.current().get("id", "")) != "museum", 5.0), "the card moves on")
	var m: Museum = _w.get_node_or_null("Museum")
	_check(m != null, "the hall stands")
	if m == null:
		_done()
		return
	_place(m, orbit, Vector3(0, 0, 7.0))
	_check(await _until(func() -> bool: return m._jobs.is_empty(), 90.0), "every find is set out")
	for level: int in [1, 3, 5]:  # the base grows round it
		orbit.globe.site_manager.set_level(0, level)
		await _wait(1.0)
		var there: String = _intruders(m)
		_check(there == "", "nothing of the base stands in the hall at level %d %s" % [level, there])
	orbit.globe.site_manager.set_level(0, 1)
	await _shot("front", 4.0)
	# In through the door on the real keys.
	Input.action_press("move_forward")
	var inside: bool = await _until(func() -> bool: return _at(m).z < -4.0, 30.0)
	_check(inside, "Lumi walks in through the door, now at %s" % str(_at(m)))
	_check(not m._roof.visible, "the roof is out of the camera's way")
	await _until(func() -> bool: return _at(m).z < -m._depth, 6.0)
	Input.action_release("move_forward")
	await _wait(0.6)
	var p: Vector3 = _at(m)
	_check(p.z > -m._depth + 0.2, "the back wall holds, at %s" % str(p))
	_check(p.y > -0.1 and p.y < 0.6, "the floor holds, %.2f m over the yard" % p.y)
	await _shot("wall", 1.0)
	_place(m, orbit, Vector3(0, 0, -0.6))
	await _shot("inside", 2.0)
	var row: Array = Museum.rows()[0].duplicate()
	row.erase("visions")  # E plays a vision there (tests/test_vision_rewatch.gd)
	var first: String = row[-1]
	_place(m, orbit, (m.plinths[first] as Node3D).position + Vector3(0, 0, 1.1))
	_check(await _until(func() -> bool: return m._focus_id == first, 5.0), "the plaque in front of Lumi: %s" % m._focus_id)
	await _shot("plinth", 2.0)
	var items: Interactables = _w.get("interactables")
	_check(items.prompt((_w.get("patch") as Node3D).global_position) == tr("E   read the plaque"), "E reads it")
	items.try_use((_w.get("patch") as Node3D).global_position)
	await _wait(0.5)
	var codex: CodexScreen = _w.get("codex")
	_check(codex.is_open and (codex._c_name.text == tr(str(m._x(first)["name"])) or codex._c_name.text == tr("Not found yet")), "its page opens: %s" % codex._c_name.text)
	await _shot("page", 1.0)
	codex.close_screen()
	var before: String = m._count.text
	var late: String = _late()
	Treasures.keep(late)
	_check(await _until(func() -> bool: return (m.plinths[late].get_node("Top") as Node).get_child_count() == 1, 5.0), "a new find takes its place by itself")
	_check(m._count.text != before, "and the board counts it: %s" % m._count.text)
	_check(bool(GameState.flags.get("museum_built", false)), "the save knows")
	_check(SaveManager.save_game(), "saved")
	_done()


## The second launch, on the first one's save.
func _reloaded(ob: Objectives) -> void:
	var m: Museum = _w.get_node_or_null("Museum")
	_check(m != null and Museum.built(), "after a restart the hall stands")
	if m != null:
		# The first launch ended on the last find of a set: its letter opens now and holds the game.
		var letter := _w.get("doc_view") as DocumentView
		_check(await _until(func() -> bool: return letter.is_open, 20.0), "the letter of the finished set is still to be read")
		if letter.is_open:
			letter.close_doc()
		_check(await _until(func() -> bool: return m._jobs.is_empty(), 90.0), "its finds are set out again")
		await _wait(2.0)
		var there: String = _intruders(m)
		_check(there == "", "the hall is still clear %s" % there)
		_check((m.plinths[_late()].get_node("Top") as Node).get_child_count() == 1, "the late find too")
	_check(not HubBuilds.listed(_w, "museum"), "it is not for sale again")
	_check(str(ob.current().get("id", "")) != "museum" and not MuseumGuide.offer, "and the card does not ask for it again")
	_done()


## The planet's last keepsake: the one dev_sample leaves out.
func _late() -> String:
	return str(Treasures.list(Museum.here())[-1]["id"])


func _stage(ob: Objectives) -> void:
	# Been to every planet up to the next one: the profile knows each as a world.
	for k: int in mini(Homeward.planet_index(Museum.here()) + 2, Homeward.planets().size()):
		if Homeward.world_of(k) < 0:
			CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": str(Homeward.planet_def(k)["id"])})
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.stage_bin(_w)
	var tut: Tutorial = _w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		EventBus.tutorial_changed.emit(tut.current_text())
	YardBuilds.state()["bench"] = true
	Tunes.st()["first_cd"] = true
	ob.revealed = true
	ob.step = ob.chain.size()
	GameState.flags["objective_step"] = ob.step
	GameState.flags["signal_tower"] = 1
	for beat: String in [StoryArc.exit_beat(0)]:
		Homeward.mark_beat(beat)
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]
	GameState.currencies["cubes"] = BigNum.from_float(2000000.0)
	GameState.currencies["parts"] = BigNum.from_float(900.0)
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])
	Museum.dev_sample()
	ob.changed.emit(ob.step)


const MOST_BEFORE_DOOR: int = 30  # loose pieces on the 8 x 6 m before the door: untouched ground has about 1 per m2, and half of this is kept clear


## The first piece of the yard or heap of junk standing between the hall's walls, "" for none.
func _intruders(m: Museum) -> String:
	var room := AABB(Vector3(-m._w * 0.5, MuseumHall.FLOOR + 0.02, -m._depth), Vector3(m._w, 3.1, m._depth))  # no ground through the floor either
	var to_hall: Transform3D = m.global_transform.affine_inverse()
	for n: Node in _w.get_node("Globe/Sites/StartSite").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf: Transform3D = to_hall * mi.global_transform
		if mi.mesh == null or not mi.is_visible_in_tree() or not (xf * mi.get_aabb()).intersects(room):
			continue
		for v: Vector3 in xf * mi.mesh.get_faces():
			if room.has_point(v):
				return "%s at %s" % [mi.name, v]
	# Street furniture is drawn in batches: its colliders tell where it stands.
	var ask := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	room = AABB(room.position + Vector3(0, 0.35, 0), room.size - Vector3(0, 0.35, 0))  # the ground itself is solid too
	box.size = room.size
	ask.shape = box
	ask.transform = m.global_transform * Transform3D(Basis(), room.get_center())
	ask.collision_mask = 0xFFFFFFFF
	for hit: Dictionary in m.get_world_3d().direct_space_state.intersect_shape(ask, 256):
		var n: Node = hit["collider"]
		if n is StaticBody3D and not m.is_ancestor_of(n):
			var at: Vector3 = PhysicsServer3D.body_get_shape_transform(hit["rid"], hit["shape"]).origin
			return "%s, solid %d at %s" % [_w.get_path_to(n), hit["shape"], m.to_local((n as Node3D).global_transform * at)]
	var f: SphereField = (_w.get("orbit") as SliceOrbit).globe.field
	for i: int in 200:
		var at: Vector3 = m.to_global(Vector3((i % 20 / 19.0 - 0.5) * room.size.x, 0, 2.0 - (m._depth + 2.0) * floorf(i / 20.0) / 9.0))  # the hall and the ground before its door
		var h: float = f.ground_height(f.grid.cell_at(at.normalized()), at)
		if h > 0.1:
			return "a heap %.1f m high at %s" % [h, m.to_local(at)]
	# Scenery drawn in batches: only a run with graphics can read where its pieces stand.
	if DisplayServer.get_name() != "headless":
		for n: Node in _w.get_node("Globe/Sites/StartSite").find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
				continue
			for i: int in mmi.multimesh.instance_count:
				var xf: Transform3D = to_hall * mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				var at: Vector3 = xf.origin
				var top: float = (xf * mmi.multimesh.mesh.get_aabb()).end.y  # what stays under the terrace is not seen
				if absf(at.x) < m._w * 0.5 and at.z > -m._depth and at.z < 2.0 and top > MuseumHall.FLOOR + 0.05 and at.y < 3.0:
					return "a scattered piece of %s at %s" % [_w.get_path_to(mmi), at]
	# Loose pieces are drawn in batches without a collider: ask the field where each one lies.
	var loose: int = 0
	var first: String = ""
	for c: int in f.grid.cells_within(m.global_position.normalized(), m._depth + m._w):
		if f.materialized[c] == 0:
			continue
		for pid: int in f.pieces_in(c):
			var at: Vector3 = m.to_local(f.piece_pos[pid])
			if f.piece_alive[pid] == 1 and absf(at.x) < m._w * 0.5 and at.z > -m._depth and at.z < 2.0:
				loose += 1
				first = str(at)
		if f.pieces_in(c).is_empty() and not f.is_clean(c) and f.hex_water[c] == 0 and f.hex_hub[c] == 0:
			return "hex %d has nothing left to pick up and is not clean" % c
	var crowd: int = 0  # nor heaped up before the door
	for c: int in f.grid.cells_within(m.to_global(Vector3(0, 0, 5.0)).normalized(), 8.0):
		for pid: int in f.pieces_in(c) if f.materialized[c] == 1 else PackedInt32Array():
			var at: Vector3 = m.to_local(f.piece_pos[pid])
			if f.piece_alive[pid] == 1 and absf(at.x) < 4.0 and at.z >= 2.0 and at.z < 8.0:
				crowd += 1
	print("[walk-museum] %d loose pieces in the 8 x 6 m before the door" % crowd)
	if crowd > MOST_BEFORE_DOOR:
		return "%d loose pieces heaped up before the door" % crowd
	if loose > 0:
		return "%d loose pieces of trash, one at %s" % [loose, first]
	return ""


func _at(m: Museum) -> Vector3:
	return m.to_local((_w.get("patch") as Node3D).global_position)


## Puts Lumi at a hall-local point, facing the back wall, the camera behind him.
func _place(m: Museum, orbit: SliceOrbit, at: Vector3) -> void:
	var face: Vector3 = -m.global_basis.z
	(_w.get("patch") as Patch).place_on_sphere(m.to_global(at) + m.global_basis.y * 0.3, face)
	orbit.cam.reset_frame(face)


func _until(ok: Callable, most_s: float) -> bool:
	var t: float = 0.0
	while t < most_s:
		if ok.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(ok.call())


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print("[walk-museum] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _shot(id: String, settle_s: float) -> void:
	if _dir == "" or DisplayServer.get_name() == "headless" or not id in DevHooks.get_s("walk-museum-list", id).split(","):
		return
	await _wait(settle_s)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_dir)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, id])


func _done() -> void:
	print("[walk-museum] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)
