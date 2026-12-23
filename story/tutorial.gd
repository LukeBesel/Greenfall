class_name Tutorial
extends Node
## Lumi's restart checklist: a diegetic, step-by-step tutorial told by his own systems.
## Each step teaches exactly one thing and points at it in the world (TutorialMarker: a soft ring and
## chevron on the junk, the bale, the scale, the workbench...). The HUD shows it as a compact card
## (ui/checklist_card.gd). Each step completes on a gameplay event; progress persists in GameState.flags.

# l10n:begin
const STEPS: Array[Dictionary] = [
	{"id": "repair", "text": "Fix the workbench  {interact}"},  # [guide] a title and the key: it wrapped to three lines on the card
	{"id": "scoop", "text": "Pick up trash: hold  {scoop}", "goal": 8},
	{"id": "dump", "text": "Empty your chest into the trash bin"},
	{"id": "upgrade", "text": "Buy a workbench upgrade"},  # [v10ui] short: the bench's own prompt shows the key
]
# [onboard2] QA P2: every early step uses what Lumi has at the start (the broken bench, his scoop,
# the trash bin). Bales come later, with the Baler (story objectives, data/objectives.json).
# [onboard] "Clean this hex completely" is now the story objective "Clean a hex" (story/objectives.gd),
# which outlines its hex on the ground; an old save on that step simply counts the checklist as done.
const DONE_TEXT: String = "Lumi is back on the job"
# l10n:end

const TARGET_REFRESH_S: float = 0.2

var world: Node
var step: int = 0
var marker: TutorialMarker
var _count: int = 0
var _target_t: float = 0.0
var _walking_to_bench := false


func _ready() -> void:
	step = int(GameState.flags.get("tutorial_step", 0))
	_count = maxi(0, int(GameState.flags.get("tutorial_count", 0)))  # [clarity] the "3 / 8" survives a reload (a save from before: 0)
	if DevHooks.has("objective"):  # [v1guide] dev: jumping to an objective skips the checklist
		step = STEPS.size()
		GameState.flags["tutorial_step"] = step
	EventBus.junk_scooped.connect(func(_t: String, _p: Vector3) -> void: _progress("scoop"))
	EventBus.upgrade_bought.connect(func(_id: String, _l: int) -> void: _progress("upgrade"))
	if not done():
		marker = TutorialMarker.new()
		marker.world = world
		add_child(marker)
	TrashBin.events.built.connect(_on_bin_built)
	_announce.call_deferred()
	if DevHooks.has("chest-full"):  # [v2guide] dev: start with a full chest (shots of the dump step)
		_dev_fill_chest.call_deferred()
	Settings.input_device_changed.connect(func(_p: bool) -> void:  # [deck] prompts follow the device
		if not done():
			_announce())
	Settings.changed.connect(func() -> void: if not done(): _announce())  # [prompts] a rebind shows at once


## Deferred from _ready (--chest-full) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_fill_chest() -> void:
	var pt: Patch = world.get("patch") as Patch if world else null
	if pt:
		pt.compartment.fill = pt.capacity()


## [deck] "{action}" -> the binding's name on the device in use ("LMB" / "RT" / "R2").
static func glyphs(t: String) -> String:
	return _glyphs(t, false)


## [first] Same, with each glyph as a coloured BBCode key for the checklist card.
static func glyphs_bb(t: String) -> String:
	return _glyphs(t, true)


static func _glyphs(t: String, bb: bool) -> String:
	var out: String = t
	while "{" in out and "}" in out:
		var a: int = out.find("{")
		var b: int = out.find("}", a)
		if b < 0:
			break
		var action := out.substr(a + 1, b - a - 1)
		var g: String = Settings.bale_prompt() if action == "cube" else Settings.glyph(action)
		if bb:
			g = "[color=#ffb347]%s[/color]" % g
		out = out.substr(0, a) + g + out.substr(b + 1)
	return out


func done() -> bool:
	return step >= STEPS.size()


## [v10ui] Critic 14: the card's picture for each target kind (the step's "pic" must match the
## thing its marker points at: the bench is the gear, junk the scoop, the bin the bin).
const TARGET_PICS: Dictionary = {"bench": "gear", "piece": "scoop", "pad": "bin"}
const STEP_PICS: Dictionary = {"repair": "gear", "scoop": "scoop", "dump": "bin", "upgrade": "gear"}


## [v10ui] The picture of the current step (ui/step_icons.gd kind), "" when done.
func picture() -> String:
	return "" if done() else str(STEP_PICS.get(step_id(), ""))


