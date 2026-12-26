class_name HubPurpose
extends Node
## [v6hubs] Runs every hub's purpose (planet/sites/hub_plan.gd, data/planets.json) on the globe:
## - arriving at a far hub (a rocket hop or a walk): its name on screen once, then a small card with
##   the local step (clean N hexes here, repair an outpost, wake the landmark), or only with the
##   name while the goal card asks for something else (goal_elsewhere());
## - E at the hub's landmark once the local steps are done: pays the wake price, restores the hub
##   (SiteManager.set_level(i, 2) + set_built(i)), lights the landmark's beacon, gives the hub's
##   rocket piece, gift and boosts, and stands a field bench by the rocket pad;
## - a woken hub's level then follows its region's clean share (hub_defaults.level_at), so the
##   robots left there restore the town while Lumi is away;
## - the HUD's lines: this base's clean % and progress across the towns (hud_lines()).
## Use: HubPurpose.attach(orbit_sites) once the hop and the site manager exist.
## Dev: --hub-wake=N wakes hub N for free at start; --hub-report prints each hub's line;
## --hub-dev-chain[=T] does a hub's chain and wake after each arrival; --hub-dev-save=T saves;
## --hub-walkthrough[=T] flies to and wakes every main-path hub in order and checks each (HubWalk).

signal woke(site: int)

const POLL_S: float = 0.5
## A woken landmark's gold glow: a short soft cone on the landmark itself. (It was a 110 m column:
## a second beam beside the card's, and over every woken base for good.)
const BEACON_H: float = 7.0
const LANDMARK_REACH_M: float = 11.0  # how near the landmark's foot E wakes it
const LANDMARK_KEEP_M: float = 5.0  # this near, a wake that can be paid keeps E from a bale
const GOLD := Color(1.0, 0.82, 0.42)
const TEAL := Color(0.47, 0.86, 0.78)

var sites: OrbitSites
var so: SliceOrbit
var sm: SiteManager
var planet: String = "verdance"
var site: int = -1          # the hub Lumi is at (-1: between hubs)
var card_text: String = ""  # what the card shows now (tests, the clarity log)
var title_reason: String = ""  # the arrival title's "why we came" line (tests, the walkthrough)
var moment: WakeMoment  # what the landmark does when a base wakes
var jobs: Node  # does the bases' own jobs (chain step "job"): focus() -> Dictionary, use_focus()
var _t: float = 0.0
var _lvl_t: float = 0.0
var _clean_yards := Vector2i.ZERO  # Finished / total once all the planet's yards are awake.
var _spot: Node3D           # the landmark's interact anchor
var _beacon: Node3D
var _way: Waypoint
var _layer: CanvasLayer
const CARD_TOP: float = 72.0  # px, under the compass and its distance (which ends at 70)
var _card: PanelContainer
var _card_title: Label
var _card_body: Label
var _title: Control
var _renewal_title := false
var _new_planet := -1
var _first_orbit := false
var _lm_site: int = -1


static func attach(p_sites: OrbitSites) -> HubPurpose:
	var h := HubPurpose.new()
	h.name = "HubPurpose"
	h.sites = p_sites
	h.so = p_sites.so
	h.sm = p_sites.sm
	h.planet = p_sites.sm.planet_id if p_sites.sm else "verdance"
	p_sites.add_child(h)
	return h


func _ready() -> void:
	HubPlan.active_planet = planet
	if sm == null or not HubPlan.has_plan(planet):
		set_process(false)
		return
	_spot = Node3D.new()
	_spot.name = "LandmarkSpot"
	_spot.visible = false
	add_child(_spot)
	_register_spot()
	_way = Waypoint.new()
	_way.world = so.w
	add_child(_way)
	_way.set_target(null)
	_build_ui()
	sites.hop.hopped.connect(_on_hopped)
	moment = WakeMoment.attach(self)
	_apply_saved()
	if DevHooks.has("wake-show"):  # dev: flies to bases and plays their wakes (tools/wake_preview.gd)
		add_child((load("res://tools/wake_preview.gd") as GDScript).new())
	if DevHooks.has("hub-wake"):
		for s: String in DevHooks.get_s("hub-wake", "").split(",", false):
			wake(int(s), true)
	if DevHooks.has("hub-dev-save"):  # dev: save after T s (a walkthrough across a reload)
		get_tree().create_timer(DevHooks.get_f("hub-dev-save", 30.0)).timeout.connect(func() -> void:
			print("[hubs] dev: saved %s (bases %d/%d, rocket at site %d)" % [SaveManager.save_game(), HubPlan.restored_main(planet), HubPlan.main_total(planet), sites.rocket_site()]))
	if DevHooks.has("hub-report"):
		get_tree().create_timer(DevHooks.get_f("hub-report", 5.0)).timeout.connect(report)
	if DevHooks.has("hub-walkthrough"):  # dev: fly to and wake every main-path hub, check each (planet/sites/hub_walk.gd)
		HubWalk.run_dev(self)


## The landmark's E entry. The site manager (and this node) come up before the yard's Interactables
## exist, so this is retried from _process until it takes (before: E at a landmark did nothing).
func _register_spot() -> bool:
	if _spot_registered:
		return true
	var ia: Variant = so.w.get("interactables")
	if ia is Interactables:
		var e: Dictionary = (ia as Interactables).register(_spot, LANDMARK_REACH_M, landmark_prompt, use_landmark, func() -> bool: return _spot.visible and not sites.hop.flying,
			func() -> Dictionary: return HubPlan.wake_cost(planet))
		(ia as Interactables).mark_build(e, false, LANDMARK_KEEP_M, func() -> bool: return can_wake(site) and not needs_supply_upgrade(site))
		_spot_registered = true
	return _spot_registered


var _spot_registered: bool = false


func _exit_tree() -> void:
	if HubPlan.active_planet == planet:
		HubPlan.active_planet = ""


## A loaded save: the woken hubs count for the planet again and stand at their level.
func _apply_saved() -> void:
	for e: Dictionary in HubPlan.entries(planet):
		var i: int = int(e["site"])
		if i > 0 and i < sm.sites.size() and HubPlan.woken(i):
			sm.set_built(i)
			if sm.levels[i] < 2:
				sm.set_level(i, 2)


# --- Where Lumi is ---------------------------------------------------------------------------------

func _current_site() -> int:
	var hf: HubFrame = so.hub_frame
	if hf and hf.hub >= 0:
		return hf.hub
	return -1


func _process(delta: float) -> void:
	_t += delta
	if _t < POLL_S:
		return
	_t = 0.0
	_register_spot()
	var now: int = -1 if sites.hop.flying else _current_site()
	if now != site:
		site = now
		if site >= 0:
			_enter(site, false)
	_lvl_t += POLL_S
	if _lvl_t >= 3.0 and not (moment and moment.playing()):  # a base is not built anew in the middle of its waking
		_lvl_t = 0.0
		_update_levels()
	_refresh()


func _on_hopped(to_i: int) -> void:
	site = to_i
	_enter(to_i, true)
	_refresh()


func _enter(i: int, by_rocket: bool) -> void:
	var e: Dictionary = HubPlan.entry(planet, i)
	if e.is_empty():
		return
	if HubPlan.is_home(planet, i) and not by_rocket:
		return  # the start of the game, or a walk back: nothing to announce
	var st: Dictionary = HubPlan.state(i)
	var first: bool = not bool(st.get("seen", false))
	if first:
		st["seen"] = true
		st["base"] = clean_cells(i)
		if not HubPlan.is_home(planet, i):
			GameState.inc_stat("hubs_seen")  # goal steps: "fly to the next hub" = stat hubs_seen >= n
	if by_rocket or first:
		var report := ""
		var return_cell := -1
		if by_rocket and (not first or HubPlan.is_home(planet, i)) and sites and so and so.crews:
			var cell := int(sm.sites[i]["cell"])
			if not sites.arriving_from_orbit:
				report = so.crews.take_return_report(cell)
			elif i == 0 and _new_planet < 0:
				# Consume the yard shift before the landing save. The next
				# nearby check would otherwise repeat it after Continue.
				return_cell = cell
		if report.is_empty():
			show_title(i, first)
		else:
			_present_title(i, first, false, report)
		if return_cell >= 0:
			so.crews.announce_return(return_cell, HubPlan.hub_name(planet, i))
		if first and not HubPlan.is_home(planet, i):  # [clarity] the arrival's sting is its one sound: no chime from "Fly to the next base" finishing under it
			Objectives.quiet_until_ms = Time.get_ticks_msec() + 3000
	if DevHooks.has("hub-dev-chain") and i > 0:
		_dev_chain(i)


