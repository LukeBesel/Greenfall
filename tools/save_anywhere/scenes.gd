extends RefCounted
## The scripted moments of tools/save_anywhere/save_anywhere.gd (--save-anywhere=scenes): each scene
## brings the game to one, and takes a save there. STAGED: the money is given and Lumi is set down.
## --sa-only=a,b picks scenes by name; "switch" (Ochre), "answer" (Tidewell), "finish" (with
## --planet-restore=5), "planet" (a flight to another planet and back) and "ending" are only played
## when named.

const Main := preload("res://tools/save_anywhere/save_anywhere.gd")
const SCENES: Array[String] = ["screens", "buy", "carry", "heap", "lake", "jump", "sled", "belt", "hop", "vision"]


static func run() -> void:
	while not Main.ready():
		await Main.tree().process_frame
	await _s(4.0)
	var only: PackedStringArray = DevHooks.get_s("sa-only", ",".join(SCENES)).split(",", false)
	var me := new()
	for name: String in only:
		print("%s scene %s" % [Main.TAG, name])
		await me.call("_" + name)
		await _quiet()
	print("%s %d saves taken" % [Main.TAG, Main.count])
	Main.tree().quit()


static func _s(t: float) -> void:
	await Main.tree().create_timer(t).timeout


static func _f(n: int = 1) -> void:
	for i: int in n:
		await Main.tree().process_frame


static func _quiet() -> void:
	var t: float = 0.0
	while t < 60.0 and (not Main.ready() or StoryScene.busy(Main.so.w) or Main.so.sites.hop.flying):
		await _s(0.5)
		t += 0.5


static func w() -> Node:
	return Main.so.w


static func lumi() -> Patch:
	return w().get("patch") as Patch


static func rich() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	GameState.add_currency("parts", BigNum.from_float(1.0e5))


## Lumi in the middle of cell `c`, `up` metres over the ground.
static func put(c: int, up: float = 0.0) -> void:
	var g: OrbitPlanet = Main.so.globe
	var d: Vector3 = g.grid.centers[c]
	lumi().place_on_sphere(g.terrain.ground(d) + d * up, lumi().forward(), up > 0.0)


func _screens() -> void:
	var so: SliceOrbit = Main.so
	var bay: BotBay = BotBay.of(so.w, BotBay.HOME)
	var list: Array = [
		["pause", func() -> void: (so.w.get("pause_menu") as PauseMenu).open_menu(), func() -> void: (so.w.get("pause_menu") as PauseMenu).close_menu()],
		["workbench", func() -> void: so.w.get("upgrades").call("open_screen"), func() -> void: so.w.get("upgrades").call("close_screen")],
		["codex", func() -> void: so.open_codex(), func() -> void: so.w.get("codex").call("close_screen")],
		["map", func() -> void: so.layers.open_survey(), func() -> void: so.layers.survey.close_view()],
		["rocket list", func() -> void: so.sites.open_rocket(), func() -> void: so.sites.picker.close()],
		["bot bay", func() -> void: bay.open(), func() -> void: bay.screen.close_screen() if bay.is_open() else null],
		["command view", func() -> void: so.set_command_view(true), func() -> void: so.set_command_view(false)],
		["photo mode", func() -> void: _photo().open(), func() -> void: _photo().close()],
	]
	for e: Array in list:
		(e[1] as Callable).call()
		await _s(0.4)
		Main.snap("in " + str(e[0]))
		(e[2] as Callable).call()
		await _s(0.6)
	Main.tree().paused = false


static func _photo() -> PhotoMode:
	for n: Node in w().find_children("*", "", true, false):
		if n is PhotoMode:
			return n
	return null


func _buy() -> void:
	rich()
	var so: SliceOrbit = Main.so
	var fleet := so.w.get("fleet") as SphereFleet
	Economy.buy_upgrade("scoop_speed", 1)
	Main.snap("bought an upgrade, same frame")
	var hub := so.w.get("hub") as Hub
	print("%s base level %d -> %s" % [Main.TAG, hub.level, str(hub.upgrade())])
	Main.snap("base level paid, same frame")
	await _s(0.8)
	Main.snap("base level going up")
	var bay: BotBay = BotBay.of(so.w, BotBay.HOME)
	print("%s order: %s" % [Main.TAG, str(fleet.start_order(bay, "haulbug") if bay else "no bay")])
	Main.snap("robot ordered, same frame")
	await _s(3.0)
	Main.snap("robot half built")
	print("%s built: %s" % [Main.TAG, str(fleet.build("scoopie", bay.build_point() if bay else Vector3.ZERO))])
	Main.snap("robot rolls out, same frame")
	var yard: FarYard = null
	for n: Node in so.w.find_children("*", "", true, false):
		if n is FarYard:
			yard = n
	if yard != null:
		for i: int in range(1, so.sites.sm.sites.size()):
			for id: String in ["bin", "bench", "bot_bay", "locker"]:
				if not FarYard.is_built(i, id) and yard.build(i, id):
					Main.snap("far base %d built %s, same frame" % [i, id])
					return


func _cubes(n: int) -> Array[JunkCube]:
	var out: Array[JunkCube] = []
	for i: int in n:
		var c: JunkCube = JunkCube.create(BigNum.from_float(100.0 + i), {"fill": 0.9, "volume": 12.0, "dominant": "metal"})
		w().call("add_cube", c)
		out.append(c)
	return out


func _carry() -> void:
	for c: JunkCube in _cubes(3):
		lumi().pick_up(c)
	await _f(3)
	Main.snap("three bales picked up, still flying to the arms")
	await _s(2.0)
	Main.snap("carrying three bales")
	lumi().compartment.add("metal", 5.0)
	Main.snap("carrying, junk in the chest")
	for i: int in 2:
		lumi().place_top_cube()
		await _f(2)
	Main.snap("putting bales down")


