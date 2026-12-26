extends Node3D
## Tidewell's small surprises: what happens between and after the chapters. Each kind is one file,
## fun_<name>.gd beside this one, extending fun_part.gd. This node carries what they share: when the
## moment is free, which island Lumi is on, free places to stand things, what is saved.
##
## A part is in the game when its own file says `const IN_THE_GAME: bool = true`; nothing changes here.
## <name> is one word and the part's id. Its helpers have a second underscore (fun_chess_words.gd) and
## are never taken for a part.
##
## A part never adds a route step, a price or a wait, never stops the player, and stays silent while
## a chapter speaks (at_ease()). One small surprise at a time: a part begins by itself only when
## may_begin(), and says on_now() while its own moment lasts. Nothing is polled during a race.
## Saved: GameState.flags["tw_fun"] {part id: Dictionary, "spots": {}}.
## Numbers and lines: data beside the code, fun_<name>.json; text through tr().
## Dev: --tw-fun=PART plays one part (tools/tw_fun_preview.gd), switched on or not.

const STATE: String = "tw_fun"
const ANSWERED: String = "tw_harbour_answered"
const PLANET: String = "tidewell"
const POLL_S: float = 0.4
## Steps of the chapters that want no company (route.json "part").
const HUSHED: Array[String] = ["song", "wind", "ferry"]
const GAP_S: float = 75.0   # at least this long between two surprises that speak up by themselves
const INVITE_GAP_S: float = 120.0  # between an island request and the invitation to the works
const DIR: String = "res://planet/planets/tidewell/"
const SWITCH: String = "IN_THE_GAME"
## The game's list of the small surprises that are on (class Surprises). It comes with the clean marks:
## asked by its path, so that this works before and after they are in the game.
const LIST: String = "res://systems/marks/surprises.gd"
const GROUP: StringName = &"surprise"  # Surprises.GROUP: whoever is in it answers surprise_on()

var world: Node
var purpose: HubPurpose
var field: SphereField
var lumi: Patch
var parts: Dictionary = {}      # id -> fun_part.gd node
var ready_: bool = false
var _site: int = -1
var _wait: float = 0.0
var _quiet_until: float = 0.0
var _invitation: Callable  # the first line of the request or works, still in WREN's queue
var _t: float = 0.0
var _scripts: Dictionary = {}   # id -> its script, read while the planet is still being built
var _list: GDScript             # LIST, null in a version without it


func _init() -> void:
	name = "TideFun"
	add_to_group(GROUP)


func _ready() -> void:
	if ResourceLoader.exists(LIST):
		_list = load(LIST)
	for id: String in switched_on():
		_scripts[id] = _script_of(id)
	var asked: String = DevHooks.get_s("tw-fun", "")
	if asked != "":
		if not _scripts.has(asked) and ResourceLoader.exists(DIR + "fun_%s.gd" % asked):
			_scripts[asked] = _script_of(asked)  # dev: a part that is not in the game yet
		get_parent().add_child.call_deferred((load("res://tools/tw_fun_preview.gd") as GDScript).new())


## The parts that are in the game, by the switch in their own files.
static func switched_on() -> Array[String]:
	var out: Array[String] = []
	for file: String in ResourceLoader.list_directory(DIR):
		var id: String = part_in(file)
		if id == "":
			continue
		if in_the_game(_script_of(id)):
			out.append(id)
	out.sort()
	return out


static func in_the_game(part: GDScript) -> bool:
	return part != null and bool(part.get_script_constant_map().get(SWITCH, false))


## The id of the part a file holds: "chess" for fun_chess.gd, "" for its helpers and everything else.
static func part_in(file: String) -> String:
	if not file.begins_with("fun_") or not file.ends_with(".gd"):
		return ""
	var id: String = file.trim_prefix("fun_").trim_suffix(".gd")
	return "" if id == "part" or id.contains("_") else id


static func _script_of(id: String) -> GDScript:
	return load(DIR + "fun_%s.gd" % id) as GDScript


static func state(id: String) -> Dictionary:
	if not GameState.flags.get(STATE) is Dictionary:
		GameState.flags[STATE] = {}
	var all: Dictionary = GameState.flags[STATE]
	if not all.get(id) is Dictionary:
		all[id] = {}
	return all[id]