# --- Progress ----------------------------------------------------------------------------------------

## Clean junk cells of hub i's region (water and hub ground left out).
func clean_cells(i: int) -> int:
	return sm.region_counts(i).x if i >= 0 else 0


## New clears since first arrival, plus the number of dirty land hexes left.
## A Fabricator crew can finish a region before Lumi ever sets foot there.
func _local_counts(i: int) -> Vector2i:
	var st: Dictionary = HubPlan.peek(i)
	if not st.has("base") or sm == null or sm.cells == null or i < 0 or i >= sm.regions.size():
		return Vector2i(0, -1)
	var counts: Vector2i = sm.region_counts(i)
	return Vector2i(maxi(0, counts.x - int(st["base"])), counts.y - counts.x)


func cleaned_here(i: int) -> int:
	return _local_counts(i).x


func _outposts_here(i: int) -> int:
	var op: Variant = so.w.get("outposts")
	var kept: int = int(HubPlan.peek(i).get("outposts", 0))
	if op is Outposts and (op as Outposts).hub_index == i:
		return maxi(kept, (op as Outposts).repaired_count())
	return kept


## The hub's steps with their progress: [{do, have, need, done}].
func steps(i: int) -> Array:
	var out: Array = []
	var ok_so_far: bool = true
	var local: Vector2i = Vector2i(-1, -1)
	for s: Dictionary in HubPlan.chain(planet, i):
		var d: Dictionary = {"do": str(s["do"]), "have": 0, "need": 1, "done": false}
		match str(s["do"]):
			"clean":
				d["need"] = int(s.get("hexes", 8))
				# [v9c] Kept at its best: junk coming back onto a cleaned hex here must not take the
				# count back down, even after the wake was ready.
				if local.x < 0:
					local = _local_counts(i)
				var best: int = int(HubPlan.peek(i).get("clean_best", 0))
				# Ask only for what is left. Once the region is spotless, remember
				# the full target so returning litter cannot reopen a finished step.
				var now_c: int = int(d["need"]) if local.y == 0 else mini(local.x, int(d["need"]))
				if now_c > best and HubPlan.seen(i):
					HubPlan.state(i)["clean_best"] = now_c
				if local.y >= 0 and local.x + local.y > 0:
					d["need"] = mini(int(d["need"]), local.x + local.y)
				d["have"] = mini(maxi(now_c, best), int(d["need"]))
			"outposts":
				d["need"] = int(s.get("count", 1))
				d["have"] = mini(_outposts_here(i), int(d["need"]))
				HubPlan.state(i)["outposts"] = int(d["have"])
			"build":  # [v10base] this base's own machine on its marked spot (FarYard)
				d["id"] = str(s.get("id", "bench"))
				d["have"] = 1 if FarYard.is_built(i, str(d["id"])) else 0
			"robot":  # this base's own robots, built at its Bot Bay
				d["need"] = int(s.get("count", 1))
				d["have"] = robots_at(i)
				d["kind"] = _asked_kind(s)
				if d["kind"] != "":
					d["have"] = _of_kind(i, str(d["kind"]))
				d["have"] = mini(int(d["have"]), int(d["need"]))
			"job":  # work only this base has
				var count: Vector2i = HubPlan.job_count(i, s)
				d["id"] = str(s.get("id", ""))
				d["step"] = s
				d["have"] = count.x
				d["need"] = count.y
			"wake":
				d["have"] = 1 if HubPlan.woken(i) else 0
		d["done"] = HubPlan.woken(i) or int(d["have"]) >= int(d["need"])
		d["open"] = ok_so_far and not bool(d["done"])
		ok_so_far = ok_so_far and bool(d["done"])
		out.append(d)
	return out


## The step to do now at hub i ({} when the hub is woken or has no chain).
func current_step(i: int) -> Dictionary:
	for d: Dictionary in steps(i):
		if not bool(d["done"]):
			return d
	return {}


func can_wake(i: int) -> bool:
	return str(current_step(i).get("do", "")) == "wake"


## A walker might wake two optional towns before finding the lift coil.
## Never require an upgrade to a ship that cannot yet be built.
func needs_supply_upgrade(i: int) -> bool:
	return HubPlan.at_limit(planet) and not (i == FarYard.rocket_base(planet) and not Hub.rocket_built())


## Lumi has landed, but the yard's machines and marked spots are still being put in place (up to a
## minute on a slow computer): nothing here can be built yet.
func yard_coming(i: int) -> bool:
	var yard := FarYard.of(so.w) if so and so.w else null
	return yard != null and i == site and i > 0 and yard.spot_point(i, FarYard.BIN) == null


func step_text(i: int, d: Dictionary) -> String:
	match str(d.get("do", "")):
		"clean":
			if int(d["need"]) == 1:
				return tr_n("Clean %d hex first.", "Clean %d hexes first.", 1) % 1
			# [v10base] It names the landmark and says what the cleaning is for ("Dig the landmark
			# out" read as a buried thing to find: owner playtest 3 #101).
			return tr("Clean hexes here to wake the %s: %d / %d") % [HubPlan.landmark_name(planet, i), int(d["have"]), int(d["need"])]
		"outposts":
			return tr("Repair an outpost here: %d / %d") % [int(d["have"]), int(d["need"])]
		"build":
			if str(d.get("id", "")) == FarYard.BIN:
				if yard_coming(i):
					return tr("This yard is still being set up. One moment.")
				return tr("Build the trash bin on the marked spot.")
			return tr("Build on the marked spot: %s (%s)") % [FarYard.title(str(d.get("id", "bench"))), Currencies.cost_text(FarYard.cost(planet, str(d.get("id", "bench"))))]
		"robot":
			if d.get("kind", "") != "":
				return tr("Build a %s at the Bot Bay") % tr(str(Economy.robots[d["kind"]].name))
			if int(d.get("need", 1)) <= 1:
				return tr("Build a robot at the Bot Bay")
			return tr("Build robots at the Bot Bay: %d / %d") % [int(d["have"]), int(d["need"])]
		"job":
			return tr(str((d["step"] as Dictionary).get("text", ""))) % [int(d["have"]), int(d["need"])]
		"wake":
			if needs_supply_upgrade(i):
				return tr("Upgrade the rocket, then wake the %s") % HubPlan.landmark_name(planet, i)
			return tr("Wake the %s (%s)") % [HubPlan.landmark_name(planet, i), Outposts.cost_text(HubPlan.wake_cost(planet))]
	return ""


# --- The landmark ------------------------------------------------------------------------------------

## World transform of hub i's landmark foot and its top ({} until its town is built).
func landmark(i: int) -> Dictionary:
	return _resolve_landmark(i, false)


## A line about the thing itself needs its model. Other callers can still use the point by the pad.
func built_landmark(i: int) -> Dictionary:
	return _resolve_landmark(i, true)


