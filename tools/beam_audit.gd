class_name BeamAudit
extends RefCounted
## Owner, 8 Dec: "Just make sure the mission indicator i think was purple works and points only when
## there is a mission and it brings you to where you need to be". The mission indicator is the
## objective card's purple beam (story/waypoint.gd, driven by story/objectives.gd). This audit puts
## a fresh globe game at every step of the whole game and checks two rules:
##   (a) the beam shows ONLY when the card names a mission with a place to go: none with no card,
##       none for a goal with no place, none while a menu / the map / the rocket's list / a flight /
##       the finale / the credits / the end card is up, never two beams at once;
##   (b) when it shows it stands where the player must go next, on ground Lumi can walk to
##       (TargetReach, as --target-reach), or on the rocket when that place is at another base;
##       and it moves on with the step (no stale target), also after a save and a reload.
## The steps: every story step of data/objectives.json (with the money / chest / bale states that
## change where they lead), the goal chain after it (data/goals.json, the goals data/homeward.json
## leaves shown), the far bases' own chains (fly, clean, build, outpost, wake), and the ending ("Go
## home" from a far base -> the rocket, at home -> the signal tower, the finale, the end card, and
## what the card says after it).
## How a step is set up: as tools/walk_travel.gd and tools/walk_home.gd do (the card set to the step,
## what the steps before it built marked built, the price given or taken away, Lumi stood by the pad).
## The expected place is written here from what the step asks of the player, not read from the code
## under test (only positions of things are read: the bench, the bin, the rocket, a landmark).
## Run: godot --headless --path . -- --fresh --orbit --no-intro --beam-audit --save-dir=NAME
## Prints [beam-audit] PASS/FAIL <step>: <target> lines and a summary; exit 1 on any FAIL.
## --beam-audit-noreload skips the three reloads; --beam-audit-only=story,goals,ending runs parts.

const TAG: String = "[beam-audit]"
const SETTLE_S: float = 0.9  # the card refreshes every 0.25 s; the beam fades in over 0.5 s
## The beam's shown point may move off a target that stands in a building or a collider
## (TargetReach.beacon_point) but must stay this close (m) to be "at" it.
const SHOWN_NEAR_M: float = 12.0

static var so: SliceOrbit
static var w: Node
static var tree: SceneTree
static var ob: Objectives
static var p: Patch
static var os_: OrbitSites
static var hp: HubPurpose
static var _fails: Array[String] = []
static var _passes: int = 0
static var _live: bool = false
static var _reborn: SliceOrbit = null
static var _spawn: Vector3 = Vector3.ZERO
static var _spawn_look: Vector3 = Vector3.ZERO


static func run_dev(p_so: SliceOrbit) -> void:
	if _live:  # a Continue built a new world: the audit already running picks it up (_reload)
		_reborn = p_so
		return
	_live = true
	_bind(p_so)
	await tree.create_timer(DevHooks.get_f("beam-audit", 6.0)).timeout
	if not await _wait_world():
		_check(false, "world", "the world never finished building")
		_end()
		return
	_spawn = p.global_position
	_spawn_look = _spawn + p.global_basis.z * -5.0
	var only: String = DevHooks.get_s("beam-audit-only", "")
	await _part_start()
	if only == "" or "story" in only:
		await _part_story()
	if only == "" or "goals" in only:
		await _part_goals()
	if only == "" or "ending" in only:
		await _part_ending()
	_end()


static func _bind(p_so: SliceOrbit) -> void:
	so = p_so
	w = so.w
	tree = w.get_tree()


static func _wait_world() -> bool:
	for k: int in 2400:
		if is_instance_valid(w) and not bool(w.get("building")) and w.get("objectives") != null and w.get("patch") != null \
				and w.get("hud") != null and so.sites != null and so.sites.purpose != null and so.hub_frame != null:
			break
		await tree.create_timer(0.5).timeout
	ob = w.get("objectives") as Objectives
	p = w.get("patch") as Patch
	os_ = so.sites
	hp = os_.purpose if os_ else null
	return ob != null and p != null and hp != null and not bool(w.get("building"))


static func _end() -> void:
	print("%s %d PASS, %d FAIL" % [TAG, _passes, _fails.size()])
	for f: String in _fails:
		print("%s   failed: %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL"])
	await tree.create_timer(1.0).timeout
	tree.quit(0 if _fails.is_empty() else 1)


static func _check(ok: bool, step: String, what: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails.append("%s: %s" % [step, what])
	print("%s %s %s: %s" % [TAG, "PASS" if ok else "FAIL", step, what])


# --- State helpers ---------------------------------------------------------------------------------

static func _wait(s: float) -> void:
	await tree.create_timer(s).timeout


static func _money(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(maxf(cubes, 0.0))
	GameState.currencies["parts"] = BigNum.from_float(maxf(parts, 0.0))
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])


static func _rich() -> void:
	_hold_broke = false
	_money(5.0e7, 5.0e5)


## Broke and kept broke: the robots at the bases sell bales all the time, and one sale between
## taking the money away and the verdict could pay a small price (as tools/walk_travel.gd _hold_short).
static var _hold_broke: bool = false
static var _hold_wired: bool = false


static func _broke() -> void:
	_hold_broke = true
	if not _hold_wired:
		_hold_wired = true
		EventBus.currency_changed.connect(func(_c: String, _a: Variant) -> void:
			if _hold_broke:
				GameState.currencies["cubes"] = BigNum.from_float(0.0)
				GameState.currencies["parts"] = BigNum.from_float(0.0))
	_money(0.0, 0.0)


static func _story(id: String) -> bool:
	var idx: int = ob.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find(id)
	if idx < 0:
		return false
	ob.step = idx
	ob.revealed = true
	GameState.flags["objective_step"] = idx
	ob.changed.emit(idx)
	return true


## The card on goal `id`: the story done, every goal before it done (as tools/walk_travel.gd).
static func _goal(id: String) -> void:
	ob.step = ob.chain.size()
	ob.revealed = true
	GameState.flags["objective_step"] = ob.step
	var g: Goals = ob.goals()
	var arr: Array = GameState.flags.get("goals_done", [])
	for i: int in g.chain.size():
		var gid: String = str(g.chain[i]["id"])
		if gid == id:
			break
		if not arr.has(gid):
			arr.append(gid)
	arr.erase(id)
	GameState.flags["goals_done"] = arr
	g.load_chain()
	ob.changed.emit(ob.step)


