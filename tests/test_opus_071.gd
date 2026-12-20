extends GutTest
## [O071] The guidance oracle's own contract (tools/opus/o071/oracle.gd). The real-game evidence is
## the bot traces (tools/opus/o071/trace_run.gd); these pin the parts that must never lie:
## the broke counterfactual restores every wallet exactly, and only junk-earned currencies count
## as something "go clean" can supply.

const Oracle := preload("res://tools/opus/o071/oracle.gd")

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = GameState.currencies.duplicate()


func after_each() -> void:
	GameState.currencies = _saved


func test_broke_counterfactual_restores_wallets_exactly() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(1234.5)
	GameState.currencies["parts"] = BigNum.from_float(7.25)
	var w := Node.new()
	add_child_autofree(w)
	var r: Dictionary = Oracle.judge_broke(w)
	assert_true(bool(r.get("broke", false)), "marked as the broke variant")
	assert_almost_eq((GameState.currencies["cubes"] as BigNum).to_float(), 1234.5, 0.0001, "cubes restored")
	assert_almost_eq((GameState.currencies["parts"] as BigNum).to_float(), 7.25, 0.0001, "parts restored")


func test_no_world_is_not_a_verdict() -> void:
	var w := Node.new()
	add_child_autofree(w)
	var r: Dictionary = Oracle.judge(w)
	assert_true(bool(r.ok), "no objectives node: nothing is judged")
	assert_eq(str(r.why), "no world")


func test_cleaning_supplies_only_junk_currencies() -> void:
	assert_true(Oracle._cleaning_supplies("cubes"), "bales pay cubes")
	assert_true(Oracle._cleaning_supplies("parts"), "Parts are found in junk")
	assert_false(Oracle._cleaning_supplies("no_such_currency"), "an unknown currency is not earned by cleaning")


# --- Goals with no place: the card's why line is the only shown action ---------------------------
# A goal whose step_target has no place (to == "") gets no beam and no outline; the card's title
# and its why line (Objectives.goal_reason, data/story_reasons.json) are all the player sees.
# The oracle's staged sweep (tools/opus/o071, --beam-audit run) found the last goals of the chain
# falling to the default why "Every clean hex turns green.", which names no way to advance.

class Hud extends Node:
	pass


class World extends Node:
	var goals: Goals
	var hud: Node
	var patch: Node3D
	var field: HexField


func _objectives() -> Objectives:
	var w := World.new()
	add_child_autofree(w)
	w.hud = Hud.new()
	w.add_child(w.hud)
	w.goals = Goals.new()
	w.add_child(w.goals)
	w.goals.world = w
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.chain = []
	o.revealed = true
	return o


## Goals reached through _home_route (the finale's own card text) are not judged here.
const HOME_ROUTE_IDS: Array[String] = ["home_last_seed", "home_launch"]


func _placeless_with_default_why() -> Array[String]:
	var o := _objectives()
	var data: Dictionary = Economy.read_json("res://data/goals.json")
	var dflt: String = str((Economy.read_json("res://data/story_reasons.json") as Dictionary).get("goal_reasons", {}).get("default", ""))
	var out: Array[String] = []
	for i: int in (data.get("goals", []) as Array).size():
		var g: Dictionary = (data["goals"][i] as Dictionary).duplicate()
		if str(g.get("id", "")) in HOME_ROUTE_IDS:
			continue
		g["_goal"] = i
		var to: String = str(o.step_target(g).get("to", "?"))
		var title: String = str(g.get("text", ""))
		if to == "" and Objectives.goal_reason(g) == dflt and not title.contains("{"):
			out.append(str(g["id"]))
	return out


func test_every_placeless_goal_names_how_to_advance() -> void:
	var bad := _placeless_with_default_why()
	assert_eq(bad, [] as Array[String], "goals with no beam and only the default why: %s" % ", ".join(bad))


## "Open the Ark Bridge" / "Seed a new world" are done in Pause > Ark Bridge. On base the card fell
## to the generic stat rule and outlined a dirty hex with the beam on it: a shown action that can
## never advance the goal (and none at all once the world is clean).
func test_menu_goals_never_send_lumi_to_clean() -> void:
	var o := _objectives()
	for i: int in [93, 98, 101]:
		var g: Dictionary = (Economy.read_json("res://data/goals.json")["goals"][i] as Dictionary).duplicate()
		g["_goal"] = i
		assert_ne(str(o.step_target(g).get("to", "?")), "hex", "%s (%s) points at dirty ground" % [g["id"], g["text"]])
