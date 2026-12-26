class_name WakeMoment
extends Node3D
## The moment a base wakes: what its landmark does when Lumi switches it on. Shared by all planets.
## HubPurpose.wake() asks begin(site); the wake itself (price, gift, levels, save) stays there, so a
## moment that is cut short, or a quit in the middle of one, loses nothing.
##
## What happens is data: data/wakes/<planet>.json, one block per base, by its hub id (docs/WAKES.md).
## A planet without that file wakes as it always did: no view, no act, the plain sound (Verdance).
## Any key of a block may be left out; it then comes from data/wakes/_kinds.json, by the landmark's
## kind and turn (so two cranes on one planet differ), or its "any" block:
##   "line"   the bar's sentence, in place of "X is awake. Y keeps cleaning after you leave."
##            ({landmark} and {base} are filled in)
##   "sound"  {"name", "pitch", "db"}: the landmark's own voice, first; the score's stinger follows
##            "sting_s" seconds later (negative: none)
##   "acts"   [{"do": "beam", "when": 1.2, ...}]: planet/sites/wake/act_<do>.gd (wake_act.gd says how to
##            write one), "when" seconds into it; other keys are the act's own. A planet's own act
##            gives "script": "res://..." instead of "do"
##   "look"   false, or neither acts nor a sound: the view stays with Lumi. Or {"back", "up", "side", "aim", "hold"}: metres from
##            the landmark's foot toward the pad, above it, degrees sideways, the share of its height
##            the view aims at, seconds held
##   "chat"   beats of Lumi and Juno's talk once the message bar is quiet again, as in data/banter.json
##
## The player is never held: the view drifts to the landmark and back, and any move, look or key
## brings it home at once. With Reduced motion it stays where it is. A film ends the moment.
## It is one of the small surprises (systems/marks/surprises.gd): the others wait for its end.
## Some acts leave something behind (STAYS): it stands again whenever the woken base is built, also
## after each level it goes up. Nothing about a moment is saved: what stands follows from the data.
## Dev: --wake-show=SITE[,SITE] (tools/wake_preview.gd), --wake-acts='[{"do": "beam"}]'.

signal began(site: int)
signal over(site: int)  # it came to its end; not when it was cut short (stop)

const DIR: String = "res://data/wakes/"
const ACTS: String = "res://planet/sites/wake/act_%s.gd"
const CHAT_AFTER_S: float = 1.5
const CHAT_WAIT_S: float = 40.0
const MOST_S: float = 40.0   # an act that never ends must not hold up the base's levels
const BODIES_IN: int = 3     # physics steps until rays meet the walls and floors a base has just got

var purpose: HubPurpose
var site: int = -1           # the base whose moment plays, -1: none
var t: float = 0.0
var plan: Dictionary = {}
var view: WakeView
var _due: Array[Dictionary] = []
var _live: Array[WakeAct] = []
var _stay: Dictionary = {}   # site -> Array[WakeAct]
var _asked: Dictionary = {}  # sites whose things are put up soon -> physics steps left till then
var _bodies: int = 0         # physics steps left till the acts may begin
var _look: Variant           # the plan's view, until it has been opened
var _of: int = 0             # the base's content it plays on (instance id): anew, and the acts hold what is gone
var _late: int = -1          # a base that woke while its new level was still going up
var _sting_s: float = -1.0
var _chat_s: float = -1.0
var _chat_at: int = -1

static var _files: Dictionary = {}
static var _scripts: Dictionary = {}


static func attach(to: HubPurpose) -> WakeMoment:
	var m := WakeMoment.new()
	m.name = "WakeMoment"
	m.purpose = to
	to.add_child(m)
	return m


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	add_to_group(&"surprise")  # Surprises.GROUP
	purpose.sm.site_built.connect(func(i: int, _p: SitePrefab) -> void: _ask(i))
	for i: int in purpose.sm.prefabs.size():  # those that stand already
		if purpose.sm.prefab(i) != null:
			_ask(i)


