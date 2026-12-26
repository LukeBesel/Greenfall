class_name WorldParcels
extends Node3D
## Parcels between worlds: a new planet needs one thing that only an earlier one has. Lumi is asked once
## the way on is open, flies back, finds his robots packing round the rocket, chooses the best pieces
## himself, and puts the parcel to use on the new planet, where something changes for good.
## Nothing of it is needed to go on, nothing is timed, and nothing can be lost: a piece in Lumi's arms
## when the game closes is back where it was.
##
## This node knows which parcel is due, asks, keeps what is done and fills the goal card. What there is to
## see and do is in story/parcels/: work.gd (the old world's half, and helpers) and one <id>.gd for each
## parcel, with its texts and numbers in data/parcels/<id>.json.
##
## What is done is kept in the profile, because the trip runs through two worlds' saves:
## Homeward.state()["parcels"][id] = {"at": step, "no": refusals, "spots": [[x, y, z]..], "taken": [offer..],
## "met": greeted, "own": what the parcel's own script keeps}.
## Steps: "go" (fly there, choose, stow), "back" (fly here, put it to use), "done". No entry: not asked yet.
## The card (story/objectives.gd) shows step() while `offer` is on, and lets go after CARD_S without
## progress, until the next landing. Tool runs are left alone unless they pass --parcels.

## In the order of the planets. One whose file isn't there is left out.
const IDS: Array[String] = ["ochre_trees", "tidewell_lens", "rime_moss", "anvil_ice"]
const DATA: String = "res://data/parcels/%s.json"
const WORK: String = "res://story/parcels/%s.gd"
const CHECK_S: float = 0.5
const CALM_S: float = 6.0
const SETTLE_S: float = 90.0        ## played since a flight, a landing or Continue: nobody is asked before that
const CARD_S: float = 900.0
const CARD_POS: int = 60000         ## the card's place on the timeline (Objectives.position)
const LAST_SHARE: float = 0.15      # the last planet asks from here
const ASK_MAX: int = 3              ## "Not now" that often, and nobody asks again

static var offer: bool = false      ## the goal card shows the parcel now
static var here: WorldParcels
static var _all: Array = []

var world: Node
var def: Dictionary = {}            ## the parcel that is due

var _t: float = 0.0
var _calm: float = 0.0
var _landed: float = 0.0            # seconds since Lumi came here
var _shown: float = 0.0
var _asking: bool = false
var _site: int = -2
var _works: Dictionary = {}         # parcel id -> ParcelWork, for the parcels of this planet


static func attach(w: Node) -> void:
	offer = false
	if w == null or w.get_node_or_null("WorldParcels") != null or (EndingWatch.for_tools() and not DevHooks.has("parcels")):
		return
	var n := WorldParcels.new()
	n.name = "WorldParcels"
	n.world = w
	w.add_child(n)


func _enter_tree() -> void:
	here = self


func _exit_tree() -> void:
	offer = false
	if here == self:
		here = null


static func all() -> Array:
	if _all.is_empty():
		for id: String in IDS:
			if FileAccess.file_exists(DATA % id):
				_all.append(JSON.parse_string(FileAccess.get_file_as_string(DATA % id)))
	return _all


# --- What is done ---------------------------------------------------------------------------------

static func state(id: String) -> Dictionary:
	var kept: Dictionary = Homeward.state().get_or_add("parcels", {})
	return kept.get_or_add(id, {})