func _resolve_landmark(i: int, require_model: bool) -> Dictionary:
	var p: SitePrefab = sm.prefab(i)
	if p == null or not p.is_built or not p.is_inside_tree():
		return {}
	if require_model and (p.is_queued_for_deletion() or not is_instance_valid(p.content)
			or p.content.is_queued_for_deletion() or not p.content.is_visible_in_tree()):
		return {}
	if p.content:
		for c: Node in p.content.get_children():
			if require_model and (c.is_queued_for_deletion() or (c is Node3D and not (c as Node3D).is_visible_in_tree())):
				continue
			var dr: Variant = c.get("dressing")
			if dr is StreetDressing and (dr as StreetDressing).is_inside_tree():
				var info: Dictionary = (dr as StreetDressing).landmark_info()
				if str(info["kind"]) != "":
					var xf: Transform3D = (dr as StreetDressing).global_transform
					var top: Vector3 = info["top"]
					if top == Vector3.ZERO:
						top = (info["pos"] as Vector3) + Vector3(0, 14.0, 0)
					return {"pos": xf * (info["pos"] as Vector3), "top": xf * top, "up": xf.basis.y.normalized()}
			# [planet-looks] A prefab planet's own landmark: a content child with landmark_info() ->
			# {kind, pos, top} in its own local space (StreetDressing's shape), e.g. TideSite's crane.
			if c is Node3D and c.has_method("landmark_info") and (c as Node3D).is_inside_tree():
				var li: Variant = c.call("landmark_info")
				if li is Dictionary and str((li as Dictionary).get("kind", "")) != "" and (li as Dictionary).get("pos") is Vector3:
					var cx: Transform3D = (c as Node3D).global_transform
					var lp: Vector3 = (li as Dictionary)["pos"]
					var lt: Vector3 = (li as Dictionary).get("top", Vector3.ZERO) if (li as Dictionary).get("top") is Vector3 else Vector3.ZERO
					if lt == Vector3.ZERO:
						lt = lp + Vector3(0, 14.0, 0)
					return {"pos": cx * lp, "top": cx * lt, "up": cx.basis.y.normalized()}
			# [planet-ochre] A prefab planet's site names its own landmark (site-local pos and top):
			# OchreSites sets meta "landmark" on the site node it builds.
			if c is Node3D and c.has_meta("landmark") and (c as Node3D).is_inside_tree():
				var lm: Dictionary = c.get_meta("landmark")
				var sx: Transform3D = (c as Node3D).global_transform
				return {"pos": sx * (lm["pos"] as Vector3), "top": sx * (lm["top"] as Vector3), "up": sx.basis.y.normalized()}
	if require_model:
		return {}
	var pad: Transform3D = sm.pad_xf(i)
	var at: Vector3 = pad * Vector3(-9.0, 0.0, -6.0)
	return {"pos": at, "top": at + pad.basis.y * 10.0, "up": pad.basis.y.normalized()}


## "~ " is a line to read, with no key: without a prefix the HUD shows nothing (HUD._prompt_text).
func landmark_prompt() -> String:
	if site < 0 or HubPlan.woken(site):
		return ""
	var d: Dictionary = current_step(site)
	if str(d.get("do", "")) == "wake" and needs_supply_upgrade(site):
		return "~ " + limit_text()
	if str(d.get("do", "")) == "wake":
		return tr("E   Wake the %s  (%s)") % [HubPlan.landmark_name(planet, site), Outposts.cost_text(HubPlan.wake_cost(planet))]
	return "~ " + tr("%s: asleep. %s") % [HubPlan.landmark_name(planet, site), step_text(site, d)]


## Why one more base can't be restored yet (the rocket's tier).
func limit_text() -> String:
	return tr("The rocket can supply only %d bases. Upgrade it at the workbench.") % HubPlan.rocket_limit()


func use_landmark() -> void:
	if site < 0 or HubPlan.woken(site):
		return
	if not can_wake(site):
		EventBus.toast.emit(step_text(site, current_step(site)), "info")
		return
	if needs_supply_upgrade(site):
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(limit_text(), "hint")
		return
	var cost: Dictionary = HubPlan.wake_cost(planet)
	if not GameState.can_afford_all(cost):
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(tr("Waking the %s needs %s.") % [HubPlan.landmark_name(planet, site), Outposts.cost_text(cost)], "hint")
		return
	wake(site)


## Restores hub i (free: no price, the dev hook and tests). Returns whether it woke now.
func wake(i: int, free: bool = false) -> bool:
	if i <= 0 or i >= sm.sites.size() or HubPlan.woken(i) or HubPlan.entry(planet, i).is_empty():
		return false
	if not free and not GameState.spend_all(HubPlan.wake_cost(planet)):
		return false
	var st: Dictionary = HubPlan.state(i)
	if not st.has("base"):
		st["seen"] = true
		st["base"] = clean_cells(i)
	var lines: Array[String] = HubPlan.wake(planet, i)
	sm.set_built(i)
	sm.set_level(i, maxi(2, sm.levels[i]))
	var tl: String = HubPlan.trade_line()  # the per-hub multiplier (v6pace's Hub.trade_mult, off SiteManager.built)
	if tl != "":
		lines.append(tl)
	if moment == null or not moment.begin(i):  # what its landmark does (planet/sites/wake/), with the stinger in it
		WakeMoment.sting()
	Objectives.quiet_until_ms = Time.get_ticks_msec() + 3000  # [clarity] ...so the finished "Wake base N" step plays no chime on top of it
	HubPlan.opt_static("res://systems/tunes.gd", "play_moment", ["base_restored"])  # v6sound: a song for the moment, once one is marked
	EventBus.shake_requested.emit(0.25)
	# [v13goals] [calm] The wake was six toasts at once. One toast: the line, then what it gave on one row under it.
	var head: String = WakeMoment.line(planet, i)
	if head == "":
		head = tr("%s is awake. %s keeps cleaning after you leave.") % [HubPlan.landmark_name(planet, i), HubPlan.hub_name(planet, i)]
	# [clarity] The wake is one moment: one line. It says the base is awake and, under it, the one
	# thing Lumi came for (the rocket piece). The row of everything else it gave (cubes, boosts, the
	# trade line) ran over three more lines on the bar; the counters and the card show those.
	EventBus.toast.emit(wake_line(head, lines), "story")
	print("[hubs] woke site %d (%s): level %d, bases %d/%d, gave %s" % [i, str(HubPlan.entry(planet, i).get("id", "")), sm.levels[i], HubPlan.restored_main(planet), HubPlan.main_total(planet), str(lines)])
	woke.emit(i)
	_lm_site = -1
	_refresh()
	return true


## [clarity] The wake's one toast: the line, and the first thing the base gave under it.
static func wake_line(head: String, gave: Array[String]) -> String:
	return head + ("\n" + gave[0] if not gave.is_empty() else "")


## A woken hub's level follows its region's clean share (2 at the wake, then level_at).
func _update_levels() -> void:
	var at: Variant = HubPlan.defaults(planet).get("level_at", [0.2, 0.45, 0.75])
	var entries := HubPlan.entries(planet)
	var awake := 1  # Landing Yard has no wake or automatic level.
	var clean := 0
	for e: Dictionary in entries:
		var i: int = int(e["site"])
		if i <= 0 or i >= sm.sites.size() or not HubPlan.woken(i):
			continue
		var share: float = sm.region_clean(i)
		awake += 1
		TownEvenings.note(i, share, planet)
		if share >= 1.0:
			clean += 1
		var lv: int = 2
		if at is Array:
			for th: Variant in at:
				if share >= float(th):
					lv += 1
		lv = clampi(lv, 2, 5)
		if lv > sm.levels[i]:
			sm.set_level(i, lv)
			if moment:
				moment.grown(i)
			if i == site:
				EventBus.toast.emit(tr("%s grows: level %d.") % [HubPlan.hub_name(planet, i), lv], "info")
	if not TownEvenings.town(0, planet).is_empty() and not TownEvenings.peek(0).get("due", false):
		TownEvenings.note(0, sm.region_clean(0), planet)
	# Reuse the level survey, including side towns. Empty regions have zero
	# share. Only the home region needs an extra count on this three-second tick.
	_clean_yards = Vector2i.ZERO
	if awake == entries.size() and PlanetSteps.guided(planet):
		if sm.region_clean(0) >= 1.0:
			clean += 1
		_clean_yards = Vector2i(clean, awake)


# --- Robots (v6crew's SphereCrew.hub_summary when present) ------------------------------------------

## A chain's robot step may name the robot its base needs ("kind": a water robot where the trash
## lies in the sea). Until its plans are in, any robot will do.
static func _asked_kind(step: Dictionary) -> String:
	var kind: String = str(step.get("kind", ""))
	return kind if Economy.robots.has(kind) and Research.robot_unlocked(kind) else ""


func _of_kind(i: int, kind: String) -> int:
	var crew: SphereCrew = so.crews.crew if so.crews else null
	if crew == null:
		return 0
	return crew.hub_robots(int(sm.sites[i]["cell"])).filter(func(u: Dictionary) -> bool: return str(u.get("type", "")) == kind).size()