static func _stand(pos: Vector3, look: Vector3) -> void:
	var gp: Vector3 = so.globe.terrain.ground(pos.normalized())
	var up: Vector3 = gp.normalized()
	var fwd: Vector3 = look - gp
	fwd = (fwd - up * fwd.dot(up)).normalized()
	if fwd.length() < 0.5:
		fwd = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	p.place_on_sphere(gp, fwd)


## Lumi where a step starts at home: the spot the game put him on (the yard), chest empty, no bale.
static func _at_home_spot() -> void:
	_empty_hands()
	if hp.site == 0:
		_stand(_spawn, _spawn_look)


## Lumi by the pad of the base he is at.
static func _at_pad() -> void:
	_empty_hands()
	var xf: Transform3D = os_.sm.pad_xf(maxi(hp.site, 0))
	_stand(xf * Vector3(0.0, 0.0, 9.0), xf.origin)


static func _empty_hands() -> void:
	Pace.heavy_at = 0  # no "too heavy" pulse left over from the step before
	if p.compartment and not p.compartment.is_empty():
		p.compartment.take_all()
		EventBus.compartment_changed.emit(0.0, p.capacity())
	while not p.carried.is_empty():
		var c: JunkCube = p.pop_carried_cube()
		if c:
			c.queue_free()


static func _chest(frac: float) -> void:
	_empty_hands()
	p.compartment.add("plastic", p.capacity() * frac)
	EventBus.compartment_changed.emit(p.compartment.fill, p.capacity())


static func _carry_bale() -> void:
	_empty_hands()
	var info: Dictionary = Economy.evaluate_cube({"plastic": p.capacity() * 0.8}, p.capacity())
	var cube: JunkCube = JunkCube.create(info["value"], info)
	w.call("add_cube", cube)
	cube.global_position = p.global_position + p.up() * 1.5
	p.pick_up(cube)


static func _fly(to_site: int, on_land: Callable = Callable()) -> bool:
	if hp.site == to_site:
		return true
	GameState.orbit["rocket_owned"] = true
	var t0: int = Time.get_ticks_msec()
	var flight: Signal = os_.hop.hopped
	os_.hop_to(to_site)
	await _frames(3)
	# (a) no beam while the ship flies
	var seen: int = 0
	await _wait(0.75)  # the beam fades out over a third of a second once the card sees the flight
	for k: int in 4:
		await _wait(0.25)
		seen = maxi(seen, _beams())
	_check(seen == 0 and os_.hop.flying, "flight to %d" % to_site, "no beam while the rocket flies (beams %d, flying %s)" % [seen, os_.hop.flying])
	os_.hop.set("_skipped", true)
	for k: int in 480:
		if not os_.hop.flying:
			break
		await tree.process_frame
	if on_land.is_valid():
		on_land.call()
	for k: int in 240:  # the base's town builds after the landing
		if hp.site == to_site and not bool(w.get("building")):
			break
		await _wait(0.5)
	await _wait(2.0)
	var _unused: Signal = flight
	print("%s   flew to site %d in %.1f s (at site %d)" % [TAG, to_site, (Time.get_ticks_msec() - t0) / 1000.0, hp.site])
	return hp.site == to_site


static func _frames(n: int) -> void:
	for k: int in n:
		await tree.process_frame


# --- What is where (positions only) ---------------------------------------------------------------

static func _bench() -> Variant:
	var fb: Variant = hp.bench_point()
	if fb is Vector3:
		return fb
	return w.call("bench_pos") if w.has_method("bench_pos") and hp.site == 0 else null


static func _bay() -> Variant:
	var best: Variant = null
	var bd: float = INF
	for n: Node in tree.get_nodes_in_group("bot_bay"):
		var b: BotBay = n as BotBay
		if b == null or not b.visible:
			continue
		var d: float = b.stand_point().distance_to(p.global_position)
		if d < bd:
			bd = d
			best = b.stand_point()
	return best


static func _rocket() -> Variant:
	return os_.rocket_spot.global_position if os_.rocket_spot and os_.rocket_spot.visible else null


static func _bin() -> Variant:
	var fy: FarYard = FarYard.of(w)
	if fy and fy.bin_point() is Vector3:
		return fy.bin_point()
	var d: Variant = w.get("depot")
	return (d as Node3D).call("bin_world") if d is Node3D else null


static func _scale() -> Variant:
	var fy: FarYard = FarYard.of(w)
	if fy and hp.site > 0 and fy.depot(hp.site) != null and fy.depot(hp.site).is_inside_tree():
		return fy.depot(hp.site).global_position
	var d: Variant = w.get("depot")
	return (d as Node3D).global_position if d is Node3D else null


static func _tower() -> Variant:
	var t: Node3D = w.get_node_or_null("SignalTower") as Node3D
	return t.global_position if t else null


# --- The verdict -------------------------------------------------------------------------------------

## Waypoints (the card's and any other) showing now.
static func _beams() -> int:
	var n: int = 0
	for node: Node in tree.get_nodes_in_group("guide_3d"):
		var wp: Waypoint = node as Waypoint
		if wp and wp.is_inside_tree() and wp.visible and float(wp.get("_alpha")) > 0.05:
			n += 1
	return n


## [todo-hud] Why the card's badge is not drawing, for a "0 beams" verdict: what of the marker's own
## hide rules holds now (story/waypoint.gd _process).
static func _why_hidden() -> String:
	var bits: Array[String] = []
	var hud: Variant = w.get("hud")
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		bits.append("HUD hidden")
	if hud is HUD and (hud as HUD).all_held():
		bits.append("HUD held (a title)")
	if w.has_method("any_modal_open") and bool(w.call("any_modal_open")):
		bits.append("a screen is open")
	if ob.guide_off():
		bits.append("guide off")
	if ob.waypoint.yields():
		bits.append("yields to another marker")
	bits.append(ob.waypoint.state_text())
	return ", ".join(bits)


static func _vstr(v: Variant) -> String:
	if v is Vector3:
		var q: Vector3 = v
		return "(%.1f, %.1f, %.1f) %.1f m from Lumi" % [q.x, q.y, q.z, OrbitUp.ground_dist(p.global_position, q)]
	return "none"