func step_id() -> String:
	return "" if done() else str(STEPS[step]["id"])


## Recommend the next story purchase without blocking another choice.
func suggests_chest() -> bool:
	return step_id() == "upgrade" and GameState.level_of("compartment_size") == 0 \
		and GameState.can_afford("cubes", Economy.upgrade_cost("compartment_size"))


func _walk_to_bench() -> bool:
	return step_id() == "repair" and world != null and world.has_method("near_bench") and not world.call("near_bench")


func _on_bin_built() -> void:
	if step_id() == "dump":
		_target_t = 0.0
		_announce()


func _bin_waits() -> bool:
	return world != null and world.get("depot") is Depot and not (world.depot as Depot).standing


## Step text with key glyphs (BBCode colour), no counter.
func current_text() -> String:
	if done():
		return ""
	if _walk_to_bench():
		# Lumi starts facing the bench. Keep the key chip short even with
		# four named keys, and show the player's actual forward input on pad.
		var keys := Settings.glyph("move_forward") if Settings.last_input_pad else PromptGlyph.move_keys()
		if not Settings.last_input_pad and " " in keys:
			keys = Settings.glyph("move_forward")
		return tr("Reach the workbench") + "  [color=#ffb347]%s[/color]" % keys
	if step_id() == "scoop" and (not Settings.hold_to_scoop or Settings.mouse_only):
		return glyphs_bb(tr("Tap to start or stop scooping  {scoop}"))
	if step_id() == "dump" and _bin_waits():
		return glyphs_bb(tr("Build the trash bin  {interact}"))
	if suggests_chest():
		return tr("Buy a bigger chest")
	return glyphs_bb(tr(str(STEPS[step]["text"])))


## Progress of the current step 0..1 and its label ("3 / 8", "62%"), or [-1, ""] for one-shot steps.
func step_progress() -> Array:
	if done():
		return [-1.0, ""]
	var s: Dictionary = STEPS[step]
	if s.has("goal"):
		var g: int = int(s["goal"])
		return [float(mini(_count, g)) / g, "%d / %d" % [mini(_count, g), g]]
	return [-1.0, ""]


func _process(delta: float) -> void:
	if done() or world == null:
		return
	# Steps that depend on state rather than an event.
	if step_id() == "repair":
		if Camp.bench_ok() and not _camp_repairing():
			_advance()
			return
		# Same step and marker. Change only the instruction at the actual
		# interaction boundary, including when Lumi walks away again.
		if _walking_to_bench != _walk_to_bench():
			_announce()
	elif step_id() == "scoop" and _chest_full():
		# Older saves may have a full chest but no recorded checklist pickups.
		_advance()
		return
	elif step_id() == "dump" and (int(GameState.stats.get("junk_dumps", 0)) > 0 or not Pace.dump_allowed()):
		# An early Baler closes the loose bin, even on a save with no deposits.
		_advance()
		return
	elif step_id() == "upgrade" and (GameState.stats.get("upgrades_bought", 0) > 0
			or GameState.level_of("compartment_size") > 0 or GameState.level_of("scoop_width") > 0
			or GameState.level_of(Pace.UP_BALER) > 0):
		_advance()
		return
	_target_t -= delta
	if _target_t <= 0.0 and marker:
		_target_t = TARGET_REFRESH_S
		var t: Dictionary = target()
		var ob: Objectives = world.get("objectives") as Objectives
		# [v2guide] the purple beacon points at places once the card shows; #37: never at pieces
		# [guide] One guide at a time: a place (the bench, the bin) already has the card's beam, ring
		# and trail on it (Objectives.waypoint_target while the checklist runs); the amber chevron and
		# its own ring stood on top of them (rendered: five marks on the bench at the first step).
		if t.is_empty() or (ob and ob.revealed) or str(t.get("kind", "")) == "piece" or marker_yields(t, ob):
			marker.clear()
		else:
			marker.set_target(t["pos"], str(t["kind"]))