func crew_summary(i: int) -> Dictionary:
	var crew: Variant = so.crews.crew if so.crews else null
	if crew == null or i < 0 or i >= sm.sites.size():
		return {"robots": 0}
	var cell: int = int(sm.sites[i]["cell"])
	if (crew as Object).has_method("hub_summary"):
		var v: Variant = (crew as Object).call("hub_summary", cell)
		if v is Dictionary:
			return v
	var n: int = 0
	for u: Dictionary in (crew as SphereCrew).robots():
		if int(u.get("hub", -1)) == cell:
			n += 1
	return {"robots": n}


## How many robots belong to base i, without the rest of crew_summary: that walks every waiting bale,
## which made a long frame of it several times a minute late in the game.
func robots_at(i: int) -> int:
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	if crew == null or i < 0 or i >= sm.sites.size():
		return 0
	return crew.hub_robots(int(sm.sites[i]["cell"])).size()


func crew_line(i: int) -> String:
	var s: Dictionary = crew_summary(i)
	var n: int = int(s.get("robots", 0))
	# A woken town keeps cleaning between local visits. Keep the same units
	# after hiring, and let a missing-hauler warning take the rate's place.
	# On arrival site can update before nearest, so check both.
	if i > 0 and sm != null and i != site and i != sm.nearest and i < sm.built.size() and sm.built[i] != 0 \
			and HubPlan.woken(i) and str(s.get("delivery", "")) == "":
		var counts := sm.region_counts(i)
		var per_min := BaseKeepers.rate(sm.levels[i] if i < sm.levels.size() else 1, n) * BaseKeepers.late_pace(sm.planet_id)
		if counts.x < counts.y and per_min > 0.0:
			if n == 0:
				return tr("Cleans by itself · %.1f hexes/min") % per_min
			per_min += float(s.get("active_hexes_per_hour", 0.0)) / 60.0
			var working := int(s.get("working", n))
			return tr("%s · about %.1f hexes/min total") % [CrewTalk.working_line(working, n - working), per_min]
	if i > 0 and n <= 0:
		return ""
	if str(s.get("text", "")) != "":
		return str(s["text"])
	return tr_n("%d robot working", "%d robots working", n) % n if n > 0 else ""


# --- What the HUD and the picker show ---------------------------------------------------------------

## The town type as built: the data's `town`, or a harbour where the lake reaches into the town.
func town_name(i: int) -> String:
	var actual: String = ""
	if PlanetCfg.uses_towns(planet) and i > 0 and i < sm.sites.size():  # [v7planet] towns kit: harbours
		if not _harbour.has(i):
			_harbour[i] = VerdanceSite.is_harbour(sm.water_fn(i))
		if bool(_harbour[i]):
			actual = "harbour"
	return HubPlan.town_name(planet, i, actual)


var _harbour: Dictionary = {}


## After a visit, give the next local task and its price before the player flies back.
func status_text(i: int) -> String:
	var evening: String = TownEvenings.status(i, planet)
	if evening != "":
		return evening
	if HubPlan.is_home(planet, i):
		return tr("Home: %s%% clean") % HUD.fmt_area_pct(sm.region_clean(i))
	if HubPlan.woken(i):
		return tr("Awake: %s%% clean") % HUD.fmt_area_pct(sm.region_clean(i))
	if not HubPlan.seen(i):
		return tr("New")
	var d: Dictionary = current_step(i)
	if str(d.get("do", "")) == "clean":  # "Asleep: 0 / 4" did not say 0 of 4 what
		return tr("Asleep: %d of %d hexes clean") % [int(d.get("have", 0)), int(d.get("need", 1))]
	return step_text(i, d)


## The site supplying the location line, including the nearest between yards.
func hud_site() -> int:
	return site if site >= 0 else (sm.nearest if sm and sm.nearest >= 0 else 0)


## The HUD's two lines on a planet with a hub plan: {"field", "frac", "planet"}.
func hud_lines() -> Dictionary:
	var i := hud_site()
	if not sm or (HubPlan.has_plan(planet) and not HubPlan.is_home(planet, i) and not HubPlan.seen(i) and not HubPlan.woken(i)):
		return {}
	var nm: String = HubPlan.hub_name(planet, i)
	if nm == "":
		return {}
	var share: float = sm.region_clean(i)
	var planet_name := tr(str(Economy.planet.get("name", "Verdance"))).to_upper()
	var progress: String
	if _clean_yards.y > 0:
		progress = planet_name + "   " + tr("%d of %d bases clean") % [_clean_yards.x, _clean_yards.y]
	else:
		var awake := HubPlan.awake_progress(planet)
		progress = tr("%s   BASES %d/%d") % [planet_name, awake.x, awake.y]
	return {
		"field": tr("%s   %s%% CLEAN") % [nm.to_upper(), HUD.fmt_area_pct(share)],
		"frac": share,
		"planet": progress,
	}


## [v9c] The ruined outpost of the station Lumi is at that the chain still asks for (its pad),
## else null: the beam stands on it during the "Repair an outpost here" step.
func outpost_target() -> Variant:
	return outpost_focus().get("pos", null)


## Where the base's own job goes on: {pos, text} and, while a hex is in the way, {hex, have, need}
## in percent ({} when the base has no such job now, or its spots are still being laid out).
func job_focus() -> Dictionary:
	return jobs.call("focus") if is_instance_valid(jobs) and site > 0 else {}


## The crew may have cleared a ruin while Lumi was away. Prefer a repair
## that can be made now, then the nearest sign among equally ready ruins.
func outpost_focus() -> Dictionary:
	var op: Variant = so.w.get("outposts")
	if site <= 0 or not (op is Outposts) or (op as Outposts).hub_index != site:
		return {}
	var o: Outposts = op as Outposts
	var p: Patch = so.w.get("patch") as Patch
	var best := -1
	var sign := Vector3.ZERO
	var threshold := o.clean_needed()
	var fraction := 0.0
	var bd: float = INF
	for k: int in mini(o.items.size(), o.spots.size()):
		if o.level_of(k) >= 1 or not is_instance_valid(o.items[k]) or not o.items[k].is_inside_tree():
			continue
		var it: Outpost = o.items[k]
		var at: Vector3 = it.anchor.global_position if it.anchor and it.anchor.is_inside_tree() else it.global_position  # where E reaches it
		var dd := at.distance_squared_to(p.global_position) if p else 0.0
		var cleared := o.clean_fraction(k)
		if fraction >= threshold and cleared < threshold:
			continue
		if dd < bd or (fraction < threshold and cleared >= threshold):
			bd = dd
			fraction = cleared
			best = k
			sign = at
	if best < 0:
		return {}
	if fraction < threshold:
		return {"pos": sign, "hex": int(o.spots[best]["hex"]), "have": floori(fraction * 100.0),
			"need": roundi(threshold * 100.0)}
	return {"pos": sign, "price": o.repair_cost(best)}


## [v10base] Where to stand for the base's "build" step (in front of its marked spot) or its
## "robot" step (in front of its Bot Bay), or null.
func build_target() -> Variant:
	var d: Dictionary = current_step(site) if site > 0 else {}
	if str(d.get("do", "")) == "robot":  # in front of this base's Bot Bay
		var bay: BotBay = BotBay.of(so.w, str(site))
		return bay.stand_point() if bay and bay.is_visible_in_tree() else null
	if str(d.get("do", "")) != "build":
		return null
	var fy: FarYard = sites.get_node_or_null("FarYard") as FarYard
	return fy.spot_point(site, str(d.get("id", "bench"))) if fy else null


## For goal steps (story/objectives.gd step targets): where the beam should stand for
## "rocket" (the parked rocket: fly to the next hub, or upgrade it) and "landmark" (the landmark of
## the far hub Lumi is at). Null when there is nothing to point at.
func goal_target(kind: String) -> Variant:
	match kind:
		"rocket":
			if sites.rocket_spot and sites.rocket_spot.visible:
				return sites.rocket_spot.global_position
			# A long walk unloads the parked ship. Its pad stays on the survey.
			if sm and not sm.sites.is_empty() and sites.rocket_unlocked():
				return sm.pad_xf(sites.rocket_site()).origin
			return null
		"landmark":
			var lm: Dictionary = landmark(site) if site > 0 else {}
			return lm["pos"] if not lm.is_empty() else null
	return null