## The card's id now ("" for no card).
static func _card_id() -> String:
	var c: Dictionary = ob.current()
	return str(c.get("id", "")) if not c.is_empty() else ""


## exp: {"none": true} | {"at": Vector3, "r": m, "what": name} | {"trash": true, "site": i}
## card: the id the card must show ("" = no card).
static func _judge(tag: String, card: String, exp: Dictionary) -> void:
	await _wait(SETTLE_S)
	await _through_cines(tag)
	await _through_title()
	var got: String = _card_id()
	if got != card:
		if card != "" and _holds(card):  # a working robot finished it while the card settled: folded, as in play
			print("%s   %s: the step came to hold during the check (the card moved on to '%s'): not judged" % [TAG, tag, got])
			return
		_check(false, tag, "the card shows '%s', not '%s'" % [got, card])
		return
	var raw: Variant = ob.waypoint_target()
	var shown: Variant = ob.waypoint.get("_target")
	var nb: int = _beams()
	if exp.has("none"):
		_check(raw == null and nb == 0, tag, "no beam (%s; beams showing %d)" % [_vstr(raw), nb])
		return
	if exp.has("trash"):  # a cleaning step: the outline does it near; else the beam on a dirty hex in reach
		if raw == null:
			_check(nb == 0, tag, "trash: no beam (the hex outline shows it; beams showing %d)" % nb)
			return
		var f: SphereField = so.globe.field
		var h: int = f.hex_at(raw as Vector3)
		# [green] The robots can finish the beam's hex in the moment before the look (CI, earn_100k):
		# the beam moves on to the next dirty hex shortly after; give it up to 6 s to do so.
		for k: int in 12:
			if h < 0 or not f.is_clean(h):
				break
			await _wait(0.5)
			raw = ob.waypoint_target()
			shown = ob.waypoint.get("_target")
			nb = _beams()
			if raw == null:
				_check(nb == 0, tag, "trash: no beam (the hex outline shows it; beams showing %d)" % nb)
				return
			h = f.hex_at(raw as Vector3)
		var why: String = ""
		if h < 0 or f.is_clean(h) or f.is_water(h) or f.hex_hub[h] != 0:
			why = "not a dirty land hex (hex %d)" % h
		elif (raw as Vector3).distance_to(f.hex_center(h)) > 0.6 and ob.current().has("_survey_cell"):
			# [todo-guide] A survey step's beam can stand on a leg of the walking route round the river
			# (Objectives.waypoint_target, _survey_route.leg): inside a dirty hex, not on its centre.
			print("%s   %s: the beam stands on a survey route leg %.1f m from the hex centre" % [TAG, tag, (raw as Vector3).distance_to(f.hex_center(h))])
		elif (raw as Vector3).distance_to(f.hex_center(h)) > 0.6:
			why = "not on a hex's centre (%.1f m off: some other place)" % (raw as Vector3).distance_to(f.hex_center(h))
		var site: int = int(exp.get("site", hp.site))
		if why == "" and site >= 0 and site < os_.sm.regions.size() and not os_.sm.regions[site].has(h) and OrbitUp.ground_dist(p.global_position, raw) > 200.0:
			why = "not at this base (hex %d, %.0f m)" % [h, OrbitUp.ground_dist(p.global_position, raw)]
		why = why if why != "" else _reach_why(shown)
		if why != "":  # [todo-guide] where the beam came from
			why += " [situation '%s' to '%s', step to '%s', outlined hex %d, card %s %s]" % [ob.situation, ob.situation_to, str(ob.step_target(ob.current()).get("to", "")), ob.target_hex, str(ob.current().get("id", "")), str(ob.current().keys())]
		_check(why == "" and nb <= 1, tag, "trash: beam on a dirty hex %s%s (beams %d)" % [_vstr(raw), (" BAD: " + why) if why != "" else "", nb])
		return
	var want: Variant = exp.get("at", null)
	var what: String = str(exp.get("what", "?"))
	if not (want is Vector3):
		_check(false, tag, "the audit found no %s to expect (beam %s)" % [what, _vstr(raw)])
		return
	var r: float = float(exp.get("r", 3.0))
	var bad: Array[String] = []
	if not (raw is Vector3):
		bad.append("no beam")
	elif (raw as Vector3).distance_to(want) > r:
		bad.append("beam %.1f m off the %s" % [(raw as Vector3).distance_to(want), what])
	if shown is Vector3 and raw is Vector3 and (shown as Vector3).distance_to(raw) > SHOWN_NEAR_M:
		bad.append("shown %.1f m away from it" % (shown as Vector3).distance_to(raw))
	if shown is Vector3:
		var rw: String = _reach_why(shown)
		if rw != "":
			bad.append(rw)
	var near: bool = raw is Vector3 and OrbitUp.ground_dist(p.global_position, raw) <= Waypoint.NEAR_M + 0.5
	if nb != (0 if near else 1):
		bad.append("%d beams showing (%s)" % [nb, _why_hidden()])
	if not bad.is_empty():  # [todo-guide] what the card says, to tell a stale rule from a wrong beam
		bad.append("card: \"%s\" / \"%s\"" % [str(ob.current().get("text", "")), str(ob.current().get("desc", ""))])
	_check(bad.is_empty(), tag, "%s: %s%s" % [what, _vstr(raw), ("  BAD: " + ", ".join(bad)) if not bad.is_empty() else ""])


## [todo-hud] A base's arrival title has the screen for about 4 s (planet/sites/hub_purpose.gd
## hold_corner): the badge steps aside on purpose and comes back after. Judge the step once it is
## gone (the audit judged it 0.9 s after a landing and read "0 beams" at the rocket and bench steps).
static func _through_title() -> void:
	var hud: Variant = w.get("hud")
	if not (hud is HUD) or not (hud as HUD).all_held():
		return
	for k: int in 40:
		if not (hud as HUD).all_held():
			break
		await _wait(0.25)
	await _wait(SETTLE_S)


## A cinematic (a Bloom Core beat) owns the screen: no beam through it; the step is judged after.
static func _through_cines(tag: String) -> void:
	var worst: int = -1
	for k: int in 480:
		if not _cine_on():
			break
		if k >= 4:  # after its first second (the beam fades in a third of one)
			worst = maxi(worst, _beams())
		await _wait(0.25)
	if worst >= 0:
		_check(worst == 0, tag + " cinematic", "no beam while a cinematic plays (beams %d)" % worst)
		await _wait(SETTLE_S)