# --- The plan -----------------------------------------------------------------------------------

static func _file(id: String) -> Dictionary:
	if not _files.has(id):
		var path: String = DIR + id + ".json"
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		_files[id] = d if d is Dictionary else {}
	return _files[id]


static func forget_files() -> void:
	_files.clear()


## A base's own block over its landmark kind's. {}: this planet has no moments.
static func plan_of(planet: String, i: int) -> Dictionary:
	var dev: bool = DevHooks.has("wake-acts")
	var e: Dictionary = HubPlan.entry(planet, i)
	if e.is_empty() or HubPlan.is_home(planet, i) or (_file(planet).is_empty() and not dev):
		return {}
	var kind: String = kind_of(e)
	var kinds: Dictionary = _file("_kinds")
	var turns: Array = kinds.get(kind, kinds.get("any", []))
	var out: Dictionary = {}
	if not turns.is_empty():
		out = (turns[_turn(planet, i, kind) % turns.size()] as Dictionary).duplicate(true)
	var own: Variant = _file(planet).get(str(e.get("id", "")), {})
	if own is Dictionary:
		out.merge((own as Dictionary).duplicate(true), true)
	if dev:  # these acts instead, as JSON
		var acts: Variant = JSON.parse_string(DevHooks.get_s("wake-acts", "[]"))
		out["acts"] = acts if acts is Array else []
	return out


## Whether a plan has more to it than another sentence on the bar.
static func shows(p: Dictionary) -> bool:
	return not (p.get("acts", []) as Array).is_empty() or p.has("sound") or p.has("chat") or p.get("look", false) is Dictionary


static func kind_of(e: Dictionary) -> String:
	var lm: Variant = e.get("landmark", {})
	return str((lm as Dictionary).get("kind", "any")) if lm is Dictionary else "any"


## Which one of its kind this base is on its planet, in the order they are listed.
static func _turn(planet: String, i: int, kind: String) -> int:
	var n: int = 0
	for e: Dictionary in HubPlan.entries(planet):
		if int(e["site"]) == i:
			return n
		if not HubPlan.is_home(planet, int(e["site"])) and kind_of(e) == kind:
			n += 1
	return n


## The bar's sentence for a base's wake, "" when it has none of its own.
static func line(planet: String, i: int) -> String:
	var s: String = str(plan_of(planet, i).get("line", ""))
	if s == "":
		return ""
	return TranslationServer.translate(s).format({"landmark": HubPlan.landmark_name(planet, i), "base": HubPlan.hub_name(planet, i)})


# --- Playing it ---------------------------------------------------------------------------------

## Plays base i's moment. False when it has none, or Lumi is not there to see it: the caller then
## plays the plain sound.
func begin(i: int) -> bool:
	var todo: Dictionary = plan_of(purpose.planet, i)
	if not shows(todo):
		return false
	if not _seen(i):
		_ask(i)
		return false
	_watch(i)
	var where: Dictionary = purpose.landmark(i)
	if where.is_empty():  # its new level is still going up: the plain sound now, the moment once it stands
		_late = i
		return false
	_play(i, todo, where, float(todo.get("sting_s", 0.0)))
	return true


func _seen(i: int) -> bool:
	var lumi: Node3D = purpose.so.w.get("patch") as Node3D
	return i == purpose.site and not Loader.active and lumi != null and lumi.is_visible_in_tree() \
		and not bool(purpose.sites.hop.flying) and not StoryScene.busy(purpose.so.w)


