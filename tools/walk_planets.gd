class_name WalkPlanets
extends RefCounted
## [planets] The trip between planets played the way a player does it, with real input (E at the
## rocket, clicks on the real buttons, arrow keys on the system map), on the real globes:
##   Verdance below 25%: the rocket's list has no "Other planets"; the drive names the gate.
##   Verdance at 25%: WREN's leave line plays (the exit beat), the list offers Other planets, the
##     system map comes up on Ochre, a click builds the drive (price in cubes), a click launches.
##   Ochre: a new world, its money is Glass, the starter crew stands in the globe crew (saved,
##     working), the card has a step, Lumi can move; Verdance's save is on disk.
##   Back: the arrow keys pick Verdance on the map, a click launches; on Verdance the money is
##     Cubes again, the drive and the 25% are kept, the crew left there is still there and its
##     away work was paid with one line; quit to the title and Continue keep all of it.
## --walk-planets[=S] (after S s, default 8) on `--fresh --orbit --no-intro --save-dir=NAME`:
## [walk-planets] lines, exit 1 on a failure. tools/check_exit.sh runs it.
## --walk-planets-film=/abs/PREFIX (a rendered run, --fixed-fps 15): saves PREFIX_00001.jpg... frames of
## the moments a player sees (the map, the lift-off, the landing on Ochre, the flight home), for clips.
## --walk-planets-all: after Verdance, on through every planet (Ochre, Tidewell with its Mk VI drive,
## Rime, Anvil), each landing checked (money, crew, card, input, the planets left saved at 25%).
## How the start state is made (dev): the rocket built and owned, a small crew, the HUD % held at
## 20% then 26% (Homeward.hud_override: the gate reads the HUD %, which real cleaning moves too
## slowly for a check; the pacing runs prove the %), and the drive's price given.

const TAG: String = "[walk-planets]"
const CREW: Array[String] = ["scoopie", "scoopie", "haulbug"]
const MONEY: Array[String] = ["Cubes", "Glass", "Salt", "Ice", "Ingots"]  # data/currencies.json "local", by planet

static var _live: bool = false
static var _reborn: SliceOrbit = null
static var _fails: Array[String] = []
static var _toasts: Array[String] = []
static var _left_pct: float = 0.0  # Verdance's own cleaned share in its save when Lumi left
static var _film_on: bool = false
static var _film_n: int = 0
static var _film_skip: int = 0


static func run_dev(so: SliceOrbit) -> void:
	if _live:  # a new world (another planet, or Continue) built its slice: the walk picks it up
		_reborn = so
		return
	_live = true
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-planets", 8.0)).timeout
	await _ready(so)
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
	var crew_home: int = await _leave_verdance(so)
	if DevHooks.has("walk-planets-all"):
		await _tour(tree)
		_end(tree)
		return
	var och: SliceOrbit = await _next_world(tree, "Ochre")
	if och != null:
		await _on_ochre(och)
		var home: SliceOrbit = await _next_world(tree, "Verdance")
		if home != null:
			await _back_home(home, crew_home)
	_end(tree)


static func _end(tree: SceneTree) -> void:
	Homeward.hud_override = -1.0
	_fails.append_array(WalkTravel._fails)  # what the shared click helper found (a button out of view)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if _fails.is_empty() else 1)


# --- Verdance ---------------------------------------------------------------------------------

