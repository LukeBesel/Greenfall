class_name YardGames
extends Node3D
## Small games to play again and again, beside the story: a painted board stands where one is, E there and
## it begins. The first win is easy and unlocks something Lumi keeps on every planet; a second, hard mark
## gives a hat. Losing costs nothing.
##
## Which games there are, where, and what they unlock: data/yard_games.json. The base of a game:
## yard_game.gd; the games themselves: toss.gd and others beside it. Throwing trash anywhere, the first
## unlock: free_throw.gd. How to add one: docs/YARD_GAMES.md.
## Saved: flags["yard_games"][id] = {"best", "won", "master", "tries", "told"}; flags["games_won"] = the ids
## won, which travel with Lumi (systems/locker_items.gd); flags["throw_best"] = {"far", "bin"} in centimetres.
## Stats: "yard_games_won", "throw_far_m", "throw_bin_m".
## Dev: --game=ID plays one with a test player (tools/games_play.gd), --game-open opens all of them.

signal ended(id: String, points: int)

const Props := preload("res://planet/races/race_props.gd")
const Hud := preload("res://planet/games/yard_hud.gd")
const Game := preload("res://planet/games/yard_game.gd")
const FreeThrow := preload("res://planet/games/free_throw.gd")
const PATH: String = "res://data/yard_games.json"
const NEAR_M: float = 220.0
const POLL_S: float = 0.5
const BOARD_REACH: float = 5.4
const AWAY_M: float = 11.0       # so far from the line and the game is left
const RESULT_S: float = 6.0

var world: Node
var so: SliceOrbit
var lumi: Patch
var planet: String = ""
var defs: Array[Dictionary] = []
var hud: Hud
var game: Game                   # the one being played
var free: FreeThrow
var _boards: Dictionary = {}     # id -> Node3D
var _cells: Dictionary = {}      # id -> the hexes its ground lies on
var _wait: float = 1.0
var _result_t: float = 0.0

static var _all: Array = []


static func attach(p_so: SliceOrbit) -> YardGames:
	var g := YardGames.new()
	g.name = "YardGames"
	g.so = p_so
	g.world = p_so.w
	p_so.w.add_child(g)
	if DevHooks.has("games-lane"):  # dev: free ground for a new game
		p_so.w.add_child((load("res://tools/games_lane.gd") as GDScript).new())
	if DevHooks.has("game"):
		p_so.w.add_child((load("res://tools/games_play.gd") as GDScript).new())
	return g


static func of(p_world: Node) -> YardGames:
	return p_world.get_node_or_null("YardGames") as YardGames if is_instance_valid(p_world) else null


static func running(p_world: Node) -> bool:
	var g: YardGames = of(p_world)
	return g != null and g.game != null


## Ends a game that is on, without a result.
static func leave(p_world: Node) -> void:
	var g: YardGames = of(p_world)
	if g != null and g.game != null:
		g._leave()


static func on_screen(p_world: Node) -> bool:
	var g: YardGames = of(p_world)
	return g != null and (g.game != null or g._result_t > 0.0)


static func all() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))["games"]
	return _all


static func saved(id: String) -> Dictionary:
	var f: Variant = GameState.flags.get("yard_games")
	if not f is Dictionary:
		f = {}
		GameState.flags["yard_games"] = f
	if not (f as Dictionary).get(id) is Dictionary:
		f[id] = {}
	return f[id]


## Won here or on another planet's save.
static func won(id: String) -> bool:
	var list: Variant = GameState.flags.get("games_won")
	return list is Array and id in (list as Array)


## Whether the game that unlocks this has been won.
static func perk(what: String) -> bool:
	for d: Dictionary in all():
		if str(d.get("perk", "")) == what:
			return won(d["id"])
	return false


## The longest throws, in metres: "far" anywhere, "bin" into a trash bin.
static func throw_best(kind: String) -> float:
	var f: Variant = GameState.flags.get("throw_best")
	return float((f as Dictionary).get(kind, 0)) / 100.0 if f is Dictionary else 0.0


## Writes a throw down. True when it is a new best.
static func note_throw(kind: String, metres: float) -> bool:
	if not GameState.flags.get("throw_best") is Dictionary:
		GameState.flags["throw_best"] = {}
	var best: Dictionary = GameState.flags["throw_best"]
	var cm: int = int(metres * 100.0)
	if cm <= int(best.get(kind, 0)):
		return false
	best[kind] = cm
	GameState.stats["throw_%s_m" % kind] = cm / 100.0
	return true


func _ready() -> void:
	planet = PlanetCfg.current_or("verdance")
	for d: Dictionary in all():
		if d["planet"] == planet:
			defs.append(d.duplicate(true))
	hud = Hud.new()
	add_child(hud)
	free = FreeThrow.new()
	free.games = self
	add_child(free)


func _exit_tree() -> void:
	if game != null:
		Subtitles.race_hold(false)


