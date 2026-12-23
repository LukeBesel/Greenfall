extends GutTest
## audio/made/*.res hold exactly what the synths make. After a change to one: tools/first_start/sounds.gd.


func test_the_shipped_sounds_are_the_ones_the_synths_make() -> void:
	for id: String in MadeSounds.GROUPS:
		var shipped: Dictionary = MadeSounds.group(id)
		assert_false(shipped.is_empty(), id)
		_same(shipped, MadeSounds.make(id), id)


func test_a_missing_file_falls_back_to_the_maths() -> void:
	assert_eq(MadeSounds.group("no such group"), {})


func _same(a: Variant, b: Variant, at: String) -> void:
	if a is AudioStreamWAV and b is AudioStreamWAV:
		for p: String in ["data", "format", "loop_mode", "loop_begin", "loop_end", "mix_rate", "stereo"]:
			if a.get(p) != b.get(p):
				fail_test("%s: other %s; run tools/first_start/sounds.gd" % [at, p])
	elif a is Dictionary and b is Dictionary:
		assert_eq((a as Dictionary).keys(), (b as Dictionary).keys(), at)
		for k: Variant in a:
			_same(a[k], (b as Dictionary).get(k), "%s/%s" % [at, k])
	elif a is Array and b is Array:
		assert_eq((a as Array).size(), (b as Array).size(), at)
		for i: int in mini((a as Array).size(), (b as Array).size()):
			_same(a[i], b[i], "%s/%d" % [at, i])
	elif a != b:
		fail_test("%s differs; run tools/first_start/sounds.gd" % at)