static func _cine_on() -> bool:
	for n: Node in w.get_children():
		if n is Cine and not bool(n.get("_restored")):  # after _restore the HUD (and the beam) are back
			return true
	return false


## The step or goal `id` already holds.
static func _holds(id: String) -> bool:
	var g: Goals = ob.goals()
	var gi: int = g.chain.map(func(x: Dictionary) -> String: return str(x.get("id", ""))).find(id) if g else -1
	if gi >= 0:
		return g.value_of(gi) >= g.target_of(gi)
	for d: Dictionary in ob.chain:
		if str(d.get("id", "")) == id:
			return ob.value_of(d) >= ob.target_of(d)
	return false


static func _reach_why(shown: Variant) -> String:
	if not (shown is Vector3):
		return ""
	var t: TargetReach = TargetReach.for_world(w, true)
	if t == null:
		return ""
	var r: String = t.reach(shown)
	return "" if r == "" else "unreachable (%s)" % r


## (a) with something on screen: no beam.
static func _hidden_while(tag: String, open: Callable, close: Callable) -> void:
	open.call()
	await _wait(SETTLE_S + 0.4)
	var nb: int = _beams()
	var arrow: bool = ob.waypoint.arrow.visible
	close.call()
	_check(nb == 0 and not arrow, tag, "no beam and no edge arrow (beams %d, arrow %s)" % [nb, arrow])
	await _wait(0.6)


# --- Parts ----------------------------------------------------------------------------------------------

static func _part_start() -> void:
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		tut.call("_announce")
	YardBuilds.state()["bench"] = true
	ob.revealed = false
	_at_home_spot()
	await _judge("no card yet", "", {"none": true})


## The story steps of data/objectives.json, in order, each in the states that change its place.
static func _part_story() -> void:
	ob.revealed = true
	var ids: Array = ob.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	var done_ids: Array[String] = []
	for id: String in ids:
		if not _story(id):
			continue
		_at_home_spot()
		await _story_step(id)
		_after_step(id)
		done_ids.append(id)
	print("%s story: %d steps (%s)" % [TAG, done_ids.size(), ",".join(done_ids)])


static func _story_step(id: String) -> void:
	match id:
		"dump3":
			_chest(0.0)
			await _judge(id + " empty chest", id, {"trash": true})
			_chest(0.7)
			await _judge(id + " chest 70%", id, {"at": _bin(), "what": "trash bin", "r": 2.0})
			_empty_hands()
		"compartment", "baler", "tower", "glim", "bench2", "shuttle", "base2", "base3", "research1", "rocket_tier_2", "tower2":
			_broke()
			await _judge(id + " short of the price", id, {"trash": true})
			_rich()
			await _judge(id + " with the price", id, {"at": _bench(), "what": "workbench", "r": 3.0})
		"power":
			_rich()
			await _judge(id + " no bale", id, {"trash": true})
			_carry_bale()
			await _judge(id + " carrying a bale", id, {"at": _scale(), "what": "scale", "r": 2.0})
			_empty_hands()
		"hex", "hex3", "hex10", "hex20":
			var tgt: float = float(ob.current().get("target", 1))
			GameState.stats["hexes_cleaned"] = minf(float(GameState.stats.get("hexes_cleaned", 0.0)), tgt - 1.0)  # far bases cleaned past it
			await _judge(id, id, {"trash": true})
			if id == "hex":  # "Too heavy. Buy Lift Strength at the workbench.": the bench only when the Lift can be paid
				_broke()
				Pace.heavy_at = Time.get_ticks_msec()
				await _judge(id + " too heavy, no cubes", id, {"trash": true})
				_rich()
				Pace.heavy_at = Time.get_ticks_msec()
				await _judge(id + " too heavy, the Lift paid", id, {"at": _bench(), "what": "workbench (Lift)", "r": 3.0})
				Pace.heavy_at = 0
		"robot", "robot2":
			_rich()
			for k: int in 20:  # the Bot Bay stands up on the yard's next pass after the Bay was bought
				if _bay() is Vector3:
					break
				await _wait(0.5)
			await _judge(id, id, {"at": _bay(), "what": "Bot Bay", "r": 2.0})
			if id == "robot2":
				await _modals(id)
				await _reload_check(id)
		"haul":
			_rich()
			# [todo-guide] Earlier steps may have brought the plans already: take them away, as
			# tools/walk_home.gd does, so this really is the wait (the beam then stood on the Bay).
			GameState.flags.erase("haul_rig")
			Research.done_list().erase("haul_rig")
			GameState.flags["first_robot_t"] = float(GameState.stats.get("time_played", 0.0))  # the plans' clock starts again
			await _wait(SETTLE_S)
			if Research.robot_unlocked("haulbug"):
				print("%s   haul: the plans came back at once in the staged game (%s): not judged without them" % [TAG, "a story condition holds" if GameState.flags.get("haul_rig", false) else "granted elsewhere"])
			else:
				await _judge(id + " plans not in", id, {"trash": true})
			Research.grant(Research.robot_requirement("haulbug"))
			if Research.robot_unlocked("haulbug"):
				await _judge(id + " plans in", id, {"at": _bay(), "what": "Bot Bay", "r": 2.0})
			else:
				print("%s   haul: the Haul Bug plans could not be granted here (only the trash state checked)" % TAG)
		"map":
			await _judge(id, id, {"none": true})
		_:
			if id.begins_with("hub_fly_"):
				await _fly_step(id)
			elif id.begins_with("hub_wake_"):
				await _wake_step(id)
			else:
				_check(false, id, "the audit has no rule for this story step: add one")


