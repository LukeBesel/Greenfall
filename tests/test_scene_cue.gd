extends GutTest
## In-memory scene switch. No gameplay save and no sound capture files.

const Log := preload("res://audio/sound_log.gd")

class LoadingYard extends Node:
	signal built
	var building := true


var _previous_log: Node


func before_each() -> void:
	_previous_log = Audio.sound_log


func after_each() -> void:
	Audio.sound_log = _previous_log


func test_only_the_live_scene_can_deliver_a_delayed_cue() -> void:
	var heard: Array[String] = []
	var old := Node.new()
	add_child(old)
	var prop := Node.new()
	old.add_child(prop)
	var next := Node.new()
	add_child(next)
	var gone := Node.new()
	add_child(gone)
	SceneCue.after(prop, 0.0, func() -> void: heard.append("old"))
	SceneCue.after(gone, 0.0, func() -> void: heard.append("gone"))
	SceneCue.after(next, 0.0, func() -> void: heard.append("new"))
	# CradleMode disables the old scene under the loading screen before freeing it.
	old.process_mode = Node.PROCESS_MODE_DISABLED
	gone.free()
	await wait_process_frames(2)
	assert_eq(heard, ["new"] as Array[String])
	old.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_process_frames(2)
	assert_eq(heard, ["new"] as Array[String], "resuming cannot replay a discarded cue")
	old.free()
	next.free()


func test_leaving_a_prop_behind_cancels_its_sound_and_caption() -> void:
	# Observe attempts, including sounds dropped by the mixer. Keep the logger off the tree.
	var probe: Log = autofree(Log.new())
	probe._done = true  # skip its on-exit file report
	Audio.sound_log = probe
	var eggs := EasterEggs.new()
	add_child(eggs)
	var microwave := Node3D.new()
	var stones := Node3D.new()
	eggs.add_child(microwave)
	eggs.add_child(stones)
	eggs._effect({"node": microwave, "kind": "microwave"})
	EggPropsLate.effect(eggs, {"node": stones, "kind": "hopscotch"})
	# Both reactions queue a note with zero delay. Neither can outlive the old planet.
	eggs.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	assert_false(probe._stats.has("ding"), "the microwave was left behind")
	assert_false(probe._stats.has("blip"), "the numbered hopscotch cues were left behind")
	eggs.free()


func test_incoming_crew_report_waits_until_the_new_planet_is_built() -> void:
	var yard := LoadingYard.new()
	yard.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(yard)
	var speaker := Node.new()
	yard.add_child(speaker)
	var heard: Array[String] = []
	SceneCue.after(speaker, 0.0, func() -> void: heard.append("arrived"), yard)
	SceneCue.after(yard, 0.0, func() -> void: heard.append("crew"), yard)
	await wait_process_frames(2)
	assert_true(heard.is_empty())
	yard.building = false
	yard.process_mode = Node.PROCESS_MODE_INHERIT
	yard.built.emit()
	await wait_process_frames(2)
	assert_eq(heard.count("arrived"), 1)
	assert_eq(heard.count("crew"), 1)
	yard.built.emit()
	await wait_process_frames(2)
	assert_eq(heard.size(), 2, "each cue fires only once")
	yard.free()
