extends GutTest
## The last tracks (planet/planets/rime/tales/tracks.gd): every field's question has one answer and it is
## read from the prints themselves (tracks_plan.gd), the signs differ in shape, and the chapter on a small
## globe: boots, flags, loose snow, the hint, saves. The whole chapter is played by
## tools/rime_tale_preview.gd (--rime-tale=tracks).

const Plan := preload("res://planet/planets/rime/tales/tracks_plan.gd")
const Tracks := preload("res://planet/planets/rime/tales/tracks.gd")
## The sign each field is about: passed over, the answer must not be sure any more.
const ASKS: Array[String] = ["sole", "sole", "stride", "load", "", "newer"]


class Land extends Node3D:
	func is_settled() -> bool:
		return true
	func clear_disc(_dir: Vector3, _r: float) -> void:
		pass
	func _wet(_d: Vector3) -> bool:
		return false
	func _hub_m(_d: Vector3) -> float:
		return 200.0
	func line_near(_d: Vector3, _r: float) -> bool:
		return false


class Card extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


class World extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables


var _old: Array
var world: World
var tracks: Tracks


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, PlanetCfg.current]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	PlanetCfg.current = _old[2]


func _open(state: Dictionary = {}) -> void:
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.objectives = Card.new()
	world.add_child(world.objectives)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	var land := Land.new()
	world.add_child(land)
	var grid := SphereGrid.for_freq(205)
	tracks = Tracks.new()
	tracks.setup("tracks", {"hubs": [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], "grid": grid, "terrain": SphereTerrain.new(grid, 4471)}, land)
	tracks.set_process(false)
	world.add_child(tracks)
	world.patch.global_position = Vector3.UP * tracks.terrain.R
	tracks.open_in(world, state)
	tracks._tend()
	tracks._tend()
	_go(maxi(tracks.now(), 0))


## Sets Lumi on field n, which lays it.
func _go(n: int) -> void:
	world.patch.global_position = tracks.place_of(Tracks.name_of(n))
	tracks._tend()


func _to_field(n: int) -> void:
	GameState.stats["rime_tracks_boots"] = 1
	for k: int in n:
		GameState.stats[Tracks.key_of(k)] = 1
	tracks._tend()
	_go(n)


func _yard(n: int) -> Dictionary:
	return tracks._yards[Tracks.name_of(n)]


func _stand(n: int, at: Vector2) -> void:
	world.patch.global_position = _yard(n)["field"].from_plan(at)


func _run(seconds: float) -> void:
	for i: int in int(seconds * 10.0):
		tracks._live(0.1)


## What a save gives back: the same words, every number a float.
func _load() -> void:
	var saved: Array = [JSON.parse_string(JSON.stringify(GameState.flags["rime_tracks"])), JSON.parse_string(JSON.stringify(GameState.stats))]
	world.free()
	GameState.stats = saved[1]
	_open(saved[0])


# --- What can be read ------------------------------------------------------------------------------------

func test_the_signs_lead_to_one_flag_on_every_field() -> void:
	assert_eq(Plan.fields().size(), ASKS.size())
	for n: int in Plan.fields().size():
		var f: Dictionary = Plan.fields()[n]
		assert_eq((f["flags"] as Array).filter(func(d: Dictionary) -> bool: return bool(d.get("right", false))).size(), 1)
		assert_eq(Plan.read(f), [Plan.right_flag(f)] as Array[int], "field %d" % (n + 1))


func test_each_field_asks_its_own_question() -> void:
	for n: int in ASKS.size():
		var f: Dictionary = Plan.fields()[n]
		if ASKS[n] == "":  # the sledge: its runners go on without her, to a wrong flag
			assert_gt((Plan.v2(f["runners"][0]["path"][-1])).distance_to(Plan.v2(f["flags"][Plan.right_flag(f)]["at"])), 15.0)
			continue
		assert_gt(Plan.read(f, [ASKS[n]]).size(), 1, "field %d can't be read without '%s'" % [n + 1, ASKS[n]])
	assert_gt((Plan.fields()[1]["powder"] as Array).size(), 4, "and the second one hides its lines")