func _play(i: int, todo: Dictionary, where: Dictionary, sting_s: float) -> void:
	stop()
	_drop(i)
	plan = todo
	site = i
	t = 0.0
	_of = _content_of(i)
	_late = -1
	_sting_s = sting_s
	_chat_s = -1.0
	_due.clear()
	for a: Variant in plan.get("acts", []):
		if a is Dictionary:
			_due.append(a)
	_due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("when", 0.0)) < float(b.get("when", 0.0)))
	var voice: Variant = plan.get("sound", null)
	if voice is Dictionary and Audio.has_sound(str((voice as Dictionary).get("name", ""))):
		Audio.play_at(str(voice["name"]), where["top"], float(voice.get("pitch", 1.0)), float(voice.get("db", 0.0)))
	else:
		_sting_s = minf(_sting_s, 0.0)
	_look = plan.get("look")
	if _look == null and (plan.has("sound") or not _due.is_empty()):
		_look = {}
	_bodies = BODIES_IN  # its level has just gone up: some planets have built every wall anew this frame
	set_physics_process(true)
	set_process(true)
	began.emit(i)


func playing() -> bool:
	return site >= 0


## Surprises asks this of everybody in its group.
func surprise_on() -> bool:
	return playing()


func _open_view() -> void:
	var look: Variant = _look
	_look = null
	var where: Dictionary = purpose.landmark(site)
	if not look is Dictionary or Settings.reduced_motion or where.is_empty():
		return
	view = WakeView.new()
	view.name = "View"
	add_child(view)
	view.start(purpose, where, look)
	if view.over:  # no good place, or the player is looking at something else
		view.leave()
		view = null


## The score's own sound for a woken base. A song plays, or the music rests: the biggest reward still has a sound.
static func sting() -> void:
	if not Audio.can_sting():
		Audio.play_turn("base_wake", 1.0, 0.0, "wake")
	Audio.music_sting("wake")


func _process(delta: float) -> void:
	if site < 0:
		return _talk(delta)
	# Flown off in the middle of it, the base was built anew, or a film began.
	if purpose.site != site or _content_of(site) != _of or t > MOST_S or StoryScene.busy(purpose.so.w):
		return stop()
	if _bodies > 0:
		return
	if _look != null:
		_open_view()
	t += delta
	if _sting_s >= 0.0 and t >= _sting_s:
		_sting_s = -1.0
		sting()
	while not _due.is_empty() and float(_due[0].get("when", 0.0)) <= t:
		var a: WakeAct = _make(_due.pop_front(), site)
		if a:
			_live.append(a)
			a.begin()
	for a: WakeAct in _live.duplicate():
		a.t += delta
		a.step(delta)
		if a.done():
			_live.erase(a)
			if a.stays():
				_keep(site, a)
			else:
				a.queue_free()
	if _due.is_empty() and _live.is_empty() and _sting_s < 0.0 and (view == null or view.over):
		var was: int = site
		_finish()
		if plan.has("chat"):
			_chat_s = 0.0
			_chat_at = was
			set_process(true)
		over.emit(was)


## Ends it now. What it would have left behind stands at once.
func stop() -> void:
	if site < 0:
		return
	var was: int = site
	for a: WakeAct in _live:
		remove_child(a)  # it gives back what it borrowed (lamps, robots, the music) before the next one looks
		a.queue_free()
	_live.clear()
	_due.clear()
	_finish()
	if _sting_s >= 0.0:  # cut off before the stinger's turn: a base never wakes without one
		_sting_s = -1.0
		sting()
	_ask(was)


func _finish() -> void:
	if view:
		view.leave()
		view = null
	_look = null
	site = -1
	set_process(false)


## What the two say about it, once the bar has nothing to show (Banter keeps chats out of the way of
## everything else, and follows the setting for them). They don't talk about a base they have left.
func _talk(delta: float) -> void:
	_chat_s += delta
	var talk: Banter = purpose.so.w.get_node_or_null("Banter") as Banter
	if talk == null or _chat_s > CHAT_WAIT_S or purpose.site != _chat_at or not plan.has("chat"):
		set_process(false)
	elif _chat_s > CHAT_AFTER_S and talk.aside({"id": "wake_%s_%d" % [purpose.planet, _chat_at], "beats": plan["chat"]}):
		set_process(false)


