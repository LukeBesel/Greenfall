extends GutTest
## Juno's own lines at each base (systems/glim/base_lines.gd).


func test_a_base_without_lines_keeps_the_general_one() -> void:
	assert_eq(BaseLines.said("verdance", 1, "bin", "general"), "general")
	assert_eq(BaseLines.said("rime", 99, "bin", "general"), "general")


func test_rimes_bases_all_say_something_of_their_own() -> void:
	var seen: Dictionary = {}
	for site: int in range(1, 16):
		for moment: String in ["bin", "clear", "wake"]:
			var line: String = BaseLines.said("rime", site, moment, "")
			assert_ne(line, "", "base %d, %s" % [site, moment])
			assert_lt(line.length(), 90, line)
			assert_false(seen.has(line), "said once: %s" % line)
			seen[line] = true
		assert_string_contains(BaseLines.said("rime", site, "wake", ""), HubPlan.landmark_name("rime", site))
