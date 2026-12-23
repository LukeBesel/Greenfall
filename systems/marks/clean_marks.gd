class_name CleanMarks
extends Node3D
## Something new at each "Clean N%" step, on every planet: the number on the card is also a thing in the
## world. data/planets/<id>/marks.json: {"marks": [{"id", "pct" (0..1), "site", "wren" or "juno" or "lumi": the
## line when it is first seen}]}; the thing itself is planet/planets/<id>/marks/<mark id>.gd (CleanMark).
##
## A mark whose base is far away waits there, new, until Lumi comes: the card's step is done either way.
## A save already past a mark finds it standing, without the moment.
## Saved: GameState.flags["clean_marks"] = {"top": the highest share seen, "seen": [ids], "own": {id: {..}}}.

const STATE: String = "clean_marks"

var world: Node


static func attach(p_world: Node) -> CleanMarks:
	var m := CleanMarks.new()
	m.name = "CleanMarks"
	m.world = p_world
	p_world.add_child(m)
	return m


static func st() -> Dictionary:
	if not GameState.flags.get(STATE) is Dictionary:
		GameState.flags[STATE] = {"top": 0.0, "seen": [], "own": {}}
	return GameState.flags[STATE]


static func state_of(id: String) -> Dictionary:
	var own: Dictionary = st().get_or_add("own", {})
	return own.get_or_add(id, {})


func keep_free(_key: String, _xf: Transform3D, _half: Vector2) -> void:
	pass


func use_at(_mark: CleanMark, _xf: Transform3D, _words: Variant, _on_use: Callable, _radius: float) -> Node3D:
	return null


func drop_use(_n: Node3D) -> void:
	pass