func test_every_flag_has_a_line_and_a_wrong_one_says_why() -> void:
	for f: Dictionary in Plan.fields():
		var at: Array = Plan.signs(f, Plan.lines(f))
		for i: int in at.size():
			assert_gt((at[i] as Array).size(), 0, "a line ends at flag %d" % i)
			assert_between(Plan.v2(f["flags"][i]["at"]).length(), float(f["r"]) - 4.0, float(f["r"]) - 0.3)
			if i != Plan.right_flag(f):
				assert_ne(str(f["flags"][i].get("find", "")), "")
				assert_between(str(f["flags"][i]["line"]).length(), 20, 89)
			for k: int in i:
				assert_gt(Plan.v2(f["flags"][i]["at"]).distance_to(Plan.v2(f["flags"][k]["at"])), 8.0, "flags stand apart")


## What tells two walkers apart must be seen from behind Lumi: another sole, or a third more or less.
func test_the_signs_differ_enough_to_be_seen() -> void:
	var w: Dictionary = Plan.data()["walkers"]
	var her: Dictionary = w["inger"]
	for who: String in w:
		if who != "inger" and w[who]["sole"] == her["sole"]:
			assert_gt(absf(log(float(w[who]["stride"]) / float(her["stride"]))), 0.4, who + "'s steps")
			assert_gt(absf(log(float(w[who]["size"]) / float(her["size"]))), 0.25, who + "'s feet")
	assert_lt(float(her["load_stride"]) / float(her["stride"]), 0.7, "with a load her steps are shorter")
	assert_gt(float(her["load_depth"]) - float(her["depth"]), 0.5, "and her prints stand higher")


func test_the_print_on_top_lies_square_on_the_one_below() -> void:
	var f: Dictionary = Plan.fields()[5]
	var all: Array = Plan.lines(f)
	var tops: Array = []
	for i: int in 2:
		for k: int in all[i]["ties"]:
			tops.append([all[i]["ties"][k], (all[i]["prints"][k][0] as Vector3)])
	assert_eq(tops.size(), 4, "the lines cross twice")
	for a: Array in tops:
		if a[0] > 0:
			assert_true(tops.any(func(b: Array) -> bool: return b[0] < 0 and Vector2(b[1].x - a[1].x, b[1].y - a[1].y).length() < 0.15))


## Her soles look much the same from both ends: with the load, the drag behind her left foot tells the way.
func test_with_a_load_her_left_foot_drags() -> void:
	for n: int in [3, 5]:
		for l: Dictionary in Plan.lines(Plan.fields()[n]):
			for p: Array in l["prints"]:
				assert_eq(str(p[2]).ends_with("_drag"), l["who"] == "inger" and l["load"] and p[1])


func test_her_line_is_whole_from_where_she_comes_in_to_her_flag() -> void:
	for f: Dictionary in Plan.fields():
		var way: Array = Plan.her_way(f, Plan.lines(f))
		for k: int in range(1, way.size()):
			if way[k][1] == way[k - 1][1] or not f == Plan.fields()[5]:  # in the storm she went out and came in again
				assert_lt((way[k][0] as Vector2).distance_to(way[k - 1][0]), 3.2)
		assert_lt((way[-1][0] as Vector2).distance_to(Plan.v2(f["flags"][Plan.right_flag(f)]["at"])), 2.2)


func test_blown_snow_is_kept_as_text() -> void:
	var a := PackedByteArray()
	for i: int in 1444:
		a.append(1 if (i * 7) % 5 == 0 else 0)
	var s: String = Plan.pack(a)
	assert_eq(s.length(), 361)
	assert_eq(Plan.unpack(s, a.size()), a)
	assert_eq(Plan.unpack("", 9).count(0), 9)


# --- The chapter -------------------------------------------------------------------------------------------