## What the step leaves behind, so the next step starts as in play.
static func _after_step(id: String) -> void:
	match id:
		"compartment":
			GameState.upgrades["compartment_size"] = maxi(GameState.level_of("compartment_size"), 1)
		"baler":
			GameState.upgrades["baler"] = maxi(GameState.level_of("baler"), 1)
		"tower":
			GameState.flags["signal_tower"] = maxi(SignalTower.tier(), 1)
		"glim":
			GameState.flags["glim_repaired"] = true
		"hex", "hex3", "hex10", "hex20":
			var n: float = {"hex": 1.0, "hex3": 3.0, "hex10": 10.0, "hex20": 20.0}[id]
			GameState.stats["hexes_cleaned"] = maxf(float(GameState.stats.get("hexes_cleaned", 0.0)), n)
		"bench2":
			GameState.flags["bench_tier"] = maxi(BenchTiers.tier(), 2)
			Research.grant("salvage_logic")
		"robot", "robot2", "haul":
			var fl: Fleet = w.get("fleet") as Fleet
			var kind: String = "haulbug" if id == "haul" and Research.robot_unlocked("haulbug") else "scoopie"
			_rich()
			fl.build(kind, so.bench_position())
			GameState.stats["robots_built"] = float(fl.robot_total())
		"base2", "base3":
			var hub: Hub = w.get("hub") as Hub
			if hub:
				hub.level = 2 if id == "base2" else 3
				hub.level_changed.emit(hub.level)
			GameState.world["hub_level"] = 2 if id == "base2" else 3
		"shuttle":
			YardBuilds.mark_built("shuttle")
			GameState.flags["shuttle_plans"] = true
			GameState.flags["map_seen"] = true
		"tower2":
			GameState.flags["signal_tower"] = maxi(SignalTower.tier(), 2)
		"research1":
			GameState.flags["bench_tier"] = maxi(BenchTiers.tier(), 3)
			GameState.stats["research_done"] = maxf(float(GameState.stats.get("research_done", 0.0)), 1.0)
		"rocket_tier_2":
			GameState.flags["rocket_tier"] = maxi(RocketTiers.tier(), 2)
	_rich()


## "Fly to the next base": at home -> the rocket, whatever the purse (the flight is free); only while
## the rocket's next tier is owed first -> earn (no rocket beam).
static func _fly_step(id: String) -> void:
	if hp.site != 0:
		await _fly(0)
	_at_home_spot()
	# [merge] The journey's "Walk to Garden Row": on foot, the beam stands on that base's pad.
	var def: Dictionary = {}
	for d: Dictionary in ob.chain:
		if str(d.get("id", "")) == id:
			def = d
	if not def.is_empty() and id == "hub_fly_2" and Bellford.crossing_due() and not Hub.rocket_built():
		# [todo-guide] The river city (planet/bellford): before the walk the card runs the Wend's own
		# jobs (west bank, the bridge, east bank) in the walk step's place. The first one leads to
		# trash on the west bank; then the bridge and banks are marked done and the walk is judged.
		_broke()
		await _wait(SETTLE_S)
		if not Bellford.bridge_fixed():
			await _judge("wend_approach (west bank)", "wend_approach", {"trash": true})
		GameState.flags[Bellford.FLAG_FIXED] = true
		GameState.flags[Bellford.FLAG_BANKS] = true
	if not def.is_empty() and ob.walking(def):
		_broke()
		await _wait(SETTLE_S)
		await _judge(id + " on foot", id, {"at": ob.walk_point(def), "what": "the base's pad", "r": 2.0})
		var to_w: int = HubPlan.next_site(hp.planet)
		if to_w >= 0:
			await _fly(to_w)  # standing in for the walk: arriving counts the step (hubs_seen)
		return
	_broke()
	await _wait(SETTLE_S)
	if ob.step_price().is_empty():
		# The flight is free (the play-tester read the wake's price on this card as the flight's):
		# with an empty purse the beam stands on the rocket all the same. The wake step carries its price.
		await _judge(id + " with an empty purse (the flight is free)", id, {"at": _rocket(), "what": "rocket", "r": 2.0})
	else:  # the rocket cannot keep another base yet: its next tier is the price, out to earn it
		await _judge(id + " short of the price", id, {"trash": true})
	_rich()
	await _judge(id + " with the price", id, {"at": _rocket(), "what": "rocket", "r": 2.0})
	var to: int = HubPlan.next_site(hp.planet)
	if to >= 0 and await _fly(to):
		pass  # the landing counts the step (hubs_seen): the next card is the wake


## "Wake base N": at the far base, the beam follows its chain (clean -> the hexes, build -> the
## spot, outposts -> the ruin, wake -> the landmark); from home -> the rocket.
static func _wake_step(id: String) -> void:
	var site: int = hp.site
	if site <= 0:
		var nx: int = HubPlan.next_site(hp.planet)
		_rich()
		_at_home_spot()
		await _judge(id + " from home", id, {"at": _rocket(), "what": "rocket", "r": 2.0})
		if nx < 0 or not await _fly(nx):
			_check(false, id, "could not fly to the base to wake")
			return
		site = hp.site
	await _far_chain(id, site, id == "hub_wake_3")


static func _far_chain(card: String, site: int, reload: bool) -> void:
	_rich()
	_at_pad()
	var guard: int = 0
	var reloaded: bool = not reload
	while not HubPlan.woken(site) and guard < 8:
		guard += 1
		var st: Dictionary = hp.current_step(site)
		var doing: String = str(st.get("do", ""))
		var tag: String = "%s site %d %s" % [card, site, doing]
		match doing:
			"clean":
				await _judge(tag, card, {"trash": true, "site": site})
				# a hex outlined at the base, in its own ground
				_check(ob.target_hex < 0 or os_.sm.regions[site].has(ob.target_hex) or OrbitUp.ground_dist(p.global_position, so.globe.field.hex_center(ob.target_hex)) < 120.0,
					tag, "the outlined hex is at this base (hex %d)" % ob.target_hex)
				_clean_cells(site, int(st.get("need", 0)) - int(st.get("have", 0)))
				await _wait(1.0)
			"build":
				var fy: FarYard = FarYard.of(w)
				var sp: Variant = fy.spot_point(site, str(st.get("id", "bench"))) if fy else null
				await _judge(tag + " " + str(st.get("id", "")), card, {"at": sp, "what": "build spot", "r": 2.0})
				if not reloaded:
					reloaded = true
					await _reload_check(tag)
					site = hp.site
				FarYard.mark_built(site, str(st.get("id", "bench")))
				await _wait(1.0)
			"outposts":
				var op: Variant = hp.outpost_target()
				await _judge(tag, card, {"at": op, "what": "ruined outpost", "r": 2.0})
				if not reloaded:
					reloaded = true
					await _reload_check(tag)
					site = hp.site
				HubPlan.state(site)["outposts"] = int(st.get("need", 1))
				await _wait(1.0)
			"robot":  # [merge] this base's own robots, built at its Bot Bay (stations guide)
				await _judge(tag, card, {"at": hp.build_target(), "what": "Bot Bay", "r": 2.0})
				var cr: SphereCrew = so.crews.crew if so.crews else null
				var hc: int = int(os_.sm.sites[site]["cell"])
				while cr != null and cr.hub_robots(hc).size() < int(st.get("need", 1)):
					cr.spawn("scoopie", 0, cr.depot_of(hc), hc)
				await _wait(1.0)
			"wake":
				var lm: Dictionary = hp.landmark(site)
				_broke()
				await _judge(tag + " short of the price", card, {"trash": true, "site": site})
				_rich()
				if ob.current().get("_supply_upgrade", false):
					# [todo-guide] The rocket can't keep this base yet: the card says "Upgrade the rocket
					# first" and its beam goes to a workbench's rocket row, not the landmark.
					var fb: Variant = ob.field_bench()
					await _judge(tag + " with the price (upgrade the rocket first)", card, {"at": fb if fb is Vector3 else _bench(), "what": "workbench (upgrade the rocket first)", "r": 3.0})
				else:
					await _judge(tag + " with the price", card, {"at": lm.get("pos", null), "what": "landmark", "r": 2.0})
				hp.wake(site, true)
				await _wait(1.5)
			_:
				_check(false, tag, "unknown far step '%s'" % doing)
				return


