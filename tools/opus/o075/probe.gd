extends Node
## [O075] Machine goals: the card's beam anchor vs the interaction actually offered.
##
## For every card whose target is a machine (workbench, Bot Bay, scale, trash bin, rocket, far-base
## build spots, ruined outposts, landmarks, yard extras), with the card set to that goal the way
## tools/beam_audit.gd sets it (its static helpers are reused: _story, _goal, _rich, _broke,
## _after_step, _fly, ...), Lumi is stood at three points:
##   in   just inside the expected machine's own reach (its Interactables radius, the workbench's
##        SliceOrbit.BENCH_RANGE, the scale plate, Pace.BIN_RADIUS), on the line from the machine
##        towards the beam's shown point,
##   out  just outside that reach on the same line,
##   beam the beam's shown point itself (Waypoint._target).
## At each, after the physics settles, it records:
##   prompt  the HUD prompt text and which thing owns it (resolved in the order of
##           SliceOrbit.interact_prompt / Patch._update_hints),
##   e       which thing E would use (the order of SliceOrbit.try_interact / Patch._handle_interact:
##           Interactables.nearest() wins even when its prompt is empty),
##   hit     the expected machine is the one E uses (scale / bin: the bale / chest actually went in).
## Verdict per case: FLAG when beam does not hit, when in does not hit, when out still hits, or when
## the prompt owner differs from the E owner at any point.
## Output: [o075] lines and JSON lines to --o075-out.

const TAG: String = "[o075]"
const EDGE: float = 0.4
const SETTLE_S: float = 0.9

var done: bool = false
var _out: FileAccess
var _flags: Array[String] = []
var _cases: int = 0
var so: SliceOrbit
var w: Node
var p: Patch
var ob: Objectives


func _ready() -> void:
	_run.call_deferred()


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _run() -> void:
	var path: String = DevHooks.get_s("o075-out", "user://o075.jsonl")
	_out = FileAccess.open(path, FileAccess.WRITE)
	for k: int in 600:
		so = _find_so(get_tree().root)
		if so and so.w and so.sites and so.sites.purpose:
			break
		await get_tree().create_timer(0.5).timeout
	if so == null:
		print("%s no SliceOrbit" % TAG)
		_finish()
		return
	BeamAudit._bind(so)
	if not await BeamAudit._wait_world():
		print("%s world never built" % TAG)
		_finish()
		return
	w = BeamAudit.w
	p = BeamAudit.p
	ob = BeamAudit.ob
	await Loader.wait_done()
	await _sec(2.0)
	BeamAudit._spawn = p.global_position
	BeamAudit._spawn_look = BeamAudit._spawn + p.global_basis.z * -5.0
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var tut: Tutorial = w.get("tutorial") as Tutorial
	if tut:
		tut.step = Tutorial.STEPS.size()
		tut.call("_announce")
	YardBuilds.state()["bench"] = true
	var only: String = DevHooks.get_s("o075-only", "")
	if only == "" or "story" in only:
		await _part_story(only == "" or "far" in only)
	if only == "" or "goals" in only:
		await _part_goals()
	if only == "" or "goals" in only or "yard" in only:
		await _part_yard()
	_finish()