func test_the_fields_lie_in_a_line_and_not_on_each_other() -> void:
	_open()
	var ids: Array = range(7).map(Tracks.name_of)
	assert_eq((tracks.state["ice"] as Dictionary).keys(), ids)
	var R: float = tracks.terrain.R
	for i: int in ids.size():
		var a: Vector3 = (tracks.place_of(ids[i]) as Vector3).normalized()
		assert_lt(a.angle_to(Vector3.UP) * R, 300.0, "near enough to the base to walk")
		for k: int in i:
			var b: Vector3 = (tracks.place_of(ids[k]) as Vector3).normalized()
			var gap: float = a.angle_to(b) * R - float(tracks.plan_of(i)["r"]) - float(tracks.plan_of(k)["r"])
			assert_gt(gap, 11.0)
			if k == i - 1:
				assert_lt(gap, 43.0, "one leads on to the next")


func test_only_inger_s_boots_count() -> void:
	_open()
	for k: int in 3:
		assert_eq(tracks.now(), -1)
		if Plan.data()["boots"][k]["who"] != "inger":
			tracks._look_at_boots(k)
	assert_eq(tracks.now(), -1)
	tracks._look_at_boots(1)
	assert_eq(tracks.now(), 0)


func test_a_wrong_flag_costs_nothing_and_the_right_one_leads_on() -> void:
	_open()
	for n: int in Plan.fields().size():
		_to_field(n)
		var right: int = Plan.right_flag(Plan.fields()[n])
		for i: int in 3:
			if i != right:
				tracks._choose(n, i)
				tracks._choose(n, i)
				assert_true((_yard(n)["finds"] as Dictionary).has(i), "something lies there")
				assert_eq(tracks.now(), n)
		tracks._choose(n, right)
		assert_eq(tracks.now(), n + 1)
	assert_eq((tracks.state["tried"] as Array).size(), 12)
	tracks._tend()
	_go(6)
	assert_not_null(tracks._shelter)


## In the film the blocks are taken out of its door. Her note can be read again from then on, not only after a load.
func test_the_opened_shelter_has_its_door_and_her_note() -> void:
	_open()
	_to_field(Plan.fields().size())
	var y: Dictionary = tracks._yards[Tracks.END]
	var door: Vector3 = y["field"].from_plan(Plan.v2(y["plan"]["at"]) + Vector2(0.0, 3.2))
	var block := func() -> int:
		return (y["field"] as Node).find_children("*", "CollisionShape3D", true, false).filter(func(s: CollisionShape3D) -> bool:
			return s.shape is BoxShape3D and (s.shape as BoxShape3D).size.is_equal_approx(Vector3(1.3, 1.2, 0.3))).size()
	assert_string_contains(world.interactables.prompt(door), tr("look inside"))
	assert_eq(block.call(), 1, "closed: something solid in the door")
	tracks._open_shelter()
	GameState.stats["rime_tracks_shelter"] = 1
	await wait_process_frames(2)
	assert_string_contains(world.interactables.prompt(door), tr("read her note"))
	assert_eq(block.call(), 0, "open: he can walk in")
	assert_true(tracks._case.is_visible_in_tree(), "the case stands in it")


func test_loose_snow_blows_aside_and_stays_away_after_a_load() -> void:
	_open()
	_to_field(1)
	var y: Dictionary = _yard(1)
	var at := Vector2(-6.6, 3.0)
	assert_eq(int(y["start"][Plan.cell_at(y["plan"], at)]), 1)
	_stand(1, at)
	_run(1.5)
	assert_eq(int(y["blown"][Plan.cell_at(y["plan"], at)]), 1)
	assert_lt(tracks._snow_at(y, at), 0.01)
	# He hurries on: behind him the picture still clears.
	for k: int in 12:
		_stand(1, at + Vector2(k * 0.9, 0))
		tracks._live(0.05)
	_run(1.0)
	assert_eq((y["spots"] as Array).size(), 0)
	for k: int in 11:
		var l: Vector2 = (y["field"].q(at + Vector2(k * 0.9, 0)) + Vector2(19, 19)) * 2.0
		assert_lt((y["img"] as Image).get_pixel(int(l.x), int(l.y)).r, 0.05)
	var had: PackedByteArray = y["blown"].duplicate()
	tracks._choose(1, 1)
	_run(0.5)
	var along: int = int(tracks.state["along"])
	_load()
	assert_eq(_yard(1)["blown"], had)
	assert_eq(int(tracks.state["along"]), along)
	assert_eq(tracks.now(), 1)
	assert_true((_yard(1)["finds"] as Dictionary).has(1), "what he found still lies there")
	assert_eq((tracks.state["ice"] as Dictionary).size(), 7)