## Where the workbench is for Lumi now: the far base's own bench once it is built on its marked
## spot (planet/sites/far_yard.gd), else null (the home bench).
func bench_point() -> Variant:
	var fy: FarYard = sites.get_node_or_null("FarYard") as FarYard
	return fy.bench_point() if fy and site > 0 else null


func _refresh() -> void:
	var far: bool = site > 0 and not HubPlan.entry(planet, site).is_empty()
	var lm: Dictionary = landmark(site) if far else {}
	# The landmark's anchor, beacon and beam.
	_spot.visible = far and not lm.is_empty() and not HubPlan.woken(site)
	if not lm.is_empty():
		_spot.global_position = lm["pos"]
	var d := current_step(site) if far else {}
	var ready_now: bool = not lm.is_empty() and d.get("do") == "wake"
	var guided := far and _card_says_it()
	# [clarity] ONE beam in the world: the card's (Objectives.waypoint). This one stood on the
	# landmark next to it whenever the base could be woken. It only shows while the card's beam
	# has nowhere to point.
	# [beam] Owner, 8 Dec: the purple beam points only when there is a mission. It stood on the
	# landmark while the card named another goal with no place ("Pet a stray cat"): now only while
	# the card has no step at all, and never while the card's own guide is off (a flight, a list).
	_way.set_target(lm["pos"] if ready_now and _card_empty() else null)
	# One guide at a time (the guidance run counted "beam, landmark mark" 51 times at the far bases):
	# the landmark's mark and the woken landmark's glow step back while any beam draws.
	# A title hides the mission marker. Do not briefly direct Lumi to
	# the landmark while the first local job is still taking its place.
	var beam_up := beacon_waits()
	_show_beacon(far and not lm.is_empty() and HubPlan.woken(site) and not beam_up, lm)
	# Reaching a block, lifting a bale or opening the Bay briefly hides
	# the trail. Keep that pause quiet until the landmark is the next job.
	_show_mark(_spot.visible and not beam_up and _landmark_due(guided, ready_now), lm)
	# The card.
	var title: String = ""
	var body: String = ""
	var elsewhere: bool = far and goal_elsewhere()
	# A base that is awake has no work of its own left, so it never adds a second order.
	var quiet: bool = elsewhere and (d.is_empty() or not begun(site))
	if far:
		title = HubPlan.hub_name(planet, site)
		if quiet:
			pass
		elif not d.is_empty():
			body = step_text(site, d)
		else:
			var nx: int = HubPlan.next_site(planet)
			if not sites.rocket_unlocked():
				# The objective card owns the first rocket build at Garden Row.
				body = ""
			elif nx >= 0 and HubPlan.is_main(planet, nx) and HubPlan.at_limit(planet) and not HubPlan.seen(nx):
				# [v14travel] the next base is locked in the rocket's list until the rocket's next tier:
				# "take the rocket to X" sent the player to a Fly button that is off
				body = limit_text()
			elif nx >= 0 and HubPlan.is_main(planet, nx):
				body = tr("This base is awake. Next: fly to %s.") % HubPlan.hub_name(planet, nx)
			elif HubPlan.is_main(planet, site) and HubPlan.restored_main(planet) >= HubPlan.main_total(planet):
				# [v9c] The drive is built from this rocket's list (E, Other planets); "fly home" sent
				# the player away from the rocket the card's beam stands on.
				if Homeward.drive() < 5 and Homeward.current_planet() == 0 and not Homeward.ends_here():
					body = Homeward.departure_blocker(0)
					if body == "":
						body = tr("All %d bases are awake. Build the drive at the rocket.") % HubPlan.main_total(planet)
				else:
					body = status_text(site)
	card_text = (title + ": " + body) if body != "" else (title if quiet and not d.is_empty() else "")
	# [clarity] ONE card: while the objective card is on this base's own step ("Wake base N": it shows
	# this same line and count, Objectives._far_step) or on the flight this line names, the station's
	# card stays away. When the objective card is about something else, this one is the base's name,
	# and its job once Lumi is at work here.
	_card.visible = card_text != "" and so.w.get("launching") != true and not (_title != null and is_instance_valid(_title)) and (elsewhere or not guided) and not StoryScene.busy(so.w) and not Races.on_screen(so.w)  # no card over a film; the name first, then the step
	if _card.visible:
		_card.offset_top = CARD_TOP * ReadableUI.drawn()  # under the compass, however large that is drawn
		_card_title.text = title.to_upper()
		_card_body.text = body
		_card_body.visible = body != ""
		keep_readable(_card_title)
		keep_readable(_card_body)
		_fit_body()


## A long job in large letters takes a second line: at Text size 130% it ran under the goal card beside it.
func _fit_body() -> void:
	var half := (_card.get_parent() as Control).size.x * 0.5 - HudReadable.SAFE - ObjectiveCard.W * Settings.hud_factor() - TITLE_GAP
	var room := 2.0 * clampf(half, WorldBanner.NARROW * 0.5, WorldBanner.WIDE * 0.5) - _card.get_theme_stylebox("panel").get_minimum_size().x
	var line := _card_body.get_theme_font("font").get_string_size(_card_body.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _card_body.get_theme_font_size("font_size")).x
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if line > room else TextServer.AUTOWRAP_OFF
	_card_body.custom_minimum_size.x = room if line > room else 0.0


## [base-card] The card is see-through, and a mast or a ladder behind it ran through its thin letters.
## Every letter gets a firm dark edge and a wide soft shadow, in the card's own dark, so it stands apart
## from whatever is behind, a bright noon or a lamp at night. Shares of the letters' height: they grow
## with Text size. The card itself (its plate, colours, sizes) stays as it was.
const EDGE_SHARE: float = 0.45  # an outline is drawn about a quarter of its number wide: some 1.75 px at 15 px
const EDGE_ALPHA: float = 0.9
const SHADE_SHARE: float = 0.75
const SHADE_ALPHA: float = 0.4


static func keep_readable(label: Label) -> void:
	var px: int = label.get_theme_font_size("font_size")
	var edge: int = ceili(px * EDGE_SHARE)
	if label.has_theme_constant_override("outline_size") and label.get_theme_constant("outline_size") == edge:
		return
	label.add_theme_constant_override("outline_size", edge)
	label.add_theme_color_override("font_outline_color", Color(ObjectiveCard.PLATE, EDGE_ALPHA))
	label.add_theme_constant_override("shadow_outline_size", ceili(px * SHADE_SHARE))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_color_override("font_shadow_color", Color(ObjectiveCard.PLATE, SHADE_ALPHA))


func _landmark_due(guided: bool, ready: bool) -> bool:
	if not guided or not PlanetSteps.guided(planet):
		return true
	return ready and not needs_supply_upgrade(site) and GameState.can_afford_all(HubPlan.wake_cost(planet))


func _objectives() -> Objectives:
	return so.w.get("objectives") as Objectives if so and so.w else null


## [beam] True when the objective card shows no step (it owns the one beam whenever it does).
func _card_empty() -> bool:
	var ob: Objectives = _objectives()
	return ob != null and ob.current().is_empty() and not ob.guide_off()


## The objective card owns station steps and the route after the last main base.
func _card_says_it() -> bool:
	var ob: Objectives = _objectives()
	if ob == null:
		return false
	var def: Dictionary = ob.current()
	if def.has("_ending") or str(def.get("key", "")) in ["hubs_woken", "hubs_seen"]:
		return true
	# On Ochre this trip is optional while the survey fills. Juno names
	# the next reward and the objective keeps the flight advice available.
	if Objectives.yard_survey(def) and HubPlan.woken(site) and not HubPlan.at_limit(planet):
		return true
	# At a repaired main base the next step may still be research, a
	# base level or a rocket upgrade. Leave the route to the objective.
	if not def.is_empty() and HubPlan.is_main(planet, site) and HubPlan.woken(site):
		return true
	# Once the main route is awake this card would leap ahead to the
	# departure requirement (15%) during the 10% and 13% missions.
	# Keep the main goal in charge through hints and price changes.
	return not def.is_empty() and HubPlan.is_main(planet, site) and HubPlan.restored_main(planet) >= HubPlan.main_total(planet)