func _heap() -> void:
	var f: SphereField = Main.so.globe.field
	var at: int = f.hex_at_exact(lumi().global_position)
	var best: int = -1
	for c: int in Main.so.globe.grid.cells_within(Main.so.globe.grid.centers[at], 180.0):
		if not f.is_water(c) and not f.is_clean(c) and (best < 0 or f.removed_fraction(c) < f.removed_fraction(best)):
			best = c
	if best < 0:
		return
	put(best, 5.0)
	await _s(2.5)
	Main.snap("on top of a heap (%.2f m)" % Main.so.globe.surface.altitude(lumi().global_position))


func _lake() -> void:
	var f: SphereField = Main.so.globe.field
	var near: int = -1
	var d: float = 1.0e9
	for c: int in Main.so.globe.grid.cell_count():
		if f.is_water(c):
			var m: float = Main.so.globe.grid.centers[c].distance_squared_to(lumi().global_position.normalized())
			if m < d:
				d = m
				near = c
	if near < 0:
		return
	put(near)
	await _s(1.0)
	Main.snap("in the water")


func _jump() -> void:
	put(Main.so.globe.start_cell(), 0.0)
	await _s(0.5)
	put(Main.so.globe.start_cell(), 2.0)
	await _f(2)
	Main.snap("in the air")
	await _s(1.0)


func _sled() -> void:
	GameState.upgrades[HoverSled.UPGRADE_ID] = 3
	var sled: HoverSled = Main.so.sites.sled
	sled.mount()
	await _s(1.0)
	Main.snap("on the sled")
	await _lake()
	Main.snap("on the sled over a lake")
	put(Main.so.globe.start_cell())
	await _s(0.5)
	sled.dismount()
	await _s(0.5)
	put(Main.so.globe.grid.cells_within(Main.so.globe.grid.centers[Main.so.globe.start_cell()], 150.0)[-1])
	await _s(0.5)
	var call_: SledCall = Main.so.sites.get_node("SledCall") as SledCall
	call_.call_to_lumi()
	await _s(0.6)
	Main.snap("the sled is on its way")
	await _s(6.0)


## Bales on the belt, in the recycler and in the scale, at eight moments.
func _belt() -> void:
	var st: Stations = w().get("stations") as Stations
	if st == null or st.conveyor == null:
		print("%s no belt here" % Main.TAG)
		return
	var at: Vector3 = st.to_global(st.conveyor.hopper_pos()) + st.global_basis.y * 0.8
	for c: JunkCube in _cubes(4):
		c.global_position = at
		at += st.global_basis.y * 0.8
	for i: int in 8:
		await _s(0.7)
		Main.snap("bales on the belt %d" % i)


func _hop() -> void:
	rich()
	var so: SliceOrbit = Main.so
	var to: int = 1 if so.sites.sm.nearest != 1 else 0
	GameState.orbit["rocket_owned"] = true
	so.sites.hop_to(to)
	for i: int in 40:
		if i in [0, 1, 4, 8, 16, 30]:
			Main.snap("flight to base %d, %d s in" % [to, i])
		if not so.sites.hop.flying and i > 0:
			break
		await _s(1.0)
	await _quiet()
	Main.snap("just landed at base %d" % to)


func _vision() -> void:
	for v: Dictionary in VisionTvs.cfg().get("visions", []):
		if VisionPlayer.open(w(), str(v["id"])) != null:
			await _s(3.0)
			Main.snap("watching %s" % str(v["id"]))
			return


## To another planet and back: the same things as before the flight.
func _planet() -> void:
	var from: int = Homeward.current_planet()
	var to: int = from - 1 if from > 0 else 1
	Main.snap("before the flight to planet %d" % to)
	for k: int in [to, from]:
		var old: SliceOrbit = Main.so
		old.sites.launch_planet(Homeward.PLANET_BASE - k)
		for i: int in 200:
			await _s(1.0)
			if i in [2, 8]:
				Main.snap("launch to planet %d, %d s in" % [k, i])
			if Main.so != old and Main.ready():
				break
		Main.snap("coming in to planet %d" % k)
		await _quiet()
		await _s(3.0)
		Main.snap("landed on planet %d" % k)


func _ending() -> void:
	Homecoming.play_now(w())
	for i: int in 14:
		await _s(4.0)
		Main.snap("homecoming, %d s in" % (i * 4 + 4))


## The story brought to step `id` and its film started by `go`; saves on the way and after.
func _film(id: String, node: String, go: String) -> void:
	var steps: Objectives = w().get("objectives") as Objectives
	for i: int in steps.chain.size():
		if str((steps.chain[i] as Dictionary).get("id", "")) == id:
			steps.step = i
	var n: Node = null
	for c: Node in w().find_children("*", "", true, false):
		if c.name == node or (c.get_script() != null and (c.get_script() as Script).get_global_name() == node):
			n = c
	if n == null:
		print("%s no %s here" % [Main.TAG, node])
		return
	await _s(2.5)  # it looks for its tower once a second
	n.call(go)
	for i: int in 5:
		await _s(4.0)
		Main.snap("%s, %d s in" % [id, i * 4 + 4])
	await _quiet()
	Main.snap("%s over" % id)


func _switch() -> void:
	await _film(OchreLampSwitch.STEP, "OchreLampSwitch", "throw_switch")


func _answer() -> void:
	await _film("tw_answer", "HarbourAnswer", "answer")


func _finish() -> void:
	for i: int in 14:
		await _s(3.0)
		Main.snap("planet's finish, %d s in" % (i * 3 + 3))