func test_the_hint_comes_late_and_goes_when_he_goes_on() -> void:
	_open()
	_to_field(2)
	_stand(2, Vector2(-1, 19.4))
	_run(60.0)
	assert_eq(tracks._glow.size(), 0)
	_run(20.0)
	assert_eq(tracks._glow.size(), 2, "a few prints glow")
	assert_lt(tracks._glow[1] - tracks._glow[0], 8)
	var way: Array = _yard(2)["way"]
	for k: int in range(int(tracks.state["along"]), tracks._glow[1] + 2):
		_stand(2, way[k][0])
		_run(0.2)
	_run(4.0)
	assert_eq(tracks._glow.size(), 0)


func test_the_test_player_finds_every_flag() -> void:
	_open()
	tracks._look_at_boots(1)
	for n: int in Plan.fields().size():
		tracks._tend()
		_go(n)
		for turn: int in 400:
			var next: Dictionary = tracks.trail_bot({})
			assert_true(next.get("pos") is Vector3)
			world.patch.global_position = next["pos"]
			tracks._live(0.1)
			if bool(next["press"]):
				break
		var here: Vector2 = _yard(n)["field"].to_plan(world.patch.global_position)
		assert_lt(here.distance_to(Plan.v2(Plan.fields()[n]["flags"][Plan.right_flag(Plan.fields()[n])]["at"])), 2.4)
		GameState.stats[Tracks.key_of(n)] = 1


# --- The card and the words --------------------------------------------------------------------------------

func test_the_steps_are_the_fields_in_order() -> void:
	var steps: Array = (PlanetFiles.read("rime", "route.json")["objectives"] as Array).filter(func(d: Dictionary) -> bool: return str(d.get("trail")) == "tracks")
	assert_eq(steps.map(func(d: Dictionary) -> String: return str(d["id"])), ["rime_tracks_boots"] + range(6).map(Tracks.key_of) + ["rime_tracks_shelter"])
	for d: Dictionary in steps:
		assert_eq(str(d["key"]), str(d["id"]))
		assert_eq(int(d["from"]), Tracks.SITE)
		assert_eq(int(d["target"]), 1)
		assert_lte(str(d["text"]).length(), 34, d["text"])
		assert_lte(str(d["short"]).length(), 22, d["short"])
		assert_lt(str(d["desc"]).length(), 70, d["desc"])
		assert_lt(str(d["lines"][0]).length(), 90, d["lines"][0])


func test_the_words_are_short_and_plain() -> void:
	var said: Array = []
	for d: Dictionary in Plan.data()["boots"] + Plan.fields().map(func(f: Dictionary) -> Dictionary: return f.get("found", {})):
		if d.has("line"):
			said.append(d["line"])
	for f: Dictionary in Plan.fields():
		for d: Dictionary in f["flags"]:
			if d.has("line"):
				said.append(d["line"])
	said.append_array(PlanetFiles.read("rime", "story.json")["tracks"])
	for s: String in said:
		assert_lt(s.length(), 90, s)
	var body: String = Plan.data()["shelter"]["note"]["body"]
	assert_lt(body.length(), 480)
	for s: String in said + [body]:
		for w: String in ["!", "station", "outpost", "cubes", "credits", "garbage"]:
			assert_false(s.to_lower().contains(w), "%s in: %s" % [w, s])
	assert_eq((PlanetFiles.read("rime", "story.json")["tracks"] as Array).size(), 3)