## One order at a time, the same rule on every planet: true while the goal card asks for something that
## is not done at this base. It said "Build the signal tower" (at home) while the small card under the
## compass said "Build the trash bin on the marked spot." Then the small card only names the base, until
## Lumi has begun here (begun()): from there on the base's list is what he is doing.
func goal_elsewhere() -> bool:
	var ob: Objectives = _objectives()
	if ob == null or Settings.hud_mode == Settings.HudMode.HIDDEN:
		return false  # HUD "Hidden" takes the goal card off the screen: this card is the only order then, as before
	var def: Dictionary = ob.current()
	if def.is_empty():  # no goal yet: the restart checklist may stand in its place
		var tut := so.w.get("tutorial") as Tutorial
		return tut != null and not tut.done()
	if def.has("_ending"):
		return false  # the way home and to the next planet: no base card at all (_card_says_it)
	if str(def.get("key", "")) == "hubs_woken":  # this base's own steps, or "Back to Garden Row"
		return ob._other_base(def, sites)
	return true


## Lumi has begun on base i: something on its list is built, repaired, hired or worked on. Clean hexes
## alone are no start: the goal card asks for those too, wherever he is, and a crew cleans without him.
func begun(i: int) -> bool:
	return steps(i).any(func(d: Dictionary) -> bool: return str(d["do"]) != "clean" and int(d["have"]) > 0)


## A title or the card's beam is guiding: the woken landmark's glow stays off.
func beacon_waits() -> bool:
	var hud := so.w.get("hud") as HUD
	return (hud and hud.all_held()) or not Waypoint.showing(0.05).is_empty()


func _show_beacon(on: bool, lm: Dictionary) -> void:
	if not on:
		if _beacon:
			_beacon.visible = false
		return
	if _beacon == null:
		_beacon = Node3D.new()
		_beacon.name = "LandmarkBeacon"
		add_child(_beacon)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.25
		cm.bottom_radius = 0.9
		cm.height = BEACON_H
		cm.radial_segments = 10
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		mi.mesh = cm
		mi.position = Vector3(0, BEACON_H * 0.5, 0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(GOLD, 0.32)
		m.disable_fog = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beacon.add_child(mi)
		var lt := OmniLight3D.new()
		lt.light_color = GOLD
		lt.light_energy = 3.0
		lt.omni_range = 26.0
		lt.shadow_enabled = false
		lt.position = Vector3(0, 1.0, 0)
		_beacon.add_child(lt)
	_beacon.visible = true
	if _lm_site != site:
		_lm_site = site
		var up: Vector3 = lm["up"]
		_beacon.global_transform = Transform3D(_up_basis(up), lm["top"])


## [v10base] Owner playtest 3 #101 ("Dig landmark out but there is no landmark"): the landmark
## stands 50 m off in the ruined town, broken and dark, and nothing marked it until the hexes were
## done. While it sleeps a big teal pin bobs over its top on a short glow, so it can be seen
## over the roofs. In a guided Verdance yard the pin waits for the funded repair.
## Neither is a beam: the one beam is the card's (story/waypoint.gd).
## A short teal glow under the pin. (It was a 70 m column: a second beam beside the card's.)
const MARK_H: float = 5.0
var _mark: Node3D
var _mark_site: int = -1


func mark_node() -> Node3D:
	return _mark if _mark and _mark.visible else null


func _show_mark(on: bool, lm: Dictionary) -> void:
	if not on:
		if _mark:
			_mark.visible = false
		return
	if _mark == null:
		_mark = Node3D.new()
		_mark.name = "LandmarkMark"
		add_child(_mark)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.35
		cm.height = MARK_H
		cm.radial_segments = 8
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		beam.position = Vector3(0, MARK_H * 0.5, 0)
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.albedo_color = Color(TEAL, 0.3)
		bm.disable_fog = true
		beam.material_override = bm
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.add_child(beam)
		var pin := MeshInstance3D.new()  # a fat arrow head pointing down at the landmark
		pin.name = "Pin"
		var pm := CylinderMesh.new()
		pm.top_radius = 2.4
		pm.bottom_radius = 0.0
		pm.height = 4.4
		pm.radial_segments = 6
		pin.mesh = pm
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = TEAL
		pmat.disable_fog = true
		pin.material_override = pmat
		pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pin.position = Vector3(0, 5.0, 0)
		_mark.add_child(pin)
		var tw := create_tween().set_loops()
		tw.tween_property(pin, "position:y", 7.0, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(pin, "position:y", 5.0, 0.9).set_trans(Tween.TRANS_SINE)
	_mark.visible = true
	if _mark_site != site or _mark.global_position.distance_to(lm["top"]) > 0.5:
		_mark_site = site
		_mark.global_transform = Transform3D(_up_basis(lm["up"]), lm["top"])


static func _up_basis(up: Vector3) -> Basis:
	var x: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, up, x.cross(up).normalized())


## [v10base] A far base's workbench model (it stands on that base's build spot once built).
func make_bench() -> Node3D:
	return _make_bench()


func _make_bench() -> Node3D:
	var n := Node3D.new()
	n.name = "FieldBench"
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.86, 0.52, 0.22)
	body.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.2, 0.22)
	dark.roughness = 0.6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = TEAL
	glow.emission_enabled = true
	glow.emission = TEAL
	glow.emission_energy_multiplier = 1.6
	for part: Array in [
		[Vector3(1.7, 0.12, 0.9), Vector3(0, 0.92, 0), body],
		[Vector3(1.5, 0.8, 0.7), Vector3(0, 0.46, 0), dark],
		[Vector3(1.7, 0.1, 0.9), Vector3(0, 0.05, 0), body],
		[Vector3(0.9, 0.6, 0.06), Vector3(0, 1.35, -0.36), dark],
		[Vector3(0.78, 0.48, 0.02), Vector3(0, 1.35, -0.32), glow],
		[Vector3(0.3, 0.22, 0.3), Vector3(-0.6, 1.09, 0.1), body],
	]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.position = part[1]
		mi.material_override = part[2]
		n.add_child(mi)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.7, 1.0, 0.9)
	cs.shape = bs
	cs.position = Vector3(0, 0.5, 0)
	sb.add_child(cs)
	n.add_child(sb)
	return n


# --- UI: the arrival title and the step card ---------------------------------------------------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	_layer.add_child(root)
	_card = PanelContainer.new()
	_card.name = "HubCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ObjectiveCard.quiet_frame(_card)
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = CARD_TOP
	_card.visible = false
	root.add_child(_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_card.add_child(vb)
	_card_title = UITheme.label("", 12, UITheme.ICE)
	ObjectiveCard.lettering(_card_title, "semibold", 1)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_card_title)
	_card_body = UITheme.label("", 15, UITheme.CREAM)
	ObjectiveCard.lettering(_card_body, "semibold")  # the goal card's letters: the thin ones got lost first
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_card_body)
	EventBus.ui_modal_changed.connect(func(open: bool) -> void:
		# A map keeps running behind its overlay. A half-open leaf must
		# retry in full when the player is back, not finish while hidden.
		if open and _renewal_title and title_node() and not Homeward.beat_done(Homeward.GREEN_SHOWN):
			dismiss_title()
		_layer.visible = not open)


## Leaving immediately after a wake must clear the previous town's name
## and let the flight warning through.
func dismiss_title() -> void:
	if _card:
		_card.hide()  # its own layer sits above the gameplay HUD during launch
	if not is_instance_valid(_title):
		return
	_title.hide()
	_title.queue_free()
	_title = null
	if Subtitles.current:
		Subtitles.current.hush(0.0)
	if so and so.w and so.w.get("hud") is HUD:
		(so.w.get("hud") as HUD).hold_corner(0.0)


## The outbound card asks for a climb test. Once on the ground, give the
## recovery objective, including after a skipped flight or a return on foot.
static func arrival_reason(planet_id: String, site_id: int) -> String:
	if planet_id == "verdance" and HubPlan.entry(planet_id, site_id).get("id", "") == "gantry_works":
		return Objectives.goal_reason({"id": "hub_wake_3"})
	return HubPlan.reason(planet_id, site_id)