static func _leave_verdance(so: SliceOrbit) -> int:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var os_: OrbitSites = so.sites
	_check(Homeward.current_planet() == 0 and Currencies.local_name() == tr_("Cubes"), "a new game starts on Verdance, money Cubes ('%s')" % Currencies.local_name())
	# The rocket built and owned, the bench fixed, the tutorial done (a player at this point has all three).
	YardBuilds.mark_built("shuttle")
	YardBuilds.state()["bench"] = true
	GameState.orbit["rocket_owned"] = true
	GameState.flags["shuttle_plans"] = true
	GameState.flags["map_seen"] = true
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var fl: Variant = w.get("fleet")
	if fl is SphereFleet:
		for t: String in CREW:
			(fl as SphereFleet).spawn_kit(t, "")
	var crew: int = (fl as Fleet).robot_total() if fl is Fleet else 0
	_check(crew >= CREW.size(), "a crew of %d works on Verdance" % crew)
	# 1. Below 25%: no way off the planet yet, and the drive says what to do.
	Homeward.hud_override = 0.2
	await _wait(tree, 1.0)
	_check(not Homeward.system_open(), "at 20% the system stays shut")
	var why: String = Homeward.drive_blocker()
	_check("25%" in why and "Verdance" in why, "the drive names the gate: '%s'" % why)
	await _open_rocket(so)
	_check(os_.picker.is_open and _find_button(os_.picker, tr_("Other planets")) == null, "the rocket's list has no Other planets at 20%")
	await _tap(tree, "ui_cancel")
	await _frames(tree, 4)
	# 2. 25%: the exit beat (WREN's leave line), then the list offers Other planets.
	Homeward.hud_override = 0.26
	for k: int in 40:
		if Homeward.beat_done(StoryArc.exit_beat(0)):
			break
		await _wait(tree, 0.5)
	_check(Homeward.beat_done(StoryArc.exit_beat(0)), "at 25% the leave beat plays")
	_check(Homeward.stored_pct(0) >= 0.25, "Verdance's 25%% is stored in the profile (%.2f)" % Homeward.stored_pct(0))
	var dc: Dictionary = Homeward.next_drive().get("cost", {})
	_set_money(float(dc.get("cubes", 0)) + 5000.0, float(dc.get("parts", 0)) + 20.0)
	await _wait(tree, 1.0)
	_film(true)
	await _open_rocket(so)
	var other: Button = _find_button(os_.picker, tr_("Other planets"))
	_check(other != null, "at 25% the rocket's list offers Other planets")
	if other == null:
		return crew
	await _click(tree, other)
	await _wait(tree, 1.5)
	var sm_: SystemMap = _map(w)
	_check(sm_ != null and sm_.is_open and sm_.selected == 1, "the system map comes up on Ochre (%s)" % (Homeward.planet_name(sm_.selected) if sm_ else "no map"))
	if sm_ == null:
		return crew
	var db: Button = _find_button(sm_, tr_("Build the drive"))
	_check(db != null and not db.disabled, "Build the drive shows, ready")
	if db:
		await _click(tree, db)
		await _wait(tree, 0.8)
	_check(Homeward.drive() >= 5, "a click builds the drive (Mk %d)" % Homeward.drive())
	_check(GameState.get_currency("cubes").to_float() < 10000.0, "the drive took its price in cubes")
	var go: Button = _launch_button(sm_)
	_check(go != null and not go.disabled, "Launch to Ochre is on")
	if go == null:
		return crew
	_reborn = null
	await _click(tree, go)
	Homeward.hud_override = -1.0  # the save on take-off is written; Ochre reads its own HUD %
	_left_pct = Homeward.hud_fraction(false)
	await tree.create_timer(9.0, true, false, false).timeout  # the lift-off, on film
	_film(false)
	return crew


# --- Ochre ------------------------------------------------------------------------------------

