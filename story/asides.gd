extends RefCounted
## One small optional line on the goal card while Verdance's last goals are only "Clean Verdance to N%":
## a yard game or a race Lumi has not won yet. The goal, its beam and its progress stay as they are.
## Shown by ui/objective_card.gd. One that can be started now comes before one whose ground is still
## under trash; the line moves on to the next one every TURN_S.

const GOALS: Array[String] = ["pct_17", "pct_21", "pct_25"]
const TURN_S: float = 240.0
const LOOK_MS: int = 2000

var _text: String = ""
var _at: int = -LOOK_MS
var _locale: String = ""


## The line for this step, "" when there is none.
func line(def: Dictionary, world: Node) -> String:
	if str(def.get("id", "")) not in GOALS or not is_instance_valid(world) \
			or YardGames.on_screen(world) or Races.on_screen(world):
		_at = -LOOK_MS
		return ""
	var now: int = Time.get_ticks_msec()
	var locale: String = TranslationServer.get_locale()
	if now - _at >= LOOK_MS or locale != _locale:
		_at = now
		_locale = locale
		_text = words(pick(open_now(world), int(now / (TURN_S * 1000.0))))
	return _text


## What is there to play and not won: [{"name", "site", "left": hexes of its ground still under trash}].
static func open_now(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var games: YardGames = YardGames.of(world)
	if games != null:
		for d: Dictionary in games.defs:
			if not YardGames.won(d["id"]) and games.offered(d):
				out.append({"name": d["name"], "site": int(d["site"]), "left": games.trash_left(d)})
	var races := world.get_node_or_null("Races") as Races
	if races != null:
		for d: Dictionary in races.defs:
			if not Races.won(d["id"]) and races.offered(d):
				out.append({"name": d["name"], "site": int(d["course"]["site"]), "left": races.trash_left(d)})
	return out


## The one to name: by turns among those that can start, else the one with the least ground to clear.
static func pick(list: Array[Dictionary], turn: int) -> Dictionary:
	var ready: Array[Dictionary] = list.filter(func(d: Dictionary) -> bool: return d["left"] == 0)
	if not ready.is_empty():
		return ready[turn % ready.size()]
	var best: Dictionary = {}
	for d: Dictionary in list:
		if best.is_empty() or d["left"] < best["left"]:
			best = d
	return best


static func words(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var title: String = TranslationServer.translate(d["name"])
	var town: String = HubPlan.hub_name("verdance", d["site"])
	if int(d["left"]) == 0:
		return TranslationServer.translate("Optional: %s at %s") % [title, town]
	return TranslationServer.translate("Optional: clear the ground for %s at %s. Hexes left: %d") % [title, town, d["left"]]