static func _clean_cells(site: int, n: int) -> void:
	var crews: Variant = so.get("crews")
	var f: SphereField = so.globe.field
	var left: int = n
	for c: int in os_.sm.regions[site]:
		if left <= 0:
			break
		if os_.sm.cells.state[c] == 5 or os_.sm.cells.has_flag(c, SphereCells.F_HUB) or f.hex_hub[c] != 0 or not os_.sm.cells.is_dirty(c):
			continue
		(crews as Object).call("work_cell", c, 0.0)
		so.on_hex_clean(c, true)
		left -= 1


## (a) while a menu, the map or the rocket's list is open: no beam.
static func _modals(step: String) -> void:
	var up: Variant = w.get("upgrades")
	if up is UpgradesScreen:
		await _hidden_while(step + " bench open", func() -> void: (up as UpgradesScreen).open_screen(), func() -> void: (up as UpgradesScreen).close_screen())
	var pm: Variant = w.get("pause_menu")
	if pm is PauseMenu:
		await _hidden_while(step + " pause menu", func() -> void: (pm as PauseMenu).open_menu(), func() -> void: (pm as PauseMenu).close_menu())
	var ly: OrbitLayers = so.get("layers") as OrbitLayers
	if ly and ly.survey:
		await _hidden_while(step + " map open", func() -> void: ly.open_survey(), func() -> void: ly.survey.close_view())
	else:
		_check(false, step + " map open", "no survey map to open")
	if os_.picker:
		await _hidden_while(step + " rocket list", func() -> void: os_.open_rocket(), func() -> void: os_.picker.close(); so.set_input(true))


## The goal chain after the story: each goal the card can show on Verdance, in order.
## Stats the audit may lower for a goal (counters only; nothing else reads them back as state).
const LOWER_STATS: Array[String] = ["hexes_cleaned", "junk_scooped", "cubes_made", "cubes_cashed", "junk_dumps", "upgrades_bought",
	"research_done", "robots_built", "robot_bales", "bales_recycled", "perfect_cubes", "air_filtered", "cats_petted", "radio_plays",
	"robots_retired", "builder_parts_fitted", "builder_full_custom", "parts_found", "eggs_found", "shards_found"]


static func _part_goals() -> void:
	if hp.site != 0:
		await _fly(0)
	var g: Goals = ob.goals()
	var n: int = 0
	var folded: int = 0
	for i: int in g.chain.size():
		var d: Dictionary = g.chain[i]
		var id: String = str(d.get("id", ""))
		if Homeward.goal_hidden(id):
			continue
		if PlanetSteps.planet() == "verdance" and g._route_start >= 0 and i < g._route_start:
			# [todo-guide] Starter challenges left over when the story ends wait for free play: the card
			# keeps the route goal (Goals.verdance_card_index), so these never lead the card.
			print("%s   %s: a starter challenge, the card keeps the route goal: not judged" % [TAG, id])
			folded += 1
			continue
		# The goal's own counter just under its target, so the card shows it (the steps staged before
		# may have passed it: then the card folds it, which is right, but checks nothing here).
		var key: String = str(d.get("key", ""))
		var was: Variant = GameState.stats.get(key, null)
		if str(d.get("type", "stat")) == "stat" and key in LOWER_STATS:
			GameState.stats[key] = minf(float(GameState.stats.get(key, 0.0)), float(d.get("target", 1)) - 1.0)
		_goal(id)
		_at_home_spot()
		_rich()
		await _wait(0.3)
		var gi: int = ob.goals().chain.map(func(x: Dictionary) -> String: return str(x.get("id", ""))).find(id)
		if gi >= 0 and ob.goals().value_of(gi) >= ob.goals().target_of(gi):
			print("%s   %s: already holds in the staged game (the card folds it): not judged" % [TAG, id])
			folded += 1
		else:
			await _goal_step(id, d)
			n += 1
		if was != null and str(d.get("type", "stat")) == "stat" and key in LOWER_STATS:
			GameState.stats[key] = maxf(float(was), float(GameState.stats.get(key, 0.0)))
	print("%s goals: %d judged, %d folded" % [TAG, n, folded])


static func _goal_step(id: String, d: Dictionary) -> void:
	var typ: String = str(d.get("type", "stat"))
	var key: String = str(d.get("key", ""))
	var exp: Dictionary = _goal_expect(id, typ, key, d)
	if exp.has("skip"):
		print("%s   %s: %s" % [TAG, id, str(exp["skip"])])
		return
	var priced: bool = typ in ["upgrade", "robot"] or (typ == "hub_level" and str(d.get("hub", "")) != "second") or key == "rocket_tier"
	if priced and not ob.step_price().is_empty():  # short of its price: out to earn it, not to a bench that says no
		_broke()
		await _judge(id + " short of the price", id, {"trash": true})
		_rich()
	await _judge(id, id, exp)
	# the base's own chain, as for the story's wakes (the last base's in the ending part: its wake opens the ending)
	if key == "hubs_woken" and hp.site == 0 and HubPlan.restored_main(hp.planet) < HubPlan.main_total(hp.planet) - 1:
		var nx: int = HubPlan.next_site(hp.planet)
		if nx > 0 and await _fly(nx):
			await _far_chain(id, hp.site, false)
			await _fly(0)