## The hub's name on screen for a few seconds (an arrival): the name, the town type and its
## landmark, and why Lumi came (HubPlan.reason). Timings and the first-arrival sting are data
## (hub_defaults.hop: title_in_s, title_hold_s, title_out_s, arrive_sting).
func show_title(i: int, first: bool = false) -> void:
	_present_title(i, first, false)


## Share the arrival slot and its HUD handoff. The last block can be
## finished on any street, including between yards, with no travel.
func show_renewal(letter_notice: String = "") -> void:
	_present_title(site, false, true, letter_notice)


## Only a new world queues this. The same landing signal follows a skip,
## and a Continue or return flight creates a new host without the receipt.
func queue_planet_title(k: int, first_orbit: bool) -> bool:
	if _layer == null or k <= 0 or k != Homeward.planet_index(planet) or HubPlan.entry(planet, 0).is_empty():
		return false
	_new_planet = k
	_first_orbit = first_orbit and k == 1
	return true


func _arrival_line(vb: VBoxContainer, text: String, color: Color) -> void:
	if text.is_empty():
		return
	var line := UITheme.label(text, 17, color)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(line)


func _present_title(i: int, first: bool, renewed: bool, report: String = "") -> void:
	var nm: String = Homeward.planet_name(0) if renewed else HubPlan.hub_name(planet, i)
	if nm == "" or _layer == null:
		return
	if _title and is_instance_valid(_title):
		_title.queue_free()
	# [v7look] Top centre, in a column narrower than the screen (the lines wrap), while the HUD's
	# top-right cards step aside (HUD.hold_corner): it used to sit 120 px above the middle at full
	# width and ran under the goal card. Below it, the subtitle bar keeps its own place.
	var vb := VBoxContainer.new()
	vb.name = "HubTitle"
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.anchor_left = 0.5
	vb.anchor_right = 0.5
	vb.anchor_top = TITLE_TOP
	vb.anchor_bottom = TITLE_TOP
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_END
	vb.add_theme_constant_override("separation", 4)
	var welcome := not renewed and i == 0 and _new_planet > 0
	var returning := not renewed and i == 0 and not welcome and sites != null and sites.arriving_from_orbit
	if renewed or (welcome and _first_orbit):
		var mark := preload("res://ui/orbit_emblem.gd").new()
		mark.restored = renewed
		vb.add_child(mark)
	var big: Label = UITheme.label(nm.to_upper(), 32, UITheme.CREAM)
	ObjectiveCard.lettering(big, "semibold", 2)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(big)
	var sub_t: String = tr("100% restored") if renewed else town_name(i)
	# Bespoke landing sites such as Ochre's depot have no town type.
	# Identify the world under its pad name and beside any landmark.
	if welcome:
		sub_t = "%s  ·  %s" % [Homeward.planet_name(_new_planet), WorldGen.describe(CradleMode.current_world())]
	elif returning:
		# Away crews have already worked. Read the same survey as the next task.
		sub_t = tr("%s · Base areas · %s%% clean") % [Homeward.planet_name(Homeward.planet_index(planet)), HUD.fmt_small_pct(sites.planet_fraction() * 100.0)]
	elif not renewed and not report.is_empty():
		sub_t = status_text(i)
	elif sub_t.is_empty():
		var planet_index := Homeward.planet_index(planet)
		if planet_index >= 0:
			sub_t = Homeward.planet_name(planet_index)
	if not renewed and not HubPlan.is_home(planet, i):
		var name_t := HubPlan.landmark_name(planet, i)
		if not sub_t.contains(name_t):  # A wake task already names the landmark.
			sub_t = tr("%s  ·  the %s") % [sub_t, name_t]
	var sub: Label = UITheme.label(sub_t, 18, UITheme.ICE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)
	var reason := "" if renewed else arrival_reason(planet, i)
	title_reason = tr(reason) if reason != "" else ""
	if not report.is_empty():
		title_reason = report
	elif not renewed and HubPlan.woken(i) and not HubPlan.is_home(planet, i):  # [v14travel] back at a woken base: how it is doing, not the old errand (its piece is long given)
		title_reason = status_text(i)
	_arrival_line(vb, title_reason, UITheme.CREAM)
	if welcome:
		_arrival_line(vb, WorldBanner.kit_text(_new_planet, true), UITheme.CREAM)
		_arrival_line(vb, WorldBanner.crew_text(), UITheme.MUTED)
	# A soft dark plate behind the lines: over a bright wall or the day sky the small lines could
	# not be read (rendered at Signal Heights by day, 8 Dec).
	# The HUD's own plate, a little denser. Green edge for the whole planet restored, else Lumi's colour.
	var light := Color("#88edc8") if renewed else Color.TRANSPARENT
	vb.draw.connect(func() -> void: ObjectiveCard.plate(vb, Rect2(Vector2(-20, -10), vb.size + Vector2(40, 22)), 0.88, light))
	vb.resized.connect(vb.queue_redraw)
	_layer.get_child(0).add_child(vb)
	_title = vb
	_renewal_title = renewed
	fit_title()
	var hud: Variant = so.w.get("hud") if so and so.w else null
	var fade_in := HubHop.cfg("title_in_s", 0.5)
	var hold := HubHop.cfg("title_hold_s", 3.0)
	var fade_out := HubHop.cfg("title_out_s", 0.9)
	# A familiar pad only has two lines. Start handing back the goal,
	# guidance and radio as Lumi's feet reach the deck.
	if returning:
		hold = minf(hold, maxf(0.0, HubHop.CANOPY_OPEN_S + HubHop.BOARD_S - fade_in))
	var up_s := fade_in + hold + fade_out * 0.5
	if hud is HUD:
		(hud as HUD).hold_corner(up_s, true, renewed)
	if Subtitles.current:  # and WREN's bar: the line waits and plays on after
		Subtitles.current.hush(up_s)
	var sting: String = str(HubPlan.hop_cfg("arrive_sting", "motif"))
	if welcome:
		# The six lights on the first orbit mark recall the towns that
		# rebuilt the ship. Play their wake phrase once at the new pad.
		# A disc held during flight resumes *after* this landing signal.
		var deck := Tunes.director()
		var deck_busy: bool = deck and (deck.radio != "" or deck.scratch_busy() or deck.current() != "")
		if _first_orbit and not deck_busy and Audio.music_enabled and Settings.music_volume > 0.0 \
				and not Audio.is_music_hushed() and not Audio.is_score_muted():
			Audio.music_sting("wake")
		else:
			Audio.play("chime", 0.8, -6.0)
		_new_planet = -1
		_first_orbit = false
	elif first and sting != "" and not HubPlan.is_home(planet, i):
		Audio.music_sting(sting)
	_title = vb
	vb.modulate.a = 0.0
	var tw := vb.create_tween()
	tw.tween_property(vb, "modulate:a", 1.0, fade_in)
	tw.tween_interval(hold)
	tw.tween_property(vb, "modulate:a", 0.0, fade_out)
	tw.tween_callback(vb.queue_free)
	_card.visible = false
	if renewed:
		return
	print("[hubs] arrived at site %d: %s (%s) | %s" % [i, nm, sub_t, title_reason])
	if DevHooks.has("hop-shots"):  # dev: the arrival frame, and one 9 s later (the dev chain's wake)
		for wait: float in [1.6, 9.0]:
			get_tree().create_timer(wait, true, false, true).timeout.connect(func() -> void:
				await RenderingServer.frame_post_draw
				DevHooks.save_viewport("%s_land%d_%d.png" % [DevHooks.get_s("hop-shots", "screenshots/hop"), i, int(wait)])  # [v14travel] per base: --orbit-hop=a,b,c takes every arrival in one load
				if wait > 5.0:  # then the rocket's list, and its picture
					sites.open_rocket()
					await DevHooks.wait_wall_for(6.0)  # [v7look] wall clock: the list was still fading in at 1 s
					await RenderingServer.frame_post_draw
					DevHooks.save_viewport("%s_picker%d.png" % [DevHooks.get_s("hop-shots", "screenshots/hop"), i])
					sites.picker.close()
					print("[hubs] dev: shots done at site %d" % i))