static func sanitize(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not d is Dictionary:
		return out
	for id: Variant in d:
		if not (d as Dictionary)[id] is Dictionary:
			continue
		var src: Dictionary = d[id]
		var s: Dictionary = {}
		if str(src.get("at", "")) in ["go", "back", "done"]:
			s["at"] = str(src["at"])
		if int(src.get("no", 0)) > 0:
			s["no"] = int(src["no"])
		if src.get("taken") is Array:
			s["taken"] = (src["taken"] as Array).map(func(i: Variant) -> int: return int(i))
		if src.get("met", false):
			s["met"] = true
		if src.get("spots") is Array:
			s["spots"] = (src["spots"] as Array).filter(func(e: Variant) -> bool: return e is Array and (e as Array).size() >= 3)
		if src.get("own") is Dictionary:
			s["own"] = src["own"]
		out[str(id)] = s
	return out


static func at(d: Dictionary) -> String:
	return str(state(str(d["id"])).get("at", ""))


## What a parcel's own script keeps, for as long as the profile lives.
static func own(d: Dictionary) -> Dictionary:
	return state(str(d["id"])).get_or_add("own", {})


## How many pieces Lumi has stowed.
static func taken(d: Dictionary) -> Array:
	return state(str(d["id"])).get_or_add("taken", [])


static func due() -> Dictionary:
	var pid: String = PlanetSteps.planet()
	for d: Dictionary in all():
		if at(d) in ["go", "back"]:
			return d
	for d: Dictionary in all():
		var k: int = Homeward.planet_index(str(d["to"]))
		if at(d) == "" and str(d["to"]) == pid and int(state(str(d["id"])).get("no", 0)) < ASK_MAX \
				and _way_on(k) and _base_awake(d) \
				and Homeward.world_of(Homeward.planet_index(str(d["from"]))) >= 0:
			return d
	return {}


## A planet's home base is awake from the first landing and never marked as woken.
static func _base_awake(d: Dictionary) -> bool:
	return HubPlan.is_home(str(d["to"]), int(d["base"])) or HubPlan.woken(int(d["base"]))


## The way to the next planet is open. The last planet has none: as much of it is clean.
static func _way_on(k: int) -> bool:
	return Homeward.leave_ready(k) or Homeward.leave_pct(k) <= 0.0 and Homeward.clean_share(k) >= LAST_SHARE


## Seconds played on this planet: what a parcel left there grows or melts by.
static func clock() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func keep() -> void:
	_shown = 0.0
	Homeward.save()


# --- The card -------------------------------------------------------------------------------------

static func step() -> Dictionary:
	return here._step() if is_instance_valid(here) else {}


func _step() -> Dictionary:
	if def.is_empty():
		return {}
	var out: bool = at(def) == "go"
	var goal: String = str(def["from"] if out else def["to"])
	if goal != PlanetSteps.planet():
		var port: int = Homeward.planet_index(goal)
		return {"id": "parcel_fly", "_parcel": true, "_onward": port, "type": "ending", "_ending": true, "_home_route": true,
			"text": TranslationServer.translate(str(def["away" if out else "back"])),
			"desc": "%s\n%s  ›  %s  ›  %s" % [TranslationServer.translate(str(def["go" if out else "back_why"])), TranslationServer.translate("Rocket"), TranslationServer.translate("Other planets"), Homeward.planet_name(port)]}
	var card: Dictionary = {"id": "parcel", "_parcel": true, "type": "ending", "_ending": true}
	if out and _site != 0:  # the pieces and the boxes are at the home base, where Lumi landed
		card["text"] = TranslationServer.translate("Back to %s") % HubPlan.hub_name(goal, 0)
		card["desc"] = TranslationServer.translate(str(def["go"]))
		card["_base"] = 0
		return card
	if not out and _site != int(def["base"]):
		card["text"] = TranslationServer.translate(str(def["hop"]))
		card["desc"] = TranslationServer.translate(str(def["hop_why"]))
		card["_base"] = int(def["base"])
		return card
	var w: ParcelWork = work(def)
	if w != null:
		card.merge(w.old_card() if out else w.new_card())
	return card


static func flight_site(card: Dictionary) -> int:
	return int(card.get("_base", -1))


## Where the card's marker stands (null: at the rocket).
func target() -> Variant:
	var w: ParcelWork = work(def)
	if w == null or not w.open:
		return null
	return w.old_target() if at(def) == "go" else w.new_target()


## The script of a parcel that has a half on this planet, else null.
func work(d: Dictionary) -> ParcelWork:
	return _works.get(str(d.get("id", ""))) as ParcelWork


# --- Time ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_S:
		return
	var dt: float = _t
	_t = 0.0
	tick(dt)


func tick(dt: float) -> void:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites == null or sites.sm == null or sites.purpose == null or world.get("launching") == true or sites.hop.flying:
		offer = false
		_landed = 0.0
		return
	def = due()
	if sites.purpose.site != _site:
		for w: ParcelWork in _works.values():
			w.close()
		_shown = 0.0
		_site = sites.purpose.site
	if _ready_here(sites):
		_work_here()
	if def.is_empty():
		offer = false
		return
	if _story_night():
		offer = false
		return
	if at(def) == "":
		offer = false
		if _may_ask(dt, _quiet()):
			_ask()
		return
	_shown += dt
	var doing: ParcelWork = work(def)
	# No text: the base still builds up, and the parcel's things come after it.
	offer = _shown < CARD_S and not (doing != null and doing.busy) and _step().has("text")


## Tidewell's big wind (steps tw_wind_*) is one piece from the warning to the morning: the card is its own.
func _story_night() -> bool:
	var ob: Objectives = world.get("objectives") as Objectives
	return ob != null and ob.step < ob.chain.size() and str(ob.chain[ob.step].get("id", "")).begins_with("tw_wind_")


## Every parcel with a half at this base: what is there for good, and what there is to do now.
func _work_here() -> void:
	var pid: String = PlanetSteps.planet()
	for d: Dictionary in all():
		var old: bool = str(d["from"]) == pid and _site == 0
		var new: bool = str(d["to"]) == pid and _site == int(d["base"])
		var how: String = at(d)
		if not (old and how == "go" or new and how in ["back", "done"]):
			continue
		var w: ParcelWork = work(d)
		if w == null:
			w = (load(WORK % str(d["id"])) as GDScript).new()
			w.name = str(d["id"])
			w.parcels = self
			w.world = world
			w.def = d
			_works[str(d["id"])] = w
			add_child(w)
		w.site = _site
		if new:
			w.stand()
		if how != "done":
			w.open = true
			if old:
				w.set_out()
			else:
				w.set_up()


func _ready_here(sites: OrbitSites) -> bool:
	var p: SitePrefab = sites.sm.prefab(_site)
	return p != null and p.is_built and p.is_inside_tree() and world.get("interactables") != null


## The question opens by itself, so it waits until he has looked round after an arrival, and for a quiet moment.
func _may_ask(dt: float, quiet: bool) -> bool:
	_landed = 0.0 if Loader.active else _landed + dt
	_calm = _calm + dt if quiet and _landed >= SETTLE_S else 0.0
	return _calm >= CALM_S and not _asking


func _quiet() -> bool:
	var d: HomewardDirector = HomewardDirector.of(world)
	return d != null and d._calm() and not Surprises.holds(world)


func _ask() -> void:
	_asking = true
	var box := ChoiceBox.ask(tr(str(def["title"])), tr(str(def["ask"])), [tr(str(def["no"])), tr(str(def["yes"]))], true)
	box.chosen.connect(answer)


func answer(i: int) -> void:
	var s: Dictionary = state(str(def["id"]))
	if i == 1:
		s["at"] = "go"
		_asking = false
		Audio.play("chime", 1.0, -6.0)
	else:
		s["no"] = int(s.get("no", 0)) + 1  # _asking stays: not again before the world is loaded anew
	keep()