func def_of(id: String) -> Dictionary:
	for d: Dictionary in defs:
		if d["id"] == id:
			return d
	return {}


# --- Its ground ---------------------------------------------------------------------------------------

## The line's frame: its middle on the ground, -Z the way the game looks.
func line_xf(def: Dictionary) -> Transform3D:
	var base: Transform3D = so.globe.site_manager.sites[int(def["site"])]["transform"]
	var at: Vector3 = (base * Vector3(def["at"][0], 0, def["at"][1])).normalized()
	var a: float = deg_to_rad(float(def["turn"]))
	var on: Vector3 = base.basis * Vector3(sin(a), 0, -cos(a))
	return Transform3D(SphereMath.basis_from_up_fwd(at, on.slide(at).normalized()), so.globe.terrain.ground(at))


## Level ground a base keeps for its game, as discs (x, z, radius) in its own frame: snow drifts would hide it.
static func flats(p_planet: String, base: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for d: Dictionary in all():
		if d["planet"] != p_planet or str(HubPlan.entry(p_planet, int(d["site"])).get("id", "")) != base:
			continue
		var a: float = deg_to_rad(float(d["turn"]))
		for ahead: float in range(-4, int(d["long_m"]) + 1, 4):
			out.append(Vector3(float(d["at"][0]) + sin(a) * ahead, float(d["at"][1]) - cos(a) * ahead, float(d["wide_m"]) * 0.5))
	return out


## A place on that ground: `side` metres to the right of the line's middle, `ahead` metres past it.
func spot(line: Transform3D, side: float, ahead: float, high: float = 0.0) -> Vector3:
	var up: Vector3 = (line.origin + line.basis.x * side - line.basis.z * ahead).normalized()
	return so.globe.terrain.ground(up) + up * high


func board_xf(def: Dictionary) -> Transform3D:
	var line: Transform3D = line_xf(def)
	var at: Vector3 = spot(line, 4.7, 1.0)
	var t := Transform3D(SphereMath.basis_from_up_fwd(at.normalized(), (-line.basis.z).slide(at.normalized()).normalized()), at)
	return Transform3D(Basis(t.basis.y, -0.6) * t.basis, at)


func cells(def: Dictionary) -> Array:
	var id: String = def["id"]
	if not _cells.has(id):
		var line: Transform3D = line_xf(def)
		var seen: Dictionary = {}
		for ahead: int in range(-3, int(def["long_m"]) + 1, 3):
			for side: float in [-0.5, 0.0, 0.5]:
				seen[so.globe.grid.cell_at(spot(line, side * float(def["wide_m"]), ahead).normalized())] = true
		_cells[id] = seen.keys()
	return _cells[id]


## Hexes of its ground still under trash.
func trash_left(def: Dictionary) -> int:
	if DevHooks.has("game-open"):
		return 0
	var field: SphereField = world.get("field") as SphereField
	return cells(def).reduce(func(n: int, c: int) -> int: return n + int(field.counts_hex(c) and field.hex_clean[c] == 0), 0)


func offered(def: Dictionary) -> bool:
	if DevHooks.has("game-open") or DevHooks.has("game"):
		return true
	var site: int = int(def["site"])
	return HubPlan.is_home(planet, site) or HubPlan.woken(site)


func busy() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	return sites != null and sites.hop != null and sites.hop.flying or bool(world.get("launching"))


# --- The boards ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _result_t > 0.0:
		_result_t -= delta
		if _result_t <= 0.0 and game == null:
			hud.hide_all()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if lumi == null:
		if world.get("patch") == null or world.get("interactables") == null or so.cam == null:
			return
		lumi = world.get("patch") as Patch
		free.setup(lumi, so.cam as SphereCam)
	for def: Dictionary in defs:
		_tend(def)


func _tend(def: Dictionary) -> void:
	var id: String = def["id"]
	var far: float = line_xf(def).origin.distance_to(lumi.global_position)
	var on: bool = offered(def) and far < NEAR_M
	if on and far < 90.0:
		def["_left"] = trash_left(def)
	on = on and (_boards.has(id) or int(def.get("_left", 1)) == 0)  # it goes up on clean ground
	if on and not _boards.has(id):
		_put_up(def)
	elif not on and _boards.has(id) and game == null:
		(world.get("interactables") as Interactables).unregister(_boards[id])
		_boards[id].queue_free()
		_boards.erase(id)


func _put_up(def: Dictionary) -> void:
	var id: String = def["id"]
	var board: Node3D = Props.board(tr(str(def["name"])), ["", "", ""], false)
	add_child(board)
	board.global_transform = board_xf(def)
	_boards[id] = board
	write_board(def)
	var use: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = use.register(board, BOARD_REACH, _prompt.bind(def), _press.bind(def), func() -> bool: return game == null and not Races.running(world) and not busy())
	use.mark_build(e, true)
	e["over_sled"] = true
	if not saved(id).get("told", false) and not won(id):
		saved(id)["told"] = true
		EventBus.toast.emit(tr("The Scoopies have set up a game: %s. Look for its board.") % tr(str(def["name"])), "hint")


func write_board(def: Dictionary) -> void:
	if not _boards.has(def["id"]):
		return
	var board: Node3D = _boards[def["id"]]
	var mine: Dictionary = saved(def["id"])
	Props.set_line(board, 0, tr(str(def["how"])))
	if not won(def["id"]):
		Props.set_line(board, 1, tr("To win: %d points") % int(def["pass"]))
		Props.set_line(board, 2, tr(str(def["unlock"])))
	else:
		Props.set_line(board, 1, tr("Your best: %d points") % int(mine.get("best", 0)))
		Props.set_line(board, 2, tr("Master: %d points") % int(def["master"]))


func _prompt(def: Dictionary) -> String:
	if not lumi.carried.is_empty():
		return "~ " + tr("Put the bale down to play")
	return tr("%s   play %s") % ["E", tr(str(def["name"]))]


func _press(def: Dictionary) -> void:
	if lumi.carried.is_empty():
		start(def["id"])


# --- A game -------------------------------------------------------------------------------------------

func start(id: String) -> void:
	if game != null or lumi == null:
		return
	var def: Dictionary = def_of(id)
	var sled: HoverSled = OrbitSites.of(world).sled
	if sled != null and sled.mounted:
		sled.dismount()
	free.stop()
	saved(id)["tries"] = int(saved(id).get("tries", 0)) + 1
	Subtitles.race_hold(true)
	_result_t = 0.0
	hud.hide_all()
	hud.open(tr(str(def["name"])))
	game = (load("res://planet/games/%s.gd" % def["script"]) as GDScript).new()
	game.games = self
	game.def = def
	game.line = line_xf(def)
	add_child(game)
	game.begin()


func _physics_process(delta: float) -> void:
	if game == null:
		return
	if not is_instance_valid(lumi) or busy() or OrbitSites.of(world).sled.mounted \
			or lumi.global_position.distance_to(game.line.origin) > maxf(AWAY_M, game.room_m()):
		_leave()
		return
	game.tick(delta)
	if game.done:
		_finish()


## Lumi has walked away: no result.
func _leave() -> void:
	_close()
	hud.open(tr("Game stopped"))
	hud.show_line(tr("Try again at the board."))
	_result_t = 3.5


func _close() -> void:
	game.end()
	game.queue_free()
	game = null
	Subtitles.race_hold(false)


func _finish() -> void:
	var def: Dictionary = game.def
	var points: int = game.points
	_close()
	var id: String = def["id"]
	var mine: Dictionary = saved(id)
	var record: bool = points > int(mine.get("best", 0))
	if record:
		mine["best"] = points
	var passed: bool = points >= int(def["pass"])
	var first: bool = passed and not won(id)
	var master: bool = points >= int(def["master"]) and not mine.get("master", false)
	var words: String
	if first:
		words = tr("Unlocked: %s") % tr(str(def["unlock"]))
		match str(def["perk"]):
			"throw", "strong", "snow":
				words += "\n" + Objectives.glyphs(tr("With empty hands, hold {drop} to aim.\nLet go to throw."))
			"glide":
				words += "\n" + Objectives.glyphs(tr("Jump, then hold {jump} again in midair."))
	elif points >= int(def["master"]):
		words = tr("Master score!")
	elif passed:
		words = tr("Well played!")
	else:
		words = tr("The goal is %d points. Try again?") % int(def["pass"])
	var more: String = tr("Your best score") if record and int(mine["tries"]) > 1 else ""
	_result_t = RESULT_S
	Audio.play("fanfare" if first or master else "confirm", 1.0 if passed else 0.8, -5.0)
	if passed:
		mine["won"] = true
	if first:
		var list: Array = GameState.flags.get("games_won", [])
		list.append(id)
		GameState.flags["games_won"] = list
		GameState.stats["yard_games_won"] = int(GameState.stats.get("yard_games_won", 0)) + 1
		EventBus.toast.emit(Objectives.glyphs(tr(str(def["told"]))), "reward")
	if master:
		mine["master"] = true
		GameState.stats["game_%s_master" % id] = 1
		var prize := _hat(def)
		if prize != "":
			more = prize if more == "" else prize + "\n" + more
	hud.show_result(points, words, more)
	write_board(def)
	ended.emit(id, points)


func _hat(def: Dictionary) -> String:
	var hat: Dictionary = LumiStyle.option("head", str(def.get("hat", "")))
	if hat.is_empty():
		return ""
	var earned: Array = GameState.flags.get("style_earned", [])
	var key: String = "head:%s" % def["hat"]
	if not key in earned:
		earned.append(key)
	GameState.flags["style_earned"] = earned
	var line: String = tr("You won: %s") % tr(str(hat["name"]))
	EventBus.toast.emit(line, "reward")
	return line
