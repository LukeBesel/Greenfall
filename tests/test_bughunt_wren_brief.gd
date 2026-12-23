extends GutTest
## [bughunt] WREN's first briefing at the signal tower (who she is, "the crash broke your lift coil,
## Verdance has a spare at Garden Row") and her line for a new story step were marked as said the
## moment they were queued (flags.wren_briefed, flags.wren_steps). They wait behind her wake line and
## behind any open screen, so a game saved and closed in those seconds came back with the lines
## gone for good (the same loss as O196's once lines). They are marked as she says them now.

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"signal_tower": 1}
	GameState.stats = {"hexes_cleaned": 0}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


## A world with WREN and the real Verdance chain standing on "Clean a hex", as after a load.
func _session() -> Dictionary:
	var src := GDScript.new()
	src.source_code = "extends Node\nvar wren\nvar patch\nvar modal := false\nfunc any_modal_open() -> bool:\n\treturn modal\n"
	src.reload()
	var w: Node = src.new()
	add_child_autofree(w)
	var wren := Wren.new()
	wren.world = w
	w.add_child(wren)
	w.set("wren", wren)
	wren.set_process(false)
	var ob: Objectives = autofree(Objectives.new())
	ob.world = w
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	ob.chain = cfg["objectives"]
	ob.wren_brief = (cfg["wren_brief"] as Dictionary)["lines"]
	for i: int in ob.chain.size():
		if str(ob.chain[i]["id"]) == "hex":
			ob.step = i
	return {"wren": wren, "ob": ob}


func _texts(wren: Wren) -> Array:
	return wren._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


## Save, quit, Continue: only what is in the save comes back.
func _continue() -> Dictionary:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	return _session()


## She reads out everything that waits, one line a call as in play.
func _say_all(wren: Wren) -> Array:
	var said: Array = []
	wren.line_out.connect(func(text: String, _st: int) -> void: said.append(text))
	for i: int in 12:
		wren._process(60.0)
	return said


func test_a_quit_before_the_briefing_is_said_does_not_lose_it() -> void:
	var a: Dictionary = _session()
	(a.ob as Objectives)._narrate()
	var brief: Array = _texts(a.wren)
	assert_eq(brief.size(), 2, "the briefing waits for its turn")
	var b: Dictionary = _continue()
	(b.ob as Objectives)._narrate()
	assert_eq(_texts(b.wren).slice(0, 2), brief, "after Continue she still owes the briefing")
	var said: Array = _say_all(b.wren)
	assert_eq(said.slice(0, 2), brief, "and says it")
	var c: Dictionary = _continue()
	(c.ob as Objectives)._narrate()
	(c.ob as Objectives)._narrate()
	for line: String in brief:
		assert_does_not_have(_texts(c.wren), line, "once said, never again")


func test_a_quit_before_a_step_line_is_said_does_not_lose_it() -> void:
	var a: Dictionary = _session()
	GameState.flags["wren_briefed"] = true
	(a.ob as Objectives)._narrate()
	var line: Array = _texts(a.wren)
	assert_eq(line.size(), 1, "the step's line waits for its turn")
	(a.ob as Objectives)._narrate()
	assert_eq(a.wren._queue.size(), 1, "queued once")
	var b: Dictionary = _continue()
	(b.ob as Objectives)._narrate()
	assert_eq(_texts(b.wren), line, "after Continue she still owes the step's line")
	assert_eq(_say_all(b.wren), line)
	var c: Dictionary = _continue()
	(c.ob as Objectives)._narrate()
	assert_eq(c.wren._queue.size(), 0, "once said, never again")
