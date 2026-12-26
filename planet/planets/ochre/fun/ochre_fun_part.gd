class_name OchreFunPart
extends OchreMoment
## One kind of small surprise on Ochre (ochre_fun.gd). It has all the tools of a side moment
## (ground_xf(), on_ground(), use_at(), solid(), kit(), put(), say() ..) plus the ones here.
## Things that have to be there only near Lumi: build them when he comes within reach in tick(), free
## them when he leaves. Anything random that a load must not change comes from pick01().

var fun: OchreFun


## About three times a second while Ochre is played. `free`: the game is in the player's hands.
func tick(_dt: float, _lumi: Vector3, _free: bool) -> void:
	pass


## A race has begun while this part had the turn: end at once and put everything back.
func cut() -> void:
	pass


## This part's own dictionary in the save. Whole numbers come back from a save as 3.0: read them with int().
func state() -> Dictionary:
	var every: Dictionary = GameState.flags.get(OchreFun.STATE, {})
	GameState.flags[OchreFun.STATE] = every
	if not every.has(id):
		every[id] = {}
	return every[id]


## Counted for good, for goals: GameState.stats["ochre_f_<what>"].
func tally(what: String, n: int = 1) -> int:
	var key: String = "ochre_f_" + what
	GameState.stats[key] = int(GameState.stats.get(key, 0)) + n
	return int(GameState.stats[key])


## 0 to 1, the same every time for the same numbers.
static func pick01(a: int, salt: int) -> float:
	return float(absi(hash(Vector2i(a, salt))) % 100003) / 100003.0


## The base whose pad Lumi stands on or near (-1: out in the land).
func base_near(at: Vector3, within_m: float = 95.0) -> int:
	for i: int in all.land.hub_dirs.size():
		if (all.land.hub_dirs[i] as Vector3).angle_to(at.normalized()) * all.land.terrain.R < within_m:
			return i
	return -1


static func awake(site: int) -> bool:
	return site == 0 or bool(HubPlan.state(site).get("woken", false))


## The crew's robots that have a body, nearest to `at` first: [{name, model, bot (SphereBot), state, ..}].
func bots_near(at: Vector3, within_m: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fleet: SphereFleet = all.world.get("fleet") as SphereFleet
	if fleet == null or not is_instance_valid(fleet.crew):
		return out
	for u: Dictionary in fleet.crew.near_units():
		if is_instance_valid(u.get("bot")) and (u["bot"] as Node3D).global_position.distance_to(at) <= within_m:
			out.append(u)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["bot"] as Node3D).global_position.distance_squared_to(at) < (b["bot"] as Node3D).global_position.distance_squared_to(at))
	return out


## A small notice in the message bar (the caller gives tr("...")).
func tell(text: String) -> void:
	EventBus.toast.emit(text, "story")


## Lumi thinks it, or Juno says it: [{"lumi": ".."}, {"juno": ".."}]. The bubble of story/banter.gd; false if it is
## not the moment for it. The caller gives texts through tr(). While a part has the turn small talk waits, so this
## goes through line_of().
func chat(beats: Array) -> bool:
	var b: Banter = all.world.get_node_or_null("Banter") as Banter
	return b != null and b.line_of(fun, {"id": "ochre_" + id, "beats": beats})