static func _on_ochre(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	_check(Homeward.current_planet() == 1, "landed on %s" % Homeward.planet_name(Homeward.current_planet()))
	_check(Currencies.local_name() == tr_("Glass") and Currencies.short_name("cubes") == tr_("GLASS"), "Ochre's money is Glass ('%s')" % Currencies.local_name())
	_check(GameState.get_currency("cubes").to_float() < 1.0e5, "Verdance's money stayed home (%.0f here, the arrival kit's)" % GameState.get_currency("cubes").to_float())
	var fl: Variant = w.get("fleet")
	var n: int = (fl as Fleet).robot_total() if fl is Fleet else 0
	var kit: int = (Homeward.arrival_kit(1).get("robots", []) as Array).size()
	_check(fl is SphereFleet and n >= kit, "the starter crew is in the globe crew (%d of %d)" % [n, kit])
	_check(_save_on_disk(0), "Verdance's save is on disk")
	var ob: Objectives = w.get("objectives") as Objectives
	_check(ob != null and ob.revealed and not ob.current().is_empty(), "the card has a step at once, no crash briefing ('%s')" % (ob.texts(ob.current())[0] if ob and not ob.current().is_empty() else ""))
	var p: Patch = w.get("patch") as Patch
	_check(p != null and (p.input as PlayerInput).enabled, "Lumi can move")
	await _close_docs(so)
	# Play a while (more than the away minimum) so Verdance's crew earns something.
	Engine.time_scale = 4.0
	await tree.create_timer(45.0 * 4.0, true, false, false).timeout
	Engine.time_scale = 1.0
	var est: float = Homeward.clean_share(0)
	_check(est >= Homeward.stored_pct(0) - 0.0001 and Homeward.planet_clean(0) >= _left_pct - 0.0001,
		"the map's Verdance %% holds while away (%.3f, cleaned share %.4f, %.4f on leaving)" % [est, Homeward.planet_clean(0), _left_pct])
	print("%s   Verdance on the map %.3f while on Ochre" % [TAG, est])
	# Fly back: E at the rocket, Other planets, the arrow keys to Verdance, Launch.
	_film(true)
	await _open_rocket(so)
	var other: Button = _find_button(so.sites.picker, tr_("Other planets"))
	_check(other != null, "Ochre's rocket list offers Other planets")
	if other == null:
		return
	await _click(tree, other)
	await _wait(tree, 1.5)
	var sm_: SystemMap = _map(w)
	if sm_ == null or not sm_.is_open:
		_check(false, "the system map opens on Ochre")
		return
	for k: int in 6:
		if sm_.selected == 0:
			break
		await _tap(tree, "ui_left" if sm_.selected > 0 else "ui_right")
		await _frames(tree, 4)
	_check(sm_.selected == 0, "the arrow keys pick Verdance (%s)" % Homeward.planet_name(sm_.selected))
	var go: Button = _launch_button(sm_)
	_check(go != null and not go.disabled, "Launch to Verdance is on")
	if go == null:
		return
	_reborn = null
	await _click(tree, go)
	await tree.create_timer(9.0, true, false, false).timeout
	_film(false)


# --- Home again -------------------------------------------------------------------------------

static func _back_home(so: SliceOrbit, crew_home: int) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	_check(Homeward.current_planet() == 0, "home on Verdance")
	_check(Currencies.local_name() == tr_("Cubes"), "the money is Cubes again")
	_check(Homeward.drive() >= 5 and Homeward.stored_pct(0) >= 0.25, "the drive and Verdance's 25%% are kept")
	var fl: Variant = w.get("fleet")
	var n: int = (fl as Fleet).robot_total() if fl is Fleet else 0
	_check(n >= crew_home, "the crew left on Verdance is still there (%d of %d)" % [n, crew_home])
	_check(_save_on_disk(1), "Ochre's save is on disk")
	for k: int in 20:
		if _said("while we were away"):
			break
		await _wait(tree, 0.5)
	_check(_said("while we were away"), "one line says what the robots did: '%s'" % _quote("while we were away"))
	var lines: int = 0
	for t: String in _toasts:
		if "while we were away" in t.to_lower():
			lines += 1
	_check(lines == 1, "said once (%d)" % lines)
	var so2: SliceOrbit = await _reload(so)
	if so2 == null:
		return
	_check(Homeward.current_planet() == 0 and Homeward.drive() >= 5 and Homeward.world_of(1) >= 0, "after Continue: Verdance, the drive, Ochre visited")
	var n2: int = (so2.w.get("fleet") as Fleet).robot_total() if so2.w.get("fleet") is Fleet else 0
	_check(n2 >= crew_home, "after Continue the crew is there (%d)" % n2)


# --- The whole system (--walk-planets-all) ----------------------------------------------------

## On from Ochre through every planet, the way a player goes: Ochre at 25% opens Tidewell (the same
## drive reaches it), Tidewell at 25% builds the Mk VI drive and opens Rime, Rime at 25% opens
## Anvil. Every landing is checked the same way; on Anvil the Homeward drive stays shut while the
## other planets are only a quarter clean (the real ending wants all five clean).
static func _tour(tree: SceneTree) -> void:
	var n: int = Homeward.planets().size()
	for k: int in range(1, n):
		var so: SliceOrbit = await _next_world(tree, Homeward.planet_name(k))
		if so == null:
			return
		await _land(so, k)
		if k + 1 >= n:
			await _last(so, k)
			return
		if not await _fly_on(so, k, k + 1):
			return


## A landing on planet k (k > 0): its own money and arrival kit, its crew, a step on the card,
## Lumi free to move, every planet left behind saved and at its quarter or more.
static func _land(so: SliceOrbit, k: int) -> void:
	var w: Node = so.w
	var pn: String = Homeward.planet_name(k)
	_check(Homeward.current_planet() == k, "landed on %s (%s)" % [pn, Homeward.planet_name(Homeward.current_planet())])
	var want: String = tr_(MONEY[k]) if k < MONEY.size() else ""
	_check(Currencies.local_name() == want, "%s's money is %s ('%s')" % [pn, want, Currencies.local_name()])
	_check(GameState.get_currency("cubes").to_float() < 1.0e5, "%s starts on its own arrival money (%.0f)" % [pn, GameState.get_currency("cubes").to_float()])
	var fl: Variant = w.get("fleet")
	var n: int = (fl as Fleet).robot_total() if fl is Fleet else 0
	var kit: int = (Homeward.arrival_kit(k).get("robots", []) as Array).size()
	_check(fl is SphereFleet and n >= kit, "%s: the starter crew is in the globe crew (%d of %d)" % [pn, n, kit])
	for j: int in k:
		_check(_save_on_disk(j) and Homeward.clean_share(j) >= Homeward.leave_pct(j) - 0.0001,
			"%s: %s's save is kept at %.0f%% or more (%.3f)" % [pn, Homeward.planet_name(j), Homeward.leave_pct(j) * 100.0, Homeward.clean_share(j)])
	var ob: Objectives = w.get("objectives") as Objectives
	var step: String = ob.texts(ob.current())[0] if ob and not ob.current().is_empty() else ""
	_check(ob != null and ob.revealed and step != "", "%s: the card has a step at once ('%s')" % [pn, step])
	var p: Patch = w.get("patch") as Patch
	_check(p != null and (p.input as PlayerInput).enabled, "%s: Lumi can move" % pn)
	_check(bool(GameState.flags.get("wren_briefed", false)), "%s: WREN's Verdance briefing is not replayed" % pn)
	await _close_docs(so)
	var hud: float = Homeward.hud_fraction(false)
	_check(hud < Homeward.leave_pct(k) or Homeward.leave_pct(k) <= 0.0, "%s starts below its gate (HUD %.3f)" % [pn, hud])
	print("%s   %s: HUD %.3f, money %s %.0f, crew %d, card '%s'" % [TAG, pn, hud, Currencies.local_name(), GameState.get_currency("cubes").to_float(), n, step])


## Planet k to planet `to`: shut below the gate, open at it (the exit beat, the drive if the next
## planet needs a better one, bought on the map with this planet's money), then the real Launch.
static func _fly_on(so: SliceOrbit, k: int, to: int) -> bool:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var pn: String = Homeward.planet_name(k)
	var tn: String = Homeward.planet_name(to)
	Homeward.hud_override = maxf(Homeward.leave_pct(k) - 0.05, 0.0)
	await _wait(tree, 1.0)
	_check(SystemMap.launch_blocker(w, to) != "", "%s below its gate: %s stays shut ('%s')" % [pn, tn, SystemMap.launch_blocker(w, to)])
	Homeward.hud_override = Homeward.leave_pct(k) + 0.01
	for i: int in 40:
		if Homeward.beat_done(StoryArc.exit_beat(k)):
			break
		await _wait(tree, 0.5)
	_check(Homeward.beat_done(StoryArc.exit_beat(k)), "%s at its gate: the leave beat plays" % pn)
	_check(Homeward.stored_pct(k) >= Homeward.leave_pct(k), "%s's quarter is stored (%.2f)" % [pn, Homeward.stored_pct(k)])
	var need: bool = Homeward.drive() < int(Homeward.planet_def(to).get("nav", 0))
	if need:
		var dc: Dictionary = Homeward.next_drive().get("cost", {})
		_set_money(float(dc.get("cubes", 0)) + 5000.0, float(dc.get("parts", 0)) + 20.0)
		await _wait(tree, 1.0)
	await _open_rocket(so)
	var other: Button = _find_button(so.sites.picker, tr_("Other planets"))
	_check(other != null, "%s's rocket list offers Other planets" % pn)
	if other == null:
		return false
	await _click(tree, other)
	await _wait(tree, 1.5)
	var sm_: SystemMap = _map(w)
	if sm_ == null or not sm_.is_open:
		_check(false, "the system map opens on %s" % pn)
		return false
	for i: int in 8:
		if sm_.selected == to:
			break
		await _tap(tree, "ui_right" if sm_.selected < to else "ui_left")
		await _frames(tree, 4)
	_check(sm_.selected == to, "the arrow keys pick %s (%s)" % [tn, Homeward.planet_name(sm_.selected)])
	if need:
		var before: int = Homeward.drive()
		var db: Button = _find_button(sm_, tr_("Build the drive"))
		_check(db != null and not db.disabled, "%s: Build the drive shows, ready, for %s" % [pn, tn])
		if db:
			await _click(tree, db)
			await _wait(tree, 0.8)
		_check(Homeward.drive() > before, "%s: a click builds the next drive (Mk %d)" % [pn, Homeward.drive()])
		_check(GameState.get_currency("cubes").to_float() < 10000.0, "%s: the drive took its price in %s" % [pn, Currencies.local_name()])
	var go: Button = _launch_button(sm_)
	_check(go != null and not go.disabled, "Launch to %s is on" % tn)
	if go == null:
		return false
	_reborn = null
	await _click(tree, go)
	Homeward.hud_override = -1.0
	await tree.create_timer(9.0, true, false, false).timeout
	return true


## The last planet: no gate onward, and the Homeward drive stays shut while the other planets are
## only a quarter clean, even with this one fully clean (the real ending wants all five).
static func _last(so: SliceOrbit, k: int) -> void:
	var pn: String = Homeward.planet_name(k)
	_check(Homeward.leave_pct(k) <= 0.0, "%s is the last planet: no leave gate" % pn)
	Homeward.hud_override = 1.0
	await _wait(so.w.get_tree(), 2.0)
	var nd: Dictionary = Homeward.next_drive()
	var why: String = Homeward.drive_blocker()
	_check(not nd.is_empty() and why != "" and Homeward.system_pct() < 0.9999,
		"%s clean, the rest at a quarter: %s stays shut (system %.0f%%, '%s')" % [pn, str(nd.get("name", "")), Homeward.system_pct() * 100.0, why])
	Homeward.hud_override = -1.0


# --- Steps ------------------------------------------------------------------------------------

## A planet's arrival document (the closure notice and the like) pauses play until it is closed:
## Esc closes it, as a player does, and play goes on.
static func _close_docs(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var closed: int = 0
	for i: int in 16:
		if w.has_method("any_modal_open") and bool(w.call("any_modal_open")):
			await _tap(tree, "ui_cancel")
			await _frames(tree, 6)
			closed += 1
		else:
			await tree.create_timer(0.5, true, false, true).timeout
	var still: bool = w.has_method("any_modal_open") and bool(w.call("any_modal_open"))
	_check(not still, "%s: what opened on landing closes with Esc (%d closed), play goes on" % [Homeward.planet_name(Homeward.current_planet()), closed])

## Waits for the next world's slice (another planet, or Continue) and for it to be ready.
static func _next_world(tree: SceneTree, what: String) -> SliceOrbit:
	for k: int in 1200:
		if _reborn != null and is_instance_valid(_reborn.w):
			break
		await tree.create_timer(0.5).timeout
	_film(true)  # the landing
	_check(_reborn != null, "%s's world is built" % what)
	if _reborn == null:
		return null
	var so: SliceOrbit = _reborn
	await _ready(so)
	await tree.create_timer(6.0).timeout  # the landing and its first lines
	await tree.create_timer(4.0, true, false, false).timeout
	_film(false)
	return so


static func _ready(so: SliceOrbit) -> void:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	for k: int in 600:
		if not bool(w.get("building")) and w.get("objectives") != null and so.sites != null and so.sites.purpose != null and w.get("patch") != null:
			break
		await tree.create_timer(0.5).timeout
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()


## The pause key, a click on Quit, the title, a click on Continue: the world as the save holds it.
static func _reload(so: SliceOrbit) -> SliceOrbit:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	DevHooks.args.erase("fresh")
	DevHooks.args["menu"] = "1"
	_reborn = null
	await _wait(tree, 1.0)
	await _tap(tree, "pause")
	await tree.create_timer(0.5).timeout
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	var quit: Button = _find_button(pm, tr_("Quit"))
	_check(pm != null and pm.is_open and quit != null, "the pause key opens the pause menu with Quit")
	if quit == null:
		return null
	await _click(tree, quit)
	var menu: Node = null
	for k: int in 240:
		var cs: Node = tree.current_scene
		if cs and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_continue") != null and (cs.get("_continue") as Button).is_visible_in_tree():
			menu = cs
			break
		await tree.create_timer(0.5).timeout
	_check(menu != null, "back at the title with Continue")
	if menu == null:
		return null
	await tree.create_timer(1.5).timeout
	await _click(tree, menu.get("_continue") as Button)
	DevHooks.args.erase("menu")
	return await _next_world(tree, "Continue")


static func _open_rocket(so: SliceOrbit) -> void:
	var os_: OrbitSites = so.sites
	var p: Patch = so.w.get("patch") as Patch
	var xf: Transform3D = os_.sm.pad_xf(os_.rocket_site())
	var ia: Interactables = so.w.get("interactables") as Interactables
	for off: Vector3 in [Vector3(4.5, 0, 3.0), Vector3(-4.5, 0, 3.0), Vector3(4.5, 0, -3.0), Vector3(-4.5, 0, -3.0)]:
		_stand(so, p, xf * off, xf.origin)
		await _frames(so.w.get_tree(), 6)
		if ia == null or ia.prompt(p.global_position) == os_.rocket_prompt():
			break
	await _tap(so.w.get_tree(), "interact")
	await _frames(so.w.get_tree(), 6)
	_check(os_.picker.is_open, "E at the rocket opens its list")


static func _map(w: Node) -> SystemMap:
	var hd: HomewardDirector = HomewardDirector.of(w)
	if hd and hd.map:
		return hd.map
	return SystemMap.shared(w)


## The selected planet's Launch button (not "Launch home").
static func _launch_button(root: Node) -> Button:
	for b: Node in root.find_children("*", "Button", true, false):
		if (b as Button).text == tr_("Launch") and (b as Button).is_visible_in_tree():
			return b as Button
	return null


static func _save_on_disk(k: int) -> bool:
	var wi: int = Homeward.world_of(k)
	if wi < 0:
		return false
	var slot: int = int((CradleMode.worlds()[wi] as Dictionary).get("slot", -1))
	return slot >= 0 and SaveManager.has_save(slot)


static func _set_money(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(maxf(cubes, 0.0))
	GameState.currencies["parts"] = BigNum.from_float(maxf(parts, 0.0))
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])


static func tr_(s: String) -> String:
	return TranslationServer.translate(s)


static func _said(t: String) -> bool:
	for s: String in _toasts:
		if t.to_lower() in s.to_lower():
			return true
	return false


static func _quote(t: String) -> String:
	for s: String in _toasts:
		if t.to_lower() in s.to_lower():
			return s
	return "nothing said"


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


# --- Film (--walk-planets-film) ----------------------------------------------------------------

static func _film(on: bool) -> void:
	if not DevHooks.has("walk-planets-film"):
		return
	if not RenderingServer.frame_post_draw.is_connected(_grab):
		RenderingServer.frame_post_draw.connect(_grab)
	_film_on = on


## Films for `s` game seconds.
static func _film_for(tree: SceneTree, s: float) -> void:
	_film(true)
	await tree.create_timer(s, true, false, false).timeout
	_film(false)


static func _grab() -> void:
	if not _film_on:
		return
	_film_skip += 1
	if _film_skip % 2 != 0:  # every other frame: 7.5 a second of a 15 fps run
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var img: Image = tree.root.get_texture().get_image()
	if img == null or img.is_empty():
		return
	_film_n += 1
	var path: String = "%s_%05d.jpg" % [DevHooks.get_s("walk-planets-film", "/tmp/walk_planets"), _film_n]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_jpg(path, 0.9)


# Input helpers: the walk travel's (real events through Input).
static func _wait(tree: SceneTree, s: float) -> void:
	await WalkTravel._wait(tree, s)


static func _frames(tree: SceneTree, n: int) -> void:
	await WalkTravel._frames(tree, n)


static func _tap(tree: SceneTree, action: String) -> void:
	await WalkTravel._tap(tree, action)


static func _click(tree: SceneTree, c: Control) -> void:
	await WalkTravel._click(tree, c)


static func _find_button(root: Node, text: String) -> Button:
	return WalkTravel._find_button(root, text)


static func _stand(so: SliceOrbit, p: Patch, pos: Vector3, look: Vector3) -> void:
	WalkTravel._stand(so, p, pos, look)
