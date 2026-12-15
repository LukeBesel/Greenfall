extends Node
## F061: runs the quest state search from a fresh crash and from the older-save families, and
## prints every finding with its shortest trace.
## Run: godot --headless --path . res://tools/fable/f061/run.tscn -- --no-steam [--f061-verbose=1]

const Rig := preload("res://systems/fable/f061/story_rig.gd")
const Search := preload("res://tools/fable/f061/quest_search.gd")
const GROUND: Array[String] = ["new landing (river, home side first)", "river profile from before the home-side route", "globe from before the river"]
const Starts := preload("res://tools/fable/f061/starts.gd")


func _ready() -> void:
	var rig := Rig.new()
	rig.open()
	var report := Starts.run_all(rig, DevHooks.has("f061-verbose"), ([GROUND[int(DevHooks.get_f("f061-ground", 0.0))]] if DevHooks.has("f061-ground") else []), not DevHooks.has("f061-fresh"), int(DevHooks.get_f("f061-budget", 2.0)))
	rig.close()
	for line: String in report.lines:
		print("[f061] " + line)
	print("[f061] TOTAL starts %d, states %d, dead ends %d, misdirected cards %d, steps back %d, routes over the river more than once %d" % [
		report.starts, report.states, report.dead, report.misdirected, report.back, report.trips])
	get_tree().quit()