## The harbour radio is answered: the chapters are over.
static func story_told() -> bool:
	return bool(GameState.flags.get(ANSWERED, false))


func _process(delta: float) -> void:
	_t += delta
	if not ready_:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = POLL_S
		_start()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL_S
		if purpose.site != _site:
			for p: Node in parts.values():
				p.call("left", _site)
			_site = purpose.site
			for p: Node in parts.values():
				p.call("came", _site)
		if Races.running(world):
			return
		for p: Node in parts.values():
			p.call("poll", POLL_S)


func _start() -> void:
	world = get_parent()
	var sites: OrbitSites = OrbitSites.of(world)
	if Loader.busy() or sites == null or sites.purpose == null or world.get("interactables") == null or world.get("patch") == null:
		return
	purpose = sites.purpose
	field = world.get("field") as SphereField
	lumi = world.get("patch") as Patch
	for id: String in _scripts:
		var part: Node = (_scripts[id] as GDScript).new()
		part.name = id.to_pascal_case()
		part.set("fun", self)
		part.set("id", id)
		parts[id] = part
		add_child(part)
	ready_ = true


# --- When ---------------------------------------------------------------------------------------

## The part of a chapter the card is on, "" when none of ours runs.
func chapter() -> String:
	var card: Objectives = world.get("objectives") as Objectives
	return str(card.current().get("part", "")) if card != null else ""


## Nobody else has the player: no screen, film, flight, race, event, story line or chat. Enough for what
## answers something the player did.
func at_ease() -> bool:
	if Loader.active or lumi == null or lumi.cine_hold or not lumi.is_visible_in_tree():
		return false
	if chapter() in HUSHED or StoryScene.busy(world) or Subtitles.scene_up():
		return false
	if (world.has_method("any_screen_open") and bool(world.call("any_screen_open"))) or world.get("launching") == true:
		return false
	var hop: Node = purpose.sites.hop
	if (hop != null and bool(hop.get("flying"))) or Races.running(world):
		return false
	if _list != null and bool(_list.call("holds", world, self)):  # a clean mark has its moment
		return false
	var events: WorldEvents = world.get("events") as WorldEvents
	return events == null or events.active.is_empty()


## One of our parts has its moment: the game's other small surprises wait.
func surprise_on() -> bool:
	return parts.values().any(func(p: Node) -> bool: return bool(p.call("on_now")))


## For what begins by itself: no other small surprise is on either, ours or the game's.
func may_begin() -> bool:
	return at_ease() and not surprise_on() and (_list == null or str(_list.call("on", world)) == "")


## The same for something that calls for attention by itself. Whoever does so then calls spoke().
func may_speak() -> bool:
	if not may_begin() or _t < _quiet_until:
		return false
	var wren: Wren = world.get("wren") as Wren
	var bar: Subtitles = Subtitles.current
	return (wren == null or wren.queued() == 0) and is_instance_valid(bar) and not bar.needs_bar()


func spoke(gap_s: float = GAP_S) -> void:
	_quiet_until = _t + gap_s


func site() -> int:
	return purpose.site


func awake(at: int) -> bool:
	return at == 0 or HubPlan.woken(at)


func clean_share(at: int) -> float:
	return purpose.sm.region_clean(at)


func pad(at: int) -> Vector3:
	return purpose.sm.pad_xf(at).origin


func near_m(p: Vector3) -> float:
	return lumi.global_position.distance_to(p)


func is_night() -> bool:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	return sky != null and Glim.is_night(sky.time_of_day)


## Lumi stands at the mail boat's wheel (or a crane's lever).
func aboard() -> bool:
	return lumi.has_meta("aboard")


# --- Where --------------------------------------------------------------------------------------