## Where a goal sends the player, at home with the price in hand, chest empty.
static func _goal_expect(id: String, typ: String, key: String, d: Dictionary) -> Dictionary:
	match typ:
		"upgrade", "research":
			return {"at": _bench(), "what": "workbench", "r": 3.0}
		"robot", "tier":
			return {"at": _bay(), "what": "Bot Bay", "r": 2.0}
		"hub_level":
			if str(d.get("hub", "")) == "second":  # a far base grows by cleaning its ground: fly there
				return {"at": _rocket(), "what": "rocket (the second base grows by cleaning it)", "r": 2.0}
			return {"at": _bench(), "what": "workbench", "r": 3.0}
		"earned":
			return {"trash": true}
		"flag":
			return {"none": true} if key == "seen_deer" else {"trash": true}
	# stats
	match key:
		"junk_scooped", "hexes_cleaned", "cubes_made", "parts_found", "junk_dumps":
			return {"trash": true}
		"upgrades_bought", "research_done":
			return {"at": _bench(), "what": "workbench", "r": 3.0}
		"robots_built":
			return {"at": _bay(), "what": "Bot Bay", "r": 2.0}
		"cubes_cashed":
			return {"trash": true}  # no bale in hand: go and make one (with one: the scale, checked in the story)
		"robot_bales", "perfect_cubes", "cats_petted", "air_filtered", "eggs_found", "decor_placed", "decor_kinds", "decor_charm_best", "heirloom_levels":
			return {"none": true}  # nothing to walk to: the robots press them, a cat is met, ...
		"bales_recycled":
			var rc: Variant = _recycler()
			return {"at": rc, "what": "Recycler", "r": 3.0} if rc is Vector3 else {"at": _bench(), "what": "workbench (build the Recycler)", "r": 3.0}
		"shards_found":
			var sh: Variant = w.get("shards")
			var wp: Variant = (sh as ShardSystem).waypoint(p.global_position).get("pos", null) if sh is ShardSystem else null
			return {"at": wp, "what": "memory shard", "r": 3.0} if wp is Vector3 else {"trash": true}
		"radio_plays", "robots_retired", "builder_parts_fitted", "builder_full_custom":
			var anchor: String = {"radio_plays": "radio", "robots_retired": "nursery"}.get(key, "locker")
			if YardBuilds.built(anchor):
				return {"at": so.yard_point(anchor), "what": anchor, "r": 3.0}
			return {"at": _bench(), "what": "workbench (build the %s)" % anchor, "r": 3.0}
		"hubs_seen", "hubs_woken":
			if ob.current().get("_supply_upgrade", false):
				# [todo-guide] The rocket can't keep another base yet: the card says "Upgrade the rocket
				# first" (Objectives._far_card) and its beam goes to the bench's rocket row.
				return {"at": _bench(), "what": "workbench (upgrade the rocket first)", "r": 3.0}
			return {"at": _rocket(), "what": "rocket", "r": 2.0}
		"rocket_tier":
			return {"at": _bench(), "what": "workbench (the rocket's row)", "r": 3.0}
	return {"skip": "no rule for goal type %s key %s" % [typ, key]}


static func _recycler() -> Variant:
	var stn: Stations = Stations.of(w)
	return stn.recycler.to_global(Recycler.PAD_LOCAL) if stn and stn.recycler and stn.recycler.is_inside_tree() else null


