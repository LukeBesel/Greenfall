class_name WakeMoment
extends Node3D
## The moment a base wakes: what its landmark does when Lumi switches it on. Shared by all planets.
## HubPurpose.wake() asks begin(site); the wake itself (price, gift, levels, save) stays there, so a
## moment that is cut short, or a quit in the middle of one, loses nothing.
##
## What happens is data: data/wakes/<planet>.json, one block per base, by its hub id. Any key may be left out;
## it then comes from data/wakes/_kinds.json, by the landmark's kind and turn (so two cranes on one
## planet differ), or its "any" block:
##   "line"   the bar's sentence, in place of "X is awake. Y keeps cleaning when you fly on."
##            ({landmark} and {base} are filled in)
##   "sound"  {"name", "pitch", "db"}: the landmark's own voice, first; the score's stinger follows
##            "sting_s" seconds later (negative: none)
##   "acts"   [{"do": "beam", "when": 1.2, ...}]: planet/sites/wake/act_<do>.gd (wake_act.gd says how to
##            write one), "when" seconds into it; other keys are the act's own. A planet's own act
##            gives "script": "res://..." instead of "do"
##   "look"   false: the view stays with Lumi. Or {"back", "up", "side", "aim", "hold"}: metres from
##            the landmark's foot toward the pad, above it, sideways, the share of its height the
##            view aims at, seconds held
##   "chat"   beats of Lumi and Juno's talk afterwards, as in data/banter.json
##
## The player is never held: the view drifts to the landmark and back, and any move, look or key
## brings it home at once. With Reduced motion it stays where it is.
## Some acts leave something behind (STAYS): it stands again whenever the woken base is built.
## Dev: --wake-show=SITE[,SITE] (tools/wake_preview.gd), --wake-acts='[{"do": "beam"}]'.

signal began(site: int)
signal over(site: int)

const DIR: String = "res://data/wakes/"
const ACTS: String = "res://planet/sites/wake/act_%s.gd"
const CHAT_AFTER_S: float = 1.5
const CHAT_WAIT_S: float = 40.0

var purpose: HubPurpose
var site: int = -1           # the base whose moment plays, -1: none
var t: float = 0.0
var plan: Dictionary = {}
var view: WakeView
var _due: Array[Dictionary] = []
var _live: Array[WakeAct] = []
var _stay: Dictionary = {}   # site -> Array[WakeAct]
var _sting_s: float = -1.0
var _chat_s: float = -1.0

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
	purpose.sm.site_built.connect(func(i: int, _p: SitePrefab) -> void: _stand.call_deferred(i))


# --- The plan -----------------------------------------------------------------------------------

static func _file(id: String) -> Dictionary:
	if not _files.has(id):
		var path: String = DIR + id + ".json"
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		_files[id] = d if d is Dictionary else {}
	return _files[id]


static func forget_files() -> void:
	_files.clear()


## A base's own block over its landmark kind's.
static func plan_of(planet: String, i: int) -> Dictionary:
	var e: Dictionary = HubPlan.entry(planet, i)
	if e.is_empty():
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
	if DevHooks.has("wake-acts"):  # dev: these acts instead, as JSON
		out["acts"] = JSON.parse_string(DevHooks.get_s("wake-acts", "[]"))
	return out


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

## Plays base i's moment. False when Lumi is not there to see it: the caller then plays the plain sound.
func begin(i: int) -> bool:
	var lumi: Node3D = purpose.so.w.get("patch") as Node3D
	if i != purpose.site or Loader.active or lumi == null or not lumi.is_visible_in_tree() or bool(purpose.sites.hop.flying):
		_stand.call_deferred(i)
		return false
	var where: Dictionary = purpose.landmark(i)
	if where.is_empty():
		return false
	stop()
	plan = plan_of(purpose.planet, i)
	site = i
	t = 0.0
	_sting_s = float(plan.get("sting_s", 0.0))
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
	var look: Variant = plan.get("look", {})
	if look is Dictionary and not Settings.reduced_motion:
		view = WakeView.new()
		view.name = "View"
		add_child(view)
		view.start(purpose, where, look)
	set_process(true)
	began.emit(i)
	return true


func playing() -> bool:
	return site >= 0


## The score's own sound for a woken base. A song plays, or the music rests: the biggest reward still has a sound.
static func sting() -> void:
	if not Audio.can_sting():
		Audio.play_turn("base_wake", 1.0, 0.0, "wake")
	Audio.music_sting("wake")


func _process(delta: float) -> void:
	if site < 0:
		return _talk(delta)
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
	if purpose.site != site:  # flown off in the middle of it
		stop()
	elif _due.is_empty() and _live.is_empty() and _sting_s < 0.0 and (view == null or view.over):
		var was: int = site
		_finish()
		if plan.has("chat"):
			_chat_s = 0.0
			set_process(true)
		over.emit(was)


## Ends it now. What it would have left behind stands at once.
func stop() -> void:
	if site < 0:
		return
	var was: int = site
	for a: WakeAct in _live:
		a.queue_free()
	_live.clear()
	_due.clear()
	_finish()
	_stand.call_deferred(was)


func _finish() -> void:
	if view:
		view.stop()
		view.queue_free()
		view = null
	site = -1
	set_process(false)


func _talk(delta: float) -> void:
	_chat_s += delta
	var talk: Banter = purpose.so.w.get_node_or_null("Banter") as Banter
	if talk == null or _chat_s > CHAT_WAIT_S or not plan.has("chat"):
		set_process(false)
	elif _chat_s > CHAT_AFTER_S and talk.playing.is_empty() and talk.play_free():
		talk.play({"id": "wake_%s_%d" % [purpose.planet, purpose.site], "beats": plan["chat"]})
		set_process(false)


func _make(d: Dictionary, i: int) -> WakeAct:
	var where: Dictionary = purpose.landmark(i)
	if where.is_empty():
		return null
	var path: String = str(d.get("script", ACTS % str(d.get("do", ""))))
	if not _scripts.has(path):
		_scripts[path] = load(path) if ResourceLoader.exists(path) else null
		if _scripts[path] == null:
			push_warning("[wake] no act %s" % path)
	if _scripts[path] == null:
		return null
	var a: WakeAct = (_scripts[path] as GDScript).new()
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
		var p: SitePrefab = purpose.sm.prefab(i)
		if p:  # it goes when the base's own buildings go
			p.tree_exiting.connect(_drop.bind(i), CONNECT_ONE_SHOT)
	(_stay[i] as Array[WakeAct]).append(a)


func _drop(i: int) -> void:
	for a: WakeAct in _stay.get(i, []):
		if is_instance_valid(a):
			a.queue_free()
	_stay.erase(i)


## A woken base comes into being (a load, a flight back): what its moment left stands there, still.
func _stand(i: int) -> void:
	if i == site or not is_inside_tree() or not HubPlan.woken(i) or purpose.sm.prefab(i) == null:
		return
	_drop(i)
	for d: Variant in plan_of(purpose.planet, i).get("acts", []):
		if d is Dictionary and _leaves(d):
			var a: WakeAct = _make(d, i)
			if a:
				a.rest()
				_keep(i, a)


func _leaves(d: Dictionary) -> bool:
	var path: String = str(d.get("script", ACTS % str(d.get("do", ""))))
	if not _scripts.has(path):
		_scripts[path] = load(path) if ResourceLoader.exists(path) else null
	var s: GDScript = _scripts[path] as GDScript
	return s != null and bool(s.get_script_constant_map().get("STAYS", false)) and not bool(d.get("goes", false))
