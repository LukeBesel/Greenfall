extends GutTest
## O051 · cold-load stalls. Each proposed change in docs/opus/O051.md moves work, never changes
## it. These tests run the production code on the pinned base and prove the facts the patch
## relies on:
##  1. The planet sound (PlanetSynth instruments + the ambience bed's loops and shots) is pure:
##     made on a WorkerThreadPool task it is byte-identical to the main thread's (patch C).
##  2. The Tidewell and Rime start-yard builders are deterministic: two builds of the same yard
##     give the same tree, so handing frames back between their steps (patch B) cannot change the
##     yard by itself. The patched build was compared in the real game (tools/opus/o051/world_hash.gd).
##  3. On the base the three yard scripts have no build_async, so SiteBuilders builds them in one
##     call: the gap patch B closes (flip these asserts when it lands).

const PlanetSynth := preload("res://audio/planet_synth.gd")
const AmbienceSynth := preload("res://audio/ambience_synth.gd")
const AmbienceBeds := preload("res://audio/ambience.gd")
const MusicSynth := preload("res://audio/music_synth.gd")
static var _AUTO: RegEx = RegEx.create_from_string("@([A-Za-z0-9]+)@[0-9]+")


func _pcm_bytes(entries: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for n: String in entries:
		var e: Dictionary = entries[n]
		out[n] = [(e["pcm"] as PackedFloat32Array).to_byte_array(), int(e["ref"]), bool(e["loop"]),
			(e["stream"] as AudioStreamWAV).data]
	return out


func test_planet_instruments_same_on_a_worker() -> void:
	for theme: String in ["ochre", "tidewell", "rime", "anvil", "homecoming"]:
		var main: Dictionary = PlanetSynth.build(theme, {})
		var res: Dictionary = {}
		var task: int = WorkerThreadPool.add_task(func() -> void: res["out"] = PlanetSynth.build(theme, {}), true, "o051 synth")
		WorkerThreadPool.wait_for_task_completion(task)
		var a: Dictionary = _pcm_bytes(main)
		var b: Dictionary = _pcm_bytes(res["out"])
		assert_eq(a.keys().size(), PlanetSynth.NEEDS[theme].size(), "%s: every instrument made" % theme)
		assert_eq(a.keys(), b.keys(), "%s: same instruments" % theme)
		for n: String in a:
			assert_true(a[n] == b[n], "%s/%s: worker output byte-identical" % [theme, n])


func test_planet_instruments_respect_have() -> void:
	# planet_sound_work passes a copy of the names Audio already holds: those are skipped.
	var have: Dictionary = {"choir": true}
	var out: Dictionary = PlanetSynth.build("anvil", have)
	assert_false(out.has("choir"))
	assert_eq(out.size(), PlanetSynth.NEEDS["anvil"].size() - 1)


func test_ambience_bed_same_on_a_worker() -> void:
	var loops: Dictionary = {}
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var b: Dictionary = AmbienceBeds.bed(pid)
		if b.is_empty():
			continue
		for lid: String in b["loops"]:
			if lid != "crickets":
				loops[lid] = true
	assert_gt(loops.size(), 3, "beds list synthesised loops")
	for lid: String in loops:
		var main: PackedFloat32Array = AmbienceSynth.loop_pcm(lid)
		var res: Dictionary = {}
		var task: int = WorkerThreadPool.add_task(func() -> void:
			var pcm: PackedFloat32Array = AmbienceSynth.loop_pcm(lid)
			res["pcm"] = pcm
			res["wav"] = MusicSynth.to_wav(pcm, true), true, "o051 loop")
		WorkerThreadPool.wait_for_task_completion(task)
		assert_true(main.to_byte_array() == (res["pcm"] as PackedFloat32Array).to_byte_array(), "%s: worker loop identical" % lid)
		assert_true(MusicSynth.to_wav(main, true).data == (res["wav"] as AudioStreamWAV).data, "%s: worker stream identical" % lid)


func _tree_lines(n: Node, base: Node, out: PackedStringArray) -> void:
	# Auto names (@StaticBody3D@189) carry a process-wide counter: drop the number.
	var path: String = _AUTO.sub(str(base.get_path_to(n)), "@$1@", true)
	var line: String = path + " " + n.get_class()
	if n is Node3D:
		var t: Transform3D = (n as Node3D).transform
		line += " %d,%d,%d %s" % [roundi(t.origin.x * 1000), roundi(t.origin.y * 1000), roundi(t.origin.z * 1000), (n as Node3D).visible]
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		line += " s%d" % (n as MeshInstance3D).mesh.get_surface_count()
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		line += " mm%d" % (n as MultiMeshInstance3D).multimesh.instance_count
	out.append(line)
	for c: Node in n.get_children():
		_tree_lines(c, base, out)


func _built(planet: String, sid: String) -> PackedStringArray:
	var root := Node3D.new()
	add_child_autofree(root)
	var scr: Script = load(str(SiteBuilders.find(planet, sid).get("script", "")))
	SiteBuilders._call_external(scr, root, sid, 1, 0.0, {"seed": 4471, "hub_index": 0})
	var lines: PackedStringArray = []
	_tree_lines(root, root, lines)
	return lines


func test_start_yard_builders_are_deterministic() -> void:
	for pair: Array in [["tidewell", "hub_stilts"], ["rime", "hub_camp"]]:
		var a: PackedStringArray = _built(pair[0], pair[1])
		var b: PackedStringArray = _built(pair[0], pair[1])
		assert_gt(a.size(), 20, "%s/%s built" % pair)
		assert_eq(a.size(), b.size(), "%s/%s: same node count" % pair)
		a.sort()
		b.sort()
		var diff: int = 0
		for i: int in a.size():
			if a[i] != b[i]:
				if diff < 3:
					gut.p("o051 diff: %s  <>  %s" % [a[i], b[i]])
				diff += 1
		assert_eq(diff, 0, "%s/%s: same tree twice" % pair)


func test_base_gap_yard_scripts_build_in_one_call() -> void:
	# The gap on 6762a034: no build_async, so SiteBuilders runs the whole yard in one call.
	for pair: Array in [["tidewell", "hub_stilts"], ["rime", "hub_camp"], ["ochre", "hub_base"]]:
		var path: String = str(SiteBuilders.find(pair[0], pair[1]).get("script", ""))
		assert_ne(path, "", "%s/%s has a script" % pair)
		var scr: Script = load(path)
		assert_eq(SiteBuilders._static_argc(scr, "build_async"), 0, "%s: no build_async on base (patch B adds it for tidewell and rime)" % path)