func _finish() -> void:
	print("%s %d cases, %d flags" % [TAG, _cases, _flags.size()])
	for f: String in _flags:
		print("%s FLAG %s" % [TAG, f])
	if _out:
		_out.close()
	SaveManager.finish_write()
	done = true
	get_tree().quit(0)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _phys(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


# --- Story -------------------------------------------------------------------------------------------

func _part_story(far: bool) -> void:
	ob.revealed = true
	var ids: Array = ob.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	for id: String in ids:
		if not BeamAudit._story(id):
			continue
		BeamAudit._at_home_spot()
		match id:
			"dump3":
				BeamAudit._rich()
				await _case(id + " chest 70%", id, {"kind": "bin", "at": BeamAudit._bin()})
			"shuttle":
				BeamAudit._rich()
				await _sec(SETTLE_S)
				var fp: Variant = ob.far_pad_point(ob.current())
				if fp is Vector3:  # [journey] the rocket is built on a far base's pad: its marked spot's E
					var fy: FarYard = FarYard.of(w)
					var fb: int = FarYard.rocket_base(BeamAudit.hp.planet)
					await _case(id + " with the price (far pad, base %d)" % fb, id, {"kind": "ia", "at": fp, "node": fy._e.get("%d:%s" % [fb, FarYard.ROCKET], null) if fy else null})
				else:
					await _case(id + " with the price", id, {"kind": "bench", "at": BeamAudit._bench()})
			"compartment", "baler", "tower", "glim", "bench2", "base2", "base3", "research1", "rocket_tier_2", "tower2":
				BeamAudit._rich()
				await _case(id + " with the price", id, {"kind": "bench", "at": BeamAudit._bench()})
			"power":
				BeamAudit._rich()
				await _case(id + " carrying a bale", id, {"kind": "scale", "at": BeamAudit._scale()})
			"hex":
				BeamAudit._rich()
				Pace.heavy_at = Time.get_ticks_msec()
				await _case(id + " too heavy, the Lift paid", id, {"kind": "bench", "at": BeamAudit._bench()}, func() -> void: Pace.heavy_at = Time.get_ticks_msec())
				Pace.heavy_at = 0
			"robot", "robot2", "haul":
				BeamAudit._rich()
				if id == "haul":
					Research.grant(Research.robot_requirement("haulbug"))
				for k: int in 20:
					if BeamAudit._bay() is Vector3:
						break
					await _sec(0.5)
				await _case(id, id, {"kind": "ia", "at": BeamAudit._bay(), "hint": "bay"})
			_:
				if far and id.begins_with("hub_fly_"):
					await _fly_step(id)
				elif far and id.begins_with("hub_wake_"):
					await _wake_step(id)
		BeamAudit._after_step(id)


func _fly_step(id: String) -> void:
	if BeamAudit.hp.site != 0:
		await BeamAudit._fly(0)
	BeamAudit._at_home_spot()
	BeamAudit._rich()
	if BeamAudit._rocket() is Vector3:
		await _case(id + " with the price", id, {"kind": "ia", "at": BeamAudit._rocket(), "hint": "rocket"})
	else:
		print("%s   %s: no rocket at home yet (the walk / coast route): no machine to sample" % [TAG, id])
	var to: int = HubPlan.next_site(BeamAudit.hp.planet)
	if to >= 0:
		await BeamAudit._fly(to)


func _wake_step(id: String) -> void:
	var hp: HubPurpose = BeamAudit.hp
	if hp.site <= 0:
		BeamAudit._rich()
		BeamAudit._at_home_spot()
		await _case(id + " from home", id, {"kind": "ia", "at": BeamAudit._rocket(), "hint": "rocket"})
		var nx: int = HubPlan.next_site(hp.planet)
		if nx < 0 or not await BeamAudit._fly(nx):
			_log({"case": id, "error": "could not fly"})
			return
	var site: int = hp.site
	BeamAudit._rich()
	BeamAudit._at_pad()
	var guard: int = 0
	while not HubPlan.woken(site) and guard < 8:
		guard += 1
		var st: Dictionary = hp.current_step(site)
		var doing: String = str(st.get("do", ""))
		var tag: String = "%s site %d %s" % [id, site, doing]
		match doing:
			"clean":
				BeamAudit._clean_cells(site, int(st.get("need", 0)) - int(st.get("have", 0)))
				await _sec(1.0)
			"build":
				var fy: FarYard = FarYard.of(w)
				var sid: String = str(st.get("id", "bench"))
				var sp: Variant = fy.spot_point(site, sid) if fy else null
				var en: Variant = fy._e.get("%d:%s" % [site, sid], null) if fy else null
				BeamAudit._rich()
				BeamAudit._at_pad()
				await _case(tag + " " + sid, id, {"kind": "ia", "at": sp, "node": en})
				FarYard.mark_built(site, sid)
				await _sec(1.0)
			"robot":
				BeamAudit._rich()
				BeamAudit._at_pad()
				await _case(tag, id, {"kind": "ia", "at": hp.build_target(), "hint": "bay"})
				var fl: Variant = w.get("fleet")
				var bay: BotBay = BotBay.of(w, str(site))
				for k: int in int(st.get("need", 1)) - int(st.get("have", 0)):
					if fl and bay:
						(fl as Object).call("build", "scoopie", bay.stand_point())
				await _sec(1.0)
				if str(hp.current_step(site).get("do", "")) == "robot":
					print("%s   %s: robots could not be staged here: the base is woken to go on" % [TAG, tag])
					hp.wake(site, true)
					await _sec(1.5)
			"outposts":
				BeamAudit._rich()
				BeamAudit._at_pad()
				await _case(tag, id, {"kind": "ia", "at": hp.outpost_target()})
				HubPlan.state(site)["outposts"] = int(st.get("need", 1))
				await _sec(1.0)
			"wake":
				BeamAudit._rich()
				BeamAudit._at_pad()
				var lm: Dictionary = hp.landmark(site)
				await _case(tag + " with the price", id, {"kind": "ia", "at": lm.get("pos", null), "node": hp.get("_spot")})
				hp.wake(site, true)
				await _sec(1.5)
			_:
				_log({"case": tag, "error": "unknown far step"})
				return


# --- Goals -------------------------------------------------------------------------------------------

func _part_goals() -> void:
	if BeamAudit.hp.site != 0:
		await BeamAudit._fly(0)
	var g: Goals = ob.goals()
	for i: int in g.chain.size():
		var d: Dictionary = g.chain[i]
		var id: String = str(d.get("id", ""))
		if Homeward.goal_hidden(id):
			continue
		var key: String = str(d.get("key", ""))
		var typ: String = str(d.get("type", "stat"))
		var was: Variant = GameState.stats.get(key, null)
		if typ == "stat" and key in BeamAudit.LOWER_STATS:
			GameState.stats[key] = minf(float(GameState.stats.get(key, 0.0)), float(d.get("target", 1)) - 1.0)
		BeamAudit._goal(id)
		BeamAudit._at_home_spot()
		BeamAudit._rich()
		await _sec(0.3)
		var gi: int = ob.goals().chain.map(func(x: Dictionary) -> String: return str(x.get("id", ""))).find(id)
		if gi >= 0 and ob.goals().value_of(gi) < ob.goals().target_of(gi):
			var exp: Dictionary = BeamAudit._goal_expect(id, typ, key, d)
			var sh: Variant = w.get("shards")
			if exp.get("what", "") == "memory shard" and sh is ShardSystem and not bool((sh as ShardSystem).waypoint(p.global_position).get("surfaced", false)):
				# Buried until its hex is cleaned: the beam stands where it will surface, the job there is
				# cleaning (no E yet). Not a machine goal.
				print("%s   goal %s: the shard is still buried (clean its hex): not a machine goal, not sampled" % [TAG, id])
				exp = {}
			if exp.has("at"):
				var what: String = str(exp.get("what", ""))
				var c: Dictionary = {"kind": "shard", "at": exp["at"]} if what == "memory shard" else {"kind": "bench", "at": exp["at"]} if what.begins_with("workbench") \
					else {"kind": "ia", "at": exp["at"], "hint": "bay" if what == "Bot Bay" else ("rocket" if what.begins_with("rocket") else "")}
				await _case("goal " + id + " (" + what + ")", id, c)
		if was != null and typ == "stat" and key in BeamAudit.LOWER_STATS:
			GameState.stats[key] = maxf(float(was), float(GameState.stats.get(key, 0.0)))


## The yard builds the goals send Lumi to once built (radio, nursery, Locker): each built, its goal on the card.
func _part_yard() -> void:
	if BeamAudit.hp.site != 0:
		await BeamAudit._fly(0)
	var g: Goals = ob.goals()
	# Where each is done: the radio's E; a robot retires from the Locker's builder (Retire; the nursery
	# itself has no E); styling and custom builds in the Locker. The nursery is built too (its goal's own build).
	var want: Dictionary = {"radio_plays": "radio", "robots_retired": "locker", "builder_parts_fitted": "locker", "builder_full_custom": "locker"}
	for extra: String in ["nursery"]:
		if not YardBuilds.built(extra):
			YardBuilds.mark_built(extra)
			YardBuilds.events.built.emit(extra)
	for i: int in g.chain.size():
		var d: Dictionary = g.chain[i]
		var key: String = str(d.get("key", ""))
		if not want.has(key):
			continue
		var b: String = want[key]
		if not YardBuilds.built(b):
			YardBuilds.mark_built(b)
			YardBuilds.events.built.emit(b)
			await _sec(1.0)
		var id: String = str(d.get("id", ""))
		var was: float = float(GameState.stats.get(key, 0.0))
		GameState.stats[key] = minf(was, float(d.get("target", 1)) - 1.0)
		BeamAudit._goal(id)
		BeamAudit._at_home_spot()
		BeamAudit._rich()
		await _case("yard goal " + id + " (" + b + ")", id, {"kind": "ia", "at": so.yard_point(b)})
		GameState.stats[key] = maxf(was, float(GameState.stats.get(key, 0.0)))


# --- One case ----------------------------------------------------------------------------------------

## exp: {kind: bench|ia|scale|bin, at: the audit's own expected place, hint/node: which ia entry}
func _case(tag: String, card: String, exp: Dictionary, refresh: Callable = Callable()) -> void:
	if str(exp["kind"]) == "scale":
		BeamAudit._carry_bale()
	elif str(exp["kind"]) == "bin":
		BeamAudit._chest(0.7)
	await _sec(SETTLE_S)
	await BeamAudit._through_cines(tag)
	_cases += 1
	var rec: Dictionary = {"case": tag, "card_want": card, "card": BeamAudit._card_id(), "kind": exp["kind"], "site": BeamAudit.hp.site}
	var raw: Variant = ob.waypoint_target()
	var shown: Variant = ob.waypoint.get("_target")
	rec["raw"] = _v(raw)
	rec["shown"] = _v(shown)
	rec["situation"] = [str(ob.situation), str(ob.situation_to)]
	rec["step_to"] = str(ob.step_target(ob.current()).get("to", "")) if not ob.current().is_empty() else ""
	rec["chest"] = snappedf(p.compartment.fill / maxf(p.capacity(), 0.001), 0.01)
	rec["carried"] = p.carried.size()
	var tgt: Dictionary = _target(exp)
	if tgt.is_empty():
		rec["error"] = "no expected machine found near %s" % _v(exp.get("at"))
		_log(rec)
		_flag(tag, rec["error"])
		return
	var a: Vector3 = tgt["a"]
	var r: float = tgt["r"]
	rec["machine"] = tgt["id"]
	rec["anchor"] = _v(a)
	rec["reach"] = r
	rec["metric"] = tgt["metric"]
	if raw is Vector3:
		rec["raw_to_anchor"] = snappedf(_dist(raw, a, tgt["metric"]), 0.01)
	if shown is Vector3:
		rec["shown_to_anchor"] = snappedf(_dist(shown, a, tgt["metric"]), 0.01)
	# The line out of the machine: towards the beam's point, else towards the pad/spawn.
	var ref: Vector3 = shown if shown is Vector3 else (raw if raw is Vector3 else BeamAudit._spawn)
	var up: Vector3 = a.normalized()
	var dir: Vector3 = ref - a
	dir = dir - up * dir.dot(up)
	if dir.length() < 0.5:
		dir = BeamAudit._spawn - a
		dir = dir - up * dir.dot(up)
	dir = dir.normalized() if dir.length() > 0.01 else SphereGrid.frame(up).z
	var pts: Dictionary = {}
	pts["in"] = a + dir * maxf(r - EDGE, 0.3)
	pts["out"] = a + dir * (r + EDGE)
	if shown is Vector3:
		pts["beam"] = shown
	var bad: Array[String] = []
	for k: String in ["in", "out", "beam"]:
		if not pts.has(k):
			continue
		var s: Dictionary = await _sample(pts[k], a, tgt, exp, refresh)
		rec[k] = s
		if s["prompt_owner"] != s["e_owner"] and not str(s["e_owner"]).begins_with("scale("):
			bad.append("%s: prompt from %s but E uses %s" % [k, s["prompt_owner"], s["e_owner"]])
	# The ring: 8 bearings round the machine, just inside and just outside its reach. Where another
	# thing in reach is nearer, E goes to it (Interactables.nearest): counted, named.
	var ring_in: int = 0
	var ring_out: int = 0
	var shadow: Dictionary = {}
	for k: int in 8:
		var dk: Vector3 = dir.rotated(up, TAU * k / 8.0)
		var si: Dictionary = await _sample(a + dk * maxf(r - EDGE, 0.3), a, tgt, exp, refresh)
		var so_: Dictionary = await _sample(a + dk * (r + EDGE), a, tgt, exp, refresh)
		ring_in += 1 if bool(si["hit"]) else 0
		ring_out += 1 if bool(so_["hit"]) and float(so_["d"]) >= r - 0.05 else 0  # pushed back inside by a collider: not "outside"
		if not bool(si["hit"]):
			shadow[str(si["e_owner"]) if str(si["e_owner"]) != "" else "(nothing; moved %.1f m)" % float(si["moved"])] = true
	rec["ring_in_hits"] = ring_in
	rec["ring_out_hits"] = ring_out
	rec["ring_in_misses_to"] = shadow.keys()
	if ring_out > 0:
		bad.append("outside its reach on %d of 8 bearings it is still used" % ring_out)
	if not pts.has("beam"):
		bad.append("no beam point")
	elif not bool(rec["beam"]["hit"]):
		bad.append("at the beam (%.1f m from the %s) E/delivery does not reach it (E: %s, prompt '%s')" % [rec["beam"]["d"], tgt["id"], rec["beam"]["e_owner"], rec["beam"]["prompt"]])
	var notes: Array[String] = []
	if not bool(rec["in"]["hit"]) and str(rec["in"]["e_owner"]) != "" and float(rec["in"]["moved"]) < 0.3:
		notes.append("just inside its reach on the approach line, a nearer thing takes E: %s" % rec["in"]["e_owner"])
	elif not bool(rec["in"]["hit"]):
		bad.append("just inside its reach (%.2f m) it is not used (E: %s, prompt '%s'%s)" % [rec["in"]["d"], rec["in"]["e_owner"], rec["in"]["prompt"], ", moved %.1f m" % rec["in"]["moved"] if rec["in"]["moved"] > 0.3 else ""])
	if bool(rec["out"]["hit"]) and float(rec["out"]["d"]) >= r - 0.05:
		bad.append("just outside its reach (%.2f m) it is still used" % rec["out"]["d"])
	rec["verdict"] = "ok" if bad.is_empty() else "FLAG"
	if rec["card"] != card:  # the staged goal folded (already holds) or the card moved on: recorded, not judged
		rec["verdict"] = "skip"
		bad = ["card shows '%s', not '%s': not judged" % [rec["card"], card]]
	rec["why"] = bad
	rec["notes"] = notes
	_log(rec)
	print("%s %s %s: %s reach %.2f m (%s); beam %s m off; ring in %d/8 %s out %d/8; in=%s out=%s beam=%s%s%s" % [TAG, rec["verdict"], tag, tgt["id"], r, tgt["metric"],
		str(rec.get("shown_to_anchor", "-")), ring_in, str(shadow.keys()) if not shadow.is_empty() else "", ring_out, _short(rec["in"]), _short(rec["out"]), _short(rec["beam"]) if rec.has("beam") else "-",
		("  BAD: " + "; ".join(bad)) if not bad.is_empty() else "", ("  NOTE: " + "; ".join(notes)) if not notes.is_empty() else ""])
	if rec["verdict"] == "FLAG":
		_flag(tag, "; ".join(bad))
	BeamAudit._empty_hands()


func _short(s: Dictionary) -> String:
	return "[%.2fm %s E:%s '%s']" % [s["d"], "HIT" if s["hit"] else "miss", s["e_owner"], str(s["prompt"]).strip_edges()]


## The machine the card asks for: anchor, reach, how its reach is measured, an id.
func _target(exp: Dictionary) -> Dictionary:
	var at: Variant = exp.get("at", null)
	match str(exp["kind"]):
		"bench":
			return {"a": so.bench_position(), "r": SliceOrbit.BENCH_RANGE, "metric": "3d", "id": "workbench"}
		"shard":
			return {"a": at, "r": 2.0, "metric": "3d", "id": "shard"} if at is Vector3 else {}
		"scale":
			var dep: Node3D = _depot()
			if dep == null:
				return {}
			return {"a": dep.global_position, "r": float(dep.get("pad_radius")), "metric": "plate", "id": "scale plate", "node": dep}
		"bin":
			var anchor: Vector3 = at if at is Vector3 else p.global_position
			var bn: Node3D = Pace.trash_bin(get_tree(), anchor)
			if bn:
				return {"a": bn.global_position, "r": Pace.BIN_RADIUS, "metric": "ground", "id": "trash bin (dump)", "node": bn}  # Pace.try_dump drops the local-up part
			var dep2: Node3D = _depot()
			return {"a": dep2.call("bin_world"), "r": Pace.BIN_RADIUS, "metric": "ground", "id": "bin_world (dump)"} if dep2 else {}
		"ia":
			var ia: Interactables = w.get("interactables") as Interactables
			var want: Variant = exp.get("node", null)
			var hint: String = str(exp.get("hint", ""))
			var best: Dictionary = {}
			var bd: float = INF
			for e: Dictionary in ia._items:
				var nv: Variant = e["node"]
				if not is_instance_valid(nv) or not (nv as Node3D).is_inside_tree() or not (nv as Node3D).is_visible_in_tree():
					continue
				var n: Node3D = nv
				if want is Node3D:
					if n != want:
						continue
				elif hint == "bay" and not e.has("bay"):
					continue
				elif hint == "rocket" and not (n == BeamAudit.os_.rocket_spot or str(n.get_parent().name).contains("rocket") or str(n.get_parent().name).contains("shuttle")):
					continue
				var en: Callable = e["enabled"]
				if en.is_valid() and not bool(en.call()):
					continue
				var d: float = n.global_position.distance_to(at) if at is Vector3 else 0.0
				if d < bd:
					bd = d
					best = e
			if best.is_empty() or (at is Vector3 and bd > 15.0):
				return {}
			return {"a": (best["node"] as Node3D).global_position, "r": float(best["r"]), "metric": "ground", "id": _ia_name(best), "entry": best}
	return {}


func _depot() -> Node3D:
	var fy: FarYard = FarYard.of(w)
	if fy and BeamAudit.hp.site > 0 and fy.depot(BeamAudit.hp.site) != null and fy.depot(BeamAudit.hp.site).is_inside_tree():
		return fy.depot(BeamAudit.hp.site)
	return w.get("depot") as Node3D


func _ia_name(e: Dictionary) -> String:
	var n: Node3D = e["node"]
	var par: String = str(n.get_parent().name) if n.get_parent() else ""
	var nm: String = str(n.name)
	return ("%s/%s" % [par, nm]) if nm.length() <= 2 or nm.begins_with("@") or nm == "Spot" else nm


func _dist(x: Vector3, a: Vector3, metric: String) -> float:
	if metric == "3d":
		return x.distance_to(a)
	var dv: Vector3 = a - x
	var u: Vector3 = x.normalized()
	return (dv - u * dv.dot(u)).length()


## Lumi stood on the ground at `pt` (empty hands, or a bale / a full chest for the scale / bin).
func _sample(pt: Vector3, a: Vector3, tgt: Dictionary, exp: Dictionary, refresh: Callable) -> Dictionary:
	BeamAudit._empty_hands()
	var gp: Vector3 = so.globe.terrain.ground(pt.normalized())
	var fwd: Vector3 = a - gp
	BeamAudit._stand(gp, a if fwd.length() > 0.3 else gp + SphereGrid.frame(gp.normalized()).z)
	await _phys(10)
	if refresh.is_valid():
		refresh.call()
	var kind: String = str(exp["kind"])
	var fill0: float = 0.0
	if kind == "scale":
		BeamAudit._carry_bale()
	elif kind == "bin":
		BeamAudit._chest(0.7)
		fill0 = p.compartment.fill
	await _phys(14)
	await _sec(0.3)
	var s: Dictionary = {}
	s["moved"] = snappedf(OrbitUp.ground_dist(p.global_position, gp), 0.01)
	s["d"] = snappedf(_dist(p.global_position, a, str(tgt["metric"])), 0.01)
	s["prompt_raw"] = str(p.prompt)
	var hud: Node = w.get("hud")
	var lab: Variant = hud.get("_prompt") if hud else null
	s["prompt"] = str((lab as Label).text) if lab is Label else ""
	s["prompt_owner"] = _prompt_owner()
	s["e_owner"] = _e_owner()
	var reach: TargetReach = TargetReach.for_world(w, true, p)
	s["walkable"] = reach.reach(gp) if reach else "?"
	match kind:
		"bench":
			s["hit"] = s["e_owner"] == "workbench"
		"ia":
			s["hit"] = s["e_owner"] == "ia:" + str(tgt["id"])
		"shard":
			s["hit"] = s["e_owner"] == "shard"
		"scale":
			s["hit"] = p.carried.is_empty()
			s["e_owner"] = "scale(took bale)" if p.carried.is_empty() else s["e_owner"]
		"bin":
			s["hit"] = p.compartment.fill < fill0 - 0.01
			s["fill"] = [snappedf(fill0, 0.01), snappedf(p.compartment.fill, 0.01)]
	BeamAudit._empty_hands()
	return s


## Who owns the prompt now (Patch._update_hints, then SliceOrbit.interact_prompt order).
func _prompt_owner() -> String:
	var pr: String = str(p.prompt)
	if pr == "":
		return ""
	if pr in ["pick_up", "dig", "place"]:
		return pr
	if pr.begins_with("~ "):  # a line to read with no key (a passing robot saying what it does): not E's
		return ""
	if not p.carried.is_empty():
		return "carry:" + pr
	var ia: Interactables = w.get("interactables") as Interactables
	var e: Dictionary = ia.nearest(p.global_position) if ia else {}
	if not e.is_empty():
		var pv: Variant = e["prompt"]
		var t: String = str((pv as Callable).call()) if pv is Callable else str(pv)
		if t != "":
			return "ia:" + _ia_name(e)
	var fs: Variant = w.get("first_seed")
	if fs != null and fs.near_tin(p.global_position):
		return "seed"
	var cmp: Variant = w.get("composter")
	if cmp != null and cmp.near(p.global_position):
		return "composter"
	var sh: Variant = w.get("shards")
	if sh != null and sh.nearby(p.global_position) >= 0:
		return "shard"
	if so.near_bench():
		return "workbench"
	return "other:" + pr.strip_edges().left(40)


## What E would do now (Patch._handle_interact, then SliceOrbit.try_interact order).
func _e_owner() -> String:
	if p.pickup_target():
		return "pick_up"
	if p.detector.can_dig() and p.carried.is_empty():
		return "dig"
	if not p.carried.is_empty():
		return "place" if p.call("_carry_prompt") == "" else "carry:" + str(p.call("_carry_prompt")).strip_edges().left(30)
	var ia: Interactables = w.get("interactables") as Interactables
	var e: Dictionary = ia.nearest(p.global_position) if ia else {}
	if not e.is_empty():
		return "ia:" + _ia_name(e)
	var fs: Variant = w.get("first_seed")
	if fs != null and fs.near_tin(p.global_position):
		return "seed"
	var cmp: Variant = w.get("composter")
	if cmp != null and cmp.near(p.global_position):
		return "composter"
	var sh: Variant = w.get("shards")
	if sh != null and sh.nearby(p.global_position) >= 0:
		return "shard"
	if so.near_bench():
		return "workbench"
	return ""


func _v(x: Variant) -> Variant:
	if x is Vector3:
		var q: Vector3 = x
		return [snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)]
	return null


func _log(rec: Dictionary) -> void:
	if _out:
		_out.store_line(JSON.stringify(rec))
		_out.flush()


func _flag(tag: String, why: String) -> void:
	_flags.append("%s: %s" % [tag, why])