## Where the current step points in the world: {pos, kind} (kind: "piece", "self", "bale", "pad",
## "bench"), or {} when there is nothing to point at.
func target() -> Dictionary:
	if done() or world == null or world.patch == null:
		return {}
	var p: Patch = world.patch
	var at: Vector3 = p.global_position
	var f: HexField = world.field
	match str(STEPS[step]["id"]):
		"scoop":
			return _pickup_target(f, at)
		"repair":
			return {"pos": world.call("bench_pos"), "kind": "bench"}  # [orbB] the globe's bench anchor too
		"dump":
			if p.compartment.is_empty() and not _bin_waits():
				return _pickup_target(f, at)
			var bin: Variant = Objectives.bin_point(world)  # [v2guide] the bin's body, not the scale plate
			if bin is Vector3:
				return {"pos": bin, "kind": "pad"}
		"upgrade":
			return {"pos": world.call("bench_pos"), "kind": "bench"}  # [orbB]
	return {}


## The nearest live field piece can be floating in the basin. Prefer the
## quay's own salvage, then an unlocked, liftable piece on open ground.
func _pickup_target(f: HexField, at: Vector3) -> Dictionary:
	if is_inside_tree():
		var quay := get_tree().get_first_node_in_group("local_salvage")
		if quay and quay.has_method("nearest_on_deck"):
			var on_deck: Variant = quay.nearest_on_deck(at)
			if on_deck is Vector3:
				return {"pos": on_deck, "kind": "piece"}
	if f == null:
		return {}
	var reach := TargetReach.for_field(f)
	var lift := Pace.lift_class()
	for radius: float in [12.0, 36.0]:
		var best := -1
		var distance := INF
		for pid: int in f.pieces_within(at, radius):
			var d := at.distance_squared_to(f.piece_pos[pid])
			if d >= distance or f.is_water(f.piece_hex[pid]) or not Pace.can_lift(f, pid, lift):
				continue
			if reach and not reach.is_free(f.piece_pos[pid]):
				continue
			best = pid
			distance = d
		if best >= 0:
			return {"pos": f.piece_pos[best], "kind": "piece"}
	return {}


## [guide] True when the card's beam stands on this step's place, so the amber marker stays off.
static func marker_yields(t: Dictionary, ob: Objectives) -> bool:
	return ob != null and ob.waypoint != null and str(t.get("kind", "")) in ["bench", "pad"]


func _camp_repairing() -> bool:
	var c: Variant = world.get_node_or_null("Camp") if world else null
	return c is Camp and (c as Camp).repairing


func _nearest_loose_cube(at: Vector3) -> JunkCube:
	var best: JunkCube = null
	var bd: float = INF
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n as JunkCube
		if c == null or c.carried or c.claimed:
			continue
		var d: float = c.global_position.distance_squared_to(at)
		if d < bd:
			bd = d
			best = c
	return best


func _progress(id: String) -> void:
	if done() or STEPS[step]["id"] != id:
		# Out-of-order completions still count (e.g. the player cashes before being told).
		return
	var s: Dictionary = STEPS[step]
	if s.has("goal"):
		_count += 1
		GameState.flags["tutorial_count"] = _count
		if _count < int(s["goal"]):
			return
	_advance()


## The player knows the ropes: the checklist goes and the story goal takes the card at once.
## Nothing is lost, the bench still offers its repair on the spot.
func skip() -> void:
	if done():
		return
	step = STEPS.size() - 1
	_advance()


## For PuzzleHelp. Building the bridge or a base costs money and is no puzzle: only this list is offered.
func can_skip_step(_def: Dictionary) -> bool:
	return not done()


func skip_step(_def: Dictionary) -> void:
	skip()


func skip_text(_def: Dictionary) -> String:
	return tr("Skip tutorial")


func _chest_full() -> bool:
	var p := world.get("patch") as Patch if world else null
	return p != null and p.compartment.fill >= p.capacity()


func _advance() -> void:
	step += 1
	_count = 0
	if step_id() == "scoop":
		# Credit any salvage collected on the way to the broken bench. Skip
		# directly to unloading without announcing a step already completed.
		_count = int(GameState.stats.get("junk_scooped", 0))
		if _count >= int(STEPS[step]["goal"]) or _chest_full():
			step += 1
			_count = 0
	GameState.flags["tutorial_count"] = _count
	_target_t = 0.0
	GameState.flags["tutorial_step"] = step
	if DevHooks.has("autoplay"):  # pacing log
		print("[onboard] checklist step %d done at %.1f min" % [step, float(GameState.stats.get("time_played", 0.0)) / 60.0])
	Audio.play_turn("ding", 1.2, -12.0, "chime")  # [sound] takes its turn: never on a moment that has its own sound (the bench)
	_announce()


func _announce() -> void:
	_walking_to_bench = _walk_to_bench()
	EventBus.tutorial_changed.emit(current_text())
	if done() and marker:
		marker.finish()
		marker = null
