extends "res://tools/fable/f066/garden_model.gd"
## F067. An early try to leave Verdance with a rocket component missing. On top of the F066 model:
## all six bases of the main path, the real leave gate (Homeward.departure_blocker / repair_blocker,
## system_open, drive_blocker, first_launch_allowed) and what the gate tells the player to do next.
## The planet % is held above the 15% gate, so only the workshops stand between Lumi and orbit.
## Every reachable state is audited: the gate is shut while a component is missing, it names one
## base, that base is where the story card points, something can be done there, and the same holds
## after Continue. The search then proves every state can still reach the open gate.

const MAIN: Array[int] = [0, 9, 7, 8, 2, 4]  # Landing Yard, Garden Row, Gantry Works, Signal Heights, Fairground, Stack Works
const PCT := 0.2

## Counters for the report: how often each lesson was the one shown.
var lessons: Dictionary = {}
var continue_checks := 0


func start_attempt(step_id: String = "hub_fly_2", legacy_rocket: bool = false) -> void:
	sites.assign(MAIN)
	branch_continue = false
	fix_flown = true  # F066's side finding, so that Continue can be compared state for state
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = PCT
	start(step_id, legacy_rocket)
	GameState.flags["verdance_repair_route"] = true  # a fresh Verdance globe (scenes/slice_orbit.gd)


func actions() -> Array[String]:
	var out: Array[String] = []
	for a: String in super.actions():
		if a in ["work", "wake"]:
			if not out.has("restore"):
				out.append("restore")  # the local jobs and the wake as one action
		else:
			out.append(a)
	return out


func act(a: String) -> void:
	if a != "restore":
		super.act(a)
		return
	if str(yard.current_step(at).get("do", "")) != "wake":
		super.act("work")
	if str(yard.current_step(at).get("do", "")) == "wake" and not yard.needs_supply_upgrade(at):
		super.act("wake")


func key() -> String:
	return super.key() + str(Homeward.departure_blocker(0) == "")


## The components the leave gate asks for, in story order: [{site, piece, missing, why}].
func components() -> Array:
	var out: Array = []
	for e: Dictionary in HubPlan.entries(PLANET):
		var site := int(e["site"])
		if site == HOME or not HubPlan.is_main(PLANET, site):
			continue
		var piece := str((e.get("piece", {}) as Dictionary).get("id", ""))
		var why := ""
		if not HubPlan.woken(site):
			why = "asleep"
		elif piece != "" and not GameState.flags.get("rocket_piece_" + piece, false):
			why = "awake without its piece"
		elif piece == "plates" and GameState.flags.get("rocket_frame_bent", false):
			why = "awake with the frame still bent"
		elif piece == "repair" and not Hub.rocket_built():
			why = "no rocket"
		out.append({"site": site, "piece": piece, "missing": why != "", "why": why})
	return out


## The main base a gate line names (-1: none).
func named_site(line: String) -> int:
	for s: int in MAIN:
		if s != HOME and line.contains(HubPlan.hub_name(PLANET, s)):
			return s
	return -1


## The base the story card sends the player to (-1: the card is not on a base step).
func card_site() -> int:
	var sid := step_id()
	if sid == "shuttle":
		return GARDEN
	if sid.begins_with("hub_fly_") or sid.begins_with("hub_wake_"):
		return story.plan_site(int(sid.get_slice("_", 2)))
	return -1


func audit() -> Array[String]:
	var bad := super.audit()
	var comps := components()
	var first: Dictionary = {}
	for c: Dictionary in comps:
		if c.missing:
			first = c
			break
	var gate := Homeward.departure_blocker(0)
	if first.is_empty():
		if gate != "":
			bad.append("every component is fitted and the gate still says '%s'" % gate)
		return bad
	# The attempt itself: nothing lets the rocket leave.
	if gate == "":
		bad.append("the gate is open with %s missing at site %d" % [first.why, int(first.site)])
	if Homeward.system_open():
		bad.append("the system map is open with a component missing")
	if Homeward.drive_blocker(at == HOME) == "":
		bad.append("the Orbital drive can be bought with a component missing")
	if Homeward.first_launch_allowed(1):
		bad.append("a launch to Ochre is allowed with a component missing")
	# The lesson: the gate names the first base in story order that still owes its component.
	var named := named_site(gate)
	lessons[gate] = int(lessons.get(gate, 0)) + 1
	if named != int(first.site):
		bad.append("the gate says '%s' while the first missing component is at site %d (%s)" % [gate, int(first.site), first.why])
	if str(first.why).begins_with("awake"):
		bad.append("site %d is %s: the gate asks for a wake that cannot be done again" % [int(first.site), first.why])
	if HubPlan.reason(PLANET, int(first.site)) == "":
		bad.append("site %d has no arrival line that says why Lumi came" % int(first.site))
	var card := card_site()
	if card >= 0 and card != int(first.site) and story.step < story.chain.size():
		bad.append("the card (%s) points at site %d and the gate at site %d" % [step_id(), card, int(first.site)])
	return bad


## Continue from this state must change nothing the search can tell apart. "" when it holds.
func continue_fault() -> String:
	var s := snapshot()
	var before := key()
	var gate := Homeward.departure_blocker(0)
	do_continue()
	tick()
	continue_checks += 1
	var out := ""
	if key() != before:
		out = "Continue changed the state from %s to %s" % [before, key()]
	elif Homeward.departure_blocker(0) != gate:
		out = "Continue changed the gate line from '%s' to '%s'" % [gate, Homeward.departure_blocker(0)]
	restore(s)
	return out


func new_state_fault() -> String:
	return continue_fault()


func finished() -> bool:
	return Homeward.departure_blocker(0) == ""


func outcome() -> String:
	return "gate open, %s" % super.outcome()