## The ending: six bases awake. From a far base "Go home" -> the rocket; at home -> the signal tower;
## nothing during the finale, the credits and the end card; after it the card goes on.
static func _part_ending() -> void:
	var hub: Hub = w.get("hub") as Hub
	if hub:
		hub.level = 5
		hub.level_changed.emit(5)
	GameState.world["hub_level"] = 5
	_goal("hub_wake_6")
	# Every main base but the last awake; the last one's chain played here, its wake opens the ending.
	var last: int = -1
	for i: int in range(1, os_.sm.sites.size()):
		if HubPlan.is_main(hp.planet, i) and not HubPlan.is_home(hp.planet, i) and not HubPlan.woken(i):
			if last >= 0:
				hp.wake(last, true)
			last = i
	var nx: int = HubPlan.next_site(hp.planet)
	if nx > 0 and nx != last and not HubPlan.woken(last):  # the plan's own next base is the last one
		hp.wake(last, true)
		last = nx
	if last > 0 and not HubPlan.woken(last):
		if hp.site != last:
			await _fly(last)
		_rich()
		await _far_chain("hub_wake_6", hp.site, false)
	_check(HubPlan.restored_main(hp.planet) == HubPlan.main_total(hp.planet), "ending", "six of six bases awake (%d)" % HubPlan.restored_main(hp.planet))
	if not Homeward.ends_here():
		# [merge] Planets are open (Lucas, 8 Dec): six bases lead on to the next planet, not to the
		# one-planet ending. That ending is checked with --close-planets (test_one_planet_ending).
		print("[beam-audit] the next planet is open: no one-planet ending to audit")
		return
	if hp.site <= 0:
		for i: int in range(1, os_.sm.sites.size()):
			if HubPlan.is_main(hp.planet, i) and not HubPlan.is_home(hp.planet, i):
				await _fly(i)
				break
	_at_pad()
	for k: int in 120:
		if _card_id() == "ending_home":
			break
		await _wait(0.5)
	await _judge("ending_home at a far base", "ending_home", {"at": _rocket(), "what": "rocket", "r": 2.0})
	await _reload_check("ending_home at a far base")
	# Home: Lumi stood off the tower the moment he lands (within HomewardDirector.HOME_R of it the
	# finale starts, and then there is rightly no beam), so the home beam can be judged.
	var off := func() -> void:
		var sp: Variant = HomewardDirector.ending_spot(w)
		if sp is Vector3:
			var u: Vector3 = (sp as Vector3).normalized()
			var sd: Vector3 = u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
			_stand((sp as Vector3) + sd * (HomewardDirector.HOME_R + 16.0), sp)
	await _fly(0, off)
	off.call()
	if BloomFinale.playing or VerdanceEnding.playing:
		print("%s   the ending film started on landing: the home beam is not judged" % TAG)
	else:
		await _judge("ending_home at home", "ending_home", {"at": _tower(), "what": "signal tower", "r": 2.0})
	var spot: Variant = HomewardDirector.ending_spot(w)
	if not (spot is Vector3):
		_check(false, "ending", "no ending spot")
		return
	var up: Vector3 = (spot as Vector3).normalized()
	var side: Vector3 = up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	_stand((spot as Vector3) + side * 6.0, spot)
	var saw: Dictionary = {}
	# The ending is the one film (story/verdance_ending.gd), then its credits; no end card follows it
	# (HomewardDirector.ending_tick). No beam through any of it, and none of the old finale.
	var old_finale: bool = false
	for k: int in 1600:
		var st: String = "film" if VerdanceEnding.playing else ""
		for n0: Node in w.get_children():  # its node (the ending film raises BloomFinale.playing too while it plays)
			old_finale = old_finale or n0 is BloomFinale
		for n: Node in w.get_children():
			if n is CreditsRoll:
				st = "credits"
		var hd: HomewardDirector = HomewardDirector.of(w)
		if hd and hd.tbc and hd.tbc.is_open:
			st = "end card"
		if st != "":
			if not saw.has(st):
				saw[st] = 0
				saw["_since_" + st] = k
			if k - int(saw["_since_" + st]) >= 4:  # after its first second (the beam fades in a third of one)
				saw[st] = maxi(int(saw[st]), _beams())
		if st == "credits" and k % 8 == 0:
			_tap("ui_accept")
		if st == "end card" and int(saw.get("_card_t", 0)) == 0:
			saw["_card_t"] = k
		if st == "end card" and k - int(saw.get("_card_t", k)) > 8:
			hd.tbc.close_card()
		if st == "" and saw.has("film") and VerdanceEnding.seen():
			saw["_after"] = int(saw.get("_after", 0)) + 1
			if int(saw["_after"]) > 40:  # ten seconds after the film and its credits: a card would have come
				break
		Engine.time_scale = 4.0 if VerdanceEnding.playing else 1.0
		await _wait(0.25)
	Engine.time_scale = 1.0
	for st: String in ["film", "credits"]:
		_check(saw.has(st) and int(saw[st]) == 0, "ending " + st, "no beam during the %s (%s)" % [st, ("beams %d" % int(saw[st])) if saw.has(st) else "never seen"])
	_check(not saw.has("end card") and not old_finale and VerdanceEnding.seen(), "ending one film", "the film played, no end card after it, the old finale did not play (card %s, old finale %s, film seen %s)" % [saw.has("end card"), old_finale, VerdanceEnding.seen()])
	await _wait(2.0)
	var nxt: String = _card_id()
	var raw: Variant = ob.waypoint_target()
	var tw: Variant = _tower()
	_check(nxt != "ending_home" and not (raw is Vector3 and tw is Vector3 and (raw as Vector3).distance_to(tw) < 3.0 and nxt == ""), "after the end card",
		"the ending beam is gone (card '%s', beam %s)" % [nxt, _vstr(raw)])
	if nxt != "":
		var gl: Goals = ob.goals()
		var gi: int = int(ob.current().get("_goal", -1))
		if gi >= 0:
			_at_home_spot()
			await _judge_goal_after(nxt, gl.chain[gi])
	# Every goal done: no card, no beam.
	var all: Array = []
	for d: Dictionary in ob.goals().chain:
		all.append(str(d.get("id", "")))
	GameState.flags["goals_done"] = all
	ob.goals().load_chain()
	ob.changed.emit(ob.step)
	await _judge("every goal done", "", {"none": true})


static func _judge_goal_after(id: String, d: Dictionary) -> void:
	var exp: Dictionary = _goal_expect(id, str(d.get("type", "stat")), str(d.get("key", "")), d)
	if not exp.has("skip"):
		await _judge(id + " (after the end card)", id, exp)


static func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)


# --- Reload mid-step ---------------------------------------------------------------------------------

## Saves, goes to the title and presses Continue (as tools/walk_home.gd): the card and the beam come
## back on the same target.
static func _reload_check(tag: String) -> void:
	if DevHooks.has("beam-audit-noreload"):
		return
	await _wait(1.0)
	var card0: String = _card_id()
	var raw0: Variant = ob.waypoint_target()
	var site0: int = hp.site
	SaveManager.save_game()
	SaveManager.finish_write()
	DevHooks.args.erase("fresh")
	DevHooks.args["menu"] = "1"
	_reborn = null
	Loader.goto(PauseMenu.TITLE_SCENE)
	var menu: Node = null
	for k: int in 240:
		var cs: Node = tree.current_scene
		if cs and cs.scene_file_path == PauseMenu.TITLE_SCENE and cs.get("_continue") != null and (cs.get("_continue") as Button).is_visible_in_tree():
			menu = cs
			break
		await _wait(0.5)
	if menu == null:
		_check(false, tag + " reload", "back at the title with Continue")
		return
	await _wait(1.0)
	(menu.get("_continue") as Button).pressed.emit()
	DevHooks.args.erase("menu")
	for k: int in 600:
		if _reborn != null:
			break
		await _wait(0.5)
	if _reborn == null:
		_check(false, tag + " reload", "Continue built the world again")
		return
	_bind(_reborn)
	if not await _wait_world():
		_check(false, tag + " reload", "the loaded world has its card and Lumi")
		return
	for k: int in 60:
		if hp.site == site0 and _card_id() == card0 and ob.waypoint_target() != null:
			break
		await _wait(0.5)
	await _wait(SETTLE_S)
	var raw1: Variant = ob.waypoint_target()
	var same: bool = (raw0 == null and raw1 == null) or (raw0 is Vector3 and raw1 is Vector3 and (raw0 as Vector3).distance_to(raw1) < 2.0)
	_check(_card_id() == card0 and same and _beams() <= 1, tag + " reload",
		"after save + Continue: card '%s' (was '%s'), beam %s (was %s)" % [_card_id(), card0, _vstr(raw1), _vstr(raw0)])
