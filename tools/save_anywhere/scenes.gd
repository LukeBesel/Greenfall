extends RefCounted
## The scripted moments of tools/save_anywhere/save_anywhere.gd (--save-anywhere=scenes): each scene
## brings the game to one, and takes a save there. STAGED: the money is given and Lumi is set down.
## --sa-only=a,b picks scenes by name; "switch" (Ochre), "answer" (Tidewell), "bridge" (Verdance), "finish" (with
## --planet-restore=5), "planet" (a flight to another planet and back) and "ending" are only played
## when named.

const Main := preload("res://tools/save_anywhere/save_anywhere.gd")
const SCENES: Array[String] = ["screens", "buy", "carry", "heap", "lake", "jump", "sled", "belt", "hop", "vision", "inside"]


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


## On the highest trash pile near Lumi, on its slope, and in the middle of it.
func _heap() -> void:
	var g: OrbitPlanet = Main.so.globe
	await _to_piles()
	var top: TrashPiles.Pile = null
	for p: TrashPiles.Pile in g.field.all_piles:
		if p != null and not g.field.piles_of(p.cell).is_empty() and p in g.field.piles_of(p.cell) and (top == null or p.top > top.top) \
				and g.grid.centers[p.cell].distance_to(lumi().global_position.normalized()) * 1500.0 < 160.0:
			top = p
	if top == null:
		print("%s no pile here" % Main.TAG)
		return
	var c: Vector3 = g.field.pile_transform(top.cell, top.shape).origin
	var up: Vector3 = c.normalized()
	for e: Array in [["top", up * (top.top + 0.8)], ["slope", up * (top.top + 0.8) + up.cross(Vector3.RIGHT).normalized() * top.reach * 0.5], ["middle", up * 0.1]]:
		lumi().place_on_sphere(c + (e[1] as Vector3), lumi().forward(), true)
		await _s(0.3 if e[0] == "middle" else 2.0)
		var alt: float = g.surface.altitude(lumi().global_position)
		Main.snap("on a pile of %.1f m, %s (he stands %.2f m high)" % [top.top, e[0], alt])


## Lumi to the nearest dirty ground, so that its piles are built.
func _to_piles() -> void:
	var g: OrbitPlanet = Main.so.globe
	var best: int = -1
	var d: float = 1.0e9
	for c: int in g.grid.cell_count():
		if not g.field.is_water(c) and not g.field.is_clean(c):
			var m: float = g.grid.centers[c].distance_squared_to(lumi().global_position.normalized())
			if m < d:
				d = m
				best = c
	if best >= 0:
		put(best, 3.0)
		await _s(5.0)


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
	var before: Dictionary = Main.Books.live(Main.so)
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
	for d: String in Main.Books.differs(before, Main.Books.live(Main.so)):
		print("%s   there and back: %s" % [Main.TAG, d])


func _ending() -> void:
	Homecoming.play_now(w())
	for i: int in 14:
		await _s(4.0)
		Main.snap("homecoming, %d s in" % (i * 4 + 4))
	for i: int in 120:
		if CreditsRoll.playing > 0:
			await _s(3.0)
			Main.snap("the credits roll")
			return
		await _s(1.0)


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


## Lumi set down where he should not be able to stand: in the middle of the yard's machines and of
## the base, under the ground, and on the smallest dry spot in a lake.
func _inside() -> void:
	var g: OrbitPlanet = Main.so.globe
	var spots: Dictionary = {}
	var yard: Node3D = g.site_manager.prefab(0)
	if yard != null:
		for b: Node in yard.find_children("*", "StaticBody3D", true, false):
			var at: Vector3 = g.terrain.ground((b as Node3D).global_position.normalized())
			if spots.size() < 6 and at.distance_to(yard.global_position) < 16.0 and at.distance_to(yard.global_position) > 1.0 \
					and Main.so.in_machine(lumi(), Transform3D(lumi().global_basis, at)):
				spots["inside %s" % str(b.get_parent().name)] = at
	spots["2 m under the ground"] = lumi().global_position - lumi().global_position.normalized() * 2.0
	var best: int = -1
	var least: int = 7
	for c: int in g.grid.cell_count():
		if g.field.is_water(c):
			continue
		var dry: int = 0
		for n: int in g.grid.cells_within(g.grid.centers[c], 24.0):
			dry += 0 if g.field.is_water(n) else 1
		if dry < least:
			least = dry
			best = c
	if best >= 0 and least < 4:
		spots["on an islet"] = g.terrain.ground(g.grid.centers[best])
	for k: String in spots:
		lumi().place_on_sphere(spots[k], lumi().forward(), true)
		await _f(2)
		Main.snap(k)
		await _s(0.5)


## Bellford's bridge: repaired in this frame with Lumi at its controls, then Lumi on the deck.
func _bridge() -> void:
	if not Bellford.active() or Bellford.inst.bridge == null:
		print("%s no bridge here" % Main.TAG)
		return
	var br: BellfordBridge = Bellford.inst.bridge
	lumi().place_on_sphere(Bellford.repair_spot(), lumi().forward())
	await _s(0.5)
	if not Bellford.bridge_fixed():
		Bellford.inst._fix(false)
	Main.snap("the bridge repaired, same frame")
	lumi().place_on_sphere(br.to_global(Vector3(br.length * 0.5, br.deck_h(br.length * 0.5) + 0.3, 0.0)), lumi().forward(), true)
	await _s(0.4)
	Main.snap("in the middle of the bridge (%s)" % ("on deck" if br.on_deck(lumi().global_position) else "beside it"))