static func _script_of(d: Dictionary) -> GDScript:
	var path: String = str(d.get("script", ACTS % str(d.get("do", ""))))
	if not _scripts.has(path):
		_scripts[path] = load(path) if ResourceLoader.exists(path) else null
		if _scripts[path] == null:
			push_warning("[wake] no act %s" % path)
	return _scripts[path] as GDScript


func _make(d: Dictionary, i: int) -> WakeAct:
	var where: Dictionary = purpose.landmark(i)
	var script: GDScript = _script_of(d)
	if where.is_empty() or script == null:
		return null
	var a: WakeAct = script.new()
	a.moment = self
	a.purpose = purpose
	a.world = purpose.so.w
	a.lumi = purpose.so.w.get("patch") as Node3D
	a.site = i
	a.opts = d
	a.foot = where["pos"]
	a.top = where["top"]
	a.up = where["up"]
	add_child(a)
	a.global_transform = a.facing(a.foot, purpose.sm.pad_xf(i).origin)
	return a


# --- What stays ---------------------------------------------------------------------------------

func _keep(i: int, a: WakeAct) -> void:
	if not _stay.has(i):
		_stay[i] = [] as Array[WakeAct]
	(_stay[i] as Array[WakeAct]).append(a)


func _drop(i: int) -> void:
	for a: WakeAct in _stay.get(i, []):
		if is_instance_valid(a):
			a.queue_free()
	_stay.erase(i)


func _content_of(i: int) -> int:
	var p: SitePrefab = purpose.sm.prefab(i)
	return p.content.get_instance_id() if p and p.is_built and is_instance_valid(p.content) else 0


## Base i has gone up a level (HubPurpose). Some planets build the whole base anew for it, others only
## change what shows: either way its things look for their places again.
func grown(i: int) -> void:
	_ask(i)


## Hears when the base is built anew and when it goes.
func _watch(i: int) -> void:
	var p: SitePrefab = purpose.sm.prefab(i)
	if p == null or int(p.get_meta(&"wake_moment", 0)) == get_instance_id():
		return
	p.set_meta(&"wake_moment", get_instance_id())
	p.rebuilt.connect(_rebuilt.bind(i))
	p.tree_exiting.connect(_gone.bind(i))


func _gone(i: int) -> void:
	if i == _late:
		_late = -1
	_drop(i)


func _rebuilt(i: int) -> void:
	if i == _late:
		_late = -1
		var where: Dictionary = purpose.landmark(i)
		if _seen(i) and not where.is_empty():
			return _play(i, plan_of(purpose.planet, i), where, -1.0)
	if i == site:
		stop()
	else:
		_ask(i)


## Not at once: an act looks for its place with rays, and new walls and floors are only there for them a
## few physics steps later. Behind the loading screen the world stands still, and this with it.
func _ask(i: int) -> void:
	_asked[i] = BODIES_IN
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	_bodies = maxi(0, _bodies - 1)
	for i: int in _asked.keys():
		_asked[i] = int(_asked[i]) - 1
		if int(_asked[i]) <= 0:
			_stand(i)
	if _asked.is_empty() and _bodies <= 0:
		set_physics_process(false)


## A woken base comes into being (a load, a flight back, a new level): what its moment left stands there, still.
func _stand(i: int) -> void:
	_asked.erase(i)
	if i == site or i == _late or not is_inside_tree() or not HubPlan.woken(i) or purpose.sm.prefab(i) == null:
		return
	var acts: Array = plan_of(purpose.planet, i).get("acts", [])
	if acts.is_empty():
		return
	_watch(i)
	_drop(i)
	for d: Variant in acts:
		if d is Dictionary and _leaves(d):
			var a: WakeAct = _make(d, i)
			if a:
				a.rest()
				_keep(i, a)


static func _leaves(d: Dictionary) -> bool:
	var s: GDScript = _script_of(d)
	return s != null and bool(s.get_script_constant_map().get("STAYS", false)) and not bool(d.get("goes", false))