## `want` places on an island that Lumi can walk to, between near and far metres from its pad and
## gap metres apart, the same after a load: [Vector3]. shore: at the water's edge. on_clean: on
## ground that is already clean (nothing is found while there is none). Await it.
func places(at: int, key: String, want: int, near: float, far: float, gap: float, shore: bool = false, on_clean: bool = false) -> Array[Vector3]:
	var saved: Dictionary = state("spots")
	var name_: String = "%d:%s" % [at, key]
	var out: Array[Vector3] = []
	if saved.get(name_) is Array:
		for v: Array in saved[name_]:
			out.append(Vector3(v[0], v[1], v[2]))
		if out.size() >= want:
			return out
	var reach: TargetReach = TargetReach.for_world(world, true)
	var from: Vector3 = pad(at)
	var cells: SphereCells = purpose.sm.cells
	var open: Array[int] = []
	for c: int in purpose.sm.regions[at]:
		if cells.state[c] == 5 or field.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or field.hex_hub[c] != 0:
			continue
		var d: float = field.hex_center(c).distance_to(from)
		if d < near or d > far or (shore and not by_water(c)) or (on_clean and not field.is_clean(c)):
			continue
		open.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s" % [name_, field.seed_value])
	var tries: int = 0
	while out.size() < want and not open.is_empty() and tries < 60:
		var c: int = open.pop_at(rng.randi() % open.size())
		var p: Vector3 = in_hex(c, shore)
		if out.any(func(o: Vector3) -> bool: return o.distance_to(p) < gap):
			continue
		tries += 1
		await StoryScene.frame(self)  # each reach test floods the ground round it
		if not is_instance_valid(field):
			return []
		if reach.reach(p) == "":
			out.append(p)
	saved[name_] = out.map(func(p: Vector3) -> Array: return [p.x, p.y, p.z])
	return out