## [v7look] Where the arrival title's top edge sits (a share of the screen height), and the widest
## its column gets (canvas px; also never more than TITLE_W_SHARE of the screen).
const TITLE_TOP: float = 0.1
const TITLE_MAX_W: float = 640.0
const TITLE_W_SHARE: float = 0.62
const RENEWAL_W: float = 350.0
const TITLE_MIN_W: float = 320.0
const TITLE_GAP: float = 8.0


## [v7look] Sizes the arrival title's column to the screen (again whenever the screen changes size).
func fit_title() -> void:
	if _title == null or not is_instance_valid(_title):
		return
	var root: Control = _title.get_parent() as Control
	var vw: float = root.size.x if root and root.size.x > 1.0 else get_viewport().get_visible_rect().size.x
	var w: float = minf(TITLE_MAX_W, vw * TITLE_W_SHARE)
	if _renewal_title:
		# Leave the lit apartments in view. A long translation can
		# borrow the width of an ordinary arrival before wrapping.
		var needed := RENEWAL_W
		for child: Node in _title.get_children():
			if child is Label:
				var line := child as Label
				var font := line.get_theme_font("font")
				var px := line.get_theme_font_size("font_size")
				needed = maxf(needed, ceilf(font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 16.0)
		w = minf(w, needed)
	# The cube counter stays up beside the title: on a wide window with a large interface the full
	# column ran under it. The plate reaches 20 px past the column.
	var hud: Variant = so.w.get("hud") if so and so.w else null
	if hud is HUD:
		var counter: Rect2 = (hud as HUD).top_left_rect()
		if counter.size.x > 0.0:
			w = clampf(vw - 2.0 * (counter.end.x + 20.0 + TITLE_GAP), minf(w, TITLE_MIN_W), w)
	_title.custom_minimum_size.x = w
	_title.offset_left = -w * 0.5
	_title.offset_right = w * 0.5
	if root and not root.resized.is_connected(_refit_title):
		root.resized.connect(_refit_title)


## The counter finds its new place a frame after the screen changes size.
func _refit_title() -> void:
	fit_title()
	if is_inside_tree() and not get_tree().process_frame.is_connected(fit_title):
		get_tree().process_frame.connect(fit_title, CONNECT_ONE_SHOT)


## The arrival title while it is up (tools/ui_audit_run.gd), else null.
func title_node() -> Control:
	return _title if _title != null and is_instance_valid(_title) and not _title.is_queued_for_deletion() else null


## [v7look] Dev (--lm-shots=PREFIX with --hub-dev-chain): puts Lumi on open ground by the woken landmark,
## facing it, and saves PREFIX_woken.png (by day) and PREFIX_woken_dusk.png with the lights on.
func _shoot_landmark(lmd: Dictionary) -> void:
	var lp: Vector3 = lmd["pos"]
	var patch: Node3D = so.w.get("patch") as Node3D
	if patch == null or so.globe == null:
		return
	var up: Vector3 = lp.normalized()
	var pad_d: Vector3 = sm.pad_xf(site).origin.normalized()
	var away: Vector3 = (pad_d - up * pad_d.dot(up)).normalized()  # from the landmark toward the pad
	if away.length() < 0.5:
		away = SphereGrid.frame(up).x
	# open ground by the landmark (the reach check's beacon point), so Lumi never lands in a building
	var spot: Vector3 = so.globe.terrain.ground(TargetReach.beacon_point(so.w, lp).normalized())
	var to_lm: Vector3 = lp - spot
	var sup: Vector3 = spot.normalized()
	var north: Vector3 = (to_lm - sup * to_lm.dot(sup)).normalized() if to_lm.length() > 1.0 else -away  # facing the landmark
	patch.call("place_on_sphere", spot, north)
	so.cam.distance = 11.0
	so.cam.pitch = -0.08
	so.cam.reset_frame(north)
	so.cam.snap()
	await DevHooks.wait_wall_for(10.0)
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport("%s_woken.png" % DevHooks.get_s("lm-shots", "screenshots/lm"))
	var sky: Variant = so.w.get("sky_director")
	if sky is SkyDirector:
		(sky as SkyDirector).time_of_day = 0.8
		(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(0.8, patch.global_position)
		(sky as SkyDirector).frozen = true
		await DevHooks.wait_wall_for(12.0)
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_woken_dusk.png" % DevHooks.get_s("lm-shots", "screenshots/lm"))
	print("[hubs] dev: landmark shots done")


## Dev (--hub-dev-chain[=T]): T s after each arrival at a far hub, cleans the hexes its chain asks
## for (data only), gives the wake price and uses the landmark: the restore flow without playing.
func _dev_chain(i: int) -> void:
	await get_tree().create_timer(DevHooks.get_f("hub-dev-chain", 3.0)).timeout
	if i != site or HubPlan.woken(i):
		return
	var need: int = 0
	for s: Dictionary in HubPlan.chain(planet, i):
		if str(s["do"]) == "clean":
			need = int(s.get("hexes", 8))
	for c: int in sm.regions[i]:
		if need <= 0:
			break
		if sm.cells.is_dirty(c) and sm.cells.state[c] != 5:
			sm.cells.set_junk(c, 0.0)
			sm.cells.set_state(c, 1)
			need -= 1
	_refresh()
	print("[hubs] dev: %s | prompt '%s'" % [card_text, landmark_prompt()])
	for s: Dictionary in HubPlan.chain(planet, i):
		if str(s["do"]) == "outposts":
			HubPlan.state(i)["outposts"] = int(s.get("count", 1))
		elif str(s["do"]) == "build":
			FarYard.mark_built(i, str(s.get("id", "bench")))
		elif str(s["do"]) == "job":
			HubPlan.finish_job(i, s)
		elif str(s["do"]) == "robot":
			var cr: SphereCrew = so.crews.crew if so.crews else null
			var hc: int = int(sm.sites[i]["cell"])
			while cr != null and cr.hub_robots(hc).size() < int(s.get("count", 1)):
				cr.spawn("scoopie", 0, cr.depot_of(hc), hc)
	GameState.add_all(HubPlan.wake_cost(planet))
	_refresh()
	var lmd: Dictionary = landmark(i)
	var reach: String = "MISSING"
	if not lmd.is_empty():
		var open_at: Vector3 = TargetReach.beacon_point(so.w, lmd["pos"])
		reach = "found, %.0f m from the pad, open ground %.1f m from its foot (reach %.0f m)" % [(lmd["pos"] as Vector3).distance_to(sm.pad_xf(i).origin), open_at.distance_to(lmd["pos"]), 11.0]
	print("[hubs] dev: %s | prompt '%s' | landmark %s" % [card_text, landmark_prompt(), reach])
	use_landmark()
	_refresh()
	if DevHooks.has("lm-shots") and not lmd.is_empty():  # [v7look] dev: the woken landmark, lit, from its foot
		_shoot_landmark(lmd)
	print("[hubs] dev: after use: woken %s, level %d, built %d, card '%s', bench %s, hud %s" % [HubPlan.woken(i), sm.levels[i], sm.built[i], card_text, str(bench_point() != null), str(hud_lines())])


## Dev: one line per hub.
func report() -> void:
	for e: Dictionary in HubPlan.entries(planet):
		var i: int = int(e["site"])
		if i >= sm.sites.size():
			continue
		var real: String = ""
		var p: SitePrefab = sm.prefab(i)
		if p and p.content:
			for c: Node in p.content.get_children():
				if c is VerdanceSite:
					real = " built as " + (c as VerdanceSite).kind
		print("[hubs] %d site %d %s (%s%s, %s): %s, level %d, listed %s, %s" % [int(e.get("order", 0)), i, str(e.get("name", "")), str(e.get("town", "")), real,
			HubPlan.landmark_kind(planet, i), status_text(i), sm.levels[i], HubPlan.listed(planet, i), crew_line(i)])
	print("[hubs] bases %d/%d, card '%s', wake cost %s" % [HubPlan.restored_main(planet), HubPlan.main_total(planet), card_text, str(HubPlan.wake_cost(planet))])