## A direction out at sea off an island's pad, roomy water between near and far metres away;
## Vector3.ZERO when there is none. k picks another one.
func sea_place(at: int, key: String, near: float, far: float, k: int = 0) -> Vector3:
	var from: Vector3 = pad(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d:%s" % [key, at, k, field.seed_value])
	var up: Vector3 = from.normalized()
	var frame: Basis = SphereGrid.frame(up)
	for turn: int in 90:
		var ang: float = rng.randf() * TAU
		var dir: Vector3 = (from + (frame.x * cos(ang) + frame.z * sin(ang)) * rng.randf_range(near, far)).normalized()
		if roomy_sea(dir):
			return dir
	return Vector3.ZERO


## Water here and in every neighbouring hex.
func roomy_sea(dir: Vector3) -> bool:
	var c: int = field.grid.cell_at_exact(dir)
	if not field.is_water(c):
		return false
	for n: int in field.grid.neighbors(c):
		if not field.is_water(n):
			return false
	return true


func by_water(c: int) -> bool:
	for n: int in field.grid.neighbors(c):
		if field.is_water(n):
			return true
	return false


func in_hex(c: int, shore: bool = false) -> Vector3:
	var at: Vector3 = field.hex_center(c)
	if shore:
		var out := Vector3.ZERO
		for n: int in field.grid.neighbors(c):
			if field.is_water(n):
				out += (field.hex_center(n) - at).normalized()
		at += out.normalized() * field.hex_size * 0.3
	return field.terrain.ground(at.normalized())


## The top of the sea at a direction, where a floating thing's y = 0 belongs.
func sea_top(dir: Vector3) -> Vector3:
	var up: Vector3 = dir.normalized()
	return field.terrain.ground(up) - up * SphereWater.BELOW_LAND


## Upright at a place, looking (-z) toward a point.
static func stand(at: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = (toward - at).slide(up)
	if ahead.length() < 0.1:
		ahead = -SphereGrid.frame(up).z
	return Transform3D(SphereMath.basis_from_up_fwd(up, ahead.normalized()), at)


## Takes the heaps off a place, so that Lumi can walk up to it.
func make_room(at: Vector3, room_m: float = 3.0) -> void:
	var changed: PackedInt32Array = field.clear_piles_near(at, room_m)
	var view: Object = world.get("view")
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)


# --- Talking and giving -------------------------------------------------------------------------

## Something with E at it. words() is the text after the key: "squeeze the duck". It keeps E when a bale
## lies beside it or Lumi carries one. first() narrows that: a thing that can be looked at again and again
## must not hold on to E for good, or no bale near it could be picked up.
func usable(n: Node3D, reach_m: float, words: Callable, on_use: Callable, open: Callable = Callable(), first: Callable = Callable()) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = use.register(n, reach_m, func() -> String: return "E   " + str(words.call()), on_use, open)
	use.mark_build(e, true, INF, first)


func forget(n: Node3D) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	if use != null and is_instance_valid(n):
		use.unregister(n)


## A chat in the thought bubble: [{"juno": ".."}, {"lumi": ".."}], English, translated as shown.
## It takes its place in the small talk's own clock, so the next joke keeps its distance.
func chat(name_: String, beats: Array) -> bool:
	var talk: Banter = world.get_node_or_null("Banter") as Banter
	if talk == null or not talk.playing.is_empty() or not talk.play_free():
		return false
	talk.play({"id": "tw_" + name_, "beats": beats})
	spoke()
	return true


## WREN over the harbour radio. The lines are translated already.
func radio(lines: Array) -> void:
	var said: Array[String] = []
	said.assign(lines)  # speak() takes nothing but an Array[String]
	if _is_request(said):
		space_invitations(said[0], false)
	StoryArc.speak(world, said)
	spoke()


## Only fun_favours._radio calls this radio. The ask and pennant directions
## travel together. A single thank-you keeps its own usual turn.
static func _is_request(lines: Array[String]) -> bool:
	return lines.size() == 2


## The request may have come first, at a different island or before Continue.
## The planet's play clock stops during loading and while the game is closed.
func works_may_call() -> bool:
	var asked: Variant = state("favours").get("asked_at_s")
	if not (asked is float or asked is int):
		return true
	var age: float = float(GameState.stats.get("time_played", 0.0)) - float(asked)
	return not is_finite(age) or age < 0.0 or age >= INVITE_GAP_S


## Reserve on queue so an immediate save keeps the gap. WREN can still be
## held by a landing or a film. Count again when his first line goes out.
func space_invitations(first: String, works: bool) -> void:
	_delay_other(works)
	var wren: Wren = world.get("wren") as Wren if world else null
	if wren:
		if _invitation.is_valid() and wren.line_out.is_connected(_invitation):
			wren.line_out.disconnect(_invitation)
		_invitation = _invitation_heard.bind(wren, first, works)
		wren.line_out.connect(_invitation)


func _invitation_heard(line: String, _stage: int, wren: Wren, first: String, works: bool) -> void:
	if line != first:
		return  # a film may have a line of its own while the queue waits
	wren.line_out.disconnect(_invitation)
	_invitation = Callable()
	_delay_other(works)


func _delay_other(works: bool) -> void:
	var m: Dictionary = state("favours")
	if not works:
		m["asked_at_s"] = float(GameState.stats.get("time_played", 0.0))
	elif str(m.get("open", "")) == "":
		# The island poll can spend its first 0.4 s in this very frame.
		# Keep longer waits, including the 480 s after finishing a job.
		var left: Variant = m.get("clock")
		if not (left is int or left is float) or not is_finite(float(left)) or float(left) < INVITE_GAP_S + POLL_S:
			m["clock"] = INVITE_GAP_S + POLL_S


func note(text: String, kind: String = "info") -> void:
	EventBus.toast.emit(text, kind)
	spoke()


## A page to read: a letter, a notice, a log. kind as DocumentView knows it.
func page(header: String, title: String, body: String, kind: String = "letter") -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	StoryScene.set_input(world, false)
	Audio.play("sweep", 1.3, -4.0)
	viewer.show_doc({"kind": kind, "header": header, "title": title, "body": body})


## A thank-you: so many seconds of the planet's own income, and Parts. Small: the fun is the thing.
func gift(at: Vector3, income_s: float, parts_n: int = 0) -> void:
	var cubes: float = WorldEvents.progress_cubes(income_s)
	GameState.award_scaled_cubes(cubes)
	var bits: Array[String] = [Currencies.local_amount(cubes, "", true)]
	if parts_n > 0:
		GameState.add_currency("parts", BigNum.from_float(parts_n))
		bits.append(L10nFmt.reward("parts", parts_n))
	Vfx.float_text(at + at.normalized() * 1.6, "  ".join(bits), Color(0.75, 1.0, 0.85), 0.55, 1.6)
	Audio.play("coin", 1.1, -4.0)
